import XCTest
@testable import PassminApp

@MainActor
final class ProAccessTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 1_790_000_000)
    let month: TimeInterval = 30 * 86_400

    func testFirstLaunchWaitsForAccessAndShowsOnlyAnActiveTrial() async throws {
        var access = ProAccess(defaults: MemoryPreferences())
        XCTAssertNil(access.trialWelcome(now: start))
        XCTAssertFalse(access.isReady(at: start))
        access.resolve(.unavailable, entitlement: nil)
        XCTAssertNil(access.trialWelcome(now: start))
        XCTAssertTrue(access.isFree(now: start))

        let end = start.addingTimeInterval(month)
        let lateLaunch = end.addingTimeInterval(-3600)
        access.resolve(.acquisition(start), entitlement: nil)
        let welcome = try XCTUnwrap(access.trialWelcome(now: lateLaunch))
        XCTAssertEqual(welcome, .until(end))
        XCTAssertTrue(welcome.title.contains(end.formatted(date: .abbreviated, time: .shortened)))
        XCTAssertFalse(access.isReady(at: lateLaunch))
        XCTAssertNil(access.trialWelcome(now: end))
        XCTAssertTrue(access.isFree(now: end))
        XCTAssertNil(access.trialWelcome(now: end.addingTimeInterval(10 * 86_400)))

        let lifetime = try XCTUnwrap(ProEntitlement(productID: ProPlan.lifetime.rawValue, revoked: false,
                                                   familyShared: false, expiration: nil))
        access.resolve(.acquisition(start), entitlement: lifetime)
        XCTAssertNil(access.trialWelcome(now: lateLaunch))
        XCTAssertTrue(access.isReady(at: lateLaunch))
        access.resolve(.acquisition(start), entitlement: nil)
        access.acceptWelcome(now: lateLaunch)
        XCTAssertNil(access.trialWelcome(now: lateLaunch))
        XCTAssertEqual(access.trialEnd, end)
    }

    func testLocalClockStartsOnceAndEndsAfterThirtyDays() async {
        let preferences = MemoryPreferences()
        var access = ProAccess(defaults: preferences)
        XCTAssertTrue(access.needsWelcome)
        access.resolve(.local, entitlement: nil)
        XCTAssertEqual(access.trialWelcome(now: start), .local)
        XCTAssertFalse(access.isReady)
        XCTAssertNil(access.trialEnd)
        XCTAssertFalse(access.isFree(now: start))
        access.acceptWelcome(now: start)
        XCTAssertEqual(access.daysRemaining(now: start), 30)
        var reopened = ProAccess(defaults: preferences)
        XCTAssertFalse(reopened.needsWelcome)
        XCTAssertFalse(reopened.isReady)
        reopened.acceptWelcome(now: start.addingTimeInterval(10_000))
        reopened.resolve(.local, entitlement: nil)
        XCTAssertEqual(reopened.daysRemaining(now: start.addingTimeInterval(month - 1)), 1)
        XCTAssertTrue(reopened.isFree(now: start.addingTimeInterval(month)))
    }

    func testFailedRefreshKeepsVerifiedTestTrialForThisLaunch() async throws {
        let preferences = MemoryPreferences()
        var access = ProAccess(defaults: preferences)
        access.resolve(.verified(bundleID: "tools.min.passmin", production: false, acquired: start), entitlement: nil)
        access.resolve(.unavailable, entitlement: nil)
        XCTAssertEqual(access.trialWelcome(now: start), .local)
        XCTAssertFalse(access.isReady(at: start))

        access.acceptWelcome(now: start)
        let end = start.addingTimeInterval(month)
        let lifetime = try XCTUnwrap(ProEntitlement(productID: ProPlan.lifetime.rawValue, revoked: false,
                                                   familyShared: false, expiration: nil))
        access.resolve(.unavailable, entitlement: lifetime)
        XCTAssertTrue(access.isPro)
        access.resolve(.unavailable, entitlement: nil)
        XCTAssertFalse(access.isPro)
        XCTAssertEqual(access.trialEnd, end)
        XCTAssertFalse(access.isFree(now: start))
        XCTAssertTrue(access.isFree(now: end))

        var reopened = ProAccess(defaults: preferences)
        reopened.resolve(.unavailable, entitlement: nil)
        XCTAssertTrue(reopened.isFree(now: start))
    }

    func testStoreClockRequiresVerifiedPassminAcquisition() async {
        let id = "tools.min.passmin"
        let fixed = Date(timeIntervalSince1970: 1_375_340_400)
        XCTAssertEqual(TrialClock.verified(bundleID: id, production: false, acquired: start), .local)
        XCTAssertEqual(TrialClock.verified(bundleID: id, production: true, acquired: fixed), .local)
        XCTAssertEqual(TrialClock.verified(bundleID: "other", production: false, acquired: fixed), .unavailable)
        let clock = TrialClock.verified(bundleID: id, production: true, acquired: start)
        XCTAssertEqual(clock, .acquisition(start))
        let preferences = MemoryPreferences()
        var access = ProAccess(defaults: preferences)
        let today = start.addingTimeInterval(month)
        access.acceptWelcome(now: today)
        access.resolve(.unavailable, entitlement: nil)
        XCTAssertTrue(access.isFree(now: today))
        access.resolve(clock, entitlement: nil)
        XCTAssertEqual(access.trialEnd, today)
        access.resolve(.unavailable, entitlement: nil)
        XCTAssertEqual(access.trialEnd, today)
        var fresh = ProAccess(defaults: preferences)
        fresh.resolve(.unavailable, entitlement: nil)
        XCTAssertNil(fresh.trialEnd)
    }

    func testOnlyCurrentRecognizedPurchasesLiftTheLimit() async throws {
        XCTAssertNil(ProEntitlement(productID: "other", revoked: false, familyShared: false, expiration: nil))
        XCTAssertNil(ProEntitlement(productID: ProPlan.lifetime.rawValue, revoked: true,
                                     familyShared: false, expiration: nil))
        let yearly = try XCTUnwrap(ProEntitlement(productID: "tools.min.passmin.pro.yearly", revoked: false,
                                                 familyShared: false, expiration: start))
        let shared = try XCTUnwrap(ProEntitlement(productID: ProPlan.yearly.rawValue, revoked: false,
                                                 familyShared: true, expiration: .distantFuture))
        let lifetime = try XCTUnwrap(ProEntitlement(productID: "tools.min.passmin.pro.lifetime", revoked: false,
                                                   familyShared: false, expiration: nil))
        XCTAssertTrue(yearly.takesPriority(over: shared))
        XCTAssertTrue(lifetime.takesPriority(over: yearly))
        XCTAssertFalse(shared.takesPriority(over: lifetime))
        XCTAssertEqual(shared.status, "Shared with your family")
        let preferences = MemoryPreferences()
        var access = ProAccess(defaults: preferences)
        access.acceptWelcome(now: start)
        for verified in [yearly, lifetime, shared] {
            access.resolve(.unavailable, entitlement: verified)
            XCTAssertFalse(access.isFree())
            access.resolve(.unavailable, entitlement: nil)
            XCTAssertTrue(access.isFree())
        }
        XCTAssertNil(ProAccess(defaults: preferences).entitlement)
    }

    func testCopyAvailabilityFollowsTheActiveToolAndResult() async {
        let preferences = MemoryPreferences()
        let board = MemoryBoard()
        let session = Session(clipboard: TemporaryClipboard(board: board), defaults: preferences)
        var access = ProAccess(defaults: preferences)
        XCTAssertFalse(ProStore(access: access).canCopyResult(from: session))
        access.resolve(.unavailable, entitlement: nil)
        let store = ProStore(access: access)
        XCTAssertFalse(session.revealed)
        XCTAssertTrue(store.canCopyResult(from: session))

        session.tool = .converter
        XCTAssertFalse(session.result.isEmpty)
        XCTAssertFalse(store.canCopyResult(from: session))
        store.copyResult(from: session, now: start)
        XCTAssertNil(board.value)
        XCTAssertTrue(store.access.hasCopyLeft(now: start))

        session.tool = .generator
        store.copyResult(from: session, now: start)
        XCTAssertTrue(board.value == session.result)
        XCTAssertTrue(session.copied)
        XCTAssertTrue(store.canCopyResult(from: session, now: start))
        store.copyResult(from: session, now: start)
        XCTAssertTrue(store.showingPro)
        store.showingPro = false
        session.clear()
        XCTAssertFalse(store.canCopyResult(from: session))
    }

    func testOnlySuccessfulGeneratorCopiesCountAcrossModesAndRelaunch() async throws {
        let preferences = MemoryPreferences()
        let board = MemoryBoard()
        let session = Session(clipboard: TemporaryClipboard(board: board), defaults: preferences)
        var access = ProAccess(defaults: preferences)
        access.acceptWelcome(now: start)
        ProStore(access: access).copyResult(from: session, now: start)
        XCTAssertEqual(board.changeCount, 0)
        access.resolve(.local, entitlement: nil)
        let store = ProStore(access: access)
        store.copyResult(from: session, now: start)
        store.copyResult(from: session, now: start)
        XCTAssertTrue(store.access.hasCopyLeft(now: start))
        session.clear()
        let today = start.addingTimeInterval(month)
        session.generator.kind = .pin
        board.canWrite = false
        store.copyResult(from: session, now: today)
        XCTAssertTrue(session.copyFailed)
        XCTAssertTrue(store.access.hasCopyLeft(now: today))
        board.canWrite = true
        store.copyResult(from: session, now: today)
        XCTAssertTrue(board.value == session.result)
        XCTAssertFalse(store.access.hasCopyLeft(now: today))
        session.generator.kind = .characters
        let previous = board.changeCount
        store.copyResult(from: session, now: today)
        XCTAssertTrue(store.showingPro)
        XCTAssertEqual(board.changeCount, previous)
        session.clear()
        var reopened = ProAccess(defaults: preferences)
        reopened.resolve(.local, entitlement: nil)
        let nextStore = ProStore(access: reopened)
        session.generate()
        nextStore.copyResult(from: session, now: today)
        XCTAssertTrue(nextStore.showingPro)
        XCTAssertNil(board.value)
        session.tool = .converter
        session.service = "Mail"
        XCTAssertTrue(session.copy(try XCTUnwrap(session.keypad?.digits)))
        session.tool = .generator
        let tomorrow = try XCTUnwrap(Calendar.current.dateInterval(of: .day, for: today)?.end)
        nextStore.copyResult(from: session, now: tomorrow)
        XCTAssertTrue(board.value == session.result)
        XCTAssertFalse(nextStore.access.hasCopyLeft(now: tomorrow))
        session.clear()
    }

    func testSecondCopyOfSameResultRequiresProUntilMidnight() async throws {
        let preferences = MemoryPreferences()
        let board = MemoryBoard()
        let clipboard = TemporaryClipboard(board: board, lifetime: .milliseconds(5))
        let session = Session(clipboard: clipboard, defaults: preferences)
        var access = ProAccess(defaults: preferences)
        access.resolve(.acquisition(start), entitlement: nil)
        let store = ProStore(access: access)
        let today = start.addingTimeInterval(month)
        let tomorrow = try XCTUnwrap(Calendar.current.dateInterval(of: .day, for: today)?.end)
        let original = session.result

        store.copyResult(from: session, now: today)
        XCTAssertTrue(board.value == original)
        for _ in 0..<100 where session.copied { try await Task.sleep(for: .milliseconds(5)) }
        XCTAssertNil(board.value)
        store.copyResult(from: session, now: today)
        XCTAssertNil(board.value)
        XCTAssertTrue(store.showingPro)
        XCTAssertFalse(store.access.hasCopyLeft(now: today))
        store.showingPro = false
        XCTAssertTrue(store.access.hasCopyLeft(now: tomorrow))
        store.copyResult(from: session, now: tomorrow)
        XCTAssertFalse(store.showingPro)
        XCTAssertTrue(board.value == original)
        XCTAssertFalse(store.access.hasCopyLeft(now: tomorrow))
        session.clear()
    }

    func testPurchaseLiftsAnExhaustedAllowanceUntilRevocation() async throws {
        let preferences = MemoryPreferences()
        let board = MemoryBoard()
        let session = Session(clipboard: TemporaryClipboard(board: board), defaults: preferences)
        var access = ProAccess(defaults: preferences)
        let today = start.addingTimeInterval(month)
        access.acceptWelcome(now: start)
        access.recordFreeCopy(now: today)
        let lifetime = try XCTUnwrap(ProEntitlement(productID: ProPlan.lifetime.rawValue, revoked: false,
                                                   familyShared: true, expiration: nil))
        access.resolve(.local, entitlement: lifetime)
        let store = ProStore(access: access)
        store.copyResult(from: session, now: today)
        XCTAssertTrue(board.value == session.result)
        XCTAssertFalse(store.showingPro)
        session.clear()
        session.generate()
        access.resolve(.local, entitlement: nil)
        let revoked = ProStore(access: access)
        revoked.copyResult(from: session, now: today)
        XCTAssertTrue(revoked.showingPro)
        XCTAssertNil(board.value)
    }

    func testPrivacyPolicyIsAvailableWithoutTheStore() async {
        let text = PrivacyPolicyController.policyText.string
        XCTAssertTrue(text.hasPrefix("Passmin Privacy Policy\n"))
        XCTAssertTrue(text.contains("StoreKit"))
        XCTAssertTrue(text.contains("clipboard"))
    }

    func testOfflineHelpIncludesWordListAttributionAndLicense() async {
        XCTAssertTrue(PassminHelp.credits.contains("Electronic Frontier Foundation"))
        XCTAssertTrue(PassminHelp.credits.contains("https://www.eff.org/files/2016/07/18/eff_large_wordlist.txt"))
        XCTAssertTrue(PassminHelp.credits.contains("https://creativecommons.org/licenses/by/4.0/"))
    }
}
