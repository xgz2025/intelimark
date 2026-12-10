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
import Charts
import PhotosUI
import UniformTypeIdentifiers
import Model
import Library
import Extraction
import Store

/// What a Check Price found, in a sentence.
extension PriceCheckOutcome {
    func message(currency: String?) -> String {
        switch self {
        case .dropped(let from, let to, _):
            String(localized: "Down to \(ItemRecord.money(to, currency: currency)) from \(ItemRecord.money(from, currency: currency)).")
        case .rose(let from, let to, _):
            String(localized: "Up to \(ItemRecord.money(to, currency: currency)) from \(ItemRecord.money(from, currency: currency)).")
        case .unchanged(let price):
            String(localized: "Still \(ItemRecord.money(price, currency: currency)).")
        case .found(let price):
            String(localized: "Now \(ItemRecord.money(price, currency: currency)).")
        case .unavailable:
            String(localized: "The shop's page didn't show Laterwise a price; the price you saved stays. Open the shop's page in Laterwise (the shop may want to check you're a person), or read it from a screenshot.")
        }
    }
}

/// A product's price: now, since it was saved, its history, and Check Price.
struct ProductPriceSection: View {
    let item: ItemRecord
    let services: LibraryServices
    /// The kept groups it's in: one may set its Auto Price Watch.
    var groups: [GroupRecord] = []
    @State private var isChecking = false
    @State private var result: String?
    @State private var targetText = ""
    @FocusState private var isEditingTarget: Bool
    @State private var isReadingPicture = false
    @State private var pictureMentions: [PriceText.Mention] = []
    @State private var showsMentions = false
    @State private var showsShopPage = false
    @State private var showsWatchPaywall = false
    @Environment(\.rowSheets) private var rowSheets
    @Environment(ProAccess.self) private var pro: ProAccess?
    #if os(iOS)
    @State private var picture: PhotosPickerItem?
    #else
    @State private var showsImporter = false
    #endif

    private var product: ProductFields? { item.typedFields?.product }
    private var link: URL? { item.canonicalURL.flatMap { URL(string: $0) } }

    /// A price tag photographed in a shop: no page to read, its price is the tag's.
    private var isFromShelf: Bool { link == nil && item.kind == .image }

    private var needsSignIn: Bool { item.typedFields?.needsSignIn == true && product?.price == nil }
    /// Only the shop's app shows it (多多买菜): no page to open here, only a screenshot to read.
    private var opensOnlyInApp: Bool { ShopLink.opensOnlyInApp(link) }

