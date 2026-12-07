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

/// A shop's product, from the tags many shops add for link previews
/// (`product:price:amount`, `og:price:amount`, microdata `price`) when the page has
/// no schema.org product, and from the text a shopping app shares.
public enum ProductPage {
    /// Hosts of shops: a link to one with a price in its shared text is a product.
    static let shopHosts = [
        "amazon.", "a.co", "amzn.", "ebay.", "temu.", "shein.", "aliexpress.", "alibaba.", "taobao.", "tmall.",
        "jd.com", "3.cn", "yangkeduo.", "pinduoduo.", "etsy.", "walmart.", "target.com", "bestbuy.", "costco.",
        "ikea.", "zara.", "uniqlo.", "hm.com", "nike.", "adidas.", "myshopify.com", "shopify.",
        "rakuten.", "mercari.", "zalando.", "asos.", "vip.com", "dangdang.", "suning.",
        // More shops in China (short links included), Europe and the US.
        "tb.cn", "jd.hk", "pinduoduo", "goofish.", "1688.com", "dewu.", "otto.de", "bol.com", "cdiscount.", "fnac.",
        "allegro.", "argos.", "johnlewis.", "currys.", "mediamarkt.", "vinted.", "aboutyou.", "homedepot.", "lowes.",
        "macys.", "nordstrom.", "wayfair.", "kohls.", "sephora.", "ulta.", "newegg.",
        // Japan's shops and marketplaces (Rakuten and Mercari are above).
        "shopping.yahoo.co.jp", "paypaymall.yahoo.co.jp", "paypayfleamarket.yahoo.co.jp", "auctions.yahoo.co.jp",
        "lohaco.yahoo.co.jp", "zozo.jp", "yodobashi.com", "biccamera.com", "qoo10.", "lohaco.", "wowma.jp", "fril.jp", "nitori-net.jp",
        "muji.com", "gu-global.com", "joshinweb.jp", "edion.com", "ksdenki.com", "nojima.co.jp", "yamada-denkiweb.com",
        "kojima.net", "sofmap.com", "askul.co.jp", "monotaro.com", "loft.co.jp", "hands.net", "abc-mart.net",
        "hmv.co.jp", "tower.jp", "dinos.co.jp", "shop-list.com",
        // Next, by its countries' sites (a bare "next." would be any "next" domain).
        "next.co.uk", "next.com.au", "next.us", "next.ie", "next.de", "next.eu", "next.jp", "next.ae", "next.com.cn",
    ]

    /// Hosts in a shop's domain that aren't its shop: a place from Apple Maps isn't
    /// something to buy.
    static let notShopHosts = [
        "maps.apple.com", "music.apple.com", "tv.apple.com", "podcasts.apple.com", "books.apple.com",
        "apps.apple.com", "itunes.apple.com", "support.apple.com", "developer.apple.com", "discussions.apple.com",
    ]

    public static func isShop(_ url: URL?) -> Bool {
        guard let url, let host = url.host()?.lowercased() else { return false }
        // Whole names only: "a.co" is Amazon, not canva.com; "otto.de" isn't lotto.de.
        let dotted = "." + host + "."
        if notShopHosts.contains(where: { dotted.hasSuffix("." + $0 + ".") }) { return false }
        // Apple sells only in its Store (apple.com/shop, apple.com/cn/shop): its
        // research, newsroom and product pages are to read.
        if dotted.hasSuffix(".apple.com.") || dotted.hasSuffix(".apple.com.cn.") {
            return ["apple.com", "www.apple.com", "apple.com.cn", "www.apple.com.cn"].contains(host)
                && url.path().lowercased().split(separator: "/").contains("shop")
        }
        return shopHosts.contains { shop in dotted.contains("." + shop + (shop.hasSuffix(".") ? "" : ".")) }
    }

    /// The product's own link, where a shop sent the browser to a page urging its app
    /// instead: JD's "下载页" (wqs.jd.com/downloadApp) keeps it in `yinliuhuanqi`.
    public static func productLink(behind url: URL?) -> URL? {
        guard let url, let host = url.host()?.lowercased(), host == "wqs.jd.com", url.path().contains("downloadApp"),
              let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                .first(where: { $0.name == "yinliuhuanqi" })?.value,
              let link = URL(string: value), link.scheme == "https", isJD(link)
        else { return nil }
        return link
    }

