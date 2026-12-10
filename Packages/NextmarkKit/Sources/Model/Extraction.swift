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

/// Facts taken from schema.org data (or, later, the model) for kinds that support
/// Compare and Moments (PRD U4). Every field is optional: pages are inconsistent.
public struct TypedFields: Codable, Sendable, Hashable {
    public var product: ProductFields?
    public var place: PlaceFields?
    public var event: EventFields?
    public var recipe: RecipeFields?
    public var article: ArticleFields?
    /// Read from a receipt's text (a photo or screenshot of one).
    public var receipt: ReceiptFields?
    /// A photo's own metadata: when and where it was taken.
    public var photo: PhotoFields?
    /// A ticket for a show, concert, game or film (Docs/save_types.md).
    public var ticket: TicketFields?
    /// A flight, train, bus or boat ticket, boarding pass or itinerary.
    public var trip: TripFields?
    /// What the person said this isn't ("Not a Receipt"): `SaveType` raw values. Kept
    /// when the item is read again, so the same guess isn't made twice.
    public var rejected: [String]?
    /// The page's own description of itself (its description tags): what a search
    /// result shows under the title, and what a card shows before a summary.
    public var pageDescription: String?
    /// The shop's page sent Laterwise to its sign-in (Pinduoduo, Taobao): the person
    /// signs in once in the shop page sheet. Cleared when a price is recorded.
    public var needsSignIn: Bool?
    /// A PDF's link the site wouldn't give Laterwise the PDF for (a ticket's, a journal's):
    /// it wants the person signed in, or a code. They get it once in the built-in browser,
    /// and the item is read from the PDF then. Not set once the item has its PDF.
    public var pdfNeedsSignIn: Bool?

    public init(
        product: ProductFields? = nil,
        place: PlaceFields? = nil,
        event: EventFields? = nil,
        recipe: RecipeFields? = nil,
        article: ArticleFields? = nil,
        receipt: ReceiptFields? = nil,
        photo: PhotoFields? = nil,
        ticket: TicketFields? = nil,
        trip: TripFields? = nil,
        rejected: [String]? = nil,
        pageDescription: String? = nil
    ) {
        self.product = product
        self.place = place
        self.event = event
        self.recipe = recipe
        self.article = article
        self.receipt = receipt
        self.photo = photo
        self.ticket = ticket
        self.trip = trip
        self.rejected = rejected
        self.pageDescription = pageDescription
    }

    /// A page description worth showing: trimmed, not page furniture, not too short.
    public static func describing(_ text: String) -> String? {
        let cleaned = PageText.withoutFurniture(PageText.withoutTags(text)).trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.count >= 20 ? String(cleaned.prefix(400)) : nil
    }

    /// `other`'s fields where these have none: exact sources first, then the rest.
    public func filling(from other: TypedFields?) -> TypedFields {
        guard let other else { return self }
        var merged = self
        merged.product = product ?? other.product
        merged.place = place ?? other.place
        merged.event = event ?? other.event
        merged.recipe = recipe ?? other.recipe
        merged.article = article ?? other.article
        merged.receipt = receipt ?? other.receipt
        merged.photo = photo ?? other.photo
        merged.ticket = ticket ?? other.ticket
        merged.trip = trip ?? other.trip
        merged.rejected = rejected ?? other.rejected
        merged.pageDescription = pageDescription ?? other.pageDescription
        return merged
    }
}

/// Where a typed field was read from, shown under it on the item's screen.
public enum FieldOrigin: String, Codable, Sendable, Hashable {
    /// The page's own data (schema.org, Open Graph and product tags).
    case page
    /// A Wallet pass.
    case walletPass
    /// A calendar file.
    case calendarFile
    /// The barcode on a boarding pass.
    case barcode
    /// Laterwise's text rules, on the item's text or the text in its picture.
    case text
    /// The document's own properties.
    case document
    /// The on-device model.
    case model
    /// The price a page shows to a person, picked out of its layout: likely, not certain.
    case shown
    /// Entered or confirmed by the person ("Correct?").
    case user

    /// Read by rules or a model rather than stated by the item: worth a "Correct?".
    public var isUncertain: Bool {
        switch self {
        case .text, .model, .shown: true
        case .page, .walletPass, .calendarFile, .barcode, .document, .user: false
        }
    }
}

