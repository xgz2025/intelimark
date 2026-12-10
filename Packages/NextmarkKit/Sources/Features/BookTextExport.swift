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
import Model
import Library
import Extraction

/// A book scan's text, to copy or to export as a PDF to read or as Markdown (§3.2,
/// Free): laid out from the reading kept with the scan, or for a scan saved before it
/// was kept, from its PDF's text page by page. Made when asked; nothing is stored.
enum BookTextExport {
    enum Format {
        case pdf, markdown

        var fileExtension: String { self == .pdf ? "pdf" : "md" }
    }

    /// Whether an item is a book scan: a PDF in a book's group.
    static func isBookScan(_ item: ItemRecord, groups: [GroupRecord]) -> Bool {
        item.kind == .pdf && groups.contains { $0.emoji == BookPage.emoji }
    }

    /// The scan's reading as kept, or one made from its PDF's pages.
    static func transcript(itemID: String, services: LibraryServices) async -> BookTranscript? {
        guard let directory = services.itemsDirectory,
              let attachments = try? await services.items.attachments(forItem: itemID)
        else { return nil }
        let folder = directory.appending(path: itemID)
        if let kept = attachments.first(where: { $0.role == .transcript }),
           let data = try? Data(contentsOf: folder.appending(path: kept.fileName)),
           let transcript = BookTranscript.decoded(from: data) {
            return transcript
        }
        #if canImport(PDFKit)
        if let original = attachments.first(where: { $0.role == .original }) {
            let pages = PDFText.pageLines(from: folder.appending(path: original.fileName))
            guard pages.contains(where: { !$0.isEmpty }) else { return nil }
            return BookTranscript(pages: pages.map { lines in
                BookTranscript.Page(number: BookPage.pageNumber(in: lines), text: lines, lines: [])
            })
        }
        #endif
        return nil
    }

    /// The scan's text with what its export's title page says, in the person's language.
    static func document(for item: ItemRecord, groups: [GroupRecord], services: LibraryServices) async -> ReadingDocument? {
        guard let transcript = await transcript(itemID: item.id, services: services) else { return nil }
        #if canImport(UIKit) || canImport(AppKit)
        let text = await PageTextLayout.checkedLayout(of: transcript)
        #else
        let text = PageTextLayout.layout(of: transcript)
        #endif
        guard !text.paragraphs.isEmpty else { return nil }
        let bookGroup = groups.first { $0.emoji == BookPage.emoji }
        let title = item.displayTitle
        let book = [transcript.book, bookGroup?.displayTitle, title.components(separatedBy: " · ").first]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? title
        let numbers = transcript.pages.compactMap(\.number)
        let scanned = item.createdAt
        let short = scanned.formatted(.dateTime.day().month(.abbreviated).year())
        let long = scanned.formatted(.dateTime.day().month(.wide).year())
        let pages: String
        let subject: String
        if let first = numbers.first, let last = numbers.last, first != last {
            pages = String(localized: "Pages \(first)–\(last)")
            subject = String(localized: "Text of pages \(first)–\(last), scanned \(long)")
        } else if let first = numbers.first {
            pages = String(localized: "Page \(first)")
            subject = String(localized: "Text of page \(first), scanned \(long)")
        } else {
            // "3 pages", agreeing with its number in every language.
            let count = transcript.pages.count
            pages = String(AttributedString(localized: "^[\(count) page](inflect: true)").characters)
            subject = String(AttributedString(localized: "Text of ^[\(count) page](inflect: true), scanned \(long)").characters)
        }
        var labels: [Int: String] = [:]
        for (index, page) in transcript.pages.enumerated() {
            if let number = page.number { labels[index] = String(localized: "p. \(number)") }
        }
        let highlights = ((try? await services.items.highlights(forItem: item.id)) ?? []).map(\.shownQuote)
        let note = item.note?.trimmingCharacters(in: .whitespacesAndNewlines)
        return ReadingDocument(
            title: title.replacingOccurrences(of: " · ", with: " — "),
            book: book,
            author: transcript.author,
            subtitle: String(localized: "\(pages) · Scanned \(short)"),
            subject: subject,
            keywords: [book, transcript.author, bookGroup?.displayTitle].compactMap { $0 }.reduce(into: [String]()) { list, word in
                if !list.contains(word) { list.append(word) }
            },
            note: note?.isEmpty == false ? note : nil,
            text: text,
            pageLabels: labels,
            highlights: highlights,
            highlightsTitle: String(localized: "Your Highlights")
        )
    }

    /// The export written to a file of its own, named as the scan is ("Thinking, Fast
    /// and Slow — pp. 42–45.pdf"), to share or save.
    static func file(for document: ReadingDocument, as format: Format) -> URL? {
        let data: Data?
        switch format {
        case .pdf:
            #if canImport(PDFKit)
            data = ReadingPDF.render(document)
            #else
            data = nil
            #endif
        case .markdown:
            data = Data(ReadingMarkdown.markdown(of: document).utf8)
        }
        guard let data else { return nil }
        let name = String(document.title.map { "/:\\".contains($0) ? "-" : $0 }.prefix(100))
        let folder = FileManager.default.temporaryDirectory.appending(path: "Exports-\(UUID().uuidString)", directoryHint: .isDirectory)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appending(path: "\(name).\(format.fileExtension)")
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
