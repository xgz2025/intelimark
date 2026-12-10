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
import Intelligence
import Extraction
import Grouping

/// Drains the job queue one job at a time (Docs/architecture.md §5). Stages that
/// aren't built yet complete immediately so the queue never stalls.
public actor PipelineRunner {
    /// Bump when extraction changes; older items are re-run lazily (links saved in the
    /// last two weeks). 2: a page's first sentences where it has no description; a paper's
    /// web page (arXiv's HTML) with its abstract page's authors and abstract.
    public static let extractVersion = 2
    /// Bump when the Understand prompt or schema changes; older items are re-run lazily.
    /// Provisional (no-model) results are stored as version 0 so they are re-run too.
    public static let understandVersion = 2
    /// Bump when the Brief prompt or schema changes. Heuristic briefs are stored as 0.
    public static let briefVersion = 1
    /// Fewer characters of text than this from a shop's page: read it in a browser, so
    /// the summary has words to work with.
    static let fewWords = 400

    let queue: JobQueue
    let repository: ItemRepository
    let groups: GroupRepository
    private let extractor: ItemExtractor
    let readingCopies: ReadingCopyMaker
    private let understander: any ItemUnderstander
    let embedder: (any EmbeddingProvider)?
    let briefWriter: any GroupBriefWriter
    let itemsDirectory: URL

    // Group engine state (PipelineRunner+Groups.swift).
    let assigner: GroupAssigner
    let discovery: GroupDiscovery
    var groupSpaces: [String: (space: GroupSpace, computedAt: Date)] = [:]
    var lastDiscovery: Date?
    /// Groups whose Brief the model was too busy to write: when to try again, and how
    /// many times it has been busy, for a growing backoff.
    var briefRetries: [String: (after: Date, failures: Int)] = [:]
    /// Pro puts similar products in a comparison group itself; Free gets a suggestion.
    var comparesProductsAutomatically = false
    /// Comparison groups found for a product while comparing isn't on (Free): the
    /// app offers Pro for them.
    private var foundComparisons: Set<String> = []
    /// A product being grouped with similar ones (`oneAtATime`), and who waits for it.
    private var isGrouping = false
    private var groupingWaiters: [CheckedContinuation<Void, Never>] = []

    /// The comparison groups found since last asked.
    public func takeFoundComparisons() -> Set<String> {
        defer { foundComparisons = [] }
        return foundComparisons
    }

    public func setComparesProductsAutomatically(_ value: Bool) {
        comparesProductsAutomatically = value
    }

    /// Told what a product's price did when its page was read (a Safari refresh, say),
    /// so the app can say it reached its target.
    var priceObserver: (@Sendable (String, PriceCheckOutcome) async -> Void)?

    public func setPriceObserver(_ observer: @escaping @Sendable (String, PriceCheckOutcome) async -> Void) {
        priceObserver = observer
    }

    /// Whether reading copies may be downloaded now: not on cellular unless Download on
    /// Cellular is on (§5.13, O7). Asked as each copy's job runs.
    var copyDownloadsAllowed: @Sendable () -> Bool = { true }

    public func setCopyDownloadsAllowed(_ allowed: @escaping @Sendable () -> Bool) {
        copyDownloadsAllowed = allowed
    }

    /// Copies are packed for iCloud (Pro, with Sync Original Files on; O7).
    var keepsCopiesInCloud = false

    public func setKeepsCopiesInCloud(_ value: Bool) {
        keepsCopiesInCloud = value
    }

    /// Reads a shop's page as a browser shows it, for a shop link saved without a price
    /// or words to sum up (shared from the Amazon or Shein app, whose pages state
    /// neither to a plain request).
    var pageRenderer: PriceChecker.Renderer?

    public func setPageRenderer(_ renderer: @escaping PriceChecker.Renderer) {
        pageRenderer = renderer
    }

    /// - Parameters:
    ///   - itemsDirectory: where the ingestor keeps each item's files (`<itemsDirectory>/<itemID>/…`).
    ///   - embedder: computes item vectors for semantic search and grouping; without one
    ///     the Embed and Group stages are skipped.
    ///   - briefWriter: writes group Briefs.
    ///   - grouping: thresholds for suggesting groups and members.
    public init(
        database: LibraryDatabase,
        itemsDirectory: URL,
        extractor: ItemExtractor = ItemExtractor(),
        understander: any ItemUnderstander,
        embedder: (any EmbeddingProvider)? = nil,
        briefWriter: any GroupBriefWriter = HeuristicBriefWriter(),
        grouping: GroupingOptions = GroupingOptions()
    ) {
        assigner = GroupAssigner(threshold: grouping.assignThreshold)
        discovery = GroupDiscovery(mergeThreshold: grouping.mergeThreshold, minimumSize: grouping.minimumClusterSize)
        queue = JobQueue(database: database)
        repository = ItemRepository(database: database)
        groups = GroupRepository(database: database)
        self.itemsDirectory = itemsDirectory
        self.extractor = extractor
        readingCopies = ReadingCopyMaker(fetcher: extractor.fetcher)
        self.understander = understander
        self.embedder = embedder
        self.briefWriter = briefWriter
    }

    /// How often a stage is tried before giving up. Fetching gets about two days, so
    /// links saved offline (a flight, the subway) still get their page once back online.
    /// Understanding gets a couple of hours while the model is busy or downloading.
    static func maxAttempts(for stage: PipelineStage) -> Int {
        switch stage {
        case .extract: 12
        case .understand: 8
        default: 5
        }
    }

    /// Runs up to `limit` due jobs. Returns how many ran. Stops early when the queue
    /// can't be written (storage full), or the task is cancelled.
    ///
    /// Two extracts run side by side: one mostly waits on the network (a shop's page read
    /// as a browser shows it), so several products shared in a row don't each wait for
    /// the one before. Every other stage runs one at a time (understanding uses the
    /// on-device model).
    @discardableResult
    public func drain(limit: Int = 25, now: Date = Date()) async -> Int {
        var processed = 0
        while processed < limit, !Task.isCancelled {
            guard let job = await claim(now: now) else { break }
            processed += 1
            if job.stage == .extract, processed < limit, let partner = await claim(now: now) {
                processed += 1
                if partner.stage == .extract {
                    async let first = perform(job, now: now)
                    async let second = perform(partner, now: now)
                    let (firstDone, secondDone) = await (first, second)
                    guard firstDone, secondDone else { break }
                } else {
                    guard await perform(job, now: now), await perform(partner, now: now) else { break }
                }
            } else {
                guard await perform(job, now: now) else { break }
            }
        }
        return processed
    }

    /// The next due job, claimed; nil when none is due or the queue can't be written.
    private func claim(now: Date) async -> JobRecord? {
        try? await queue.claimNext(now: now)
    }

    /// Reads new saves (their extract jobs only, up to `limit`) beside a drain that's
    /// busy with something long: an embedding model's download, a picture's analysis.
    /// A save shared now then shows its page's name and price in seconds, not once the
    /// rest of the pass is done. Each claim is at the time it's made (`now` is for
    /// tests), so a save arriving meanwhile is read too. Returns how many ran.
    @discardableResult
    public func readNewSaves(limit: Int, now: Date? = nil) async -> Int {
        var processed = 0
        while processed < limit, !Task.isCancelled {
            let time = now ?? Date()
            guard let job = try? await queue.claimNext(now: time, stages: [.extract]) else { break }
            processed += 1
            guard await perform(job, now: time) else { break }
        }
        return processed
    }

    /// Runs a claimed job. False when the task was cancelled from outside: draining
    /// stops, and the claim already put the job off, so it runs later.
    private func perform(_ job: JobRecord, now: Date) async -> Bool {
        let lastAttempt = job.attempts >= Self.maxAttempts(for: job.stage)
        if job.attempts > Self.maxAttempts(for: job.stage) {
            // Claimed that often without finishing: it may be what ends the app.
            await giveUp(on: job, now: now)
            return true
        }
        do {
            try await run(job, now: now)
            try await queue.complete(job)
        } catch {
            if Task.isCancelled { return false }
            if lastAttempt { await giveUp(on: job, now: now) }
        }
        return true
    }

    /// Runs `work` once no other is running: two extracts side by side mustn't each
    /// group a product with the same others at once (each would make its own group).
    private func oneAtATime<T>(_ work: () async throws -> T) async rethrows -> T {
        while isGrouping {
            await withCheckedContinuation { groupingWaiters.append($0) }
        }
        isGrouping = true
        defer {
            isGrouping = false
            if !groupingWaiters.isEmpty { groupingWaiters.removeFirst().resume() }
        }
        return try await work()
    }

    private func giveUp(on job: JobRecord, now: Date) async {
        try? await queue.complete(job)
        // The page couldn't be read for its copy: not queued again at each launch.
        if job.stage == .readingCopy {
            try? await repository.database.recordModelSkip(.readingCopy, subjectID: job.itemID)
        }
        // Extraction gave up (e.g. offline for days): understand what we have, unless the
        // item already is (a link fetched again later and given up on again).
        if job.stage == .extract,
           let item = try? await repository.item(id: job.itemID), item.derivedVersion < Self.understandVersion {
            try? await queue.enqueue(.understand, itemID: job.itemID, notBefore: now)
        }
    }

    /// Queues Extract again for recent links whose page never arrived, e.g. saved
    /// offline and given up on. Call at launch and when the network comes back.
    @discardableResult
    public func requeueMissingPages(limit: Int = 100, now: Date = Date()) async -> Int {
        let since = now.addingTimeInterval(-14 * 86_400)
        guard let ids = try? await repository.linkIDsNeedingExtraction(below: Self.extractVersion, since: since, limit: limit) else {
            return 0
        }
        // A few more tries each time, not the full two days: a link that's simply gone
        // (a dead domain) costs little.
        let attempts = Self.maxAttempts(for: .extract) - Self.requeuedExtractTries
        var queued = 0
        for id in ids {
            do {
                try await queue.enqueue(.extract, itemID: id, notBefore: now, attempts: attempts)
                queued += 1
            } catch {
                continue
            }
        }
        return queued
    }

    static let requeuedExtractTries = 3


    /// Fetches waiting out a backoff run now: the network just came back.
    public func retryFetchesNow(now: Date = Date()) async {
        try? await queue.makeDue(.extract, now: now)
    }

    /// When the next postponed job is due, to wake the pipeline then.
    public func nextDueDate() async -> Date? {
        try? await queue.nextDueDate()
    }

    /// Queues Understand again for items with provisional or outdated results.
    /// Call when the on-device model is available (e.g. at launch). Returns how many were queued.
    @discardableResult
    public func requeueStaleUnderstanding(limit: Int = 200, now: Date = Date()) async -> Int {
        guard let ids = try? await repository.itemIDsNeedingUnderstanding(below: Self.understandVersion, limit: limit) else {
            return 0
        }
        return await enqueue(.understand, ids: ids, now: now)
    }

    /// Makes the search terms of items without them, or with out-of-date ones
    /// (Docs/release_1.1.0.md §4): a batch at a time, with a pause between, at most
    /// `batches` of them. Returns how many items were done.
    @discardableResult
    public func refreshSearchTerms(batches: Int = 40) async -> Int {
        var done = 0
        for _ in 0..<batches {
            guard !Task.isCancelled, let made = try? await repository.refreshSearchTerms(), made > 0 else { break }
            done += made
            // The database is shared with what the person is doing: a moment between batches.
            try? await Task.sleep(for: .milliseconds(20))
        }
        return done
    }

    /// Queues Embed for items without a vector, or with one from a model the embedder
    /// has replaced (e.g. after an OS update). Call at launch. Returns how many were queued.
    @discardableResult
    public func requeueStaleEmbeddings(limit: Int = 200, now: Date = Date()) async -> Int {
        guard let embedder else { return 0 }
        var staleModelIDs: [String] = []
        for modelID in (try? await repository.embeddingModelIDs()) ?? [] {
            if !(await embedder.isCurrent(modelID)) { staleModelIDs.append(modelID) }
        }
        guard let ids = try? await repository.itemIDsNeedingEmbedding(staleModelIDs: staleModelIDs, limit: limit) else {
            return 0
        }
        return await enqueue(.embed, ids: ids, now: now)
    }

    /// Items another device created or changed (PRD U6). Vectors don't sync, so they are
    /// embedded here. When this device has the on-device model and the sender's
    /// understanding is older or provisional, it is understood again; the result syncs
    /// back and wins by its higher version. Returns how many were queued.
    @discardableResult
    public func enqueueSyncedItems(_ ids: [String], canUnderstand: Bool, now: Date = Date()) async -> Int {
        var queued = 0
        for id in ids {
            guard let item = try? await repository.item(id: id), item.status != .trashed,
                  (try? await queue.hasJob(forItem: id)) == false
            else { continue }
            // Extraction belongs to the device that has the files; wait for its result.
            let understands = canUnderstand && item.extractVersion > 0 && item.derivedVersion < Self.understandVersion
            do {
                try await queue.enqueue(understands ? .understand : .embed, itemID: id, notBefore: now)
                queued += 1
            } catch {
                continue
            }
        }
        return queued
    }

    func enqueue(_ stage: PipelineStage, ids: [String], now: Date) async -> Int {
        var queued = 0
        for id in ids {
            do {
                try await queue.enqueue(stage, itemID: id, notBefore: now)
                queued += 1
            } catch {
                continue
            }
        }
        return queued
    }

    /// `highlights`: the item's highlights (Docs/highlights.md), which stand for its one
    /// saved text when there are any.
    static func understandingInput(for item: ItemRecord, highlights: [HighlightRecord] = []) -> UnderstandingInput {
        let pageText = item.contentText ?? item.pageContext?.excerpt
        let highlighted = highlightText(highlights, limit: 1_500) ?? item.text
        return UnderstandingInput(
            title: item.userTitle ?? item.sourceTitle,
            text: pageText ?? highlighted,
            highlight: pageText == nil ? nil : highlighted,
            url: item.canonicalURL.flatMap { URL(string: $0) },
            note: item.note,
            ocrText: item.ocrText,
            imageLabels: item.imageLabels,
            kind: item.kind,
            capturedAt: item.createdAt
        )
    }

    /// What an item's vector stands for, most telling parts first; the embedder cuts
    /// the end off if it's too long. User words (title, note) come before derived ones.
    static func embeddingText(for item: ItemRecord, highlights: [HighlightRecord] = []) -> String {
        var parts: [String] = []
        func add(_ text: String?, limit: Int = 600) {
            guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return }
            if !parts.contains(text) { parts.append(String(text.prefix(limit))) }
        }
        add(item.userTitle ?? item.aiTitle ?? item.sourceTitle)
        add(item.note)
        add(item.summary)
        // The highlights and their notes, or the saved text.
        add(highlightText(highlights, limit: 1_000) ?? item.text, limit: 1_000)
        add(item.imageDescription)
        add(item.keywords.joined(separator: ", "))
        // A paper's own: who wrote it, its terms and what it found.
        if let article = item.typedFields?.article {
            add(article.author, limit: 300)
            add(article.keywords?.joined(separator: ", "), limit: 300)
            add(article.abstract, limit: 800)
        }
        add(item.siteName)
        add(item.ocrText, limit: 400)
        add(item.contentText, limit: 1_000)
        return parts.joined(separator: "\n")
    }

    /// A name for the item other than its link's host or its shop's name.
    static func hasName(_ item: ItemRecord, _ extraction: Extraction, host: String?) -> Bool {
        let host = host?.lowercased()
        return [item.userTitle, item.sourceTitle, extraction.title, extraction.typedFields?.product?.name].contains { title in
            guard let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), title.count >= 4 else { return false }
            return title.lowercased() != host && !PageText.namesOnlyTheShop(title) && !PageText.isGate(title: title)
        }
    }

    /// An item's highlights, each with its note, newest last, cut to `limit` characters;
    /// nil without any.
    static func highlightText(_ highlights: [HighlightRecord], limit: Int) -> String? {
        guard !highlights.isEmpty else { return nil }
        let text = highlights.map { highlight in
            [highlight.quote, highlight.note].compactMap { $0 }.joined(separator: "\n")
        }.joined(separator: "\n\n")
        return String(text.prefix(limit))
    }

    private func run(_ job: JobRecord, now: Date) async throws {
        switch job.stage {
        case .extract:
            guard let item = try await repository.item(id: job.itemID) else { return }
            let attachments = try await repository.attachments(forItem: job.itemID)
            let files = attachments
                .filter { $0.role == .original }
                .map { attachment in
                    LocalFile(
                        url: itemsDirectory.appending(path: job.itemID).appending(path: attachment.fileName),
                        contentType: attachment.contentType
                    )
                }
            // A book scan's pages as read when scanned.
            let transcript = attachments.first { $0.role == .transcript }
                .map { itemsDirectory.appending(path: job.itemID).appending(path: $0.fileName) }
            // The page as Safari showed it, until its reading copy is made from it.
            let sourcePage = itemsDirectory.appending(path: job.itemID).appending(path: ReadingCopy.sourcePageName)
            // A link's PDF, fetched here, kept for its reading copy.
            let fetchedPDF = itemsDirectory.appending(path: job.itemID).appending(path: ReadingCopy.fetchedPDFName)
            let input = ExtractionInput(
                kind: item.kind,
                url: item.canonicalURL.flatMap { URL(string: $0) },
                pageContext: item.pageContext,
                files: files,
                text: item.text,
                capturedAt: item.createdAt,
                transcript: transcript,
                sourcePage: FileManager.default.fileExists(atPath: sourcePage.path(percentEncoded: false)) ? sourcePage : nil,
                keepsPDFAt: item.kind == .link ? fetchedPDF : nil
            )
            #if DEBUG && canImport(os)
            let extractStarted = ContinuousClock.now
            let sinceSaving = Int(Date().timeIntervalSince(item.createdAt))
            #endif
            let extraction = try await extractor.extract(input)
            #if DEBUG && canImport(os)
            DebugTiming.log(
                "extract", input.url, since: extractStarted,
                "\(sinceSaving)s after saving, price \(extraction.typedFields?.product?.price != nil ? "found" : "none")"
            )
            #endif
            // The preview first: saving the extraction updates the item, which redraws it.
            if let original = files.first {
                let thumbnail = itemsDirectory.appending(path: job.itemID).appending(path: Thumbnailer.fileName)
                if let byteSize = Thumbnailer.write(from: original, to: thumbnail) {
                    try await repository.saveThumbnail(forItem: job.itemID, fileName: Thumbnailer.fileName, byteSize: byteSize)
                }
            }
            var price = try await repository.applyExtraction(extraction, toItem: job.itemID, version: Self.extractVersion, now: now)
            // Or one the person said is a product as they saved it (a shelf's price tag).
            var isProduct = extraction.typedFields?.product != nil || item.typedFields?.product?.origin == .user
            let fewWords = (extraction.contentText?.count ?? 0) < Self.fewWords
            // Named by nothing but its link or its shop ("a.co", "Amazon.com"): the page the
            // person sees names it (Amazon's app shares a short link alone).
            let unnamed = !Self.hasName(item, extraction, host: input.url?.host())
            // Not a link only the shop's app opens (多多买菜): its page is only a pointer to the app.
            if price == nil || fewWords || unnamed, let url = input.url, ProductPage.isShop(url), !ShopLink.opensOnlyInApp(url), let pageRenderer,
               let page = await pageRenderer(url) {
                if price == nil, let shown = page.price ?? page.linkPrice {
                    // In the currency of the shop the page ended up at: a short link's
                    // (amzn.asia's "￥" is amazon.co.jp's yen).
                    let currency = ShopLink.currency(shown.currency, at: page.finalURL)
                    try await repository.recordPrice(shown.price, currency: currency, origin: shown.origin, forItem: job.itemID, now: now)
                    price = .found(shown.price)
                    isProduct = true
                }
                if let text = page.text {
                    // Understood below, from these words.
                    let replaced = try await repository.replaceStandInPage(
                        text, name: page.name, forItem: job.itemID, understandAgain: false, now: now
                    )
                    if !replaced, fewWords {
                        try await repository.fillContentText(text, forItem: job.itemID, now: now)
                    }
                }
                if let description = page.description {
                    try await repository.fillPageDescription(description, forItem: job.itemID, now: now)
                }
                // Named only by its link (a shopping app's share): the name its page shows.
                if let name = page.name {
                    try await repository.fillProductName(name, forItem: job.itemID, now: now)
                }
                if let deal = page.deal {
                    try await repository.recordDeal(deal, forItem: job.itemID, now: now)
                }
                if let image = page.imageURL {
                    try await repository.fillImage(image, forItem: job.itemID, now: now)
                }
                if let store = page.store {
                    try await repository.fillStore(store, forItem: job.itemID, now: now)
                }
                if let variant = page.variant {
                    try await repository.fillVariant(variant, forItem: job.itemID, now: now)
                }
                if let availability = page.availability {
                    try await repository.recordAvailability(availability, forItem: job.itemID, now: now)
                }
                if let full = page.fullPrice {
                    try await repository.recordFullPrice(full, forItem: job.itemID, now: now)
                }
                // The shop shows it only to signed-in people: the item asks for the sign-in.
                if price == nil, page.signInRequired {
                    try await repository.markNeedsSignIn(forItem: job.itemID, now: now)
                }
            }
            if let price, let priceObserver { await priceObserver(job.itemID, price) }
            // A product joins the similar ones already saved, to compare.
            if isProduct {
                let (grouper, itemID, autoAccept) = (groups, job.itemID, comparesProductsAutomatically)
                let found = await oneAtATime { try? await grouper.groupSimilarProducts(itemID: itemID, autoAccept: autoAccept, now: now) }
                if let found, !comparesProductsAutomatically { foundComparisons.insert(found) }
            }
            try await queue.enqueue(.understand, itemID: job.itemID, notBefore: now)
            // An article's copy to read offline, once it's understood: made again when
            // Safari gave the page as it showed it, by a newer way, or where it looked short.
            let directory = itemsDirectory.appending(path: job.itemID)
            var copyQueued = false
            if let updated = try await repository.item(id: job.itemID), updated.wantsReadingCopy {
                let hasSafariPage = FileManager.default.fileExists(
                    atPath: directory.appending(path: ReadingCopy.sourcePageName).path(percentEncoded: false)
                )
                // Not one deleted by hand in Settings, unless Safari gave its page anew.
                if hasSafariPage
                    || (ReadingCopy.load(fromItemDirectory: directory)?.isComplete != true && !ReadingCopy.wasRemoved(inItemDirectory: directory)) {
                    try await queue.enqueue(.readingCopy, itemID: job.itemID, notBefore: now)
                    copyQueued = true
                }
            }
            // A PDF fetched for no copy isn't kept.
            if !copyQueued { try? FileManager.default.removeItem(at: directory.appending(path: ReadingCopy.fetchedPDFName)) }

        case .understand:
            guard let item = try await repository.item(id: job.itemID) else { return }
            #if DEBUG && canImport(os)
            let understandStarted = ContinuousClock.now
            defer { DebugTiming.log("understand", item.canonicalURL.flatMap { URL(string: $0) }, since: understandStarted) }
            #endif
            let understanding: Understanding
            var declined = false
            do {
                let highlights = (try? await repository.highlights(forItem: job.itemID)) ?? []
                understanding = try await understander.understand(Self.understandingInput(for: item, highlights: highlights))
            } catch let failure as ModelFailure<Understanding> {
                switch failure {
                case .temporary(let fallback):
                    // Busy or still downloading: try the model again later; keep the
                    // stand-in only once the attempts run out.
                    guard job.attempts >= Self.maxAttempts(for: .understand) else { throw failure }
                    understanding = fallback
                case .permanent(let fallback):
                    understanding = fallback
                    declined = true
                }
            }
            let version = understanding.isProvisional ? 0 : Self.understandVersion
            try await repository.applyUnderstanding(understanding, toItem: job.itemID, version: version, now: now)
            if declined {
                // Not tried again at every launch; an OS update may bring a model that can.
                try? await repository.database.recordModelSkip(.understand, subjectID: job.itemID)
            } else if !understanding.isProvisional {
                try? await repository.database.clearModelSkip(.understand, subjectID: job.itemID)
            }
            try await queue.enqueue(.embed, itemID: job.itemID, notBefore: now)

        case .embed:
            guard let embedder, let item = try await repository.item(id: job.itemID) else { return }
            #if DEBUG && canImport(os)
            // Not logged otherwise: a model's download can hold the queue here.
            let embedStarted = ContinuousClock.now
            defer { DebugTiming.log("embed", item.canonicalURL.flatMap { URL(string: $0) }, since: embedStarted) }
            #endif
            let text = Self.embeddingText(for: item, highlights: (try? await repository.highlights(forItem: job.itemID)) ?? [])
            guard !text.isEmpty else {
                try? await repository.database.recordModelSkip(.embed, subjectID: job.itemID)
                return
            }
            let embedding: TextEmbedding
            do {
                embedding = try await embedder.embed(text)
            } catch EmbeddingError.unsupportedLanguage, EmbeddingError.emptyText {
                // Retrying won't help, so it isn't re-queued at every launch (where it would
                // crowd out items that can be embedded); full-text search still finds it.
                try? await repository.database.recordModelSkip(.embed, subjectID: job.itemID)
                return
            }
            try await repository.saveEmbedding(embedding.vector, modelID: embedding.modelID, forItem: job.itemID)
            try? await repository.database.clearModelSkip(.embed, subjectID: job.itemID)
            try await queue.enqueue(.group, itemID: job.itemID, notBefore: now)

        case .group:
            try await suggestGroup(forItem: job.itemID, now: now)

        case .readingCopy:
            // On cellular, with Download on Cellular off: later, the try not counted (O7).
            guard copyDownloadsAllowed() else {
                try await queue.enqueue(
                    .readingCopy, itemID: job.itemID, notBefore: now.addingTimeInterval(3_600), attempts: max(0, job.attempts - 1)
                )
                return
            }
            #if DEBUG && canImport(os)
            let copyStarted = ContinuousClock.now
            let outcome = try await makeReadingCopy(forItem: job.itemID, now: now)
            let copyURL = try? await repository.item(id: job.itemID)?.canonicalURL.flatMap { URL(string: $0) }
            DebugTiming.log("reading copy", copyURL, since: copyStarted, "\(outcome)")
            #else
            _ = try await makeReadingCopy(forItem: job.itemID, now: now)
            #endif

        case .prefilter, .digest, .index, .moments, .rollup:
            // TODO: later milestones (Docs/architecture.md §14, Docs/ai_sessions_spec.md §4).
            break
        }
    }
}
