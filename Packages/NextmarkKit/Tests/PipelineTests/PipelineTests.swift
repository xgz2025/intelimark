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
import Intelligence
@testable import Pipeline

/// Serves one canned response for every URL, or throws.
struct StubFetcher: PageFetcher {
    let respond: @Sendable (URL) throws -> FetchedResource

    static func html(_ html: String, status: Int = 200) -> StubFetcher {
        StubFetcher { url in
            FetchedResource(data: Data(html.utf8), mimeType: "text/html", textEncodingName: "utf-8", finalURL: url, statusCode: status)
        }
    }

    func fetch(_ url: URL) async throws -> FetchedResource { try respond(url) }
}

struct PipelineHarness {
    let root = FileManager.default.temporaryDirectory.appending(path: "PipelineTests-\(UUID().uuidString)")
    let database: LibraryDatabase
    let store: EnvelopeStore

    init() throws {
        database = try LibraryDatabase.inMemory()
        store = EnvelopeStore(inboxURL: root.appending(path: "Inbox"))
    }

    var itemsDirectory: URL { root.appending(path: "Items") }
    var repository: ItemRepository { ItemRepository(database: database) }
    var queue: JobQueue { JobQueue(database: database) }

    func capture(_ envelope: CaptureEnvelope, now: Date) async throws {
        try store.commit(envelope)
        try await Ingestor(store: store, database: database, itemsDirectory: itemsDirectory).ingestPending(now: now)
    }

    func runner(
        fetcher: any PageFetcher,
        understander: any ItemUnderstander = HeuristicUnderstander(),
        embedder: (any EmbeddingProvider)? = nil
    ) -> PipelineRunner {
        PipelineRunner(
            database: database,
            itemsDirectory: itemsDirectory,
            extractor: ItemExtractor(fetcher: fetcher, imageAnalyzer: nil),
            understander: understander,
            embedder: embedder
        )
    }
}

struct PipelineTests {
    static let productPage = """
        <html lang="en"><head>
        <meta property="og:title" content="Aeron Chair"><meta property="og:site_name" content="Herman Miller">
        <script type="application/ld+json">{"@type":"Product","name":"Aeron Chair","offers":{"price":1395,"priceCurrency":"USD"}}</script>
        </head><body><nav>Menu</nav><article><p>Twelve-year warranty.</p></article></body></html>
        """

