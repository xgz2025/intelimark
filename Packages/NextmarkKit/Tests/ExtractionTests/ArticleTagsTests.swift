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
import Model
@testable import Extraction

struct ArticleTagsTests {
    /// arXiv's abstract page, as Google Scholar reads it.
    @Test func aPapersPageGivesItsAuthorsAbstractAndArchive() throws {
        let html = """
            <html><head>
            <title>[2602.11106] Accurate stock movement prediction</title>
            <meta property="og:title" content="Accurate stock movement prediction via centroid-based randomness smoothing">
            <meta property="og:site_name" content="arXiv.org">
            <meta name="citation_title" content="Accurate stock movement prediction via centroid-based randomness smoothing">
            <meta name="citation_author" content="Lee, Ann">
            <meta name="citation_author" content="Chen, Bo">
            <meta name="citation_author" content="Wu, Cai">
            <meta name="citation_date" content="2026/02/11">
            <meta name="citation_arxiv_id" content="2602.11106">
            <meta name="citation_doi" content="https://doi.org/10.48550/arXiv.2602.11106">
            <meta name="citation_abstract" content="Abstract: We predict stock movements
              by smoothing randomness around centroids.">
            </head><body><p>Abstract page.</p></body></html>
            """
        let extraction = ItemExtractor.extraction(fromHTML: html, baseURL: URL(string: "https://arxiv.org/abs/2602.11106")!)
        let article = try #require(extraction.typedFields?.article)
        #expect(article.headline == "Accurate stock movement prediction via centroid-based randomness smoothing")
        #expect(article.author == "Ann Lee, Bo Chen, Cai Wu")
        #expect(article.venue == "arXiv")
        #expect(article.doi == "10.48550/arXiv.2602.11106")
        #expect(article.abstract == "We predict stock movements by smoothing randomness around centroids.")
        #expect(article.isPaper)
        let day = Calendar.current.dateComponents([.year, .month, .day], from: try #require(article.publishedAt))
        #expect(day.year == 2026 && day.month == 2 && day.day == 11)
    }

    /// A news story's Open Graph tags: an article by its author and date, no abstract.
    @Test func aStorysTagsGiveItsAuthorAndDate() throws {
        let html = """
            <html><head>
            <meta property="og:type" content="article">
            <meta property="og:title" content="The city's new bridge opens">
            <meta name="author" content="Dana Roe">
            <meta property="article:published_time" content="2026-10-20T08:00:00Z">
            <meta property="og:description" content="After four years, the bridge opens on Monday.">
            </head><body></body></html>
            """
        let extraction = ItemExtractor.extraction(fromHTML: html, baseURL: URL(string: "https://news.example.com/bridge")!)
        let article = try #require(extraction.typedFields?.article)
        #expect(article.author == "Dana Roe")
        #expect(article.publishedAt != nil)
        #expect(article.abstract == nil)
        #expect(!article.isPaper)
    }

    /// A page that's neither a paper nor a story gets no article.
    @Test func aPlainPageIsNoArticle() {
        let html = #"<html><head><meta property="og:title" content="Home"><meta name="author" content="Shop Inc"></head></html>"#
        let extraction = ItemExtractor.extraction(fromHTML: html, baseURL: URL(string: "https://example.com/")!)
        #expect(extraction.typedFields?.article == nil)
    }

    @Test func aPapersPDFLeadsToItsPage() {
        func landing(_ link: String) -> String? { PaperLink.landingPage(for: URL(string: link)!)?.absoluteString }
        #expect(landing("https://arxiv.org/pdf/2602.11106") == "https://arxiv.org/abs/2602.11106")
        #expect(landing("https://arxiv.org/pdf/2602.11106v2.pdf") == "https://arxiv.org/abs/2602.11106v2")
        #expect(landing("https://openreview.net/pdf?id=abc123") == "https://openreview.net/forum?id=abc123")
        #expect(landing("https://www.biorxiv.org/content/10.1101/2026.01.01.123456v1.full.pdf")
            == "https://www.biorxiv.org/content/10.1101/2026.01.01.123456v1")
        #expect(landing("https://aclanthology.org/2026.acl-long.1.pdf") == "https://aclanthology.org/2026.acl-long.1/")
        // The paper as a web page (arXiv's HTML) leads there too.
        #expect(landing("https://arxiv.org/html/2612.07237v1") == "https://arxiv.org/abs/2612.07237v1")
        #expect(landing("https://arxiv.org/html/2612.07237v1/") == "https://arxiv.org/abs/2612.07237v1")
        #expect(landing("https://arxiv.org/html/2612.07237v1/x1.png") == "https://arxiv.org/abs/2612.07237v1")
        #expect(landing("https://arxiv.org/abs/2602.11106") == nil)
        #expect(landing("https://example.com/paper.pdf") == nil)
    }

