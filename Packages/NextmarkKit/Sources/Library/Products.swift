//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Foundation
import GRDB
import Model

/// What Check Price found.
public enum PriceCheckOutcome: Sendable, Equatable {
    case dropped(from: Double, to: Double, currency: String?)
    case rose(from: Double, to: Double, currency: String?)
    case unchanged(Double)
    /// First price seen.
    case found(Double)
    /// The page couldn't be read, or showed no price (it needs a browser, or a sign-in).
    case unavailable
}

/// What a check of a product's page found: its price, and whether it's back in stock.
public struct PriceCheckResult: Sendable, Equatable {
    public var outcome: PriceCheckOutcome
    /// It was sold out, and the page says it can be bought again.
    public var isBackInStock: Bool

    public init(outcome: PriceCheckOutcome, isBackInStock: Bool = false) {
        self.outcome = outcome
        self.isBackInStock = isBackInStock
    }
}

/// Products saved to compare before buying (Docs/save_types.md): their prices over
/// time, and similar products kept together in a comparison group.
extension ItemRepository {
    /// Records a price seen for a product. Returns the price before it, if any.
    @discardableResult
    /// - Parameter origin: Where the price was read (the page's data, what it showed, or
    ///   the person's pick from a screenshot); a price the person confirmed stays theirs.
    public func recordPrice(
        _ price: Double, currency: String?, origin: FieldOrigin? = nil, forItem id: String, now: Date = Date()
    ) async throws -> Double? {
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id) else { return nil }
            var fields = item.typedFields ?? TypedFields()
            var product = fields.product ?? ProductFields(name: item.displayTitle, store: item.siteName, origin: origin ?? .page)
            let before = product.price
            // "¥" read on a Japanese shop's page is yen, on a Chinese shop's yuan; a price kept
            // before in the other is relabelled, its history kept (the same shop, the same money).
            let shop = item.canonicalURL.flatMap { URL(string: $0) }
            product.currency = ShopLink.currency(product.currency, at: shop)
            product.record(price: price, currency: ShopLink.currency(currency, at: shop), at: now)
            if let origin, product.origin != .user || origin == .user { product.origin = origin }
            fields.product = product
            // Read at last: the sign-in, if one was needed, is done.
            fields.needsSignIn = nil
            item.typedFields = fields
            item.updatedAt = now
            try item.update(db)
            return before
        }
    }

    /// The product already saved from this shop's shelf (a price tag scanned before):
    /// the same barcode, or without one the same name, at the same shop. Saved again,
    /// it's this item's price that's recorded, not a second item.
    public func shelfProduct(barcode: String?, name: String, store: String) async throws -> ItemRecord? {
        let shop = store.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !shop.isEmpty else { return nil }
        return try await database.writer.read { db in
            try ItemRecord
                .filter(Column("status") != ItemStatus.trashed.rawValue)
                .filter(Column("typedFields").like("%\"product\"%"))
                .order(Column("createdAt").desc)
                .fetchAll(db)
                .first { item in
                    guard let product = item.typedFields?.product,
                          product.store?.trimmingCharacters(in: .whitespacesAndNewlines).localizedCaseInsensitiveCompare(shop) == .orderedSame
                    else { return false }
                    if let barcode, let saved = product.barcode { return barcode == saved }
                    return ProductMatching.similarity(product.name ?? item.displayTitle, name) >= 0.8
                }
        }
    }

    /// The shops price tags were scanned in, the most recent first.
    public func shelfShops(limit: Int = 8) async throws -> [String] {
        try await database.writer.read { db in
            var shops: [String] = []
            let items = try ItemRecord
                .filter(Column("kind") == ItemKind.image.rawValue && Column("typedFields").like("%\"product\"%"))
                .order(Column("createdAt").desc)
                .limit(200)
                .fetchAll(db)
            for item in items {
                guard let store = item.typedFields?.product?.store, !shops.contains(store) else { continue }
                shops.append(store)
                if shops.count == limit { break }
            }
            return shops
        }
    }

    /// The page's words as a browser showed them, when the page read without scripts
    /// had fewer: what the summary is written from.
    public func fillContentText(_ text: String, forItem id: String, now: Date = Date()) async throws {
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id), (item.contentText?.count ?? 0) < text.count else { return }
            item.contentText = text
            item.updatedAt = now
            try item.update(db)
        }
    }

    /// The words of the item's own page as a browser showed it (`name`: the product's
    /// name there), where the words kept, and the title and summary made from them,
    /// were another page's: the shop's home page or its sign-in, where a request that
    /// wasn't signed in was sent (JD's "京东(JD.COM)-正品低价…"), or a page that
    /// doesn't name the product the page now names. Those give way, and the item is
    /// understood again from these: at once when `understandAgain`, else by the caller.
    /// Call before filling in the page's name and description. Returns whether it did.
    @discardableResult
    public func replaceStandInPage(
        _ text: String, name: String?, forItem id: String, understandAgain: Bool = true, now: Date = Date()
    ) async throws -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 200 else { return false }
        return try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id), Self.keptAnotherPage(item, comparedWith: text, name: name)
            else { return false }
            item.contentText = text
            // Made from the other page's words: made again from these. The version stays:
            // a lower one would lose to another device's copy of the old ones.
            item.aiTitle = nil
            item.summary = nil
            if PageText.isShopBlurb(item.typedFields?.pageDescription) { item.typedFields?.pageDescription = nil }
            if PageText.isShopBlurb(item.typedFields?.product?.description) { item.typedFields?.product?.description = nil }
            item.updatedAt = now
            try item.update(db)
            let pending = try JobRecord
                .filter(Column("itemID") == id && Column("stage") == PipelineStage.understand.rawValue)
                .fetchCount(db)
            if understandAgain, pending == 0 {
                var job = JobRecord(itemID: id, stage: .understand, notBefore: now)
                try job.insert(db)
            }
            return true
        }
    }

    /// Whether what the item keeps of its page came from another page: one only the
    /// shop's (its name, slogan or own description) or a sign-in, by its title or the
    /// words made from it; or words that don't name the product that `text`, its own
    /// page's, does.
    static func keptAnotherPage(_ item: ItemRecord, comparedWith text: String, name: String?) -> Bool {
        let shops: (String?) -> Bool = { PageText.namesOnlyTheShop($0) || PageText.isGate(title: $0) || PageText.isShopBlurb($0) }
        if shops(item.sourceTitle) || shops(item.aiTitle) { return true }
        if [item.summary, item.typedFields?.pageDescription, item.typedFields?.product?.description].contains(where: PageText.isShopBlurb) {
            return true
        }
        // The name's start, as both pages would write it ("普利司通（Bridgestone）…").
        guard let kept = item.contentText, let name else { return false }
        let squeezed: (String) -> String = { $0.lowercased().filter { !$0.isWhitespace } }
        let key = String(squeezed(name).prefix(8))
        guard key.count >= 4 else { return false }
        return squeezed(text).contains(key) && !squeezed(String(kept.prefix(20_000))).contains(key)
    }

    /// The page's description as a browser got it, when the page read without scripts
    /// had none (it was a robot check, or the shop sends its tags only to browsers), or
    /// had only the shop's description of itself (its home page's, where it sent a
    /// request that wasn't signed in).
    public func fillPageDescription(_ text: String, forItem id: String, now: Date = Date()) async throws {
        guard !PageText.isShopBlurb(text), let description = TypedFields.describing(text) else { return }
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id) else { return }
            var fields = item.typedFields ?? TypedFields()
            let replaceable = { (text: String?) in text.map(PageText.isShopBlurb) ?? true }
            guard replaceable(fields.pageDescription), replaceable(fields.product?.description) else { return }
            fields.pageDescription = description
            if fields.product?.description != nil { fields.product?.description = nil }
            item.typedFields = fields
            item.updatedAt = now
            try item.update(db)
        }
    }

    /// The product's name as its page showed it, where the item has only a stand-in for
    /// one: its link's host ("mobile.yangkeduo.com", "e.tb.cn"), its site's name, a
    /// shop's own name or slogan ("拼多多", "商品详情", "京东(JD.COM)-正品低价…"), or a
    /// sign-in page's title ("京东-欢迎登录"), a price or a tab's label ("￥10.80 x 3期",
    /// "用户评价·600+"). A name the person gave, or the app's share gave ("「MacBook
    /// Air」"), stays.
    public func fillProductName(_ name: String, forItem id: String, now: Date = Date()) async throws {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count >= 4, !PageText.namesOnlyTheShop(name), !PageText.isPriceLike(name), !PageText.isTabLabel(name) else { return }
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id), item.userTitle == nil else { return }
            let host = item.canonicalURL.flatMap { URL(string: $0)?.host() }
            let standIns = Set([host, host.map { $0.hasPrefix("www.") ? String($0.dropFirst(4)) : $0 }, item.siteName].compactMap { $0 })
            let isStandIn: (String?) -> Bool = { text in
                guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return true }
                // A price or a tab's label taken for a name ("￥10.80 x 3期", "用户评价·600+") is one too.
                return standIns.contains(text) || PageText.namesOnlyTheShop(text) || PageText.isGate(title: text)
                    || PageText.isPriceLike(text) || PageText.isTabLabel(text)
            }
            var changed = false
            if isStandIn(item.sourceTitle) {
                item.sourceTitle = name
                // A title made from what stood in for the page (the shop's home page, where
                // the item's link led) isn't the product's either.
                item.aiTitle = nil
                changed = true
            }
            if var fields = item.typedFields, var product = fields.product, isStandIn(product.name) {
                product.name = name
                fields.product = product
                item.typedFields = fields
                changed = true
            }
            guard changed else { return }
            item.updatedAt = now
            try item.update(db)
        }
    }

    /// The product's picture as its page showed it, for an item saved without one (the
    /// request at saving got the shop's sign-in or home page, or a robot check).
    public func fillImage(_ address: String, forItem id: String, now: Date = Date()) async throws {
        guard let url = URL(string: PageText.secureImage(address)), url.scheme == "https" else { return }
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id) else { return }
            var changed = false
            // A shop's logo stood in for the product (Pinduoduo's page before sign-in): the
            // product's own picture takes its place.
            func standIn(_ address: String?) -> Bool {
                address == nil || PageText.isLogoImage(address) || ShopLink.sharesItsLogo(item.canonicalURL.flatMap { URL(string: $0) })
            }
            if standIn(item.heroImageURL), item.heroImageURL != url.absoluteString {
                item.heroImageURL = url.absoluteString
                changed = true
            }
            if var fields = item.typedFields, var product = fields.product, standIn(product.imageURL),
               product.imageURL != url.absoluteString {
                product.imageURL = url.absoluteString
                fields.product = product
                item.typedFields = fields
                changed = true
            }
            guard changed else { return }
            item.updatedAt = now
            try item.update(db)
        }
    }

    /// The seller's shop on a marketplace's page ("光明京东自营旗舰店"), in place of the
    /// marketplace's own name or none.
    public func fillStore(_ name: String, forItem id: String, now: Date = Date()) async throws {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count >= 2, !PageText.isTabLabel(name), !PageText.isPriceLike(name) else { return }
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id), var fields = item.typedFields, var product = fields.product,
                  product.store != name
            else { return }
            let (host, siteName) = (item.canonicalURL.flatMap { URL(string: $0)?.host() }, item.siteName)
            let isStandIn = { (text: String?) -> Bool in
                guard let text, !text.isEmpty else { return true }
                return text == host || text == siteName || PageText.namesOnlyTheShop(text)
            }
            guard isStandIn(product.store) else { return }
            product.store = name
            fields.product = product
            item.typedFields = fields
            item.updatedAt = now
            try item.update(db)
        }
    }

    /// The variant the shop's page shows chosen (Amazon's style and size), for a product
    /// saved without one. One it has already, read or given by the person, stays.
    public func fillVariant(_ variant: String, forItem id: String, now: Date = Date()) async throws {
        guard let variant = ProductVariant.joined([variant]) else { return }
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id), var fields = item.typedFields, var product = fields.product,
                  product.variant == nil
            else { return }
            product.variant = variant
            fields.product = product
            item.typedFields = fields
            item.updatedAt = now
            try item.update(db)
        }
    }

    /// The shop's page sent Laterwise to its sign-in: the item says so until it's read.
    public func markNeedsSignIn(forItem id: String, now: Date = Date()) async throws {
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id), item.typedFields?.product?.price == nil,
                  item.typedFields?.needsSignIn != true
            else { return }
            var fields = item.typedFields ?? TypedFields()
            fields.needsSignIn = true
            item.typedFields = fields
            item.updatedAt = now
            try item.update(db)
        }
    }

    /// The page's lower, labelled price ("国补后 ¥24,624"), or none: what the page shows
    /// now. The price itself is recorded apart (`recordPrice`).
    public func recordDeal(_ deal: ProductFields.Deal?, forItem id: String, now: Date = Date()) async throws {
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id), var fields = item.typedFields,
                  var product = fields.product, product.deal != deal
            else { return }
            product.deal = deal
            fields.product = product
            item.typedFields = fields
            item.updatedAt = now
            try item.update(db)
        }
    }

    /// The price before the subsidy or discount the item's price is after, as the page
    /// shows it beside, or none: what the page shows now. Only one above the price.
    public func recordFullPrice(_ full: Double?, forItem id: String, now: Date = Date()) async throws {
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id), var fields = item.typedFields,
                  var product = fields.product
            else { return }
            var full = full
            if let value = full, value <= (product.price ?? .infinity) + 0.005 { full = nil }
            guard product.fullPrice != full else { return }
            product.fullPrice = full
            fields.product = product
            item.typedFields = fields
            item.updatedAt = now
            try item.update(db)
        }
    }

    /// Records whether the product can be bought, as its page says now. Returns true when
    /// it was sold out and is in stock again (noted in `restockedAt`). A page that says
    /// nothing keeps what was known.
    @discardableResult
    public func recordAvailability(_ availability: String?, forItem id: String, now: Date = Date()) async throws -> Bool {
        guard let availability, let stock = ProductFields.stock(of: availability) else { return false }
        return try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id), var fields = item.typedFields,
                  var product = fields.product
            else { return false }
            let restocked = product.stock == .soldOut && stock == .inStock
            guard product.availability != availability else { return false }
            product.availability = availability
            if restocked { product.restockedAt = now }
            fields.product = product
            item.typedFields = fields
            item.updatedAt = now
            try item.update(db)
            return restocked
        }
    }

    /// Notes a check that found no price, so it isn't tried again at once.
    public func markPriceChecked(forItem id: String, now: Date = Date()) async throws {
        try await database.writer.write { db in
            guard var item = try ItemRecord.fetchOne(db, key: id), var fields = item.typedFields, var product = fields.product else { return }
            product.checkedAt = now
            fields.product = product
            item.typedFields = fields
            try item.update(db)
        }
    }

    /// A product's Price Watch as it applies, with what it needs now.
    public struct WatchedProduct: Sendable, Equatable {
        public var id: String
        public var title: String
        public var watch: PriceWatch
        /// When it was last checked, or saved if never.
        public var checkedAt: Date
        /// The last read found the shop's sign-in: it shows the price only to
        /// signed-in people. It's still tried (the person may have signed in in the
        /// shop page sheet since), and the person is reminded to look.
        public var needsSignIn: Bool
        /// Only the shop's app opens its link (多多买菜): never read, only reminded of.
        public var opensOnlyInApp: Bool

        /// Laterwise can't read its price itself: the person is reminded to look.
        public var needsPerson: Bool { needsSignIn || opensOnlyInApp }

        /// When it's next due: the last check, a day or a week on.
        public var dueAt: Date {
            checkedAt.addingTimeInterval(watch.interval ?? .infinity)
        }
    }

    /// Products in play with a Price Watch (`PriceWatch.effective`): their own setting,
    /// their kept groups', or Daily for a product with a target price.
    public func watchedProducts() async throws -> [WatchedProduct] {
        try await database.writer.read { db in try Self.watchedProducts(db) }
    }

    /// Live: the watched products' IDs, for lists to mark them.
    public func watchedProductIDs() -> AsyncThrowingStream<Set<String>, any Error> {
        database.observe { db in Set(try Self.watchedProducts(db).map(\.id)) }
    }

    static func watchedProducts(_ db: Database) throws -> [WatchedProduct] {
        var groupWatches: [String: [PriceWatch?]] = [:]
        for row in try Row.fetchAll(db, sql: """
            SELECT membership.itemID, itemGroup.priceWatch FROM membership
            JOIN itemGroup ON itemGroup.id = membership.groupID
            WHERE membership.excluded = 0 AND itemGroup.state = 'accepted' AND itemGroup.status = 'active'
              AND itemGroup.priceWatch IS NOT NULL
            """) {
            let itemID: String = row["itemID"]
            let watch: String = row["priceWatch"]
            groupWatches[itemID, default: []].append(PriceWatch(rawValue: watch))
        }
        return try ItemRecord
            .filter([ItemStatus.inbox.rawValue, ItemStatus.active.rawValue].contains(Column("status")))
            .filter(Column("canonicalURL") != nil)
            .filter(Column("typedFields").like("%\"product\"%"))
            .fetchAll(db)
            .filter { $0.saveType == .product }
            .compactMap { item -> WatchedProduct? in
                let watch = PriceWatch.effective(
                    own: item.priceWatch, groups: groupWatches[item.id] ?? [], hasTargetPrice: item.targetPrice != nil
                )
                guard watch != .off else { return nil }
                return WatchedProduct(
                    id: item.id, title: item.card.title, watch: watch,
                    checkedAt: item.typedFields?.product?.checkedAt ?? item.createdAt,
                    needsSignIn: item.typedFields?.needsSignIn == true,
                    opensOnlyInApp: ShopLink.opensOnlyInApp(item.canonicalURL.flatMap { URL(string: $0) })
                )
            }
    }

    /// The watched products as the Watching widget shows them, the latest changed first
    /// (`WatchingSnapshot.ordered` puts news before them). Their pictures are where they
    /// are now: the app makes them small for the widget.
    public func watchingProducts(limit: Int = 12) async throws -> [WatchingSnapshot.Product] {
        let watched = Set(try await watchedProducts().map(\.id))
        let items = try await database.writer.read { db in
            try ItemRecord.filter(keys: Array(watched)).fetchAll(db)
        }
        return items
            .sorted { ($0.updatedAt, $0.id) > ($1.updatedAt, $1.id) }
            .prefix(limit)
            .map { item in
                let card = item.card
                let product = item.typedFields?.product
                return WatchingSnapshot.Product(
                    id: item.id,
                    name: card.title,
                    variant: product?.variant.flatMap { ProductVariant.isNamed($0, in: card.title) ? nil : $0 },
                    price: card.figure,
                    change: card.change,
                    isDrop: card.isDrop,
                    target: item.targetPrice.map { ItemRecord.money($0, currency: product?.currency) },
                    isUnderTarget: card.isUnderTarget,
                    isSoldOut: card.isSoldOut,
                    restockedAt: product?.restockedAt,
                    pictureSource: product?.imageURL ?? item.heroImageURL
                )
            }
    }

    /// Watched products due for a check, the longest waiting first; not one only the
    /// shop's app opens.
    public func productIDsDueForPriceCheck(now: Date = Date(), limit: Int) async throws -> [String] {
        try await watchedProducts()
            .filter { $0.dueAt <= now && !$0.opensOnlyInApp }
            .sorted { $0.dueAt < $1.dueAt }
            .prefix(limit)
            .map(\.id)
    }

    /// When to remind the person to look at each watched product Laterwise can't
    /// read itself: when it's next due, but not within the next two hours (a check
    /// just failed while they were here), and in the day, 9:00 to 21:00.
    public func priceCheckReminders(now: Date = Date(), calendar: Calendar = .current) async throws -> [(product: WatchedProduct, at: Date)] {
        try await watchedProducts()
            .filter(\.needsPerson)
            .map { product in
                var at = max(product.dueAt, now.addingTimeInterval(2 * 3600))
                let hour = calendar.component(.hour, from: at)
                if hour < 9 || hour >= 21 {
                    let day = hour < 9 ? at : calendar.date(byAdding: .day, value: 1, to: at) ?? at
                    at = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: day) ?? at
                }
                return (product, at)
            }
    }
}