/// A ticket for a show, concert, game, film or exhibition.
public struct TicketFields: Codable, Sendable, Hashable {
    public var name: String?
    public var startDate: Date?
    /// False when only the day is known.
    public var startHasTime: Bool
    public var doorsAt: Date?
    public var endDate: Date?
    public var venue: String?
    public var address: String?
    public var seat: String?
    public var bookingCode: String?
    public var origin: FieldOrigin?

    public init(
        name: String? = nil, startDate: Date? = nil, startHasTime: Bool = true, doorsAt: Date? = nil,
        endDate: Date? = nil, venue: String? = nil, address: String? = nil, seat: String? = nil,
        bookingCode: String? = nil, origin: FieldOrigin? = nil
    ) {
        self.name = name
        self.startDate = startDate
        self.startHasTime = startHasTime
        self.doorsAt = doorsAt
        self.endDate = endDate
        self.venue = venue
        self.address = address
        self.seat = seat
        self.bookingCode = bookingCode
        self.origin = origin
    }
}

/// A journey: one or more legs by plane, train, bus or boat.
public struct TripFields: Codable, Sendable, Hashable {
    public enum Mode: String, Codable, Sendable, Hashable, CaseIterable {
        case flight, train, bus, boat, other
    }

    public var mode: Mode
    public var legs: [TripLeg]
    /// The booking reference (PNR, order number).
    public var bookingCode: String?
    public var origin: FieldOrigin?

    public init(mode: Mode, legs: [TripLeg], bookingCode: String? = nil, origin: FieldOrigin? = nil) {
        self.mode = mode
        self.legs = legs
        self.bookingCode = bookingCode
        self.origin = origin
    }

    /// The first leg still ahead at `now` (or about to leave), else the last one.
    public func currentLeg(now: Date = Date()) -> TripLeg? {
        legs.first { leg in
            guard let departure = leg.departure else { return false }
            return (leg.arrival ?? departure.addingTimeInterval(3600)) > now
        } ?? legs.last
    }

    /// The leg that reaches where the trip is going: the last one's, or for a trip back
    /// to where it began (Shanghai → Tokyo, Tokyo → Shanghai) the one at its middle, so a
    /// round trip is named by Tokyo, before, during and after it.
    public var destinationLeg: TripLeg? {
        guard let first = legs.first, let last = legs.last else { return nil }
        let start = (first.fromCode ?? first.from)?.lowercased()
        let end = (last.toCode ?? last.to)?.lowercased()
        if legs.count >= 2, let start, start == end { return legs[legs.count / 2 - 1] }
        return last
    }

    /// Whether a departure begins a stretch of the trip: its first leg, or one leaving a
    /// day or more after the leg before it landed (a stay), not a connection, when the
    /// traveller is at the airport already. Reminders come before these only.
    public func beginsStretch(at departure: Date) -> Bool {
        let landed = legs.compactMap { leg -> Date? in
            guard let leaves = leg.departure, leaves < departure else { return nil }
            return leg.arrival ?? leaves
        }.max()
        guard let landed else { return true }
        return departure.timeIntervalSince(landed) >= 24 * 3600
    }

    /// When the whole trip is over: the last arrival, or the last departure.
    public var end: Date? {
        legs.compactMap { $0.arrival ?? $0.departure }.max()
    }
}

public struct TripLeg: Codable, Sendable, Hashable {
    /// The airline, railway or operator ("China Eastern", "JR East").
    public var carrier: String?
    /// "MU 523", "G1234".
    public var number: String?
    /// Where it leaves from: a city, airport or station name.
    public var from: String?
    /// An airport's IATA code ("PVG"), when known.
    public var fromCode: String?
    public var to: String?
    public var toCode: String?
    public var departure: Date?
    /// False when only the day is known (a boarding pass barcode, say).
    public var departureHasTime: Bool
    public var arrival: Date?
    public var terminal: String?
    public var gate: String?
    public var platform: String?
    public var seat: String?

    public init(
        carrier: String? = nil, number: String? = nil, from: String? = nil, fromCode: String? = nil,
        to: String? = nil, toCode: String? = nil, departure: Date? = nil, departureHasTime: Bool = true,
        arrival: Date? = nil, terminal: String? = nil, gate: String? = nil, platform: String? = nil, seat: String? = nil
    ) {
        self.carrier = carrier
        self.number = number
        self.from = from
        self.fromCode = fromCode
        self.to = to
        self.toCode = toCode
        self.departure = departure
        self.departureHasTime = departureHasTime
        self.arrival = arrival
        self.terminal = terminal
        self.gate = gate
        self.platform = platform
        self.seat = seat
    }

