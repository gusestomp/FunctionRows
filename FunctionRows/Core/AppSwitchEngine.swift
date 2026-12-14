import AppKit
import Foundation
import os.log

private let log = Logger(subsystem: "dev.zack.FunctionRows", category: "engine")

/// What we know about the app currently in front (never FunctionRows itself).
struct FrontmostApp: Equatable {
    let bundleID: String
    let name: String
    let bundleURL: URL?
}

/// Watches which application is frontmost and keeps the keyboard's live
/// F-key mode in sync with the user's rules.
@Observable
final class AppSwitchEngine {
    private(set) var frontmostApp: FrontmostApp?
    private(set) var activeMode: FKeyMode
    private(set) var frontmostIsOverridden = false
    private(set) var hardwareAccessFailed = false

    let rules: RulesStore

    /// The keyboard mode the system was in when the engine started,
    /// restored on quit when `restoreOnQuit` is enabled.
    private let modeAtLaunch: FKeyMode
    private var observers: [NSObjectProtocol] = []
    private var signalSources: [DispatchSourceSignal] = []

    init(rules: RulesStore = .shared) {
        self.rules = rules
        let launchMode = FKeyModeController.currentMode() ?? rules.defaultMode
        self.modeAtLaunch = launchMode
        self.activeMode = launchMode
        self.hardwareAccessFailed = FKeyModeController.currentMode() == nil

        startObserving()
        captureFrontmost()
        applyCurrentTarget(reason: "launch")
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    // MARK: - Observation

    private func startObserving() {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let defaultCenter = NotificationCenter.default

        observers.append(workspaceCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil, queue: .main
        ) { [weak self] note in
            guard let self,
                  let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            else { return }
            self.handleActivation(app)
        })

        // Re-assert the correct mode after wake / session unlock: nothing
        // should have changed, but this is cheap insurance against the HID
        // system resetting parameters.
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            observers.append(workspaceCenter.addObserver(
                forName: name, object: nil, queue: .main
            ) { [weak self] _ in
                self?.applyCurrentTarget(reason: "wake/session", forceWrite: true)
            })
        }

        observers.append(defaultCenter.addObserver(
            forName: .rulesDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            self?.handleRulesChange()
        })

        observers.append(defaultCenter.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.restoreLaunchModeIfWanted()
        })

        installSignalHandlers()
    }

    /// SIGTERM (logout, `kill`, some force-quit paths) bypasses
    /// NSApplication.willTerminateNotification — restore via GCD signal
    /// sources so the keyboard doesn't get stuck in an override mode.
    private func installSignalHandlers() {
        for sig in [SIGTERM, SIGINT] {
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler { [weak self] in
                self?.restoreLaunchModeIfWanted()
                exit(0)
            }
            source.resume()
            signalSources.append(source)
        }
    }

    // MARK: - Frontmost tracking

    /// Reads the frontmost app right now (used at launch).
    private func captureFrontmost() {
        if let app = NSWorkspace.shared.frontmostApplication {
            handleActivation(app)
        }
    }

    private func handleActivation(_ app: NSRunningApplication) {
        // Ignore ourselves: clicking our menu bar popover can activate
        // FunctionRows, and we must not treat that as a context switch.
        if let bundleID = app.bundleIdentifier,
           bundleID == Bundle.main.bundleIdentifier {
            return
        }
        guard let bundleID = app.bundleIdentifier else { return }

        let frontmost = FrontmostApp(
            bundleID: bundleID,
            name: app.localizedName ?? bundleID,
            bundleURL: app.bundleURL
        )
        guard frontmost != frontmostApp else { return }
        frontmostApp = frontmost
        log.notice("frontmost → \(frontmost.name, privacy: .public) (\(bundleID, privacy: .public))")
        applyCurrentTarget(reason: "app-switch")
    }

    // MARK: - Mode application

    /// Evaluates rules for the current frontmost app and applies the resulting
    /// mode if it differs from the live keyboard state.
    func applyCurrentTarget(reason: String, forceWrite: Bool = false) {
        guard rules.isEnabled else {
            log.info("engine disabled, not applying (\(reason, privacy: .public))")
            return
        }
        let target = rules.targetMode(forBundleID: frontmostApp?.bundleID)
        frontmostIsOverridden = frontmostApp.map { rules.isOverridden(bundleID: $0.bundleID) } ?? false

        let live = FKeyModeController.currentMode()
        if !forceWrite, live == target {
            activeMode = target
            hardwareAccessFailed = false
            return
        }

        if FKeyModeController.setMode(target) {
            if activeMode != target {
                log.notice("mode → \(target.displayName, privacy: .public) (\(reason, privacy: .public))")
            }
            activeMode = target
            hardwareAccessFailed = false
        } else {
            hardwareAccessFailed = true
            log.error("failed to set mode \(target.rawValue) (\(reason, privacy: .public))")
        }
    }

    /// Reacts to any rules mutation. When the master switch is off we drop
    /// back to the default mode — leaving a stale override active while the
    /// tool does nothing would be confusing.
    private func handleRulesChange() {
        if rules.isEnabled {
            applyCurrentTarget(reason: "rules-changed")
        } else {
            if FKeyModeController.setMode(rules.defaultMode) {
                activeMode = rules.defaultMode
            }
            frontmostIsOverridden = false
        }
    }

    // MARK: - Quit

    private func restoreLaunchModeIfWanted() {
        guard rules.restoreOnQuit else { return }
        if FKeyModeController.setMode(modeAtLaunch) {
            log.notice("restored launch mode \(self.modeAtLaunch.displayName, privacy: .public) on quit")
        }
    }
}
