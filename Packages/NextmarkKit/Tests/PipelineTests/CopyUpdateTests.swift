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
import Capture
import Library
import Extraction
@testable import Pipeline

/// A site that answers "not changed" (304) when asked with the page's ETag.
struct ValidatingFetcher: PageFetcher {
    let site: StubFetcher
    let etag: String

    func fetch(_ url: URL) async throws -> FetchedResource { try await site.fetch(url) }

    func fetch(_ url: URL, changedSince validators: PageValidators) async throws -> FetchedResource {
        if validators.etag == etag {
            return FetchedResource(data: Data(), mimeType: "text/html", finalURL: url, statusCode: 304)
        }
        return try await site.fetch(url)
    }
}

/// Keeping reading copies current (Docs/release_1.1.0.md §5.13, O5), their highlights found
/// again (O6), and the copies' network and iCloud rules (O7).
struct CopyUpdateTests {
    static let sentences = [
        "Rivers carry the snow of the mountains down to the sea, through valleys that took ages to cut.",
        "Along the way they feed farms, towns and the forests that grow thick on their banks each spring.",
        "In the dry months the water drops, and stones that were hidden all winter show again in the sun.",
        "Fishermen know these months well, and they mend their nets while they wait for the rains to come.",
        "Some rivers flood every year, and the people who live beside them build their houses up on stilts.",
        "Others have been held back by dams that make light for cities hundreds of miles from their banks.",
        "Scientists measure how much silt each river carries, because it tells them how the land is changing.",
        "Children who grow up near a river learn to swim early, and they remember its sound all their lives.",
        "Old maps show rivers in places they no longer run, since a river can move its bed over a century.",
        "Bridges cross the widest rivers at only a few points, and towns grew up wherever a bridge was built.",
        "Travelers once followed rivers because the land beside them was flat and water was always near.",
        "Today many people simply walk along a river after work, to rest their eyes and to clear their minds.",
    ]

    /// The article changed: a word in its second paragraph, and its fifth taken out.
    static var edited: [String] {
        var sentences = sentences
        sentences[1] = sentences[1].replacingOccurrences(of: "grow thick", with: "grow thickly")
        sentences.remove(at: 4)
        return sentences
    }

    static let highlights = [
        "kept": TextQuote(exact: "Rivers carry the snow of the mountains", suffix: "down to the sea"),
        "moved": TextQuote(exact: "they feed farms, towns and the forests that grow thick on their banks", prefix: "Along the way"),
        "gone": TextQuote(exact: "the people who live beside them build their houses up on stilts", prefix: "every year, and"),
    ]

    static func wholeSecond() -> Date {
        Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
    }

    static func site(_ sentences: [String] = sentences) -> StubFetcher {
        ReadingCopyTests.site(page: ReadingCopyTests.page(paragraphs: sentences))
    }

