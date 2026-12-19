//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Extraction
import Foundation
import Library
import Model

extension PipelineRunner {
    /// Makes an article's reading copy and records it, or asks the site whether the
    /// article changed since its copy (O5); an item that's no longer an article (or gone)
    /// gets none. Throws where the page couldn't be read now.
    func makeReadingCopy(forItem itemID: String, now: Date) async throws -> ReadingCopyOutcome {
        guard let item = try await repository.item(id: itemID), item.status != .trashed, item.wantsReadingCopy,
              let url = item.canonicalURL.flatMap({ URL(string: $0) })
        else { return .none }
        let article = item.typedFields?.article
        let header = ReadingCopyMaker.Header(
            title: item.userTitle ?? article?.headline ?? item.sourceTitle,
            byline: article?.author,
            siteName: item.siteName ?? article?.publisher,
            published: article?.publishedAt
        )
        let directory = itemsDirectory.appending(path: itemID)
        // A PDF's link saved with its PDF (Safari's, or one a sign-in got): that's kept
        // already, and isn't looked for again.
        let attachments = try await repository.attachments(forItem: itemID)
        if attachments.contains(where: { attachment in
            attachment.role == .original && attachment.contentType == "com.adobe.pdf"
                && FileManager.default.fileExists(atPath: directory.appending(path: attachment.fileName).path(percentEncoded: false))
        }) {
            try? await repository.database.recordModelSkip(.readingCopy, subjectID: itemID)
            return .none
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let highlights = Dictionary(
            (try await repository.highlights(forItem: itemID)).compactMap { highlight in highlight.textQuote.map { (highlight.id, $0) } },
            uniquingKeysWith: { first, _ in first }
        )
        let hasSafariPage = FileManager.default.fileExists(
            atPath: directory.appending(path: ReadingCopy.sourcePageName).path(percentEncoded: false)
        )
        // A copy made the current way, whole: only replaced if the article changed. One that
        // looked short is made again from the page.
        // A publisher's reader (ACM's eReader) is a PDF viewer: its paper's PDF or full text
        // is looked for again, not the viewer asked whether it changed.
        if !hasSafariPage, let previous = ReadingCopy.load(fromItemDirectory: directory), previous.isComplete,
           ReadingCopy.document(inItemDirectory: directory) != nil, !PaperLink.isReader(url) || previous.isPDF == true {
            switch try await readingCopies.update(
                url: url, itemDirectory: directory, previous: previous, header: header, highlights: highlights,
                pageText: item.contentText, now: now
            ) {
            case .made(let copy):
                try await record(copy, forItem: itemID, in: directory)
                return .updated
            case .unchanged:
                return .unchanged
            case .kept:
                return .kept
            }
        }
        let hadCopy = ReadingCopy.isKept(inItemDirectory: directory)
        guard let copy = try await readingCopies.make(
            url: url, itemDirectory: directory, header: header, highlights: highlights, pageText: item.contentText, now: now
        ) else {
            // Not an article to read (too short, a sign-in page): none is looked for again.
            try? await repository.database.recordModelSkip(.readingCopy, subjectID: itemID)
            return hadCopy ? .kept : .none
        }
        try await record(copy, forItem: itemID, in: directory)
        return hadCopy ? .updated : .made
    }

    /// Records a copy made, packed for iCloud where copies are kept there (O7).
    private func record(_ copy: ReadingCopy, forItem itemID: String, in directory: URL) async throws {
        try await repository.saveReadingCopy(forItem: itemID, byteSize: copy.byteSize, isPDF: copy.isPDF == true)
        // What it says, whole, for search: Safari's page gave the item only its start.
        // Off the runner: a PDF's text can take a moment.
        #if DEBUG && canImport(os)
        let started = ContinuousClock.now
        #endif
        let text = await Task.detached(priority: .utility) { Self.copyText(inItemDirectory: directory) }.value
        try? await repository.saveCopyText(text, forItem: itemID)
        #if DEBUG && canImport(os)
        DebugTiming.log("copy text", nil, since: started, "\(text?.count ?? 0) characters")
        #endif
        // Deleted by hand before, made again now (Make Offline Copy): kept current again.
        try? FileManager.default.removeItem(at: directory.appending(path: ReadingCopy.removedMarkerName))
        if keepsCopiesInCloud, let size = try? ReadingCopyPack.pack(itemDirectory: directory) {
            try await repository.saveReadingCopyPack(forItem: itemID, byteSize: size)
        }
    }

    /// The text of the item's reading copy on this device, for search: its page, or the
    /// PDF kept of a PDF's link (or of a publisher's reader). Nil where it has none.
    static func copyText(inItemDirectory directory: URL) -> String? {
        if let page = ReadingCopy.document(inItemDirectory: directory),
           let data = try? Data(contentsOf: page, options: .mappedIfSafe), data.count <= copyPageLimit {
            return ReadableText.copyText(fromReaderHTML: String(decoding: data, as: UTF8.self), maxCharacters: CopyText.maxCharacters)
        }
        #if canImport(PDFKit)
        if let pdf = ReadingCopy.pdf(inItemDirectory: directory) {
            return PDFText.extract(from: pdf, maxCharacters: CopyText.maxCharacters)
        }
        #endif
        return nil
    }

    /// The largest copy page read for search; pictures are files beside it, so a page is
    /// rarely more than a few hundred KB.
    static let copyPageLimit = 8_000_000

    /// Reads the text of reading copies search doesn't have yet: made before 1.1.1, or
    /// arrived from iCloud. A batch at a time, with a pause between, at most `batches`.
    /// Returns how many items were done.
    @discardableResult
    public func refreshCopyTexts(batches: Int = 20, batchSize: Int = 10) async -> Int {
        var done = 0
        #if DEBUG && canImport(os)
        let started = ContinuousClock.now
        defer { if done > 0 { DebugTiming.log("copy texts", nil, since: started, "\(done) read") } }
        #endif
        for _ in 0..<batches {
            guard !Task.isCancelled, let ids = try? await repository.copyTextsNeeded(limit: batchSize), !ids.isEmpty else { break }
            for id in ids {
                let directory = itemsDirectory.appending(path: id)
                let text = await Task.detached(priority: .utility) { Self.copyText(inItemDirectory: directory) }.value
                // Saved even without a copy here: it isn't looked for again until one is.
                guard (try? await repository.saveCopyText(text, forItem: id)) != nil else { return done }
                done += 1
            }
            // The database is shared with what the person is doing: a moment between batches.
            try? await Task.sleep(for: .milliseconds(20))
        }
        return done
    }

    /// Refresh Copy, by hand (O5): the copy made, or the site asked whether the article
    /// changed, now, whatever the setting or the network.
    public func refreshReadingCopy(itemID: String, now: Date = Date()) async -> ReadingCopyOutcome {
        do {
            let outcome = try await makeReadingCopy(forItem: itemID, now: now)
            if outcome != .none { try? await repository.database.clearModelSkip(.readingCopy, subjectID: itemID) }
            return outcome
        } catch {
            return .failed
        }
    }

    /// Queues reading copies for articles that have none on this device: saved before
    /// 1.1.0, or on another device (§5.13, O3). Call on Wi-Fi: each is a page and its
    /// pictures. A copy that can't be made isn't tried again until the OS changes.
    /// - Parameter savedAfter: only articles saved since then (Remove Offline Copies).
    @discardableResult
    public func requeueMissingReadingCopies(
        limit: Int = 25, scanning: Int = 2_000, savedAfter: Date = .distantPast, now: Date = Date()
    ) async -> Int {
        await queueReadingCopies(limit: limit, scanning: scanning, now: now) { offset, page in
            try await self.repository.linksForReadingCopies(savedAfter: savedAfter, offset: offset, limit: page)
        } wants: { item, directory in
            item.wantsReadingCopy && !ReadingCopy.isKept(inItemDirectory: directory)
                && !ReadingCopy.wasRemoved(inItemDirectory: directory)
        }
    }

    static let requeuedReadingCopyTries = 2

    /// Copies put off on cellular run now: the device is on Wi-Fi again (O7).
    public func retryCopiesNow(now: Date = Date()) async {
        try? await queue.makeDue(.readingCopy, now: now)
    }

    /// Queues the copies last checked longer ago than `interval` (Update Saved Copies,
    /// Pro; O5): of articles saved or opened in the last 6 months. Call on Wi-Fi, while
    /// charging. Each asks the site first whether the page changed.
    @discardableResult
    public func queueCopyUpdates(every interval: TimeInterval, limit: Int = 25, now: Date = Date()) async -> Int {
        let since = now.addingTimeInterval(-Self.updatedCopiesWindow)
        let due = now.addingTimeInterval(-interval)
        return await queueReadingCopies(limit: limit, scanning: 2_000, now: now) { offset, page in
            try await self.repository.linksWithReadingCopies(activeSince: since, offset: offset, limit: page)
        } wants: { item, directory in
            guard item.wantsReadingCopy, ReadingCopy.document(inItemDirectory: directory) != nil,
                  let copy = ReadingCopy.load(fromItemDirectory: directory)
            else { return false }
            return (copy.checkedAt ?? copy.madeAt) <= due
        }
    }

    /// Articles saved or opened this long ago, or less, are kept current.
    static let updatedCopiesWindow: TimeInterval = 183 * 86_400

    private func queueReadingCopies(
        limit: Int, scanning: Int, now: Date,
        page fetch: (Int, Int) async throws -> [ItemRecord],
        wants: (ItemRecord, URL) -> Bool
    ) async -> Int {
        let page = 200
        var (offset, queued) = (0, 0)
        while queued < limit, offset < scanning, let items = try? await fetch(offset, page), !items.isEmpty {
            offset += items.count
            for item in items where wants(item, itemsDirectory.appending(path: item.id)) {
                do {
                    try await queue.enqueue(
                        .readingCopy, itemID: item.id, notBefore: now,
                        attempts: Self.maxAttempts(for: .readingCopy) - Self.requeuedReadingCopyTries
                    )
                    queued += 1
                } catch {
                    continue
                }
                if queued == limit { break }
            }
            if items.count < page { break }
        }
        return queued
    }
}
