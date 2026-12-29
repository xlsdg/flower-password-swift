/// System boundaries the Domain orchestrates. The app target supplies the
/// AppKit-backed implementations; tests supply fakes.

@MainActor
public protocol ClipboardStore: AnyObject {
    var changeCount: Int { get }
    /// Replaces the contents with one concealed text item; returns the new
    /// change count, or nil when the pasteboard refuses the write.
    func replaceWithConcealedText(_ text: String) -> Int?
    func clear()
}

@MainActor
public protocol Clipboard: AnyObject {
    /// Returns false when the pasteboard refuses the write.
    @discardableResult
    func copy(_ text: String) -> Bool
}

@MainActor
public protocol AutoTyper: AnyObject {
    func isTrusted(prompt: Bool) -> Bool
    /// Types into the app that had focus before the panel opened and reports
    /// whether typing succeeded. A newer request cancels an older one without
    /// calling its completion.
    func type(_ text: String, completion: @escaping @MainActor (Bool) -> Void)
}

@MainActor
public protocol DeliveryNotifier: AnyObject {
    func passwordCopied()
    func passwordCopyFailed()
    func passwordAutoTyped()
    func autoTypeNeedsPermission()
}

@MainActor
public protocol HotkeyRegistering: AnyObject {
    /// Returns false when the system refuses the shortcut (typically already taken).
    func register(_ shortcut: ShortcutOption) -> Bool
}
