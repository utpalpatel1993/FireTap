# FireTap

Apple Watch-only remote control for Amazon Fire TV Stick 4K over local Wi-Fi.

## Requirements

- watchOS 10.0+
- Xcode 15.0+
- Fire TV Stick 4K with ADB debugging enabled
- Both devices on same Wi-Fi network

## Setup

### Fire TV Configuration

1. On Fire TV, go to **Settings > My Fire TV > Developer Options**
2. Enable **ADB debugging**
3. Enable **Apps from Unknown Sources** (if prompted)
4. Note your Fire TV's IP address from **Settings > My Fire TV > About > Network**

### App Usage

1. Open FireTap on Apple Watch
2. Tap the gear icon to open Settings
3. Enter your Fire TV's IP address
4. Tap "Save & Connect"

## Controls

| Button | Action |
|--------|--------|
| ▲ | Navigate Up |
| ▼ | Navigate Down |
| ◀ | Navigate Left |
| ▶ | Navigate Right |
| ● | Select/OK |
| ↩ | Back |
| ⏯ | Play/Pause |
| 🏠 | Home |

## Architecture

- `FireTapApp.swift` - App entry point
- `ContentView.swift` - Main remote control UI
- `FireTVConnection.swift` - TCP connection management via Network.framework
- `FireTVKeys.swift` - Android keyevent code constants
- `SettingsView.swift` - IP address configuration

## Technical Details

- Uses `NWConnection` (Network.framework) for TCP communication
- Connects to Fire TV on port 5555 (ADB)
- Sends commands in format: `input keyevent <code>\n`
- Persists IP address using UserDefaults
- Provides haptic feedback on successful button press
- Auto-reconnects when app resumes

## Troubleshooting

- **Cannot connect**: Ensure Fire TV ADB debugging is enabled and both devices are on same network
- **Connection drops**: Fire TV may have gone to sleep; wake it and retry
- **No response**: Verify IP address is correct; try restarting Fire TV

## License

MIT
