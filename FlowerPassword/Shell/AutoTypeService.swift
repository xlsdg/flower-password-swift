import AppKit
import ApplicationServices
import Carbon.HIToolbox
import CoreGraphics

import FlowerPasswordDomain

/// Types a generated password directly into the text field that had focus
/// before the panel opened, bypassing the clipboard entirely. Requires
/// Accessibility permission (CGEvent posting is silently ignored otherwise).
final class AutoTypeService: AutoTyper {
    /// CGEvent's keyboardSetUnicodeString caps a single event's payload;
    /// long passwords are split into chunks of this size.
    private static let chunkSize = 20
    /// Gives the previously-frontmost app time to finish reactivating and
    /// restore keyboard focus before characters are injected.
    private static let activationDelay: TimeInterval = 0.15
    /// Bounds each Accessibility query during capture and verification.
    private static let axTimeout: Float = 0.2

    private var previousApp: NSRunningApplication?
    private var capturedElement: AXUIElement?
    private var pendingType: Task<Void, Never>?

    /// Call before the panel takes focus, so the app that had it can be
    /// reactivated later. Ignores the app itself (e.g. re-entrant shows).
    func capturePreviousApp() {
        guard let frontmost = NSWorkspace.shared.frontmostApplication,
            frontmost != NSRunningApplication.current
        else {
            previousApp = nil
            capturedElement = nil
            return
        }
        previousApp = frontmost
        capturedElement = Self.focusedElement(of: frontmost)
    }

    private static func focusedElement(of app: NSRunningApplication) -> AXUIElement? {
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, axTimeout)
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedUIElementAttribute as CFString, &value) == .success,
            let value
        else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private static func focusMatches(_ captured: AXUIElement, of app: NSRunningApplication) -> Bool {
        guard let current = focusedElement(of: app) else { return false }
        return CFEqual(captured, current)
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
        guard let app = previousApp, let captured = capturedElement, !text.isEmpty else {
            fallback()
            return
        }
        app.activate()
        pendingType = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.activationDelay))
            // A newer type() superseded this one; its own path decides delivery.
            if Task.isCancelled { return }
            let canType = AutoTypeGuard.canType(
                targetIsActive: app.isActive,
                targetIsFrontmost: NSWorkspace.shared.frontmostApplication == app,
                focusMatchesTarget: Self.focusMatches(captured, of: app),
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
