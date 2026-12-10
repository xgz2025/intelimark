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
import UniformTypeIdentifiers
import Model

/// A file belonging to the item (its original attachment).
public struct LocalFile: Sendable, Equatable {
    public var url: URL
    public var contentType: String

    public init(url: URL, contentType: String) {
        self.url = url
        self.contentType = contentType
    }
}

public struct ExtractionInput: Sendable, Equatable {
    public var kind: ItemKind
    public var url: URL?
    public var pageContext: PageContext?
    public var files: [LocalFile]
    /// A book scan's pages as read on the device (`BookTranscript`), kept beside its PDF.
    public var transcript: URL?
    /// The text shared with the item: a shopping app's "Wool Coat – $89.99 https://…".
    public var text: String?
    /// When it was saved: a boarding pass barcode's day is placed in the year around it.
    public var capturedAt: Date?
    /// The page as Safari showed it, kept for its reading copy: what it says first, where
    /// its tags don't describe it.
    public var sourcePage: URL?
    /// Where a link's PDF, once fetched whole, is kept for its reading copy
    /// (`ReadingCopy.fetchedPDFName`), so it isn't downloaded again.
    public var keepsPDFAt: URL?

    public init(
        kind: ItemKind, url: URL? = nil, pageContext: PageContext? = nil, files: [LocalFile] = [],
        text: String? = nil, capturedAt: Date? = nil, transcript: URL? = nil, sourcePage: URL? = nil,
        keepsPDFAt: URL? = nil
    ) {
        self.sourcePage = sourcePage
        self.keepsPDFAt = keepsPDFAt
        self.kind = kind
        self.url = url
        self.pageContext = pageContext
        self.files = files
        self.transcript = transcript
        self.text = text
        self.capturedAt = capturedAt
    }
}

public enum ExtractionError: Error, Equatable {
    /// Worth retrying later: offline, timed out, server busy.
    case temporarilyUnavailable(String)
}

/// The Extract stage (PRD U1, Docs/architecture.md §5.2): facts from the item's
/// source — link metadata, readable text, schema.org data, PDF text, OCR — with
/// no model involved. Throws only for failures worth retrying; anything else
/// returns whatever could be extracted, so enrichment never stalls.
public struct ItemExtractor: Sendable {
    static let maxPlainTextCharacters = 20_000

    /// What fetches its pages; reading copies fetch through it too.
    public let fetcher: any PageFetcher
    private let imageAnalyzer: (any ImageAnalyzing)?
    private let placeNamer: (any PlaceNaming)?

    public init(
        fetcher: any PageFetcher = URLSessionPageFetcher(),
        imageAnalyzer: (any ImageAnalyzing)? = ItemExtractor.defaultImageAnalyzer,
        placeNamer: (any PlaceNaming)? = ItemExtractor.defaultPlaceNamer
    ) {
        self.fetcher = fetcher
        self.imageAnalyzer = imageAnalyzer
        self.placeNamer = placeNamer
    }

    public static var defaultPlaceNamer: (any PlaceNaming)? {
        #if canImport(MapKit)
        return MapKitPlaceNamer()
        #else
        return nil
        #endif
    }

    public static var defaultImageAnalyzer: (any ImageAnalyzing)? {
        #if canImport(Vision)
        return VisionImageAnalyzer()
        #else
        return nil
        #endif
    }

    public func extract(_ input: ExtractionInput) async throws -> Extraction {
        switch input.kind {
        case .link:
            // A link saved with its PDF, as Safari fetched it, signed in (a ticket's): an
            // e-ticket or itinerary is read from the file, which the app's own fetch of the
            // link may be turned away from; and the file stands in where the link gives nothing.
            let pdf = input.files.first { UTType($0.contentType)?.conforms(to: .pdf) == true }
            var fromFile: Extraction?
            if let pdf { fromFile = try await extractFile(pdf, reference: input.capturedAt ?? Date()) }
            if let fromFile, fromFile.structured?.kind == .travel { return fromFile }
            var fromLink = Self.inShopCurrency(Self.addingSharedPrice(try await extractLink(input), input: input), url: input.url)
            // A Shopify shop's variant, picked on its page: its own price and picture.
            fromLink = await withShopifyVariant(fromLink, url: input.url)
            // Saved from Safari after another variant was picked, with the page's data still the first one's.
            fromLink = await withChosenVariant(fromLink, input: input)
            // The variant as Safari saw it chosen (Amazon's), or as a shop's app named it.
            fromLink = Self.withVariant(input.pageContext?.meta?["laterwise:variant"].flatMap { ProductVariant.joined([$0]) }, fromLink)
            fromLink = Self.withSharedVariant(fromLink, input: input)
            // A paper's web page that names neither its authors nor its abstract (arXiv's
            // HTML, a publisher's reader as Safari showed it).
            fromLink = await withPaperPage(fromLink, input: input)
            // The PDF is here already: no sign-in needed for it.
            if pdf != nil { fromLink.pdfNeedsSignIn = false }
            if let fromFile, fromLink.title == nil, fromLink.contentText == nil, fromLink.structured == nil { return fromFile }
            return fromLink
        case .image, .pdf, .file:
            guard let file = input.files.first else { return Extraction() }
            // A book scan: its text as read when it was scanned, every page, not read back from the PDF.
            if input.kind == .pdf, let transcript = Self.transcript(at: input.transcript) {
                // In paragraphs, its words made whole and its running heads left out.
                #if canImport(UIKit) || canImport(AppKit)
                let laidOut = await PageTextLayout.checkedLayout(of: transcript).text
                #else
                let laidOut = PageTextLayout.layout(of: transcript).text
                #endif
                let text = laidOut.isEmpty ? transcript.text : laidOut
                return Extraction(contentText: text, fileFields: Self.pdfFields(url: file.url).map { TypedFields(article: $0) })
            }
            return try await extractFile(file, reference: input.capturedAt ?? Date())
        case .text, .note, .email, .aiSession:
            return Extraction()
        }
    }

