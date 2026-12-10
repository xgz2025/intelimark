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

/// A paper's PDF at the publishers and proceedings most papers are read from leads to its
/// page; one whose page turns apps away, to Crossref by its DOI (Docs/release_1.1.0.md §2.4).
struct PaperPlatformTests {
    func landing(_ link: String) -> String? { PaperLink.landingPage(for: URL(string: link)!)?.absoluteString }

    @Test func publishersPDFsLeadToTheirPages() {
        #expect(landing("https://dl.acm.org/doi/pdf/10.1145/3580305.3599256") == "https://dl.acm.org/doi/10.1145/3580305.3599256")
        #expect(landing("https://dl.acm.org/doi/epdf/10.1145/3580305.3599256") == "https://dl.acm.org/doi/10.1145/3580305.3599256")
        #expect(landing("https://ieeexplore.ieee.org/stamp/stamp.jsp?tp=&arnumber=9876543") == "https://ieeexplore.ieee.org/document/9876543/")
        #expect(landing("https://link.springer.com/content/pdf/10.1007/s10994-026-06500-1.pdf")
            == "https://link.springer.com/article/10.1007/s10994-026-06500-1")
        #expect(landing("https://link.springer.com/content/pdf/10.1007/978-3-031-00000-0_12.pdf")
            == "https://link.springer.com/chapter/10.1007/978-3-031-00000-0_12")
        #expect(landing("https://www.nature.com/articles/s41586-026-01234-5.pdf") == "https://www.nature.com/articles/s41586-026-01234-5")
        #expect(landing("https://www.sciencedirect.com/science/article/pii/S0004370226000123/pdfft?md5=abc&pid=1-s2.0")
            == "https://www.sciencedirect.com/science/article/pii/S0004370226000123")
        #expect(landing("https://onlinelibrary.wiley.com/doi/pdfdirect/10.1002/anie.202600001")
            == "https://onlinelibrary.wiley.com/doi/10.1002/anie.202600001")
        #expect(landing("https://www.tandfonline.com/doi/pdf/10.1080/01621459.2026.1234567")
            == "https://www.tandfonline.com/doi/full/10.1080/01621459.2026.1234567")
        #expect(landing("https://journals.sagepub.com/doi/pdf/10.1177/09567976261234567")
            == "https://journals.sagepub.com/doi/10.1177/09567976261234567")
        #expect(landing("https://pmc.ncbi.nlm.nih.gov/articles/PMC1234567/pdf/nihms-1234.pdf")
            == "https://pmc.ncbi.nlm.nih.gov/articles/PMC1234567/")
        #expect(landing("https://www.ncbi.nlm.nih.gov/pmc/articles/PMC1234567/pdf/main.pdf")
            == "https://www.ncbi.nlm.nih.gov/pmc/articles/PMC1234567/")
        #expect(landing("https://journals.plos.org/plosone/article/file?id=10.1371/journal.pone.0300000&type=printable")
            == "https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0300000")
        #expect(landing("https://www.mdpi.com/2076-3417/16/3/1234/pdf?version=1700000000") == "https://www.mdpi.com/2076-3417/16/3/1234")
        #expect(landing("https://www.frontiersin.org/articles/10.3389/fpsyg.2026.1234567/pdf")
            == "https://www.frontiersin.org/articles/10.3389/fpsyg.2026.1234567")
        #expect(landing("https://papers.ssrn.com/sol3/Delivery.cfm?abstractid=4567890")
            == "https://papers.ssrn.com/sol3/papers.cfm?abstract_id=4567890")
        #expect(landing("https://proceedings.neurips.cc/paper_files/paper/2025/file/0123abcd-Paper-Conference.pdf")
            == "https://proceedings.neurips.cc/paper_files/paper/2025/hash/0123abcd-Abstract-Conference.html")
        #expect(landing("https://proceedings.mlr.press/v235/lee24a/lee24a.pdf") == "https://proceedings.mlr.press/v235/lee24a.html")
        #expect(landing("https://proceedings.mlr.press/v235/lee24a.pdf") == "https://proceedings.mlr.press/v235/lee24a.html")
        #expect(landing("https://openaccess.thecvf.com/content/CVPR2026/papers/Lee_Scaling_CVPR_2026_paper.pdf")
            == "https://openaccess.thecvf.com/content/CVPR2026/html/Lee_Scaling_CVPR_2026_paper.html")
        #expect(landing("https://ojs.aaai.org/index.php/AAAI/article/download/30000/32000")
            == "https://ojs.aaai.org/index.php/AAAI/article/view/30000")
        #expect(landing("https://www.jstage.jst.go.jp/article/jsai/41/2/41_A-B12/_pdf/-char/ja")
            == "https://www.jstage.jst.go.jp/article/jsai/41/2/41_A-B12/_article/-char/ja")
    }

    @Test func pagesThatAreNotPDFsAreLeftAlone() {
        #expect(landing("https://dl.acm.org/doi/10.1145/3580305.3599256") == nil)
        #expect(landing("https://www.nature.com/articles/s41586-026-01234-5") == nil)
        #expect(landing("https://www.mdpi.com/2076-3417/16/3/1234") == nil)
        #expect(landing("https://www.tandfonline.com/doi/full/10.1080/01621459.2026.1234567") == nil)
        #expect(landing("https://ieeexplore.ieee.org/document/9876543") == nil)
        #expect(landing("https://example.com/article/download/report") == nil)
        #expect(!PaperLink.isWebPage(URL(string: "https://dl.acm.org/doi/pdf/10.1145/1")!))
        #expect(PaperLink.isWebPage(URL(string: "https://arxiv.org/html/2612.07237v1")!))
    }

    @Test func aPublishersLinkSpellsOutItsDOI() {
        func doi(_ link: String) -> String? { PaperLink.doi(in: URL(string: link)!) }
        #expect(doi("https://dl.acm.org/doi/pdf/10.1145/3580305.3599256") == "10.1145/3580305.3599256")
        #expect(doi("https://link.springer.com/content/pdf/10.1007/s10994-026-06500-1.pdf") == "10.1007/s10994-026-06500-1")
        #expect(doi("https://journals.plos.org/plosone/article/file?id=10.1371/journal.pone.0300000&type=printable")
            == "10.1371/journal.pone.0300000")
        #expect(doi("https://www.frontiersin.org/articles/10.3389/fpsyg.2026.1234567/pdf") == "10.3389/fpsyg.2026.1234567")
        #expect(doi("https://www.sciencedirect.com/science/article/pii/S0004370226000123/pdfft") == nil)
    }

    @Test func aPagesOwnDataNamesItsDOI() {
        let ieee = #"<script>xplGlobal.document.metadata={"title":"Deep Nets","doi":"10.1109/TPAMI.2026.1234567","refs":[]};</script>"#
        #expect(ArticleTags.doi(fromPage: ieee) == "10.1109/TPAMI.2026.1234567")
        // A DOI the page links to is often a paper it cites.
        #expect(ArticleTags.doi(fromPage: #"<a href="https://doi.org/10.1000/cited">cited</a>"#) == nil)
    }

    // MARK: Crossref

    @Test func crossrefsRecordAddressKeepsTheDOIsSlashes() {
        #expect(Crossref.url(forDOI: "10.1145/3580305.3599256")?.absoluteString == "https://api.crossref.org/works/10.1145/3580305.3599256")
        #expect(Crossref.url(forDOI: "10.1002/(SICI)1097-0258")?.absoluteString.hasPrefix("https://api.crossref.org/works/10.1002/") == true)
        #expect(Crossref.url(forDOI: "not a doi") == nil)
    }

    @Test func crossrefsRecordIsAPaper() throws {
        let json = #"""
        {"status":"ok","message":{
          "DOI":"10.1145/3580305.3599256","publisher":"ACM",
          "title":["Scaling <i>Graph</i> Learning"],
          "container-title":["Proceedings of the 32nd ACM SIGKDD Conference"],
          "author":[{"given":"Ann","family":"Lee"},{"given":"Bo","family":"Chen"},{"name":"The KDD Team"}],
          "published-print":{"date-parts":[[2026,8,3]]},
          "abstract":"<jats:title>Abstract</jats:title><jats:p>We scale graph learning to billions of edges.</jats:p>"
        }}
        """#
        let article = try #require(Crossref.article(fromJSON: Data(json.utf8)))
        #expect(article.headline == "Scaling Graph Learning")
        #expect(article.author == "Ann Lee, Bo Chen, The KDD Team")
        #expect(article.venue == "Proceedings of the 32nd ACM SIGKDD Conference")
        #expect(article.publisher == "ACM")
        #expect(article.doi == "10.1145/3580305.3599256")
        #expect(article.abstract == "We scale graph learning to billions of edges.")
        let date = try #require(article.publishedAt)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        #expect(calendar.dateComponents([.year, .month, .day], from: date) == DateComponents(year: 2026, month: 8, day: 3))
    }

    @Test func anEmptyOrBrokenRecordIsNothing() {
        #expect(Crossref.article(fromJSON: Data(#"{"status":"ok","message":{"DOI":"10.1/x"}}"#.utf8)) == nil)
        #expect(Crossref.article(fromJSON: Data("Resource not found.".utf8)) == nil)
    }

    @Test func aRecordIsUsedOnlyForTheSamePaper() {
        #expect(Crossref.sameTitle("Scaling Graph Learning to Billions of Edges", "Scaling graph learning to billions of edges"))
        #expect(Crossref.sameTitle("Attention Is All You Need", "attention is all you need (NeurIPS 2017)"))
        #expect(!Crossref.sameTitle("Deep Residual Learning for Image Recognition", "Scaling Graph Learning to Billions of Edges"))
        #expect(!Crossref.sameTitle(nil, "Anything"))
        // A first page whose opening words are the record's title.
        let found = ArticleFields(headline: "Scaling Graph Learning")
        #expect(ItemExtractor.isOwnRecord(found, title: nil, text: "Scaling Graph Learning\nAnn Lee, Bo Chen\nAbstract…"))
        #expect(!ItemExtractor.isOwnRecord(found, title: nil, text: "A Different Paper\nSee doi:10.1145/3580305.3599256"))
    }

    // MARK: Saving

    /// ACM's page turns apps away: the paper comes from Crossref by the DOI its link spells
    /// out, and the link saved stays the PDF's.
    @Test func aPDFWhosePageTurnsAppsAwayIsReadFromCrossref() async throws {
        let record = #"{"message":{"DOI":"10.1145/3580305.3599256","title":["Scaling Graph Learning"],"author":[{"given":"Ann","family":"Lee"}],"container-title":["KDD '26"]}}"#
        let fetcher = FakeFetcher { url in
            if url.host() == "api.crossref.org" {
                #expect(url.path() == "/works/10.1145/3580305.3599256")
                return FetchedResource(data: Data(record.utf8), mimeType: "application/json", textEncodingName: nil, finalURL: url, statusCode: 200)
            }
            return FetchedResource(data: Data("<title>Just a moment...</title>".utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url, statusCode: 403)
        }
        let link = URL(string: "https://dl.acm.org/doi/pdf/10.1145/3580305.3599256")!
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil).extract(ExtractionInput(kind: .link, url: link))
        #expect(extraction.title == "Scaling Graph Learning")
        #expect(extraction.typedFields?.article?.author == "Ann Lee")
        #expect(extraction.typedFields?.article?.venue == "KDD '26")
        #expect(extraction.canonicalURL == link)
        // Only the DOI went to Crossref: one request there.
        #expect(fetcher.requests.filter { $0.host() == "api.crossref.org" }.count == 1)
    }

    /// No answer from Crossref: the save goes on as before.
    @Test func crossrefNotAnsweringChangesNothing() async throws {
        let fetcher = FakeFetcher { url in
            if url.host() == "api.crossref.org" { throw URLError(.timedOut) }
            return FetchedResource(data: Data("<title>Denied</title>".utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url, statusCode: 403)
        }
        let link = URL(string: "https://dl.acm.org/doi/pdf/10.1145/3580305.3599256")!
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil).extract(ExtractionInput(kind: .link, url: link))
        #expect(extraction.typedFields?.article == nil)
    }

    // MARK: Readers

    @Test func aPublishersReaderIsAViewerWithItsPaperBesideIt() {
        let acm = URL(string: "https://dl.acm.org/doi/epdf/10.1145/3799885.3816014")!
        #expect(PaperLink.isReader(acm))
        #expect(!PaperLink.isReader(URL(string: "https://dl.acm.org/doi/10.1145/3799885.3816014")!))
        #expect(!PaperLink.isReader(URL(string: "https://example.com/doi/epdf/10.1145/1")!))
        let files = PaperLink.readerFiles(for: acm)
        #expect(files.pdf?.absoluteString == "https://dl.acm.org/doi/pdf/10.1145/3799885.3816014")
        #expect(files.fullText?.absoluteString == "https://dl.acm.org/doi/fullHtml/10.1145/3799885.3816014")
        let wiley = PaperLink.readerFiles(for: URL(string: "https://onlinelibrary.wiley.com/doi/epdf/10.1002/anie.202612345")!)
        #expect(wiley.pdf?.absoluteString == "https://onlinelibrary.wiley.com/doi/pdfdirect/10.1002/anie.202612345")
        #expect(wiley.fullText?.absoluteString == "https://onlinelibrary.wiley.com/doi/full/10.1002/anie.202612345")
    }

    /// ACM's eReader, saved from Safari: its page names no author or abstract, so the
    /// paper's own page, or Crossref by the DOI in its link, does (the item's details).
    @Test func aReaderSharedFromSafariGetsItsAuthorsAndAbstract() async throws {
        let record = #"{"message":{"DOI":"10.1145/3799885.3816014","title":["Fast Builds at Scale"],"author":[{"given":"Ann","family":"Lee"},{"given":"Bo","family":"Chen"}],"container-title":["ICSE '27"],"abstract":"<jats:p>We make builds fast.</jats:p>"}}"#
        let fetcher = FakeFetcher { url in
            if url.host() == "api.crossref.org" {
                return FetchedResource(data: Data(record.utf8), mimeType: "application/json", textEncodingName: nil, finalURL: url, statusCode: 200)
            }
            return FetchedResource(data: Data("<title>Just a moment...</title>".utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url, statusCode: 403)
        }
        let link = URL(string: "https://dl.acm.org/doi/epdf/10.1145/3799885.3816014")!
        let page = PageContext(excerpt: "Fast Builds at Scale Ann Lee Bo Chen 1 Introduction", meta: ["og:site_name": "ACM Digital Library"])
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .link, url: link, pageContext: page))
        #expect(extraction.title == "Fast Builds at Scale")
        #expect(extraction.typedFields?.article?.author == "Ann Lee, Bo Chen")
        #expect(extraction.typedFields?.article?.abstract == "We make builds fast.")
        #expect(extraction.typedFields?.article?.venue == "ICSE '27")
        #expect(fetcher.requests.filter { $0.host() == "api.crossref.org" }.count == 1)
    }

    /// A page Safari showed that names its authors and abstract asks no one.
    @Test func aSafariPageThatSaysItAllIsNotLookedUp() async throws {
        let fetcher = FakeFetcher { url in
            Issue.record("fetched \(url)")
            throw URLError(.badURL)
        }
        let page = PageContext(excerpt: "Text", meta: [
            "citation_title": "Fast Builds", "citation_author": "Lee, Ann", "citation_abstract": "We make builds fast.",
            "citation_doi": "10.1145/3799885.3816014",
        ])
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil).extract(ExtractionInput(
            kind: .link, url: URL(string: "https://dl.acm.org/doi/10.1145/3799885.3816014")!, pageContext: page
        ))
        #expect(extraction.typedFields?.article?.abstract == "We make builds fast.")
    }
}
