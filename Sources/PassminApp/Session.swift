import SwiftUI

enum Tool: String, Codable, CaseIterable, Identifiable {
    case generator = "Generator", converter = "Converter"
    var id: Self { self }

    /// Read the old Calculator name so the rename to Converter keeps saved settings intact.
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let name = try container.decode(String.self)
        if name == "Calculator" { self = .converter }
        else if let tool = Self(rawValue: name) { self = tool }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown tool") }
    }

    var symbol: String {
        switch self {
        case .generator: return "dice"
        case .converter: return "circle.grid.3x3.fill"
        }
    }
}

protocol PreferenceStore {
    func data(forKey key: String) -> Data?
    func set(_ value: Any?, forKey key: String)
}

extension UserDefaults: PreferenceStore {}

/// Only UI choices belong here. Generated values and service names stay in the session.
private struct Preferences: Codable, Equatable {
    static let key = "PassminPreferences"
    var tool = Tool.generator
    var generator = Generator()
    var revealed = Set<OutputKind>()
}

@MainActor
final class Session: ObservableObject {
    @Published var service = ""
    @Published private(set) var result = ""
    @Published private(set) var generationError = ""
    @Published var copyFailed = false
    @Published var copied = false
    @Published var sessionID = UUID()

    private let clipboard: TemporaryClipboard
    private let defaults: PreferenceStore

    @Published private var preferences: Preferences {
        didSet {
            guard preferences != oldValue else { return }
            if let data = try? JSONEncoder().encode(preferences) {
                defaults.set(data, forKey: Preferences.key)
            }
            // Revealing or hiding the current value must never replace it.
            if generator != oldValue.generator || (tool != oldValue.tool && tool == .generator && result.isEmpty) {
                generate()
            }
        }
    }

    var tool: Tool {
        get { preferences.tool }
        set { preferences.tool = newValue }
    }

    var keypad: Keypad? {
        let pad = Keypad(service)
        return pad.letters.isEmpty ? nil : pad
    }

    var generator: Generator {
        get { preferences.generator }
        set { preferences.generator = newValue }
    }

    var revealed: Bool {
        get { preferences.revealed.contains(generator.kind) }
        set {
            let kind = generator.kind
            if newValue {
                preferences.revealed.insert(kind)
            } else {
                preferences.revealed.remove(kind)
            }
        }
    }

    /// Restore settings and start with a fresh result if the generator opens first.
    init(clipboard: TemporaryClipboard? = nil, defaults: PreferenceStore = UserDefaults.standard) {
        self.clipboard = clipboard ?? TemporaryClipboard(board: NSPasteboard.general)
        self.defaults = defaults
        var restored = defaults.data(forKey: Preferences.key)
            .flatMap { try? JSONDecoder().decode(Preferences.self, from: $0) } ?? Preferences()
        // Earlier builds allowed passwords up to 128 characters and PINs up to 24 digits.
        restored.generator.length = min(restored.generator.length, Generator.passwordLengths.upperBound)
        restored.generator.pinLength = min(restored.generator.pinLength, Generator.pinLengths.upperBound)
        preferences = restored
        if tool == .generator { generate() }
    }

    /// Switch from Converter in one update so only the requested mode generates a result.
    func selectGeneratorMode(_ kind: OutputKind) {
        var next = preferences
        next.tool = .generator
        next.generator.kind = kind
        preferences = next
    }

    /// Clear the previous result if the new options cannot produce a valid one.
    func generate() {
        do {
            result = try generator.generate()
            generationError = ""
        } catch {
            result = ""
            generationError = error.localizedDescription
        }
    }

    /// Show copy feedback until the clipboard timer expires.
    @discardableResult
    func copy(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        copied = clipboard.write(text) { [weak self] in self?.copied = false }
        copyFailed = !copied
        return copied
    }

    /// Discard session data while retaining the user's choices for the next result.
    func clear() {
        clipboard.clear()
        service = ""
        result = ""
        generationError = ""
        copied = false
        copyFailed = false
        sessionID = UUID()
    }
}

@MainActor
protocol CopyDestination {
    var changeCount: Int { get }
    func writePrivateCopy(_ text: String) -> Bool
    @discardableResult func clearContents() -> Int
}

extension NSPasteboard: CopyDestination {
    /// Keep the copy only on your Mac. Clipboard managers can choose to honor these privacy flags.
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