    // MARK: Links

    private func extractLink(_ input: ExtractionInput) async throws -> Extraction {
        // Safari already captured the page as the user saw it — including pages behind
        // a login, which a fresh fetch can't see. Use that and stay off the network.
        // Not a PDF's: Safari's PDF viewer is no page, and its words aren't the file's.
        if Self.readsSafariPage(input), let page = input.pageContext {
            let tags = page.meta ?? [:]
            // Named and pictured, without an "og:title" or "og:image", by the name and the
            // picture the page shows (Amazon's).
            let picture = [tags["og:image"], tags["laterwise:image"]].lazy.compactMap { $0 }.first { !PageText.isLogoImage($0) }
                .map { PageText.secureImage($0) }
            let tagged = ProductPage.product(
                tags: tags, title: tags["laterwise:name"], description: tags["og:description"], imageURL: picture,
                siteName: tags["og:site_name"]
            )
            let stated = tags["description"] ?? tags["og:description"] ?? tags["twitter:description"]
            // A page that doesn't describe itself: what it says first, from the page as shown.
            let description = stated ?? Self.lead(ofPageAt: input.sourcePage, url: input.url)
            let article = ArticleTags.article(
                from: tags.mapValues { [$0] }, description: stated, siteName: tags["og:site_name"]
            )
            return Extraction(
                siteName: tags["og:site_name"],
                language: page.language,
                canonicalURL: page.canonicalURL,
                heroImageURL: picture.flatMap { URL(string: $0) },
                contentText: page.excerpt.map(PageText.withoutFurniture),
                structured: Self.withArticle(ProductPage.withDeal(ProductPage.described(
                    ProductPage.complete(SchemaOrg.structuredData(fromJSONLD: page.jsonLD, page: input.url), with: tagged), by: description
                ), in: page.excerpt), article),
                pageDescription: description
            )
        }
        guard let url = input.url, url.scheme == "http" || url.scheme == "https" else { return Extraction() }

        // A paper's PDF (arXiv's, a publisher's): its own page says who wrote it, where it
        // appeared and what it found. The link saved stays the PDF's.
        if !PaperLink.isWebPage(url), let landing = PaperLink.landingPage(for: url) {
            if let resource = try? await fetcher.fetch(landing), (200..<300).contains(resource.statusCode),
               (resource.mimeType ?? "text/html").contains("html"), let html = resource.text {
                var extraction = Self.extraction(fromHTML: html, baseURL: resource.finalURL)
                if var article = extraction.typedFields?.article {
                    // A page that names the paper but not its authors or abstract (IEEE's,
                    // drawn by its scripts): the rest from its DOI.
                    if article.author == nil || article.abstract == nil,
                       let doi = article.doi ?? ArticleTags.doi(fromPage: html),
                       let found = await crossrefArticle(doi: doi),
                       article.doi != nil || Crossref.sameTitle(found.headline, article.headline ?? extraction.title) {
                        article = article.filling(from: found)
                        extraction.structured = Self.withArticle(extraction.structured, article)
                        extraction.title = extraction.title ?? found.headline
                    }
                    extraction.canonicalURL = url
                    return extraction
                }
            }
            // The publisher's page turns apps away (ACM's, Wiley's): the paper by the DOI its link spells out.
            if let doi = PaperLink.doi(in: url), let found = await crossrefArticle(doi: doi) {
                return Extraction(
                    title: found.headline, siteName: Self.siteName(of: url), canonicalURL: url,
                    structured: StructuredData(kind: .article, fields: TypedFields(article: found))
                )
            }
        }

        let resource: FetchedResource
        do {
            resource = try await fetcher.fetch(url)
        } catch let error as URLError where error.code == .cancelled || Task.isCancelled {
            // Stopped, not failed: the job runs again later.
            throw CancellationError()
        } catch let error as URLError where error.code == .networkConnectionLost && ProductPage.isShop(url) {
            // A shop that drops every request not from a browser (Best Buy): its rendered
            // page, read next, is what a browser gets.
            return Extraction()
        } catch let error as URLError where Self.isTransient(error) {
            throw ExtractionError.temporarilyUnavailable(error.localizedDescription)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return Extraction()
        }
        if resource.statusCode == 429 || (500..<600).contains(resource.statusCode) {
            throw ExtractionError.temporarilyUnavailable("HTTP \(resource.statusCode)")
        }
        let isPDFLink = PDFLink.isPDF(url)
        // A PDF's link that turns Laterwise away (a ticket's, a journal's): the person gets
        // the PDF once in the built-in browser, signed in, or with the code the site asks for.
        if isPDFLink, [401, 403].contains(resource.statusCode) {
            return Extraction(siteName: Self.siteName(of: resource.finalURL), pdfNeedsSignIn: true)
        }
        guard (200..<300).contains(resource.statusCode) else { return Extraction() }

        let mimeType = resource.mimeType ?? "text/html"
        if mimeType.contains("pdf") || resource.data.starts(with: Self.pdfMagic) {
            // Whole (not cut at the most a document is fetched to): kept for its copy.
            if let destination = input.keepsPDFAt, resource.data.starts(with: Self.pdfMagic),
               resource.data.count < URLSessionPageFetcher.maxDocumentBytes {
                try? FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? resource.data.write(to: destination, options: .atomic)
            }
            // A PDF on the web: an e-ticket or itinerary is a trip, as a PDF file is (a
            // ticket's link from an airline's email); else its own title and author.
            let text = Self.pdfText(data: resource.data)
            // A PDF that's a picture of its pages (a scanned ticket, an itinerary saved as an
            // image) has no words of its own: its pages are read as pictures, on the device.
            var pictured: ImageAnalysis?
            if !Self.hasWords(text) { pictured = try await readPictures(ofPDF: Thumbnailer.pageImages(ofPDF: resource.data)) }
            let picturedAs = pictured.flatMap { Self.structured(fromPicture: $0, reference: input.capturedAt ?? Date()) }
            Self.logPicture(pictured, readAs: picturedAs)
            if let pictured, let structured = picturedAs {
                return Extraction(ocrText: pictured.text, barcodes: pictured.barcodes, structured: structured)
            }
            if let trip = text.flatMap({ TravelText.parse($0, reference: input.capturedAt ?? Date()) }) {
                return Extraction(contentText: text, structured: StructuredData(kind: .travel, fields: TypedFields(trip: trip)))
            }
            // A show's, a concert's or a game's e-ticket.
            if let ticket = text.flatMap({ ShowText.parse($0, reference: input.capturedAt ?? Date()) }) {
                return Extraction(contentText: text, structured: StructuredData(kind: .ticket, fields: TypedFields(ticket: ticket)))
            }
            let details = Self.pdfDetails(data: resource.data)
            var article = details?.article
            // A paper whose file doesn't say who wrote it or what it found: by its DOI, from the
            // file or its first page, what Crossref says of it, ahead of the file's own.
            if article?.author == nil || article?.abstract == nil,
               let doi = article?.doi ?? text.flatMap({ ArticleTags.doi(from: String($0.prefix(4000))) }),
               let found = await crossrefArticle(doi: doi),
               article?.doi != nil || Self.isOwnRecord(found, title: article?.headline, text: text) {
                article = found.filling(from: article)
            }
            return Extraction(
                title: article?.headline, contentText: text, ocrText: pictured?.text,
                structured: article.map { StructuredData(kind: .article, fields: TypedFields(article: $0)) },
                pageDescription: details?.description
            )
        }
        if mimeType.hasPrefix("image/"), let analyzer = imageAnalyzer {
            let data = resource.data
            let analysis = try await Self.analyzeWithinLimit { try await analyzer.analyze(imageData: data) }
            return Extraction(ocrText: analysis?.text, imageLabels: analysis?.labels ?? [], barcodes: analysis?.barcodes ?? [])
        }
        guard mimeType.contains("html") || mimeType.hasPrefix("text/"), let html = resource.text else {
            return Extraction()
        }
        var extraction = Self.extraction(fromHTML: html, baseURL: resource.finalURL)
        // The shade a shop's app shared (Sephora's link is the same for every one): its own.
        extraction = ShopVariant.choosing(sharedIn: input.text, html: html, page: resource.finalURL, extraction: extraction)
        // A page instead of the PDF: a sign-in, or a code to enter. What a paper's own page
        // says of it (a journal's, for people not signed in) is kept; a sign-in page's words
        // say nothing of the PDF.
        if isPDFLink {
            if extraction.typedFields?.article == nil {
                extraction = Extraction(siteName: extraction.siteName ?? Self.siteName(of: resource.finalURL))
            }
            extraction.pdfNeedsSignIn = true
        }
        return extraction
    }