    /// JD's pages, its short links (3.cn) included.
    public static func isJD(_ url: URL?) -> Bool {
        guard let host = url?.host()?.lowercased() else { return false }
        return ["jd.com", "jd.hk", "3.cn"].contains { host == $0 || host.hasSuffix("." + $0) }
    }

    /// A shop page title that names only the shop (`PageText.namesOnlyTheShop`).
    public static func namesOnlyTheShop(_ title: String?) -> Bool {
        PageText.namesOnlyTheShop(title)
    }

    /// A product with the lower price its page's words label as after a subsidy or a
    /// coupon (`PriceText.deal`).
    static func withDeal(_ structured: StructuredData?, in text: String?) -> StructuredData? {
        guard var structured, structured.kind == .product, var product = structured.fields.product, let text else {
            return structured
        }
        product.deal = PriceText.deal(in: text, below: product.price)
        structured.fields.product = product
        return structured
    }

    /// The tags' product, when they state a price.
    static func product(tags: [String: String], title: String?, description: String?, imageURL: String?, siteName: String?) -> ProductFields? {
        let lowered = Dictionary(tags.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { first, _ in first })
        let amount = lowered["product:price:amount"] ?? lowered["og:price:amount"] ?? lowered["itemprop:price"] ?? lowered["price"]
        var currency = lowered["product:price:currency"] ?? lowered["og:price:currency"]
            ?? lowered["itemprop:pricecurrency"] ?? lowered["pricecurrency"]
        var origin = FieldOrigin.page
        var price = amount.flatMap(PriceText.amount)
        if price == nil, let shown = lowered["laterwise:price"], let read = shownPrice(shown, currency: lowered["laterwise:currency"]) {
            // No tag states it: the price as the page shows it (ProductPrice.js), read
            // by the shop's own price element, or else picked out of the layout.
            price = read.price
            currency = currency ?? read.currency
            origin = lowered["laterwise:pricesource"] == "selector" ? .page : .shown
        }
        guard let price else { return nil }
        return ProductFields(
            name: lowered["og:title"] ?? title,
            brand: lowered["product:brand"],
            price: price,
            currency: currency?.uppercased(),
            availability: lowered["product:availability"],
            description: (lowered["og:description"] ?? description).map { String($0.prefix(500)) },
            imageURL: (lowered["og:image:secure_url"] ?? lowered["og:image"]).map(SchemaOrg.withScheme) ?? imageURL.map(SchemaOrg.withScheme),
            store: lowered["og:site_name"] ?? siteName,
            origin: origin
        )
    }

