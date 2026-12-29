import Foundation

@testable import FlowerPasswordDomain

@MainActor
final class FakeClipboardStore: ClipboardStore {
    private(set) var changeCount = 0
    private(set) var text: String?
    /// When false the system refuses the concealed-text write.
    var writeSucceeds = true

    func replaceWithConcealedText(_ text: String) -> Int? {
        changeCount += 1
        guard writeSucceeds else { return nil }
        self.text = text
        return changeCount
    }

    func clear() {
        text = nil
        changeCount += 1
    }

    /// Another app copying something.
    func externalCopy(_ text: String) {
        self.text = text
        changeCount += 1
    }
}

@MainActor
final class FakeClipboard: Clipboard {
    private(set) var copied: [String] = []
    /// When false the system refuses the write.
    var succeeds = true
    func copy(_ text: String) -> Bool {
        guard succeeds else { return false }
        copied.append(text)
        return true
    }
}

@MainActor
final class FakeTyper: AutoTyper {
    var trusted = true
    /// When false the typed text is not delivered.
    var delivers = true
    /// When false the request is cancelled and never reports a result.
    var completes = true
    private(set) var promptedChecks = 0
    private(set) var typed: [String] = []

    func isTrusted(prompt: Bool) -> Bool {
        if prompt { promptedChecks += 1 }
        return trusted
    }

    func type(_ text: String, completion: @escaping @MainActor (Bool) -> Void) {
        guard completes else { return }
        if delivers {
            typed.append(text)
            completion(true)
        } else {
            completion(false)
        }
    }
}

@MainActor
final class FakeNotifier: DeliveryNotifier {
    private(set) var copiedCount = 0
    private(set) var copyFailedCount = 0
    private(set) var autoTypedCount = 0
    private(set) var permissionRequests = 0
    func passwordCopied() { copiedCount += 1 }
    func passwordCopyFailed() { copyFailedCount += 1 }
    func passwordAutoTyped() { autoTypedCount += 1 }
    func autoTypeNeedsPermission() { permissionRequests += 1 }
}

@MainActor
final class FakeRegistry: HotkeyRegistering {
    /// Shortcuts the system refuses.
    var refused: Set<ShortcutOption> = []
    private(set) var registered: [ShortcutOption] = []

    func register(_ shortcut: ShortcutOption) -> Bool {
        registered.append(shortcut)
        return !refused.contains(shortcut)
    }
}

@MainActor
func makeSettings() -> Settings {
    Settings(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!)
}
