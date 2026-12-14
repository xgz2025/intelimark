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
import Capture

/// One highlight on a saved page (Docs/highlights.md). A page's highlights are kept
/// together on its item; the one it was saved with has the item's own ID, each one
/// added later the ID of the capture that brought it.
public struct HighlightRecord: Codable, Sendable, Identifiable, Hashable, FetchableRecord, PersistableRecord {
    public static let databaseTableName = "highlight"

    public var id: String
    public var itemID: String
    /// `.web(textFragmentURL:quote:)`: where it is on the page.
    public var anchor: SelectionAnchor?
    /// The words, for search.
    public var quote: String
    /// The words as they're shown, copied and exported: a formula saved a symbol per line
    /// put back on its line (`HighlightText`).
    public var shownQuote: String { HighlightText.readable(quote) }
    /// Nil for the default colour (Pro chooses others).
    public var color: String?
    public var note: String?
    public var createdAt: Date

    public init(
        id: String, itemID: String, anchor: SelectionAnchor?, quote: String,
        color: String? = nil, note: String? = nil, createdAt: Date
    ) {
        self.id = id
        self.itemID = itemID
        self.anchor = anchor
        self.quote = quote
        self.color = color
        self.note = note
        self.createdAt = createdAt
    }

    /// The highlight a capture brings: its words on its page, or nil for one that has none.
    public init?(envelope: CaptureEnvelope, itemID: String) {
        guard let quote = envelope.selection, let url = envelope.url, url.scheme == "https" || url.scheme == "http" else {
            return nil
        }
        self.init(
            id: envelope.id.rawValue, itemID: itemID,
            anchor: .web(textFragmentURL: TextFragment.url(for: url, quote: quote) ?? TextFragment.withoutDirective(url), quote: quote),
            quote: quote.exact, color: Self.storedColor(envelope.highlightColor), note: envelope.userNote,
            createdAt: envelope.capturedAt
        )
    }

    /// A colour as it's kept: nil for the default, yellow.
    static func storedColor(_ color: String?) -> String? {
        color == SavedHighlights.colors.first ? nil : color
    }

    /// As the Safari extension draws it on its page.
    public var pageHighlight: PageHighlight? {
        guard let quote = textQuote else { return nil }
        return PageHighlight(id: id, exact: quote.exact, prefix: quote.prefix, suffix: quote.suffix, color: color)
    }

    /// The highlight's words with their context, to open the page at them.
    public var textQuote: TextQuote? {
        if case .web(_, let quote) = anchor { return quote }
        return nil
    }

    /// The page it's on, without the text fragment.
    public var pageURL: URL? {
        guard case .web(let url, _) = anchor, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        parts.fragment = nil
        return parts.url
    }

    /// The same words, whatever spaces and line breaks were around them.
    /// The same passage, as a selection made again takes it: the same letters, whatever
    /// the spaces and line breaks, or one within the other but for a few at its ends (a
    /// word, or punctuation, more or less).
    func hasSameWords(as words: String) -> Bool {
        func letters(_ text: String) -> String { text.filter { !$0.isWhitespace }.lowercased() }
        let (saved, new) = (letters(quote), letters(words))
        if saved == new { return true }
        let (shorter, longer) = saved.count < new.count ? (saved, new) : (new, saved)
        guard shorter.count >= 12, longer.contains(shorter) else { return false }
        return shorter.count * 10 >= longer.count * 9
    }
}

extension HighlightRecord {
    /// How many highlights Free keeps together on one page; any number with Pro.
    public static let freeLimitPerPage = SavedHighlights.freeLimitPerPage

    /// The page opened at this highlight, the item's others marked too: this one first
    /// (Safari scrolls to it), then the rest in the order they were saved.
    public func pageLink(with others: [HighlightRecord]) -> URL? {
        guard let page = pageURL, let quote = textQuote else { return nil }
        // All on the same page (by its link key), whatever its address's small differences.
        let rest = others.filter { $0.id != id }.compactMap(\.textQuote)
        return TextFragment.url(for: page, quotes: [quote] + rest)
    }

    /// A page's highlights as Markdown, to paste into notes: its title and link, then each
    /// highlight quoted, with its note under it.
    public static func markdown(title: String, link: String?, highlights: [HighlightRecord]) -> String {
        var parts = ["## " + title]
        if let link { parts.append(link) }
        for highlight in highlights {
            var block = highlight.shownQuote.split(whereSeparator: \.isNewline).map { "> " + $0 }.joined(separator: "\n")
            if let note = highlight.note { block += "\n\n" + note }
            parts.append(block)
        }
        return parts.joined(separator: "\n\n") + "\n"
    }

    /// The page with all of an item's highlights marked, at the first saved.
    public static func pageLink(for highlights: [HighlightRecord]) -> URL? {
        highlights.first?.pageLink(with: highlights)
    }
}

/// A highlight's colour (Pro). Nil, the default, is yellow.
public enum HighlightColor: String, CaseIterable, Sendable {
    case yellow, green, blue, pink, purple
}

/// How many highlights an item has and the latest one's words, for its row in Later.
public struct HighlightSummary: Sendable, Equatable {
    public var count: Int
    public var latest: String
}
