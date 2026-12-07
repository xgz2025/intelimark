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

/// The price a shop's page shows, read from a picture of the page with on-device text
/// recognition: what a person sees, where a page's own text can't say it. JD draws some
/// prices as pictures or in a font of its own ("¥2??89" to a script); a picture of the
/// page still shows "¥1820.5". Used when the page's text gave no price. A PDF of the
/// page wouldn't do: its text is the page's text, pictures and odd fonts included.
public enum PagePictureReader {
    /// A line of text in the picture: its words, its height (the type's size) and where
    /// its top is, both as fractions of the picture's height; where it starts and ends
    /// across, as fractions of its width (both 0 when not known); and how sure the reader
    /// was of its words, 0 to 1.
    public struct Line: Sendable, Equatable {
        public var text: String
        public var height: Double
        public var top: Double
        public var left: Double
        public var right: Double
        public var confidence: Double

        public init(text: String, height: Double, top: Double, left: Double = 0, right: Double = 0, confidence: Double = 1) {
            self.text = text
            self.height = height
            self.top = top
            self.left = left
            self.right = right
            self.confidence = confidence
        }
    }

    /// A page's lines in the order they're read: column by column, each top to bottom,
    /// and a line across the columns (a chapter's title, a page's head or foot) where it
    /// falls between them. A spread (an open book's two pages) is two columns, and each
    /// page may have two of its own. Lines side by side on one row (a number and its
    /// heading) read left to right.
    public static func readingOrder(_ lines: [Line]) -> [Line] {
        ordered(lines, depth: 0)
    }

    private static func ordered(_ lines: [Line], depth: Int) -> [Line] {
        guard depth < 3, let gutter = gutter(of: lines) else { return rows(lines) }
        // Lines across the gutter split the page into bands, each read column by column.
        var result: [Line] = []
        var band: [Line] = []
        func flush() {
            let left = band.filter { side(of: $0, gutter: gutter) == .left }
            let right = band.filter { side(of: $0, gutter: gutter) == .right }
            result += ordered(left, depth: depth + 1) + ordered(right, depth: depth + 1)
            band = []
        }
        for line in lines.sorted(by: { $0.top < $1.top }) {
            if side(of: line, gutter: gutter) == .across {
                flush()
                result.append(line)
            } else {
                band.append(line)
            }
        }
        flush()
        return result
    }

    /// Where a page's lines part into two columns: the place across it that the fewest
    /// lines cross, with lines of several rows wholly on each side. Nil for one column,
    /// or where the lines' places across aren't known.
    static func gutter(of lines: [Line]) -> Double? {
        let placed = lines.filter { $0.right > $0.left }
        guard placed.count >= 6, placed.count * 5 >= lines.count * 4,
              let start = placed.map(\.left).min(), let end = placed.map(\.right).max(), end - start > 0.2
        else { return nil }
        // Short lines (a page number, a lone word) don't make or break a column: they're left
        // out of the count, and the gutter is the middle of the gap they may sit in, so a
        // centred page number lies across it and is read after both columns.
        let wide = placed.filter { $0.right - $0.left >= (end - start) * 0.2 }
        typealias Score = (x: Double, crossing: Int, balance: Int)
        var scores: [Score?] = []
        // Within the middle of what the lines span: a column's ragged edge isn't a gutter.
        // Finely: on a tilted page the gap between the columns is narrow.
        let steps = 200
        for step in 1..<steps {
            let x = start + (end - start) * (0.25 + 0.5 * Double(step) / Double(steps))
            let crossing = wide.filter { side(of: $0, gutter: x) == .across }.count
            let leftLines = wide.filter { side(of: $0, gutter: x) == .left }
            let rightLines = wide.filter { side(of: $0, gutter: x) == .right }
            // Lines on each side (a chapter's last column may have only two), and only a
            // line or two across (titles, heads).
            guard leftLines.count >= 2, rightLines.count >= 2, crossing * 5 <= wide.count else {
                scores.append(nil)
                continue
            }
            // A column on the right starts at its margin, and its lines sit beside lines on
            // the left, row by row: lines that merely end short, or are set apart (an
            // attribution on its own row), aren't one.
            let starts = rightLines.map(\.left)
            let beside = rightLines.filter { line in
                leftLines.contains { abs($0.top - line.top) < max($0.height, line.height) }
            }.count
            guard let margin = starts.min(), starts.filter({ $0 - margin < 0.03 }).count >= 2,
                  beside >= 2, beside * 2 >= rightLines.count
            else {
                scores.append(nil)
                continue
            }
            scores.append((x, crossing, min(leftLines.count, rightLines.count)))
        }
        // Fewest lines across, then the most even columns; of a run of such places, its middle.
        let isBetter = { (a: Score, b: Score) in
            a.crossing < b.crossing || (a.crossing == b.crossing && a.balance > b.balance)
        }
        guard let top = scores.compactMap({ $0 }).min(by: isBetter) else { return nil }
        var run: [Double] = []
        var longest: [Double] = []
        for score in scores {
            if let score, score.crossing == top.crossing, score.balance == top.balance {
                run.append(score.x)
                if run.count > longest.count { longest = run }
            } else {
                run = []
            }
        }
        guard let first = longest.first, let last = longest.last else { return nil }
        let gutter = (first + last) / 2
        // The columns must sit side by side down the page, not one above the other (a
        // heading set to the left over a paragraph set to the right).
        let left = placed.filter { side(of: $0, gutter: gutter) == .left }.map(\.top)
        let right = placed.filter { side(of: $0, gutter: gutter) == .right }.map(\.top)
        guard let leftTop = left.min(), let leftBottom = left.max(), let rightTop = right.min(), let rightBottom = right.max(),
              min(leftBottom, rightBottom) > max(leftTop, rightTop)
        else { return nil }
        return gutter
    }

