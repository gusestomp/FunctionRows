import Foundation
import ServiceManagement
import os.log

private let log = Logger(subsystem: "dev.zack.FunctionRows", category: "loginitem")

/// Thin wrapper around SMAppService for the "launch at login" toggle.
@Observable
final class LoginItemManager {
    static let shared = LoginItemManager()

    private(set) var isEnabled: Bool
    private(set) var lastError: String?

    private init() {
        isEnabled = SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            isEnabled = SMAppService.mainApp.status == .enabled
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            isEnabled = SMAppService.mainApp.status == .enabled
            log.error("login item update failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
