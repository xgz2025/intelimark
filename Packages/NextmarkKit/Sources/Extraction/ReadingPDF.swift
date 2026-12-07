//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//
#if canImport(PDFKit) && (canImport(UIKit) || canImport(AppKit))
import Foundation
import CoreGraphics
import CoreText
import NaturalLanguage
import PDFKit
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// A book scan's text as a PDF to read (§3.2): real text set in a reading typeface, not
/// pictures of the pages. A5, with the book's title, author and pages at the head of
/// the first page, the person's note in a box, headings set larger, a small grey
/// "p. 43" in the outer margin where the book's page 43 begins (and a bookmark to it),
/// the book's title at the head of each later page, "2 / 5" at each foot, and the
/// person's highlights marked in the text and listed at the end. Core Text embeds only
/// the glyphs it uses.
public enum ReadingPDF {
    /// A5 portrait, in points.
    static let pageSize = CGSize(width: 419.53, height: 595.28)
    /// 18 mm at the sides, 20 mm at the top and bottom.
    static let sideMargin: CGFloat = 51.02
    static let endMargin: CGFloat = 56.69

    public static func render(_ document: ReadingDocument) -> Data? {
        let fonts = Fonts(language: language(of: document))
        let content = CGRect(x: sideMargin, y: endMargin, width: pageSize.width - sideMargin * 2, height: pageSize.height - endMargin * 2)
        let body = Body(document, fonts: fonts)

        // The first page's head: the book, its author, the pages; a rule; the note.
        let head = titleBlock(document, fonts: fonts)
        let headHeight = height(of: head, width: content.width)
        let ruleY = content.maxY - headHeight - 8
        var bodyTop = ruleY - 14
        var noteBox: CGRect?
        var note: NSAttributedString?
        if let text = document.note?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            let attributed = NSAttributedString(string: text, attributes: fonts.attributes(fonts.note, color: Fonts.ink, lineHeight: 1.3))
            let noteHeight = min(height(of: attributed, width: content.width - 20), content.height / 3)
            noteBox = CGRect(x: content.minX, y: bodyTop - noteHeight - 16, width: content.width, height: noteHeight + 16)
            note = attributed
            bodyTop = (noteBox?.minY ?? bodyTop) - 16
        }
        let firstRect = CGRect(x: content.minX, y: content.minY, width: content.width, height: max(bodyTop - content.minY, 40))

