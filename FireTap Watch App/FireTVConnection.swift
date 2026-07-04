import Foundation
import Network
import WatchKit
import Security

/// ADB protocol constants
private enum ADBProtocol {
    // Use older protocol version for better compatibility
    static let version: UInt32 = 0x01000000
    static let maxData: UInt32 = 4096
    
    static let cmdCNXN: UInt32 = 0x4e584e43  // "CNXN"
    static let cmdAUTH: UInt32 = 0x48545541  // "AUTH"
    static let cmdOPEN: UInt32 = 0x4e45504f  // "OPEN"
    static let cmdOKAY: UInt32 = 0x59414b4f  // "OKAY"
    static let cmdWRTE: UInt32 = 0x45545257  // "WRTE"
    static let cmdCLSE: UInt32 = 0x45534c43  // "CLSE"
    
    static let authToken: UInt32 = 1
    static let authSignature: UInt32 = 2
    static let authRSAPublicKey: UInt32 = 3
}

/// Manages TCP connection to Fire TV via ADB protocol
@MainActor
final class FireTVConnection: ObservableObject {
    
    @Published private(set) var isConnected: Bool = false
    @Published private(set) var connectionStatus: String = "Disconnected"
    
    private var connection: NWConnection?
    private let queue = DispatchQueue(label: "com.firetap.connection", qos: .userInitiated)
    private var shouldReconnect: Bool = false
    
    private var localId: UInt32 = 1
    private var remoteId: UInt32 = 0
    private var isADBConnected: Bool = false
    private var pendingCommands: [String] = []
    private var privateKey: SecKey?
    private var authToken: Data?
    private var authAttempts: Int = 0
    
    private let ipAddressKey = "FireTVIPAddress"
    
    var savedIPAddress: String? {
        get { UserDefaults.standard.string(forKey: ipAddressKey) }
        set { UserDefaults.standard.set(newValue, forKey: ipAddressKey) }
    }
    
    init() {
        generateRSAKey()
    }
    
    // MARK: - Key Management
    
    private func generateRSAKey() {
        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
            kSecAttrKeySizeInBits as String: 2048
        ]
        
