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

struct ItemExtractorTests {
    @Test func fetchesAndParsesALink() async throws {
        let fetcher = FakeFetcher.html(Fixtures.productPage)
        let extractor = ItemExtractor(fetcher: fetcher, imageAnalyzer: nil)

        let extraction = try await extractor.extract(ExtractionInput(kind: .link, url: Fixtures.pageURL))

        #expect(fetcher.requests == [Fixtures.pageURL])
        #expect(extraction.title == "Aeron Chair")
        #expect(extraction.siteName == "Herman Miller")
        #expect(extraction.contentText?.contains("Twelve-year warranty.") == true)
        #expect(extraction.structured?.kind == .product)
        #expect(extraction.structured?.fields.product?.price == 1395)
    }

    @Test func usesSafarisCaptureWithoutFetching() async throws {
        let fetcher = FakeFetcher.html("<p>should not be fetched</p>")
        let page = PageContext(language: "ja", excerpt: "Members-only article text", jsonLD: [#"{"@type":"Recipe","name":"Oden"}"#])
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .link, url: Fixtures.pageURL, pageContext: page))

        #expect(fetcher.requests.isEmpty)
        #expect(extraction.contentText == "Members-only article text")
        #expect(extraction.language == "ja")
        #expect(extraction.structured?.kind == .recipe)
    }

    @Test func offlineIsRetryable() async {
        let fetcher = FakeFetcher { _ in throw URLError(.notConnectedToInternet) }
        await #expect(throws: ExtractionError.self) {
            try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil).extract(ExtractionInput(kind: .link, url: Fixtures.pageURL))
        }
    }

    @Test func serverErrorsAreRetryableButMissingPagesAreNot() async throws {
        await #expect(throws: ExtractionError.self) {
            try await ItemExtractor(fetcher: FakeFetcher.html("busy", status: 503), imageAnalyzer: nil)
                .extract(ExtractionInput(kind: .link, url: Fixtures.pageURL))
        }
        let missing = try await ItemExtractor(fetcher: FakeFetcher.html("gone", status: 404), imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .link, url: Fixtures.pageURL))
        #expect(missing == Extraction())
    }

    /// A PDF's link that turns Laterwise away, or answers with a sign-in or a code page
    /// instead of the PDF (a ticket's): the item asks the person to get it signed in.
    @Test func aPDFsLinkBehindASignInAsksForIt() async throws {
        let ticket = URL(string: "https://tickets.example/2026-10-27-rmPWYm9Nt.pdf")!
        let refused = try await ItemExtractor(fetcher: FakeFetcher.html("Forbidden", status: 403), imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .link, url: ticket))
        #expect(refused.pdfNeedsSignIn)
        #expect(refused.typedFields?.pdfNeedsSignIn == true)
        #expect(refused.title == nil)
        #expect(refused.siteName == "tickets.example")

        let page = "<html><head><title>Enter your PIN</title></head><body><p>Enter the PIN from your booking email.</p></body></html>"
        let asked = try await ItemExtractor(fetcher: FakeFetcher.html(page), imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .link, url: ticket))
        #expect(asked.pdfNeedsSignIn)
        #expect(asked.title == nil)
        #expect(asked.contentText == nil)

        // Any other page that turns Laterwise away isn't a PDF to get.
        let other = try await ItemExtractor(fetcher: FakeFetcher.html("Forbidden", status: 403), imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .link, url: Fixtures.pageURL))
        #expect(!other.pdfNeedsSignIn)
        #expect(other.typedFields == nil)
    }

    @Test func textAndNotesNeedNoExtraction() async throws {
        let fetcher = FakeFetcher.html("")
        let extraction = try await ItemExtractor(fetcher: fetcher, imageAnalyzer: nil).extract(ExtractionInput(kind: .text))
        #expect(extraction == Extraction())
        #expect(fetcher.requests.isEmpty)
    }

    @Test func readsPlainTextFiles() async throws {
        let directory = try Fixtures.temporaryDirectory()
        let file = directory.appending(path: "notes.txt")
        try Data("  Packing list: passport, adapter  \n".utf8).write(to: file)
        let extraction = try await ItemExtractor(fetcher: FakeFetcher.html(""), imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .file, files: [LocalFile(url: file, contentType: "public.plain-text")]))
        #expect(extraction.contentText == "Packing list: passport, adapter")
    }

    #if canImport(PDFKit)
    @Test func extractsPDFText() async throws {
        let directory = try Fixtures.temporaryDirectory()
        let file = directory.appending(path: "itinerary.pdf")
        try Fixtures.makePDF(text: "Laterwise itinerary Kyoto", at: file)
        let extraction = try await ItemExtractor(fetcher: FakeFetcher.html(""), imageAnalyzer: nil)
            .extract(ExtractionInput(kind: .pdf, files: [LocalFile(url: file, contentType: "com.adobe.pdf")]))
        #expect(extraction.contentText?.contains("Laterwise itinerary Kyoto") == true)
    }

    /// A ticket's link turns away a fetch without the person's sign-in: the PDF Safari
    /// fetched, kept with the link, is read instead.
    @Test func aLinkKeptWithItsPDFIsReadFromTheFile() async throws {
        let directory = try Fixtures.temporaryDirectory()
        let file = directory.appending(path: "2026-10-23-ticket.pdf")
        try Fixtures.makePDF(text: "Laterwise itinerary Kyoto", at: file)
        let extraction = try await ItemExtractor(fetcher: FakeFetcher.html("Sign in", status: 403), imageAnalyzer: nil)
            .extract(ExtractionInput(
                kind: .link, url: URL(string: "https://tickets.example/2026-10-23-ticket.pdf"),
                files: [LocalFile(url: file, contentType: "com.adobe.pdf")]
            ))
        #expect(extraction.contentText?.contains("Laterwise itinerary Kyoto") == true)
        // The PDF is here: no sign-in to ask for.
        #expect(!extraction.pdfNeedsSignIn)
        #expect(extraction.typedFields?.pdfNeedsSignIn == nil)
    }
    #endif

    #if canImport(Vision)
    @Test func recognizesTextInImages() async throws {
        let directory = try Fixtures.temporaryDirectory()
        let file = directory.appending(path: "screenshot.png")
        try Fixtures.makePNG(text: "NEXTMARK 2026", at: file)
        let extraction = try await ItemExtractor(fetcher: FakeFetcher.html(""))
            .extract(ExtractionInput(kind: .image, files: [LocalFile(url: file, contentType: "public.png")]))
        let text = try #require(extraction.ocrText)
        #expect(text.uppercased().contains("NEXTMARK"))
    }
    #endif
}