extension GroupRepository {
    /// Puts a product with the similar products already saved: into their comparison
    /// group, or a new one with them. With `autoAccept` (Pro) it's a group straight
    /// away; otherwise a suggestion. Returns the group's ID, if any.
    @discardableResult
    public func groupSimilarProducts(itemID: String, autoAccept: Bool, now: Date = Date()) async throws -> String? {
        let match = try await database.writer.read { db -> (others: [String], groupID: String?, names: [String], brand: String?)? in
            guard let item = try ItemRecord.fetchOne(db, key: itemID), item.saveType == .product else { return nil }
            let similar = try ItemRecord
                .filter([ItemStatus.inbox.rawValue, ItemStatus.active.rawValue].contains(Column("status")))
                .filter(Column("id") != itemID)
                .filter(Column("typedFields").like("%\"product\"%"))
                .fetchAll(db)
                .filter { $0.saveType == .product && ProductMatching.matches(item, $0) }
            let others = similar.map(\.id)
            guard !others.isEmpty else { return nil }
            // Named by what they're all called, as their rows show them (without the shop's
            // name or code), and by their brand.
            let names = ([item] + similar).map { $0.card.title }
            let brand = ([item] + similar).lazy.compactMap { $0.typedFields?.product?.brand }.first
            // A group of the similar products that's still in play, and that the
            // person hasn't taken this product out of.
            let groupID = try String.fetchOne(db, sql: """
                SELECT membership.groupID FROM membership
                JOIN itemGroup ON itemGroup.id = membership.groupID
                WHERE membership.itemID IN (\(others.map { _ in "?" }.joined(separator: ",")))
                  AND membership.excluded = 0
                  AND itemGroup.state IN ('accepted', 'suggested') AND itemGroup.status = 'active'
                  AND NOT EXISTS (SELECT 1 FROM membership AS own WHERE own.groupID = membership.groupID AND own.itemID = ?)
                GROUP BY membership.groupID
                ORDER BY COUNT(*) DESC
                LIMIT 1
                """, arguments: StatementArguments(others + [itemID]))
            // Already with them (or taken out of their group): nothing to do.
            let alreadyGrouped = try Bool.fetchOne(db, sql: """
                SELECT EXISTS (
                    SELECT 1 FROM membership AS own
                    JOIN membership AS other ON other.groupID = own.groupID
                    WHERE own.itemID = ? AND other.itemID IN (\(others.map { _ in "?" }.joined(separator: ",")))
                )
                """, arguments: StatementArguments([itemID] + others)) ?? false
            return alreadyGrouped ? nil : (others, groupID, names, brand)
        }
        guard let match else { return nil }
        if let groupID = match.groupID {
            try await suggestMembership(itemID: itemID, groupID: groupID, score: 1, now: now)
            if autoAccept { try await confirmItem(itemID, in: groupID, now: now) }
            return groupID
        }
        let title = ProductMatching.groupTitle(for: match.names, brand: match.brand)
        let members = [itemID] + match.others
        if autoAccept {
            return try await createComparisonGroup(title: title, itemIDs: members, now: now)
        }
        return try await addSuggestedGroup(title: title, itemIDs: members, score: 1, now: now)
    }

