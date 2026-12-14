import SwiftUI
import AppKit

/// The menu bar popover: current state at the top, override rules in the
/// middle, lifecycle settings and quit at the bottom.
struct PopoverRootView: View {
    @Environment(AppSwitchEngine.self) private var engine
    @Environment(RulesStore.self) private var rules
    @Environment(LoginItemManager.self) private var loginItems

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().padding(.vertical, 10)
            frontmostSection
            Divider().padding(.vertical, 10)
            defaultModeSection
            Divider().padding(.vertical, 10)
            overridesSection
            Divider().padding(.vertical, 10)
            settingsSection
            Divider().padding(.vertical, 10)
            footer
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: MenuBarIcon.image(mode: engine.activeMode, enabled: rules.isEnabled))
                .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text("FunctionRows").font(.headline)
                Text(statusLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle(isOn: enabledBinding) {
                Text("Enabled")
                    .font(.caption)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .labelsHidden()
            .help("Enable or pause automatic switching")
        }
    }

    private var statusLine: String {
        if !rules.isEnabled {
            return "Paused — \(rules.defaultMode.displayName) everywhere"
        }
        if engine.hardwareAccessFailed {
            return "Cannot control keyboard — see Console"
        }
        return "Currently: \(engine.activeMode.displayName)"
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { rules.isEnabled },
            set: { rules.isEnabled = $0 }
        )
    }

    // MARK: - Frontmost app

    private var frontmostSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let app = engine.frontmostApp {
                HStack(spacing: 8) {
                    appIcon(for: app)
                        .frame(width: 24, height: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(app.name).font(.body).lineLimit(1)
                        Text(modeDescriptionForFrontmost)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                Button(action: { rules.toggleOverride(bundleID: app.bundleID, displayName: app.name) }) {
                    Text(rules.isOverridden(bundleID: app.bundleID)
                         ? "Remove \(app.name) from overrides"
                         : "Always use \(rules.defaultMode.opposite.displayName) in \(app.name)")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
                .lineLimit(1)
                .truncationMode(.tail)
            } else {
                Text("No frontmost app detected yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var modeDescriptionForFrontmost: String {
        guard rules.isEnabled else {
            return "Switching paused"
        }
        if engine.frontmostIsOverridden {
            return "Using \(engine.activeMode.displayName) — override rule"
        }
        return "Using \(engine.activeMode.displayName) — default"
    }

    private func appIcon(for app: FrontmostApp) -> Image {
        if let url = app.bundleURL {
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            icon.size = NSSize(width: 24, height: 24)
            return Image(nsImage: icon)
        }
        return Image(systemName: "app.fill")
    }

    // MARK: - Default mode

    private var defaultModeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Default for all apps")
                .font(.caption)
                .foregroundStyle(.secondary)
            Picker("", selection: defaultModeBinding) {
                ForEach(FKeyMode.allCases, id: \.self) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private var defaultModeBinding: Binding<FKeyMode> {
        Binding(
            get: { rules.defaultMode },
            set: { rules.defaultMode = $0 }
        )
    }

    // MARK: - Overrides

    private var overridesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Override apps — these use \(rules.defaultMode.opposite.displayName.lowercased())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                addRunningAppMenu
            }

            if rules.sortedOverrides.isEmpty {
                Text("No overrides yet. Focus an app, open this menu, and add it — or use the + button.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 2)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(rules.sortedOverrides) { override in
                        HStack(spacing: 8) {
                            Image(nsImage: override.icon)
                                .resizable()
                                .frame(width: 18, height: 18)
                            Text(override.resolvedName)
                                .font(.body)
                                .lineLimit(1)
                            Spacer()
                            Button(action: { rules.removeOverride(bundleID: override.bundleID) }) {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help("Remove \(override.resolvedName)")
                        }
                    }
                }
            }
        }
    }

    private var addRunningAppMenu: some View {
        Menu {
            ForEach(runningApps, id: \.bundleID) { app in
                Button(action: { rules.addOverride(bundleID: app.bundleID, displayName: app.name) }) {
                    Text(app.name)
                }
                .disabled(rules.isOverridden(bundleID: app.bundleID))
            }
        } label: {
            Image(systemName: "plus.circle.fill")
                .foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Add a running app to the override list")
    }

    private struct RunningApp {
        let bundleID: String
        let name: String
    }

    private var runningApps: [RunningApp] {
        let ownBundleID = Bundle.main.bundleIdentifier
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && !$0.isTerminated }
            .compactMap { app -> RunningApp? in
                guard let bundleID = app.bundleIdentifier, bundleID != ownBundleID else { return nil }
                return RunningApp(bundleID: bundleID, name: app.localizedName ?? bundleID)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    // MARK: - Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: loginItemBinding) {
                Text("Launch at login")
                    .font(.callout)
            }
            .toggleStyle(.checkbox)
            .controlSize(.small)

            Toggle(isOn: restoreOnQuitBinding) {
                Text("Restore previous keyboard mode on quit")
                    .font(.callout)
            }
            .toggleStyle(.checkbox)
            .controlSize(.small)

            if let error = loginItems.lastError {
                Text("Login item error: \(error)")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var loginItemBinding: Binding<Bool> {
        Binding(
            get: { loginItems.isEnabled },
            set: { loginItems.setEnabled($0) }
        )
    }

    private var restoreOnQuitBinding: Binding<Bool> {
        Binding(
            get: { rules.restoreOnQuit },
            set: { rules.restoreOnQuit = $0 }
        )
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Text("v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?")")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
            Button("Quit FunctionRows") {
                NSApplication.shared.terminate(nil)
            }
            .controlSize(.small)
        }
    }
}
