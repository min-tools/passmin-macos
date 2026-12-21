import Foundation

enum OutputKind: String, Codable, CaseIterable, Identifiable {
    case words = "Passphrase", characters = "Password", pin = "PIN"
    var id: Self { self }
}

enum GenerationError: String, LocalizedError {
    case words = "The bundled word list is missing or incomplete."
    case classes = "Choose at least one character set."
    case excluded = "One of the selected character sets is empty. Allow more characters or turn off that set."
    case singleCharacter = "Allow at least two different characters. Otherwise every password would be identical."
    case length = "Choose a length in the supported range."
    var errorDescription: String? { rawValue }
}

enum WordList {
    // Each line starts with a five-digit dice roll. Keep only the word.
    static let words: [String] = {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: "eff_large_wordlist", withExtension: "txt"),
              let data = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        let words = data.split(whereSeparator: \.isNewline).compactMap { line -> String? in
            let parts = line.split(whereSeparator: \.isWhitespace)
            return parts.count == 2 ? String(parts[1]) : nil
        }
        guard words.count == 7776, Set(words).count == words.count else { return [] }
        return words
    }()
}

struct Generator: Codable, Equatable {
    static let wordCounts = 4...16
    static let passwordLengths = 8...32
    static let pinLengths = 4...16

    var kind = OutputKind.words
    var wordCount = 6
    var separator = " "
    var capitalize = false
    // Earlier preferences omit this option, which defaults to off.
    var includeDigit: Bool?
    var length = 20
    var pinLength = 6
    var uppercase = true
    var lowercase = true
    var digits = true
    var symbols = true
    var avoidSimilar = true
    var allowedSymbols = "!@#$%&*+-=?_"
    var exclude = ""

    /// Deduplicate symbols so repeats do not make a character more likely.
    private func groups() throws -> [[Character]] {
        var sets: [String] = []
        if uppercase { sets.append("ABCDEFGHIJKLMNOPQRSTUVWXYZ") }
        if lowercase { sets.append("abcdefghijklmnopqrstuvwxyz") }
        if digits { sets.append("0123456789") }
        if symbols {
            let punctuation = allowedSymbols.filter { character in
                guard let code = character.asciiValue else { return false }
                return (33...126).contains(code) && !character.isLetter && !character.isNumber
            }
            sets.append(punctuation)
        }
        guard !sets.isEmpty else { throw GenerationError.classes }
        let blocked = Set(exclude + (avoidSimilar ? "Il1O0o|" : ""))
        let result = sets.map { Array(Set($0).subtracting(blocked)) }
        guard result.allSatisfy({ !$0.isEmpty }) else { throw GenerationError.excluded }
        return result
    }

    /// Estimate randomness from the settings. Only the words count toward passphrase strength.
    var strength: (label: String?, bits: Int)? {
        let entropy: Double
        switch kind {
        case .words:
            guard Self.wordCounts.contains(wordCount), !WordList.words.isEmpty else { return nil }
            entropy = Double(wordCount) * log2(Double(WordList.words.count))
        case .pin:
            guard Self.pinLengths.contains(pinLength) else { return nil }
            return (nil, Int((Double(pinLength) * log2(10.0)).rounded()))
        case .characters:
            guard Self.passwordLengths.contains(length), let sets = try? groups() else { return nil }
            let poolSize = sets.reduce(0) { $0 + $1.count }
            guard poolSize > 1 else { return nil }
            // For each required set, subtract the strings that omit it. The four sets are disjoint.
            func validCount(_ size: Int, requiring remaining: ArraySlice<[Character]>) -> Double {
                guard let set = remaining.first else { return pow(Double(size), Double(length)) }
                let rest = remaining.dropFirst()
                return validCount(size, requiring: rest) - validCount(size - set.count, requiring: rest)
            }
            entropy = log2(validCount(poolSize, requiring: sets[...]))
        }

        let bits = Int(entropy.rounded())
        switch bits {
        case ..<40: return ("Weak", bits)
        case ..<64: return ("Fair", bits)
        case ..<100: return ("Strong", bits)
        default: return ("Very strong", bits)
        }
    }

    /// Swift uses the system random generator for each choice.
    func generate() throws -> String {
        switch kind {
        case .words:
            guard Self.wordCounts.contains(wordCount) else { throw GenerationError.length }
            guard !WordList.words.isEmpty else { throw GenerationError.words }
            let phrase = (0..<wordCount).map { _ in
                let word = WordList.words.randomElement()!
                return capitalize ? word.prefix(1).uppercased() + word.dropFirst() : word
            }.joined(separator: separator)
            return includeDigit == true ? phrase + String(Int.random(in: 0...9)) : phrase
        case .characters:
            guard Self.passwordLengths.contains(length) else { throw GenerationError.length }
            let sets = try groups()
            let pool = sets.flatMap { $0 }
            guard pool.count > 1 else { throw GenerationError.singleCharacter }
            // Retry the whole password so every valid combination has the same chance.
            while true {
                let result = (0..<length).map { _ in pool.randomElement()! }
                let used = Set(result)
                if sets.allSatisfy({ !used.isDisjoint(with: $0) }) { return String(result) }
            }
        case .pin:
            guard Self.pinLengths.contains(pinLength) else { throw GenerationError.length }
            return (0..<pinLength).map { _ in String(Int.random(in: 0...9)) }.joined()
        }
    }
}