    enum Side { case left, across, right }

    /// Which side of a gutter a line is on. It's across only where it reaches well into
    /// both sides: on a tilted page a column's lines lean, and the bottom of the left
    /// column may end a little past where the top of the right one starts.
    static func side(of line: Line, gutter: Double) -> Side {
        let lean = 0.02
        if line.left < gutter - lean, line.right > gutter + lean { return .across }
        return (line.left + line.right) / 2 < gutter ? .left : .right
    }

    /// Lines top to bottom, those on one row left to right.
    static func rows(_ lines: [Line]) -> [Line] {
        let sorted = lines.sorted { $0.top < $1.top }
        var result: [Line] = []
        var row: [Line] = []
        for line in sorted {
            if let first = row.first, line.top - first.top > min(first.height, line.height) / 2 {
                result += row.sorted { $0.left < $1.left }
                row = []
            }
            row.append(line)
        }
        return result + row.sorted { $0.left < $1.left }
    }

    public struct Reading: Sendable, Equatable {
        public var price: ShownPrice?
        public var deal: ProductFields.Deal?
    }

    /// The price as the page's picture shows it: the amount in the largest type near the
    /// top, as `laterwisePrice()` picks one from a page's layout, with its rules: not a
    /// discount or a coupon, not a promotion's, not zero; one labelled as after a
    /// subsidy or for members counts for less. Picked out: worth a "Correct?".
    public static func reading(of lines: [Line]) -> Reading {
        let discount = #/券|减|返|省|红包|满|补贴|(?i:\boff\b|\bsave\b|coupon)/#
        let promotion = #/福利包|抽奖|(?i:抽plus)|年卡|赠品/#
        let conditional = #/补贴后|补贴价|国补|券后|到手价|换新价|会员价|新人价|首单|预估|(?i:plus价|member price|with coupon)/#
        let words = lines.map(\.text).joined(separator: "\n")
        var best: (price: ShownPrice, score: Double)?
        for line in lines {
            let text = line.text
            guard text.count <= 40, !text.contains(where: { "?？\u{FFFD}".contains($0) }),
                  text.firstMatch(of: promotion) == nil, text.firstMatch(of: discount) == nil,
                  let (price, currency) = PriceText.find(in: text)
            else { continue }
            var score = line.height * (1 - min(max(line.top, 0), 0.8) / 1.6)
            if text.firstMatch(of: conditional) != nil { score *= 0.5 }
            if best.map({ score > $0.score }) ?? true {
                best = (ShownPrice(price: price, currency: Self.currency(currency, words: words), origin: .shown), score)
            }
        }
        return Reading(price: best?.price, deal: PriceText.deal(in: words, below: best?.price.price))
    }

    /// "¥" is yuan or yen, and a price on its own line doesn't say which: the page's
    /// words do. Chinese without Japanese kana is a Chinese shop's page.
    static func currency(_ found: String?, words: String) -> String? {
        // "￥" read as yuan on a screen in Japanese (Amazon's app in Japan): yen, unless it
        // says yuan.
        let upper = words.uppercased()
        if found == "CNY", ReceiptParser.isJapanese(words), !words.contains("元"), !words.contains("人民币"),
           !upper.contains("CNY"), !upper.contains("RMB") {
            return "JPY"
        }
        guard found == nil || found == "JPY" else { return found }
        let scalars = words.unicodeScalars
        let kana = scalars.contains { (0x3040...0x30FF).contains($0.value) }
        let han = scalars.contains { (0x4E00...0x9FFF).contains($0.value) }
        if han, !kana { return "CNY" }
        return found ?? ReceiptParser.currencyCode(in: words)
    }
}

#if canImport(Vision)
import Vision

extension PagePictureReader {
    /// Reads a picture of a page (PNG or JPEG data) on this device.
    public static func read(picture data: Data) async -> Reading? {
        let lines = await lines(picture: data)
        return lines.isEmpty ? nil : reading(of: lines)
    }

