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

/// The title to show for a page: the headline it shows its readers, where its `<title>`
/// says something else. A site may title a page for search engines (a Medium story's
/// "SEO title": "2011 Mac mini Home Cloud & Offline AI Server (₹770/Yr) | Medium" over
/// "I Turned a 15-Year-Old Mac mini Into an 11W Private Cloud…"); people know it by the
/// headline. The headline is taken only where it names the same story (several words in
/// common), and isn't the site's name; a title that holds it already ("Headline | Site")
/// stays as it is.
public enum PageHeadline {
    public static func title(pageTitle: String?, headline: String?, siteName: String? = nil) -> String? {
        let page = clean(pageTitle)
        guard let shown = clean(headline), shown.count >= 4, shown.count <= 300 else { return page }
        guard let page else { return shown }
        let folded = fold(shown)
        if fold(page).contains(folded) { return page }
        if let siteName = clean(siteName), fold(siteName) == folded { return page }
        // The site's own part of the title ("… | Medium"): its name, not a headline.
        if segments(of: page).dropFirst().contains(where: { fold($0) == folded }) { return page }
        return words(of: shown).intersection(words(of: page)).count >= 2 ? shown : page
    }

    /// The headline a page script read beside a capture's page (`laterwise:headline`).
    public static let metaKey = "laterwise:headline"

    /// The title for a page captured with its tags (`meta`): a product's stays as the shop
    /// gives it (its name is read from the shop's own data); a story's is its headline.
    public static func title(pageTitle: String?, meta: [String: String]?) -> String? {
        guard let meta, !isProduct(meta) else { return clean(pageTitle) }
        return title(pageTitle: pageTitle, headline: meta[metaKey], siteName: meta["og:site_name"])
    }

    /// A shop's page, by its tags: a price, or a product's type.
    static func isProduct(_ meta: [String: String]) -> Bool {
        let priced = ["laterwise:price", "product:price:amount", "og:price:amount", "itemprop:price", "laterwise:name"]
        return priced.contains { meta[$0] != nil } || meta["og:type"]?.lowercased().contains("product") == true
    }

    static func clean(_ text: String?) -> String? {
        guard let text = text?.split(whereSeparator: \.isWhitespace).joined(separator: " "), !text.isEmpty else { return nil }
        return text
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    /// The parts a title's separators set apart: its headline, its site.
    static func segments(of title: String) -> [String] {
        var parts = [title]
        for separator in [" | ", " - ", " – ", " — ", " · "] {
            parts = parts.flatMap { $0.components(separatedBy: separator) }
        }
        return parts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// Words of three letters or more; in Chinese or Japanese, each pair of characters.
    static func words(of text: String) -> Set<String> {
        var found = Set<String>()
        for token in fold(text).split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            let characters = Array(token)
            if characters.contains(where: { $0.unicodeScalars.first.map(isIdeograph) == true }) {
                for index in characters.indices.dropLast() { found.insert(String(characters[index...index + 1])) }
            } else if characters.count >= 3 {
                found.insert(String(token))
            }
        }
        return found
    }

    private static func isIdeograph(_ scalar: Unicode.Scalar) -> Bool {
        (0x3040...0x30FF).contains(scalar.value) || (0x3400...0x9FFF).contains(scalar.value) || (0xAC00...0xD7AF).contains(scalar.value)
    }
}
