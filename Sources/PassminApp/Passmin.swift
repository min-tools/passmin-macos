import SwiftUI

/// Keep instructions and the bundled attribution available offline.
struct PassminHelp: View {
    @Environment(\.dismiss) private var dismiss

    static let credits: String = {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: "Credits", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else {
            return "Passmin couldn’t load the word list credits."
        }
        return text
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Passmin Help").font(.title2.bold())
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Use ⌥⌘1 for passphrases, ⌥⌘2 for passwords or ⌥⌘3 for PINs. These shortcuts work from either tool.")
                    Text("In Generator, press ⌘R for a new result. Changing modes or generator settings also replaces the result. Passmin keeps no history.")
                    Text("Press ⌘Y to reveal or hide the same result. Each mode remembers your choice, even after you quit.")
                    Text("⌘C copies selected text as usual, without a timer. In Generator, if nothing is selected, ⌘C copies the current result even when it’s hidden.")
                    Text("In Converter, enter a service name to see its phone keypad digits and their sum. Anyone who knows the name gets the same digits. Click a value to copy it.")
                    Text("Passmin clears copied results and Converter values after 30 seconds or when you quit, whichever comes first. You can paste repeatedly until then. Newer clipboard contents stay untouched.")
                    Text("The Mac App Store trial lasts 30 days from the original download. After that, you get one free copy per day across all three generator modes. Only successful copies count. Copying again before local midnight requires Pro, even for the same result. Converter copies are unlimited.")
                    Text("⇧⌘K clears the result, service name and Passmin’s clipboard copy. It keeps your settings and leaves the daily limit unchanged.")
                    Text("Word list credits").font(.headline)
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Self.credits.split(separator: "\n"), id: \.self) { line in
                            if line.hasPrefix("https://"), let url = URL(string: String(line)) {
                                Link(String(line), destination: url)
                            } else {
                                Text(verbatim: String(line))
                            }
                        }
                    }
                    .font(.callout)
                    .textSelection(.enabled)
                }
            }
            Button("OK") { dismiss() }
                .keyboardShortcut(.defaultAction)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(24)
        .frame(width: 520, height: 460)
    }
}
