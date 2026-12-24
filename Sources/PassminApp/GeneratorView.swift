import SwiftUI

struct GeneratorView: View {
    @ObservedObject var session: Session

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Picker("Generator mode", selection: $session.generator.kind) {
                ForEach(OutputKind.allCases) { kind in Text(kind.rawValue).tag(kind) }
            }.labelsHidden().pickerStyle(.segmented).controlSize(.large).fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 16) {
                switch session.generator.kind {
                case .words:
                    quantity("Words", $session.generator.wordCount, Generator.wordCounts)
                    Picker("Separator", selection: $session.generator.separator) {
                        Text("Hyphen").tag("-")
                        Text("Space").tag(" ")
                        Text("Period").tag(".")
                        Text("Underscore").tag("_")
                        Text("None").tag("")
                    }.pickerStyle(.segmented)
                    HStack(spacing: 18) {
                        Toggle("Capitalize each word", isOn: $session.generator.capitalize)
                        Toggle("Include a digit", isOn: Binding(
                            get: { session.generator.includeDigit ?? false },
                            set: { session.generator.includeDigit = $0 }
                        ))
                    }
                case .characters:
                    quantity("Length", $session.generator.length, Generator.passwordLengths)
                    HStack(spacing: 18) {
                        Toggle("A–Z", isOn: $session.generator.uppercase)
                        Toggle("a–z", isOn: $session.generator.lowercase)
                        Toggle("0–9", isOn: $session.generator.digits)
                        Toggle("Symbols", isOn: $session.generator.symbols)
                    }
                    if session.generator.symbols {
                        LabeledContent("Allowed symbols") {
                            PassminTextField(placeholder: "ASCII punctuation such as !@#", text: $session.generator.allowedSymbols)
                                .frame(width: 270)
                                .accessibilityLabel("Allowed symbols")
                                .help("Only ASCII punctuation is used. Repeating a symbol doesn’t make it more likely.")
                        }
                    }
                    LabeledContent("Exclude characters") {
                        PassminTextField(placeholder: "Optional", text: $session.generator.exclude)
                            .frame(width: 270)
                            .accessibilityLabel("Exclude characters")
                            .help("Passmin skips these characters in passwords. Excluding “A” still allows “a”.")
                    }
                    Toggle("Avoid look-alikes such as O, 0, I and 1", isOn: $session.generator.avoidSimilar)
                case .pin:
                    quantity("Digits", $session.generator.pinLength, Generator.pinLengths)
                    Text("PINs can start with zero.")
                        .fontWeight(.regular).foregroundStyle(.secondary)
                }
            }
            .fontWeight(.semibold)
            .card(18)
            HStack {
                Button { session.generate() } label: {
                    Label(session.result.isEmpty ? "Generate" : "Generate again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.borderedProminent)
                .fontWeight(.semibold)
                Text("⌘R").foregroundStyle(.secondary)
            }
            Output(session: session)
            if session.generator.kind == .words {
                Text("Passmin picks each word independently from EFF’s 7,776-word list. A word can appear more than once.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    /// Keep the slider and stepper in sync at whole-number intervals.
    private func quantity(_ label: String, _ amount: Binding<Int>, _ range: ClosedRange<Int>) -> some View {
        let bounds = Double(range.lowerBound)...Double(range.upperBound)
        let value = Binding(get: { Double(amount.wrappedValue) }, set: { amount.wrappedValue = Int($0.rounded()) })
        return HStack {
            Text(label)
            Slider(value: value, in: bounds, step: 1)
                .accessibilityLabel(label)
                .accessibilityValue(Text("\(amount.wrappedValue)"))
            Stepper("\(amount.wrappedValue)", value: amount, in: range).monospacedDigit().fixedSize()
        }
    }
}
