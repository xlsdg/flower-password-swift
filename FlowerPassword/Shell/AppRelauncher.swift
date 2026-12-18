import AppKit

/// A detached shell waits for this process to exit before reopening the
/// app, so the new instance can register the global hotkey this one holds.
@MainActor
enum AppRelauncher {
    static func relaunch() {
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = [
            "-c", "while /bin/kill -0 \"$1\" 2>/dev/null; do /bin/sleep 0.2; done; /usr/bin/open \"$2\"",
            "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath,
        ]
        do {
            try helper.run()
        } catch {
            NSLog("Could not relaunch: %@", error.localizedDescription)
            return
        }
        NSApp.terminate(nil)
    }
}
