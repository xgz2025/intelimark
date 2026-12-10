//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

#if os(iOS)
import SwiftUI
import UIKit
import VisionKit
import UniformTypeIdentifiers
import Model
import Capture
import Extraction
import Integrations
import DesignSystem
import Store

/// Live Text: the reading Photos and Camera use to select and copy text in a picture,
/// Apple's best on this device, in all the languages it knows, Chinese and Japanese
/// included.
@MainActor
enum LiveText {
    /// The picture's text, line by line; nil where Live Text isn't on this device or
    /// found none.
    static func lines(of image: UIImage) async -> [String]? {
        guard ImageAnalyzer.isSupported else { return nil }
        var configuration = ImageAnalyzer.Configuration([.text])
        configuration.locales = languages
        let analyzer = ImageAnalyzer()
        // A language it doesn't take fails the reading: then in its own choice of them.
        let analysis: VisionKit.ImageAnalysis
        if let read = try? await analyzer.analyze(image, orientation: image.imageOrientation, configuration: configuration) {
            analysis = read
        } else if let read = try? await analyzer.analyze(image, orientation: image.imageOrientation, configuration: .init([.text])) {
            analysis = read
        } else {
            return nil
        }
        let lines = analysis.transcript.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.isEmpty ? nil : lines
    }

    /// The languages the app reads pictures in (PRD P6), after the person's own.
    static let appLanguages = ["en-US", "zh-Hans", "zh-Hant", "ja-JP", "ko-KR", "de-DE", "fr-FR", "es-ES", "it-IT", "pt-BR"]

    /// The person's languages first, then the others the app reads pictures in.
    static var languages: [String] {
        var languages: [String] = []
        for language in Locale.preferredLanguages + appLanguages
        where !languages.contains(language) {
            languages.append(language)
        }
        return languages
    }
}

extension UIImage {
    /// The picture at full size as a JPEG, its pixels the right way up: a camera's photo
    /// keeps its turn in its metadata, which a text reader may not follow.
    var uprightJPEG: Data? {
        guard imageOrientation != .up else { return jpegData(compressionQuality: 0.95) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
        .jpegData(compressionQuality: 0.95)
    }
}

/// The system's document scanner: it finds the page, straightens it and takes as many
/// as the person scans. Hands back the pages, or none when cancelled.
struct DocumentScanner: UIViewControllerRepresentable {
    let onFinish: ([UIImage]) -> Void

    static var isSupported: Bool { VNDocumentCameraViewController.isSupported }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scanner = VNDocumentCameraViewController()
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: ([UIImage]) -> Void

        init(onFinish: @escaping ([UIImage]) -> Void) {
            self.onFinish = onFinish
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            onFinish((0..<scan.pageCount).map { scan.imageOfPage(at: $0) })
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onFinish([])
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: any Error) {
            onFinish([])
        }
    }
}

/// The camera, reading a book's barcode (EAN-13) live: hands back the first ISBN it
/// sees, or nil when closed.
struct ISBNScanner: View {
    let onFinish: (String?) -> Void

    static var isAvailable: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    var body: some View {
        NavigationStack {
            ISBNScannerView(onFound: { onFinish($0) })
                .ignoresSafeArea()
                .overlay(alignment: .bottom) {
                    Text("Point the camera at the barcode on the back cover.")
                        .font(.callout)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.bottom, 32)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { onFinish(nil) }
                    }
                }
        }
    }
}

private struct ISBNScannerView: UIViewControllerRepresentable {
    let onFound: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13])],
            qualityLevel: .balanced, isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        // Once it's on screen: it can't start before.
        Task { @MainActor in try? scanner.startScanning() }
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFound: onFound) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onFound: (String) -> Void
        private var found = false

        init(onFound: @escaping (String) -> Void) {
            self.onFound = onFound
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !found else { return }
            for item in addedItems {
                // A book's number, not another barcode on the cover (a price's).
                if case .barcode(let barcode) = item, let isbn = barcode.payloadStringValue.flatMap(ISBN.normalized) {
                    found = true
                    onFound(isbn)
                    return
                }
            }
        }
    }
}