    /// "Shanghai (PVG)", "PVG" or "Shanghai Hongqiao".
    public var fromLabel: String? { Self.label(from, fromCode) }
    public var toLabel: String? { Self.label(to, toCode) }

    static func label(_ name: String?, _ code: String?) -> String? {
        switch (name, code) {
        case let (name?, code?) where name.caseInsensitiveCompare(code) != .orderedSame: "\(name) (\(code))"
        case let (name?, _): name
        case let (nil, code?): code
        default: nil
        }
    }
}

/// A price seen at a moment: the price history of a product.
public struct PricePoint: Codable, Sendable, Hashable {
    public var at: Date
    public var price: Double

    public init(at: Date, price: Double) {
        self.at = at
        self.price = price
    }
}

public struct ReceiptFields: Codable, Sendable, Hashable {
    public var merchant: String?
    public var total: Double?
    /// ISO 4217 code when the receipt makes it clear ("USD", "EUR"…).
    public var currency: String?
    /// The date printed on the receipt.
    public var purchasedAt: Date?
    /// Text rules or the model, unless the person corrected it.
    public var origin: FieldOrigin?

    public init(merchant: String? = nil, total: Double? = nil, currency: String? = nil, purchasedAt: Date? = nil, origin: FieldOrigin? = nil) {
        self.merchant = merchant
        self.total = total
        self.currency = currency
        self.purchasedAt = purchasedAt
        self.origin = origin
    }
}

public struct PhotoFields: Codable, Sendable, Hashable {
    public var takenAt: Date?
    public var latitude: Double?
    public var longitude: Double?
    /// "Shibuya, Tokyo": named from the coordinates, when that was possible.
    public var placeName: String?

    public init(takenAt: Date? = nil, latitude: Double? = nil, longitude: Double? = nil, placeName: String? = nil) {
        self.takenAt = takenAt
        self.latitude = latitude
        self.longitude = longitude
        self.placeName = placeName
    }
}

public struct ProductFields: Codable, Sendable, Hashable {
    public var name: String?
    public var brand: String?
    /// The latest price seen.
    public var price: Double?
    public var currency: String?
    public var availability: String?
    public var description: String?
    public var imageURL: String?
    /// The shop ("Amazon", "Shein").
    public var store: String?
    /// The first price seen, when it was saved: "↓ $50 since saved".
    public var originalPrice: Double?
    /// Prices seen by Check Price, oldest first, at most `maxHistory`.
    public var priceHistory: [PricePoint]?
    /// When the price was last checked.
    public var checkedAt: Date?
    public var origin: FieldOrigin?
    /// A lower price the page offers on a condition, as it labels it ("国补后", after
    /// the national subsidy; "券后", after a coupon). Kept beside `price`, which stays
    /// the one everyone pays, so shops compare alike.
    public var deal: Deal?
    /// The price before the subsidy or discount `price` is after, as the page shows it
    /// beside, small and gray (JD's "国补领后 ¥28,239", with ¥29,739 beside it).
    public var fullPrice: Double?
    /// Its barcode (EAN or UPC), as a shelf's price tag shows it: the same product
    /// anywhere, whatever each shop calls it.
    public var barcode: String?
    /// The variant saved, in the shop's words: its style, size, colour or shade ("Berry",
    /// "Black · M"), when the shop says which (`ProductVariant`).
    public var variant: String?
    /// When a check found it in stock again after it was sold out: the Watching widget
    /// shows it first for a while.
    public var restockedAt: Date?

    public static let maxHistory = 60

    public struct Deal: Codable, Sendable, Hashable {
        public var price: Double
        /// The page's own words for it: "到手价", "券后价", "国补后".
        public var label: String

        public init(price: Double, label: String) {
            self.price = price
            self.label = label
        }
    }

    public init(
        name: String? = nil, brand: String? = nil, price: Double? = nil, currency: String? = nil,
        availability: String? = nil, description: String? = nil, imageURL: String? = nil, store: String? = nil,
        originalPrice: Double? = nil, priceHistory: [PricePoint]? = nil, checkedAt: Date? = nil, origin: FieldOrigin? = nil,
        deal: Deal? = nil, fullPrice: Double? = nil, barcode: String? = nil, variant: String? = nil
    ) {
        self.name = name
        self.brand = brand
        self.price = price
        self.currency = currency
        self.availability = availability
        self.description = description
        self.imageURL = imageURL
        self.store = store
        self.originalPrice = originalPrice
        self.priceHistory = priceHistory
        self.checkedAt = checkedAt
        self.origin = origin
        self.deal = deal
        self.fullPrice = fullPrice
        self.barcode = barcode
        self.variant = variant
    }

