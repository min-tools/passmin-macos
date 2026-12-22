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

@MainActor
final class SessionTests: XCTestCase {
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
}