    /// A site's name by its address, for an item the site said nothing of ("keyflight.io").
    static func siteName(of url: URL) -> String? {
        guard let host = url.host()?.lowercased() else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    public static func extraction(fromHTML html: String, baseURL: URL) -> Extraction {
        let metadata = HTMLParser.metadata(from: html, baseURL: baseURL)
        var tags = metadata.productTags
        // No tag states it: the price the shop keeps in the page's scripts.
        if ProductPage.isShop(baseURL), let embedded = ProductPage.embeddedPrice(inHTML: html, host: baseURL.host()) {
            tags["laterwise:price"] = String(embedded.price)
            tags["laterwise:pricesource"] = "selector"
            if let currency = embedded.currency { tags["laterwise:currency"] = currency }
        }
        // A sign-in or robot-check page says nothing about what was saved.
        if PageText.isGate(title: metadata.title) {
            return Extraction(siteName: metadata.siteName)
        }
        // The shop's description of itself (its home page's) says nothing of the item. A
        // page that doesn't describe itself (a paper's HTML, many blogs): what it says first.
        let stated = metadata.description.flatMap { PageText.isShopBlurb($0) ? nil : $0 }
        let description = stated ?? (ProductPage.isShop(baseURL) ? nil : ReaderHTML.lead(fromHTML: html))
        let tagged = ProductPage.product(
            tags: tags, title: metadata.title, description: description,
            imageURL: metadata.imageURL?.absoluteString, siteName: metadata.siteName
        )
        // A shop's page that shows the product only to signed-in people: its title and
        // description are the shop's (Pinduoduo's "拼多多"), not the product's.
        if ProductPage.isShop(baseURL), ProductPage.namesOnlyTheShop(metadata.title), tagged?.price == nil,
           SchemaOrg.structuredData(fromJSONLD: metadata.jsonLD) == nil {
            // The shop's name, not its slogan ("京东(JD.COM)-正品低价…").
            let shop = metadata.title?.split(whereSeparator: { "|-–—·:：_".contains($0) }).first
                .map { $0.trimmingCharacters(in: .whitespaces) }
            return Extraction(siteName: metadata.siteName ?? shop)
        }
        let words = ReadableText.extract(fromHTML: html)
        // A paper's abstract is only what its page states: not its first sentences.
        let article = ArticleTags.article(from: metadata.articleTags, description: stated, siteName: metadata.siteName)
        let extraction = Extraction(
            // A paper's title with its math in symbols, as its headline has it.
            // The headline the page shows, where its title is one for search engines.
            title: article?.isPaper == true
                ? metadata.title.map(MathText.unicode)
                : tagged != nil || ProductPage.isShop(baseURL)
                    ? metadata.title
                    : PageHeadline.title(pageTitle: metadata.title, headline: Self.headline(inHTML: html), siteName: metadata.siteName),
            siteName: metadata.siteName,
            language: metadata.language,
            // Where the page says it lives, else where the request ended up (a short link's
            // real address). Not another variant's: Amazon names its main one as every
            // variant's page, and a short link from its app leads to the one chosen.
            canonicalURL: ShopLink.namesAnotherVariant(canonical: metadata.canonicalURL, page: baseURL)
                ? baseURL : metadata.canonicalURL ?? baseURL,
            // Not the shop's logo (Pinduoduo shares its own, not the product's).
            heroImageURL: metadata.imageURL.flatMap {
                PageText.isLogoImage($0.absoluteString) || ShopLink.sharesItsLogo(baseURL) ? nil : $0
            },
            contentText: words ?? description,
            structured: Self.withArticle(ProductPage.withDeal(ProductPage.described(
                ProductPage.complete(SchemaOrg.structuredData(fromJSONLD: metadata.jsonLD, page: baseURL), with: tagged), by: description
            ), in: words), article),
            pageDescription: description
        )
        // Amazon's page names the variant chosen only beside its choices.
        guard baseURL.host()?.lowercased().contains("amazon.") == true else { return extraction }
        return withVariant(AmazonVariant.selected(inHTML: html), extraction)
    }

    /// The page's top heading, its article's where it has one: the headline it shows.
    static func headline(inHTML html: String) -> String? {
        let start = html.range(of: "<article", options: .caseInsensitive)?.lowerBound ?? html.startIndex
        guard let match = html[start...].firstMatch(of: /(?is)<h1\b[^>]*>(.*?)<\/h1>/)
            ?? html.firstMatch(of: /(?is)<h1\b[^>]*>(.*?)<\/h1>/)
        else { return nil }
        let text = HTMLText.collapseWhitespace(HTMLText.decodeEntities(String(match.output.1).replacing(/<[^>]*>/, with: " ")))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// The product's variant, where nothing named it yet.
    static func withVariant(_ variant: String?, _ extraction: Extraction) -> Extraction {
        guard let variant, extraction.structured?.kind == .product, var product = extraction.structured?.fields.product,
              product.variant == nil
        else { return extraction }
        product.variant = variant
        var result = extraction
        result.structured?.fields.product = product
        return result
    }

    /// The variant a shop's app named in the words it shared beside its link, where the
    /// page said none: Sephora's app ("… Vitamin C - Berry"), whose page turns Laterwise
    /// away. Only Sephora's: elsewhere a name's last " - " part is seldom a variant.
    static func withSharedVariant(_ extraction: Extraction, input: ExtractionInput) -> Extraction {
        guard let host = (extraction.canonicalURL ?? input.url)?.host()?.lowercased(),
              host.hasPrefix("sephora.") || host.contains(".sephora."),
              let name = SharedText.productName(in: input.text), let part = SharedText.variantPart(of: name)?.variant
        else { return extraction }
        return withVariant(ProductVariant.joined([part]), extraction)
    }

    /// "¥" on a Japanese shop's page is yen, on a Chinese shop's yuan, whatever the
    /// words around it suggested (`ShopLink.currency`).
    static func inShopCurrency(_ extraction: Extraction, url: URL?) -> Extraction {
        guard var product = extraction.structured?.fields.product, extraction.structured?.kind == .product else { return extraction }
        let shop = extraction.canonicalURL ?? url
        let currency = ShopLink.currency(product.currency, at: shop)
        guard currency != product.currency else { return extraction }
        product.currency = currency
        var result = extraction
        result.structured?.fields.product = product
        return result
    }

    /// A shop's link whose page gave no price (it needs scripts, or a sign-in): the
    /// price in the text the shopping app shared with it.
    static func addingSharedPrice(_ extraction: Extraction, input: ExtractionInput) -> Extraction {
        guard extraction.typedFields?.product?.price == nil else { return extraction }
        // A shop's page that couldn't be read at all, shared with no words: named by its link.
        let unread = extraction.title == nil && extraction.contentText == nil && extraction.structured == nil
        guard let shared = input.text.flatMap({ ProductPage.product(sharedText: $0, url: input.url, siteName: extraction.siteName) })
            ?? (unread ? ProductPage.product(namedByLink: input.url, siteName: extraction.siteName) : nil)
        else { return extraction }
        let text = input.text ?? ""
        var result = extraction
        if var product = result.structured?.fields.product, result.structured?.kind == .product {
            product.price = product.price ?? shared.price
            product.currency = product.currency ?? shared.currency
            result.structured?.fields.product = product
        } else if result.structured == nil {
            var product = shared
            product.imageURL = extraction.heroImageURL?.absoluteString
            // A name the app gave plainly ("「…」") beats a page title (Taobao's is "淘宝").
            product.name = SharedText.title(in: text) ?? extraction.title ?? product.name
            product.description = product.description ?? extraction.pageDescription
            result.structured = StructuredData(kind: .product, fields: TypedFields(product: product))
        }
        return result
    }

    /// A page's schema.org data completed by its paper or story tags (`ArticleTags`): an
    /// article where it declares nothing else, never over a product or an event.
    static func withArticle(_ structured: StructuredData?, _ article: ArticleFields?) -> StructuredData? {
        guard let article else { return structured }
        guard var structured else { return StructuredData(kind: .article, fields: TypedFields(article: article)) }
        if structured.kind == .article || structured.kind == .document || structured.fields.article != nil {
            structured.fields.article = (structured.fields.article ?? ArticleFields()).filling(from: article)
        }
        return structured
    }

    /// "%PDF": a PDF, whatever type it's served as.
    static let pdfMagic = Data([0x25, 0x50, 0x44, 0x46])

    static func pdfDetails(data: Data) -> PDFDetails? {
        #if canImport(PDFKit)
        var details = PDFMetadata.details(from: data)
        // A PDF's creation date is the file's, not the paper's: only the date it says it appeared.
        details.article?.publishedAt = details.publicationDate
        return details
        #else
        return nil
        #endif
    }

    static func isTransient(_ error: URLError) -> Bool {
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotConnectToHost,
             .dnsLookupFailed, .internationalRoamingOff, .dataNotAllowed, .callIsActive,
             // Also what a network that isn't really online yet (a hotel Wi-Fi login) gives.
             .cannotFindHost, .secureConnectionFailed, .cannotLoadFromNetwork,
             .serverCertificateUntrusted, .serverCertificateHasUnknownRoot:
            true
        default:
            false
        }
    }

    /// A paper's fields from its own page, when it can be read.
    /// A paper's web page (arXiv's HTML, which names no authors, date or abstract in its
    /// tags): those from the paper's own page, as its PDF gets them. The page's words and
    /// link stay its own.
    /// Whether the link is read from the page Safari showed (`extractLink`), not fetched:
    /// a page with words or data, not Safari's PDF viewer.
    static func readsSafariPage(_ input: ExtractionInput) -> Bool {
        guard let page = input.pageContext, page.excerpt != nil || !page.jsonLD.isEmpty else { return false }
        return input.url?.path().lowercased().hasSuffix(".pdf") != true
    }

    /// A paper's page that names neither its authors nor its abstract: arXiv's HTML, or a
    /// publisher's reader as Safari showed it (ACM's eReader, `/doi/epdf/`). Its own page
    /// says them, else Crossref by its DOI. A link Extract fetched has been looked up already.
    private func withPaperPage(_ extraction: Extraction, input: ExtractionInput) async -> Extraction {
        guard let url = input.url, PaperLink.isWebPage(url) || Self.readsSafariPage(input) else { return extraction }
        let article = extraction.typedFields?.article
        guard article?.abstract == nil || article?.author == nil else { return extraction }
        var found: ArticleFields?
        if let landing = PaperLink.landingPage(for: url) { found = await paperArticle(at: landing) }
        if found?.author == nil || found?.abstract == nil,
           let doi = found?.doi ?? article?.doi ?? PaperLink.doi(in: url),
           let record = await crossrefArticle(doi: doi),
           found?.headline == nil || Crossref.sameTitle(record.headline, found?.headline) {
            found = found?.filling(from: record) ?? record
        }
        guard let paper = found else { return extraction }
        var merged = extraction
        merged.structured = Self.withArticle(merged.structured, paper)
        if merged.structured?.kind != .article, merged.structured?.fields.article == nil {
            merged.structured = StructuredData(kind: .article, fields: TypedFields(article: paper))
        }
        merged.title = paper.headline ?? merged.title
        return merged
    }

    /// What the page Safari showed says first, where its tags don't describe it.
    static func lead(ofPageAt file: URL?, url: URL?) -> String? {
        guard !ProductPage.isShop(url), let file, let data = try? Data(contentsOf: file),
              let html = String(data: data, encoding: .utf8)
        else { return nil }
        return ReaderHTML.lead(fromHTML: html)
    }

    /// Whether a record found by a DOI on a PDF's first page is the PDF's own paper, not one
    /// it cites: its title is the file's, or opens the first page.
    static func isOwnRecord(_ found: ArticleFields, title: String?, text: String?) -> Bool {
        if let title { return Crossref.sameTitle(found.headline, title) }
        guard let headline = found.headline, let text else { return false }
        return Crossref.sameTitle(headline, String(text.prefix(headline.count * 3 + 200)))
    }

    /// What Crossref says of a paper by its DOI (Docs/release_1.1.0.md §2.4): only the DOI is
    /// sent. Nothing when it doesn't answer, or doesn't know it.
    private func crossrefArticle(doi: String) async -> ArticleFields? {
        guard let url = Crossref.url(forDOI: doi), let resource = try? await fetcher.fetch(url),
              (200..<300).contains(resource.statusCode)
        else { return nil }
        return Crossref.article(fromJSON: resource.data)
    }

    private func paperArticle(at landing: URL) async -> ArticleFields? {
        guard let resource = try? await fetcher.fetch(landing), (200..<300).contains(resource.statusCode),
              (resource.mimeType ?? "text/html").contains("html"), let html = resource.text
        else { return nil }
        return Self.extraction(fromHTML: html, baseURL: resource.finalURL).typedFields?.article
    }

    // MARK: Files

    private func extractFile(_ file: LocalFile, reference: Date) async throws -> Extraction {
        let type = UTType(file.contentType)
        let name = file.url.lastPathComponent.lowercased()
        // Wallet passes and calendar files state exactly what, where and when.
        if type?.identifier == "com.apple.pkpass" || name.hasSuffix(".pkpass") {
            return Extraction(structured: WalletPass.read(from: file.url))
        }
        if type?.conforms(to: .calendarEvent) == true || name.hasSuffix(".ics") {
            return Extraction(structured: CalendarFile.read(from: file.url))
        }
        if type?.conforms(to: .pdf) == true {
            let text = Self.pdfText(url: file.url)
            // A PDF that's a picture of its pages: its pages read as pictures, on the device.
            var pictured: ImageAnalysis?
            if !Self.hasWords(text) { pictured = try await readPictures(ofPDF: Thumbnailer.pageImages(ofPDFAt: file.url)) }
            let picturedAs = pictured.flatMap { Self.structured(fromPicture: $0, reference: reference) }
            Self.logPicture(pictured, readAs: picturedAs)
            if let pictured, let structured = picturedAs {
                return Extraction(ocrText: pictured.text, barcodes: pictured.barcodes, structured: structured, fileFields: Self.pdfFields(url: file.url).map { TypedFields(article: $0) })
            }
            // An e-ticket or itinerary PDF is a trip; any other PDF a document.
            let trip = text.flatMap { TravelText.parse($0, reference: reference) }
            // Else a show's, a concert's or a game's e-ticket.
            let ticket = trip == nil ? text.flatMap { ShowText.parse($0, reference: reference) } : nil
            let details = Self.pdfDetails(url: file.url)
            var article = details?.article
            // An arXiv paper kept as its file (Safari on iPad shares the PDF, not its link):
            // its own page says who wrote it, where it appeared and what it found.
            if trip == nil, ticket == nil, let landing = text.flatMap(PaperLink.arXivPage(inText:)), let paper = await paperArticle(at: landing) {
                article = paper.filling(from: article)
            }
            return Extraction(
                contentText: text,
                ocrText: pictured?.text,
                barcodes: pictured?.barcodes ?? [],
                structured: trip.map { StructuredData(kind: .travel, fields: TypedFields(trip: $0)) }
                    ?? ticket.map { StructuredData(kind: .ticket, fields: TypedFields(ticket: $0)) },
                fileFields: article.map { TypedFields(article: $0) },
                pageDescription: trip == nil && ticket == nil ? details?.description : nil
            )
        }
        if DocumentText.canRead(type, fileName: name) {
            let document = DocumentText.read(file.url, type: type, limit: Self.maxPlainTextCharacters)
            return Extraction(contentText: document.text, fileFields: document.fields.map { TypedFields(article: $0) })
        }
        if type?.conforms(to: .image) == true {
            let url = file.url
            let photo = await photoFields(at: url)
            guard let analyzer = imageAnalyzer,
                  let analysis = try await Self.analyzeWithinLimit({ try await analyzer.analyze(imageAt: url) })
            else {
                return Extraction(fileFields: photo.map { TypedFields(photo: $0) })
            }
            let structured = Self.structured(fromPicture: analysis, reference: photo?.takenAt ?? reference)
            // A screenshot of a ticket or an order (12306's), as a PDF's pictured pages are.
            if structured != nil || analysis.text.map(TravelText.mayBeTravel) == true { Self.logPicture(analysis, readAs: structured) }
            return Extraction(
                ocrText: analysis.text, imageLabels: analysis.labels, barcodes: analysis.barcodes,
                structured: structured,
                fileFields: photo.map { TypedFields(photo: $0) }
            )
        }
        if type?.conforms(to: .plainText) == true || type?.conforms(to: .sourceCode) == true,
           let text = Self.textPrefix(of: file.url) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return Extraction(contentText: trimmed.isEmpty ? nil : HTMLText.truncate(trimmed, to: Self.maxPlainTextCharacters))
        }
        return Extraction()
    }

