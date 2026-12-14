import Foundation

/// The keyboard behavior controlled by System Settings → Keyboard →
/// "Use F1, F2, etc. keys as standard function keys".
enum FKeyMode: Int, CaseIterable {
    /// F1/F2/… trigger brightness, volume, etc. unless fn is held. (macOS factory default)
    case media = 0
    /// F1/F2/… act as standard function keys unless fn is held.
    case function = 1

    var opposite: FKeyMode {
        switch self {
        case .media: return .function
        case .function: return .media
        }
    }

    var displayName: String {
        switch self {
        case .media: return "Media keys"
        case .function: return "Function keys"
        }
    }
}

/// Reads and writes the live keyboard mode through the HID system.
enum FKeyModeController {
    /// The mode the keyboard is in right now, or nil if the HID system
    /// could not be queried.
    static func currentMode() -> FKeyMode? {
        let raw = HIDFKeyBridge.currentFKeyMode()
        return FKeyMode(rawValue: raw)
    }

    /// Sets the live keyboard mode. Returns true on success.
    @discardableResult
    static func setMode(_ mode: FKeyMode) -> Bool {
        HIDFKeyBridge.setFKeyMode(mode.rawValue)
    }

    /// Persists the user's chosen *default* mode to the global preferences so
    /// that System Settings and the boot-time state stay coherent with what the
    /// user picked in FunctionRows. Per-app override flips are intentionally
    /// NOT persisted here — they are live-only.
    static func persistSystemDefault(_ mode: FKeyMode) {
        CFPreferencesSetValue(
            "com.apple.keyboard.fnState" as CFString,
            mode.rawValue as CFNumber,
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
    }
}
