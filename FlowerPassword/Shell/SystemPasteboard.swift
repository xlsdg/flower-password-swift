import AppKit

import FlowerPasswordDomain

final class SystemPasteboard: ClipboardStore {
    /// Marks the copied password as concealed (nspasteboard.org convention),
    /// so cooperating clipboard managers keep it out of their history.
    private static let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")

    private let pasteboard = NSPasteboard.general

    var changeCount: Int { pasteboard.changeCount }

    func replaceWithConcealedText(_ text: String) -> Int? {
        // One item published in one write, so text and hidden flag land together.
        let item = NSPasteboardItem()
        guard item.setString(text, forType: .string),
            item.setString("", forType: Self.concealedType)
        else { return nil }
        pasteboard.clearContents()
        guard pasteboard.writeObjects([item]) else { return nil }
        return pasteboard.changeCount
    }

    func clear() {
        pasteboard.clearContents()
    }
}
