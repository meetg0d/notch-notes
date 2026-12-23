import Foundation
import os
import ServiceManagement

/// Whether macOS opens the app when you log in.
enum LoginItem {
    private static let log = Logger(subsystem: "com.ozzy.notchnotes", category: "login")

    static let isAvailable = isLasting(Bundle.main.bundlePath)

    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            log.error("Could not change the login item: \(error.localizedDescription)")
        }
        // Someone who once switched it off in System Settings has to switch it back on there.
        if enabled, SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    /// macOS remembers where the app is. A disk image gets ejected, and a download that was never moved to
    /// Applications runs from a temporary path, so neither can be opened at the next login.
    static func isLasting(_ path: String) -> Bool {
        !path.hasPrefix("/Volumes/") && !path.contains("/AppTranslocation/")
    }
}
