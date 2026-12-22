import Foundation

enum ProPlan: String, CaseIterable {
    case yearly = "tools.min.passmin.pro.yearly"
    case lifetime = "tools.min.passmin.pro.lifetime"
}

/// StoreKit's current entitlements already account for expiry and billing grace.
struct ProEntitlement: Equatable {
    let plan: ProPlan
    let familyShared: Bool
    let expiration: Date?
    var willRenew: Bool?

    init?(productID: String, revoked: Bool, familyShared: Bool, expiration: Date?) {
        guard !revoked, let plan = ProPlan(rawValue: productID) else { return nil }
        self.plan = plan
        self.familyShared = familyShared
        self.expiration = expiration
    }

    /// Prefer lifetime access, then a personal purchase, then the later expiry.
    func takesPriority(over other: ProEntitlement?) -> Bool {
        guard let other else { return true }
        if plan != other.plan { return plan == .lifetime }
        if familyShared != other.familyShared { return !familyShared }
        return (expiration ?? .distantFuture) > (other.expiration ?? .distantFuture)
    }

    var status: String {
        if familyShared { return "Shared with your family" }
        if plan == .lifetime { return "Lifetime" }
        guard let expiration, expiration > Date() else { return "Pro" }
        let date = expiration.formatted(date: .abbreviated, time: .omitted)
        switch willRenew {
        case .some(true): return "Renews \(date)"
        case .some(false): return "Expires \(date)"
        case nil: return "Until \(date)"
        }
    }
}

/// Only a verified test transaction can select the local clock in an App Store build.
enum TrialClock: Equatable {
    case local
    case acquisition(Date)
    case unavailable

    static func verified(bundleID: String, production: Bool, acquired: Date) -> Self {
        guard bundleID == "tools.min.passmin" else { return .unavailable }
        // TestFlight can report the fixed sandbox acquisition date even with a production receipt.
        let sandboxDate = abs(acquired.timeIntervalSince1970 - 1_375_340_400) < 1
        return production && !sandboxDate ? .acquisition(acquired) : .local
    }
}

/// Save only the dates of trial acceptance and the last free copy. StoreKit supplies purchase status.
struct ProAccess {
    #if PASSMIN_LOCAL_BUILD && PASSMIN_APP_STORE
    #error("Local access must not be included in an App Store build.")
    #elseif PASSMIN_LOCAL_BUILD
    private let localStatus: String? = PassminLocalAccess.status
    #else
    private let localStatus: String? = nil
    #endif

    private struct Usage: Codable {
        var acceptedAt: Date?
        var lastFreeCopy: Date?
    }

    private static let key = "PassminProUsage"
    private let defaults: PreferenceStore
    private var usage: Usage
    private(set) var clock: TrialClock?
    var entitlement: ProEntitlement?

    init(defaults: PreferenceStore) {
        self.defaults = defaults
        usage = defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Usage.self, from: $0) } ?? Usage()
    }

    var isLocal: Bool { localStatus != nil }
    var isPro: Bool { isLocal || entitlement != nil }
    var proStatus: String? { localStatus ?? entitlement?.status }
    var needsWelcome: Bool { !isPro && usage.acceptedAt == nil }
    var isReady: Bool { isReady(at: Date()) }

    func isReady(at now: Date) -> Bool {
        isLocal || (clock != nil && trialWelcome(now: now) == nil)
    }

    enum TrialWelcome: Equatable {
        case local
        case until(Date)

        var title: String {
            switch self {
            case .local: return "30 days of full access"
            case .until(let end): return "Your trial ends \(end.formatted(date: .abbreviated, time: .shortened))"
            }
        }
    }

    /// Only a local trial starts on acceptance. An active App Store trial already has an end date.
    func trialWelcome(now: Date = Date()) -> TrialWelcome? {
        guard needsWelcome else { return nil }
        if clock == .local { return .local }
        guard let end = trialEnd, end > now else { return nil }
        return .until(end)
    }

    mutating func acceptWelcome(now: Date = Date()) {
        guard needsWelcome else { return }
        usage.acceptedAt = now
        save()
    }

    /// A failed refresh keeps the trial clock verified during this launch.
    mutating func resolve(_ newClock: TrialClock, entitlement: ProEntitlement?) {
        self.entitlement = entitlement
        if newClock == .unavailable, clock != nil { return }
        clock = newClock
    }

    var trialEnd: Date? {
        let start: Date?
        switch clock {
        case .local: start = usage.acceptedAt
        case .acquisition(let date): start = date
        default: start = nil
        }
        return start?.addingTimeInterval(30 * 86_400)
    }

    func daysRemaining(now: Date = Date()) -> Int {
        guard let trialEnd else { return 0 }
        return max(0, Int(ceil(trialEnd.timeIntervalSince(now) / 86_400)))
    }

    func isFree(now: Date = Date()) -> Bool {
        isReady(at: now) && !isPro && daysRemaining(now: now) == 0
    }

    func hasCopyLeft(now: Date = Date(), calendar: Calendar = .autoupdatingCurrent) -> Bool {
        guard let last = usage.lastFreeCopy else { return true }
        return !calendar.isDate(last, inSameDayAs: now)
    }

    mutating func recordFreeCopy(now: Date) {
        usage.lastFreeCopy = now
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(usage) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
