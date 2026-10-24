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
/// 100g"), the price it was ("Was $4.50"), a saving ("Save $1"), a member's price. The
/// one paid is the largest type that isn't one of those. All of it is offered to the
/// person to check before it's saved.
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

    /// `localCurrency`: the currency a tag without a sign is in (the device's region's).
    public static func read(lines: [PagePictureReader.Line], barcodes: [String], localCurrency: String?) -> Reading {
        // Words beside an amount that isn't the price paid now.
        let notThePrice = #/(?i)\bper\b|/\s?(kg|g|100\s?g|lb|oz|l|ml|100\s?ml|litre|liter|lt|sheet|pack)\b|\bunit\b|\bwas\b|\bsave\b|\boff\b|\bmember|\bclub\b|单价|元/|/斤|/千克|/公斤|/500g|原价|会员|节省|立减/#
        // An amount alone, as tags print the price in large type: "3.50", "$3.50", "3,50 €".
        let bareAmount = #/^[^\d]{0,3}\s?(\d{1,4}(?:[.,]\d{2}))\s?[^\d]{0,3}$/#
        var reading = Reading()
        var best: (price: Double, currency: String?, height: Double)?
        var priceLines = Set<Int>()
        for (index, line) in lines.enumerated() {
            let text = line.text.trimmingCharacters(in: .whitespaces)
            guard text.firstMatch(of: notThePrice) == nil else {
                if text.contains(where: \.isNumber) { priceLines.insert(index) }
                continue
            }
            var found: (Double, String?)?
            if let (price, currency) = PriceText.find(in: text) {
                found = (price, currency)
            } else if let match = text.wholeMatch(of: bareAmount), let price = PriceText.amount(String(match.output.1)) {
                found = (price, nil)
            }
            guard let (price, currency) = found, price > 0 else { continue }
            priceLines.insert(index)
            if best.map({ line.height > $0.height }) ?? true {
                best = (price, currency, line.height)
            }
        }
        reading.price = best?.price
        reading.currency = best?.currency ?? (best != nil ? localCurrency : nil)

        // The name: the first lines of words, in the type of the first one (a second
        // line of it, not the small print under it).
        let words = lines.enumerated().filter { index, line in
            !priceLines.contains(index) && line.text.filter(\.isLetter).count >= 3 && line.text.count <= 80
                && line.text.filter(\.isNumber).count < 8
        }
        if let first = words.first {
            var name = first.element.text
            if words.count > 1, words[1].offset == first.offset + 1,
               abs(words[1].element.height - first.element.height) <= first.element.height * 0.3 {
                name += " " + words[1].element.text
            }
            reading.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Its barcode, as the camera read it, else as printed under it ("9 300601 123456"):
        // a line of digits alone, twelve or thirteen of them.
        let printed = lines.map { $0.text.filter { !$0.isWhitespace } }
            .filter { $0.allSatisfy(\.isNumber) && ($0.count == 12 || $0.count == 13) }
        reading.barcode = (barcodes + printed).lazy.compactMap(productCode).first
        return reading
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
    /// Reads a photo of a price tag (JPEG data) on this device: its text and barcodes.
    public static func read(picture data: Data, localCurrency: String?) async -> Reading {
        let lines = await PagePictureReader.lines(picture: data)
        let barcodes = (try? await DetectBarcodesRequest().perform(on: data))?.compactMap(\.payloadString) ?? []
        return read(lines: lines, barcodes: barcodes, localCurrency: localCurrency)
    }
}
#endif
