import Foundation
import AppKit

/// An app the user has added to the override list.
struct OverrideApp: Identifiable, Equatable {
    let bundleID: String
    /// Last known display name, used when the app can't be resolved on disk anymore.
    var displayName: String

    var id: String { bundleID }

    /// Resolves the app on disk (if still installed) for icon / fresh name.
    var bundleURL: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }

    var resolvedName: String {
        if let url = bundleURL,
           let bundle = Bundle(url: url),
           let name = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                      ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String {
            return name
        }
        return displayName
    }

    var icon: NSImage {
        if let url = bundleURL {
            let image = NSWorkspace.shared.icon(forFile: url.path)
            image.size = NSSize(width: 24, height: 24)
            return image
        }
        let fallback = NSImage(systemSymbolName: "questionmark.app", accessibilityDescription: nil)
            ?? NSImage()
        fallback.size = NSSize(width: 24, height: 24)
        return fallback
    }
}

/// User-editable configuration: which mode is the system-wide default, which
/// apps get the opposite mode, and lifecycle settings. Persisted in UserDefaults.
@Observable
final class RulesStore {
    static let shared = RulesStore()

    /// The mode every app gets unless it is in the override list.
    var defaultMode: FKeyMode {
        didSet {
            defaults.set(defaultMode.rawValue, forKey: Keys.defaultMode)
            FKeyModeController.persistSystemDefault(defaultMode)
            NotificationCenter.default.post(name: .rulesDidChange, object: nil)
        }
    }

    /// Bundle IDs that receive the opposite of `defaultMode` while frontmost,
    /// mapped to their last known display names.
    var overrides: [String: String] {
        didSet {
            defaults.set(overrides, forKey: Keys.overrides)
            NotificationCenter.default.post(name: .rulesDidChange, object: nil)
        }
    }

    /// Master switch. When false, no automatic switching happens.
    var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: Keys.isEnabled)
            NotificationCenter.default.post(name: .rulesDidChange, object: nil)
        }
    }

    /// Restore the keyboard mode the system was in when the app launched.
    var restoreOnQuit: Bool {
        didSet { defaults.set(restoreOnQuit, forKey: Keys.restoreOnQuit) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let defaultMode = "FRDefaultMode"
        static let overrides = "FROverrides"
        static let isEnabled = "FRIsEnabled"
        static let restoreOnQuit = "FRRestoreOnQuit"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let rawMode = defaults.object(forKey: Keys.defaultMode) as? Int {
            self.defaultMode = FKeyMode(rawValue: rawMode) ?? .media
        } else {
            // First launch: adopt whatever mode the system is currently in —
            // the user may already have flipped the System Settings toggle,
            // and FunctionRows must not silently revert that choice.
            let live = FKeyModeController.currentMode() ?? .media
            self.defaultMode = live
            self.defaults.set(live.rawValue, forKey: Keys.defaultMode)
        }
        self.overrides = defaults.dictionary(forKey: Keys.overrides) as? [String: String] ?? [:]
        self.isEnabled = defaults.object(forKey: Keys.isEnabled) as? Bool ?? true
        self.restoreOnQuit = defaults.object(forKey: Keys.restoreOnQuit) as? Bool ?? true
    }

    // MARK: - Override list manipulation

    func isOverridden(bundleID: String) -> Bool {
        overrides[bundleID] != nil
    }

    func addOverride(bundleID: String, displayName: String) {
        overrides[bundleID] = displayName
    }

    func removeOverride(bundleID: String) {
        overrides.removeValue(forKey: bundleID)
    }

    func toggleOverride(bundleID: String, displayName: String) {
        if isOverridden(bundleID: bundleID) {
            removeOverride(bundleID: bundleID)
        } else {
            addOverride(bundleID: bundleID, displayName: displayName)
        }
    }

    var sortedOverrides: [OverrideApp] {
        overrides
            .map { OverrideApp(bundleID: $0.key, displayName: $0.value) }
            .sorted { $0.resolvedName.localizedCaseInsensitiveCompare($1.resolvedName) == .orderedAscending }
    }

    /// The keyboard mode that should be active while `bundleID` is frontmost.
    func targetMode(forBundleID bundleID: String?) -> FKeyMode {
        guard let bundleID, isOverridden(bundleID: bundleID) else {
            return defaultMode
        }
        return defaultMode.opposite
    }
}

extension Notification.Name {
    static let rulesDidChange = Notification.Name("FRRulesDidChange")
}
