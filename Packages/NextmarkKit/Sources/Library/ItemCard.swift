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
import Model

/// How an item reads at a glance, by what it is: a receipt by its merchant and total,
/// a photo by what it shows and where, a document by its title and author, a web page
/// like a search result. Built from facts only, so it's the same on every device.
public struct ItemCard: Sendable, Equatable {
    public enum Style: Sendable, Equatable {
        case web, article, document, receipt, photo, product, event, recipe, place, note, travel
    }

    public var style: Style
    public var title: String
    /// Above the title, small: where it's from ("example.com › recipes › ramen").
    public var source: String?
    /// Under the title: who and when ("Jane Doe · The Atlantic · Oct 3, 2026").
    public var byline: String?
    /// The figure that matters at a glance: a receipt's total, a product's price.
    public var figure: String?
    /// A product's price change since it was saved ("↓ $50.00").
    public var change: String?
    /// True when `change` is a drop.
    public var isDrop = false
    /// A lower price the shop labels as after a subsidy or a coupon ("国补后 ¥24,624"),
    /// beside the price everyone pays.
    public var deal: String?
    /// The price before the subsidy or discount the price is after ("¥29,739").
    public var fullPrice: String?
    /// The shop shows it only to signed-in people, and the person hasn't signed in yet.
    public var needsSignIn = false
    /// A PDF's link the site gives only to people signed in, or with a code, and the person
    /// hasn't got the PDF in Laterwise yet.
    public var pdfNeedsSignIn = false
    /// Only the shop's app shows it (Pinduoduo's 多多买菜): no web page to read.
    public var opensOnlyInApp = false
    /// A product whose page was read without a price: its shop's page shows it.
    public var lacksPrice = false
    /// A product at or under the price the person wants it at.
    public var isUnderTarget = false
    /// A product its page says is sold out (its saved variant, where it says which).
    public var isSoldOut = false
    /// What it is, in a line or two.
    public var snippet: String?
}