    /// A picture's lines of text, each with its size and where it is, read as well as
    /// this device can: top to bottom (a price tag's), or, for a book's page, in reading
    /// order (column by column on a page of two, or an open book's spread).
    public static func lines(picture data: Data, inColumns: Bool = false) async -> [Line] {
        let observations = await VisionImageAnalyzer.pageText(data)
        let lines = observations.compactMap { observation -> Line? in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            // Vision measures from the bottom: the top is one less the box's far edge.
            let box = observation.boundingBox.cgRect
            return Line(
                text: candidate.string, height: Double(box.height), top: Double(1 - box.maxY), left: Double(box.minX),
                right: Double(box.maxX), confidence: Double(candidate.confidence)
            )
        }
        return inColumns ? readingOrder(lines) : lines.sorted { $0.top < $1.top }
    }

    /// The price in a picture of a shop's price element: its parts may be set apart
    /// ("¥ 1820 .50", a small currency sign and cents), so they're read together.
    public static func readPrice(picture data: Data) async -> ShownPrice? {
        price(inElementText: await recognizedLines(picture: data))
    }

    /// The lines of text in a picture, as recognized on this device.
    public static func recognizedLines(picture data: Data) async -> [String] {
        guard let observations = try? await VisionImageAnalyzer.recognizedText({ try await $0.perform(on: data) }) else { return [] }
        return observations.compactMap { $0.topCandidates(1).first?.string }
    }
}
#endif

extension PagePictureReader {
    /// The digits in a picture of one part of a price (its yuan, or its decimals): nil when
    /// anything but digits, a currency sign or a decimal point was read there.
    public static func digits(inLines lines: [String]) -> String? {
        let text = lines.joined().filter { !$0.isWhitespace }
        let digits = text.filter(\.isASCII).filter(\.isNumber)
        guard !digits.isEmpty, text.allSatisfy({ $0.isNumber || "¥￥.·,".contains($0) }) else { return nil }
        return digits
    }

    /// A price from its yuan and its decimals, read apart: "1057" and "65" are ¥1057.65.
    public static func price(yuan: String, decimals: String) -> ShownPrice? {
        guard (1...7).contains(yuan.count), (1...2).contains(decimals.count), yuan.allSatisfy(\.isNumber),
              decimals.allSatisfy(\.isNumber), let price = Double(yuan + "." + decimals), price > 0
        else { return nil }
        return ShownPrice(price: price, currency: "CNY", origin: .shown)
    }

    /// The price in a price element's recognized lines: the first line with one ("¥1110
    /// 日常价"), and not the next line's digits ("$31.9 | 1마격" is 31.9), unless the
    /// next line is its cents ("¥ 1820 | .50"); else the lines read together without
    /// spaces ("¥ | 1820 | .50"). A "¥" there is yuan: it's read on Chinese shops'
    /// pages (JD's). The sign is small and sometimes read as something else: a line
    /// that's only such a sign and an amount ("·28239") is the price when it comes before
    /// any other (JD's Mac panel: "·28239 | 国补领后价 | ¥29739", the full price small
    /// after it); failing all else, a line that's an amount with cents ("6989.00").
    /// `yuan`: a Chinese shop's page, where a point is always the decimal one: more than
    /// two digits after it are something beside the price read with it ("1057.651" is
    /// 1057.65, not 1,057,651).
    public static func price(inElementText lines: [String], yuan: Bool = false) -> ShownPrice? {
        // Not a coupon's or a promotion's amount ("立减40元"), as everywhere prices are read.
        let skipped = #/券|减|返|红包|满|福利包|抽奖|年卡|赠品/#
        var lines = lines.filter { $0.firstMatch(of: skipped) == nil }.map { $0.filter { !$0.isWhitespace } }
        if yuan {
            lines = lines.map { line in
                line.replacing(#/(\d)\.(\d{2})\d+/#) { match in "\(match.output.1).\(match.output.2)" }
            }
        }
        let joined = lines.joined()
        guard !joined.isEmpty, !joined.contains(where: { "?？\u{FFFD}".contains($0) }) else { return nil }
        let signed = #/^[^\w.,+\-]{1,2}(\d[\d,]*(?:\.\d{1,2})?)$/#
        for (index, line) in lines.enumerated() {
            if let (price, currency) = PriceText.find(in: line) {
                if lines.indices.contains(index + 1), lines[index + 1].hasPrefix(".") { break }
                return ShownPrice(price: price, currency: currency == nil || currency == "JPY" ? "CNY" : currency, origin: .shown)
            }
            if let match = line.wholeMatch(of: signed), let price = PriceText.amount(String(match.output.1)) {
                return ShownPrice(price: price, currency: "CNY", origin: .shown)
            }
        }
        if let (price, currency) = PriceText.find(in: joined) {
            return ShownPrice(price: price, currency: currency == nil || currency == "JPY" ? "CNY" : currency, origin: .shown)
        }
        let cents = #/^\d[\d,]*\.\d{2}$/#
        for line in lines where line.wholeMatch(of: cents) != nil {
            if let price = PriceText.amount(line) { return ShownPrice(price: price, currency: "CNY", origin: .shown) }
        }
        return nil
    }
}
