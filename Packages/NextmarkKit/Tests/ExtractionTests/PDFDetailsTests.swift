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
#if canImport(PDFKit)
import PDFKit
#endif

/// What a PDF says of itself: its XMP packet, its Subject and Keywords, and the titles and
/// authors tools fill in on their own (Docs/release_1.1.0.md §2.4, A1–A2).
struct PDFDetailsTests {
    static let packet = """
    <?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?>
    <x:xmpmeta xmlns:x="adobe:ns:meta/">
     <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
      <rdf:Description rdf:about="" xmlns:pdfx="http://ns.adobe.com/pdfx/1.3/" pdfx:doi="10.1016/j.jhydrol.2022.128123">
      </rdf:Description>
      <rdf:Description rdf:about="" xmlns:d="http://purl.org/dc/elements/1.1/"
          xmlns:prism="http://prismstandard.org/namespaces/basic/2.0/" xmlns:pdf="http://ns.adobe.com/pdf/1.3/">
       <d:title><rdf:Alt><rdf:li xml:lang="en">Wrong one</rdf:li><rdf:li xml:lang="x-default">Groundwater recharge &amp; drought</rdf:li></rdf:Alt></d:title>
       <d:creator><rdf:Seq><rdf:li>Ann Lee</rdf:li><rdf:li>Chen, Bo</rdf:li></rdf:Seq></d:creator>
       <d:description><rdf:Alt><rdf:li xml:lang="x-default">Journal of Hydrology, 612 (2022) 128123. doi:10.1016/j.jhydrol.2022.128123</rdf:li></rdf:Alt></d:description>
       <d:subject><rdf:Bag><rdf:li>Recharge</rdf:li><rdf:li>Drought</rdf:li></rdf:Bag></d:subject>
       <pdf:Keywords>Keywords: Aquifers; drought</pdf:Keywords>
       <prism:publicationName>Journal of Hydrology</prism:publicationName>
       <prism:coverDate>2022-11-01</prism:coverDate>
      </rdf:Description>
     </rdf:RDF>
    </x:xmpmeta>
    <?xpacket end="w"?>
    """

    @Test func theXMPPacketIsReadWhateverItsPrefixes() throws {
        let xmp = try #require(PDFXMP.fields(fromXML: Data(Self.packet.utf8)))
        #expect(xmp.title == "Groundwater recharge & drought")
        #expect(xmp.creators == ["Ann Lee", "Chen, Bo"])
        #expect(xmp.doi == "10.1016/j.jhydrol.2022.128123")
        #expect(xmp.venue == "Journal of Hydrology")
        #expect(xmp.keywords == ["Recharge", "Drought", "Keywords: Aquifers; drought"])
        #expect(xmp.date != nil)
    }

    @Test func aPacketMakesAPaperXMPFirst() throws {
        let xmp = try #require(PDFXMP.fields(fromXML: Data(Self.packet.utf8)))
        let info = PDFDetails.Info(title: "Microsoft Word - final.docx", author: "Administrator", keywords: ["hydrology"])
        let details = PDFDetails.combining(info: info, xmp: xmp)
        let article = try #require(details.article)
        #expect(article.headline == "Groundwater recharge & drought")
        #expect(article.author == "Ann Lee, Bo Chen")
        #expect(article.doi == "10.1016/j.jhydrol.2022.128123")
        #expect(article.venue == "Journal of Hydrology")
        #expect(article.keywords == ["Recharge", "Drought", "Aquifers", "hydrology"])
        // A citation isn't an abstract or a description.
        #expect(article.abstract == nil)
        #expect(details.description == nil)
        #expect(details.publicationDate == xmp.date)
    }

    @Test func aSubjectThatCitesThePaperGivesItsJournalAndDOI() throws {
        let elsevier = PDFDetails.combining(info: .init(
            title: "Groundwater recharge", subject: "Journal of Hydrology, 612 (2022) 128123. doi:10.1016/j.jhydrol.2022.128123"
        ), xmp: nil)
        #expect(elsevier.article?.venue == "Journal of Hydrology")
        #expect(elsevier.article?.doi == "10.1016/j.jhydrol.2022.128123")

        let ieee = PDFDetails.combining(info: .init(
            title: "Fast tests", subject: "IEEE Transactions on Software Engineering;2021;47;3;10.1109/TSE.2019.2911234"
        ), xmp: nil)
        #expect(ieee.article?.venue == "IEEE Transactions on Software Engineering")
        #expect(ieee.article?.doi == "10.1109/TSE.2019.2911234")
    }

    @Test func aSubjectInSentencesIsAPapersAbstractOrADocumentsDescription() throws {
        let summary = "We show that recharge falls by a third in long droughts. Wells near rivers recover first."
        let paper = PDFDetails.combining(info: .init(title: "Recharge in droughts", subject: summary), xmp: .init(doi: "10.1016/abc"))
        #expect(paper.article?.abstract == summary)
        #expect(paper.description == nil)

        let manual = PDFDetails.combining(info: .init(title: "Dishwasher manual", subject: "How to install, use and clean your new dishwasher safely."), xmp: nil)
        #expect(manual.article?.headline == "Dishwasher manual")
        #expect(manual.article?.isPaper == false)
        #expect(manual.description == "How to install, use and clean your new dishwasher safely.")

        // A report's Subject with a year isn't a journal.
        let report = PDFDetails.combining(info: .init(title: "Results", subject: "Annual Report, 2021"), xmp: nil)
        #expect(report.article?.venue == nil)
        #expect(report.article?.isPaper == false)

        // A label isn't prose.
        let labelled = PDFDetails.combining(info: .init(title: "Q3 report", subject: "Finance"), xmp: nil)
        #expect(labelled.description == nil)
    }

