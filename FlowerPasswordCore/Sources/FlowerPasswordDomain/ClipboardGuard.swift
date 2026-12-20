import Foundation

/// Copies a password and clears it after `clearDelay`. It compares the
/// pasteboard's change count instead of re-reading the text: if anything else
/// was copied in the meantime the count moved on and the pasteboard is left
/// alone, without ever reading other apps' clipboard data.
@MainActor
public final class ClipboardGuard: Clipboard {
    public static let defaultClearDelay: Duration = .seconds(10)

    private let pasteboard: ClipboardStore
    private let clearDelay: Duration
    private(set) var pendingClear: Task<Void, Never>?
    private var ownedChangeCount = -1

    public init(pasteboard: ClipboardStore, clearDelay: Duration = ClipboardGuard.defaultClearDelay) {
        self.pasteboard = pasteboard
        self.clearDelay = clearDelay
    }

    @discardableResult
    public func copy(_ text: String) -> Bool {
        pendingClear?.cancel()
        pendingClear = nil
        guard let newCount = pasteboard.replaceWithConcealedText(text) else {
            ownedChangeCount = -1
            return false
        }
        ownedChangeCount = newCount
        pendingClear = Task { [weak self, clearDelay] in
            try? await Task.sleep(for: clearDelay)
            guard !Task.isCancelled else { return }
            self?.clearIfStillOwned()
        }
        return true
    }

    /// Runs the pending clear now. The scheduled task dies with the process,
    /// so termination calls this to keep the promise.
    public func clearIfOwned() {
        pendingClear?.cancel()
        pendingClear = nil
        clearIfStillOwned()
    }

    private func clearIfStillOwned() {
        guard pasteboard.changeCount == ownedChangeCount else { return }
        pasteboard.clear()
    }
}