    @Test func captureFlowsThroughExtractAndUnderstand() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet,
            url: URL(string: "https://www.youtube.com/watch?v=abc"), title: "Knife skills for beginners"
        )
        try await harness.capture(envelope, now: now)

        let ran = await harness.runner(fetcher: StubFetcher.html("gone", status: 404)).drain(now: now)
        #expect(ran == 3)   // extract → understand → embed (placeholder)

        let item = try #require(try await harness.repository.item(id: envelope.id.rawValue))
        // The fallback keeps the captured title whole rather than writing its own.
        #expect(item.aiTitle == nil)
        #expect(item.displayTitle == "Knife skills for beginners")
        #expect(item.semanticKind == .video)
        #expect(item.extractVersion == PipelineRunner.extractVersion)
        #expect(item.derivedVersion == 0)   // heuristic results are provisional
        #expect(try await harness.queue.count() == 0)
    }

    @Test func extractedFactsAreStoredAndSearchable() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://store.example.com/aeron"), userIntent: .buy
        )
        try await harness.capture(envelope, now: now)
        await harness.runner(fetcher: StubFetcher.html(Self.productPage)).drain(now: now)

        let item = try #require(try await harness.repository.item(id: envelope.id.rawValue))
        #expect(item.sourceTitle == "Aeron Chair")         // filled because the capture had none
        #expect(item.siteName == "Herman Miller")
        #expect(item.contentText == "Twelve-year warranty.")
        #expect(item.structuredKind == .product)
        #expect(item.typedFields?.product?.price == 1395)
        // The heuristic would call this an article; the page's own schema.org data wins.
        #expect(item.semanticKind == .product)
        #expect(item.intent == .buy)

        let results = try await harness.repository.search("warranty")
        #expect(results.map(\.id) == [envelope.id.rawValue])
    }

    static let eventPage = """
        <html><head><script type="application/ld+json">
        {"@type":"MusicEvent","name":"Autumn concert","startDate":"2026-11-21T19:30:00+09:00",
         "location":{"@type":"Place","name":"Budokan","address":"Tokyo"}}
        </script></head>
        <body><article><p>Autumn concert at Budokan. Tickets on sale until November 1, 2026.</p></article></body></html>
        """

    /// Stands in for the on-device model: a non-provisional understander.
    struct ModelStandIn: ItemUnderstander {
        func understand(_ input: UnderstandingInput) async throws -> Understanding {
            Understanding(
                title: "From the model", summary: "", semanticKind: .other, likelyIntent: .reference,
                keywords: [], producer: "stand-in", isProvisional: false
            )
        }
    }

    @Test func structuredEventFactsComeFirst() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://tickets.example.com/autumn"))
        try await harness.capture(envelope, now: now)
        await harness.runner(fetcher: StubFetcher.html(Self.eventPage)).drain(now: now)

        let item = try #require(try await harness.repository.item(id: envelope.id.rawValue))
        #expect(item.semanticKind == .event)
        let first = try #require(item.dates.first)
        #expect(first.role == .eventStart)
        #expect(first.source == .structured)
        #expect(first.date == ISO8601DateFormatter().date(from: "2026-11-21T10:30:00Z"))
        #expect(item.places == [ItemPlace(name: "Budokan", address: "Tokyo", source: .structured)])
    }

    @Test func provisionalResultsAreRequeuedOnceTheModelIsAvailable() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .services, text: "Ideas for the trip")
        try await harness.capture(envelope, now: now)
        await harness.runner(fetcher: StubFetcher.html("")).drain(now: now)

        let modelRunner = harness.runner(fetcher: StubFetcher.html(""), understander: ModelStandIn())
        #expect(await modelRunner.requeueStaleUnderstanding(now: now) == 1)
        #expect(await modelRunner.requeueStaleUnderstanding(now: now) == 0)   // already queued
        await modelRunner.drain(now: now)

        let item = try #require(try await harness.repository.item(id: envelope.id.rawValue))
        #expect(item.aiTitle == "From the model")
        #expect(item.derivedVersion == PipelineRunner.understandVersion)
        #expect(await modelRunner.requeueStaleUnderstanding(now: now) == 0)
    }

    @Test func capturedTitleIsNeverReplaced() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://store.example.com/aeron"), title: "My chair research"
        )
        try await harness.capture(envelope, now: now)
        await harness.runner(fetcher: StubFetcher.html(Self.productPage)).drain(now: now)

        let item = try #require(try await harness.repository.item(id: envelope.id.rawValue))
        #expect(item.sourceTitle == "My chair research")
    }

    /// Two products shared in a row are read side by side, and still end up in one
    /// comparison group, not one each.
    @Test func productsReadSideBySideShareOneComparisonGroup() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let first = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://one.example.com/aeron"))
        let second = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://two.example.com/aeron"))
        try await harness.capture(first, now: now)
        try await harness.capture(second, now: now)
        let page = """
            <html lang="en"><head><title>Herman Miller Aeron Ergonomic Office Chair</title>
            <script type="application/ld+json">{"@type":"Product","name":"Herman Miller Aeron Ergonomic Office Chair",\
            "brand":{"@type":"Brand","name":"Herman Miller"},"offers":{"price":1395,"priceCurrency":"USD"}}</script>
            </head><body><p>Twelve-year warranty.</p></body></html>
            """
        await harness.runner(fetcher: StubFetcher.html(page)).drain(now: now)

        for id in [first.id.rawValue, second.id.rawValue] {
            let item = try #require(try await harness.repository.item(id: id))
            #expect(item.typedFields?.product?.price == 1395)
        }
        var previews: [SuggestionPreview] = []
        for try await snapshot in GroupRepository(database: harness.database).suggestionPreviews() {
            previews = snapshot
            break
        }
        let both = Set([first.id.rawValue, second.id.rawValue])
        #expect(previews.filter { Set($0.items.map(\.id)).isSuperset(of: both) }.count == 1)
        #expect(previews.filter { !Set($0.items.map(\.id)).isDisjoint(with: both) }.count == 1)
    }

    @Test func offlineExtractionRetriesThenFallsThroughToUnderstand() async throws {
        let harness = try PipelineHarness()
        var now = Date()
        let envelope = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://example.com/post"), title: "Saved offline"
        )
        try await harness.capture(envelope, now: now)
        let runner = harness.runner(fetcher: StubFetcher { _ in throw URLError(.notConnectedToInternet) })

        #expect(await runner.drain(now: now) == 1)
        #expect(try await harness.queue.next(now: now) == nil)              // backed off
        #expect(try await harness.queue.next(now: now.addingTimeInterval(61))?.stage == .extract)

        // Eleven more failures (about two days) exhaust the retries; Understand then runs on what we have.
        for _ in 0..<11 {
            now = now.addingTimeInterval(7 * 60 * 60)
            await runner.drain(now: now)
        }
        let item = try #require(try await harness.repository.item(id: envelope.id.rawValue))
        #expect(item.displayTitle == "Saved offline")
        #expect(item.extractVersion == 0)
        #expect(try await harness.queue.count() == 0)
    }

    /// A new save is read beside a busy pass: its extract, not the older jobs before it
    /// (an embedding waiting for its model), nor what follows its own read.
    @Test func newSavesAreReadAheadOfOtherWork() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let older = CaptureEnvelope(id: ULID(), device: "d", surface: .services, text: "an older note")
        try await harness.capture(older, now: now.addingTimeInterval(-60))
        // Its extract is under way in the pass (claimed, so put off past now).
        try #require(try await harness.queue.claimNext(now: now)?.stage == .extract)
        try await harness.queue.enqueue(.embed, itemID: older.id.rawValue, notBefore: now.addingTimeInterval(-30))

        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://store.example.com/aeron"))
        try await harness.capture(envelope, now: now)
        // The queue's own order would give the older embedding first.
        #expect(try await harness.queue.next(now: now)?.stage == .embed)

        let ran = await harness.runner(fetcher: StubFetcher.html(Self.productPage)).readNewSaves(limit: 10, now: now)
        #expect(ran == 1)
        let item = try #require(try await harness.repository.item(id: envelope.id.rawValue))
        #expect(item.extractVersion == PipelineRunner.extractVersion)
        #expect(item.typedFields?.product?.price == 1395)
        // The older embedding and the new save's understanding wait for the pass.
        #expect(try await harness.queue.claimNext(now: now, stages: [.extract]) == nil)
        #expect(try await harness.queue.next(now: now)?.stage == .embed)
    }

    @Test func aJobThatNeverFinishesIsGivenUpNotReplayed() async throws {
        let harness = try PipelineHarness()
        var now = Date()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .services, text: "a note")
        try await harness.capture(envelope, now: now)
        // Claimed, then the app dies before finishing, again and again.
        for _ in 0..<PipelineRunner.maxAttempts(for: .extract) {
            let job = try #require(try await harness.queue.claimNext(now: now))
            #expect(job.stage == .extract)
            #expect(try await harness.queue.claimNext(now: now) == nil)   // put off, not handed straight back
            now = now.addingTimeInterval(7 * 60 * 60)
        }
        await harness.runner(fetcher: StubFetcher.html("")).drain(now: now)
        let item = try #require(try await harness.repository.item(id: envelope.id.rawValue))
        #expect(item.extractVersion == 0)          // given up on, and nothing left queued
        #expect(try await harness.queue.count() == 0)
    }

    @Test func enrichmentSlowsDownWhenHotOrSavingPower() {
        #expect(PowerBudget.budget(thermal: .nominal, lowPower: false) == .full)
        #expect(PowerBudget.budget(thermal: .fair, lowPower: true) == .reduced)
        #expect(PowerBudget.budget(thermal: .serious, lowPower: false) == .reduced)
        #expect(PowerBudget.budget(thermal: .critical, lowPower: false) == .paused)
        #expect(PowerBudget.paused.batchSize == 0)
    }

    @Test func failingJobsAreRetriedWithBackoff() async throws {
        struct Failing: ItemUnderstander {
            func understand(_ input: UnderstandingInput) async throws -> Understanding {
                throw CancellationError()
            }
        }
        let harness = try PipelineHarness()
        let now = Date()
        try await harness.capture(CaptureEnvelope(id: ULID(), device: "d", surface: .services, text: "a note"), now: now)

        let runner = harness.runner(fetcher: StubFetcher.html(""), understander: Failing())
        #expect(await runner.drain(now: now) == 2)   // extract succeeds, understand fails

        #expect(try await harness.queue.count() == 1)
        #expect(try await harness.queue.next(now: now) == nil)                          // backed off…
        #expect(try await harness.queue.next(now: now.addingTimeInterval(61)) != nil)   // …for one minute
    }

    // MARK: Embed

    /// Returns a fixed vector, or throws; `currentModelID` decides which vectors are stale.
    struct StubEmbedder: EmbeddingProvider {
        var error: EmbeddingError?
        var currentModelID = "stub#1"

        func embed(_ text: String) async throws -> TextEmbedding {
            if let error { throw error }
            return TextEmbedding(modelID: currentModelID, vector: [0.6, 0.8])
        }

        func isCurrent(_ modelID: String) async -> Bool { modelID == currentModelID }
    }

    @Test func understoodItemsAreEmbedded() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .services, text: "Ideas for the trip")
        try await harness.capture(envelope, now: now)
        // extract → understand → embed → group
        #expect(await harness.runner(fetcher: StubFetcher.html(""), embedder: StubEmbedder()).drain(now: now) == 4)

        let embedding = try #require(try await harness.repository.embedding(forItem: envelope.id.rawValue))
        #expect(embedding.modelID == "stub#1")
        #expect(embedding.floats == [0.6, 0.8])
        #expect(try await harness.queue.count() == 0)
    }

    @Test func missingModelAssetsAreRetriedButUnsupportedTextIsNot() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .services, text: "Ideas for the trip")
        try await harness.capture(envelope, now: now)

        await harness.runner(fetcher: StubFetcher.html(""), embedder: StubEmbedder(error: .assetsUnavailable)).drain(now: now)
        #expect(try await harness.queue.next(now: now.addingTimeInterval(61))?.stage == .embed)

        await harness.runner(fetcher: StubFetcher.html(""), embedder: StubEmbedder(error: .unsupportedLanguage))
            .drain(now: now.addingTimeInterval(61))
        #expect(try await harness.queue.count() == 0)
        #expect(try await harness.repository.embedding(forItem: envelope.id.rawValue) == nil)
    }

    @Test func missingAndOutdatedVectorsAreRequeued() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(id: ULID(), device: "d", surface: .services, text: "Ideas for the trip")
        try await harness.capture(envelope, now: now)
        await harness.runner(fetcher: StubFetcher.html("")).drain(now: now)   // no embedder yet

        let runner = harness.runner(fetcher: StubFetcher.html(""), embedder: StubEmbedder())
        #expect(await harness.runner(fetcher: StubFetcher.html("")).requeueStaleEmbeddings(now: now) == 0)
        #expect(await runner.requeueStaleEmbeddings(now: now) == 1)
        #expect(await runner.requeueStaleEmbeddings(now: now) == 0)    // already queued
        await runner.drain(now: now)
        #expect(await runner.requeueStaleEmbeddings(now: now) == 0)

        // An OS update replaced the model: vectors from the old one are recomputed.
        let updated = harness.runner(fetcher: StubFetcher.html(""), embedder: StubEmbedder(currentModelID: "stub#2"))
        #expect(await updated.requeueStaleEmbeddings(now: now) == 1)
        await updated.drain(now: now)
        #expect(try await harness.repository.embedding(forItem: envelope.id.rawValue)?.modelID == "stub#2")
    }

    @Test func embeddingTextPutsTheUsersWordsFirst() async throws {
        let harness = try PipelineHarness()
        let now = Date()
        let envelope = CaptureEnvelope(
            id: ULID(), device: "d", surface: .shareSheet, url: URL(string: "https://example.com/aeron"),
            title: "Aeron Chair", selection: TextQuote(exact: "Twelve-year warranty"), userNote: "for the new desk"
        )
        try await harness.capture(envelope, now: now)
        var item = try #require(try await harness.repository.item(id: envelope.id.rawValue))
        item.summary = "An office chair."
        item.keywords = ["chair", "office"]
        item.contentText = String(repeating: "page text ", count: 500)

        let lines = PipelineRunner.embeddingText(for: item).components(separatedBy: "\n")
        #expect(Array(lines.prefix(5)) == ["Aeron Chair", "for the new desk", "An office chair.", "Twelve-year warranty", "chair, office"])
        #expect(lines.last?.count == 1_000)
    }

    /// Every highlight of a page, with its note, is what the AI reads and what its vector
    /// stands for (Docs/highlights.md).
    @Test func allOfAPagesHighlightsAreUnderstoodAndEmbedded() throws {
        let envelope = CaptureEnvelope(
            id: ULID(), device: "d", surface: .safariExtension, url: URL(string: "https://example.com/essay"),
            title: "An Essay", selection: TextQuote(exact: "The first passage.")
        )
        var item = ItemRecord(envelope: envelope)
        item.contentText = "The whole essay."
        let highlights = [
            HighlightRecord(id: envelope.id.rawValue, itemID: item.id, anchor: nil, quote: "The first passage.", createdAt: Date()),
            HighlightRecord(id: "b", itemID: item.id, anchor: nil, quote: "A second passage.", note: "why it matters", createdAt: Date()),
        ]
        let input = PipelineRunner.understandingInput(for: item, highlights: highlights)
        #expect(input.text == "The whole essay.")
        #expect(input.highlight == "The first passage.\n\nA second passage.\nwhy it matters")
        let text = PipelineRunner.embeddingText(for: item, highlights: highlights)
        #expect(text.contains("A second passage.\nwhy it matters"))
        // Without highlight records, the text it was saved with.
        #expect(PipelineRunner.understandingInput(for: item).highlight == "The first passage.")
    }
}