    /// An accepted smart group, its members confirmed: Pro compares on its own.
    func createComparisonGroup(title: String, itemIDs: [String], now: Date) async throws -> String {
        let id = try await addSuggestedGroup(title: title, itemIDs: itemIDs, score: 1, now: now)
        try await acceptSuggestion(id, now: now)
        return id
    }
}

/// How alike two product names are: shared words (and, for Chinese and Japanese,
/// shared pairs of characters), as a share of the shorter name's.
public enum ProductMatching {
    public static let threshold = 0.4

    static let ignored: Set<String> = [
        "the", "and", "for", "with", "new", "men", "women", "mens", "womens", "unisex", "size", "color", "colour",
        "free", "shipping", "sale", "pack", "set", "inch", "in", "of", "a", "an", "-", "|", "&",
        // Shop and marketing words say nothing about which product it is.
        "amazon", "basics", "essentials", "shein", "temu", "official", "store", "shop", "brand", "style", "fashion",
        "casual", "trendy", "best", "seller", "bestseller", "gift", "gifts", "deal", "deals", "hot", "2024", "2025", "2026",
    ]

    /// Whether two saved products are the same thing, or near enough to compare: the same
    /// product link; else names alike in their telling words, with nothing that says
    /// otherwise (other model numbers, another brand, prices far apart).
    public static func matches(_ lhs: ItemRecord, _ rhs: ItemRecord) -> Bool {
        let leftURL = lhs.canonicalURL.flatMap { URL(string: $0) }
        let rightURL = rhs.canonicalURL.flatMap { URL(string: $0) }
        if let key = ProductURL.key(leftURL), key == ProductURL.key(rightURL) { return true }
        let left = lhs.typedFields?.product
        let right = rhs.typedFields?.product
        // Barcodes decide: the same EAN is the same product in every shop.
        if let leftCode = left?.barcode, let rightCode = right?.barcode { return leftCode == rightCode }
        let leftName = left?.name ?? lhs.displayTitle
        let rightName = right?.name ?? rhs.displayTitle
        // Another storage size or screen size: another product to compare ("256GB" isn't "512GB").
        if variantsDiffer(leftName, rightName, byColor: false) { return false }
        let score = similarity(leftName, rightName)
        // Model numbers decide: "WH-1000XM5" is not "WH-1000XM4".
        let leftCodes = modelCodes(leftName)
        let rightCodes = modelCodes(rightName)
        if !leftCodes.isEmpty, !rightCodes.isEmpty {
            return !leftCodes.isDisjoint(with: rightCodes) && score >= 0.25
        }
        // Two brands that differ: two products.
        if let leftBrand = left?.brand?.lowercased(), let rightBrand = right?.brand?.lowercased(),
           !leftBrand.isEmpty, !rightBrand.isEmpty, leftBrand != rightBrand,
           !rightName.lowercased().contains(leftBrand), !leftName.lowercased().contains(rightBrand) {
            return false
        }
        // A $20 coat and a $300 one aren't the same coat.
        if let leftPrice = left?.price, let rightPrice = right?.price, leftPrice > 0, rightPrice > 0,
           left?.currency == right?.currency, max(leftPrice, rightPrice) / min(leftPrice, rightPrice) > 3 {
            return false
        }
        // At least two telling words (three character pairs in Chinese or Japanese) in common.
        let shared = tokens(leftName).intersection(tokens(rightName))
        let needed = shared.contains { $0.contains(where: isCJK) } ? 3 : 2
        return shared.count >= needed && score >= threshold
    }