    var body: some View {
        Group {
            priceSection
            if isFromShelf { shelfSection } else { manualCheckSection }
        }
        .confirmationDialog("Which Is the Price?", isPresented: $showsMentions, titleVisibility: .visible) {
            ForEach(pictureMentions, id: \.self) { mention in
                Button {
                    record(mention)
                } label: {
                    Text(verbatim: "\(ItemRecord.money(mention.price, currency: mention.currency ?? product?.currency)) · \(mention.line)")
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Prices read from the picture. Pick the one you'd pay now.")
        }
        .sheet(isPresented: $showsShopPage) {
            if let link {
                ShopPageSheet(item: item, url: link, services: services)
            }
        }
        .sheet(isPresented: $showsWatchPaywall) {
            ProPaywallView(feature: .priceWatch)
        }
        .onAppear { targetText = Self.text(for: item.targetPrice) }
        .onChange(of: item.targetPrice) { _, price in
            if !isEditingTarget { targetText = Self.text(for: price) }
        }
    }

    /// The price now, the one wanted, Auto Price Watch and the price's history.
    private var priceSection: some View {
        Section {
            if opensOnlyInApp, product?.price == nil {
                Label(
                    "Only the shop's app shows this item (多多买菜), so Laterwise can't read it from the web. Take a screenshot of it in the app and read the price from that.",
                    systemImage: "iphone"
                )
                .font(.callout)
                .foregroundStyle(.orange)
            } else if needsSignIn {
                // The way to the sign-in, right under why it's needed.
                VStack(alignment: .leading, spacing: 8) {
                    Label(
                        "The shop shows this item only to people signed in. Sign in once on its page here: Laterwise remembers it and reads the price.",
                        systemImage: "person.crop.circle.badge.exclamationmark"
                    )
                    .font(.callout)
                    .foregroundStyle(.orange)
                    if link != nil {
                        Button("Sign In on the Shop's Page", systemImage: "globe") { openShopPage() }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                    }
                }
            } else if product?.price == nil, item.extractVersion > 0, link != nil {
                // Read, and no price found: the way to it, right where the price would be.
                VStack(alignment: .leading, spacing: 8) {
                    Label(
                        "Laterwise couldn't read the price on the shop's page by itself. Open the page here: answer any check the shop shows, or pick a size, and the price it shows is read.",
                        systemImage: "tag"
                    )
                    .font(.callout)
                    .foregroundStyle(.orange)
                    Button("Open Shop Page", systemImage: "globe") { openShopPage() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }
            }
            LabeledContent {
                HStack(spacing: 4) {
                    TextField("None", text: $targetText)
                        .multilineTextAlignment(.trailing)
                        .focused($isEditingTarget)
                        .onSubmit { saveTarget() }
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                    if let currency = product?.currency {
                        // "$", "¥", "€": the symbol people know, not the ISO code.
                        Text(Self.symbol(for: currency)).foregroundStyle(.secondary)
                    }
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Target Price")
                    Text("Tell me when it's at or under this")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .onChange(of: isEditingTarget) { _, editing in
                if !editing { saveTarget() }
            }
            if let status = targetStatus {
                Label(status.text, systemImage: status.reached ? "checkmark.circle.fill" : "arrow.down.circle")
                    .foregroundStyle(status.reached ? .green : .secondary)
                    .font(.callout)
            }
            if !isFromShelf { autoPriceWatch }
            if let history = product?.priceHistory, history.count >= 2 {
                Chart(history, id: \.at) { point in
                    LineMark(x: .value("Date", point.at), y: .value("Price", point.price))
                        .interpolationMethod(.stepEnd)
                    PointMark(x: .value("Date", point.at), y: .value("Price", point.price))
                        .symbolSize(20)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                // Short numeric dates, a few of them: "11/9" (Japanese, Chinese, US English),
                // "9/11" where the day comes first. The default labels ("11月9日") are cut off.
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) {
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.month(.defaultDigits).day())
                    }
                }
                .chartYAxis {
                    AxisMarks { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let price = value.as(Double.self) {
                                Text(verbatim: ItemRecord.money(price, currency: product?.currency))
                            }
                        }
                    }
                }
                .frame(height: 140)
                .accessibilityLabel(Text("Price history"))
            }
        } header: {
            Text("Price")
        } footer: {
            if let checked = product?.checkedAt {
                Text("Checked \(checked.formatted(.relative(presentation: .named))).")
            }
        }
    }

    /// Checking the price by hand: Laterwise reads the page now, the person looks at it
    /// in Laterwise, or a screenshot is read. One width for all three.
    private var manualCheckSection: some View {
        Section {
            VStack(spacing: 8) {
                Button {
                    check()
                } label: {
                    HStack {
                        Label("Check Price", systemImage: "arrow.clockwise")
                        Spacer()
                        if isChecking { ProgressView().controlSize(.small) }
                    }
                    .frame(maxWidth: .infinity)
                }
                .disabled(isChecking || item.canonicalURL == nil)
                .help(Text("Read the shop's page again for its current price"))
                if link != nil, !opensOnlyInApp {
                    Button {
                        openShopPage()
                    } label: {
                        HStack {
                            if needsSignIn {
                                Label("Sign In on the Shop's Page…", systemImage: "person.crop.circle")
                            } else {
                                Label("Open Shop Page…", systemImage: "globe")
                            }
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .help(Text("See the page here: answer the shop's checks or pick a size, then use the price it shows"))
                }
                readFromPicture
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            if let result {
                Text(result)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Manual Price Check")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                // Its price is for a store or a ZIP code: set once on its page, kept for checks.
                if ShopLink.pricesByPlace(link) {
                    Label(
                        "This shop's prices depend on the store's location or your ZIP code. Open its page here and choose them there once: Laterwise keeps them for every check.",
                        systemImage: "location"
                    )
                }
                Text("Check Price reads the shop's page on this device, as a browser shows it. If the shop shows its price only to signed-in people, or the price read isn't the one you'd pay, open the shop's page: sign in there, or pick the price on the page. A price only the shop's app shows can be read from a screenshot.")
            }
        }
    }

    /// Where a price tag's price came from, and how it's updated: by its tag again.
    private var shelfSection: some View {
        Section {
            if let store = product?.store {
                LabeledContent("Shop") { Text(verbatim: store) }
            }
            if let barcode = product?.barcode {
                LabeledContent("Barcode") {
                    Text(verbatim: barcode)
                        .monospacedDigit()
                        .textSelection(.enabled)
                }
            }
        } header: {
            Text("From the Shelf")
        } footer: {
            Text("Its price was read from the shop's price tag. Next time you're there, scan the tag again (Add, then Scan Price Tag): the new price is added here.")
        }
    }

    /// What Default means for it, or that its own setting stands in for its group's.
    private var watchCaption: Text? {
        if item.priceWatch != nil {
            guard let watching = watchingGroup else { return nil }
            return Text("Choose Default to follow its group “\(watching.group.displayTitle)”")
        }
        return item.targetPrice == nil ? Text("Off until you set a target price") : Text("Daily: it has a target price")
    }

    /// The shop's page in Laterwise's browser. From the window's root where there is
    /// one: a sheet from this section was presented again on every redraw of the list.
    private func openShopPage() {
        if let rowSheets, let link {
            rowSheets.shopPage = ShopPageRequest(item: item, url: link)
        } else {
            showsShopPage = true
        }
    }

    /// Opens the paywall from the window's root, where there is one.
    private func showPaywall(_ feature: ProFeature) {
        if let rowSheets {
            rowSheets.paywall = PaywallRequest(feature: feature)
        } else {
            showsWatchPaywall = true
        }
    }

    /// Its active groups' Auto Price Watch settings.
    private var groupWatches: [PriceWatch?] {
        groups.filter { $0.status == .active }.map(\.priceWatch)
    }

    /// The group whose Auto Price Watch applies to it: the one checking most often.
    private var watchingGroup: (group: GroupRecord, watch: PriceWatch)? {
        groups
            .filter { $0.status == .active }
            .compactMap { group -> (group: GroupRecord, watch: PriceWatch)? in
                guard let watch = group.priceWatch, watch != .off else { return nil }
                return (group, watch)
            }
            .min { $0.watch == .daily && $1.watch != .daily }
    }

    /// How often it's checked now: its own setting, its groups', or its target price's.
    private var effectiveWatch: PriceWatch {
        PriceWatch.effective(own: item.priceWatch, groups: groupWatches, hasTargetPrice: item.targetPrice != nil)
    }

    /// "Next check tomorrow": when Auto Price Watch next reads it, or reminds the
    /// person to look where Laterwise can't read the page.
    private var nextCheck: Text? {
        // Only what's in play is watched (`watchedProducts`): not a done or trashed one.
        guard [.inbox, .active].contains(item.status), item.canonicalURL != nil,
              let interval = effectiveWatch.interval
        else { return nil }
        let due = (product?.checkedAt ?? item.createdAt).addingTimeInterval(interval)
        if due <= Date() {
            return opensOnlyInApp ? Text("Reminder due now") : Text("Next check in the next few hours")
        }
        let when = due.formatted(.relative(presentation: .named))
        return opensOnlyInApp ? Text("Next reminder \(when)") : Text("Next check \(when)")
    }

    private static func title(for watch: PriceWatch) -> LocalizedStringKey {
        switch watch {
        case .off: "Off"
        case .daily: "Daily"
        case .weekly: "Weekly"
        }
    }

    /// "Auto Price Watch", what decides it and when it next runs.
    private func watchLabel(caption: Text?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Auto Price Watch")
            if let caption {
                caption
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let nextCheck {
                Label { nextCheck } icon: { Image(systemName: "clock") }
                    .font(.caption)
                    .foregroundStyle(.tint)
            }
        }
    }

    /// Auto Price Watch, how often the price is checked (Pro). A group's setting is shown
    /// as the group's, set there rather than again here; otherwise the product's own
    /// setting, or Default (Daily with a target price, else Off). Without Pro, a button
    /// that says what it does and opens the paywall.
    @ViewBuilder
    private var autoPriceWatch: some View {
        if pro?.isPro == true {
            if item.priceWatch == nil, let watching = watchingGroup {
                LabeledContent {
                    Text(Self.title(for: watching.watch))
                } label: {
                    watchLabel(caption: Text("Set by its group “\(watching.group.displayTitle)”, in the group's menu"))
                }
            } else {
                let (items, id) = (services.items, item.id)
                Picker(selection: Binding(
                    get: { item.priceWatch },
                    set: { watch in performEdit { try await items.setPriceWatch(watch, forItem: id) } }
                )) {
                    Text("Default").tag(PriceWatch?.none)
                    Text("Off").tag(PriceWatch?.some(.off))
                    Text("Daily").tag(PriceWatch?.some(.daily))
                    Text("Weekly").tag(PriceWatch?.some(.weekly))
                } label: {
                    watchLabel(caption: watchCaption)
                }
            }
        } else {
            // Not as a row's value: there the button's symbol took the row's gray, the
            // same as its fill, and couldn't be seen.
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Auto Price Watch")
                    Text("Checks it daily or weekly, and tells you when it drops")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                // Short, to sit level with the title beside it; the paywall says the rest.
                Button {
                    showPaywall(.priceWatch)
                } label: {
                    Label("Unlock", systemImage: "sparkles")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.mini)
                .help(Text("Check this price daily or weekly with Pro"))
            }
        }
    }

    /// A screenshot of the shop's page or app: its prices read on this device, for the
    /// person to pick the real one (an app's own page, a price behind a sign-in).
    @ViewBuilder
    private var readFromPicture: some View {
        let isReading = isReadingPicture
        #if os(iOS)
        PhotosPicker(selection: $picture, matching: .images, photoLibrary: .shared()) { Self.pictureLabel(isReading: isReading) }
            .disabled(isReadingPicture)
            .onChange(of: picture) { _, selection in
                guard let selection else { return }
                picture = nil
                isReadingPicture = true
                Task {
                    let data = try? await selection.loadTransferable(type: Data.self)
                    await readPrices(in: data)
                }
            }
        #else
        Button { showsImporter = true } label: { Self.pictureLabel(isReading: isReading) }
            .disabled(isReadingPicture)
            .help(Text("Choose a screenshot of the product's page; Laterwise reads its prices on this Mac"))
            .fileImporter(isPresented: $showsImporter, allowedContentTypes: [.image]) { result in
                guard case .success(let url) = result else { return }
                isReadingPicture = true
                Task {
                    let accessing = url.startAccessingSecurityScopedResource()
                    let data = try? Data(contentsOf: url)
                    if accessing { url.stopAccessingSecurityScopedResource() }
                    await readPrices(in: data)
                }
            }
        #endif
    }

    nonisolated private static func pictureLabel(isReading: Bool) -> some View {
        HStack {
            Label("Read Price from Screenshot…", systemImage: "text.viewfinder")
            Spacer()
            if isReading { ProgressView().controlSize(.small) }
        }
        .frame(maxWidth: .infinity)
    }

    private func readPrices(in data: Data?) async {
        defer { isReadingPicture = false }
        guard let data, let text = try? await VisionImageAnalyzer().analyze(imageData: data).text else {
            result = String(localized: "Laterwise couldn't read any text in that picture.")
            return
        }
        let mentions = PriceText.all(in: text)
        if mentions.isEmpty {
            result = String(localized: "No price found in that picture. Try a screenshot that shows the price.")
        } else {
            result = nil
            pictureMentions = mentions
            // Not while the photo picker is still going away: one presentation at a time.
            try? await Task.sleep(for: .milliseconds(450))
            showsMentions = true
        }
    }

    private func record(_ mention: PriceText.Mention) {
        let (items, id) = (services.items, item.id)
        let currency = mention.currency ?? product?.currency
        result = String(localized: "Now \(ItemRecord.money(mention.price, currency: currency)).")
        performEdit { _ = try await items.recordPrice(mention.price, currency: currency, origin: .user, forItem: id) }
    }

    /// How the price stands against the target.
    private var targetStatus: (text: String, reached: Bool)? {
        guard let target = item.targetPrice, let price = product?.price else { return nil }
        if price <= target { return (String(localized: "At or under your target."), true) }
        let gap = ItemRecord.money(price - target, currency: product?.currency)
        return (String(localized: "\(gap) above your target."), false)
    }

    /// "USD" → "$" (or "US$" where the dollar is someone else's), "CNY" → "¥".
    static func symbol(for currency: String) -> String {
        var format = FloatingPointFormatStyle<Double>.Currency(code: currency)
        format = format.precision(.fractionLength(0))
        let sample = 0.0.formatted(format)
        let symbol = sample.filter { !$0.isNumber && !$0.isWhitespace && $0 != "\u{00A0}" }
        return symbol.isEmpty ? currency : symbol
    }

    static func text(for price: Double?) -> String {
        price.map { $0.formatted(.number.precision(.fractionLength(0...2)).grouping(.never)) } ?? ""
    }

    /// "299", "299.5", "1 299,90": the number typed, read in the person's locale.
    static func parse(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        if let number = formatter.number(from: trimmed.replacingOccurrences(of: " ", with: "")) {
            return number.doubleValue
        }
        return Double(trimmed.filter { $0.isNumber || $0 == "." })
    }

    private func saveTarget() {
        let price = Self.parse(targetText)
        guard price != item.targetPrice else { return }
        let (items, id) = (services.items, item.id)
        performEdit { try await items.setTargetPrice(price, forItem: id) }
    }

    private func check() {
        isChecking = true
        result = nil
        let (checkPrices, id, currency) = (services.checkPrices, item.id, product?.currency)
        Task {
            let outcome = await checkPrices([id])[id] ?? .unavailable
            result = outcome.message(currency: currency)
            isChecking = false
        }
    }
}

/// A group's products side by side, cheapest first: what comparing is for. Each row
/// leads with its shop, since the product is the same in all; a dearer one says by how
/// much. Pro checks the whole group from the group's header; one shop is checked from
/// its row's menu or a swipe.
struct ComparisonSection: View {
    let members: [ItemRecord]
    let services: LibraryServices
    /// Products being checked, and what each check found: kept by the group's screen, as
    /// this section is built again when a check records its price.
    @Binding var checking: Set<String>
    @Binding var results: [String: String]
    /// Takes a product out of the group (it stays in the library).
    let removeFromGroup: (String) -> Void

    /// Cheapest first; those without a price (or in another currency) after.
    private var ranked: [ItemRecord] {
        let currency = ProductMatching.mainCurrency(of: members)
        return members.sorted { lhs, rhs in
            let left = lhs.typedFields?.product, right = rhs.typedFields?.product
            let leftComparable = left?.price != nil && left?.currency == currency
            let rightComparable = right?.price != nil && right?.currency == currency
            if leftComparable != rightComparable { return leftComparable }
            return (left?.price ?? .infinity) < (right?.price ?? .infinity)
        }
    }

    /// What tells a product from the others: its variant first ("Berry"), where its name
    /// doesn't say it already.
    static func detail(_ name: String, variant: String?) -> String {
        guard let variant, !ProductVariant.isNamed(variant, in: name) else { return name }
        return variant + " · " + name
    }

    var body: some View {
        let sorted = ranked
        let currency = ProductMatching.mainCurrency(of: members)
        let cheapest = ProductMatching.cheapest(members, currency: currency)
        let names = members.map { $0.card.title }
        let brand = members.lazy.compactMap { $0.typedFields?.product?.brand }.first
        Section {
            ForEach(sorted, id: \.listID) { item in
                let product = item.typedFields?.product
                VStack(alignment: .leading, spacing: 2) {
                    NavigationLink(value: ItemLink(id: item.id)) {
                        ComparisonRow(
                            item: item,
                            detail: Self.detail(
                                ProductMatching.distinctiveName(item.card.title, among: names, brand: brand), variant: product?.variant
                            ),
                            isCheapest: cheapest != nil && product?.price == cheapest && product?.currency == currency,
                            gap: ProductMatching.priceGap(
                                price: product?.price, currency: product?.currency, cheapest: cheapest, cheapestCurrency: currency
                            ),
                            isChecking: checking.contains(item.id)
                        )
                    }
                    if let result = results[item.id] {
                        Text(result)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .contextMenu {
                    Button("Check Price", systemImage: "arrow.clockwise") { check(item) }
                        .disabled(item.canonicalURL == nil || checking.contains(item.id))
                    Button("Remove from Group", systemImage: "minus.circle") { removeFromGroup(item.id) }
                }
                .swipeActions(edge: .leading) {
                    Button("Check Price", systemImage: "arrow.clockwise") { check(item) }
                        .tint(.blue)
                        .disabled(item.canonicalURL == nil || checking.contains(item.id))
                }
                .swipeActions(edge: .trailing) {
                    Button("Remove", systemImage: "minus.circle") { removeFromGroup(item.id) }
                        .tint(.red)
                }
            }
        } header: {
            Text("Compare")
        } footer: {
            Text("Cheapest first. Prices are as each shop's page last showed them.")
        }
    }

    private func check(_ item: ItemRecord) {
        let (checkPrices, id, currency) = (services.checkPrices, item.id, item.typedFields?.product?.currency)
        checking.insert(id)
        results[id] = nil
        Task {
            let outcome = await checkPrices([id])[id] ?? .unavailable
            results[id] = outcome.message(currency: currency)
            checking.remove(id)
        }
    }
}

/// Checks every product in a group at once, from the group's header: Pro. Free
/// checks them one by one in the Compare list.
struct GroupPriceCheckButton: View {
    let itemIDs: [String]
    let services: LibraryServices
    let isPro: Bool
    @Binding var summary: String?
    @State private var isChecking = false
    @State private var showsPaywall = false

    var body: some View {
        Group {
            if isChecking {
                ProgressView().controlSize(.small)
            } else {
                Button {
                    if isPro { check() } else { showsPaywall = true }
                } label: {
                    Label(isPro ? LocalizedStringKey("Check Prices") : "Check All with Pro", systemImage: isPro ? "arrow.clockwise" : "lock")
                        .labelStyle(.titleAndIcon)
                        .lineLimit(1)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(Text("Read each shop's page again for its current price"))
            }
        }
        .sheet(isPresented: $showsPaywall) {
            ProPaywallView(feature: .groupPrices)
        }
    }

    private func check() {
        isChecking = true
        summary = nil
        let (checkPrices, ids) = (services.checkPrices, itemIDs)
        Task {
            let outcomes = await checkPrices(ids)
            let dropped = outcomes.values.filter { if case .dropped = $0 { true } else { false } }.count
            let unreadable = outcomes.values.filter { $0 == .unavailable }.count
            var parts: [String] = []
            parts.append(dropped == 0 ? String(localized: "No price drops.") : String(localized: "\(dropped) got cheaper."))
            if unreadable > 0 { parts.append(String(localized: "\(unreadable) shops didn't show a price; their saved prices stay.")) }
            summary = parts.joined(separator: " ")
            isChecking = false
        }
    }
}

private struct ComparisonRow: View {
    let item: ItemRecord
    /// What tells this product from the others: its variant, size or shade.
    let detail: String
    let isCheapest: Bool
    /// How much more it costs than the cheapest ("+$4.20"), in the same currency.
    let gap: String?
    let isChecking: Bool

    var body: some View {
        let card = item.card
        let product = item.typedFields?.product
        let shop = ShopName.readable(
            store: product?.store, siteName: item.siteName, host: item.canonicalURL.flatMap { URL(string: $0) }?.host()
        )
        HStack(spacing: 12) {
            // Every row has a picture, so the names line up.
            ItemThumbnail(url: (product?.imageURL ?? item.heroImageURL).flatMap(URL.init(string:)), symbolName: "bag")
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                // The shop is what differs from row to row; the product, below, is the same.
                Text(verbatim: shop ?? card.title)
                    .lineLimit(shop == nil ? 2 : 1)
                if shop != nil {
                    Text(verbatim: detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 6) {
                    if isChecking { ProgressView().controlSize(.small) }
                    Text(card.figure ?? "—")
                        .font(.body.weight(.semibold).monospacedDigit())
                }
                if card.isUnderTarget {
                    Text("Under target")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                } else if isCheapest {
                    Text("Lowest")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                } else if let gap {
                    Text(verbatim: gap)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("\(gap) more than the lowest"))
                } else if let change = card.change {
                    Text(change)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(card.isDrop ? .green : .red)
                }
            }
            .layoutPriority(1)
        }
        .accessibilityElement(children: .combine)
    }
}
