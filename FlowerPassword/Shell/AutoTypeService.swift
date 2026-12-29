import AppKit
import ApplicationServices
import Carbon.HIToolbox
import CoreGraphics

import FlowerPasswordDomain

/// Types a generated password into the application that was frontmost before
/// the panel opened, bypassing the clipboard entirely. Requires Accessibility
/// permission (CGEvent posting is silently ignored otherwise).
///
/// Keystrokes follow the frontmost application, so the previous application is
/// the whole target. Fields are never captured or compared: focused-element
/// identity is not dependable across browsers (Chrome answers the first
/// Accessibility query of its lifetime with an error, and answers with a web
/// area rather than the field until its tree is live; Firefox enables its tree
/// only for clients it recognises), and the panel holds key status while it is
/// open, so the user cannot move focus elsewhere without dismissing it.
final class AutoTypeService: AutoTyper {
    /// CGEvent's keyboardSetUnicodeString caps a single event's payload;
    /// long passwords are split into chunks of this size.
    private static let chunkSize = 20
    /// Gives the previously-frontmost app time to finish reactivating and
    /// restore keyboard focus before characters are injected.
    private static let activationDelay: TimeInterval = 0.15

    private var previousApp: NSRunningApplication?
    private var pendingType: Task<Void, Never>?

    /// Call before the panel takes focus, so the app that had it can be
    /// reactivated later. Ignores the app itself (e.g. re-entrant shows).
    func capturePreviousApp() {
        guard let frontmost = NSWorkspace.shared.frontmostApplication,
            frontmost != NSRunningApplication.current
        else {
            previousApp = nil
            return
        }
        previousApp = frontmost
    }

    /// The process holding secure input, or nil when none is reported.
    private static func secureInputOwnerPID() -> Int32? {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        guard let pid = session?["kCGSSessionSecureInputPID"] as? Int else { return nil }
        return Int32(pid)
    }

    private static func isTrusted(prompt: Bool) -> Bool {
        // The literal value of kAXTrustedCheckOptionPrompt, a mutable C global Swift 6 rejects.
        let options = ["AXTrustedCheckOptionPrompt": prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func isTrusted(prompt: Bool) -> Bool {
        Self.isTrusted(prompt: prompt)
    }

    func type(
        _ text: String, fallback: @escaping @MainActor () -> Void,
        delivered: @escaping @MainActor () -> Void
    ) {
        pendingType?.cancel()
        pendingType = nil
        guard let app = previousApp, !text.isEmpty else {
            fallback()
            return
        }
        app.activate()
        pendingType = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.activationDelay))
            // A newer type() superseded this one; its own path decides delivery.
            if Task.isCancelled { return }
            let canType = AutoTypeGuard.canType(
                targetIsFrontmost: NSWorkspace.shared.frontmostApplication == app,
                secureInputEnabled: IsSecureEventInputEnabled(),
                secureInputOwnerPID: Self.secureInputOwnerPID(),
                targetPID: app.processIdentifier,
                trusted: Self.isTrusted(prompt: false))
            let typed = canType && Self.postKeystrokes(for: text)
            if typed { delivered() } else { fallback() }
        }
    }

    private static func postKeystrokes(for text: String) -> Bool {
        let source = CGEventSource(stateID: .combinedSessionState)
        let units = Array(text.utf16)
        for chunkStart in stride(from: 0, to: units.count, by: chunkSize) {
            let chunk = Array(units[chunkStart..<min(chunkStart + chunkSize, units.count)])
            guard post(chunk, source: source) else { return false }
        }
        return true
    }

    private static func post(_ chunk: [UInt16], source: CGEventSource?) -> Bool {
        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
        else { return false }
        keyDown.flags = []
        keyUp.flags = []
        keyDown.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
        keyUp.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        return true
    }
}
