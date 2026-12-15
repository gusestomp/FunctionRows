import SwiftUI
import AppKit

@main
struct FunctionRowsApp: App {
    @State private var engine: AppSwitchEngine
    @State private var rules: RulesStore
    @State private var loginItems: LoginItemManager

    init() {
        // Menu bar agent: never show in the Dock. LSUIElement in Info.plist
        // is the primary mechanism; this guards against a misconfigured or
        // unbundled launch.
        NSApplication.shared.setActivationPolicy(.accessory)

        let rules = RulesStore.shared
        let engine = AppSwitchEngine(rules: rules)
        let loginItems = LoginItemManager.shared
        _rules = State(initialValue: rules)
        _engine = State(initialValue: engine)
        _loginItems = State(initialValue: loginItems)
        #if DEBUG
        DebugPreview.install(engine: engine, rules: rules, loginItems: loginItems)
        #endif
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverRootView()
                .environment(engine)
                .environment(rules)
                .environment(loginItems)
                .frame(width: 320)
        } label: {
            Image(nsImage: MenuBarIcon.image(mode: engine.activeMode, enabled: rules.isEnabled))
                .accessibilityLabel("FunctionRows")
        }
        .menuBarExtraStyle(.window)
    }
}
