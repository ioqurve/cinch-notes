import SwiftUI

struct SettingsMenu: View {
    @Environment(LoginItem.self) private var loginItem

    var body: some View {
        Menu("Settings", systemImage: "gearshape") {
            Toggle("Launch at Login", isOn: launchAtLogin)
            if loginItem.needsApproval {
                Button("Allow in System Settings…", action: loginItem.openSystemSettings)
            }
            Divider()
            Button("Quit Cinch Notes") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .labelStyle(.iconOnly)
        .menuStyle(.button)
        .menuIndicator(.hidden)
        // Matches the other header buttons. A menu's label ignores foregroundStyle.
        .tint(.secondary)
        .fixedSize()
        .help("Settings")
    }

    private var launchAtLogin: Binding<Bool> {
        Binding {
            loginItem.isEnabled
        } set: {
            loginItem.setEnabled($0)
        }
    }
}