/// Scanned pages of a book, saved to read or refer to later: one item for the scan (a
/// passage, a chapter), a PDF of its pages whose text can be searched, titled by the
/// book and the pages' printed numbers ("… · pp. 192–195"), in the book's group with the
/// book's other scans. Ten pages are one save, not ten rows in Later. The pages stay in
/// Laterwise (not Photos), at a size that reads well.
struct BookPageSheet: View {
    let pages: [UIImage]
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @AppStorage(BookPage.lastBookKey) private var lastBook = ""
    @State private var book = ""
    @State private var intent: Intent? = .reference
    @State private var note = ""
    @State private var progress: Int?
    @State private var error: String?
    @State private var scansBarcode = false
    @State private var lookup: Lookup?
    @Environment(ProAccess.self) private var pro: ProAccess?
    /// On Free, the one page of the scan to save.
    @State private var chosenPage = 0
    @State private var showsPaywall = false

    /// A book looked up by its barcode: the number, then what it names.
    enum Lookup: Equatable {
        case looking(String)
        case found(String, BookInfo)
        case unknown(String)
    }

    /// A page's longest side, in pixels: small type stays readable zoomed in.
    static let longestSide: CGFloat = 2400

    private var trimmedBook: String { book.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Free saves one page per scan (as many scans as it likes); Pro saves a scan's
    /// pages together, as one item.
    private var isLimited: Bool { pro?.isPro != true && pages.count > 1 }

    private var savedPages: [UIImage] {
        isLimited ? [pages[min(chosenPage, pages.count - 1)]] : pages
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                                thumbnail(page, index: index)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    if isLimited {
                        Button("Save All Pages with Pro", systemImage: "sparkles") { showsPaywall = true }
                    }
                    // Lines near a book's spine, curved away, read worst: no app can flatten them.
                    Label("Scan one page at a time, pressed flat", systemImage: "lightbulb")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } footer: {
                    if isLimited {
                        Text("Free saves one page per scan: tap the one to keep, and scan again for the next. Pro saves all \(pages.count) pages together, as one PDF you can search.")
                    } else {
                        Text("^[\(pages.count) page](inflect: true), saved together as one item: a PDF you can search, titled with the page numbers printed on them.")
                    }
                }
                Section {
                    // The last book is filled in already; another is typed, or read from its barcode.
                    TextField("Book Title", text: $book)
                        .textInputAutocapitalization(.words)
                    if ISBNScanner.isAvailable {
                        Button("Scan the Barcode", systemImage: "barcode.viewfinder") { scansBarcode = true }
                    }
                    lookupRow
                } header: {
                    Text("Book")
                } footer: {
                    Text("A book's pages are kept together in its own group. Its barcode looks up its title on Open Library or Google Books: only the ISBN is sent.")
                }
                Section("Why are you saving this?") {
                    IntentPicker(selection: $intent)
                }
                Section("Note") {
                    TextField("Optional", text: $note, axis: .vertical)
                        .lineLimit(1...4)
                }
                if let error {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle("Save Book Pages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(progress != nil)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if let progress {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("\(progress) of \(savedPages.count)").monospacedDigit()
                        }
                    } else {
                        Button("Save") { save() }
                            .disabled(trimmedBook.isEmpty)
                    }
                }
            }
            .interactiveDismissDisabled(progress != nil)
            .sheet(isPresented: $showsPaywall) {
                ProPaywallView(feature: .bookScans)
            }
            .fullScreenCover(isPresented: $scansBarcode) {
                ISBNScanner { isbn in
                    scansBarcode = false
                    if let isbn { lookUp(isbn) }
                }
            }
            .task {
                if book.isEmpty { book = lastBook }
                // A back cover among the pages scanned: its barcode names the book.
                if lookup == nil, let isbn = await Self.isbn(in: pages) { lookUp(isbn) }
            }
        }
    }

    /// A scanned page's picture; on Free, a tap chooses it as the one to save.
    @ViewBuilder
    private func thumbnail(_ page: UIImage, index: Int) -> some View {
        let picture = Image(uiImage: page)
            .resizable()
            .scaledToFill()
            .frame(width: 72, height: 96)
            .clipShape(.rect(cornerRadius: 6, style: .continuous))
        if isLimited {
            let isChosen = index == chosenPage
            Button {
                chosenPage = index
            } label: {
                picture
                    .opacity(isChosen ? 1 : 0.4)
                    .overlay {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(isChosen ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: 3)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if isChosen {
                            Image(systemName: "checkmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .tint)
                                .padding(4)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Page \(index + 1)"))
            .accessibilityAddTraits(isChosen ? .isSelected : [])
        } else {
            picture.accessibilityHidden(true)
        }
    }

    /// What the barcode found: the book, with Use This Title, or that it isn't known.
    @ViewBuilder
    private var lookupRow: some View {
        switch lookup {
        case .looking(let isbn):
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Looking up ISBN \(isbn)…").foregroundStyle(.secondary)
            }
            .font(.callout)
        case .found(_, let info):
            VStack(alignment: .leading, spacing: 6) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(info.title).font(.callout.weight(.semibold))
                        if let byline = info.byline {
                            Text(byline).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: "books.vertical")
                }
                if trimmedBook != info.title {
                    Button("Use This Title") { book = info.title }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        case .unknown(let isbn):
            Label("No book found for ISBN \(isbn). Type its title.", systemImage: "questionmark.circle")
                .font(.callout)
                .foregroundStyle(.secondary)
        case nil:
            EmptyView()
        }
    }

    private func lookUp(_ isbn: String) {
        lookup = .looking(isbn)
        Task {
            if let info = await BookLookup.lookUp(isbn: isbn) {
                lookup = .found(isbn, info)
                // A title not typed yet, or the last book's offered by default: this one.
                if trimmedBook.isEmpty || trimmedBook == lastBook { book = info.title }
            } else {
                lookup = .unknown(isbn)
            }
        }
    }

    /// The ISBN on a scanned page's barcode (the back cover's, scanned first or last), if any.
    static func isbn(in pages: [UIImage]) async -> String? {
        let analyzer = VisionImageAnalyzer()
        let ends = pages.count > 1 ? [pages[0], pages[pages.count - 1]] : pages
        for page in ends {
            guard let data = page.jpegData(compressionQuality: 0.8),
                  let analysis = try? await analyzer.analyze(imageData: data),
                  let isbn = ISBN.first(in: analysis.barcodes)
            else { continue }
            return isbn
        }
        return nil
    }

    private func save() {
        let (title, intent, note) = (trimmedBook, intent, note.trimmingCharacters(in: .whitespacesAndNewlines))
        let (pages, store, groups, refresh) = (savedPages, services.captureStore, services.groups, services.refresh)
        // The authors the barcode's lookup found, when it's this book's.
        let author: String? = if case .found(_, let info) = lookup, info.title == title, !info.authors.isEmpty {
            ListFormatter.localizedString(byJoining: info.authors)
        } else {
            nil
        }
        progress = 0
        error = nil
        Task {
            do {
                let groupID = try await groups.bookGroup(named: title)
                // Each page read on this device: its text, where each line is, and its
                // printed number.
                var read: [ScannedPage] = []
                for (index, page) in pages.enumerated() {
                    progress = index + 1
                    guard let data = Self.jpeg(page), let image = UIImage(data: data) else { continue }
                    // Read from the page as scanned, at full size: small type reads better
                    // before it's made smaller to keep. Where each line is carries over.
                    let lines = await PagePictureReader.lines(picture: page.uprightJPEG ?? data, inColumns: true)
                    // Its words as Live Text reads them, as Photos does to select and copy
                    // them: the best reading this device has, Chinese and Japanese above all.
                    let text = await LiveText.lines(of: page) ?? lines.map(\.text)
                    read.append(ScannedPage(image: image, lines: lines, text: text, number: BookPage.pageNumber(in: text)))
                }
                guard !read.isEmpty else { return }
                // One scan, one item: the pages together, as a PDF whose text can be searched.
                let name = Self.title(book: title, pages: read.map(\.number), count: read.count)
                let pdf = Self.pdf(of: read, title: name)
                let id = ULID()
                let file = try store.addPayload(pdf, fileName: "0-\(Self.fileName(name)).pdf", contentType: .pdf, for: id)
                // And the pages as read, beside it: the item's text, every page of it.
                let reading = try store.addPayload(
                    Self.transcript(of: read, book: title, author: author).encoded(), fileName: "1-\(BookTranscript.fileName)",
                    contentType: .json, for: id
                )
                try store.commit(CaptureEnvelope(
                    id: id, device: DeviceIdentity.current(), surface: .inApp, payloadFiles: [file, reading], userIntent: intent,
                    userNote: note.isEmpty ? nil : note, userGroupID: groupID, userTitle: name
                ))
                lastBook = title
                await refresh()
                dismiss()
                // A scan saved: a good moment to ask for a rating, once the sheet has closed.
                ReviewMoment.shared.succeeded()
            } catch {
                self.error = String(localized: "Couldn't save: \(error.localizedDescription)")
                progress = nil
            }
        }
    }

    /// A scanned page, read: its picture, its lines of text and its printed number.
    struct ScannedPage {
        let image: UIImage
        /// Where each line of text is on the page.
        let lines: [PagePictureReader.Line]
        /// The page's words, line by line, as read best.
        let text: [String]
        let number: String?
    }

    /// Each line of the page's words with where it goes: laid over the printed lines its
    /// characters were matched to (`PageTextPlacement`), so selecting or finding a word in
    /// the PDF marks where it's printed; with no line's place known, down the page in
    /// reading order, which is what search and the page's text need.
    static func placed(_ page: ScannedPage, width: CGFloat, height: CGFloat) -> [(String, CGRect)] {
        if let placed = PageTextPlacement.place(page.text, on: page.lines) {
            return placed.map { line in
                (line.text, CGRect(
                    x: line.left * width, y: line.top * height,
                    width: max(line.right - line.left, 0) * width, height: line.height * height
                ))
            }
        }
        let step = height / CGFloat(max(page.text.count, 1))
        return page.text.enumerated().map { index, text in
            (text, CGRect(x: 8, y: CGFloat(index) * step, width: width - 16, height: min(step, 14)))
        }
    }

    /// The pages as read, to keep with the scan: each page's words, its lines where they
    /// are, in reading order, and its printed number.
    static func transcript(of pages: [ScannedPage], book: String? = nil, author: String? = nil) -> BookTranscript {
        BookTranscript(pages: pages.map { page in
            BookTranscript.Page(number: page.number, text: page.text, lines: page.lines.map { line in
                BookTranscript.Line(
                    text: line.text, top: line.top, left: line.left, right: line.right, height: line.height, confidence: line.confidence
                )
            })
        }, book: book, author: author)
    }

    /// "Thinking, Fast and Slow · p. 42", "… · pp. 42–45" from the first and last numbers
    /// read, else "… · 3 pages", or the book alone for one page with no number.
    static func title(book: String, pages: [String?], count: Int) -> String {
        let numbers = pages.compactMap { $0 }
        if let first = numbers.first, let last = numbers.last {
            return first == last ? String(localized: "\(book) · p. \(first)") : String(localized: "\(book) · pp. \(first)–\(last)")
        }
        return count > 1 ? String(localized: "\(book) · \(count) pages") : book
    }

    /// A name the file system takes: no slashes or colons.
    static func fileName(_ title: String) -> String {
        String(title.map { "/:\\".contains($0) ? "-" : $0 }.prefix(80))
    }

    /// The pages as one PDF: each picture as a page, with its text set beneath it, unseen
    /// but there to search and select, as a scanner's PDF has it. A book's page size.
    static func pdf(of pages: [ScannedPage], title: String) -> Data {
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: title, kCGPDFContextCreator as String: "Laterwise"]
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 432, height: 648), format: format)
        return renderer.pdfData { context in
            for page in pages {
                let size = page.image.size
                // Six inches wide, as tall as the page is.
                let width: CGFloat = 432
                let height = width * size.height / max(size.width, 1)
                let bounds = CGRect(x: 0, y: 0, width: width, height: height)
                context.beginPage(withBounds: bounds, pageInfo: [:])
                for (text, box) in Self.placed(page, width: width, height: height) where !text.isEmpty {
                    Self.line(text, fitting: box).draw(at: box.origin)
                }
                // The picture over its text: what's seen is the page as scanned.
                page.image.draw(in: bounds)
            }
        }
    }

    /// A line of text set small enough to fit its box on one line. Text running off the
    /// page isn't the page's: a PDF reader leaves it out of the page's text, and a long
    /// paragraph would lose most of its words.
    static func line(_ text: String, fitting box: CGRect) -> NSAttributedString {
        let measured = NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: 10)]).size().width
        let size = min(box.height * 0.8, 10 * box.width / max(measured, 1))
        return NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: max(size, 0.5)), .foregroundColor: UIColor.black,
        ])
    }

    /// The page as a JPEG no larger than `longestSide`: clear to read, a few hundred KB.
    static func jpeg(_ image: UIImage) -> Data? {
        let size = image.size
        let scale = min(1, longestSide / max(size.width, size.height, 1))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: 0.75)
    }
}
#endif
