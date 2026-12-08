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
import Library

/// What Pro adds, one line each on the paywall.
public enum ProFeature: CaseIterable, Sendable {
    case priceWatch, moments, highlights, briefs, smartGroups, groupPrices, addFromLater, bookScans, savedCopies
}

/// Laterwise Pro (PRD P4): what it adds, the three ways to get it, and Restore.
/// Capture, search and the library are never behind it. The plans and the button that
/// buys stay in sight at the bottom; what Pro adds scrolls above them, a line each.
public struct ProPaywallView: View {
    /// What the person was trying to do: listed first among Pro's features, marked.
    let feature: ProFeature?
    @Environment(ProAccess.self) private var pro: ProAccess?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.purchase) private var purchase
    @State private var isAwaitingApproval = false
    @State private var purchaseError: String?
    @State private var products: [Product] = []
    @State private var loadFailed = false
    @State private var chosen = ProProduct.yearly
    @State private var isPurchasing = false
    /// The yearly plan's free trial ("14 days"), for someone who can still take it.
    @State private var trialLength: String?
    #if os(iOS)
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    #endif

    public init(feature: ProFeature? = nil) {
        self.feature = feature
    }

    /// Too little height to keep the plans in sight (a phone on its side): they scroll
    /// with the rest, below what Pro adds.
    private var plansScroll: Bool {
        #if os(iOS)
        verticalSizeClass == .compact
        #else
        false
        #endif
    }

    /// The feature asked about first, then the rest in their order.
    private var features: [ProFeature] {
        guard let feature else { return ProFeature.allCases }
        return [feature] + ProFeature.allCases.filter { $0 != feature }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    header
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(features, id: \.self) { item in
                            Self.row(for: item)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    item == feature ? AnyShapeStyle(.tint.opacity(0.12)) : AnyShapeStyle(.clear),
                                    in: .rect(cornerRadius: 12)
                                )
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Free always keeps unlimited saving, search, sync and the Weekly Review.", systemImage: "checkmark.circle")
                        if !IntelligenceStatus.current.isAvailable {
                            // Said before buying, where Apple Intelligence is off or not offered.
                            Label(
                                "Apple Intelligence isn't on for this device, so Laterwise's built-in rules write Briefs. They're improved automatically if it's turned on later.",
                                systemImage: "info.circle"
                            )
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if plansScroll {
                        purchaseControls
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !plansScroll {
                    purchasePanel
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not Now") { dismiss() }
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
            .task { await load() }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 640)
        #else
        // Where it's a card over the app (an open iPhone Duo, an iPad), one tall enough
        // for what Pro adds and its plans together, not the small form card.
        .presentationSizing(.page)
        #endif
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 16))
                .accessibilityHidden(true)
            Text("Laterwise Pro")
                .font(.largeTitle.bold())
            Text("From saved to done.")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(.top, 4)
    }

    // MARK: Plans

    /// The plans to choose from, the button that buys the one chosen, and what it costs
    /// in words: always in sight, in a bar at the bottom.
    private var purchasePanel: some View {
        purchaseControls
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 10)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .background(.bar)
    }

    private var purchaseControls: some View {
        VStack(spacing: 12) {
            if products.isEmpty {
                if loadFailed {
                    VStack(spacing: 8) {
                        Text("Plans couldn't be loaded.")
                            .foregroundStyle(.secondary)
                        Button("Try Again") { Task { await load() } }
                    }
                    .frame(maxWidth: .infinity, minHeight: 120)
                } else {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 120)
                }
            } else {
                VStack(spacing: 8) {
                    ForEach(products, id: \.id) { product in
                        PlanRow(
                            title: Self.planTitle(product.id), detail: planDetail(product),
                            price: Self.price(of: product), badge: product.id == ProProduct.yearly ? saving : nil,
                            isChosen: chosen == product.id
                        ) {
                            chosen = product.id
                        }
                    }
                }
                Button {
                    Task { await buy() }
                } label: {
                    Group {
                        if isPurchasing {
                            ProgressView()
                        } else {
                            Text(buttonTitle).bold()
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 28)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(isPurchasing)
                Text(terms)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Two rows: four links in one don't fit a phone's width in every language.
            VStack(spacing: 8) {
                HStack(spacing: 16) {
                    RestorePurchasesButton()
                    RedeemCodeButton()
                }
                HStack(spacing: 16) {
                    Link("Terms of Use", destination: NextmarkLinks.termsOfUse)
                    Link("Privacy Policy", destination: NextmarkLinks.privacy)
                }
            }
            .font(.caption)
        }
    }

    private var chosenProduct: Product? {
        products.first { $0.id == chosen }
    }

    private var buttonTitle: LocalizedStringKey {
        if chosen == ProProduct.yearly, let trialLength { return "Try Free for \(trialLength)" }
        return chosen == ProProduct.lifetime ? "Buy Once" : "Subscribe"
    }

    /// The chosen plan's terms, said plainly under the button.
    private var terms: String {
        guard let product = chosenProduct else { return "" }
        if product.id == ProProduct.lifetime {
            return String(localized: "One payment of \(product.displayPrice). No subscription.")
        }
        if product.id == ProProduct.yearly, let trialLength {
            return String(localized: "Try Pro free for \(trialLength), then \(product.displayPrice) a year. Cancel before the trial ends and you won't be charged.")
        }
        return String(localized: "Renews automatically until you cancel in your Apple Account settings.")
    }

    private func planDetail(_ product: Product) -> String {
        switch product.id {
        case ProProduct.yearly:
            let monthly = (product.price / 12).formatted(product.priceFormatStyle)
            if let trialLength { return String(localized: "\(trialLength) free, then \(monthly) a month") }
            return String(localized: "\(monthly) a month, billed yearly")
        case ProProduct.monthly:
            return String(localized: "Cancel anytime")
        default:
            return String(localized: "Pay once, keep Pro")
        }
    }

    /// "Save 37%": the yearly plan against twelve months, where it's worth saying.
    private var saving: String? {
        guard let yearly = products.first(where: { $0.id == ProProduct.yearly }),
              let monthly = products.first(where: { $0.id == ProProduct.monthly }), monthly.price > 0
        else { return nil }
        let fraction = 1 - NSDecimalNumber(decimal: yearly.price / (monthly.price * 12)).doubleValue
        guard fraction >= 0.1 else { return nil }
        return String(localized: "Save \((fraction * 100).rounded(.down) / 100, format: .percent)")
    }

    static func planTitle(_ id: String) -> String {
        switch id {
        case ProProduct.yearly: String(localized: "Yearly")
        case ProProduct.monthly: String(localized: "Monthly")
        default: String(localized: "Lifetime")
        }
    }

    static func price(of product: Product) -> String {
        switch product.id {
        case ProProduct.yearly: String(localized: "\(product.displayPrice) a year")
        case ProProduct.monthly: String(localized: "\(product.displayPrice) a month")
        default: product.displayPrice
        }
    }

    private func load() async {
        loadFailed = false
        do {
            let found = try await Product.products(for: ProProduct.all)
            products = ProProduct.all.compactMap { id in found.first { $0.id == id } }
            loadFailed = products.isEmpty
            trialLength = await Self.freeTrialLength(of: products.first { $0.id == ProProduct.yearly })
        } catch {
            loadFailed = true
        }
    }

    private func buy() async {
        guard let product = chosenProduct else { return }
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            await handle(.success(try await purchase(product)))
        } catch {
            await handle(.failure(error))
        }
    }

    private func handle(_ result: Result<Product.PurchaseResult, any Error>) async {
        switch result {
        case .success(.success(let verification)):
            // Charged, but this device couldn't confirm it with the App Store: say so, and
            // how to get Pro, rather than nothing.
            if await pro?.handle(verification) == false {
                purchaseError = String(localized: "The App Store couldn't confirm this purchase on this device yet. In a moment, tap Restore Purchases.")
            }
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
}

/// One plan to choose: its name and what it comes to, its price, and a mark when chosen.
private struct PlanRow: View {
    let title: String
    let detail: String
    let price: String
    let badge: String?
    let isChosen: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(spacing: 12) {
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(title).font(.headline)
                        if let badge {
                            Text(badge)
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.tint, in: Capsule())
                                .foregroundStyle(.white)
                        }
                    }
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(price)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.background, in: .rect(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary), lineWidth: isChosen ? 2 : 1)
            }
            .contentShape(.rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

extension ProPaywallView {
    /// "14 days": the yearly plan's free trial, where it has one and this Apple Account
    /// hasn't had it. Only the yearly plan has one (Docs/product_strategy.md §5).
    static func freeTrialLength(of product: Product?) async -> String? {
        guard let subscription = product?.subscription,
              let offer = subscription.introductoryOffer, offer.paymentMode == .freeTrial,
              await subscription.isEligibleForIntroOffer
        else { return nil }
        return length(of: offer.period)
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
                Text("Know when a saved product's price drops.")
            }
        case .moments:
            ProFeatureRow(symbol: "bell.badge", title: "Moments") {
                Text("Reminders at the right time: to read, before events, before sales end.")
            }
        case .highlights:
            ProFeatureRow(symbol: "highlighter", title: "All your highlights together") {
                Text("Every highlight on a page in one item, in your colors, and on the page again in Safari. Free keeps \(HighlightRecord.freeLimitPerPage) per page.")
            }
        case .briefs:
            ProFeatureRow(symbol: "doc.text.magnifyingglass", title: "Briefs") {
                Text("Each group summed up, with next steps.")
            }
        case .smartGroups:
            ProFeatureRow(symbol: "square.stack.3d.up", title: "Unlimited smart groups") {
                Text("Free keeps \(FreeTier.smartGroups). Your own groups are always unlimited.")
            }
        case .groupPrices:
            ProFeatureRow(symbol: "chart.bar.xaxis", title: "Compare prices") {
                Text("The same product from several shops, side by side.")
            }
        case .bookScans:
            ProFeatureRow(symbol: "book.pages", title: "Whole book scans") {
                Text("Many pages in one searchable PDF.")
            }
        case .addFromLater:
            ProFeatureRow(symbol: "plus.rectangle.on.folder", title: "Add from Later in a group") {
                Text("Pick saves from Later right inside your groups.")
            }
        case .savedCopies:
            ProFeatureRow(symbol: "arrow.clockwise.icloud", title: "Saved articles kept current") {
                Text("Copies updated as their pages change, and kept in iCloud on all your devices.")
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
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                detail
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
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