extension ItemRecord {
    public var card: ItemCard {
        let fields = typedFields
        var card = ItemCard(style: .note, title: displayTitle)
        card.needsSignIn = fields?.needsSignIn == true && fields?.product?.price == nil
        card.pdfNeedsSignIn = fields?.pdfNeedsSignIn == true
        card.opensOnlyInApp = fields?.product?.price == nil && ShopLink.opensOnlyInApp(canonicalURL.flatMap { URL(string: $0) })

        switch saveType {
        case .travel:
            card.style = .travel
            // Named by where it goes ("Munich"), its route under it ("New York (JFK) → Munich (MUC)").
            let leg = fields?.trip?.currentLeg()
            let goal = fields?.trip?.destinationLeg ?? leg
            if userTitle == nil, let destination = goal?.to ?? goal?.toCode ?? leg?.to ?? leg?.toCode { card.title = destination }
            let route = leg.flatMap { leg in
                [leg.fromLabel, leg.toLabel].contains(nil) ? nil : "\(leg.fromLabel ?? "") → \(leg.toLabel ?? "")"
            }
            let departure = leg?.departure.map { ItemDate(date: $0, hasTime: leg?.departureHasTime ?? true, role: .departure, source: .structured) }
                ?? departures.first
            card.byline = Self.join([leg.flatMap(Self.legNumber), departure.map(Self.when)])
            card.snippet = Self.join([
                route,
                leg?.terminal.map { String(localized: "Terminal \($0)") },
                leg?.platform.map { String(localized: "Platform \($0)") },
                leg?.seat.map { String(localized: "Seat \($0)") },
            ])
            return card
        case .show:
            card.style = .event
            if userTitle == nil, let name = fields?.ticket?.name ?? fields?.event?.name { card.title = name }
            let venue = fields?.ticket?.venue ?? fields?.event?.venue ?? places.first?.name
            card.byline = Self.join([showStart.map(Self.when), venue])
            card.snippet = fields?.ticket?.seat.map { String(localized: "Seat \($0)") }
            return card
        case .receipt:
            card.style = .receipt
            if userTitle == nil, let merchant = fields?.receipt?.merchant { card.title = merchant }
            card.figure = fields?.receipt?.total.map { Self.money($0, currency: fields?.receipt?.currency) }
            // The receipt's own date, else when the photo was taken; never the day it was saved.
            let date = fields?.receipt?.purchasedAt ?? fields?.photo?.takenAt
            card.byline = Self.join([fields?.photo?.placeName, date.map(Self.day)])
            return card
        case .product:
            card.style = .product
            let product = fields?.product
            let host = canonicalURL.flatMap { URL(string: $0) }?.host()
            if userTitle == nil {
                card.title = ProductName.cleaned(product?.name ?? card.title, store: product?.store ?? siteName, host: host)
            }
            // The variant first, so two shades or sizes of one product read apart; not where
            // the name says it already ("… - Berry").
            let variant = product?.variant.flatMap { ProductVariant.isNamed($0, in: card.title) ? nil : $0 }
            card.byline = Self.join([variant, product?.store ?? siteName ?? host.map(Self.siteHost), product?.brand])
            // The shop is in the byline; the address line would only repeat it.
            card.source = card.byline == nil ? Self.breadcrumb(canonicalURL, siteName: siteName) : nil
            card.figure = product?.price.map { Self.money($0, currency: product?.currency) }
            if let change = product?.changeSinceSaved {
                card.change = (change < 0 ? "↓ " : "↑ ") + Self.money(abs(change), currency: product?.currency)
                card.isDrop = change < 0
            }
            if let target = targetPrice, let price = product?.price, price <= target { card.isUnderTarget = true }
            card.isSoldOut = product?.stock == .soldOut
            // Read, with no price found (and not for want of a sign-in, or only in the
            // shop's app): the shop's page is the way to it.
            card.lacksPrice = product?.price == nil && extractVersion > 0 && !card.needsSignIn && !card.opensOnlyInApp
                && canonicalURL != nil
            card.deal = product?.deal.map { "\($0.label) \(Self.money($0.price, currency: product?.currency))" }
            if let full = product?.fullPrice, let price = product?.price, full > price + 0.005 {
                card.fullPrice = Self.money(full, currency: product?.currency)
            }
            // A Chinese marketplace's page says nothing more of the product than its name.
            if !ShopLink.isChineseMarketplace(canonicalURL.flatMap { URL(string: $0) }) {
                card.snippet = Self.distinct(product?.description ?? fields?.pageDescription ?? summary, from: card.title)
            }
            return card
        default:
            break
        }

        switch self.kind {
        case .image:
            card.style = .photo
            card.byline = Self.join([fields?.photo?.placeName, fields?.photo?.takenAt.map(Self.day)])
            card.snippet = Self.distinct(imageDescription ?? summary, from: card.title)
        case .pdf, .file:
            card.style = .document
            let article = fields?.article
            // A paper's math in symbols, as its page draws it (saved before it was).
            if userTitle == nil, let headline = article?.headline { card.title = MathText.unicode(headline) }
            card.byline = Self.join([Self.shortAuthor(article), article?.venue ?? article?.publisher, article?.publishedAt.map(Self.day)])
            card.snippet = Self.distinct((article?.abstract ?? summary).map(MathText.unicode), from: card.title)
        case .link:
            card.style = .web
            card.source = Self.breadcrumb(canonicalURL, siteName: siteName)
            // As a search result shows a page: its own description, else the summary.
            card.snippet = Self.distinct(fields?.pageDescription ?? summary, from: card.title)
            if let recipe = fields?.recipe {
                card.style = .recipe
                card.byline = Self.join([
                    recipe.totalMinutes.map { String(localized: "\($0) min") },
                    recipe.servings.map { String(localized: "Serves \($0)") },
                ])
            } else if let place = fields?.place {
                card.style = .place
                card.byline = place.address
            } else if semanticKind == .place {
                // A maps link: a place, by its own name.
                card.style = .place
            } else if let article = fields?.article, article.author != nil || article.publishedAt != nil || article.isPaper {
                card.style = .article
                // A paper by its own title, as its page gives it (an AI title would retell it).
                if article.isPaper, userTitle == nil, let headline = article.headline { card.title = MathText.unicode(headline) }
                card.byline = Self.join([Self.shortAuthor(article), article.isPaper ? article.venue : nil, article.publishedAt.map(Self.day)])
                if let abstract = article.abstract { card.snippet = Self.distinct(MathText.unicode(abstract), from: card.title) }
            }
        case .text, .note, .email, .aiSession:
            card.snippet = Self.distinct(summary, from: card.title)
        }
        return card
    }

    /// The first authors for a line: "Ann Lee, Bo Chen", or "Ann Lee et al." for more.
    static func shortAuthor(_ article: ArticleFields?) -> String? {
        guard let names = article?.authors, let first = names.first else { return nil }
        return names.count > 2 ? String(localized: "\(first) et al.") : names.joined(separator: ", ")
    }

