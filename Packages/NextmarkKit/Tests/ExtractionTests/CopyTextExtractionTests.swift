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
import Testing
@testable import Extraction

/// A reading copy's text, as search keeps it (1.1.1).
struct CopyTextExtractionTests {
    static let copy = """
        <!DOCTYPE html>
        <html lang="en">
        <head><title>Kyoto in the rain</title><style>body{color:red}</style></head>
        <body>
        <article class="lw-article">
        <header class="lw-header">
        <p class="lw-site">Example Travel</p>
        <h1 class="lw-title">Kyoto in the rain</h1>
        <p class="lw-byline">Jo Doe · May 1</p>
        </header>
        <div class="lw-body">
        <p>The first temple opens at &amp; before six.</p>
        <figure><img src="images/1.jpg" alt=""><figcaption>Moss garden at Saihō-ji</figcaption></figure>
        <ul><li>Umbrella</li><li>Tabi socks</li></ul>
        <p>Energy is <math><semantics><mi>E</mi><annotation encoding="application/x-tex">E=mc^2</annotation></semantics></math> here.</p>
        <article><p>A quoted note inside.</p></article>
        <p>The last line mentions yuzu sorbet.</p>
        <script>var tracking = 1;</script>
        </div>
        </article>
        </body>
        </html>
        """

    @Test func theCopysBodyIsKeptWhole() throws {
        let text = try #require(ReadableText.copyText(fromReaderHTML: Self.copy))
        #expect(text.contains("The first temple opens at & before six."))
        #expect(text.contains("Moss garden at Saihō-ji"))  // a figure's caption
        #expect(text.contains("Umbrella"))
        #expect(text.contains("A quoted note inside."))
        #expect(text.contains("yuzu sorbet"))  // past an article inside the article
    }

    @Test func itsTitleStyleScriptAndFormulaSourceAreLeftOut() throws {
        let text = try #require(ReadableText.copyText(fromReaderHTML: Self.copy))
        #expect(!text.contains("Kyoto in the rain"))
        #expect(!text.contains("Jo Doe"))
        #expect(!text.contains("color:red"))
        #expect(!text.contains("tracking"))
        #expect(!text.contains("mc^2"))
        #expect(text.contains("Energy is E here."))
    }

    @Test func itIsCutAtItsLimitBetweenWords() throws {
        let html = "<div class=\"lw-body\"><p>" + String(repeating: "word ", count: 100) + "</p></div></article>"
        let text = try #require(ReadableText.copyText(fromReaderHTML: html, maxCharacters: 52))
        #expect(text.count <= 52)
        #expect(text.hasSuffix("word"))
    }

    @Test func aPageWithoutTheCopysShapeIsReadByItsBody() throws {
        let text = try #require(ReadableText.copyText(fromReaderHTML: "<html><body><p>Plain page words</p></body></html>"))
        #expect(text == "Plain page words")
        #expect(ReadableText.copyText(fromReaderHTML: "<html><body></body></html>") == nil)
    }
}