    /// What sets one variant of a product apart in its name: its storage ("256GB", "1TB";
    /// 64 GB or more, so a computer's memory, "16GB", doesn't count), its screen size
    /// ("13-inch", "15インチ", "6.3英寸"), and its colour.
    struct Variant: Equatable {
        var storage: Set<String> = []
        var inches: Set<String> = []
        var colors: Set<String> = []
    }

    static let colorWords: [String: String] = [
        "black": "black", "white": "white", "blue": "blue", "red": "red", "green": "green", "pink": "pink",
        "purple": "purple", "gold": "gold", "silver": "silver", "gray": "gray", "grey": "gray", "yellow": "yellow",
        "orange": "orange", "burgundy": "burgundy", "beige": "beige", "brown": "brown", "navy": "navy",
        "midnight": "midnight", "starlight": "starlight", "graphite": "graphite",
        "ブラック": "black", "ホワイト": "white", "ブルー": "blue", "レッド": "red", "グリーン": "green", "ピンク": "pink",
        "パープル": "purple", "ゴールド": "gold", "シルバー": "silver", "グレー": "gray", "グレイ": "gray", "イエロー": "yellow",
        "オレンジ": "orange", "バーガンディ": "burgundy", "ベージュ": "beige", "ブラウン": "brown", "ネイビー": "navy",
        "ミッドナイト": "midnight", "スターライト": "starlight",
        "黑色": "black", "白色": "white", "蓝色": "blue", "红色": "red", "绿色": "green", "粉色": "pink", "紫色": "purple",
        "金色": "gold", "银色": "silver", "灰色": "gray", "黄色": "yellow", "橙色": "orange", "勃艮第红": "burgundy",
        "酒红色": "burgundy", "午夜色": "midnight", "星光色": "starlight",
    ]

