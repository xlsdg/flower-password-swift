import AppKit
import ApplicationServices

/// Reads the active tab's URL from a known browser. Safari and Chromium
/// browsers answer Apple Events (the system asks the user once per browser);
/// Gecko browsers have no scripting dictionary, so their accessibility tree
/// is read instead, only when Accessibility is already granted.
enum BrowserURLReader {
    private enum Source {
        case appleEvent(String)
        case accessibility
    }

    private static let safari = "get URL of front document"
    private static let chromium = "get URL of active tab of front window"

    private static let sources: [String: Source] = [
        "com.apple.Safari": .appleEvent(safari),
        "com.apple.SafariTechnologyPreview": .appleEvent(safari),
        "com.google.Chrome": .appleEvent(chromium),
        "com.google.Chrome.beta": .appleEvent(chromium),
        "com.google.Chrome.dev": .appleEvent(chromium),
        "com.google.Chrome.canary": .appleEvent(chromium),
        "org.chromium.Chromium": .appleEvent(chromium),
        "com.microsoft.edgemac": .appleEvent(chromium),
        "com.brave.Browser": .appleEvent(chromium),
        "com.vivaldi.Vivaldi": .appleEvent(chromium),
        "com.operasoftware.Opera": .appleEvent(chromium),
        "company.thebrowser.Browser": .appleEvent(chromium),
        "org.mozilla.firefox": .accessibility,
        "org.mozilla.firefoxdeveloperedition": .accessibility,
        "org.mozilla.nightly": .accessibility,
        "app.zen-browser.zen": .accessibility,
        "io.gitlab.librewolf-community": .accessibility,
    ]

    private static let budgetSeconds: TimeInterval = 0.3

    /// Runs synchronously before the panel activates: a first-use Automation
    /// prompt would otherwise take key status and dismiss the panel.
    static func activeTabURL(of app: NSRunningApplication?) -> String? {
        let budget = TimeBudget(seconds: budgetSeconds)
        guard let app, let bundleID = app.bundleIdentifier, let source = sources[bundleID]
        else { return nil }
        switch source {
        case .appleEvent(let command):
            return runAppleScript(command, bundleID: bundleID, budget: budget)
        case .accessibility:
            return webAreaURL(pid: app.processIdentifier, budget: budget)
        }
    }

    private static func runAppleScript(_ command: String, bundleID: String, budget: TimeBudget) -> String? {
        // Blocks until the user answers a first-use prompt; the script's own
        // timeout would otherwise expire and leave the prompt over the panel.
        guard let target = NSAppleEventDescriptor(bundleIdentifier: bundleID).aeDesc,
            AEDeterminePermissionToAutomateTarget(target, typeWildCard, typeWildCard, true) == noErr
        else { return nil }
        // Compiled per call so the script's timeout tracks what is left of the
        // shared budget.
        let remaining = budget.remaining
        guard remaining > 0 else { return nil }
        let source = """
            with timeout of \(String(format: "%.3f", remaining)) seconds
                tell application id "\(bundleID)" to \(command)
            end timeout
            """
        guard let script = NSAppleScript(source: source) else { return nil }
        var error: NSDictionary?
        return script.executeAndReturnError(&error).stringValue
    }

    /// Breadth-first search of the focused window for the first web area,
    /// whose AXURL is the active tab's full URL (the address bar drops the
    /// scheme and shows typed text while editing). Gecko builds the web
    /// content tree only once AXEnhancedUserInterface is set, and asynchronously,
    /// so the first read after a browser launch polls briefly.
    private static func webAreaURL(pid: pid_t, budget: TimeBudget) -> String? {
        guard AXIsProcessTrusted() else { return nil }
        let app = AXUIElementCreateApplication(pid)
        applyTimeout(app, budget: budget)
        AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        // A browser without a focused window (settings, downloads, no tab yet)
        // has no tree to wait for; polling would only block the panel.
        guard attribute(app, kAXFocusedWindowAttribute) != nil else { return nil }
        while !budget.isExpired {
            applyTimeout(app, budget: budget)
            if let url = firstWebAreaURL(app, budget: budget) { return url }
            guard attribute(app, kAXFocusedWindowAttribute) != nil else { return nil }
            usleep(useconds_t(min(0.02, budget.remaining) * 1_000_000))
        }
        return nil
    }

    private static func applyTimeout(_ element: AXUIElement, budget: TimeBudget) {
        AXUIElementSetMessagingTimeout(element, Float(min(0.2, max(0.01, budget.remaining))))
    }

    private static func firstWebAreaURL(_ app: AXUIElement, budget: TimeBudget) -> String? {
        guard let window = attribute(app, kAXFocusedWindowAttribute) else { return nil }
        applyTimeout(window as! AXUIElement, budget: budget)
        // ponytail: node cap bounds a pathological tree; the web area sits ~5 levels deep.
        var queue = [window as! AXUIElement]
        var index = 0
        while index < queue.count, index < 2000, !budget.isExpired {
            let element = queue[index]
            index += 1
            // The timeout is set on the element queried, not assumed inherited.
            applyTimeout(element, budget: budget)
            if attribute(element, kAXRoleAttribute) as? String == "AXWebArea" {
                return (attribute(element, kAXURLAttribute) as? URL)?.absoluteString
            }
            queue += attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
        }
        return nil
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value
    }
}

/// Monotonic time budget for one browser read.
private struct TimeBudget {
    private let deadline: ContinuousClock.Instant

    init(seconds: TimeInterval) {
        deadline = ContinuousClock.now.advanced(by: .seconds(seconds))
    }

    var remaining: TimeInterval {
        let components = (deadline - ContinuousClock.now).components
        return max(0, Double(components.seconds) + Double(components.attoseconds) / 1e18)
    }

    var isExpired: Bool { remaining <= 0 }
}
