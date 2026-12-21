import XCTest
@testable import PassminApp

final class GeneratorTests: XCTestCase {
    func testStrengthCountsRandomChoicesOnly() throws {
        var generator = Generator()
        XCTAssertEqual(generator.strength?.bits, 78)
        XCTAssertEqual(generator.strength?.label, "Strong")
        generator.capitalize = true
        generator.separator = ""
        XCTAssertEqual(generator.strength?.bits, 78)
        generator.wordCount = 16
        XCTAssertEqual(generator.strength?.bits, 207)
        generator.kind = .pin
        for (digits, bits) in [(4, 13), (6, 20), (16, 53)] {
            generator.pinLength = digits
            XCTAssertEqual(generator.strength?.bits, bits)
            XCTAssertNil(generator.strength?.label)
        }
    }

    func testPasswordStrengthUsesAllowedCharactersAndRequiredSets() {
        var generator = Generator(kind: .characters, length: 8, uppercase: false, lowercase: false,
                                  avoidSimilar: false, allowedSymbols: "!!!")
        // Of 11^8 possible strings, exclude 10^8 all-digit strings and one all-symbol string.
        XCTAssertEqual(generator.strength?.bits, 27)
        generator.length = 9
        XCTAssertEqual(generator.strength?.bits, 30)
        generator.symbols = false
        XCTAssertEqual(generator.strength?.bits, 30)
        generator.avoidSimilar = true
        XCTAssertEqual(generator.strength?.bits, 27)
        generator.exclude = "234567"
        XCTAssertEqual(generator.strength?.bits, 9)
        generator.exclude = "2345678"
        XCTAssertNil(generator.strength)
        generator.exclude = "23456789"
        XCTAssertNil(generator.strength)
    }

    func testSmallPasswordPoolsRequireEverySet() throws {
        // Just one digit and one symbol remain, so 254 of the 256 strings are valid.
        let generator = Generator(kind: .characters, length: 8, uppercase: false, lowercase: false,
                                  allowedSymbols: "!", exclude: "2345678")
        XCTAssertEqual(generator.strength?.bits, 8)
        for _ in 0..<20 {
            XCTAssertEqual(Set(try generator.generate()), Set("9!"))
        }
    }

    func testBundledWordListAndDefaultPhrase() throws {
        let words = Set(WordList.words)
        XCTAssertEqual(words.count, 7776)
        let generator = Generator()
        XCTAssertEqual(generator.separator, " ")
        let result = try generator.generate().split(separator: " ")
        XCTAssertEqual(result.count, 6)
        XCTAssertTrue(result.allSatisfy { words.contains(String($0)) })
    }

    func testCustomPhrase() throws {
        var generator = Generator(separator: ".", capitalize: true)
        for count in [4, 12, 16] {
            generator.wordCount = count
            let words = try generator.generate().split(separator: ".")
            XCTAssertEqual(words.count, count)
            XCTAssertTrue(words.allSatisfy { $0.first?.isUppercase == true })
        }
    }

    func testPassphraseDigitKeepsWordCountAndEstimate() throws {
        let words = Set(WordList.words)
        var generator = Generator(separator: "_", capitalize: true)
        let bits = generator.strength?.bits
        generator.includeDigit = true
        let phrase = try generator.generate()
        XCTAssertTrue(phrase.last?.isNumber == true)
        let parts = phrase.dropLast().split(separator: "_")
        XCTAssertEqual(parts.count, generator.wordCount)
        XCTAssertTrue(parts.allSatisfy { $0.first?.isUppercase == true && words.contains($0.lowercased()) })
        XCTAssertEqual(generator.strength?.bits, bits)
        generator.includeDigit = false
        XCTAssertFalse(try generator.generate().contains(where: \.isNumber))
    }

    func testPasswordsRespectEveryEnabledSetAndExclusions() throws {
        var generator = Generator(kind: .characters, allowedSymbols: "!!+aa5", exclude: "abcABC+")
        for length in [8, 20, 32] {
            generator.length = length
            for _ in 0..<20 {
                let password = try generator.generate()
                XCTAssertEqual(password.count, length)
                XCTAssertTrue(password.contains(where: \.isUppercase))
                XCTAssertTrue(password.contains(where: \.isLowercase))
                XCTAssertTrue(password.contains(where: \.isNumber))
                XCTAssertTrue(password.contains("!"))
                XCTAssertTrue(Set(password).isDisjoint(with: Set("abcABC+Il1O0o|")))
            }
        }
    }

    func testDisabledAndImpossibleSets() throws {
        var generator = Generator(kind: .characters, uppercase: false, lowercase: false, symbols: false)
        XCTAssertTrue(try generator.generate().allSatisfy(\.isNumber))
        generator.exclude = "0123456789"
        XCTAssertThrowsError(try generator.generate())
        generator.digits = false
        XCTAssertThrowsError(try generator.generate())
        generator.symbols = true
        generator.allowedSymbols = "abc123"
        XCTAssertThrowsError(try generator.generate())
    }

    func testPinsAndBounds() throws {
        var generator = Generator(kind: .pin)
        for length in [4, 6, 16] {
            generator.pinLength = length
            let pin = try generator.generate()
            XCTAssertEqual(pin.count, length)
            XCTAssertTrue(pin.allSatisfy { $0.isASCII && $0.isNumber })
        }
        for length in [3, 17, 24] {
            XCTAssertThrowsError(try Generator(kind: .pin, pinLength: length).generate())
        }
        for length in [7, 33, 128] {
            XCTAssertThrowsError(try Generator(kind: .characters, length: length).generate())
        }
        for count in [3, 17] {
            XCTAssertThrowsError(try Generator(wordCount: count).generate())
        }
    }
}