    static func variant(of name: String) -> Variant {
        // Full-width letters and digits (Japanese shops' "５１２ＧＢ") as plain ones.
        let plain = String(String.UnicodeScalarView(name.unicodeScalars.map { scalar in
            (0xFF01...0xFF5E).contains(scalar.value) ? Unicode.Scalar(scalar.value - 0xFEE0) ?? scalar : scalar
        })).lowercased()
        var variant = Variant()
        for match in plain.matches(of: #/(\d+(?:\.\d+)?)\s?(gb|tb)\b/#) {
            guard let amount = Double(match.output.1) else { continue }
            let gigabytes = match.output.2 == "tb" ? amount * 1024 : amount
            if gigabytes >= 64 { variant.storage.insert("\(Int(gigabytes))") }
        }
        for match in plain.matches(of: #/(\d{1,2}(?:\.\d)?)\s?(?:-\s?inch|\s?inch|インチ|英寸|吋|″|")/#) {
            variant.inches.insert(String(match.output.1))
        }
        // Whole words in English ("redesigned" isn't red); Japanese and Chinese have no spaces.
        let words = Set(plain.split(whereSeparator: { !$0.isLetter }).map(String.init))
        for (word, color) in colorWords where word.allSatisfy(\.isASCII) ? words.contains(word) : plain.contains(word) {
            variant.colors.insert(color)
        }
        return variant
    }

