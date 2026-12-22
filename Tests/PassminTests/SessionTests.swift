import XCTest
@testable import PassminApp

/// Keep tests off the workstation's pasteboard.
@MainActor
final class MemoryBoard: CopyDestination {
    var changeCount = 0
    var value: String?
    var canWrite = true

    func writePrivateCopy(_ text: String) -> Bool {
        guard canWrite else { return false }
        value = text
        changeCount += 1
        return true
    }

    func clearContents() -> Int {
        value = nil
        changeCount += 1
        return changeCount
    }
}

final class MemoryPreferences: PreferenceStore {
    var values = [String: Data]()
    func data(forKey key: String) -> Data? { values[key] }
    func set(_ value: Any?, forKey key: String) { values[key] = value as? Data }
}

@MainActor
final class SessionTests: XCTestCase {
    private func makeSession(_ defaults: MemoryPreferences) -> Session {
        Session(clipboard: TemporaryClipboard(board: MemoryBoard()), defaults: defaults)
    }

    func testFirstLaunchUsesSpacesAndRestoresASavedHyphen() async {
        let defaults = MemoryPreferences()
        let session = makeSession(defaults)
        XCTAssertEqual(session.generator.separator, " ")
        XCTAssertEqual(session.result.split(separator: " ").count, 6)

        session.generator.separator = "-"
        let reopened = makeSession(defaults)
        XCTAssertEqual(reopened.generator.separator, "-")
        XCTAssertFalse(reopened.result.contains(" "))
    }

