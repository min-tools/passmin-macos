import XCTest
@testable import PassminApp

final class ConverterTests: XCTestCase {
    func testServiceNameBreakdown() {
        let pad = Keypad("GitHub")
        XCTAssertEqual(pad.digits, "448482")
        XCTAssertEqual(Ingredient.first.value(pad), "44")
        XCTAssertEqual(Ingredient.sum.value(pad), "30")
        XCTAssertEqual(Ingredient.last.value(pad), "82")
        XCTAssertEqual(Ingredient.reverse.value(pad), "284844")
        XCTAssertEqual(Ingredient.total.value(pad), "67")
        XCTAssertEqual(Ingredient.alphabet.value(pad), "7-9-20-8-21-2")
        XCTAssertEqual(Ingredient.count.value(pad), "6")
        XCTAssertEqual(Ingredient.ends.value(pad), "GB")
        XCTAssertEqual(Ingredient.vowels.value(pad), "2")
        XCTAssertEqual(Ingredient.consonants.value(pad), "4")
    }

    func testKeypadMappingForAllLettersAndMixedInput() {
        let all = Keypad("abcdefghijklmnopqrstuvwxyz")
        XCTAssertEqual(all.digits, "22233344455566677778889999")
        XCTAssertEqual(all.sum, 148)
        XCTAssertEqual(Keypad(" g_i-T🙂 H9uB\n").digits, "448482")
        XCTAssertEqual(Keypad("Abc").digits, Keypad("CBA").digits)
    }

    func testEmptyAndSingleLetter() {
        for item in Ingredient.allCases {
            XCTAssertEqual(item.value(Keypad("123 _-")), "")
        }
        let single = Keypad("W")
        XCTAssertEqual(Ingredient.first.value(single), "9")
        XCTAssertEqual(Ingredient.last.value(single), "9")
        XCTAssertEqual(Ingredient.ends.value(single), "W")
        XCTAssertEqual(Ingredient.vowels.value(single), "0")
    }
}