    /// Whether it can be bought, as its page says (`availability`): nil where it says
    /// nothing, or something else.
    public enum Stock: String, Sendable {
        case inStock, soldOut
    }

    /// The stock a page's availability means: schema.org's ("OutOfStock",
    /// "https://schema.org/InStock"), Open Graph's ("out of stock", "oos"), Shopify's as
    /// recorded. One that can still be ordered (pre-order, back order) is in stock.
    public static func stock(of availability: String?) -> Stock? {
        guard let availability else { return nil }
        let word = (availability.split(separator: "/").last.map(String.init) ?? availability)
            .lowercased().filter(\.isLetter)
        switch word {
        case "outofstock", "soldout", "discontinued", "oos", "unavailable": return .soldOut
        case "instock", "limitedavailability", "onlineonly", "instoreonly", "preorder", "presale",
             "backorder", "madetoorder", "availablefororder", "available": return .inStock
        default: return nil
        }
    }

    public var stock: Stock? { Self.stock(of: availability) }

    /// The price change since it was saved, when there is one.
    public var changeSinceSaved: Double? {
        guard let price, let originalPrice, abs(price - originalPrice) >= 0.005 else { return nil }
        return price - originalPrice
    }

    /// Records a price seen at `date`: the latest price, the first one kept as the
    /// original, and the history (a point per change, or per day at most).
    public mutating func record(price newPrice: Double, currency newCurrency: String?, at date: Date) {
        var history = priceHistory ?? []
        if let newCurrency, let currency, newCurrency != currency {
            // Another currency (another region's page): start over rather than compare them.
            originalPrice = nil
            price = nil
            history = []
        }
        if history.isEmpty, let price {
            history.append(PricePoint(at: checkedAt ?? date, price: price))
        }
        if originalPrice == nil { originalPrice = price ?? newPrice }
        // Unchanged within a day: nothing new to keep.
        let unchanged = history.last.map { $0.price == newPrice && date.timeIntervalSince($0.at) < 86_400 } ?? false
        if !unchanged {
            history.append(PricePoint(at: date, price: newPrice))
        }
        priceHistory = Array(history.suffix(Self.maxHistory))
        price = newPrice
        currency = newCurrency ?? currency
        checkedAt = date
    }

    /// The lowest price seen.
    public var lowestPrice: Double? {
        ([price, originalPrice].compactMap { $0 } + (priceHistory ?? []).map(\.price)).min()
    }
}

public struct PlaceFields: Codable, Sendable, Hashable {
    public var name: String?
    public var address: String?
    public var latitude: Double?
    public var longitude: Double?
    public var telephone: String?

    public init(name: String? = nil, address: String? = nil, latitude: Double? = nil, longitude: Double? = nil, telephone: String? = nil) {
        self.name = name
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
        self.telephone = telephone
    }
}

public struct EventFields: Codable, Sendable, Hashable {
    public var name: String?
    public var startDate: Date?
    public var endDate: Date?
    public var venue: String?
    public var address: String?

    public init(name: String? = nil, startDate: Date? = nil, endDate: Date? = nil, venue: String? = nil, address: String? = nil) {
        self.name = name
        self.startDate = startDate
        self.endDate = endDate
        self.venue = venue
        self.address = address
    }
}

public struct RecipeFields: Codable, Sendable, Hashable {
    public var name: String?
    public var ingredients: [String]
    public var totalMinutes: Int?
    public var servings: String?

    public init(name: String? = nil, ingredients: [String] = [], totalMinutes: Int? = nil, servings: String? = nil) {
        self.name = name
        self.ingredients = ingredients
        self.totalMinutes = totalMinutes
        self.servings = servings
    }
}

public struct ArticleFields: Codable, Sendable, Hashable {
    public var headline: String?
    /// Its authors, as the page lists them: "Ann Lee, Bo Chen, Cai Wu".
    public var author: String?
    public var publisher: String?
    public var publishedAt: Date?
    /// A paper's summary, as its page gives it (`citation_abstract`).
    public var abstract: String?
    /// Where a paper appeared: its journal, conference or archive ("arXiv").
    public var venue: String?
    /// A paper's DOI, bare: "10.1145/3580305.3599256".
    public var doi: String?
    /// A paper's keywords, as its page or PDF gives them (its "Index Terms", 关键词).
    public var keywords: [String]?

