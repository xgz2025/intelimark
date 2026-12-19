//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Extraction

/// The reading copy's clean-up (Docs/release_1.1.0.md §5.13, O1).
struct ReaderHTMLTests {
    static let paragraphs = [
        "The river had been rising for three days when the town finally decided to move the library, one shelf at a time, up the hill to the old school.",
        "Volunteers came from the farms, from the factory, and from the next valley, carrying boxes of books through the rain, and nobody complained.",
        "By the fourth evening, every book was dry, stacked in classrooms, and the children had started reading them aloud to pass the time.",
        "When the water went down, the town found that it did not want the library back by the river at all; it wanted it where it was.",
        "So the school became the library, and the classrooms kept their names: the history room, the science room, the room with the piano.",
        "Years later, people still say they are going up the hill to read, though the river has not risen like that since, and probably never will.",
    ]

    static let page = """
        <!DOCTYPE html>
        <html lang="en-GB"><head><title>Moving the Library | The Valley Times</title>
        <script>window.track = function () { document.write("<p>injected</p>") }</script>
        <style>.x { color: red }</style>
        </head>
        <body>
        <header class="site-header"><nav><a href="/">Home</a> <a href="/news">News</a></nav></header>
        <div class="cookie-banner">We use cookies. <button>Accept</button></div>
        <main>
        <article>
        <h1>Moving the Library</h1>
        <div class="share-tools"><a href="https://facebook.com/share">Share</a></div>
        <p>\(paragraphs[0]) <a href="/history" onclick="track()">Its history</a>.</p>
        <p style="color: red" class="lead" onmouseover="steal()">\(paragraphs[1])</p>
        <figure><img src="data:image/gif;base64,R0lGOD" data-src="/pictures/shelves.jpg" alt="Shelves &amp; boxes" width="800"><figcaption>The shelves, on the hill.</figcaption></figure>
        <iframe src="https://ads.example.com/frame"></iframe>
        <p>\(paragraphs[2])<img src="https://www.google-analytics.com/collect?v=1" width="1" height="1"></p>
        <form action="/subscribe"><input name="email"><p>Subscribe to our newsletter</p></form>
        <p>\(paragraphs[3]) <a href="javascript:alert(1)">Never</a></p>
        <p>\(paragraphs[4])</p>
        <p>\(paragraphs[5])</p>
        <div class="comments"><h3>Comments</h3><p>First! This was a great read, thank you for writing it all down.</p></div>
        </article>
        <aside class="related"><a href="/other">Another story</a></aside>
        </main>
        <footer>© The Valley Times</footer>
        </body></html>
        """

    static let base = URL(string: "https://valley.example.com/2026/library")!

    @Test func onlyTheArticleIsKept() throws {
        let article = try #require(ReaderHTML.article(fromHTML: Self.page, baseURL: Self.base))
        for paragraph in Self.paragraphs {
            #expect(article.text.contains(paragraph))
        }
        #expect(article.isReadable)
        #expect(article.heading == "Moving the Library")
        #expect(article.language == "en-GB")
        for gone in ["script", "<style", "iframe", "<form", "<input", "<button", "onclick", "onmouseover", "style=", "class="] {
            #expect(!article.html.contains(gone), "\(gone) left in the copy")
        }
        for gone in ["injected", "cookies", "Subscribe", "First!", "Another story", "Home", "Share", "©"] {
            #expect(!article.text.contains(gone), "\(gone) left in the copy")
        }
        // The title isn't said twice; links are absolute, and only to the web.
        #expect(!article.html.contains("<h1"))
        #expect(!article.html.contains("<h2>Moving the Library"))
        #expect(article.html.contains("<a href=\"https://valley.example.com/history\">Its history</a>"))
        #expect(!article.html.contains("javascript:"))
        #expect(article.text.contains("Never"))
    }