    /// What a picture is, by what's in it: a boarding pass by its barcode, a ticket or
    /// itinerary by its text, a receipt by its merchant and total.
    static func structured(fromPicture analysis: ImageAnalysis, reference: Date) -> StructuredData? {
        if let trip = analysis.barcodes.lazy.compactMap({ BoardingPassBarcode.parse($0, near: reference) }).first {
            var trip = trip
            // The barcode has the day; the printed pass often has the time.
            if let text = analysis.text, let printed = TravelText.parse(text, reference: reference),
               let time = printed.legs.first, time.departureHasTime, let departure = time.departure,
               let barcodeDay = trip.legs.first?.departure,
               Calendar.current.isDate(departure, inSameDayAs: barcodeDay) {
                trip.legs[0].departure = departure
                trip.legs[0].departureHasTime = true
                trip.legs[0].gate = trip.legs[0].gate ?? time.gate
                trip.legs[0].terminal = trip.legs[0].terminal ?? time.terminal
            }
            return StructuredData(kind: .travel, fields: TypedFields(trip: trip))
        }
        guard let text = analysis.text else { return nil }
        if let trip = TravelText.parse(text, reference: reference) {
            return StructuredData(kind: .travel, fields: TypedFields(trip: trip))
        }
        // A screenshot of a show's, a concert's or a game's ticket.
        if let ticket = ShowText.parse(text, reference: reference) {
            return StructuredData(kind: .ticket, fields: TypedFields(ticket: ticket))
        }
        // A photo or screenshot of a receipt says what it is: merchant and total.
        return ReceiptParser.parse(text).map { StructuredData(kind: .receipt, fields: TypedFields(receipt: $0)) }
    }