        var error: Unmanaged<CFError>?
        privateKey = SecKeyCreateRandomKey(attributes as CFDictionary, &error)
    }
    
    /// Create ADB-compatible public key string
    private func getPublicKeyForADB() -> Data? {
        guard let privateKey = privateKey,
              let publicKey = SecKeyCopyPublicKey(privateKey),
              let keyData = SecKeyCopyExternalRepresentation(publicKey, nil) as Data? else {
            return nil
        }
        
        // Format: base64(key_struct) + " " + user@host + null
        let adbKeyStruct = createADBKeyStruct(from: keyData)
        let base64Key = adbKeyStruct.base64EncodedString()
        let keyString = "\(base64Key) FireTap@Watch\u{0000}"
        
        return keyString.data(using: .utf8)
    }
    
    /// Create the ADB RSAPublicKey struct format
    private func createADBKeyStruct(from derKey: Data) -> Data {
        // Extract modulus (first 256 bytes) and exponent (remaining bytes)
        let modulusSize = 256
        guard derKey.count >= modulusSize else { return derKey }
        
        let modulus = Array(derKey.prefix(modulusSize))
        
        // Create ADB struct: [len32][n0inv32][modulus_le][rr][exp32]
        var result = Data()
        
        // Number of 32-bit words in modulus
        let wordCount: UInt32 = 64
        result.append(contentsOf: withUnsafeBytes(of: wordCount.littleEndian) { Array($0) })
        
        // n0inv - precomputed value, use placeholder
        let n0inv: UInt32 = computeN0Inv(modulus)
        result.append(contentsOf: withUnsafeBytes(of: n0inv.littleEndian) { Array($0) })
        
        // Modulus in little-endian word order
        result.append(contentsOf: modulus.reversed())
        
        // R^2 mod n - compute or use zeros
        result.append(contentsOf: [UInt8](repeating: 0, count: 256))
        
        // Exponent (65537)
        let exp: UInt32 = 65537
        result.append(contentsOf: withUnsafeBytes(of: exp.littleEndian) { Array($0) })
        
        return result
    }
    
    /// Compute n0inv = -1/n[0] mod 2^32
    private func computeN0Inv(_ modulus: [UInt8]) -> UInt32 {
        // Get first 32-bit word of modulus (big-endian in modulus, need little-endian)
        let lastFourBytes = Array(modulus.suffix(4))
        var n0: UInt32 = 0
        for (i, byte) in lastFourBytes.enumerated() {
            n0 |= UInt32(byte) << (i * 8)
        }
        
        // Compute modular inverse using extended Euclidean algorithm
        var inv: UInt32 = n0
        for _ in 0..<5 {
            inv = inv &* (2 &- n0 &* inv)
        }
        return ~inv &+ 1  // -inv mod 2^32
    }
    
    /// Sign auth token with private key
    private func signToken(_ token: Data) -> Data? {
        guard let privateKey = privateKey else { return nil }
        
        var error: Unmanaged<CFError>?
        return SecKeyCreateSignature(
            privateKey,
            .rsaSignatureMessagePKCS1v15SHA1,
            token as CFData,
            &error
        ) as Data?
    }
    
    // MARK: - Connection
    
    func connect() {
        guard let ipAddress = savedIPAddress, !ipAddress.isEmpty else {
            connectionStatus = "No IP configured"
            return
        }
        connect(to: ipAddress)
    }
    
    func connect(to ipAddress: String) {
        disconnect()
        
        shouldReconnect = true
        isADBConnected = false
        remoteId = 0
        localId = 1
        authToken = nil
        authAttempts = 0
        connectionStatus = "Connecting to \(ipAddress)..."
        
        let host = NWEndpoint.Host(ipAddress)
        let port = NWEndpoint.Port(integerLiteral: 5555)
        
        let parameters = NWParameters.tcp
        
        connection = NWConnection(host: host, port: port, using: parameters)
        
        connection?.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                self?.handleStateChange(state)
            }
        }
        
        connection?.start(queue: queue)
    }
    
    func disconnect() {
        shouldReconnect = false
        isADBConnected = false
        remoteId = 0
        pendingCommands.removeAll()
        connection?.cancel()
        connection = nil
        isConnected = false
        connectionStatus = "Disconnected"
    }
    
    private func handleStateChange(_ state: NWConnection.State) {
        switch state {
        case .ready:
            connectionStatus = "TCP connected, sending handshake..."
            sendConnect()
            
        case .waiting(let error):
            isConnected = false
            isADBConnected = false
            let desc = error.localizedDescription
            if desc.contains("No route") {
                connectionStatus = "Fire TV not reachable"
            } else {
                connectionStatus = "Waiting..."
            }
            
        case .failed(let error):
            isConnected = false
            isADBConnected = false
            connectionStatus = "Connection failed"
            scheduleReconnect()
            
        case .cancelled:
            isConnected = false
            isADBConnected = false
            
        case .preparing:
            connectionStatus = "Preparing..."
            
        case .setup:
            break
            
        @unknown default:
            break
        }
    }
    
    private func scheduleReconnect() {
        guard shouldReconnect else { return }
        
        Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if shouldReconnect && !isConnected {
                connect()
            }
        }
    }
    
    // MARK: - ADB Protocol
    
    private func sendConnect() {
        // Simple host identifier
        let identity = "host::\u{0000}"
        guard let payload = identity.data(using: .utf8) else { return }
        
        let message = buildMessage(
            command: ADBProtocol.cmdCNXN,
            arg0: ADBProtocol.version,
            arg1: ADBProtocol.maxData,
            data: payload
        )
        
        send(message) { [weak self] ok in
            if ok {
                self?.receiveLoop()
            }
        }
    }
    
    private func sendAuthSignature() {
        guard let token = authToken, let sig = signToken(token) else {
            sendAuthPublicKey()
            return
        }
        
        let message = buildMessage(
            command: ADBProtocol.cmdAUTH,
            arg0: ADBProtocol.authSignature,
            arg1: 0,
            data: sig
        )
        
        send(message, completion: nil)
    }
    
    private func sendAuthPublicKey() {
        guard let keyData = getPublicKeyForADB() else {
            connectionStatus = "Key error"
            return
        }
        
        Task { @MainActor in
            connectionStatus = "Authorize on Fire TV..."
        }
        
        let message = buildMessage(
            command: ADBProtocol.cmdAUTH,
            arg0: ADBProtocol.authRSAPublicKey,
            arg1: 0,
            data: keyData
        )
        
        send(message, completion: nil)
    }
    
    private func openShell(_ command: String) {
        let cmd = "shell:\(command)\u{0000}"
        guard let data = cmd.data(using: .utf8) else { return }
        
        localId += 1
        
        let message = buildMessage(
            command: ADBProtocol.cmdOPEN,
            arg0: localId,
            arg1: 0,
            data: data
        )
        
        send(message, completion: nil)
    }
    
    // MARK: - Message Building
    
    private func buildMessage(command: UInt32, arg0: UInt32, arg1: UInt32, data: Data) -> Data {
        var msg = Data(capacity: 24 + data.count)
        
        var cmd = command.littleEndian
        var a0 = arg0.littleEndian
        var a1 = arg1.littleEndian
        var len = UInt32(data.count).littleEndian
        var csum = checksum(data).littleEndian
        var magic = (command ^ 0xFFFFFFFF).littleEndian
        
        msg.append(Data(bytes: &cmd, count: 4))
        msg.append(Data(bytes: &a0, count: 4))
        msg.append(Data(bytes: &a1, count: 4))
        msg.append(Data(bytes: &len, count: 4))
        msg.append(Data(bytes: &csum, count: 4))
        msg.append(Data(bytes: &magic, count: 4))
        msg.append(data)
        
        return msg
    }
    
    private func checksum(_ data: Data) -> UInt32 {
        var sum: UInt32 = 0
        for byte in data {
            sum = sum &+ UInt32(byte)
        }
        return sum
    }
    
    // MARK: - Send/Receive
    
    private func send(_ data: Data, completion: ((Bool) -> Void)?) {
        connection?.send(content: data, completion: .contentProcessed { err in
            completion?(err == nil)
        })
    }
    
    private func receiveLoop() {
        guard let conn = connection else { return }
        
        conn.receive(minimumIncompleteLength: 24, maximumLength: 24) { [weak self] data, _, complete, error in
            guard let self = self, let header = data, header.count == 24 else {
                if complete || error != nil {
                    Task { @MainActor in
                        self?.connectionStatus = "Connection lost"
                        self?.isConnected = false
                        self?.scheduleReconnect()
                    }
                }
                return
            }
            
            let cmd = header.withUnsafeBytes { $0.load(fromByteOffset: 0, as: UInt32.self).littleEndian }
            let arg0 = header.withUnsafeBytes { $0.load(fromByteOffset: 4, as: UInt32.self).littleEndian }
            let arg1 = header.withUnsafeBytes { $0.load(fromByteOffset: 8, as: UInt32.self).littleEndian }
            let length = header.withUnsafeBytes { $0.load(fromByteOffset: 12, as: UInt32.self).littleEndian }
            
            if length > 0 && length < 0x100000 {
                conn.receive(minimumIncompleteLength: Int(length), maximumLength: Int(length)) { [weak self] payload, _, _, _ in
                    self?.handleCommand(cmd, arg0: arg0, arg1: arg1, payload: payload)
                }
            } else {
                self.handleCommand(cmd, arg0: arg0, arg1: arg1, payload: nil)
            }
        }
    }
    
    private func handleCommand(_ cmd: UInt32, arg0: UInt32, arg1: UInt32, payload: Data?) {
        Task { @MainActor in
            switch cmd {
            case ADBProtocol.cmdCNXN:
                // Connected!
                isADBConnected = true
                isConnected = true
                connectionStatus = "Connected"
                processPending()
                receiveLoop()
                
            case ADBProtocol.cmdAUTH:
                authAttempts += 1
                if arg0 == ADBProtocol.authToken {
                    authToken = payload
                    
                    if authAttempts > 2 {
                        // Tried signature, now send public key
                        sendAuthPublicKey()
                    } else {
                        // Try signature first
                        sendAuthSignature()
                    }
                }
                receiveLoop()
                
            case ADBProtocol.cmdOKAY:
                remoteId = arg0
                triggerHaptic()
                receiveLoop()
                
            case ADBProtocol.cmdWRTE:
                // Acknowledge write
                let ack = buildMessage(command: ADBProtocol.cmdOKAY, arg0: arg1, arg1: arg0, data: Data())
                send(ack, completion: nil)
                receiveLoop()
                
            case ADBProtocol.cmdCLSE:
                remoteId = 0
                receiveLoop()
                
            default:
                receiveLoop()
            }
        }
    }
    
    private func processPending() {
        for cmd in pendingCommands {
            openShell(cmd)
        }
        pendingCommands.removeAll()
    }
    
    // MARK: - Public API
    
    func sendKey(_ keyCode: Int) {
        let cmd = "input keyevent \(keyCode)"
        
        if !isADBConnected {
            pendingCommands.append(cmd)
            if connection == nil {
                connect()
            }
            return
        }
        
        openShell(cmd)
    }
    
    func sendLongPress(_ keyCode: Int) {
        let cmd = "input keyevent --longpress \(keyCode)"
        
        if !isADBConnected {
            pendingCommands.append(cmd)
            if connection == nil {
                connect()
            }
            return
        }
        
        openShell(cmd)
    }
    
    /// Trigger Alexa voice assistant
    func triggerAlexa() {
        // Use intent to launch Alexa voice input
        let cmd = "am start -a com.amazon.intent.action.LAUNCH_VOICE_INPUT"
        
        if !isADBConnected {
            pendingCommands.append(cmd)
            if connection == nil {
                connect()
            }
            return
        }
        
        openShell(cmd)
    }
    
    /// Send text input to Fire TV (keyboard)
    func sendText(_ text: String) {
        // Escape special characters for shell
        let escaped = text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: " ", with: "%s")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "&", with: "\\&")
            .replacingOccurrences(of: "<", with: "\\<")
            .replacingOccurrences(of: ">", with: "\\>")
        
        let cmd = "input text \"\(escaped)\""
        
        if !isADBConnected {
            pendingCommands.append(cmd)
            if connection == nil {
                connect()
            }
            return
        }
        
        openShell(cmd)
    }
    
    private func triggerHaptic() {
        WKInterfaceDevice.current().play(.click)
    }
    
    func handleAppActive() {
        if savedIPAddress != nil && !isConnected {
            connect()
        }
    }
    
    func handleAppInactive() {}
}
