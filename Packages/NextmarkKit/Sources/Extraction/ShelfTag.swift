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

/// A shop shelf's price tag, as a photo of it reads: the product's name, the price it's
/// sold at, and its barcode. Tags print more than one amount: a unit price ("$1.25 per
/// 100g", "Grundpreis 1 kg = 3,98 €", "单价"), the price it was ("Was", "statt", "原价"),
/// a saving, a member's or a multi-buy price ("2 für 3 €"). The one paid is the largest
/// type that isn't one of those, or the one labelled as the price ("零售价", "PVP",
/// "税込"). All of it is offered to the person to check before it's saved. Read in
/// English, Chinese, Japanese, German, French and Spanish.
public enum ShelfTag {
    public struct Reading: Sendable, Equatable {
        public var name: String?
        public var price: Double?
        public var currency: String?
        public var barcode: String?

        public init(name: String? = nil, price: Double? = nil, currency: String? = nil, barcode: String? = nil) {
            self.name = name
            self.price = price
            self.currency = currency
            self.barcode = barcode
        }
    }

    public typealias Line = PagePictureReader.Line

    /// An amount on the tag: what it reads as, and the lines it was read from (a price in
    /// large type and its cents set small beside it are one).
    struct Amount {
        var price: Double
        var currency: String?
        var lines: Set<Int>
        /// A whole number alone ("398"), with no sign or cents to say it's a price.
        var isBare: Bool
    }

    /// `localCurrency`: the currency a tag without a sign is in (the device's region's).
    public static func read(lines: [Line], barcodes: [String], localCurrency: String?) -> Reading {
        // Beside an amount that isn't the price paid now: a unit price, an old price, a
        // saving, a member's, multi-buy or deposit price, a phone number.
        let notThePrice = #/(?i)\bper\b|/\s?(kg|g|100\s?g|lb|oz|l|ml|100\s?ml|litre|liter|lt|st|stk|sheet|pack|pc|pcs)\b|\bunit\b|\bwas\b|\breg\b|\bregular\b|\brrp\b|\bsave\b|\boff\b|\bmember|\bclub\b|\bfor\b|\bdeposit\b|grundpreis|\bje\b|\bstatt\b|\buvp\b|\bspar|ersparnis|\bfür\b|pfand|\d\s?(kg|l|g|ml)\s?=|\ble\s(kg|litre)\b|\bau\s(kg|litre)\b|prix au|au lieu de|économi|\bsoit\b|\bpour\b|consigne|\bel\s(kg|litro)\b|precio por|\bantes\b|ahorr|\bpor\b|al kg|al litro|invece di|あたり|当たり|当り|割引|円引|値引|ポイント|単価|单价|元/|/斤|/千克|/公斤|/500g|每|原价|划线价|参考价|市场价|会员|节省|立减|折|第二件|买一送|满|返|券|积分|举报|监督|电话|物价员/#
        // Labelled as the price paid.
        let paid = #/(?i)零售价|售价|现价|促销价|特价|活动价|价格|販売価格|特価|売価|\bprice\b|\bnow\b|\bpreis\b|\bjetzt\b|\bnur\b|\bprix\b|\bprecio\b|\bpvp\b|\bahora\b|\bprezzo\b/#
        // A price before tax, or one paid only on some condition.
        let conditional = #/(?i)税抜|税別|本体|\bnet\b|hors taxe|\bht\b|zzgl/#
        // Japan's tags show the price with its tax ("税込 429円") beside the one without.
        let taxIncluded = #/税込|込み/#
        let words = lines.map(\.text).joined(separator: "\n")

        var best: (amount: Amount, score: Double)?
        var withTax: (amount: Amount, height: Double)?
        var priceLines = Set<Int>()
        for (index, line) in lines.enumerated() {
            let text = line.text.trimmingCharacters(in: .whitespaces)
            guard text.firstMatch(of: notThePrice) == nil else {
                // Not the name either.
                if amount(at: index, in: lines) != nil { priceLines.insert(index) }
                continue
            }
            guard let found = amount(at: index, in: lines), found.price > 0 else { continue }
            priceLines.formUnion(found.lines)
            if text.firstMatch(of: taxIncluded) != nil, withTax.map({ line.height > $0.height }) ?? true {
                withTax = (found, line.height)
            }
            var score = line.height
            if text.firstMatch(of: paid) != nil { score *= 1.6 }
            if text.firstMatch(of: conditional) != nil { score *= 0.4 }
            if found.isBare { score *= 0.8 }
            if best.map({ score > $0.score }) ?? true { best = (found, score) }
        }
        let chosen = withTax?.amount ?? best?.amount
        var reading = Reading()
        reading.price = chosen?.price
        if let chosen {
            reading.currency = currency(chosen.currency, words: words, local: localCurrency)
        }
        reading.name = name(in: lines, skipping: priceLines)

        // Its barcode, as the camera read it, else as printed under it ("9 300601 123456"):
        // a line of digits alone, twelve or thirteen of them.
        let printed = lines.map { $0.text.filter { !$0.isWhitespace } }
            .filter { $0.allSatisfy(\.isNumber) && ($0.count == 12 || $0.count == 13) }
        reading.barcode = (barcodes + printed).lazy.compactMap(productCode).first
        return reading
    }

