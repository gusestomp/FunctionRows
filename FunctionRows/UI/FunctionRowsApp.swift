import SwiftUI

@main
struct FunctionRowsApp: App {
    @State private var engine: AppSwitchEngine
    @State private var rules: RulesStore
    @State private var loginItems: LoginItemManager

    init() {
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
