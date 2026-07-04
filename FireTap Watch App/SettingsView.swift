import SwiftUI

/// Settings view for configuring Fire TV IP address
struct SettingsView: View {
    @EnvironmentObject var connection: FireTVConnection
    @Environment(\.dismiss) private var dismiss
    
    @State private var ipAddress: String = ""
    @State private var showingSaveConfirmation: Bool = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // IP Address input
                VStack(alignment: .leading, spacing: 8) {
                    Text("Fire TV IP Address")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    TextField("192.168.1.100", text: $ipAddress)
                        .textContentType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                
                // Save button
                Button(action: saveAndConnect) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Save & Connect")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .disabled(ipAddress.isEmpty)
                
                // Connection status
                HStack {
                    Circle()
                        .fill(connection.isConnected ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                    
                    Text(connection.connectionStatus)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                // Disconnect button (only shown when connected)
                if connection.isConnected {
                    Button(action: {
                        connection.disconnect()
                    }) {
                        HStack {
                            Image(systemName: "wifi.slash")
                            Text("Disconnect")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }
            }
            .padding()
        }
        .navigationTitle("Settings")
        .onAppear {
            // Load saved IP address
            ipAddress = connection.savedIPAddress ?? ""
        }
    }
    
    /// Save IP address and initiate connection
    private func saveAndConnect() {
        let trimmedIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedIP.isEmpty else { return }
        
        connection.savedIPAddress = trimmedIP
        connection.connect(to: trimmedIP)
        dismiss()
    }
}

#Preview {
    NavigationStack {
        SettingsView()
            .environmentObject(FireTVConnection())
    }
}