    /// The start of a text file: only what's kept is read, so a multi-gigabyte log
    /// can't exhaust memory.
    static func textPrefix(of url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        // UTF-8 takes at most four bytes a character.
        guard var data = try? handle.read(upToCount: maxPlainTextCharacters * 4) else { return nil }
        URLSessionPageFetcher.dropIncompleteUTF8Tail(&data)
        return String(data: data, encoding: .utf8)
    }

    /// Whether a PDF's own text says anything: a picture of a page has none, or a stray
    /// word or two from its header.
    static func hasWords(_ text: String?) -> Bool {
        (text?.lazy.filter(\.isLetter).count ?? 0) >= 40
    }

    /// The text and barcodes in pictures of a PDF's pages, read on the device; nil for none.
    func readPictures(ofPDF pages: [Data]) async throws -> ImageAnalysis? {
        guard let analyzer = imageAnalyzer, !pages.isEmpty else { return nil }
        var texts: [String] = []
        var barcodes: [String] = []
        for page in pages {
            guard let analysis = try await Self.analyzeWithinLimit({ try await analyzer.analyze(pageData: page) }) else { continue }
            if let text = analysis.text, !text.isEmpty { texts.append(text) }
            barcodes += analysis.barcodes
        }
        guard !texts.isEmpty || !barcodes.isEmpty else { return nil }
        return ImageAnalysis(text: texts.isEmpty ? nil : texts.joined(separator: "\n\n"), barcodes: barcodes)
    }

