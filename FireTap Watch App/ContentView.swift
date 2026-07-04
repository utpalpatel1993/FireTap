import SwiftUI

/// Main remote control interface
struct ContentView: View {
    @EnvironmentObject var connection: FireTVConnection
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 4) {
                    // Connection status
                    ConnectionStatusBar(isConnected: connection.isConnected, status: connection.connectionStatus)
                    
                    // D-Pad
                    VStack(spacing: 2) {
                        // Up
                        RemoteButton(
                            systemImage: "chevron.up",
                            action: { connection.sendKey(FireTVKeys.up) },
                            longPressAction: { connection.sendLongPress(FireTVKeys.up) }
                        )
                        
                        // Left, OK, Right
                        HStack(spacing: 2) {
                            RemoteButton(
                                systemImage: "chevron.left",
                                action: { connection.sendKey(FireTVKeys.left) },
                                longPressAction: { connection.sendLongPress(FireTVKeys.left) }
                            )
                            
                            RemoteButton(
                                systemImage: "circle.fill",
                                isLarge: true,
                                action: { connection.sendKey(FireTVKeys.select) },
                                longPressAction: { connection.sendLongPress(FireTVKeys.select) }
                            )
                            
                            RemoteButton(
                                systemImage: "chevron.right",
                                action: { connection.sendKey(FireTVKeys.right) },
                                longPressAction: { connection.sendLongPress(FireTVKeys.right) }
                            )
                        }
                        
                        // Down
                        RemoteButton(
                            systemImage: "chevron.down",
                            action: { connection.sendKey(FireTVKeys.down) },
                            longPressAction: { connection.sendLongPress(FireTVKeys.down) }
                        )
                    }
                    
                    // Back, Home, Menu, Alexa row
                    HStack(spacing: 3) {
                        RemoteButton(
                            systemImage: "arrow.uturn.backward",
                            isSmall: true,
                            action: { connection.sendKey(FireTVKeys.back) },
                            longPressAction: { connection.sendLongPress(FireTVKeys.back) }
                        )
                        
                        RemoteButton(
                            systemImage: "house.fill",
                            isSmall: true,
                            action: { connection.sendKey(FireTVKeys.home) },
                            longPressAction: { connection.sendLongPress(FireTVKeys.home) }
                        )
                        
                        RemoteButton(
                            systemImage: "line.3.horizontal",
                            isSmall: true,
                            action: { connection.sendKey(FireTVKeys.info) },
                            longPressAction: { connection.sendKey(FireTVKeys.menu) }
                        )
                        
                        RemoteButton(
                            systemImage: "mic.fill",
                            isSmall: true,
                            tint: .blue,
                            action: { connection.triggerAlexa() },
                            longPressAction: { connection.triggerAlexa() }
                        )
                    }
                    
                    // Media controls: Rewind, Play/Pause, Fast Forward, Keyboard
                    HStack(spacing: 3) {
                        RemoteButton(
                            systemImage: "backward.fill",
                            isSmall: true,
                            action: { connection.sendKey(FireTVKeys.rewind) },
                            longPressAction: { connection.sendLongPress(FireTVKeys.rewind) }
                        )
                        
                        RemoteButton(
                            systemImage: "playpause.fill",
                            isSmall: true,
                            action: { connection.sendKey(FireTVKeys.playPause) },
                            longPressAction: { connection.sendLongPress(FireTVKeys.playPause) }
                        )
                        
                        RemoteButton(
                            systemImage: "forward.fill",
                            isSmall: true,
                            action: { connection.sendKey(FireTVKeys.fastForward) },
                            longPressAction: { connection.sendLongPress(FireTVKeys.fastForward) }
                        )
                        
                        // Keyboard button
                        NavigationLink(destination: KeyboardView()) {
                            Image(systemName: "keyboard")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(width: 30, height: 30)
                                .background(
                                    RoundedRectangle(cornerRadius: 7)
                                        .fill(Color.gray.opacity(0.3))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    
                    // Volume controls: Vol-, Mute, Vol+
                    HStack(spacing: 3) {
                        RemoteButton(
                            systemImage: "speaker.minus.fill",
                            isSmall: true,
                            action: { connection.sendKey(FireTVKeys.volumeDown) },
                            longPressAction: { connection.sendLongPress(FireTVKeys.volumeDown) }
                        )
                        
                        RemoteButton(
                            systemImage: "speaker.slash.fill",
                            isSmall: true,
                            tint: .red,
                            action: { connection.sendKey(FireTVKeys.mute) },
                            longPressAction: { connection.sendLongPress(FireTVKeys.mute) }
                        )
                        
                        RemoteButton(
                            systemImage: "speaker.plus.fill",
                            isSmall: true,
                            action: { connection.sendKey(FireTVKeys.volumeUp) },
                            longPressAction: { connection.sendLongPress(FireTVKeys.volumeUp) }
                        )
                    }
                }
                .padding(.horizontal, 2)
            }
            .disabled(!connection.isConnected)
            .opacity(connection.isConnected ? 1.0 : 0.5)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(destination: SettingsView()) {
                        Image(systemName: "gear")
                    }
                }
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                connection.handleAppActive()
            }
        }
        .onAppear {
            connection.connect()
        }
    }
}

// MARK: - Connection Status Bar

struct ConnectionStatusBar: View {
    let isConnected: Bool
    let status: String
    
    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(isConnected ? Color.green : Color.red)
                .frame(width: 6, height: 6)
            
            Text(isConnected ? "Connected" : status)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(isConnected ? .green : .orange)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Capsule().fill(Color.black.opacity(0.3)))
    }
}

// MARK: - Remote Button

struct RemoteButton: View {
    let systemImage: String
    var label: String? = nil
    var isLarge: Bool = false
    var isSmall: Bool = false
    var tint: Color? = nil
    let action: () -> Void
    var longPressAction: (() -> Void)? = nil
    
    @State private var isPressed = false
    
    private var buttonSize: CGFloat {
        if isLarge { return 44 }
        if isSmall { return 30 }
        return 36
    }
    
    private var iconSize: CGFloat {
        if isLarge { return 16 }
        if isSmall { return 11 }
        return 14
    }
    
    private var bgColor: Color {
        if let tint = tint {
            return tint.opacity(isPressed ? 0.7 : 0.5)
        }
        if isLarge {
            return Color.orange
        }
        return Color.gray.opacity(isPressed ? 0.5 : 0.3)
    }
    
    var body: some View {
        VStack(spacing: 1) {
            Image(systemName: systemImage)
                .font(.system(size: iconSize, weight: .semibold))
            
            if let label = label {
                Text(label)
                    .font(.system(size: 7, weight: .medium))
            }
        }
        .frame(width: buttonSize, height: buttonSize)
        .background(
            RoundedRectangle(cornerRadius: isLarge ? 22 : 7)
                .fill(bgColor)
        )
        .scaleEffect(isPressed ? 0.92 : 1.0)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    isPressed = false
                    action()
                }
        )
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5)
                .onEnded { _ in
                    isPressed = false
                    longPressAction?()
                }
        )
        .animation(.easeInOut(duration: 0.1), value: isPressed)
    }
}

#Preview {
    ContentView()
        .environmentObject(FireTVConnection())
}
