import SwiftUI

/// Keyboard input view for Fire TV
struct KeyboardView: View {
    @EnvironmentObject var connection: FireTVConnection
    @Environment(\.dismiss) private var dismiss
    
    @State private var text: String = ""
    @FocusState private var isFocused: Bool
    
    var body: some View {
        VStack(spacing: 8) {
            // Text input field
            TextField("Type here...", text: $text)
                .focused($isFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit {
                    sendAndClear()
                }
            
            // Action buttons
            HStack(spacing: 8) {
                // Send button
                Button(action: sendAndClear) {
                    Image(systemName: "paperplane.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .disabled(text.isEmpty)
                
                // Delete/Backspace
                Button(action: {
                    connection.sendKey(FireTVKeys.del)
                }) {
                    Image(systemName: "delete.left")
                }
                .buttonStyle(.bordered)
                
                // Space
                Button(action: {
                    connection.sendKey(FireTVKeys.space)
                }) {
                    Image(systemName: "space")
                }
                .buttonStyle(.bordered)
                
                // Enter
                Button(action: {
                    connection.sendKey(FireTVKeys.enter)
                }) {
                    Image(systemName: "return")
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.horizontal, 4)
        .navigationTitle("Keyboard")
        .onAppear {
            isFocused = true
        }
    }
    
    private func sendAndClear() {
        guard !text.isEmpty else { return }
        connection.sendText(text)
        text = ""
    }
}

#Preview {
    NavigationStack {
        KeyboardView()
            .environmentObject(FireTVConnection())
    }
}