    /// Whether two names are two variants of a product: each names a storage size, a
    /// screen size or (with `byColor`) a colour, and they don't name the same one.
    public static func variantsDiffer(_ lhs: String, _ rhs: String, byColor: Bool = true) -> Bool {
        let a = variant(of: lhs)
        let b = variant(of: rhs)
        func differ(_ x: Set<String>, _ y: Set<String>) -> Bool { !x.isEmpty && !y.isEmpty && x != y }
        return differ(a.storage, b.storage) || differ(a.inches, b.inches) || (byColor && differ(a.colors, b.colors))
    }

    /// Two names a shop's app shared with one link (Sephora's, the same for every shade)
    /// that name two variants: the same product, with another last part, the variant
    /// chosen ("… Vitamin C - Berry", "… Vitamin C - Strawberry Shortcake").
    public static func sharedVariantsDiffer(_ lhs: String, _ rhs: String) -> Bool {
        guard let a = SharedText.variantPart(of: lhs), let b = SharedText.variantPart(of: rhs) else { return false }
        return a.product.caseInsensitiveCompare(b.product) == .orderedSame
            && a.variant.caseInsensitiveCompare(b.variant) != .orderedSame
    }

    /// Model numbers in a name: letters and digits together ("1000xm5", "a2337"), not
    /// sizes or amounts ("16gb", "500ml", "1080p").
    static func modelCodes(_ name: String) -> Set<String> {
        Set(name.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { token in
            token.count >= 4 && token.contains(where: \.isNumber) && token.contains(where: \.isLetter)
                && !token.contains(where: isCJK)
                && token.wholeMatch(of: #/\d+(gb|tb|mb|mm|cm|ml|oz|lbs?|kg|g|inch|in|ft|w|mah|v|hz|k|p|pcs|pc|pack|x|ct)/#) == nil
        })
    }

    public static func similarity(_ lhs: String, _ rhs: String) -> Double {
        let a = tokens(lhs)
        let b = tokens(rhs)
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        return Double(a.intersection(b).count) / Double(min(a.count, b.count))
    }

    static func tokens(_ text: String) -> Set<String> {
        var result = Set<String>()
        for word in text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            let characters = Array(word)
            if characters.contains(where: isCJK) {
                // No spaces between words: compare pairs of characters.
                for index in characters.indices.dropLast() {
                    result.insert(String(characters[index...index + 1]))
                }
                if characters.count == 1 { result.insert(String(word)) }
            } else if word.count >= 2, !ignored.contains(String(word)) {
                result.insert(String(word))
            }
        }
        return result
    }