    @Test func aPageTheSiteSaysIsTheSameIsNotReadAgain() async throws {
        let item = try ReadingCopyTests.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: item) }
        let made = Date(timeIntervalSince1970: 1_000_000)
        let first = try #require(try await ReadingCopyMaker(fetcher: Self.site()).make(url: ReadingCopyTests.article, itemDirectory: item, now: made))
        #expect(first.etag == "\"abc\"")
        #expect(first.textDigest != nil)

        let later = made.addingTimeInterval(40 * 86_400)
        let maker = ReadingCopyMaker(fetcher: ValidatingFetcher(site: Self.site(Self.edited), etag: "\"abc\""))
        #expect(try await maker.update(url: ReadingCopyTests.article, itemDirectory: item, previous: first, now: later) == .unchanged)
        let copy = try #require(ReadingCopy.load(fromItemDirectory: item))
        #expect(copy.checkedAt == later)
        #expect(copy.madeAt == made)
        #expect(copy.updatedAt == nil)
    }

    @Test func theSameWordsAreUnchanged() async throws {
        let item = try ReadingCopyTests.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: item) }
        let first = try #require(try await ReadingCopyMaker(fetcher: Self.site()).make(url: ReadingCopyTests.article, itemDirectory: item))
        // Whole seconds: `copy.json` keeps no fractions.
        let later = Self.wholeSecond().addingTimeInterval(8 * 86_400)
        #expect(try await ReadingCopyMaker(fetcher: Self.site()).update(url: ReadingCopyTests.article, itemDirectory: item, previous: first, now: later) == .unchanged)
        #expect(ReadingCopy.load(fromItemDirectory: item)?.checkedAt == later)
    }

    @Test func aChangedArticleIsCopiedAgainWithItsHighlightsFoundAgain() async throws {
        let item = try ReadingCopyTests.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: item) }
        let first = try #require(try await ReadingCopyMaker(fetcher: Self.site()).make(
            url: ReadingCopyTests.article, itemDirectory: item, highlights: Self.highlights
        ))
        // A first copy's highlights are as they were saved.
        #expect(first.placements == nil)

        let later = Date().addingTimeInterval(31 * 86_400)
        let update = try await ReadingCopyMaker(fetcher: Self.site(Self.edited)).update(
            url: ReadingCopyTests.article, itemDirectory: item, previous: first, highlights: Self.highlights, now: later
        )
        guard case .made(let copy) = update else {
            Issue.record("No new copy: \(update)")
            return
        }
        #expect(copy.updatedAt == later)
        #expect(copy.placements?["kept"] == nil)
        #expect(copy.placements?["moved"]?.state == .moved)
        #expect(copy.placements?["moved"]?.quote?.exact.hasSuffix("grow thickly on their banks") == true)
        #expect(copy.placements?["gone"] == .missing)
        #expect(copy.missingHighlights(among: Self.highlights.keys) == 1)
        let page = try String(contentsOf: try #require(ReadingCopy.document(inItemDirectory: item)), encoding: .utf8)
        #expect(page.contains("grow thickly"))
        #expect(!page.contains("stilts"))
    }

    @Test func aMuchShorterArticleOrAnErrorKeepsTheCopy() async throws {
        let item = try ReadingCopyTests.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: item) }
        let first = try #require(try await ReadingCopyMaker(fetcher: Self.site()).make(url: ReadingCopyTests.article, itemDirectory: item))
        let half = Array(Self.sentences.prefix(6))
        #expect(try await ReadingCopyMaker(fetcher: Self.site(half)).update(url: ReadingCopyTests.article, itemDirectory: item, previous: first) == .kept)
        #expect(try await ReadingCopyMaker(fetcher: ReadingCopyTests.site(status: 404)).update(url: ReadingCopyTests.article, itemDirectory: item, previous: first) == .kept)
        let signIn = "<html><head><title>Sign in</title></head><body><p>Please sign in.</p></body></html>"
        #expect(try await ReadingCopyMaker(fetcher: ReadingCopyTests.site(page: signIn)).update(url: ReadingCopyTests.article, itemDirectory: item, previous: first) == .kept)
        await #expect(throws: ReadingCopyMaker.TemporaryFailure.self) {
            try await ReadingCopyMaker(fetcher: ReadingCopyTests.site(status: 503)).update(url: ReadingCopyTests.article, itemDirectory: item, previous: first)
        }
        let page = try String(contentsOf: try #require(ReadingCopy.document(inItemDirectory: item)), encoding: .utf8)
        #expect(page.contains("stilts"))
    }

    @Test func copiesDueAreQueuedAndBroughtUpToDate() async throws {
        let harness = try PipelineHarness()
        let now = Self.wholeSecond()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: ReadingCopyTests.article)
        try await harness.capture(envelope, now: now)
        await harness.runner(fetcher: Self.site()).drain(now: now)
        let directory = harness.itemsDirectory.appending(path: envelope.id.rawValue)
        #expect(ReadingCopy.document(inItemDirectory: directory) != nil)

        let runner = harness.runner(fetcher: Self.site(Self.edited))
        let monthly: TimeInterval = 30 * 86_400
        #expect(await runner.queueCopyUpdates(every: monthly, now: now.addingTimeInterval(10 * 86_400)) == 0)
        let later = now.addingTimeInterval(31 * 86_400)
        #expect(await runner.queueCopyUpdates(every: monthly, now: later) == 1)
        #expect(await runner.queueCopyUpdates(every: monthly, now: later) == 0)
        await runner.drain(now: later)
        #expect(ReadingCopy.load(fromItemDirectory: directory)?.updatedAt == later)

        // Saved and not opened for more than 6 months: left as it is.
        #expect(await runner.queueCopyUpdates(every: monthly, now: now.addingTimeInterval(200 * 86_400)) == 0)
    }

    @Test func refreshCopyByHand() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: ReadingCopyTests.article)
        try await harness.capture(envelope, now: now)
        let runner = harness.runner(fetcher: Self.site())
        await runner.setCopyDownloadsAllowed { false }
        await runner.drain(now: now)
        let id = envelope.id.rawValue
        #expect(await runner.refreshReadingCopy(itemID: id, now: now) == .made)
        #expect(await runner.refreshReadingCopy(itemID: id, now: now) == .unchanged)
        #expect(await harness.runner(fetcher: Self.site(Self.edited)).refreshReadingCopy(itemID: id, now: now) == .updated)
        #expect(await harness.runner(fetcher: ReadingCopyTests.site(status: 503)).refreshReadingCopy(itemID: id, now: now) == .failed)
    }

    @Test func onCellularCopiesWait() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: ReadingCopyTests.article)
        try await harness.capture(envelope, now: now)
        let runner = harness.runner(fetcher: Self.site())
        await runner.setCopyDownloadsAllowed { false }
        await runner.drain(now: now)
        let directory = harness.itemsDirectory.appending(path: envelope.id.rawValue)
        #expect(ReadingCopy.document(inItemDirectory: directory) == nil)
        #expect(try await harness.queue.count() == 1)

        // Wi-Fi again: made now, not in an hour.
        await runner.setCopyDownloadsAllowed { true }
        await runner.retryCopiesNow(now: now)
        await runner.drain(now: now)
        #expect(ReadingCopy.document(inItemDirectory: directory) != nil)
        #expect(try await harness.queue.count() == 0)
    }

    @Test func withProAndOriginalFilesACopyIsPackedForICloud() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: ReadingCopyTests.article)
        try await harness.capture(envelope, now: now)
        let runner = harness.runner(fetcher: Self.site())
        await runner.setKeepsCopiesInCloud(true)
        await runner.drain(now: now)
        let id = envelope.id.rawValue
        let pack = try #require(try await harness.repository.attachments(forItem: id).first { $0.id == "\(id)-readerpack" })
        #expect(pack.fileName == ReadingCopy.packName)
        #expect(pack.syncPolicy == .ifEnabled)
        #expect(pack.role == .archive)
        #expect(FileManager.default.fileExists(atPath: harness.itemsDirectory.appending(path: "\(id)/reader.pack").path(percentEncoded: false)))
    }
}
