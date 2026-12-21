import Foundation

/// Map the A–Z letters in the uppercased name to phone keys 2–9.
struct Keypad {
    static let layout = Array("22233344455566677778889999")
    let letters: String
    let positions: [Int]
    let digits: String

    /// Normalize the name once so letter positions and keypad digits stay aligned.
    init(_ service: String) {
        let codes = service.uppercased().utf8.filter { (65...90).contains($0) }
        letters = String(decoding: codes, as: UTF8.self)
        positions = codes.map { Int($0) - 64 }
        digits = String(positions.map { Self.layout[$0 - 1] })
    }

    var sum: Int { digits.reduce(0) { $0 + ($1.wholeNumberValue ?? 0) } }
    var vowels: Int { letters.filter { "AEIOU".contains($0) }.count }
}

enum Ingredient: String, CaseIterable, Identifiable {
    case first = "First two digits", sum = "Digit sum", digits = "Keypad digits", last = "Last two digits"
    case reverse = "Reversed digits", count = "Letter count", letters = "Letters"
    case ends = "First and last letters", vowels = "Vowels", consonants = "Consonants"
    case alphabet = "Alphabet positions", total = "Alphabet sum"
    var id: Self { self }

    /// Return the full value for copying, even when the display truncates it.
    func value(_ pad: Keypad) -> String {
        guard !pad.letters.isEmpty else { return "" }
        switch self {
        case .first: return String(pad.digits.prefix(2))
        case .sum: return String(pad.sum)
        case .digits: return pad.digits
        case .last: return String(pad.digits.suffix(2))
        case .reverse: return String(pad.digits.reversed())
        case .count: return String(pad.letters.count)
        case .letters: return pad.letters
        case .ends: return pad.letters.count == 1 ? pad.letters : String(pad.letters.prefix(1) + pad.letters.suffix(1))
        case .vowels: return String(pad.vowels)
        case .consonants: return String(pad.letters.count - pad.vowels)
        case .alphabet: return pad.positions.map(String.init).joined(separator: "-")
        case .total: return String(pad.positions.reduce(0, +))
        }
    }
}