    func testRestoresLegacyToolNameAndSavesConverter() async throws {
        let tool = try JSONDecoder().decode(Tool.self, from: Data(#""Calculator""#.utf8))
        XCTAssertEqual(tool, .converter)
        XCTAssertEqual(try JSONEncoder().encode(tool), Data(#""Converter""#.utf8))
    }

    func testPassphraseDigitDefaultsOffAndPersists() async {
        let defaults = MemoryPreferences()
        let session = makeSession(defaults)
        session.generator.wordCount = 8
        let reopened = makeSession(defaults)
        XCTAssertEqual(reopened.generator.wordCount, 8)
        XCTAssertFalse(reopened.result.contains(where: \.isNumber))
        reopened.generator.includeDigit = true
        XCTAssertTrue(reopened.result.last?.isNumber == true)
        XCTAssertTrue(makeSession(defaults).result.last?.isNumber == true)
    }

    func testConverterRemembersTheToolButStartsWithAnEmptyService() async {
        let defaults = MemoryPreferences()
        let session = makeSession(defaults)
        XCTAssertEqual(Tool.allCases, [.generator, .converter])
        XCTAssertEqual(session.tool, .generator)
        XCTAssertFalse(session.result.isEmpty)
        XCTAssertFalse(session.revealed)
        session.tool = .converter
        XCTAssertTrue(session.service.isEmpty)
        XCTAssertNil(session.keypad)
        session.service = " 123-! "
        XCTAssertNil(session.keypad)
        session.service = "A1"
        XCTAssertEqual(session.keypad?.digits, "2")
        session.service = ""
        XCTAssertNil(session.keypad)
        session.service = "Mail"
        XCTAssertNil(makeSession(defaults).keypad)
        session.clear()
        XCTAssertNil(session.keypad)
        let reopened = makeSession(defaults)
        XCTAssertEqual(reopened.tool, .converter)
        XCTAssertTrue(reopened.service.isEmpty)
        reopened.tool = .generator
        XCTAssertFalse(reopened.result.isEmpty)
    }

    func testModeShortcutsFromConverterAndGenerator() async {
        let defaults = MemoryPreferences()
        let session = makeSession(defaults)
        session.service = "Velora"
        for kind in OutputKind.allCases {
            session.tool = .converter
            session.selectGeneratorMode(kind)
            XCTAssertEqual(session.tool, .generator)
            XCTAssertEqual(session.generator.kind, kind)
            XCTAssertEqual(session.service, "Velora")
            XCTAssertFalse(session.result.isEmpty)

            let original = session.result
            session.selectGeneratorMode(kind)
            XCTAssertTrue(session.result == original)
            session.tool = .converter
            session.selectGeneratorMode(kind)
            XCTAssertTrue(session.result == original)
            let reopened = makeSession(defaults)
            XCTAssertEqual(reopened.tool, .generator)
            XCTAssertEqual(reopened.generator.kind, kind)
        }
    }

    func testRevealSurvivesGenerationAndRestartsInEachMode() async {
        for kind in OutputKind.allCases {
            let defaults = MemoryPreferences()
            let session = makeSession(defaults)
            session.generator.kind = kind
            let original = session.result
            session.revealed.toggle()
            XCTAssertTrue(session.result == original)
            session.generate()
            XCTAssertTrue(session.revealed)
            let reopened = makeSession(defaults)
            XCTAssertEqual(reopened.generator.kind, kind)
            XCTAssertTrue(reopened.revealed)
            XCTAssertFalse(reopened.result.isEmpty)
            reopened.revealed = false
            reopened.generate()
            XCTAssertFalse(reopened.revealed)
            XCTAssertFalse(makeSession(defaults).revealed)
        }
    }

    func testLongPasswordSettingsFromEarlierBuildsReopenAtThirtyTwoCharacters() async {
        for length in [33, 128] {
            let defaults = MemoryPreferences()
            let previous = makeSession(defaults)
            previous.generator.kind = .characters
            previous.revealed = true
            previous.generator.length = length
            let reopened = makeSession(defaults)
            XCTAssertEqual(reopened.generator.length, 32)
            XCTAssertEqual(reopened.result.count, 32)
            XCTAssertTrue(reopened.revealed)
        }
    }

    func testLongPINSettingsFromEarlierBuildsReopenAtSixteenDigits() async {
        for length in [17, 24] {
            let defaults = MemoryPreferences()
            let previous = makeSession(defaults)
            previous.generator.kind = .pin
            previous.revealed = true
            previous.generator.pinLength = length
            let reopened = makeSession(defaults)
            XCTAssertEqual(reopened.generator.pinLength, 16)
            XCTAssertEqual(reopened.result.count, 16)
            XCTAssertTrue(reopened.revealed)
        }
    }

    func testAllOptionsSurviveClearAndRestartWithoutSavingResults() async {
        let defaults = MemoryPreferences()
        let session = makeSession(defaults)
        session.service = "TestServiceFixture"
        session.generator = Generator(wordCount: 16, separator: "_", capitalize: true, length: 28,
                                      digits: false, avoidSimilar: false, allowedSymbols: "-+!", exclude: "Ax")
        session.generator.kind = .pin
        session.generator.pinLength = 16
        session.revealed = true
        XCTAssertEqual(session.result.count, 16)
        for data in defaults.values.values {
            let saved = String(decoding: data, as: UTF8.self)
            XCTAssertFalse(saved.contains(session.result))
            XCTAssertFalse(saved.contains(session.service))
        }
        let options = session.generator
        session.clear()
        XCTAssertTrue(session.result.isEmpty)
        XCTAssertTrue(session.revealed)
        let reopened = makeSession(defaults)
        XCTAssertEqual(reopened.generator, options)
        XCTAssertEqual(reopened.result.count, 16)
        XCTAssertTrue(reopened.revealed)
        reopened.generator.kind = .characters
        XCTAssertFalse(reopened.revealed)
        XCTAssertEqual(reopened.result.count, 28)
        reopened.generator.kind = .words
        XCTAssertFalse(reopened.revealed)
        XCTAssertEqual(reopened.result.split(separator: "_").count, 16)
        reopened.generator.kind = .pin
        XCTAssertTrue(reopened.revealed)
    }

    func testClearDropsInputsAndResultsButPreservesNewerCopy() async {
        let board = MemoryBoard()
        let session = Session(clipboard: TemporaryClipboard(board: board), defaults: MemoryPreferences())
        session.service = "Test"
        XCTAssertFalse(session.result.isEmpty)
        session.copy("First copy")
        XCTAssertEqual(board.value, "First copy")
        XCTAssertTrue(session.copied)
        _ = board.writePrivateCopy("Newer copy")
        session.clear()
        XCTAssertTrue(session.service.isEmpty)
        XCTAssertFalse(session.copied)
        XCTAssertTrue(session.result.isEmpty)
        XCTAssertEqual(board.value, "Newer copy")
    }

    func testNewCopyCancelsEarlierTimerAndExpires() async {
        let board = MemoryBoard()
        let clipboard = TemporaryClipboard(board: board, lifetime: .milliseconds(5))
        let expired = expectation(description: "Latest copy expired")
        XCTAssertTrue(clipboard.write("One") { XCTFail("The old timer must be cancelled") })
        XCTAssertTrue(clipboard.write("Two") { expired.fulfill() })
        XCTAssertEqual(board.value, "Two")
        await fulfillment(of: [expired], timeout: 2)
        XCTAssertNil(board.value)
    }

    func testInvalidOptionsRemovePreviousResult() async {
        let session = makeSession(MemoryPreferences())
        session.generator.kind = .characters
        session.generator.allowedSymbols = ""
        XCTAssertFalse(session.generationError.isEmpty)
        XCTAssertTrue(session.result.isEmpty)
    }

    func testPasswordNeedsMoreThanOnePossibleCharacter() async {
        let session = makeSession(MemoryPreferences())
        session.generator = Generator(kind: .characters, uppercase: false, lowercase: false,
                                      digits: false, allowedSymbols: "!!?")
        XCTAssertFalse(session.result.isEmpty)
        session.generator.exclude = "?"
        XCTAssertTrue(session.result.isEmpty)
        XCTAssertFalse(session.generationError.isEmpty)
        session.generator.digits = true
        XCTAssertTrue(session.generationError.isEmpty)
        XCTAssertTrue(session.result.contains("!"))
    }
}