    public init(
        headline: String? = nil, author: String? = nil, publisher: String? = nil, publishedAt: Date? = nil,
        abstract: String? = nil, venue: String? = nil, doi: String? = nil, keywords: [String]? = nil
    ) {
        self.headline = headline
        self.author = author
        self.publisher = publisher
        self.publishedAt = publishedAt
        self.abstract = abstract
        self.venue = venue
        self.doi = doi
        self.keywords = keywords
    }

    /// A scholarly paper, not a story: it has an abstract, a journal or a DOI.
    public var isPaper: Bool { abstract != nil || venue != nil || doi != nil }

    /// The DOI's own page.
    public var doiURL: URL? {
        doi.flatMap { URL(string: "https://doi.org/" + ($0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? $0)) }
    }

    /// Its authors one by one ("Ann Lee, Bo Chen" is two).
    public var authors: [String] {
        (author ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// What one says the other doesn't, this one's first.
    public func filling(from other: ArticleFields?) -> ArticleFields {
        guard let other else { return self }
        return ArticleFields(
            headline: headline ?? other.headline, author: author ?? other.author, publisher: publisher ?? other.publisher,
            publishedAt: publishedAt ?? other.publishedAt, abstract: abstract ?? other.abstract,
            venue: venue ?? other.venue, doi: doi ?? other.doi, keywords: keywords ?? other.keywords
        )
    }
}

/// The kind and fields a page declares about itself in schema.org JSON-LD.
public struct StructuredData: Sendable, Hashable {
    public var kind: SemanticKind
    public var fields: TypedFields

    public init(kind: SemanticKind, fields: TypedFields) {
        self.kind = kind
        self.fields = fields
    }
}

/// The result of the Extract stage (PRD U1). Facts only: no model output.
public struct Extraction: Sendable, Hashable {
    public var title: String?
    public var siteName: String?
    public var language: String?
    public var canonicalURL: URL?
    public var heroImageURL: URL?
    /// Readable article text, PDF text, or the page description as a fallback.
    public var contentText: String?
    public var ocrText: String?
    public var imageLabels: [String]
    public var barcodes: [String]
    public var structured: StructuredData?
    /// Facts about a file that don't say what kind of thing it is: a photo's time and
    /// place, a document's title and author. Kept in `typedFields` alongside `structured`.
    public var fileFields: TypedFields?
    /// The page's description tags (`description`, `og:description`).
    public var pageDescription: String?
    /// The link is a PDF's, and the site turned Laterwise away from it, or sent a sign-in
    /// or code page instead (`TypedFields.pdfNeedsSignIn`).
    public var pdfNeedsSignIn: Bool

    public init(
        title: String? = nil,
        siteName: String? = nil,
        language: String? = nil,
        canonicalURL: URL? = nil,
        heroImageURL: URL? = nil,
        contentText: String? = nil,
        ocrText: String? = nil,
        imageLabels: [String] = [],
        barcodes: [String] = [],
        structured: StructuredData? = nil,
        fileFields: TypedFields? = nil,
        pageDescription: String? = nil,
        pdfNeedsSignIn: Bool = false
    ) {
        self.title = title
        self.siteName = siteName
        self.language = language
        self.canonicalURL = canonicalURL
        self.heroImageURL = heroImageURL
        self.contentText = contentText
        self.ocrText = ocrText
        self.imageLabels = imageLabels
        self.barcodes = barcodes
        self.structured = structured
        self.fileFields = fileFields
        self.pageDescription = pageDescription
        self.pdfNeedsSignIn = pdfNeedsSignIn
    }

    /// What goes in the item's `typedFields`: the declared fields, with the file's own added.
    public var typedFields: TypedFields? {
        let description = pageDescription.flatMap(TypedFields.describing)
        guard var fields = structured?.fields ?? fileFields ?? (description != nil || pdfNeedsSignIn ? TypedFields() : nil) else {
            return nil
        }
        fields = fields.filling(from: fileFields)
        fields.pageDescription = fields.pageDescription ?? description
        fields.pdfNeedsSignIn = pdfNeedsSignIn ? true : nil
        return fields
    }
}