    static func isCJK(_ character: Character) -> Bool {
        character.unicodeScalars.contains { (0x3040...0x30FF).contains($0.value) || (0x4E00...0x9FFF).contains($0.value) }
    }

    /// A comparison: a group with two or more products, as its screen shows them side
    /// by side.
    public static func isComparison(_ members: [ItemRecord]) -> Bool {
        members.filter { $0.saveType == .product }.count >= 2
    }

    /// The currency most of a comparison's products are priced in.
    public static func mainCurrency(of members: [ItemRecord]) -> String? {
        let currencies = members.compactMap { $0.typedFields?.product?.currency }
        return Dictionary(grouping: currencies, by: { $0 }).max { lhs, rhs in
            lhs.value.count != rhs.value.count ? lhs.value.count < rhs.value.count : lhs.key > rhs.key
        }?.key
    }

    /// The lowest price among a comparison's products in `currency`.
    public static func cheapest(_ members: [ItemRecord], currency: String?) -> Double? {
        members.compactMap { item -> Double? in
            guard let product = item.typedFields?.product, product.currency == currency else { return nil }
            return product.price
        }.min()
    }

    /// "+$4.20": how much more a product costs than the cheapest of its comparison. Nil
    /// for the cheapest, for a price in another currency than the cheapest's (no gap
    /// across currencies), and without a price.
    public static func priceGap(price: Double?, currency: String?, cheapest: Double?, cheapestCurrency: String?) -> String? {
        guard let price, let cheapest, currency == cheapestCurrency, price - cheapest >= 0.005 else { return nil }
        return "+" + ItemRecord.money(price - cheapest, currency: currency)
    }

    /// What tells a product's name from the others in its comparison: the words not in
    /// every name and not its brand's, its variant, size or shade ("Gummy Bear 0.7 oz").
    /// The whole name when that leaves nothing, or for a Chinese or Japanese name, whose
    /// words have no spaces between them.
    public static func distinctiveName(_ name: String, among names: [String], brand: String? = nil) -> String {
        guard names.count >= 2, !name.contains(where: isCJK) else { return name }
        func key(_ word: Substring) -> String {
            word.trimmingCharacters(in: .punctuationCharacters).lowercased()
        }
        let sets = names.map { Set($0.split(whereSeparator: \.isWhitespace).map(key)) }
        var common = sets.dropFirst().reduce(sets.first ?? []) { $0.intersection($1) }
        for word in (brand ?? "").split(whereSeparator: \.isWhitespace) { common.insert(key(word)) }
        let kept = name.split(whereSeparator: \.isWhitespace).filter { word in
            let token = key(word)
            return !token.isEmpty && !common.contains(token)
        }
        let rest = kept.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,;:|-–—/·"))
        return rest.contains(where: { $0.isLetter || $0.isNumber }) ? rest : name
    }