    /// A PDF kept as a file names its arXiv paper down its first page.
    @Test func anArXivPDFIsKnownByTheIdentifierItPrints() {
        let text = "Scaling Laws\narXiv:2602.11106v1 [cs.LG] 11 Feb 2026\nAbstract"
        #expect(PaperLink.arXivPage(inText: text)?.absoluteString == "https://arxiv.org/abs/2602.11106")
        #expect(PaperLink.arXivPage(inText: "see arXiv:hep-th/9901001v2")?.absoluteString == "https://arxiv.org/abs/hep-th/9901001")
        #expect(PaperLink.arXivPage(inText: "A report with no identifier") == nil)
    }

    /// arXiv's HTML (LaTeXML) states only its title: its authors, date and abstract come
    /// from its abstract page, its words from itself.
    @Test func aPapersWebPageGetsItsDetailsFromItsAbstractPage() async throws {
        let abstractPage = """
            <html><head><meta property="og:site_name" content="arXiv.org">
            <meta name="citation_title" content="Quantum Kernel Methods">
            <meta name="citation_author" content="Lee, Ann"><meta name="citation_date" content="2026/12/08">
            <meta name="citation_arxiv_id" content="2612.07237">
            <meta name="citation_abstract" content="We show that quantum kernels generalise, with a proof.">
            </head><body><p>Abstract page.</p></body></html>
            """
        let paper = """
            <html><head><title>Quantum Kernel Methods</title></head><body><article class="ltx_document">
            <h1 class="ltx_title">Quantum Kernel Methods</h1>
            <div class="ltx_abstract"><h6 class="ltx_title ltx_title_abstract">Abstract</h6>
            <p class="ltx_p">We show that quantum kernels generalise. The proof is short. It holds for every kernel we consider. Experiments agree. More follows.</p></div>
            <section><h2>1 Introduction</h2><p>Kernel methods are old, and quantum ones are new, but the two meet in a simple way that this paper sets out.</p></section>
            </article></body></html>
            """
        let fetcher = FakeFetcher { url in
            FetchedResource(
                data: Data((url.path().hasPrefix("/abs/") ? abstractPage : paper).utf8), mimeType: "text/html",
                textEncodingName: "utf-8", finalURL: url, statusCode: 200
            )
        }
        let link = try #require(URL(string: "https://arxiv.org/html/2612.07237v1"))
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil).extract(ExtractionInput(kind: .link, url: link))
        let article = try #require(extraction.typedFields?.article)
        #expect(article.author == "Ann Lee")
        #expect(article.abstract == "We show that quantum kernels generalise, with a proof.")
        #expect(article.venue == "arXiv")
        #expect(extraction.contentText?.contains("Kernel methods are old") == true)
        // Without its abstract page, the page's own abstract says what it is.
        let alone = ItemExtractor.extraction(fromHTML: paper, baseURL: link)
        #expect(alone.pageDescription == "We show that quantum kernels generalise. The proof is short. It holds for every kernel we consider. Experiments agree.")
    }

    /// Read from the page itself (a link saved without Safari): the headline it shows.
    @Test func aStoryFetchedIsTitledByItsHeadline() {
        let html = """
            <html><head><title>2011 Mac mini Home Cloud &amp; Offline AI Server (₹770/Yr) | Medium</title>
            <meta property="og:site_name" content="Medium"></head><body><header><h1>Medium</h1></header>
            <article><h1 class="pw-post-title">I Turned a 15-Year-Old Mac mini Into an 11W Private Cloud &amp; Offline AI Brain</h1>
            <p>My old Mac mini sat in a drawer for years, until I gave it a new job at home.</p></article></body></html>
            """
        let link = URL(string: "https://srinivasa-yadav.medium.com/2011-mac-mini-private-cloud-offline-ai-brain-93bbc6382a3b")!
        let extraction = ItemExtractor.extraction(fromHTML: html, baseURL: link)
        #expect(extraction.title == "I Turned a 15-Year-Old Mac mini Into an 11W Private Cloud & Offline AI Brain")
    }
}
