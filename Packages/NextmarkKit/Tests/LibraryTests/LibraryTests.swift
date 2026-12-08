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
import GRDB
import Model
import Capture
@testable import Library

struct LibraryTests {
    let database: LibraryDatabase
    let store: EnvelopeStore
    let ingestor: Ingestor

    init() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "LibraryTests-\(UUID().uuidString)")
        database = try LibraryDatabase.inMemory()
        store = EnvelopeStore(inboxURL: root.appending(path: "Inbox"))
        ingestor = Ingestor(store: store, database: database, itemsDirectory: root.appending(path: "Items"))
    }

    @Test func savingAProductPageAgainRefreshesTheSavedProduct() async throws {
        let first = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet,
            url: URL(string: "https://www.amazon.com/Wool-Coat/dp/B0ABC12345/ref=sr_1_3?tag=x"), title: "Wool Coat"
        )
        try store.commit(first)
        try await ingestor.ingestPending()
        let repository = ItemRepository(database: database)
        // The product as the extract stage would leave it.
        let recorded = try await repository.recordPrice(120, currency: "USD", forItem: first.id.rawValue)
        #expect(recorded == nil)
        try await database.writer.write { db in try db.execute(sql: "DELETE FROM job") }

        let again = CaptureEnvelope(
            id: ULID(), device: "d", surface: .safariExtension,
            url: URL(string: "https://amazon.com/dp/B0ABC12345?psc=1"), title: "Wool Coat"
        )
        try store.commit(again)
        let ingested = try await ingestor.ingestPending()
        #expect(ingested == [first.id.rawValue])
        #expect(try await repository.item(id: again.id.rawValue) == nil)
        #expect(try store.committedCaptures().isEmpty)
        let jobs = try await database.writer.read { db in try JobRecord.filter(Column("itemID") == first.id.rawValue).fetchCount(db) }
        #expect(jobs == 1)

        // A highlight is never taken for the product saved again: on a link of its own
        // (no product key matching), it's a save of its own.
        let highlight = CaptureEnvelope(
            id: ULID(), device: "d", surface: .safariExtension,
            url: URL(string: "https://amazon.com/dp/B0ABC12345"), title: "Wool Coat", selection: TextQuote(exact: "100% wool")
        )
        try store.commit(highlight)
        #expect(try await ingestor.ingestPending() == [highlight.id.rawValue])
    }

    /// Another size of a product saved from its page is another item, not the one saved
    /// renamed: Amazon's page for the 512GB iPhone gives the 256GB one as its canonical
    /// link, and a shop whose link stays the same tells its variants apart by name.
    /// Pinned (as Mail and Notes pin): kept with the item, and unpinned again.
    @Test func anItemIsPinnedAndUnpinned() async throws {
        let saved = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://example.com/essay"), title: "An Essay")
        try store.commit(saved)
        try await ingestor.ingestPending()
        let repository = ItemRepository(database: database)
        let id = saved.id.rawValue
        let pinnedAt = Date(timeIntervalSince1970: 1_900_000_000)
        try await repository.setPinned(true, forItem: id, now: pinnedAt)
        let pinned = try #require(try await repository.item(id: id))
        #expect(pinned.pinned)
        #expect(pinned.updatedAt == pinnedAt)
        try await repository.setPinned(false, forItem: id)
        #expect(try await repository.item(id: id)?.pinned == false)
    }

    @Test func anotherVariantIsANewItem() async throws {
        let repository = ItemRepository(database: database)
        let base = "https://www.amazon.co.jp/%E6%95%B4%E5%82%99%E6%B8%88%E3%81%BF%E5%93%81-Apple-iPhone18-Pro"
        let smaller = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: base + "/dp/B0HLQ8P3F9/ref=sr_1_1?th=1"),
            title: "Apple iPhone 18 Pro 256GB バーガンディ SIMフリー"
        )
        try store.commit(smaller)
        try await ingestor.ingestPending()
        try await repository.recordPrice(158_000, currency: "JPY", forItem: smaller.id.rawValue)
        try await database.writer.write { db in try db.execute(sql: "DELETE FROM job") }

        let larger = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: base + "/dp/B0HLQG25D5/ref=sr_1_1?th=1"),
            title: "Apple iPhone 18 Pro 512GB バーガンディ SIMフリー",
            pageContext: PageContext(canonicalURL: URL(string: base + "/dp/B0HLQ8P3F9"),
                                     meta: ["laterwise:name": "Apple iPhone 18 Pro 512GB バーガンディ SIMフリー"])
        )
        try store.commit(larger)
        #expect(try await ingestor.ingestPending() == [larger.id.rawValue])
        #expect(try await repository.item(id: smaller.id.rawValue)?.typedFields?.product?.name?.contains("256GB") == true)
        // Its own link is its own ASIN's, not the main variant's the page names.
        #expect(try await repository.item(id: larger.id.rawValue)?.canonicalURL?.contains("B0HLQG25D5") == true)
        #expect(ItemRecord.canonicalLink(URL(string: "https://www.example.com/a?utm_source=x"), of: URL(string: "https://www.example.com/a?utm_source=y&id=1"))?
            .absoluteString == "https://www.example.com/a?utm_source=x")

        // The same link with another colour picked on its page.
        let link = "https://store.shopping.yahoo.co.jp/shop/item-123.html"
        let black = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: link), title: "ケース ブラック")
        try store.commit(black)
        try await ingestor.ingestPending()
        try await repository.recordPrice(1980, currency: "JPY", forItem: black.id.rawValue)
        try await database.writer.write { db in try db.execute(sql: "DELETE FROM job") }
        let white = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: link), title: "ケース ホワイト",
                                    pageContext: PageContext(meta: ["laterwise:name": "ケース ホワイト"]))
        try store.commit(white)
        #expect(try await ingestor.ingestPending() == [white.id.rawValue])
        // The same colour again is the same item, refreshed.
        let blackAgain = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: link), title: "ケース ブラック",
                                         pageContext: PageContext(meta: ["laterwise:name": "ケース ブラック"]))
        try store.commit(blackAgain)
        #expect(try await ingestor.ingestPending() == [black.id.rawValue])
    }

    @Test func ingestsALinkWithAHighlight() async throws {
        let envelope = CaptureEnvelope(
            id: ULID(),
            device: "d",
            surface: .shareSheet,
            url: URL(string: "https://example.com/ramen"),
            title: "Best ramen in Kyoto",
            selection: TextQuote(exact: "open until midnight"),
            userIntent: .go,
            userNote: "for the trip"
        )
        try store.commit(envelope)

        let ingested = try await ingestor.ingestPending()
        #expect(ingested == [envelope.id.rawValue])
        #expect(try store.committedCaptures().isEmpty)

        let item = try #require(try await ItemRepository(database: database).item(id: envelope.id.rawValue))
        #expect(item.kind == .link)
        #expect(item.status == .inbox)
        #expect(item.intent == .go)
        #expect(item.note == "for the trip")
        #expect(item.text == "open until midnight")
        guard case .web(let fragmentURL, _)? = item.anchor else {
            Issue.record("Expected a web anchor")
            return
        }
        #expect(fragmentURL.absoluteString.hasSuffix("#:~:text=open%20until%20midnight"))
        #expect(try await JobQueue(database: database).count() == 1)
    }

    /// "Remind me to read it tonight", chosen in the Save sheet, is an action on the item.
    @Test func aReminderChosenWhenSavingIsAnAction() async throws {
        // Whole seconds: the database keeps dates to the millisecond.
        let tonight = Date(timeIntervalSinceReferenceDate: (Date().timeIntervalSinceReferenceDate + 6 * 3600).rounded())
        let envelope = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://example.com/essay"),
            userIntent: .read, remindAt: tonight
        )
        try store.commit(envelope)
        try await ingestor.ingestPending()
        let actions = ActionRepository(database: database)
        let reminder = try #require(try await database.writer.read { db in
            try ActionRecord.filter(Column("itemID") == envelope.id.rawValue).fetchOne(db)
        })
        #expect(reminder.isTimedReminder)
        #expect(reminder.remindAt == tonight)
        #expect(reminder.dueAt == tonight)
        #expect(try await actions.timedReminderCount() == 1)
        // Done, it no longer counts against Free's one.
        _ = try await actions.setDone(true, forAction: reminder.id)
        #expect(try await actions.timedReminderCount() == 0)
    }

    /// A link saved again (tracking parameters aside) is the one already there, back in
    /// Later, and said so; a highlight on it is a new save.
    @Test func aLinkSavedAgainIsTheOneAlreadyThere() async throws {
        let first = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://www.example.com/essay/"))
        try store.commit(first)
        try await ingestor.ingestPending()
        let repository = ItemRepository(database: database)
        try await repository.setStatus(.done, forItem: first.id.rawValue)

        let again = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://example.com/essay?utm_source=x"), userIntent: .read
        )
        try store.commit(again)
        let report = try await ingestor.ingestPendingReportingFailures()
        #expect(report.ingested == [first.id.rawValue])
        #expect(report.alreadySaved.map(\.itemID) == [first.id.rawValue])
        #expect(try await repository.item(id: again.id.rawValue) == nil)
        let item = try #require(try await repository.item(id: first.id.rawValue))
        #expect(item.status == .inbox)
        #expect(item.intent == .read)
        #expect(try await repository.savedLinkDates().keys.contains("example.com/essay"))

        let highlight = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://example.com/essay"),
            selection: TextQuote(exact: "a line")
        )
        // A highlight on it joins it (Docs/highlights.md).
        try store.commit(highlight)
        #expect(try await ingestor.ingestPending() == [first.id.rawValue])
        #expect(try await repository.highlights(forItem: first.id.rawValue).map(\.quote) == ["a line"])
    }

    /// Pages naming their site's front page as where they live: each is its own item, at
    /// its own link. A page naming another of its own is known by that one.
    @Test func aPageNamingItsSitesFrontPageKeepsItsOwnLink() async throws {
        let front = PageContext(canonicalURL: URL(string: "https://www.example.com/"))
        let first = CaptureEnvelope(
            id: ULID(), device: "d", surface: .safariExtension, url: URL(string: "https://dev.to/someone/first"), pageContext: front
        )
        try store.commit(first)
        try await ingestor.ingestPending()
        let second = CaptureEnvelope(
            id: ULID(), device: "d", surface: .safariExtension, url: URL(string: "https://dev.to/someone/second"), pageContext: front
        )
        try store.commit(second)
        let report = try await ingestor.ingestPendingReportingFailures()
        #expect(report.ingested == [second.id.rawValue])
        #expect(report.alreadySaved.isEmpty)
        let repository = ItemRepository(database: database)
        #expect(try await repository.item(id: second.id.rawValue)?.canonicalURL == "https://dev.to/someone/second")

        #expect(ItemRecord.canonicalLink(URL(string: "https://www.example.com/a"), of: URL(string: "https://dev.to/a"))
            == URL(string: "https://www.example.com/a"))
        #expect(ItemRecord.canonicalLink(URL(string: "https://example.com"), of: URL(string: "https://example.com/?p=12"))
            == URL(string: "https://example.com/?p=12"))
        #expect(ItemRecord.canonicalLink(URL(string: "https://example.com/"), of: URL(string: "https://www.example.com/"))
            == URL(string: "https://example.com/"))
        #expect(ItemRecord.canonicalLink(nil, of: URL(string: "https://example.com/a")) == URL(string: "https://example.com/a"))
    }

    /// A scanned book page: titled by its book and page, and kept in the book's group,
    /// the same one for every page of that book.
    @Test func aBookPageIsKeptInItsBooksGroup() async throws {
        let groups = GroupRepository(database: database)
        let book = try await groups.bookGroup(named: "Thinking, Fast and Slow")
        #expect(try await groups.bookGroup(named: "thinking, fast and slow ") == book)
        let page = CaptureEnvelope(
            id: ULID(), device: "d", surface: .inApp, userIntent: .reference, userGroupID: book,
            userTitle: "Thinking, Fast and Slow · p. 42"
        )
        try store.commit(page)
        try await ingestor.ingestPending()
        let item = try #require(try await ItemRepository(database: database).item(id: page.id.rawValue))
        #expect(item.userTitle == "Thinking, Fast and Slow · p. 42")
        let members = try await database.writer.read { db in
            try MembershipRecord.filter(Column("groupID") == book).fetchAll(db).map(\.itemID)
        }
        #expect(members == [page.id.rawValue])
        #expect(try await groups.bookTitles() == ["Thinking, Fast and Slow"])
    }

    @Test func linkKeysLeaveOutTracking() {
        #expect(SavedLinks.key(URL(string: "https://www.example.com/a/?utm_campaign=1&fbclid=2#top")) == "example.com/a")
        #expect(SavedLinks.key(URL(string: "https://youtube.com/watch?v=abc&si=xyz")) == "youtube.com/watch?v=abc")
        #expect(SavedLinks.key(URL(string: "mailto:a@b.c")) == nil)
        #expect(Ingestor.originalName("0-report.pdf") == "report.pdf")
    }

    @Test func ingestionIsIdempotent() async throws {
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .services, text: "a quote")
        try store.commit(envelope)
        try await ingestor.ingestPending()
        try store.commit(envelope)          // e.g. the app crashed before removing the envelope
        try await ingestor.ingestPending()
        #expect(try await JobQueue(database: database).count() == 1)
    }

    @Test func movesPayloadFilesIntoTheItemDirectory() async throws {
        let id = ULID()
        let payload = try store.makePayloadDirectory(for: id)
        try Data([0xFF, 0xD8]).write(to: payload.appending(path: "0-photo.jpg"))
        let envelope = CaptureEnvelope(
            id: id, device: "d", surface: .shareSheet,
            payloadFiles: [PayloadFile(fileName: "0-photo.jpg", contentType: "public.jpeg", byteSize: 2)]
        )
        try store.commit(envelope)
        try await ingestor.ingestPending()

        let item = try #require(try await ItemRepository(database: database).item(id: id.rawValue))
        #expect(item.kind == .image)
        let moved = ingestor.itemsDirectory.appending(path: id.rawValue).appending(path: "0-photo.jpg")
        #expect(FileManager.default.fileExists(atPath: moved.path(percentEncoded: false)))
    }

    @Test func photosSharedTogetherAreOneItemEach() async throws {
        let id = ULID()
        let payload = try store.makePayloadDirectory(for: id)
        for name in ["0-photo.jpg", "1-photo.jpg", "2-receipt.jpg"] {
            try Data([0xFF, 0xD8]).write(to: payload.appending(path: name))
        }
        let envelope = CaptureEnvelope(
            id: id, device: "d", surface: .shareSheet, text: "Trip photos",
            payloadFiles: ["0-photo.jpg", "1-photo.jpg", "2-receipt.jpg"].map {
                PayloadFile(fileName: $0, contentType: "public.jpeg", byteSize: 2)
            }
        )
        try store.commit(envelope)
        try await ingestor.ingestPending()

        let items = try await database.writer.read { db in try ItemRecord.fetchAll(db) }
        #expect(items.count == 3)
        #expect(items.allSatisfy { $0.kind == .image })
        #expect(items.filter { $0.text == "Trip photos" }.map(\.id) == [id.rawValue])
        for item in items {
            let attachments = try await ItemRepository(database: database).attachments(forItem: item.id)
            #expect(attachments.count == 1)
        }
    }

    @Test func aLinkSharedWithAPictureIsTheLink() {
        let envelope = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://www.amazon.com/dp/B0ABC12345"),
            payloadFiles: [PayloadFile(fileName: "0-image.jpg", contentType: "public.jpeg")]
        )
        #expect(ItemKind.inferred(from: envelope) == .link)
    }

    /// Taobao's share sends its link with data of no known kind: not a file to keep.
    @Test func aLinksCompanionDataIsDroppedButNotItsPicture() {
        let envelope = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://e.tb.cn/h.abc"),
            payloadFiles: [
                PayloadFile(fileName: "0-data", contentType: "public.data"),
                PayloadFile(fileName: "1-image.jpg", contentType: "public.jpeg"),
                PayloadFile(fileName: "2-pass.pkpass", contentType: "com.apple.pkpass"),
            ]
        )
        let kept = Ingestor.droppingCompanionData(of: envelope)
        #expect(kept.payloadFiles.map(\.fileName) == ["1-image.jpg", "2-pass.pkpass"])

        // Without a link, a file is what was shared.
        var file = envelope
        file.url = nil
        #expect(Ingestor.droppingCompanionData(of: file).payloadFiles.count == 3)
    }

    @Test func fullTextSearchMatchesPrefixes() async throws {
        try store.commit(CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://a.example"), title: "Standing desk review"))
        try store.commit(CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://b.example"), title: "Kyoto ryokan list"))
        try await ingestor.ingestPending()

        let results = try await ItemRepository(database: database).search("ryok")
        #expect(results.map(\.sourceTitle) == ["Kyoto ryokan list"])
    }

    @Test func understandingNeverTouchesTheUserLayer() async throws {
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, text: "notes", userIntent: .read, userNote: "mine")
        try store.commit(envelope)
        try await ingestor.ingestPending()

        let repository = ItemRepository(database: database)
        let understanding = Understanding(
            title: "AI title", summary: "AI summary", semanticKind: .quote,
            likelyIntent: .reference, keywords: ["notes"], producer: "test"
        )
        try await repository.applyUnderstanding(understanding, toItem: envelope.id.rawValue, version: 3)

        let item = try #require(try await repository.item(id: envelope.id.rawValue))
        #expect(item.aiTitle == "AI title")
        #expect(item.keywords == ["notes"])
        #expect(item.derivedVersion == 3)
        #expect(item.intent == .read)
        #expect(item.note == "mine")
        #expect(item.displayTitle == "AI title")
    }

    @Test func filesSharedOnTheirOwnAreTitledByName() async throws {
        let id = ULID()
        let payload = try store.makePayloadDirectory(for: id)
        try Data("%PDF-1.4".utf8).write(to: payload.appending(path: "0-Lease agreement.pdf"))
        let envelope = CaptureEnvelope(
            id: id, device: "d", surface: .shareSheet,
            payloadFiles: [PayloadFile(fileName: "0-Lease agreement.pdf", contentType: "com.adobe.pdf", byteSize: 8)]
        )
        try store.commit(envelope)
        try await ingestor.ingestPending()

        let item = try #require(try await ItemRepository(database: database).item(id: id.rawValue))
        #expect(item.sourceTitle == "Lease agreement")
        #expect(item.displayTitle == "Lease agreement")
    }

    @Test func untitledItemsAreNamedByKind() {
        var item = ItemRecord(envelope: CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet))
        item.kind = .pdf
        #expect(item.displayTitle == "PDF Document")
        item.kind = .image
        item.imageDescription = "A receipt from a ramen shop"
        #expect(item.displayTitle == "A receipt from a ramen shop")
    }
}