    /// The price a shop keeps in its page's scripts (Target, Shein, Walmart): there in the
    /// HTML even before the page shows it. The same patterns as ProductPrice.js.
    static func embeddedPrice(inHTML html: String, host: String?) -> (price: Double, currency: String?)? {
        guard let host = host?.lowercased() else { return nil }
        var patterns: [(Regex<(Substring, Substring)>, String?)] = []
        // Quotes may be escaped (Target's data is JSON inside a JSON string), and the
        // price may be too (a "\u0024" for the dollar sign).
        if host == "target.com" || host.hasSuffix(".target.com") {
            patterns = [
                (#/\\?"formatted_current_price\\?"\s*:\s*\\?"((?:[^"\\]|\\u[0-9a-fA-F]{4}){1,40})/#, "USD"),
                (#/\\?"current_retail\\?"\s*:\s*([\d.]{1,12})/#, "USD"),
            ]
        } else if host.contains("shein.") {
            patterns = [
                (#/\\?"salePrice\\?"\s*:\s*\{[^{}]{0,400}?\\?"amountWithSymbol\\?"\s*:\s*\\?"((?:[^"\\]|\\u[0-9a-fA-F]{4}){1,40})/#, nil),
            ]
        } else if host.contains("walmart.") {
            patterns = [
                (#/\\?"currentPrice\\?"\s*:\s*\{[^{}]{0,400}?\\?"priceString\\?"\s*:\s*\\?"((?:[^"\\]|\\u[0-9a-fA-F]{4}){1,40})/#, nil),
            ]
        }
        for (pattern, code) in patterns {
            guard let match = html.firstMatch(of: pattern) else { continue }
            let text = unescaped(String(match.output.1))
            if let read = shownPrice(text, currency: code) { return read }
        }
        return nil
    }

    /// "\u002412.49" → "$12.49".
    static func unescaped(_ text: String) -> String {
        text.replacing(#/\\u([0-9a-fA-F]{4})/#) { match in
            UInt32(match.output.1, radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? ""
        }
    }

    /// "$1,299.00", "US$25", "29.99": a shown price and its currency.
    static func shownPrice(_ text: String, currency: String?) -> (price: Double, currency: String?)? {
        // Digits a shop draws as pictures or in its own font read as "?" (JD's "¥2??89").
        guard !text.contains(where: { "?？\u{FFFD}".contains($0) }) else { return nil }
        let code = currency.flatMap { $0.count == 3 ? $0.uppercased() : nil }
        if let (price, found) = PriceText.find(in: text) { return (price, code ?? found) }
        return PriceText.amount(text).map { ($0, code) }
    }

    /// A page's product, its gaps filled from the tags: a schema.org product often has
    /// no image or shop name; a page without one may still state its price.
    static func complete(_ structured: StructuredData?, with tagged: ProductFields?) -> StructuredData? {
        guard let tagged else { return structured }
        guard let structured else { return StructuredData(kind: .product, fields: TypedFields(product: tagged)) }
        guard structured.kind == .product, var product = structured.fields.product else { return structured }
        if product.price == nil, let price = tagged.price {
            product.price = price
            product.currency = product.currency ?? tagged.currency
            product.origin = tagged.origin
        }
        product.description = product.description ?? tagged.description
        product.imageURL = product.imageURL ?? tagged.imageURL
        product.store = product.store ?? tagged.store
        product.brand = product.brand ?? tagged.brand
        var completed = structured
        completed.fields.product = product
        return completed
    }

    /// What a shopping app shares ("Wool Coat – $89.99 https://…", "【京东】https://3.cn/…
    /// 「Tyre 225/45R17」"): a product named by the text, at the price in it if any. Shops
    /// in China show their pages only to signed-in people; the text is all there is.
    static func product(sharedText text: String, url: URL?, siteName: String?) -> ProductFields? {
        guard isShop(url) else { return nil }
        let found = PriceText.find(in: text)
        let named = SharedText.title(in: text)
        guard found != nil || named != nil else { return nil }
        let firstLine = text.split(whereSeparator: \.isNewline)
            .map { $0.replacingOccurrences(of: #"https?://\S+"#, with: "", options: .regularExpression) }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { $0.count >= 3 }
        let name = named ?? firstLine
        return ProductFields(
            name: name.map { String($0.prefix(140)) }, price: found?.0, currency: found?.1,
            store: SharedText.app(in: text) ?? siteName, origin: .text
        )
    }

    /// A product named by its own link, where its page couldn't be read at all (Best
    /// Buy's app links drop a request that isn't a browser's; Next's need scripts):
    /// "/product/insignia-50-class-f50-series-led-4k-uhd-smart-fire-tv/J2FPJKSFVR/sku/6607830"
    /// is a product named "Insignia 50 Class F50 Series LED 4K UHD Smart Fire TV".
    static func product(namedByLink url: URL?, siteName: String?) -> ProductFields? {
        guard isShop(url), let name = name(fromPathOf: url) else { return nil }
        return ProductFields(name: name, store: siteName, origin: .text)
    }

    /// Words a link's path names its product in: the longest segment of three or more
    /// hyphenated words, after a product marker where there is one ("/product/…",
    /// "/p/…", "/style/…"), or before Amazon's "/dp/". Nil for a path of IDs only.
    static func name(fromPathOf url: URL?) -> String? {
        guard let url else { return nil }
        let segments = url.path().split(separator: "/").map { $0.removingPercentEncoding ?? String($0) }
        let worded = segments.filter { segment in
            let words = segment.split(whereSeparator: { $0 == "-" || $0 == "_" })
            return words.count >= 3 && words.filter { $0.contains(where: \.isLetter) }.count >= 2
                && !segment.contains(".")
        }
        guard let longest = worded.max(by: { $0.count < $1.count }) else { return nil }
        let acronyms: Set<String> = [
            "tv", "led", "oled", "qled", "uhd", "hd", "hdr", "lcd", "usb", "ssd", "hdd", "gps", "ii", "iii", "xl", "xxl",
            "nfc", "ram", "cpu", "gpu", "pc", "uk", "us", "eu",
        ]
        let words = longest.split(whereSeparator: { $0 == "-" || $0 == "_" }).map { word -> String in
            let lowered = word.lowercased()
            if acronyms.contains(lowered) { return lowered.uppercased() }
            // "4k", "f50": one letter with digits is a model's name, in capitals.
            if word.contains(where: \.isNumber), word.filter(\.isLetter).count == 1 { return word.uppercased() }
            return lowered.prefix(1).uppercased() + lowered.dropFirst()
        }
        let name = words.joined(separator: " ")
        return name.count >= 8 ? name : nil
    }

    /// A product without a description takes the page's own.
    static func described(_ structured: StructuredData?, by description: String?) -> StructuredData? {
        guard var structured, structured.kind == .product, var product = structured.fields.product, product.description == nil,
              let description = description.flatMap(TypedFields.describing)
        else { return structured }
        product.description = description
        structured.fields.product = product
        return structured
    }
}

/// Prices written in text: "$1,299.00", "1.299,00 €", "¥199", "199元", "US$ 25".
public enum PriceText {
    /// "1,299.00" → 1299, "1.299,00" → 1299, "12,50" → 12.5, "1299" → 1299.
    public static func amount(_ text: String) -> Double? {
        let digits = text.filter { $0.isNumber || $0 == "." || $0 == "," }
        guard !digits.isEmpty else { return nil }
        let lastDot = digits.lastIndex(of: ".")
        let lastComma = digits.lastIndex(of: ",")
        var normalized: String
        switch (lastDot, lastComma) {
        case let (dot?, comma?):
            // Whichever comes last is the decimal mark.
            normalized = dot > comma ? digits.replacingOccurrences(of: ",", with: "")
                : digits.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        case let (nil, comma?):
            // "12,50" is a decimal comma; "1,299" a thousands separator.
            let decimals = digits.distance(from: comma, to: digits.endIndex) - 1
            normalized = decimals == 3 ? digits.replacingOccurrences(of: ",", with: "") : digits.replacingOccurrences(of: ",", with: ".")
        case let (dot?, nil):
            let decimals = digits.distance(from: dot, to: digits.endIndex) - 1
            let dots = digits.filter { $0 == "." }.count
            normalized = dots > 1 || decimals == 3 ? digits.replacingOccurrences(of: ".", with: "") : digits
        default:
            normalized = digits
        }
        guard let value = Double(normalized), value > 0, value < 10_000_000 else { return nil }
        return value
    }

    /// The lowest price `text` labels as after a subsidy, a coupon or a trade-in, as
    /// Chinese shops do: "国补后 ¥24,624", "券后价：299", "到手价 ¥1,299". Only one below
    /// the price everyone pays (`regular`), and not absurdly below it; the label is kept.
    public static func deal(in text: String, below regular: Double?) -> ProductFields.Deal? {
        let labelled = #/(国家补贴价|政府补贴价|国补领后价|补贴领后价|国补领后|补贴领后|活动券后价|活动券后|券后价|国补后|补贴后|补贴价|到手价|换新价|券后)\s*[:：]?\s*约?\s*(?:¥|￥|RMB)?\s*(\d[\d,]*(?:\.\d{1,2})?)/#
        var best: ProductFields.Deal?
        for match in text.prefix(30_000).matches(of: labelled) {
            guard let price = amount(String(match.output.2)) else { continue }
            if let regular, price >= regular - 0.005 || price < regular * 0.3 { continue }
            if best.map({ price < $0.price }) ?? true {
                best = ProductFields.Deal(price: price, label: String(match.output.1))
            }
        }
        return best
    }

    /// The first price in `text` with its currency.
    public static func find(in text: String) -> (Double, String?)? {
        // French shops write the cents after the euro sign (Cdiscount's "21€90",
        // "1 299€99"): one amount, not "€90".
        let euroCents = #/(?:^|[^\d.,])(\d{1,3}(?:[\s.]\d{3})+|\d+)\s?€(\d{2})(?!\d)/#
        if let match = text.firstMatch(of: euroCents),
           let value = Double(String(match.output.1).filter(\.isNumber) + "." + match.output.2), value > 0 {
            return (value, "EUR")
        }
        let before = #/(US\$|C\$|A\$|HK\$|S\$|NT\$|R\$|\$|€|£|¥|￥|₩|₹|RMB|CNY|USD|EUR|GBP|JPY|HKD|AUD|CAD)\s?(\d[\d.,]*\d|\d)/#
        let after = #/(\d[\d.,]*\d|\d)\s?(元|円|€|USD|EUR|GBP|CNY|RMB)/#
        if let match = text.firstMatch(of: before), let value = amount(String(match.output.2)) {
            return (value, currency(String(match.output.1), in: text))
        }
        if let match = text.firstMatch(of: after), let value = amount(String(match.output.1)) {
            return (value, currency(String(match.output.2), in: text))
        }
        return nil
    }

    /// A price written in text, with the line it's on.
    public struct Mention: Sendable, Hashable {
        public var price: Double
        public var currency: String?
        /// The line it was read from: "Now $29.99", "List price: $39.99".
        public var line: String
    }

    /// Every price in `text` that names its currency, in reading order, each once: what a
    /// screenshot of a shop's page says, for the person to pick the real one.
    public static func all(in text: String, limit: Int = 8) -> [Mention] {
        var mentions: [Mention] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let line = line.trimmingCharacters(in: .whitespaces)
            var rest = Substring(line)
            while let (price, currency, range) = next(in: rest, context: text) {
                if let price, !mentions.contains(where: { $0.price == price && $0.currency == currency }) {
                    mentions.append(Mention(price: price, currency: currency, line: String(line.prefix(80))))
                    if mentions.count == limit { return mentions }
                }
                rest = rest[range.upperBound...]
            }
        }
        return mentions
    }

    /// The next amount with a currency in `text`, and where it ends; its price is nil
    /// when the digits aren't one.
    static func next(in text: Substring, context: String) -> (Double?, String?, Range<Substring.Index>)? {
        let before = #/(US\$|C\$|A\$|HK\$|S\$|NT\$|R\$|\$|€|£|¥|￥|₩|₹|RMB|CNY|USD|EUR|GBP|JPY|HKD|AUD|CAD)\s?(\d[\d.,]*\d|\d)/#
        let after = #/(\d[\d.,]*\d|\d)\s?(元|円|€|USD|EUR|GBP|CNY|RMB)/#
        let early = text.firstMatch(of: before)
        let late = text.firstMatch(of: after)
        if let early, late.map({ early.range.lowerBound <= $0.range.lowerBound }) ?? true {
            return (amount(String(early.output.2)), currency(String(early.output.1), in: context), early.range)
        }
        if let late {
            return (amount(String(late.output.1)), currency(String(late.output.2), in: context), late.range)
        }
        return nil
    }

    static func currency(_ symbol: String, in text: String) -> String? {
        switch symbol {
        case "US$", "USD": "USD"
        case "C$", "CAD": "CAD"
        case "A$", "AUD": "AUD"
        case "HK$", "HKD": "HKD"
        case "S$": "SGD"
        case "NT$": "TWD"
        case "R$": "BRL"
        case "€", "EUR": "EUR"
        case "£", "GBP": "GBP"
        case "₩": "KRW"
        case "₹": "INR"
        case "元", "RMB", "CNY": "CNY"
        // Full-width, as Chinese shops write it and Japanese ones too ("￥1,980"): yen on a
        // page in Japanese.
        case "￥": ReceiptParser.isJapanese(text) && !text.contains("元") ? "JPY" : "CNY"
        case "円", "JPY": "JPY"
        // Yuan or yen: the words around it say which, else where the person is.
        case "¥": ReceiptParser.currencyCode(in: text) ?? "JPY"
        // A bare "$" is the person's own dollar (Canada, Australia…), else the US one.
        case "$": dollarCurrency
        default: nil
        }
    }

    static var dollarCurrency: String {
        let local = Locale.current.currency?.identifier ?? "USD"
        return ["CAD", "AUD", "NZD", "HKD", "SGD", "TWD"].contains(local) ? local : "USD"
    }
}

/// A product's price as its page showed it once the page's scripts ran: read by
/// `laterwisePrice()` (Extensions/Shared/ProductPrice.js) in the app's own WebKit page.
public struct ShownPrice: Sendable, Equatable {
    public var price: Double
    public var currency: String?
    /// `.page` when read from the shop's own price element; `.shown` when picked out
    /// of the layout (worth a "Correct?").
    public var origin: FieldOrigin

    public init(price: Double, currency: String?, origin: FieldOrigin) {
        self.price = price
        self.currency = currency
        self.origin = origin
    }

    /// What `laterwisePrice()` returned: `{price, currency, source}`, or null.
    public init?(script result: Any?) {
        guard let result = result as? [String: Any], let text = result["price"] as? String,
              let read = ProductPage.shownPrice(text, currency: result["currency"] as? String)
        else { return nil }
        self.init(
            price: read.price,
            currency: read.currency?.uppercased(),
            origin: result["source"] as? String == "selector" ? .page : .shown
        )
    }
}

/// A page as a browser showed it once its scripts ran (`WebPagePriceReader` in the app):
/// the price it showed, its words, for a summary when a plain request got none, and its
/// description tags (a shop may send those only to a browser).
public struct RenderedPage: Sendable, Equatable {
    public var price: ShownPrice?
    public var text: String?
    public var description: String?
    /// The price in the address the page ended up at (`ProductPage.linkPrice`), when it
    /// showed none: the price when the link was shared, so for saving, not for a check.
    public var linkPrice: ShownPrice?
    /// The product's name as the page shows it, for an item named only by its link.
    public var name: String?
    /// A lower price the page labels as after a subsidy or a coupon (`PriceText.deal`).
    public var deal: ProductFields.Deal?
    /// The price before the subsidy or discount `price` is after (`ProductFields.fullPrice`).
    public var fullPrice: Double?
    /// The product's picture as the page showed it (an absolute web address).
    public var imageURL: String?
    /// The seller's shop on a marketplace's page ("光明京东自营旗舰店").
    public var store: String?
    /// The variant chosen on the page, as it shows it ("Acai Mango · 0.7 Ounce").
    public var variant: String?
    /// The page was the shop's sign-in: it shows the product only to signed-in people.
    public var signInRequired = false
    /// Where the page ended up (a short link's shop: amzn.asia's amazon.co.jp), whose
    /// currency its "¥" is in.
    public var finalURL: URL?
    /// Whether it can be bought, as the page says (`ProductFields.availability`).
    public var availability: String?

    public init(
        price: ShownPrice?, text: String?, description: String? = nil, linkPrice: ShownPrice? = nil,
        name: String? = nil, deal: ProductFields.Deal? = nil, fullPrice: Double? = nil, imageURL: String? = nil,
        store: String? = nil, signInRequired: Bool = false, finalURL: URL? = nil, variant: String? = nil,
        availability: String? = nil
    ) {
        self.availability = availability
        self.variant = variant
        self.finalURL = finalURL
        self.signInRequired = signInRequired
        self.store = store
        self.imageURL = imageURL
        self.fullPrice = fullPrice
        self.price = price
        self.text = text
        self.description = description
        self.linkPrice = linkPrice
        self.name = name
        self.deal = deal
    }
}

extension ProductPage {
    /// The price a shop writes into its own link: Taobao and Tmall share links lead to
    /// an address with `price=` in it (yuan), what the app showed when it was shared.
    /// Their pages show nothing to a browser that isn't signed in, so it's often the
    /// only price there is. Picked out, not stated by the page: worth a "Correct?".
    public static func linkPrice(in url: URL) -> ShownPrice? {
        guard let host = url.host()?.lowercased(),
              ["taobao.com", "tmall.com"].contains(where: { host == $0 || host.hasSuffix("." + $0) }),
              let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                .first(where: { $0.name == "price" })?.value,
              let price = Double(value), price > 0, price < 10_000_000
        else { return nil }
        return ShownPrice(price: price, currency: "CNY", origin: .shown)
    }
}