    /// Reading text in an image normally takes a second or two.
    static let analysisTimeLimit: TimeInterval = 60

    /// In development builds only: a PDF's pages, or a screenshot that looks like a
    /// ticket, as text recognition read them, and what they were read as, to see why a
    /// ticket isn't read. The App Store's builds write none of a page's words.
    static func logPicture(_ pictured: ImageAnalysis?, readAs structured: StructuredData?) {
        #if DEBUG && canImport(os)
        guard let pictured else { return }
        let legs = structured?.fields.trip?.legs.map { leg in
            "\(leg.number ?? "?") \(leg.fromCode ?? leg.from ?? "?")→\(leg.toCode ?? leg.to ?? "?") \(leg.departure.map { "\($0)" } ?? "?")"
        } ?? []
        DebugTiming.recognized(pictured.text ?? "", readAs: structured.map { "\($0.kind)" + (legs.isEmpty ? "" : " " + legs.joined(separator: "; ")) } ?? "nothing")
        #endif
    }

    /// Image analysis with a time limit. Too slow or cancelled: the job is tried again
    /// later. Failed: nil, and the item goes on without the image's text.
    static func analyzeWithinLimit(
        _ analyze: @escaping @Sendable () async throws -> ImageAnalysis
    ) async throws -> ImageAnalysis? {
        do {
            return try await withTimeLimit(analysisTimeLimit, operation: analyze)
        } catch is TimeLimitExceeded {
            throw ExtractionError.temporarilyUnavailable("Image analysis took too long")
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return nil
        }
    }

    /// A photo's time and place, with the place named when it can be.
    func photoFields(at url: URL) async -> PhotoFields? {
        guard var photo = PhotoMetadata.read(from: url) else { return nil }
        if let latitude = photo.latitude, let longitude = photo.longitude, let placeNamer {
            photo.placeName = await placeNamer.name(latitude: latitude, longitude: longitude)
        }
        return photo
    }

    static func pdfFields(url: URL) -> ArticleFields? {
        pdfDetails(url: url)?.article
    }

    static func pdfDetails(url: URL) -> PDFDetails? {
        #if canImport(PDFKit)
        return PDFMetadata.details(from: url)
        #else
        return nil
        #endif
    }

    /// A book scan's transcript, if the item has one that reads.
    static func transcript(at url: URL?) -> BookTranscript? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return BookTranscript.decoded(from: data)
    }

    static func pdfText(url: URL) -> String? {
        #if canImport(PDFKit)
        return PDFText.extract(from: url)
        #else
        return nil
        #endif
    }

    static func pdfText(data: Data) -> String? {
        #if canImport(PDFKit)
        return PDFText.extract(from: data)
        #else
        return nil
        #endif
    }
}