    @Test func picturesAreTheRealOnesNotTrackers() throws {
        let article = try #require(ReaderHTML.article(fromHTML: Self.page, baseURL: Self.base))
        // The lazy-loaded picture's real address; not the tracking pixel or the placeholder.
        #expect(article.images == [URL(string: "https://valley.example.com/pictures/shelves.jpg")!])
        #expect(article.html.contains("<img data-lw-image=\"0\" alt=\"Shelves &amp; boxes\">"))
        #expect(article.html.contains("<figcaption>The shelves, on the hill.</figcaption>"))
        #expect(!article.html.contains("google-analytics"))
    }

    /// An article with one figure written as `figure`, its words around it.
    static func article(with figure: String) -> String {
        "<html><body><article><h1>Figures</h1>" + paragraphs.prefix(3).map { "<p>\($0)</p>" }.joined()
            + figure + paragraphs.suffix(3).map { "<p>\($0)</p>" }.joined() + "</article></body></html>"
    }

    /// Figures a page hides from a plain reading: on its <picture>'s source, in a button that
    /// enlarges it, behind a placeholder with the real one in <noscript>, or a drawing (SVG).
    @Test func figuresThePageHidesAreFound() throws {
        func images(_ figure: String) throws -> [String] {
            try #require(ReaderHTML.article(fromHTML: Self.article(with: figure), baseURL: Self.base)).images.map(\.absoluteString)
        }
        // A <picture> whose <img> is a placeholder: the source's largest.
        #expect(try images("""
            <figure><picture><source media="(max-width: 600px)" srcset="/crop-400.webp 400w">\
            <source type="image/webp" srcset="/chart-640.webp 640w, /chart-1280.webp 1280w">\
            <img src="data:image/gif;base64,R0lGOD" alt="Chart"></picture></figure>
            """) == ["https://valley.example.com/chart-1280.webp"])
        // A figure you tap to enlarge: its picture, not the button's words or its icon.
        let zoom = try #require(ReaderHTML.article(fromHTML: Self.article(with: """
            <figure><button class="zoom-trigger" aria-label="Enlarge"><span>Enlarge</span>\
            <img src="/figure-1.png" alt="Figure 1" width="800" height="400"><img src="/expand.png" width="16" height="16"></button>\
            <figcaption>Figure 1: throughput.</figcaption></figure>
            """), baseURL: Self.base))
        #expect(zoom.images.map(\.absoluteString) == ["https://valley.example.com/figure-1.png"])
        #expect(!zoom.text.contains("Enlarge"))
        #expect(zoom.text.contains("Figure 1: throughput."))
        // A placeholder shown until a script swaps in the picture kept in <noscript>.
        #expect(try images("""
            <figure><span><img alt="Diagram" src="data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP" data-nimg="responsive">\
            <noscript><img alt="Diagram" srcset="/_next/image?url=%2Ffig.png&amp;w=640 640w, /_next/image?url=%2Ffig.png&amp;w=1080 1080w" \
            src="/_next/image?url=%2Ffig.png&amp;w=1080" loading="lazy"></noscript></span></figure>
            """) == ["https://valley.example.com/_next/image?url=%2Ffig.png&w=1080"])
        // A <noscript> beside a picture already shown adds nothing.
        #expect(try images("""
            <figure><img src="/shown.png" alt="Shown"><noscript><img src="/shown-again.png"></noscript></figure>
            """) == ["https://valley.example.com/shown.png"])
        // A drawing as a figure; not one the page shows as an icon.
        #expect(try images("""
            <figure><img src="/architecture.svg" alt="Architecture"><img src="/icons/link.svg" width="20" height="20"></figure>
            """) == ["https://valley.example.com/architecture.svg"])
        // A control's icon isn't a figure: a carousel's arrow, or sharing.
        #expect(try images("""
            <p>Before.<button class="next"><img src="/icons/arrow.png"></button>\
            <button class="share-button"><img src="/icons/post.png"></button></p><figure><img src="/real.png"></figure>
            """) == ["https://valley.example.com/real.png"])
        // A button with no picture is dropped, words and all.
        let control = try #require(ReaderHTML.article(fromHTML: Self.article(with: "<button>Load more</button>"), baseURL: Self.base))
        #expect(!control.text.contains("Load more"))
    }

    /// Figures as the Dec 15 pages hold them: arXiv's as `<object>`s, Apple Newsroom's in a
    /// frame named for sharing, and a chart the page drew, kept by Safari's page.
    @Test func figuresOfTheReportedPagesAreKept() throws {
        func images(_ figure: String) throws -> [String] {
            try #require(ReaderHTML.article(fromHTML: Self.article(with: figure), baseURL: Self.base)).images.map(\.absoluteString)
        }
        #expect(try images("""
            <figure id="S1.F1" class="ltx_figure"><object type="image/svg+xml" data="2612v1/fig1.svg" class="ltx_graphics" width="457" height="161"></object>\
            <figcaption>Figure 1: Overview.</figcaption></figure><object type="application/x-shockwave-flash" data="/game.swf"></object>
            """) == ["https://valley.example.com/2026/2612v1/fig1.svg"])
        #expect(try images("""
            <figure class="image component image-big"><div class="component-content"><div class="image-sharesheet">\
            <div class="image-asset"><picture class="picture"><source media="(max-width: 734px)" srcset="/a.small.jpg">\
            <img class="picture-image" src="/a.large.jpg" srcset="/a.large.jpg, /a.large_2x.jpg 2x" alt="Lab"></picture></div></div></div></figure>\
            <figure role="presentation" class="image-shareheet-gallery"><div class="image-sharesheet"><picture class="picture">\
            <img class="picture-image" src="/b.large.jpg" srcset="/b.large.jpg"></picture></div></figure>
            """) == ["https://valley.example.com/a.large_2x.jpg", "https://valley.example.com/b.large.jpg"])
        // A sharing bar in a figure still goes, its icons with it.
        #expect(try images("""
            <figure><img src="/c.png" width="800" height="400"><div class="share-tools"><a href="#"><img src="/icons/x.png"></a></div></figure>
            """) == ["https://valley.example.com/c.png"])
        // A chart the page drew; not a page's own placeholder in an address.
        let chart = "data:image/svg+xml;charset=utf-8,%3Csvg%20xmlns%3D%22http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%22%20width%3D%22600%22%20height%3D%22300%22%2F%3E"
        #expect(try images("""
            <figure><img data-laterwise-drawing src="\(chart)" width="600" height="300" alt="Speed"></figure>\
            <figure><img src="data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP"></figure>
            """) == [chart])
    }

    /// arXiv writes each item's own number and turns the list's off: the copy keeps that,
    /// so "1." isn't shown twice. Other lists keep their numbers.
    @Test func aListThatNumbersItsOwnItemsIsntNumberedTwice() throws {
        let article = try #require(ReaderHTML.article(fromHTML: Self.article(with: """
            <ol class="ltx_enumerate"><li class="ltx_item" style="list-style-type:none;">            <span class="ltx_tag ltx_tag_item">1.</span><div class="ltx_para"><p>No infinite-width limit.</p></div></li></ol>            <ol><li>A plain step.</li></ol>
            """), baseURL: Self.base))
        #expect(article.html.contains("<li class=\"lw-plain\">"))
        #expect(article.html.contains("<li>A plain step."))
        #expect(article.text.contains("1."))
        // On the paragraph's first line, as Safari shows it: not on a line of its own.
        #expect(article.html.contains("<p>1. No infinite-width limit.</p>"))
    }

    /// A bullet arXiv writes ahead of a paragraph stays beside the item's words.
    @Test func anItemsOwnBulletStaysOnItsFirstLine() throws {
        let article = try #require(ReaderHTML.article(fromHTML: Self.article(with: """
            <ul class="ltx_itemize"><li class="ltx_item" style="list-style-type:none;">            <span class="ltx_tag ltx_tag_item">•</span><div class="ltx_para"><p><span class="ltx_text ltx_font_bold">One stage:</span>             the fit and the test error fall together.</p><p>A second paragraph.</p></div></li></ul>
            """), baseURL: Self.base))
        #expect(article.html.contains("<p>• "))
        #expect(!article.html.contains("•<div") && !article.html.contains("•<p") && !article.html.contains("•\n"))
        #expect(article.html.contains("A second paragraph."))
    }

    /// arXiv's margin notes from a journal's LaTeX template aren't the paper's; its
    /// footnotes are.
    @Test func aTemplatesNotesAreLeftOut() throws {
        let article = try #require(ReaderHTML.article(fromHTML: Self.article(with: """
            <p>Results hold.<span class="ltx_note ltx_role_footnote"><sup class="ltx_note_mark">1</sup><span class="ltx_note_outer">\
            <span class="ltx_note_content">Code is public.</span></span></span></p>\
            <span id="id1" class="ltx_note ltx_role_shortheadings"><sup class="ltx_note_mark">†</sup><span class="ltx_note_outer">\
            <span class="ltx_note_content"><span class="ltx_note_type">shortheadings: </span>Why Fitting / Hamaguchi</span></span></span>\
            <span id="id2" class="ltx_note ltx_role_firstpage"><sup class="ltx_note_mark">†</sup><span class="ltx_note_outer">\
            <span class="ltx_note_content"><span class="ltx_note_type">firstpage: </span>1</span></span></span>
            """), baseURL: Self.base))
        #expect(article.text.contains("Code is public."))
        #expect(!article.text.contains("shortheadings"))
        #expect(!article.text.contains("firstpage"))
        #expect(!article.html.contains("†"))
        // Any other note is the paper's: a footnote's text given apart, an affiliation.
        let kept = try #require(ReaderHTML.article(fromHTML: Self.article(with: """
            <p>Results hold.<span class="ltx_note ltx_role_footnotetext"><span class="ltx_note_outer">\
            <span class="ltx_note_content">Data from the survey.</span></span></span></p>\
            <span class="ltx_note ltx_role_affiliationtext"><span class="ltx_note_outer">\
            <span class="ltx_note_content">University of Tokyo</span></span></span>
            """), baseURL: Self.base))
        #expect(kept.text.contains("Data from the survey."))
        #expect(kept.text.contains("University of Tokyo"))
    }

    @Test func aDrawingIsKeptWithItsSize() throws {
        func drawing(_ svg: String) -> ReaderPicture.Made? { ReaderPicture.drawing(from: Data(svg.utf8)) }
        let sized = try #require(drawing(#"<?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg" width="640px" height="320"><rect/></svg>"#))
        #expect((sized.width, sized.height, sized.fileExtension) == (640, 320, "svg"))
        let boxed = try #require(drawing(#"<svg viewBox="0 0 1200 600" width="100%"><path d="M0 0"/></svg>"#))
        #expect((boxed.width, boxed.height) == (1200, 600))
        let half = try #require(drawing(#"<svg width="300" viewBox="0 0 1200 600"></svg>"#))
        #expect((half.width, half.height) == (300, 150))
        // LaTeX's drawings are sized in points.
        let points = try #require(drawing(#"<svg width="457.2pt" height="161pt" viewBox="0 0 457.2 161"></svg>"#))
        #expect((points.width, points.height) == (610, 215))
        #expect(drawing(#"<svg width="24" height="24" viewBox="0 0 24 24"></svg>"#) == nil)
        #expect(drawing(#"<svg><circle r="4"/></svg>"#) == nil)
        #expect(drawing("<html>not a drawing</html>") == nil)
        #expect(ReaderPicture.isDrawing(Data("<svg/>".utf8), mimeType: "application/octet-stream"))
        #expect(ReaderPicture.isDrawing(Data(), mimeType: "image/svg+xml"))
        #expect(!ReaderPicture.isDrawing(Data("<html>".utf8), mimeType: "text/html"))
    }

    @Test func theLargestPictureOfASetIsTaken() {
        #expect(ReaderHTML.largest(inSet: "a.jpg 640w, b.jpg 1280w, c.jpg 2560w") == "b.jpg")
        #expect(ReaderHTML.largest(inSet: "a.jpg 1x, b.jpg 2x") == "b.jpg")
        #expect(ReaderHTML.largest(inSet: "huge.jpg 4000w") == "huge.jpg")
        #expect(ReaderHTML.largest(inSet: nil) == nil)
    }

    @Test func aPageThatNamesItsArticleBodyIsReadByIt() throws {
        let body = Self.paragraphs.map { "<p>\($0)</p>" }.joined()
        let html = """
            <html><body>
            <div class="promo-grid">\((0..<12).map { "<p>Teaser number \($0), with a long enough line of words to count, really.</p>" }.joined())</div>
            <div itemprop="articleBody">\(body)</div>
            </body></html>
            """
        let article = try #require(ReaderHTML.article(fromHTML: html, baseURL: Self.base))
        #expect(article.text.hasPrefix(Self.paragraphs[0]))
        #expect(!article.text.contains("Teaser"))
    }

    /// A paper as arXiv shows it (LaTeXML): sections in sections, formulas in MathML,
    /// display equations in tables.
    static func paper(classes: Bool) -> String {
        func section(_ number: Int, subsections: Int, paragraphs: Int) -> String {
            let body = (0..<subsections).map { sub in
                let text = (0..<paragraphs).map { index in
                    "<div class=\"ltx_para\"><p class=\"ltx_p\">Section \(number).\(sub) paragraph \(index): we show that "
                        + "<math alttext=\"\\mathcal{H}\" class=\"ltx_Math\" display=\"inline\"><semantics><mi class=\"ltx_font_mathcaligraphic\">ℋ</mi>"
                        + "<annotation encoding=\"application/x-tex\">\\mathcal{H}</annotation></semantics></math>"
                        + " is a real linear subspace, which, as the proof below makes clear, holds for every kernel we consider.</p></div>"
                }.joined()
                let equation = "<table class=\"ltx_equation ltx_eqn_table\" id=\"S\(number).E\(sub)\"><tbody><tr><td></td>"
                    + "<td><math display=\"block\"><mrow><msup><mi>x</mi><mn>2</mn></msup><mo>+</mo><mspace width=\"0.2em\"></mspace><mi>y</mi></mrow></math></td>"
                    + "<td><span>(\(number).\(sub))</span></td></tr></tbody></table>"
                return "<section\(classes ? " class=\"ltx_subsection\"" : "")><h3>\(number).\(sub) Part</h3>\(text)\(equation)</section>"
            }.joined()
            return "<section\(classes ? " class=\"ltx_section\"" : "")><h2>\(number) Section</h2>\(body)</section>"
        }
        return """
            <html lang="en"><head><title>Quantum Kernel Methods</title><base href="/html/2612.07237v1/"></head><body>
            <nav class="ltx_page_navbar"><a href="#S1">1 Introduction</a></nav>
            <div class="ltx_page_main"><div class="ltx_page_content">
            <article\(classes ? " class=\"ltx_document ltx_authors_1line\"" : "")>
            <h1 class="ltx_title ltx_title_document">Quantum Kernel Methods</h1>
            <div class="ltx_abstract"><h6>Abstract</h6><p class="ltx_p">Functional data analysis provides a natural statistical framework for data observed over a continuum.</p></div>
            \(section(1, subsections: 1, paragraphs: 2))
            \(section(2, subsections: 2, paragraphs: 2))
            \(section(3, subsections: 3, paragraphs: 4))
            <figure><img src="x1.png" alt="Kernel"></figure>
            </article>
            </div></div>
            <footer class="ltx_page_footer">Generated by LaTeXML</footer>
            </body></html>
            """
    }

    @Test(arguments: [true, false]) func aPaperIsCopiedWholeWithItsFormulas(classes: Bool) throws {
        let base = URL(string: "https://arxiv.org/html/2612.07237v1")!
        let article = try #require(ReaderHTML.article(fromHTML: Self.paper(classes: classes), baseURL: base))
        // From its abstract to its last section, not the section with the most words.
        #expect(article.text.contains("Functional data analysis provides"))
        #expect(article.text.contains("Section 1.0 paragraph 0"))
        #expect(article.text.contains("Section 3.2 paragraph 3"))
        #expect(!article.text.contains("Generated by LaTeXML"))
        // Formulas kept, for WebKit to draw; their TeX isn't said again.
        #expect(article.html.contains("<math display=\"inline\"><semantics><mi>ℋ</mi></semantics></math>"))
        #expect(article.html.contains("<msup><mi>x</mi><mn>2</mn></msup>"))
        #expect(article.html.contains("<mspace width=\"0.2em\"></mspace>"))
        #expect(!article.text.contains("mathcal"))
        #expect(article.text.contains("we show that ℋ is a real linear subspace"))
        #expect(article.html.contains("<table class=\"lw-equation\">"))
        // Its figures are where the page's base says.
        #expect(article.images == [URL(string: "https://arxiv.org/html/2612.07237v1/x1.png")!])
    }

    /// A story as Medium shows it: its parts, split at each section break, in wrappers of
    /// their own, the first part short; more stories after the article.
    static func story(parts: [[String]]) -> String {
        let blocks = parts.enumerated().map { index, paragraphs in
            """
            <div class="gn go gp"><div class="ab ca"><div class="ch bg ew">
            \(index == 0 ? "<h1 data-testid=\"storyTitle\">The Private Cloud</h1>" : "")
            \(paragraphs.map { "<p class=\"pw-post-body-paragraph\">\($0)</p>" }.joined(separator: "\n"))
            </div></div></div>
            """
        }
        return """
            <html><body><div id="root"><article><div class="l"><section><div>
            \(blocks.joined(separator: "<div class=\"ab ca\" role=\"separator\"><span></span><span></span></div>"))
            </div></section></div></article>
            <div class="pw-more-stories"><h2>More from the author</h2>
            <p>Another story with a summary long enough to look like a paragraph of text, but not this one.</p></div>
            </div></body></html>
            """
    }

    @Test func aStoryInPartsIsCopiedWhole() throws {
        let chapter = { (number: Int) in
            (0..<4).map { "Chapter \(number), paragraph \($0): the old machine still runs, quietly, in a cupboard, and answers every question." }
        }
        let page = Self.story(parts: [chapter(1) + chapter(2) + chapter(3).prefix(1), Array(chapter(3).dropFirst()) + chapter(4) + chapter(5) + chapter(6) + chapter(7)])
        let article = try #require(ReaderHTML.article(fromHTML: page, baseURL: URL(string: "https://medium.com/@someone/the-private-cloud-93bb")!))
        #expect(article.text.contains("Chapter 1, paragraph 0"))
        #expect(article.text.contains("Chapter 7, paragraph 3"))
        #expect(!article.text.contains("Another story"))
    }

    @Test func aPageWithoutADescriptionIsDescribedByItsFirstSentences() {
        // Its first paragraph that says something, three sentences of it.
        let lead = ReaderHTML.lead(fromHTML: Self.page)
        #expect(lead == Self.paragraphs[0] + " Its history.")
        let long = Array(repeating: "This sentence goes on about the river and the library for a good while", count: 3).joined(separator: ", ")
        let cut = ReaderHTML.sentences(of: long + ".", count: 3, maxCharacters: 100)
        #expect(cut.hasSuffix("…") && cut.count <= 101)
        #expect(ReaderHTML.sentences(of: "One. Two! Three? Four.", count: 3, maxCharacters: 450) == "One. Two! Three?")
        #expect(ReaderHTML.lead(fromHTML: "<html><body><p>Back soon.</p></body></html>") == nil)
    }

    @Test func aListOfLinksOrAShortNoteIsNotAnArticle() {
        let links = "<html><body><ul>" + (0..<40).map { "<li><a href=\"/s/\($0)\">Story number \($0)</a></li>" }.joined() + "</ul></body></html>"
        #expect(ReaderHTML.article(fromHTML: links, baseURL: Self.base)?.isReadable != true)
        let note = "<html><body><p>Back soon.</p></body></html>"
        #expect(ReaderHTML.article(fromHTML: note, baseURL: Self.base)?.isReadable != true)
    }

    @Test func chineseAndJapaneseCountByCharacter() throws {
        let chinese = "图书馆搬到了山上的旧学校，镇上的人一箱一箱地把书搬了上去。孩子们在教室里读书，大人们在雨中来回奔走。"
        let html = "<html lang=\"zh-CN\"><body><article>" + String(repeating: "<p>\(chinese)</p>", count: 4) + "</article></body></html>"
        let article = try #require(ReaderHTML.article(fromHTML: html, baseURL: Self.base))
        #expect(article.isReadable)
        // Each character a word; the commas and full stops none.
        #expect(article.wordCount == 46 * 4)
        #expect(ReaderHTML.wordCount(of: "Read 三本书 today") == 5)
    }

    @Test func aBrokenPageIsReadAsABrowserWould() {
        let html = """
            <div><p>One <b>bold<p>Two</div><!-- <p>hidden</p> --><script>if (a < b) { x = "</div>" }</script>
            <img alt='a > b' src=pic.jpg><p>Three &amp; four&nbsp;five</p>
            """
        let root = ReaderHTML.Node.parse(html)
        let paragraphs = root.all { $0.name == "p" }.map { HTMLText.collapseWhitespace($0.textContent) }
        #expect(paragraphs == ["One bold", "Two", "Three & four five"])
        #expect(root.first { $0.name == "img" }?.attributes["alt"] == "a > b")
        #expect(root.first { $0.name == "img" }?.attributes["src"] == "pic.jpg")
        #expect(root.first { $0.name == "script" }?.textContent.contains("</div>") == true)
    }

    @Test func theCopysPageShowsItsPicturesFromItsFolder() throws {
        let article = try #require(ReaderHTML.article(fromHTML: Self.page, baseURL: Self.base))
        let document = ReaderHTML.document(
            for: article, title: "Moving <the> Library", byline: "Ann Lee", siteName: "The Valley Times",
            published: Date(timeIntervalSince1970: 1_780_000_000), sourceURL: Self.base,
            images: [0: ReaderHTML.KeptImage(fileName: "0.jpg", width: 800, height: 600)]
        )
        #expect(document.hasPrefix("<!DOCTYPE html>"))
        #expect(document.contains("<html lang=\"en-GB\">"))
        #expect(document.contains("<title>Moving &lt;the&gt; Library</title>"))
        #expect(document.contains("<img src=\"images/0.jpg\" width=\"800\" height=\"600\" alt=\"Shelves &amp; boxes\" loading=\"lazy\">"))
        #expect(document.contains("Ann Lee"))
        #expect(document.contains("<time datetime=\"2026-"))
        #expect(!document.contains("data-lw-image"))
        #expect(!document.contains("<script"))

        let withoutPictures = ReaderHTML.document(
            for: article, title: "T", byline: nil, siteName: nil, published: nil, sourceURL: Self.base, images: [:]
        )
        #expect(!withoutPictures.contains("<img"))
    }

    // MARK: Pictures

    static func picture(width: Int, height: Int, type: UTType = .png, alpha: Bool = false) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: (alpha ? CGImageAlphaInfo.premultipliedLast : CGImageAlphaInfo.noneSkipLast).rawValue
        ))
        context.setFillColor(CGColor(red: 0.2, green: 0.5, blue: 0.8, alpha: alpha ? 0.5 : 1))
        context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data as CFMutableData, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    @Test func largePicturesAreMadeSmaller() throws {
        let made = try #require(ReaderPicture.make(from: Self.picture(width: 3200, height: 2000)))
        #expect(made.width == 1600)
        #expect(made.height == 1000)
        #expect(made.fileExtension == "jpg")
        // One with see-through parts stays a PNG.
        let clear = try #require(ReaderPicture.make(from: Self.picture(width: 2400, height: 2400, alpha: true)))
        #expect(clear.fileExtension == "png")
        #expect(max(clear.width, clear.height) == 1600)
    }

    @Test func smallPicturesAreKeptAsTheyCame() throws {
        let data = try Self.picture(width: 400, height: 300, type: .jpeg)
        let made = try #require(ReaderPicture.make(from: data))
        #expect(made.data == data)
        #expect(made.fileExtension == "jpg")
        #expect(ReaderPicture.make(from: Data("not a picture".utf8)) == nil)
    }
}