    /// The price's currency: its sign's ("¥" is yuan or yen: the tag's words say which),
    /// else a sign elsewhere on the tag ("Grundpreis 1 l = 1,19 €"), else the region's.
    /// Not a code inside a word ("AVOCADO" isn't Canadian dollars).
    static func currency(_ found: String?, words: String, local: String?) -> String? {
        if let found { return PagePictureReader.currency(found, words: words) ?? found }
        let signs: [(String, String)] = [("€", "EUR"), ("£", "GBP"), ("円", "JPY"), ("元", "CNY"), ("￥", "CNY"), ("₩", "KRW"), ("₹", "INR")]
        if let sign = signs.first(where: { words.contains($0.0) }) { return sign.1 }
        let scalars = words.unicodeScalars
        let kana = scalars.contains { (0x3040...0x30FF).contains($0.value) }
        let han = scalars.contains { (0x4E00...0x9FFF).contains($0.value) }
        if kana { return "JPY" }
        if han, local != "HKD", local != "TWD" { return "CNY" }
        return local
    }

    /// The amount a line reads as: one with its currency ("$3.50", "398円", "3,99 €"), an
    /// amount alone ("3.50"), or a whole number alone ("398"); with its cents when
    /// they're set small beside it ("$3" and "50", "1" and ",99 €").
    static func amount(at index: Int, in lines: [Line]) -> Amount? {
        let line = lines[index]
        let text = line.text.trimmingCharacters(in: .whitespaces)
        // Only a currency's sign beside it: "0.75 kg" and "500 g" are weights.
        let withCents = #/^[$€£¥￥₩₹]?\s?(\d{1,4}(?:[.,]\d{2}))\s?[€元円*]?$/#
        let whole = #/^([$€£¥￥₩₹]?)\s?(\d{1,4})\s?([€元円]|[.,][-–])?\*?$/#
        var found: Amount?
        if let (price, currency) = PriceText.find(in: text) {
            found = Amount(price: price, currency: currency, lines: [index], isBare: false)
        } else if let match = text.wholeMatch(of: withCents), let price = PriceText.amount(String(match.output.1)) {
            found = Amount(price: price, currency: nil, lines: [index], isBare: false)
        } else if let match = text.wholeMatch(of: whole), let price = Double(match.output.2) {
            // A sign beside it says it's a price; on its own it may be one, set large.
            let marks = String(match.output.1) + String(match.output.3 ?? "")
            found = Amount(price: price, currency: nil, lines: [index], isBare: marks.isEmpty)
        }
        guard var amount = found else { return nil }
        // A whole amount ("$3", "1€") may have its cents beside it, small and raised.
        if amount.price == amount.price.rounded(), !text.contains(where: { ".,".contains($0) }),
           let (hundredths, sign, centsIndex) = cents(beside: index, in: lines) {
            amount.price = (amount.price * 100 + Double(hundredths)) / 100
            amount.currency = amount.currency ?? sign.flatMap { (PriceText.find(in: "1\($0)") ?? PriceText.find(in: "\($0)1"))?.1 }
            amount.lines.insert(centsIndex)
            amount.isBare = false
        }
        return amount
    }

    /// Cents set small beside a price's whole amount: "50", ".50", "99 €", at the top of
    /// it and just after it; the next line when where lines are across isn't known.
    static func cents(beside index: Int, in lines: [Line]) -> (Int, String?, Int)? {
        let pattern = #/^[.,]?(\d{2})\s?([€$£元円]?)\*?$/#
        let price = lines[index]
        let known = price.right > price.left
        for (other, line) in lines.enumerated() where other != index {
            guard let match = line.text.trimmingCharacters(in: .whitespaces).wholeMatch(of: pattern), let value = Int(match.output.1),
                  line.height < price.height * 0.8,
                  line.top >= price.top - price.height * 0.3, line.top <= price.top + price.height * 0.6
            else { continue }
            if known {
                guard line.left >= price.right - 0.02, line.left - price.right <= 0.2 else { continue }
            } else {
                guard other == index + 1 else { continue }
            }
            let sign = match.output.2.isEmpty ? nil : String(match.output.2)
            return (value, sign, other)
        }
        return nil
    }

