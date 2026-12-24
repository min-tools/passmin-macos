import SwiftUI

struct Output: View {
    @ObservedObject var session: Session
    @EnvironmentObject private var store: ProStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(session.generator.kind.rawValue).font(.headline)
                Spacer()
                if !session.result.isEmpty {
                    if let strength = session.generator.strength {
                        Text((strength.label.map { "\($0) · " } ?? "") + "\(strength.bits) bits")
                            .fontWeight(.medium)
                            .accessibilityLabel((strength.label.map { "Strength: \($0), " } ?? "") + "\(strength.bits) bits of entropy")
                            .help("More bits mean a less predictable result. For passphrases, only the words count.")
                        if session.revealed { Divider().frame(height: 13) }
                    }
                    if session.revealed {
                        Text(session.generator.kind == .pin ? "\(session.result.count) digits" : "\(session.result.count) characters")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if !session.result.isEmpty {
                displayedResult
                    .font(.system(size: 21, weight: .medium, design: .monospaced))
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .privacySensitive()
                HStack {
                    Button { session.revealed.toggle() } label: {
                        Label(session.revealed ? "Hide" : "Reveal", systemImage: session.revealed ? "eye.slash" : "eye")
                    }
                    Text("⌘Y").foregroundStyle(.tertiary).accessibilityHidden(true)
                    Spacer()
                    Text("⌘C").foregroundStyle(.tertiary).accessibilityHidden(true)
                    Button { store.copyResult(from: session) } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!store.canCopyResult(from: session))
                }
                .fontWeight(.semibold)
            } else {
                Text(session.generationError.isEmpty ? "Generate a new result when you’re ready." : session.generationError)
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .card(18)
    }

    /// Only the displayed text gets color. Copy always uses the original string.
    private var displayedResult: Text {
        guard session.revealed else { return Text(verbatim: "••••••••••••") }
        guard session.generator.kind != .pin else { return Text(verbatim: session.result) }
        let digit = colorScheme == .dark ? Color.cyan : Color(red: 0, green: 0.34, blue: 0.72)
        let symbol = colorScheme == .dark ? Color.orange : Color(red: 0.66, green: 0.25, blue: 0)
        var result = AttributedString(session.result)
        for index in result.characters.indices {
            let character = result.characters[index]
            if character.isNumber {
                result[index...index].foregroundColor = digit
            } else if character.isPunctuation || character.isSymbol {
                result[index...index].foregroundColor = symbol
            }
        }
        return Text(result)
    }
}
