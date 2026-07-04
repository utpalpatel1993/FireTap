import SwiftUI

/// Main entry point for the FireTap watchOS app
@main
struct FireTapApp: App {
    /// Shared connection manager instance
    @StateObject private var connection = FireTVConnection()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(connection)
        }
    }
}
