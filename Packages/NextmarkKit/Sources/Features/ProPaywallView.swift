//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import SwiftUI
import StoreKit
import Store
import Intelligence

/// What Pro adds, one line each on the paywall.
public enum ProFeature: CaseIterable, Sendable {
    case priceWatch, moments, briefs, smartGroups, groupPrices, addFromLater, bookScans
}

/// Laterwise Pro (PRD P4): what it adds, the three ways to get it, and Restore.
/// Capture, search and the library are never behind it.
public struct ProPaywallView: View {
    /// What the person was trying to do: listed first among Pro's features, marked.
    let feature: ProFeature?
    @Environment(ProAccess.self) private var pro: ProAccess?
    @Environment(\.dismiss) private var dismiss
    @State private var isAwaitingApproval = false
    @State private var purchaseError: String?
    /// The yearly plan's free trial, in words, for someone who can still take it.
    @State private var trial: String?

    public init(feature: ProFeature? = nil) {
        self.feature = feature
    }

    /// The feature asked about first, then the rest in their order.
    private var features: [ProFeature] {
        guard let feature else { return ProFeature.allCases }
        return [feature] + ProFeature.allCases.filter { $0 != feature }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Laterwise Pro")
                            .font(.largeTitle.bold())
                        Text("From saved to done.")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    if let trial {
                        Label(trial, systemImage: "gift")
                            .font(.callout.weight(.medium))
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.tint.opacity(0.12), in: .rect(cornerRadius: 12))
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(features, id: \.self) { item in
                            Self.row(for: item)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 10)
                                .background(
                                    item == feature ? AnyShapeStyle(.tint.opacity(0.12)) : AnyShapeStyle(.clear),
                                    in: .rect(cornerRadius: 12)
                                )
                        }
                    }
                    VStack(spacing: 10) {
                        ForEach(ProProduct.all, id: \.self) { id in
                            ProductView(id: id)
                                .productViewStyle(.compact)
                                .padding(12)
                                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
                        }
                    }
                    if !IntelligenceStatus.current.isAvailable {
                        // Said before buying, where Apple Intelligence is off or not offered.
                        Label(
                            "Apple Intelligence isn't on for this device, so Laterwise's built-in rules write Briefs. They're improved automatically if it's turned on later.",
                            systemImage: "info.circle"
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                    Text("Free always keeps unlimited saving, search, sync and the Weekly Review. Subscriptions renew until cancelled in your Apple Account settings.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    HStack {
                        RestorePurchasesButton()
                        Spacer()
                        Link("Privacy Policy", destination: NextmarkLinks.privacy)
                        Link("Terms of Use", destination: NextmarkLinks.termsOfUse)
                    }
                    .font(.footnote)
                }
                .padding(24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not Now") { dismiss() }
                }
            }
            .onInAppPurchaseCompletion { _, result in
                switch result {
                case .success(.success(let verification)):
                    await pro?.handle(verification)
                case .success(.pending):
                    // Ask to Buy, or the bank confirming: Pro arrives when it's approved.
                    isAwaitingApproval = true
                case .success(.userCancelled):
                    break
                case .failure(let error):
                    purchaseError = error.localizedDescription
                case .success:
                    break
                }
            }
            .alert("Waiting for Approval", isPresented: $isAwaitingApproval) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Laterwise Pro unlocks as soon as the purchase is approved.")
            }
            .alert(
                "Couldn't Complete the Purchase",
                isPresented: Binding(get: { purchaseError != nil }, set: { if !$0 { purchaseError = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(purchaseError ?? "")
            }
            .onChange(of: pro?.isPro ?? false) { _, isPro in
                if isPro { dismiss() }
            }
            .task { trial = await Self.trialOffer() }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 600)
        #endif
    }

}

extension ProPaywallView {
    /// "Try Pro free for 14 days, then $29.99 a year…": the yearly plan's free trial,
    /// where it has one and this Apple Account hasn't had it. Only the yearly plan has
    /// one (Docs/product_strategy.md §5).
    static func trialOffer() async -> String? {
        guard let product = try? await Product.products(for: [ProProduct.yearly]).first,
              let subscription = product.subscription,
              let offer = subscription.introductoryOffer, offer.paymentMode == .freeTrial,
              await subscription.isEligibleForIntroOffer
        else { return nil }
        let length = length(of: offer.period)
        return String(localized: "Try Pro free for \(length), then \(product.displayPrice) a year. Cancel before the trial ends and you won't be charged.")
    }

    /// "14 days", "1 month", in the person's language.
    static func length(of period: Product.SubscriptionPeriod) -> String {
        var components = DateComponents()
        if period.unit == .week {
            components.day = period.value * 7
        } else if period.unit == .month {
            components.month = period.value
        } else if period.unit == .year {
            components.year = period.value
        } else {
            components.day = period.value
        }
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        formatter.maximumUnitCount = 1
        return formatter.string(from: components) ?? ""
    }

    @ViewBuilder
    static func row(for feature: ProFeature) -> some View {
        switch feature {
        case .priceWatch:
            ProFeatureRow(symbol: "clock.arrow.circlepath", title: "Auto Price Watch") {
                Text("Your saved products' prices checked daily or weekly, with a note when one drops, and a reminder where the shop wants you to look yourself.")
            }
        case .moments:
            ProFeatureRow(symbol: "bell.badge", title: "Moments") {
                Text("Reminders to read at the times you pick, as many as you like, and the evening before an event, the day before a sale ends, and on the day an action is due.")
            }
        case .briefs:
            ProFeatureRow(symbol: "doc.text.magnifyingglass", title: "Briefs") {
                Text("Each group summed up: an overview, key points, open questions and next steps.")
            }
        case .smartGroups:
            ProFeatureRow(symbol: "square.stack.3d.up", title: "Unlimited smart groups") {
                Text("Free keeps \(FreeTier.smartGroups). Your own groups are always unlimited.")
            }
        case .groupPrices:
            ProFeatureRow(symbol: "chart.bar.xaxis", title: "Compare prices") {
                Text("A group's products checked at once, and the same product from several shops put together to compare.")
            }
        case .bookScans:
            ProFeatureRow(symbol: "book.pages", title: "Whole book scans") {
                Text("Scan as many pages as you like into one item, a PDF you can search. Free saves one page per scan.")
            }
        case .addFromLater:
            ProFeatureRow(symbol: "plus.rectangle.on.folder", title: "Add from Later in a group") {
                Text("Choose saves from Later right in your own groups. On Free, add them from Later with Select.")
            }
        }
    }
}

private struct ProFeatureRow<Detail: View>: View {
    let symbol: String
    let title: LocalizedStringKey
    @ViewBuilder let detail: Detail

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                detail.foregroundStyle(.secondary)
            }
        }
    }
}

/// A row that says a feature comes with Pro, and opens the paywall.
struct ProUpsellRow: View {
    let text: LocalizedStringKey
    let feature: ProFeature
    @State private var showsPaywall = false
    @Environment(\.rowSheets) private var rowSheets

    var body: some View {
        Button {
            // From the window's root where there is one: a list redrawn under a sheet
            // presented from one of its rows shows it again.
            if let rowSheets {
                rowSheets.paywall = PaywallRequest(feature: feature)
            } else {
                showsPaywall = true
            }
        } label: {
            Label {
                Text(text)
            } icon: {
                Image(systemName: "sparkles")
            }
        }
        .sheet(isPresented: $showsPaywall) {
            ProPaywallView(feature: feature)
        }
    }
}
