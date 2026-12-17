import ServiceManagement

/// Launch-at-login via SMAppService. Status reads are synchronous, so the
/// status-item menu can show a live checkmark.
final class AutoLaunch: LoginItem {
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func set(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
