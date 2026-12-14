#if DEBUG
import SwiftUI
import AppKit

/// Opens the popover content in a regular window when the app is launched with
/// `--preview`, so the layout can be inspected and screenshotted without
/// clicking the menu bar item. Debug builds only.
enum DebugPreview {
    private static var window: NSWindow?

    static func install(engine: AppSwitchEngine, rules: RulesStore, loginItems: LoginItemManager) {
        guard ProcessInfo.processInfo.arguments.contains("--preview") else { return }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didFinishLaunchingNotification,
            object: nil, queue: .main
        ) { _ in
            let content = PopoverRootView()
                .environment(engine)
                .environment(rules)
                .environment(loginItems)
                .frame(width: 320)
                .padding()
            let hosting = NSHostingController(rootView: content)
            let window = NSWindow(contentViewController: hosting)
            window.title = "FunctionRows Preview"
            window.styleMask = [.titled, .closable]
            window.center()
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            self.window = window
        }
    }
}
#endif
