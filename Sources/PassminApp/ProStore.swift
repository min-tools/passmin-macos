import AppKit
import StoreKit
import SwiftUI

@MainActor
final class ProStore: ObservableObject {
    @Published private(set) var access: ProAccess
    @Published private(set) var products: [Product] = []
    @Published private(set) var progress: String?
    @Published private(set) var message: String?
    @Published var showingPro = false {
        didSet { if showingPro != oldValue { message = nil } }
    }

    private var refreshID = 0
    private var nextCheck: Task<Void, Never>?

    init(access: ProAccess = ProAccess(defaults: UserDefaults.standard)) {
        self.access = access
    }

    func acceptWelcome() {
        access.acceptWelcome()
        scheduleCheck()
    }

    /// Keep Copy available after the daily limit so it can offer Pro.
    func canCopyResult(from session: Session, now: Date = Date()) -> Bool {
        session.tool == .generator && !session.result.isEmpty && access.isReady(at: now)
    }

    /// Changing settings can generate many previews. Count only a successful Generator copy.
    func copyResult(from session: Session, now: Date = Date()) {
        guard canCopyResult(from: session, now: now) else { return }
        let limited = access.isFree(now: now)
        guard !limited || access.hasCopyLeft(now: now) else {
            showingPro = true
            return
        }
        if session.copy(session.result) && limited {
            access.recordFreeCopy(now: now)
        }
    }

    /// Listen for purchases approved later or made on another device.
    func observePurchases() async {
        guard !access.isLocal else { return }
        for await update in StoreKit.Transaction.updates {
            guard case .verified(let transaction) = update,
                  ProPlan(rawValue: transaction.productID) != nil else { continue }
            await refresh()
            await transaction.finish()
        }
    }

    /// Ignore stale reads when a restore, purchase or activation starts a newer refresh.
    func refresh() async {
        guard !access.isLocal else { return }
        refreshID += 1
        let id = refreshID
        let clock = await trialClock()
        var best: ProEntitlement?
        var purchase: StoreKit.Transaction?
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, !transaction.isUpgraded,
                  let candidate = ProEntitlement(
                    productID: transaction.productID,
                    revoked: transaction.revocationDate != nil,
                    familyShared: transaction.ownershipType == .familyShared,
                    expiration: transaction.expirationDate
                  ), candidate.takesPriority(over: best) else { continue }
            best = candidate
            purchase = transaction
        }
        guard id == refreshID, !Task.isCancelled else { return }
        if let current = access.entitlement, best?.plan == current.plan,
           best?.expiration == current.expiration, best?.familyShared == current.familyShared {
            best?.willRenew = current.willRenew
        }
        access.resolve(clock, entitlement: best)
        if best != nil { message = nil }
        scheduleCheck()

        // Grant access before waiting for the subscription's renewal status.
        guard best?.plan == .yearly, best?.familyShared == false, let purchase,
              let status = await purchase.subscriptionStatus,
              case .verified(let transaction) = status.transaction, transaction.id == purchase.id,
              case .verified(let renewal) = status.renewalInfo, id == refreshID else { return }
        access.entitlement?.willRenew = renewal.willAutoRenew
    }

    private func trialClock() async -> TrialClock {
        #if PASSMIN_APP_STORE
        guard let result = try? await AppTransaction.shared,
              case .verified(let transaction) = result else { return .unavailable }
        return .verified(bundleID: transaction.bundleID, production: transaction.environment == .production,
                         acquired: transaction.originalPurchaseDate)
        #else
        return .local
        #endif
    }

    /// Check yearly access every minute or sooner if it expires. Keep checking during billing grace.
    private func scheduleCheck() {
        nextCheck?.cancel()
        let delay: TimeInterval
        if let current = access.entitlement {
            guard current.plan == .yearly else { return }
            let remaining = current.expiration?.timeIntervalSinceNow ?? 60
            delay = remaining > 0 ? min(remaining, 60) : 60
        } else if let end = access.trialEnd, end > Date() {
            delay = end.timeIntervalSinceNow
        } else {
            return
        }
        nextCheck = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1, delay)))
            guard !Task.isCancelled else { return }
            self?.objectWillChange.send()
            await self?.refresh()
        }
    }

    func loadProducts() async {
        guard progress == nil, !access.isPro else { return }
        progress = "Loading purchase options…"
        message = nil
        defer { progress = nil }
        do {
            products = try await Product.products(for: ProPlan.allCases.map(\.rawValue))
        } catch {
            if !Task.isCancelled { message = error.localizedDescription }
        }
    }

    func buy(_ product: Product) async {
        guard progress == nil, !access.isPro else { return }
        progress = "Contacting the App Store…"
        message = nil
        defer { progress = nil }
        do {
            let result: Product.PurchaseResult
            if #available(macOS 15.2, *), let window = NSApp.keyWindow {
                result = try await product.purchase(confirmIn: window, options: [])
            } else {
                result = try await product.purchase(options: [])
            }
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification,
                      transaction.productID == product.id, transaction.revocationDate == nil else {
                    message = "The App Store could not verify this purchase."
                    return
                }
                await refresh()
                await transaction.finish()
            case .pending:
                message = "The purchase is awaiting approval."
            case .userCancelled: break
            @unknown default: break
            }
        } catch { message = error.localizedDescription }
    }

    /// Sync only when requested, since Apple may ask the user to sign in.
    func restore() async {
        guard progress == nil, !access.isPro else { return }
        progress = "Restoring…"
        message = nil
        defer { progress = nil }
        do {
            try await AppStore.sync()
            await refresh()
            if access.entitlement == nil {
                message = "No active Passmin Pro purchase was found for this Apple Account."
            }
        } catch { message = error.localizedDescription }
    }
}
