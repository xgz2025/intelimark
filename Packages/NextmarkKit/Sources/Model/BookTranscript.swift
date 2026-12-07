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

/// A book scan's pages as they were read on the device, kept with the scan as
/// `1-pages.json` beside its PDF (an attachment in the `transcript` role): the item's
/// text comes from here, every page of it, rather than read back out of the PDF's
/// unseen text layer, which is shrunk to fit and cut short. Old scans, saved without
/// one, are read from their PDF as before.
public struct BookTranscript: Codable, Sendable, Equatable {
    /// The file's name, after the capture's index: "1-pages.json".
    public static let fileName = "pages.json"
    public static let currentVersion = 1

    public var version: Int
    /// The book, as the person named it, and its authors, as its barcode's lookup gave
    /// them: for an export's title page. Not in scans saved before they were kept.
    public var book: String?
    public var author: String?
    public var pages: [Page]

    public struct Page: Codable, Sendable, Equatable {
        /// The number printed on the page ("42", "xii"), if one was read.
        public var number: String?
        /// The page's words, line by line in reading order, as read best (Live Text's
        /// reading where this device has it).
        public var text: [String]
        /// Each line where it is on the page, in reading order: column by column.
        public var lines: [Line]

        public init(number: String?, text: [String], lines: [Line]) {
            self.number = number
            self.text = text
            self.lines = lines
        }
    }

    /// A line of text and its box on the page, as fractions of the page's width and
    /// height from its top left, with how sure the reader was of it (0 to 1).
    public struct Line: Codable, Sendable, Equatable {
        public var text: String
        public var top: Double
        public var left: Double
        public var right: Double
        public var height: Double
        public var confidence: Double

        public init(text: String, top: Double, left: Double, right: Double, height: Double, confidence: Double) {
            self.text = text
            self.top = top
            self.left = left
            self.right = right
            self.height = height
            self.confidence = confidence
        }
    }

    public init(pages: [Page], book: String? = nil, author: String? = nil) {
        self.version = Self.currentVersion
        self.book = book
        self.author = author
        self.pages = pages
    }

    /// Every page's words, a blank line between pages; nil when none was read. Not cut
    /// short: a twenty-page scan is searchable to its last line.
    public var text: String? {
        let pages = pages.map { page in
            page.text.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: "\n")
        }
        .filter { !$0.isEmpty }
        return pages.isEmpty ? nil : pages.joined(separator: "\n\n")
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    /// The transcript in a file's data; nil when it isn't one, or is of a later version
    /// than this app reads.
    public static func decoded(from data: Data) -> BookTranscript? {
        guard let transcript = try? JSONDecoder().decode(BookTranscript.self, from: data),
              transcript.version <= currentVersion
        else { return nil }
        return transcript
    }

    /// Whether a capture's file is a book scan's transcript: `pages.json` (after its
    /// index) saved with a PDF, the scan's pages. A JSON file shared alone is a file.
    public static func isTranscript(_ file: PayloadFile, among files: [PayloadFile]) -> Bool {
        guard file.contentType == "public.json", Self.originalName(file.fileName) == fileName else { return false }
        return files.contains { $0.contentType == "com.adobe.pdf" }
    }

    /// A file's own name, without the index a capture puts before it ("1-pages.json").
    static func originalName(_ fileName: String) -> String {
        guard let dash = fileName.firstIndex(of: "-"), dash != fileName.startIndex, fileName[..<dash].allSatisfy(\.isNumber) else {
            return fileName
        }
        return String(fileName[fileName.index(after: dash)...])
    }
}
