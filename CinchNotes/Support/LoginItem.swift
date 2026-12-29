import OSLog
import Observation
import ServiceManagement

/// Launch at login. macOS owns the setting, so it is read from the system instead of being stored here.
@Observable
final class LoginItem {
    private(set) var status = SMAppService.mainApp.status
    private(set) var changeFailed = false

    var isEnabled: Bool { status == .enabled }
    var needsApproval: Bool { status == .requiresApproval }

    /// Picks up changes made in System Settings.
    func refresh() {
        status = SMAppService.mainApp.status
        changeFailed = false
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            changeFailed = false
        } catch {
            changeFailed = true
            Logger.notes.error("Changing launch at login failed: \(error)")
        }
        status = SMAppService.mainApp.status
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