    /// "MU 523" or "China Eastern MU 523".
    public static func legNumber(_ leg: TripLeg) -> String? {
        switch (leg.carrier, leg.number) {
        case let (carrier?, number?) where !number.hasPrefix(carrier): "\(carrier) \(number)"
        case let (_, number?): number
        case let (carrier?, nil): carrier
        default: nil
        }
    }

    /// "Tue, Oct 20, 14:05", or the day alone when no time is known.
    static func when(_ date: ItemDate) -> String {
        date.hasTime
            ? date.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute())
            : date.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// "example.com › recipes › ramen guide": the host without "www.", and the first
    /// path segments that read as words, as a search result shows them. Codes, numbers,
    /// languages, file names and the shops' routing words ("dp", "itm", "p") are left out,
    /// and short links show their host alone.
    static func breadcrumb(_ address: String?, siteName: String?) -> String? {
        guard let address, let url = URL(string: address), let rawHost = url.host() else { return siteName }
        var host = rawHost.lowercased()
        for prefix in ["www.", "m.", "mobile."] where host.hasPrefix(prefix) {
            host.removeFirst(prefix.count)
        }
        guard !shortLinkHosts.contains(host) else { return host }
        let segments = url.pathComponents
            .filter { $0 != "/" && !$0.isEmpty }
            .compactMap(readableSegment)
            .prefix(2)
        return ([host] + segments).joined(separator: " › ")
    }

    /// "www.amazon.com" → "amazon.com".
    static func siteHost(_ host: String) -> String {
        host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    static let shortLinkHosts: Set<String> = [
        "3.cn", "e.tb.cn", "m.tb.cn", "tb.cn", "xhslink.com", "v.douyin.com", "b23.tv", "a.co", "amzn.to", "amzn.eu",
        "bit.ly", "t.co", "youtu.be", "goo.gl", "maps.app.goo.gl", "t.cn", "url.cn", "dwz.cn", "u.jd.com", "s.click.taobao.com",
    ]

    static let routingWords: Set<String> = [
        "p", "ip", "dp", "gp", "itm", "site", "a", "s", "h", "product", "products", "item", "items", "goods", "detail",
        "details", "pd", "pdp", "shop", "store", "en", "us", "uk", "de", "fr", "zh", "cn", "index", "html", "page", "post",
        "video", "watch", "share", "ref", "aw", "d",
    ]

    /// A path segment as words ("ramen-guide" → "ramen guide"), or nil when it's a code.
    static func readableSegment(_ segment: String) -> String? {
        let decoded = segment.removingPercentEncoding ?? segment
        var name = decoded
        if let dot = name.lastIndex(of: "."), name.distance(from: dot, to: name.endIndex) <= 5 {
            name = String(name[..<dot])
        }
        let lowered = name.lowercased()
        guard !routingWords.contains(lowered), lowered.count >= 2 else { return nil }
        // Languages and regions ("en-us", "zh_CN").
        if lowered.wholeMatch(of: #/[a-z]{2}([-_][a-z]{2})?/#) != nil { return nil }
        // Numbers, IDs and codes: mostly digits, or letters and digits with no word in them.
        let digits = lowered.filter(\.isNumber).count
        if digits * 2 >= lowered.count || (digits > 0 && !lowered.contains(where: { "-_ ".contains($0) }) && lowered.count >= 6) {
            return nil
        }
        let words = name.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
        return words.count > 24 ? String(words.prefix(23)) + "…" : words
    }

    public static func money(_ amount: Double, currency: String?) -> String {
        guard let currency else { return amount.formatted(.number.precision(.fractionLength(2))) }
        return amount.formatted(.currency(code: currency))
    }

    static func day(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .omitted)
    }

    static func join(_ parts: [String?]) -> String? {
        let present = parts.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return present.isEmpty ? nil : present.joined(separator: " · ")
    }

    /// `text`, unless it only repeats the title.
    static func distinct(_ text: String?, from title: String) -> String? {
        // Summaries written from a page's first words may start with its skip links.
        // A description saved before tags were taken out when a page is read shows without them too.
        guard let text = text.map({ PageText.withoutFurniture(PageText.withoutTags($0)) })?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return nil }
        if text.caseInsensitiveCompare(title) == .orderedSame || title.hasPrefix(text) { return nil }
        // A summary or note that starts with the title says the rest after it.
        if let range = text.range(of: title, options: [.anchored, .caseInsensitive]) {
            let rest = text[range.upperBound...].trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
            return rest.isEmpty ? nil : rest
        }
        return text
    }
}