    /// The product's name: a labelled one ("品名：金龙鱼大米", "Bezeichnung: …"), else the
    /// first line of words in the tag's larger type (a brand set small above it isn't
    /// the name), with a second line of it; not a banner ("SALE", "特价", "Angebot") or a
    /// field (its origin, size or code).
    static func name(in lines: [Line], skipping priceLines: Set<Int>) -> String? {
        let labelled = #/(?i)^(?:品名|商品名称|商品名|名称|artikel|bezeichnung|produit|désignation|producto|artículo|descripción|product|item)\s*[:：]\s*(.+)$/#
        for line in lines {
            if let match = line.text.trimmingCharacters(in: .whitespaces).wholeMatch(of: labelled) {
                let name = String(match.output.1).trimmingCharacters(in: .whitespaces)
                if !name.isEmpty { return name }
            }
        }
        let banner = #/(?i)^[!！\s]*(sale|special|special offer|offer|promo|promotion|new|hot|deal|angebot|aktion|sonderangebot|neu|nouveau|prix choc|oferta|rebajas|nuevo|特价|促销|新品|热卖|惊爆价|优惠|限时|セール|特売|お買い得|新商品|おすすめ)[!！\s]*$/#
        let field = #/(?i)^(产地|规格|单位|等级|货号|条码|编码|保质期|origin|herkunft|origine|origen|inhalt|contenu|contenido|size|größe|taille|tamaño|sku|art\.?\s?-?nr|ean|plu|code|产品编号|産地|内容量|規格)\s*[:：.]?/#
        let candidates = lines.enumerated().filter { index, line in
            let text = line.text.trimmingCharacters(in: .whitespaces)
            let han = text.unicodeScalars.filter { (0x3040...0x9FFF).contains($0.value) }.count
            return !priceLines.contains(index) && (text.filter(\.isLetter).count >= 3 || han >= 2) && text.count <= 80
                && text.filter(\.isNumber).count < 8
                && text.wholeMatch(of: banner) == nil && text.firstMatch(of: field) == nil
        }
        guard let tallest = candidates.map(\.element.height).max() else { return nil }
        guard let firstIndex = candidates.firstIndex(where: { $0.element.height >= tallest * 0.7 }) else { return nil }
        let first = candidates[firstIndex]
        var name = first.element.text.trimmingCharacters(in: .whitespaces)
        let next = candidates.index(after: firstIndex)
        if next < candidates.endIndex, candidates[next].offset == first.offset + 1,
           abs(candidates[next].element.height - first.element.height) <= first.element.height * 0.3 {
            name += " " + candidates[next].element.text.trimmingCharacters(in: .whitespaces)
        }
        return name.isEmpty ? nil : name
    }

    /// An EAN-13, EAN-8 or UPC-A whose check digit agrees; not a book's (978, 979: ISBNs).
    /// A UPC-A is given as the EAN-13 it also is ("0" before it), as the camera reads it.
    public static func productCode(_ text: String) -> String? {
        let digits = text.filter(\.isNumber)
        guard digits.count == text.filter({ !$0.isWhitespace }).count, [8, 12, 13].contains(digits.count),
              !digits.hasPrefix("978"), !digits.hasPrefix("979")
        else { return nil }
        let values = digits.compactMap(\.wholeNumberValue)
        // From the right, the digits before the check digit weigh 3, 1, 3, 1…
        let body = values.dropLast().reversed()
        let sum = body.enumerated().reduce(0) { total, pair in total + pair.element * (pair.offset.isMultiple(of: 2) ? 3 : 1) }
        guard (10 - sum % 10) % 10 == values.last else { return nil }
        return digits.count == 12 ? "0" + digits : digits
    }
}

#if canImport(Vision)
import Vision

extension ShelfTag {
    /// Reads a photo of a price tag (JPEG data) on this device: its text, read in its
    /// own language, and its barcodes.
    public static func read(picture data: Data, localCurrency: String?) async -> Reading {
        let lines = await PagePictureReader.lines(picture: data)
        let barcodes = (try? await DetectBarcodesRequest().perform(on: data))?.compactMap(\.payloadString) ?? []
        return read(lines: lines, barcodes: barcodes, localCurrency: localCurrency)
    }
}
#endif