    /// A comparison group's name: what its products are called, short, without
    /// "Compare:" (its screen says that). The words every product's name shares, in the
    /// first's order ("LANEIGE Lip Sleeping Mask" from three shops' longer names), with
    /// the brand before them when they leave it out; the first name alone when they share
    /// fewer than two. Up to 40 characters, cut at a word, and 6 words ("LANEIGE Lip
    /// Sleeping Mask Gummy Bear"); Chinese and Japanese names, which have no spaces to cut
    /// at, 20 characters.
    static func groupTitle(for names: [String], brand: String? = nil) -> String {
        let cleaned = names.map { ProductName.cleaned($0) }.filter { !$0.isEmpty }
        guard let first = cleaned.first else { return names.first ?? "" }
        if first.contains(where: isCJK) {
            return first.count > 20 ? String(first.prefix(19)) + "…" : first
        }
        func words(_ name: String) -> [String] {
            name.split(whereSeparator: \.isWhitespace)
                .map { $0.trimmingCharacters(in: .punctuationCharacters.subtracting(CharacterSet(charactersIn: "&+"))) }
                .filter { !$0.isEmpty }
        }
        var chosen = words(first)
        let others = cleaned.dropFirst().map { Set(words($0).map { $0.lowercased() }) }
        if !others.isEmpty {
            let shared = chosen.filter { word in others.allSatisfy { $0.contains(word.lowercased()) } }
            if shared.count >= 2 { chosen = shared }
        }
        if let brand = brand?.trimmingCharacters(in: .whitespacesAndNewlines), !brand.isEmpty, brand.count <= 20,
           !chosen.joined(separator: " ").localizedCaseInsensitiveContains(brand) {
            chosen.insert(brand, at: 0)
        }
        var title = ""
        for (index, word) in chosen.enumerated() {
            let next = title.isEmpty ? word : title + " " + word
            guard index < 6, next.count <= 40 else { break }
            title = next
        }
        if title.isEmpty { title = String(chosen.first?.prefix(39) ?? "") + "…" }
        return title
    }
}

/// One product's address, however it was reached: shops add tracking and session
/// parameters, and Amazon puts the name in the path. Two links with the same key
/// are the same product (Safari refresh, Docs/save_types.md).
public enum ProductURL {
    /// Query parameters that say which product (or which variant) it is.
    static let identifyingParameters: Set<String> = Set<String>([
        "id", "itemid", "item_id", "goods_id", "goodsid", "productid", "product_id", "pid", "sku", "skuid",
        "sku_id", "variant", "spuid", "spu_id", "asin",
        // A variant's own: Rakuten's variantId, Uniqlo's colour and size codes.
        "variantid", "variant_id", "colordisplaycode", "sizedisplaycode", "colorcode", "sizecode",
    ]).union(ShopLink.variantParameters)

    /// Whether a key names one product: Amazon's ASIN, a product parameter, or a path
    /// with an ID or a product's name in it ("/products/wool-coat", "/itm/3256…").
    public static func namesOneProduct(_ key: String) -> Bool {
        if key.contains("/dp/") || key.contains("?") { return true }
        let segments = key.split(separator: "/").dropFirst().map(String.init)
        guard !segments.isEmpty else { return false }
        // "/products/coat" (Shopify), "/p/…", "/itm/…": whatever follows names it.
        if let marker = segments.firstIndex(where: { ["products", "product", "p", "itm", "item", "goods"].contains($0.lowercased()) }),
           marker + 1 < segments.count {
            return true
        }
        return segments.contains { segment in
            segment.contains(where: \.isNumber) && segment.count >= 4 || segment.split(separator: "-").count >= 2
        }
    }

    public static func key(_ url: URL?) -> String? {
        guard let url, var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              var host = components.host?.lowercased()
        else { return nil }
        for prefix in ["www.", "m.", "mobile."] where host.hasPrefix(prefix) {
            host.removeFirst(prefix.count)
        }
        let path = components.path
        // Amazon: /Some-Name/dp/B0ABC12345/ref=… → the ASIN.
        if host.contains("amazon."), let asin = path.firstMatch(of: #/(?:/dp/|/gp/product/|/gp/aw/d/)([A-Z0-9]{10})/#) {
            return "\(host)/dp/\(asin.output.1)"
        }
        // Pinduoduo's shared links are all goods1.html: the product is its share code (`ps`);
        // ZOZOTOWN's colour and size is `did` (elsewhere a device's or an ad's, not a product's).
        var identifying = ShopLink.sharesItsLogo(url) ? identifyingParameters.union(["ps"]) : identifyingParameters
        if host == "zozo.jp" || host.hasSuffix(".zozo.jp") { identifying.insert("did") }
        let kept = (components.queryItems ?? [])
            .filter { identifying.contains($0.name.lowercased()) && !($0.value ?? "").isEmpty }
            .map { "\($0.name.lowercased())=\($0.value ?? "")" }
            .sorted()
        components.query = nil
        let trimmedPath = path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
        return host + trimmedPath + (kept.isEmpty ? "" : "?" + kept.joined(separator: "&"))
    }
}

/// When a price change is worth a notification: it reached the person's target, or
/// (Pro) it dropped.
public enum PriceAlert: Sendable, Equatable {
    case reachedTarget(price: Double, target: Double)
    case dropped(from: Double, to: Double)

    public static func notice(for outcome: PriceCheckOutcome, target: Double?, includesDrops: Bool) -> PriceAlert? {
        let (before, after): (Double?, Double?) = switch outcome {
        case .dropped(let from, let to, _): (from, to)
        case .rose(let from, let to, _): (from, to)
        case .found(let price): (nil, price)
        case .unchanged, .unavailable: (nil, nil)
        }
        guard let after else { return nil }
        // Crossing the target, not sitting under it: said once, when it happens.
        if let target, after <= target, before.map({ $0 > target }) ?? true {
            return .reachedTarget(price: after, target: target)
        }
        if includesDrops, let before, after < before {
            return .dropped(from: before, to: after)
        }
        return nil
    }
}
