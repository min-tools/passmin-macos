import SwiftUI

@MainActor
protocol CopyDestination {
    var changeCount: Int { get }
    func writePrivateCopy(_ text: String) -> Bool
    @discardableResult func clearContents() -> Int
}

extension NSPasteboard: CopyDestination {
    /// Keep the copy on this Mac. Clipboard managers can choose to honor these privacy flags.
    func writePrivateCopy(_ text: String) -> Bool {
        let item = NSPasteboardItem()
        guard item.setString(text, forType: .string),
              item.setData(Data(), forType: .init("org.nspasteboard.ConcealedType")),
              item.setData(Data(), forType: .init("org.nspasteboard.TransientType")) else { return false }
        prepareForNewContents(with: .currentHostOnly)
        return writeObjects([item])
    }
}

@MainActor
final class TemporaryClipboard {
    private var change: Int?
    private var timer: Task<Void, Never>?
    private let board: CopyDestination
    private let lifetime: Duration

    /// Tests supply an in-memory clipboard and a short timeout.
    init(board: CopyDestination, lifetime: Duration = .seconds(30)) {
        self.board = board
        self.lifetime = lifetime
    }

    /// Replace the previous timer so it cannot clear a more recent copy.
    func write(_ text: String, expired: @escaping () -> Void) -> Bool {
        clear()
        guard board.writePrivateCopy(text) else { return false }
        change = board.changeCount
        timer = Task { [weak self, lifetime] in
            try? await Task.sleep(for: lifetime)
            guard !Task.isCancelled else { return }
            self?.clear()
            expired()
        }
        return true
    }

    /// Clear the clipboard only if it still holds our last copy.
    func clear() {
        timer?.cancel()
        timer = nil
        if let change, board.changeCount == change { board.clearContents() }
        change = nil
    }
}
