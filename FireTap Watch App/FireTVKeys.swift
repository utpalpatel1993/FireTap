import Foundation

/// Android keyevent codes for Fire TV control
enum FireTVKeys {
    // Navigation
    static let up: Int = 19
    static let down: Int = 20
    static let left: Int = 21
    static let right: Int = 22
    static let select: Int = 23
    
    // System
    static let back: Int = 4
    static let home: Int = 3
    static let menu: Int = 82        // Legacy menu (some apps)
    static let info: Int = 165       // Info/Options (Netflix, Prime, etc.)
    static let contextMenu: Int = 23 // Long press = context menu
    static let search: Int = 84
    static let settings: Int = 176
    
    // Voice
    static let voiceAssist: Int = 231  // Alexa
    
    // Media playback
    static let playPause: Int = 85
    static let stop: Int = 86
    static let next: Int = 87
    static let previous: Int = 88
    static let rewind: Int = 89
    static let fastForward: Int = 90
    
    // Volume
    static let volumeUp: Int = 24
    static let volumeDown: Int = 25
    static let mute: Int = 164
    
    // Keyboard
    static let del: Int = 67      // Backspace/Delete
    static let enter: Int = 66    // Enter/Return
    static let space: Int = 62    // Space
    static let tab: Int = 61      // Tab
}
