import SwiftUI

extension View {
    /// Keep controls and calculated values legible in either system appearance.
    func card(_ padding: CGFloat) -> some View {
        self.padding(padding)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.8), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.primary.opacity(0.09), lineWidth: 1))
    }
}

struct Converter: View {
    @ObservedObject var session: Session

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            Text("Memory cues aren’t secret. Anyone who knows the service name gets the same digits.")
                .font(.callout).foregroundStyle(.secondary)
            serviceField
            if let pad = session.keypad {
                results(for: pad)
            }
        }
    }

    private var serviceField: some View {
        HStack(spacing: 10) {
            Image(systemName: "globe").foregroundStyle(.secondary)
            PassminTextField(placeholder: "Service name", text: $session.service, plain: true, focusOnAppear: true)
                .accessibilityLabel("Service name")
                .onChange(of: session.service) { _, value in
                    if value.count > 128 { session.service = String(value.prefix(128)) }
                }
            if !session.service.isEmpty {
                Button { session.service = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain).help("Clear service name").accessibilityLabel("Clear service name")
            }
        }
        .frame(height: 22)
        .card(13)
    }

    /// The summary and breakdown share one keypad calculation.
    private func results(for pad: Keypad) -> some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 0) {
                highlight(.first, for: pad, icon: "circle.grid.3x3")
                Divider().overlay(.white.opacity(0.22)).frame(height: 80)
                highlight(.sum, for: pad, icon: "sum")
            }
            .padding(.vertical, 21)
            .background(LinearGradient(colors: [
                Color(red: 0.29, green: 0.23, blue: 0.70), Color(red: 0.20, green: 0.33, blue: 0.71),
                Color(red: 0.025, green: 0.46, blue: 0.53)
            ], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 18))

            Text("Breakdown").font(.title3.bold())
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(Ingredient.allCases.dropFirst(2)) { item in
                    let value = item.value(pad)
                    Button { session.copy(value) } label: {
                        HStack(spacing: 8) {
                            Text(item.rawValue).foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            Text(value)
                                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                .lineLimit(1).truncationMode(.middle)
                            Image(systemName: "doc.on.doc").font(.caption).foregroundStyle(.tertiary)
                        }
                        .frame(height: 20)
                        .card(12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Copy \(value)")
                }
            }
            Text("Passmin maps A–Z to phone keypad digits and ignores spaces, numbers and punctuation.")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    /// Each summary value copies independently.
    private func highlight(_ metric: Ingredient, for pad: Keypad, icon: String) -> some View {
        let value = metric.value(pad)
        return Button { session.copy(value) } label: {
            VStack(spacing: 5) {
                Label(metric.rawValue, systemImage: icon).font(.headline).opacity(0.88)
                Text(value)
                    .font(.system(size: 49, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).help("Copy \(metric.rawValue.lowercased())")
    }
}
