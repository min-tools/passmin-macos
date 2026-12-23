import StoreKit
import SwiftUI

/// Explain the daily limit when the trial has ended or could not be verified.
struct AccessBanner: View {
    @EnvironmentObject private var store: ProStore

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.access.clock == .unavailable ? "Couldn’t verify the trial" : "Trial ended")
                    .font(.system(size: 12, weight: .semibold))
                Text(detail).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 12)
            Button(!store.showingPro && store.progress != nil ? "Restoring…" : "Restore Purchases") {
                Task { await store.restore() }
            }
            Button("Purchase") { store.showingPro = true }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .disabled(store.progress != nil)
        .padding(.horizontal, 14)
        .frame(minHeight: 58)
        .background(Color(nsColor: .systemOrange).opacity(0.16))
        .overlay(alignment: .top) {
            Rectangle().fill(Color(nsColor: .systemOrange).opacity(0.48)).frame(height: 1)
        }
    }

    private var detail: String {
        if let message = store.message, !store.showingPro { return message }
        return store.access.hasCopyLeft()
            ? "One free copy per day across all three generator modes. Converter copies are unlimited."
            : "You’ve used today’s free copy. You can copy again for free at midnight."
    }
}

struct ProView: View {
    @ObservedObject var store: ProStore
    @Environment(\.dismiss) private var dismiss
    @State private var showingPrivacy = false

    private var isPro: Bool { store.access.isPro }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Passmin Pro").font(.system(size: 22, weight: .bold))
                Text("Copy unlimited passphrases, passwords and PINs.")
                    .font(.system(size: 13)).foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                status
                if let progress = store.progress {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(progress).font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                } else if !isPro {
                    purchaseButtons
                }
                if let message = store.message, !isPro {
                    Text(message).font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }

            if !isPro {
                Button("Restore Purchases") { Task { await store.restore() } }
                    .disabled(store.progress != nil)
                    .buttonStyle(.link)
            }

            HStack {
                HStack(spacing: 16) {
                    Link("Terms of Use (EULA)", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    Button("Privacy Policy") { showingPrivacy = true }
                }
                .font(.system(size: 11)).buttonStyle(.link)
                Spacer()
                Button(isPro ? "OK" : "Close") { dismiss() }
                    .controlSize(.large)
                    .keyboardShortcut(isPro ? .defaultAction : .cancelAction)
                    .disabled(store.progress != nil)
            }
        }
        .padding(.init(top: 22, leading: 28, bottom: 24, trailing: 28))
        .frame(width: 556)
        .fixedSize(horizontal: false, vertical: true)
        .interactiveDismissDisabled(store.progress != nil)
        .sheet(isPresented: $showingPrivacy) { PrivacyPolicy() }
        .task { await store.loadProducts() }
    }

    @ViewBuilder private var status: some View {
        if let status = store.access.proStatus {
            VStack(alignment: .leading, spacing: 2) {
                Text("You have Passmin Pro.")
                Text(status).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            if let entitlement = store.access.entitlement, entitlement.plan == .yearly && !entitlement.familyShared {
                Link("Manage Subscription", destination: URL(string: "https://apps.apple.com/account/subscriptions")!)
            }
        } else if store.access.isFree() {
            Text(store.access.hasCopyLeft() ? "1 free copy left today" : "You’ve used today’s free copy.")
                .font(.system(size: 12)).foregroundStyle(.secondary)
        } else {
            let days = store.access.daysRemaining()
            VStack(alignment: .leading, spacing: 2) {
                Text("You can copy as often as you like during your trial.")
                Text(days == 1 ? "1 day left" : "\(days) days left")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var purchaseButtons: some View {
        if let yearly = store.products.first(where: { $0.id == ProPlan.yearly.rawValue }) {
            Button { Task { await store.buy(yearly) } } label: {
                Text("Passmin Pro Yearly").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).controlSize(.large)
            Text("\(yearly.displayPrice) per year").font(.system(size: 11)).foregroundStyle(.secondary)
        }
        if let lifetime = store.products.first(where: { $0.id == ProPlan.lifetime.rawValue }) {
            Button { Task { await store.buy(lifetime) } } label: {
                Text("Passmin Pro Lifetime · \(lifetime.displayPrice)").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered).controlSize(.large)
        }
        if store.products.isEmpty {
            Text("Purchases are unavailable right now.").font(.system(size: 12)).foregroundStyle(.secondary)
            Button("Try Again") { Task { await store.loadProducts() } }
        } else {
            Text("Purchases are billed to your Apple Account. The yearly subscription renews automatically unless you cancel in App Store settings at least 24 hours before the current period ends.")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }
}

struct PrivacyPolicy: View {
    @Environment(\.dismiss) private var dismiss

    static let text: String = {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: "PRIVACY", withExtension: "md"),
              let policy = try? String(contentsOf: url, encoding: .utf8) else {
            return "Passmin couldn’t load the privacy policy."
        }
        return policy.components(separatedBy: "\n\n").dropFirst().joined(separator: "\n\n")
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Passmin Privacy Policy").font(.title2.bold())
            ScrollView { Text(verbatim: Self.text).textSelection(.enabled) }
            Button("OK") { dismiss() }
                .keyboardShortcut(.defaultAction)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(24)
        .frame(width: 520, height: 410)
    }
}