    @Test func toolsOwnTitlesAndAuthorsAreDropped() {
        for title in ["main.dvi", "paper.tex", "Layout 1", "PowerPoint Presentation", "Untitled-3", "Microsoft PowerPoint - deck",
                      "10.1016/j.jhydrol.2022.128123", "JHYDROL-D-22-01234", "pone.0123456", "ab"] {
            #expect(PDFMetadataTitle.isPlaceholder(title), "\(title)")
        }
        for title in ["COVID-19", "GPT-4 Technical Report", "成年人的依恋关系", "Attention Is All You Need", "日记"] {
            #expect(!PDFMetadataTitle.isPlaceholder(title), "\(title)")
        }
        let details = PDFDetails.combining(info: .init(title: "Layout 1", author: "Microsoft Office User"), xmp: nil)
        #expect(details.article == nil)
    }

    @Test func anAuthorFieldIsSplitIntoItsPeople() {
        func authors(_ value: String) -> String? { PDFDetails.combining(info: .init(author: value), xmp: nil).article?.author }
        #expect(authors("Ann Lee; Bo Chen") == "Ann Lee, Bo Chen")
        #expect(authors("Ann Lee and Bo Chen & Cai Wu") == "Ann Lee, Bo Chen, Cai Wu")
        #expect(authors("Ann Lee, Bo Chen, Cai Wu") == "Ann Lee, Bo Chen, Cai Wu")
        #expect(authors("Lee, Ann") == "Ann Lee")
        #expect(authors("Owner") == nil)
    }

    @Test func keywordsAreSplitLabelledAndKeptOnce() {
        #expect(ArticleTags.keywords(from: ["Index Terms—Deep learning, vision", "deep learning"]) == ["Deep learning", "vision"])
        #expect(ArticleTags.keywords(from: ["关键词：依恋；成年人"]) == ["依恋", "成年人"])
        #expect(ArticleTags.keywords(from: ["Keywording tools"]) == ["Keywording tools"])
        #expect(ArticleTags.keywords(from: []) == nil)
        #expect(ArticleTags.keywords(from: (1...30).map { "term \($0)" })?.count == 20)
    }

    @Test func aPapersPageKeywordsAreKeptAStorysAreNot() {
        let paper = ArticleTags.article(from: [
            "citation_title": ["Recharge"], "citation_author": ["Lee, Ann"], "citation_keywords": ["drought; aquifers"],
        ], description: nil, siteName: nil)
        #expect(paper?.keywords == ["drought", "aquifers"])
        let story = ArticleTags.article(from: [
            "og:type": ["article"], "author": ["Ann Lee"], "dc.subject": ["news, deals"],
        ], description: nil, siteName: nil)
        #expect(story?.keywords == nil)
    }

    @Test func aBrokenOrHugePacketIsIgnored() {
        #expect(PDFXMP.fields(fromXML: Data("<x:xmpmeta><rdf:RDF".utf8)) == nil)
        #expect(PDFXMP.fields(fromXML: Data(count: PDFXMP.maxBytes + 1)) == nil)
        #expect(PDFXMP.fields(fromXML: Data()) == nil)
    }

    #if canImport(PDFKit)
    /// A PDF written with an info dictionary and an XMP packet, as a publisher's would be.
    static func pdf(info: [CFString: String], packet: String?) throws -> Data {
        let data = NSMutableData()
        let consumer = try #require(CGDataConsumer(data: data as CFMutableData))
        var box = CGRect(x: 0, y: 0, width: 200, height: 200)
        let auxiliary = Dictionary(uniqueKeysWithValues: info.map { ($0.key as String, $0.value) })
        let context = try #require(CGContext(consumer: consumer, mediaBox: &box, auxiliary as CFDictionary))
        if let packet { context.addDocumentMetadata(Data(packet.utf8) as CFData) }
        context.beginPDFPage(nil)
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

    @Test func aPublishersPDFIsReadWholeFromItsFile() throws {
        let data = try Self.pdf(info: [kCGPDFContextTitle: "Microsoft Word - v7.docx", kCGPDFContextAuthor: "Administrator"],
                                packet: Self.packet)
        let details = PDFMetadata.details(from: data)
        let article = try #require(details.article)
        #expect(article.headline == "Groundwater recharge & drought")
        #expect(article.author == "Ann Lee, Bo Chen")
        #expect(article.doi == "10.1016/j.jhydrol.2022.128123")
        // On the web the file's creation date isn't the paper's; the date it says it appeared is.
        let web = try #require(ItemExtractor.pdfDetails(data: data))
        #expect(web.article?.publishedAt == details.publicationDate)
    }

    @Test func aPDFWithoutAPacketReadsItsSubjectAndKeywords() throws {
        let data = try Self.pdf(info: [
            kCGPDFContextTitle: "Recharge in droughts", kCGPDFContextAuthor: "Ann Lee; Bo Chen",
            kCGPDFContextSubject: "Journal of Hydrology, 612 (2022) 128123. doi:10.1016/j.jhydrol.2022.128123",
            kCGPDFContextKeywords: "recharge, drought",
        ], packet: nil)
        let article = try #require(PDFMetadata.details(from: data).article)
        #expect(article.author == "Ann Lee, Bo Chen")
        #expect(article.venue == "Journal of Hydrology")
        #expect(article.doi == "10.1016/j.jhydrol.2022.128123")
        #expect(article.keywords == ["recharge", "drought"])
    }
    #endif
}