        // The body, page by page.
        let setter = CTFramesetterCreateWithAttributedString(body.string as CFAttributedString)
        var frames: [(frame: CTFrame, rect: CGRect)] = []
        var location = 0
        repeat {
            let rect = frames.isEmpty ? firstRect : content
            let frame = CTFramesetterCreateFrame(setter, CFRange(location: location, length: 0), CGPath(rect: rect, transform: nil), nil)
            frames.append((frame, rect))
            let visible = CTFrameGetVisibleStringRange(frame)
            guard visible.length > 0 else { break }
            location += visible.length
        } while location < body.string.length && frames.count < 1000

        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData) else { return nil }
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        var info: [String: Any] = [
            kCGPDFContextTitle as String: document.title, kCGPDFContextSubject as String: document.subject,
            kCGPDFContextCreator as String: "Laterwise",
        ]
        if let author = document.author { info[kCGPDFContextAuthor as String] = author }
        if !document.keywords.isEmpty { info[kCGPDFContextKeywords as String] = document.keywords.joined(separator: ", ") }
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, info as CFDictionary) else { return nil }

        var bookmarks: [(label: String, page: Int, y: CGFloat)] = []
        var marked = Set<Int>()
        for (index, page) in frames.enumerated() {
            context.beginPDFPage(nil)
            context.textMatrix = .identity
            if index == 0 {
                draw(head, in: CGRect(x: content.minX, y: content.maxY - headHeight, width: content.width, height: headHeight), context: context)
                context.setFillColor(CGColor(gray: 0.75, alpha: 1))
                context.fill(CGRect(x: content.minX, y: ruleY, width: content.width, height: 0.5))
                if let noteBox, let note {
                    context.setFillColor(CGColor(gray: 0.95, alpha: 1))
                    context.addPath(CGPath(roundedRect: noteBox, cornerWidth: 4, cornerHeight: 4, transform: nil))
                    context.fillPath()
                    draw(note, in: noteBox.insetBy(dx: 10, dy: 8), context: context)
                }
            } else {
                let runningHead = NSAttributedString(string: document.book, attributes: fonts.attributes(fonts.small, color: Fonts.grey, alignment: .center))
                draw(runningHead, in: CGRect(x: content.minX, y: pageSize.height - endMargin + 12, width: content.width, height: 24), context: context)
            }
            // Highlights under their words, then the words, then the pages' marks beside them.
            let lines = CTFrameGetLines(page.frame) as? [CTLine] ?? []
            var origins = [CGPoint](repeating: .zero, count: lines.count)
            CTFrameGetLineOrigins(page.frame, CFRange(location: 0, length: 0), &origins)
            context.setFillColor(CGColor(red: 1, green: 0.86, blue: 0.3, alpha: 0.45))
            for (line, origin) in zip(lines, origins) {
                for rect in highlightRects(in: line, origin: origin, frame: page.rect, ranges: body.highlights) { context.fill(rect) }
            }
            CTFrameDraw(page.frame, context)
            for (line, origin) in zip(lines, origins) {
                let range = CTLineGetStringRange(line)
                for (markIndex, mark) in body.marks.enumerated()
                where mark.location >= range.location && mark.location < range.location + range.length && !marked.contains(markIndex) {
                    marked.insert(markIndex)
                    let label = NSAttributedString(string: mark.label, attributes: fonts.attributes(fonts.marker, color: Fonts.grey))
                    let labelLine = CTLineCreateWithAttributedString(label as CFAttributedString)
                    let width = CTLineGetTypographicBounds(labelLine, nil, nil, nil)
                    // The outer margin: the right on odd pages, the left on even ones.
                    let x = index % 2 == 0 ? content.maxX + 8 : content.minX - 8 - width
                    let baseline = page.rect.minY + origin.y
                    context.textPosition = CGPoint(x: x, y: baseline)
                    CTLineDraw(labelLine, context)
                    bookmarks.append((mark.label, index, baseline + 12))
                }
            }
            let folio = NSAttributedString(string: "\(index + 1) / \(frames.count)", attributes: fonts.attributes(fonts.small, color: Fonts.grey, alignment: .center))
            // Boxes a line's full height and more: Core Text sets nothing in a box too short for it.
            draw(folio, in: CGRect(x: content.minX, y: endMargin - 44, width: content.width, height: 24), context: context)
            context.endPDFPage()
        }
        context.closePDF()
        return withBookmarks(data as Data, bookmarks: bookmarks, document: document)
    }

    // MARK: Body

    /// The body's text with its styles, where each of the book's pages begins in it, and
    /// where the highlights are, as Core Text counts (UTF-16).
    struct Body {
        var string: NSAttributedString
        var marks: [(location: Int, label: String)] = []
        var highlights: [NSRange] = []

        init(_ document: ReadingDocument, fonts: Fonts) {
            let text = NSMutableAttributedString()
            var marks: [(location: Int, label: String)] = []
            var starts: [Int] = []
            for (index, paragraph) in document.text.paragraphs.enumerated() {
                if index > 0 { text.append(NSAttributedString(string: "\n", attributes: fonts.attributes(fonts.body, color: Fonts.ink))) }
                let start = text.length
                starts.append(start)
                let attributes = paragraph.isHeading
                    ? fonts.attributes(fonts.heading, color: Fonts.ink, lineHeight: 1.2, before: 10, after: 4)
                    : fonts.attributes(fonts.body, color: Fonts.ink, lineHeight: 1.45, after: 6)
                text.append(NSAttributedString(string: paragraph.text, attributes: attributes))
                for pageStart in paragraph.pageStarts {
                    guard let label = document.pageLabels[pageStart.page] else { continue }
                    let offset = paragraph.text.index(paragraph.text.startIndex, offsetBy: min(pageStart.offset, paragraph.text.count))
                    marks.append((start + paragraph.text[..<offset].utf16.count, label))
                }
            }
            // The highlights, marked where their words are; then listed, with their pages.
            var highlights: [NSRange] = []
            for quote in document.highlights {
                guard let place = document.place(of: quote) else { continue }
                let paragraph = document.text.paragraphs[place.paragraph].text
                let from = paragraph.index(paragraph.startIndex, offsetBy: place.offset)
                let length = ReadingDocument.collapsed(quote).utf16.count
                let location = starts[place.paragraph] + paragraph[..<from].utf16.count
                highlights.append(NSRange(location: location, length: min(length, text.length - location)))
            }
            if !document.highlights.isEmpty {
                text.append(NSAttributedString(string: "\n" + document.highlightsTitle, attributes: fonts.attributes(
                    fonts.heading, color: Fonts.ink, lineHeight: 1.2, before: 18, after: 6
                )))
                for quote in document.highlights {
                    text.append(NSAttributedString(string: "\n“\(ReadingDocument.collapsed(quote))”", attributes: fonts.attributes(
                        fonts.body, color: Fonts.ink, lineHeight: 1.45, after: 2
                    )))
                    if let label = document.pageLabel(ofQuote: quote) {
                        text.append(NSAttributedString(string: "  " + label, attributes: fonts.attributes(fonts.marker, color: Fonts.grey)))
                    }
                }
            }
            string = text
            self.marks = marks
            self.highlights = highlights
        }
    }

    /// The boxes a line's highlighted words take, to fill under them.
    static func highlightRects(in line: CTLine, origin: CGPoint, frame: CGRect, ranges: [NSRange]) -> [CGRect] {
        let range = CTLineGetStringRange(line)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        CTLineGetTypographicBounds(line, &ascent, &descent, nil)
        return ranges.compactMap { highlight in
            let start = max(highlight.location, range.location)
            let end = min(highlight.location + highlight.length, range.location + range.length)
            guard end > start else { return nil }
            let x1 = CTLineGetOffsetForStringIndex(line, start, nil)
            let x2 = CTLineGetOffsetForStringIndex(line, end, nil)
            return CGRect(x: frame.minX + origin.x + x1, y: frame.minY + origin.y - descent, width: x2 - x1, height: ascent + descent)
        }
    }

    // MARK: Head

    static func titleBlock(_ document: ReadingDocument, fonts: Fonts) -> NSAttributedString {
        let head = NSMutableAttributedString(string: document.book, attributes: fonts.attributes(fonts.title, color: Fonts.ink, lineHeight: 1.1, after: 4))
        if let author = document.author, !author.isEmpty {
            head.append(NSAttributedString(string: "\n" + author, attributes: fonts.attributes(fonts.author, color: Fonts.ink, after: 4)))
        }
        head.append(NSAttributedString(string: "\n" + document.subtitle, attributes: fonts.attributes(fonts.small, color: Fonts.grey)))
        return head
    }

    static func height(of text: NSAttributedString, width: CGFloat) -> CGFloat {
        let setter = CTFramesetterCreateWithAttributedString(text as CFAttributedString)
        let size = CTFramesetterSuggestFrameSizeWithConstraints(setter, CFRange(location: 0, length: 0), nil, CGSize(width: width, height: .greatestFiniteMagnitude), nil)
        return ceil(size.height) + 2
    }

    static func draw(_ text: NSAttributedString, in rect: CGRect, context: CGContext) {
        let setter = CTFramesetterCreateWithAttributedString(text as CFAttributedString)
        let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), CGPath(rect: rect, transform: nil), nil)
        CTFrameDraw(frame, context)
    }

    // MARK: Bookmarks

    /// One bookmark per book page, for a PDF reader's sidebar; and the document's
    /// details again, as PDFKit writes them.
    static func withBookmarks(_ data: Data, bookmarks: [(label: String, page: Int, y: CGFloat)], document: ReadingDocument) -> Data {
        guard !bookmarks.isEmpty, let pdf = PDFDocument(data: data) else { return data }
        let root = PDFOutline()
        for bookmark in bookmarks {
            guard let page = pdf.page(at: bookmark.page) else { continue }
            let item = PDFOutline()
            item.label = bookmark.label
            item.destination = PDFDestination(page: page, at: CGPoint(x: 0, y: bookmark.y))
            root.insertChild(item, at: root.numberOfChildren)
        }
        pdf.outlineRoot = root
        var attributes: [PDFDocumentAttribute: Any] = [
            .titleAttribute: document.title, .subjectAttribute: document.subject, .creatorAttribute: "Laterwise",
        ]
        if let author = document.author { attributes[.authorAttribute] = author }
        if !document.keywords.isEmpty { attributes[.keywordsAttribute] = document.keywords }
        pdf.documentAttributes = Dictionary(uniqueKeysWithValues: attributes.map { (AnyHashable($0.key), $0.value) })
        return pdf.dataRepresentation() ?? data
    }

    // MARK: Type

    /// The text's main language: its typefaces follow it.
    static func language(of document: ReadingDocument) -> String? {
        NLLanguageRecognizer.dominantLanguage(for: String(document.text.text.prefix(2000)))?.rawValue
    }

    /// New York for Latin text; for Chinese and Japanese, a Song or Mincho face, each
    /// language's first. Sizes per §3.2.
    struct Fonts {
        static var ink: CGColor { CGColor(gray: 0.1, alpha: 1) }
        static var grey: CGColor { CGColor(gray: 0.5, alpha: 1) }

        let body: CTFont
        let heading: CTFont
        let title: CTFont
        let author: CTFont
        let small: CTFont
        let note: CTFont
        let marker: CTFont
        let language: String?

        init(language: String?) {
            self.language = language
            let cascade: [String] = switch language {
            case "zh-Hant": ["STSongti-TC-Regular", "STSongti-SC-Regular", "HiraMinProN-W3"]
            case "ja": ["HiraMinProN-W3", "STSongti-SC-Regular", "STSongti-TC-Regular"]
            default: ["STSongti-SC-Regular", "STSongti-TC-Regular", "HiraMinProN-W3"]
            }
            body = Self.serif(11.5, cascade: cascade)
            heading = Self.serif(14, weight: .semibold, cascade: cascade)
            title = Self.serif(22, weight: .semibold, cascade: cascade)
            author = Self.serif(13, cascade: cascade)
            small = Self.serif(10, cascade: cascade)
            note = Self.serif(10.5, cascade: cascade)
            marker = Self.serif(7.5, cascade: cascade)
        }

        #if canImport(UIKit)
        typealias PlatformFont = UIFont
        #else
        typealias PlatformFont = NSFont
        #endif

        static func serif(_ size: CGFloat, weight: PlatformFont.Weight = .regular, cascade: [String]) -> CTFont {
            let system = PlatformFont.systemFont(ofSize: size, weight: weight)
            #if canImport(UIKit)
            let serif = system.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: size) } ?? system
            #else
            let serif = system.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size) } ?? system
            #endif
            let base = unsafeBitCast(serif, to: CTFont.self)
            let fallbacks = cascade.map { CTFontDescriptorCreateWithNameAndSize($0 as CFString, size) }
            let descriptor = CTFontDescriptorCreateCopyWithAttributes(
                CTFontCopyFontDescriptor(base), [kCTFontCascadeListAttribute as String: fallbacks] as CFDictionary
            )
            return CTFontCreateWithFontDescriptor(descriptor, size, nil)
        }

        func attributes(
            _ font: CTFont, color: CGColor, lineHeight: CGFloat = 1.2, before: CGFloat = 0, after: CGFloat = 0,
            alignment: CTTextAlignment = .natural
        ) -> [NSAttributedString.Key: Any] {
            var multiple = lineHeight
            var spaceBefore = before
            var spaceAfter = after
            var align = alignment
            let style = withUnsafeBytes(of: &multiple) { multipleBytes in
                withUnsafeBytes(of: &spaceBefore) { beforeBytes in
                    withUnsafeBytes(of: &spaceAfter) { afterBytes in
                        withUnsafeBytes(of: &align) { alignBytes in
                            let settings = [
                                CTParagraphStyleSetting(spec: .lineHeightMultiple, valueSize: MemoryLayout<CGFloat>.size, value: multipleBytes.baseAddress!),
                                CTParagraphStyleSetting(spec: .paragraphSpacingBefore, valueSize: MemoryLayout<CGFloat>.size, value: beforeBytes.baseAddress!),
                                CTParagraphStyleSetting(spec: .paragraphSpacing, valueSize: MemoryLayout<CGFloat>.size, value: afterBytes.baseAddress!),
                                CTParagraphStyleSetting(spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: alignBytes.baseAddress!),
                            ]
                            return CTParagraphStyleCreate(settings, settings.count)
                        }
                    }
                }
            }
            var attributes: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
                NSAttributedString.Key(kCTParagraphStyleAttributeName as String): style,
            ]
            if let language { attributes[NSAttributedString.Key(kCTLanguageAttributeName as String)] = language }
            return attributes
        }
    }
}
#endif
