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
import os
import GRDB
import Model
import Capture

/// Moves committed captures from the Inbox into the library and queues enrichment.
/// Idempotent: the item ID is the envelope ID, so a crash mid-way just re-ingests.
/// A save that was already in the library, saved again: the person is told, and
/// the one they have is brought back to Later rather than a second made.
public struct AlreadySaved: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// A link or file saved again: back in Later.
        case savedAgain
        /// A product saved again: its price is read again.
        case product
        /// A highlight whose words its page has already.
        case sameHighlight
        /// A highlight that joined its page's item, which has `count` now.
        case highlightAdded(count: Int)
        /// A highlight saved as an item of its own: its page has as many as Free keeps together.
        case highlightLimit
    }

    public var itemID: String
    public var title: String
    public var savedAt: Date
    public var kind: Kind

    public init(itemID: String, title: String, savedAt: Date, kind: Kind) {
        self.itemID = itemID
        self.title = title
        self.savedAt = savedAt
        self.kind = kind
    }

    /// A product: saving it again reads its price again.
    public var isProduct: Bool { kind == .product }
}

/// A highlight that joined the item already saved for its page (Docs/highlights.md).
public struct AddedHighlight: Sendable, Equatable {
    public var itemID: String
    public var title: String
    /// How many highlights the item has now.
    public var count: Int
}

/// What a pass of `Ingestor` did.
public struct IngestReport: Sendable {
    /// The items the captures became, or joined, or refreshed.
    public var ingested: [String] = []
    public var alreadySaved: [AlreadySaved] = []
    public var addedHighlights: [AddedHighlight] = []
    /// Highlights saved as items of their own: their page already had as many as Free
    /// keeps together.
    public var overHighlightLimit: [String] = []
    public var lastFailure: (any Error)?
    /// What to tell the person, in the order saved: saved again, a highlight added to its
    /// page, or one kept apart (Free's limit).
    public var notices: [AlreadySaved] = []
}

public struct Ingestor: Sendable {
    public let store: EnvelopeStore
    public let database: LibraryDatabase
    public let itemsDirectory: URL

    public init(store: EnvelopeStore, database: LibraryDatabase, itemsDirectory: URL) {
        self.store = store
        self.database = database
        self.itemsDirectory = itemsDirectory
    }

    static let logger = Logger(subsystem: "com.veloworkspaces.nextmark", category: "ingest")

    /// Ingests every committed capture, oldest first. Returns the new item IDs.
    @discardableResult
    public func ingestPending(now: Date = Date(), keepsAllHighlights: Bool = false) async throws -> [String] {
        try await ingestPendingReportingFailures(now: now, keepsAllHighlights: keepsAllHighlights).ingested
    }

    /// Like `ingestPending`, and says which saves were already there, which highlights
    /// joined their page's item, and why the last capture that couldn't be added failed.
    /// `keepsAllHighlights` (Pro): any number of highlights on a page are kept together;
    /// otherwise `HighlightRecord.freeLimitPerPage`.
    public func ingestPendingReportingFailures(now: Date = Date(), keepsAllHighlights: Bool = false) async throws -> IngestReport {
        var report = IngestReport()
        for capture in try store.committedCaptures() {
            // A saved page's figures drawn since: its copy, never a save.
            if capture.envelope.pageUpdate == true {
                await applyPageUpdate(capture, now: now)
                try? store.discard(capture.envelope.id)
                continue
            }
            // One capture that fails (e.g. its files can't be moved) stays in the Inbox for
            // the next pass; it doesn't hold up the others.
            do {
                let result = try await ingest(capture, keepsAllHighlights: keepsAllHighlights, now: now)
                #if DEBUG && canImport(os)
                // Saved while Laterwise was in the background, it waits here for the app.
                DebugTiming.log("ingest", capture.envelope.url, after: capture.envelope.capturedAt, "after saving")
                #endif
                report.ingested.append(result.id)
                if let again = result.alreadySaved {
                    report.alreadySaved.append(again)
                    report.notices.append(again)
                }
                if let added = result.addedHighlight {
                    report.addedHighlights.append(added)
                    report.notices.append(AlreadySaved(
                        itemID: added.itemID, title: added.title, savedAt: capture.envelope.capturedAt, kind: .highlightAdded(count: added.count)
                    ))
                }
                if result.isOverHighlightLimit {
                    report.overHighlightLimit.append(result.id)
                    let title = try? await database.writer.read { db in try ItemRecord.fetchOne(db, key: result.id)?.card.title }
                    report.notices.append(AlreadySaved(
                        itemID: result.id, title: title ?? "", savedAt: capture.envelope.capturedAt, kind: .highlightLimit
                    ))
                }
            } catch {
                Self.logger.error("Couldn't add capture \(capture.envelope.id.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
                report.lastFailure = error
            }
        }
        try store.collectGarbage(now: now)
        return report
    }

    struct Ingested {
        var id: String
        var alreadySaved: AlreadySaved?
        var addedHighlight: AddedHighlight?
        var isOverHighlightLimit = false
    }

    /// Saves still waiting in the Inbox after a pass: the ones that couldn't be added.
    /// Ones committed in the last minute are left out; they may simply have arrived
    /// during the pass.
    public func waitingCount(now: Date = Date()) -> Int {
        let captures = (try? store.committedCaptures()) ?? []
        return captures.filter { now.timeIntervalSince($0.envelope.id.date) > 60 }.count
    }

    /// The item the capture became, joined or refreshed, and whether it was already saved.
    @discardableResult
    func ingest(_ capture: CommittedCapture, keepsAllHighlights: Bool = false, now: Date) async throws -> Ingested {
        let envelope = await trustingCanonical(Self.droppingCompanionData(of: capture.envelope))
        if let refreshed = try await refreshProduct(with: envelope, now: now) {
            try store.discard(envelope.id)
            let item = try await database.writer.read { db in try ItemRecord.fetchOne(db, key: refreshed) }
            // Only one the person saved before, not one saved twice in a row before being read.
            let again = item.flatMap { item in
                envelope.id.date.timeIntervalSince(item.createdAt) > 60
                    ? AlreadySaved(itemID: item.id, title: item.card.title, savedAt: item.createdAt, kind: .product) : nil
            }
            return Ingested(id: refreshed, alreadySaved: again)
        }
        if let existing = try await bringBack(savedAgain: envelope, now: now) {
            await adoptSourcePage(of: capture, itemID: existing.itemID, now: now)
            try store.discard(envelope.id)
            return Ingested(id: existing.itemID, alreadySaved: existing)
        }
        var isOverLimit = false
        switch try await addHighlight(from: envelope, keepsAll: keepsAllHighlights, now: now) {
        case .added(let added):
            await adoptSourcePage(of: capture, itemID: added.itemID, now: now)
            try store.discard(envelope.id)
            return Ingested(id: added.itemID, addedHighlight: added)
        case .alreadyThere(let saved):
            await adoptSourcePage(of: capture, itemID: saved.itemID, now: now)
            try store.discard(envelope.id)
            return Ingested(id: saved.itemID, alreadySaved: saved)
        case .overLimit:
            isOverLimit = true
        case .none:
            break
        }
        var firstID: String?
        for part in Self.separateFiles(of: envelope) {
            let itemID = part.id.rawValue
            let attachments = try moveAttachments(part.payloadFiles, of: capture, itemID: itemID)
            if part.id == envelope.id { moveSourcePage(of: capture, itemID: itemID) }
            let item = ItemRecord(envelope: part, now: now)
            try await database.writer.write { db in
                guard try ItemRecord.fetchOne(db, key: itemID) == nil else { return }
                try item.insert(db)
                for attachment in attachments {
                    try attachment.insert(db)
                }
                // Saved with a highlight: its first, under the item's own ID.
                // Its note is the item's ("Why You Saved It").
                if part.id == envelope.id, item.anchor != nil, var highlight = HighlightRecord(envelope: part, itemID: itemID) {
                    highlight.note = nil
                    try highlight.insert(db)
                }
                var job = JobRecord(itemID: itemID, stage: .extract, notBefore: now)
                try job.insert(db)
                // Saved into a group (a book's pages into the book's).
                if let groupID = part.userGroupID, try GroupRecord.exists(db, key: groupID) {
                    _ = try GroupRepository.addUserMembers([itemID], to: groupID, db: db, now: now)
                }
                // "Remind me to read it tonight": an action on the item, due then.
                if part.id == envelope.id, let remindAt = part.remindAt {
                    try ActionRecord(
                        title: ReadReminder.actionTitle, dueAt: remindAt, itemID: itemID, origin: .user, remindAt: remindAt, now: now
                    ).insert(db)
                }
            }
            firstID = firstID ?? itemID
        }
        try store.discard(envelope.id)
        return Ingested(id: firstID ?? envelope.id.rawValue, isOverHighlightLimit: isOverLimit)
    }

    enum HighlightOutcome {
        case added(AddedHighlight)
        /// The same words are there already: the item comes back, as a page saved again.
        case alreadyThere(AlreadySaved)
        /// The page has as many as Free keeps together: saved as an item of its own.
        case overLimit
    }

    /// A highlight on a page already saved joins that page's item, which comes back to
    /// the top of Later (Docs/highlights.md). Nil when there's no such item, or the capture
    /// isn't a highlight on a web page alone (a file or a group make it a save of its own).
    func addHighlight(from envelope: CaptureEnvelope, keepsAll: Bool, now: Date) async throws -> HighlightOutcome? {
        guard let quote = envelope.selection, let url = envelope.url, envelope.payloadFiles.isEmpty,
              envelope.userGroupID == nil, envelope.surface != .screenshotImport,
              let highlight = HighlightRecord(envelope: envelope, itemID: "")
        else { return nil }
        let canonical = ItemRecord.canonicalLink(envelope.pageContext?.canonicalURL, of: url)
        let keys = Set([url, canonical].compactMap { Self.linkKey($0) })
        guard !keys.isEmpty else { return nil }
        return try await database.writer.write { db -> HighlightOutcome? in
            guard var item = try Self.pageItem(keys: keys, db: db) else { return nil }
            let existing = try HighlightRecord.filter(Column("itemID") == item.id).fetchAll(db)
            if var same = existing.first(where: { $0.hasSameWords(as: quote.exact) }) {
                // Marked again in another colour on the page: that colour now.
                if let color = envelope.highlightColor, HighlightRecord.storedColor(color) != same.color {
                    same.color = HighlightRecord.storedColor(color)
                    try same.update(db)
                }
                Self.resurface(&item, with: envelope, now: now)
                try item.update(db)
                try Self.addReminder(from: envelope, to: item.id, now: now, db: db)
                return .alreadyThere(AlreadySaved(itemID: item.id, title: item.card.title, savedAt: item.createdAt, kind: .sameHighlight))
            }
            guard keepsAll || existing.count < HighlightRecord.freeLimitPerPage else { return .overLimit }
            var added = highlight
            added.itemID = item.id
            try added.insert(db)
            Self.resurface(&item, with: envelope, now: now)
            try item.update(db)
            // Understood again with it (its vector after), unless that's on its way.
            try ItemRepository.queue(.understand, forItem: item.id, now: now, db: db)
            try Self.addReminder(from: envelope, to: item.id, now: now, db: db)
            return .added(AddedHighlight(itemID: item.id, title: item.card.title, count: existing.count + 1))
        }
    }

    /// Saved again, or given a highlight: back in Later, at its top, with the intent just chosen.
    static func resurface(_ item: inout ItemRecord, with envelope: CaptureEnvelope, now: Date) {
        if item.status != .inbox && item.status != .active { item.status = .inbox }
        if let intent = envelope.userIntent { item.intent = intent }
        item.resurfacedAt = now
        item.updatedAt = now
    }

    /// "Remind me to read it tonight", chosen as it was saved again.
    static func addReminder(from envelope: CaptureEnvelope, to itemID: String, now: Date, db: Database) throws {
        guard let remindAt = envelope.remindAt else { return }
        try ActionRecord(
            title: ReadReminder.actionTitle, dueAt: remindAt, itemID: itemID, origin: .user, remindAt: remindAt, now: now
        ).insert(db)
    }

    /// The item saved for a page (`keys`: its link keys), by its link or the page of a
    /// highlight on it; the oldest where there are several (each highlight was an item of
    /// its own before, and two devices may each have saved one): every device picks the
    /// same, so its highlights meet there. Not one in the Trash.
    static func pageItem(keys: Set<String>, db: Database) throws -> ItemRecord? {
        let hosts = Set(keys.compactMap { $0.split(separator: "/").first.map(String.init) })
        guard !hosts.isEmpty else { return nil }
        var request = ItemRecord
            .filter(Column("status") != ItemStatus.trashed.rawValue && Column("status") != ItemStatus.log.rawValue)
        // The site's items only: a link key's host, with "www." and "m." taken off, is in
        // the stored link.
        let sites = hosts.map { Column("canonicalURL").like("%\($0)%") }
        request = request.filter(sites.joined(operator: .or))
        return try request.fetchAll(db)
            .filter { item in links(of: item).contains { linkKey($0).map(keys.contains) == true } }
            .min { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
    }

    /// The links an item is saved for: its own, and the page of its first highlight.
    static func links(of item: ItemRecord) -> [URL?] {
        [item.canonicalURL.flatMap { URL(string: $0) }, pageURL(of: item.anchor)]
    }

    /// The capture, without its canonical link where that names another page saved, one
    /// the capture isn't. A site that changes pages without loading them (dev.to's) may
    /// leave the first article's canonical link in place on the next: the words selected
    /// there would join the first article's item, and a save of it bring that one back.
    /// The canonical link stands where the item it leads to holds the words selected, or
    /// the page's own text; where nothing tells, as before.
    func trustingCanonical(_ envelope: CaptureEnvelope) async -> CaptureEnvelope {
        guard let url = envelope.url, let named = envelope.pageContext?.canonicalURL,
              let canonicalKey = Self.linkKey(ItemRecord.canonicalLink(named, of: url)), let urlKey = Self.linkKey(url),
              canonicalKey != urlKey,
              let item = try? await database.writer.read({ db in try Self.pageItem(keys: [canonicalKey], db: db) }),
              !Self.links(of: item).contains(where: { Self.linkKey($0) == urlKey }),
              !isSamePage(item, as: envelope)
        else { return envelope }
        var trusted = envelope
        trusted.pageContext?.canonicalURL = nil
        return trusted
    }

    /// Whether a capture is of this item's page, by its words: the words selected, else
    /// most of the page's text, found in what the item holds of its page (the text read
    /// when it was saved, its reading copy). True where neither side has words to tell by.
    func isSamePage(_ item: ItemRecord, as envelope: CaptureEnvelope) -> Bool {
        let directory = itemsDirectory.appending(path: item.id, directoryHint: .isDirectory)
        let texts = [item.contentText, Self.copyText(inItemDirectory: directory)].compactMap { $0 }.filter { !$0.isEmpty }
        guard !texts.isEmpty else { return true }
        if let quote = envelope.selection {
            return texts.contains { HighlightRefinder.place(quote, in: $0) != .missing }
        }
        if let excerpt = envelope.pageContext?.excerpt {
            return texts.contains { Self.holdsMuchOf(excerpt, in: $0) }
        }
        return true
    }

    /// The words of an item's reading copy, its tags taken out.
    static func copyText(inItemDirectory directory: URL) -> String? {
        guard let document = ReadingCopy.document(inItemDirectory: directory),
              let html = (try? Data(contentsOf: document)).flatMap({ String(data: $0, encoding: .utf8) })
        else { return nil }
        let text = html
            .replacing(/(?is)<(script|style)\b.*?<\/\1>/, with: " ")
            .replacing(/<[^>]*>/, with: " ")
        return decodingEntities(text)
    }

    /// `&amp;`, `&#39;`, `&#x2019;` and the like as the characters they stand for.
    static func decodingEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        let named = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " "]
        return text.replacing(/&(#[xX][0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);/) { match -> String in
            let name = String(match.output.1)
            if name.hasPrefix("#") {
                let digits = name.dropFirst()
                let value = digits.first == "x" || digits.first == "X" ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
                return value.flatMap { Unicode.Scalar($0) }.map { String(Character($0)) } ?? String(match.output.0)
            }
            return named[name] ?? String(match.output.0)
        }
    }

    /// Whether `text` holds much of `excerpt`: stretches of its letters, whatever the
    /// spaces. A page's excerpt starts with its menus, which an article's text doesn't hold.
    static func holdsMuchOf(_ excerpt: String, in text: String) -> Bool {
        let letters = Array(excerpt.lowercased().filter { !$0.isWhitespace })
        guard letters.count >= 48 else { return true }
        let held = text.lowercased().filter { !$0.isWhitespace }
        let step = max(12, letters.count / 60)
        let pieces = stride(from: 0, to: letters.count - 11, by: step).prefix(60).map { String(letters[$0..<($0 + 12)]) }
        return pieces.filter { held.contains($0) }.count * 10 >= pieces.count * 3
    }

    /// The page a web highlight is on, without its text fragment.
    static func pageURL(of anchor: SelectionAnchor?) -> URL? {
        guard case .web(let url, _) = anchor, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        parts.fragment = nil
        return parts.url
    }

    /// The name the page shows now: to tell another size or colour, chosen on the same
    /// page, from the product saved.
    static func shownName(of envelope: CaptureEnvelope) -> String? {
        let meta = envelope.pageContext?.meta
        return meta?["laterwise:name"] ?? meta?["og:title"] ?? envelope.title
    }

    /// Another variant chosen on the page than the item's (Amazon's style or size, as
    /// Safari read it beside the page's choices): a product of its own.
    static func showsAnotherVariant(_ envelope: CaptureEnvelope, than item: ItemRecord) -> Bool {
        ProductVariant.differ(item.typedFields?.product?.variant, envelope.pageContext?.meta?["laterwise:variant"])
    }

    /// Another variant of the item's product, shared from the same link: a shop's app
    /// (Sephora's) shares one link for every shade or size, with the one chosen at the end
    /// of the name it shares ("… - Berry", "… - Strawberry Shortcake").
    static func sharesAnotherVariant(_ envelope: CaptureEnvelope, than item: ItemRecord) -> Bool {
        guard let shared = SharedText.productName(in: envelope.text), let saved = SharedText.productName(in: item.text) else {
            return false
        }
        return ProductMatching.sharedVariantsDiffer(saved, shared)
    }

    /// A link or a file saved again, with nothing new (no highlight, no note): the one
    /// already saved comes back to Later, with the new intent and reminder if any, and
    /// no second copy is made. Saved twice within a minute (before it was read) it's the
    /// same, said once.
    func bringBack(savedAgain envelope: CaptureEnvelope, now: Date) async throws -> AlreadySaved? {
        guard envelope.selection == nil, envelope.userNote == nil, envelope.surface != .screenshotImport else { return nil }
        let canonical = ItemRecord.canonicalLink(envelope.pageContext?.canonicalURL, of: envelope.url)
        let keys = Set([envelope.url, canonical].compactMap { Self.linkKey($0) })
        let file = envelope.url == nil && envelope.payloadFiles.count == 1 ? envelope.payloadFiles.first : nil
        guard !keys.isEmpty || file?.byteSize != nil else { return nil }
        return try await database.writer.write { db -> AlreadySaved? in
            var found: ItemRecord?
            if !keys.isEmpty {
                // The page's item, with its highlights if it has any.
                found = try Self.pageItem(keys: keys, db: db)
            } else if let file, let size = file.byteSize {
                let name = Self.originalName(file.fileName)
                let match = try AttachmentRecord
                    .filter(Column("role") == AttachmentRole.original.rawValue && Column("byteSize") == size)
                    .fetchAll(db)
                    .first { Self.originalName($0.fileName) == name }
                if let match {
                    found = try ItemRecord.fetchOne(db, key: match.itemID).flatMap { $0.status == .trashed ? nil : $0 }
                }
            }
            guard var item = found else { return nil }
            // Another size or colour of a product, picked on the same page or shared from the
            // same link: a save of its own.
            if item.typedFields?.product != nil, let shown = Self.shownName(of: envelope),
               let saved = item.typedFields?.product?.name ?? item.sourceTitle, ProductMatching.variantsDiffer(saved, shown) {
                return nil
            }
            if Self.showsAnotherVariant(envelope, than: item) { return nil }
            if item.typedFields?.product != nil || item.extractVersion == 0, Self.sharesAnotherVariant(envelope, than: item) {
                return nil
            }
            // Saved before by the title a site gives search engines: by the headline it shows,
            // as the page now names it (`SharedContent.apply`). Never over a title typed.
            if let shown = envelope.title, shown == envelope.pageContext?.meta?[PageHeadline.metaKey],
               item.sourceTitle != shown, item.typedFields?.product == nil {
                item.sourceTitle = shown
            }
            Self.resurface(&item, with: envelope, now: now)
            try item.update(db)
            try Self.addReminder(from: envelope, to: item.id, now: now, db: db)
            return AlreadySaved(itemID: item.id, title: item.card.title, savedAt: item.createdAt, kind: .savedAgain)
        }
    }

    static func linkKey(_ url: URL?) -> String? { SavedLinks.key(url) }

    /// A file's own name, without the number a capture puts before it ("0-report.pdf").
    static func originalName(_ fileName: String) -> String {
        guard let dash = fileName.firstIndex(of: "-"), fileName[..<dash].allSatisfy(\.isNumber), dash != fileName.startIndex else {
            return fileName
        }
        return String(fileName[fileName.index(after: dash)...])
    }

    /// A link shared with a file of no known kind: a shopping app's share (Taobao's)
    /// sends its link with data of its own, which nothing can open or preview. A file of
    /// a kind (the product's picture, a PDF, a Wallet pass, a calendar event) stays.
    static func droppingCompanionData(of envelope: CaptureEnvelope) -> CaptureEnvelope {
        guard envelope.url != nil, !envelope.payloadFiles.isEmpty else { return envelope }
        var kept = envelope
        kept.payloadFiles = envelope.payloadFiles.filter { file in
            guard let type = UTType(file.contentType) else { return true }
            return !type.isDynamic && ![UTType.data, .item, .content].contains(type)
        }
        return kept
    }

    /// Several photos or PDFs shared at once are one item each, as + › Photos makes them:
    /// each is read, previewed and sorted on its own. The first keeps the capture's ID,
    /// its words and its intent; the rest get IDs of their own.
    static func separateFiles(of envelope: CaptureEnvelope) -> [CaptureEnvelope] {
        let files = envelope.payloadFiles
        guard files.count > 1, envelope.url == nil, envelope.selection == nil,
              files.allSatisfy({ file in UTType(file.contentType).map { $0.conforms(to: .image) || $0.conforms(to: .pdf) } ?? false })
        else { return [envelope] }
        return files.enumerated().map { index, file in
            var part = envelope
            if index > 0 {
                part.id = ULID()
                part.title = nil
                part.text = nil
                part.userNote = nil
            }
            part.payloadFiles = [file]
            return part
        }
    }

    /// A product page saved again (Safari's Laterwise button, or Share) refreshes the
    /// product already saved, rather than making a second one: the page as the person
    /// sees it now is read again for its price (Docs/save_types.md). A highlight, a
    /// note or a file is a new save.
    func refreshProduct(with envelope: CaptureEnvelope, now: Date) async throws -> String? {
        guard envelope.selection == nil, envelope.userNote == nil, envelope.payloadFiles.isEmpty,
              envelope.surface != .screenshotImport
        else { return nil }
        // Only a link that names one product: a shop's home or search page is no match.
        // The link shared and the page's own ("canonical") link both say which, except
        // where they name two products: Amazon gives its main variant (the 256GB iPhone)
        // as every variant's canonical link, and the link shared is the one chosen.
        let keys = Set([ItemRecord.canonicalLink(envelope.pageContext?.canonicalURL, of: envelope.url), envelope.url]
            .compactMap { ProductURL.key($0) })
            .filter(ProductURL.namesOneProduct)
        guard !keys.isEmpty else { return nil }
        let shownName = Self.shownName(of: envelope)
        return try await database.writer.write { db -> String? in
            // Products, and links not read yet (saved twice before the first was read).
            let products = try ItemRecord
                .filter(Column("status") != ItemStatus.trashed.rawValue)
                .filter(Column("canonicalURL") != nil)
                .filter(Column("typedFields").like("%\"product\"%") || Column("extractVersion") == 0)
                .fetchAll(db)
            guard var item = products.first(where: { product in
                guard (product.saveType == .product || product.extractVersion == 0) && product.anchor == nil,
                      ProductURL.key(product.canonicalURL.flatMap { URL(string: $0) }).map(keys.contains) == true
                else { return false }
                // Another size or colour picked on the same page (a shop whose link stays the
                // same) is another product to keep: a new item, not this one renamed.
                if let shownName, let saved = product.typedFields?.product?.name ?? product.sourceTitle,
                   ProductMatching.variantsDiffer(saved, shownName) {
                    return false
                }
                if Self.showsAnotherVariant(envelope, than: product) { return false }
                // Another shade shared from a shop's app whose link is the same for every one.
                return !Self.sharesAnotherVariant(envelope, than: product)
            }) else { return nil }
            // Saved again: it's wanted again, so it's back in Later.
            if item.status != .inbox && item.status != .active { item.status = .inbox }
            // The page as seen now; without one (a shopping app's share), the page is
            // fetched again, with the price in the shared text to fall back on.
            item.pageContext = envelope.pageContext
            if let text = envelope.text, item.anchor == nil { item.text = text }
            if let intent = envelope.userIntent { item.intent = intent }
            item.updatedAt = now
            try item.update(db)
            let pending = try JobRecord.filter(Column("itemID") == item.id && Column("stage") == PipelineStage.extract.rawValue).fetchCount(db)
            if pending == 0 {
                var job = JobRecord(itemID: item.id, stage: .extract, notBefore: now)
                try job.insert(db)
            }
            return item.id
        }
    }

    /// The page as Safari showed it, for an article already saved (a highlight added on
    /// it, or saved again): its reading copy is made from it where it has none, or only
    /// one fetched by the app (Safari's is the page the person sees, past a sign-in or a
    /// site that turns the app's fetch away).
    func adoptSourcePage(of capture: CommittedCapture, itemID: String, now: Date) async {
        guard FileManager.default.fileExists(atPath: capture.sourcePageURL.path(percentEncoded: false)),
              let item = try? await database.writer.read({ db in try ItemRecord.fetchOne(db, key: itemID) }),
              item.wantsReadingCopy, item.status != .trashed
        else { return }
        let directory = itemsDirectory.appending(path: itemID, directoryHint: .isDirectory)
        // A copy made from Safari's page stays, unless this page shows figures that page
        // hadn't drawn yet (charts drawn as they're scrolled to, after saving).
        if ReadingCopy.document(inItemDirectory: directory) != nil, let current = ReadingCopy.load(fromItemDirectory: directory),
           current.fromSafari, Self.drawingCount(inSourcePageOf: capture) <= (current.drawingCount ?? 0) {
            return
        }
        moveSourcePage(of: capture, itemID: itemID)
        try? await database.writer.write { db in
            // Unless its page is still to be read (Extract queues the copy) or its copy is on its way.
            let stages = [PipelineStage.extract.rawValue, PipelineStage.readingCopy.rawValue]
            let waiting = try JobRecord.filter(Column("itemID") == itemID && stages.contains(Column("stage"))).fetchCount(db)
            guard waiting == 0 else { return }
            var job = JobRecord(itemID: itemID, stage: .readingCopy, notBefore: now)
            try job.insert(db)
        }
        try? await database.clearModelSkip(.readingCopy, subjectID: itemID)
    }

    /// A saved page as Safari now shows it (`CaptureEnvelope.pageUpdate`), for its item's
    /// reading copy. Nothing is added or brought back; a page not saved is let go.
    func applyPageUpdate(_ capture: CommittedCapture, now: Date) async {
        let envelope = capture.envelope
        let canonical = ItemRecord.canonicalLink(envelope.pageContext?.canonicalURL, of: envelope.url)
        let keys = Set([envelope.url, canonical].compactMap { Self.linkKey($0) })
        guard !keys.isEmpty, let item = try? await database.writer.read({ db in try Self.pageItem(keys: keys, db: db) }) else { return }
        await adoptSourcePage(of: capture, itemID: item.id, now: now)
    }

    /// How many figures the page Safari sent with a capture had drawn; 0 without one.
    static func drawingCount(inSourcePageOf capture: CommittedCapture) -> Int {
        guard let data = try? Data(contentsOf: capture.sourcePageURL), let html = String(data: data, encoding: .utf8) else { return 0 }
        return ReadingCopy.drawingCount(inPage: html)
    }

    /// The page as Safari showed it, kept in the item's folder until its reading copy is
    /// made (`ReadingCopyMaker`). Not an attachment: nothing to open, sync or list.
    private func moveSourcePage(of capture: CommittedCapture, itemID: String) {
        let fileManager = FileManager.default
        let source = capture.sourcePageURL
        guard fileManager.fileExists(atPath: source.path(percentEncoded: false)) else { return }
        let directory = itemsDirectory.appending(path: itemID, directoryHint: .isDirectory)
        let destination = directory.appending(path: ReadingCopy.sourcePageName)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        try? fileManager.removeItem(at: destination)
        try? fileManager.moveItem(at: source, to: destination)
    }

    private func moveAttachments(_ files: [PayloadFile], of capture: CommittedCapture, itemID: String) throws -> [AttachmentRecord] {
        guard !files.isEmpty else { return [] }
        let directory = itemsDirectory.appending(path: itemID, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        return try files.enumerated().map { index, file in
            let source = capture.payloadURL(for: file)
            let destination = directory.appending(path: file.fileName)
            let fileManager = FileManager.default
            if fileManager.fileExists(atPath: source.path(percentEncoded: false)),
               !fileManager.fileExists(atPath: destination.path(percentEncoded: false)) {
                try fileManager.moveItem(at: source, to: destination)
            }
            // A book scan's reading, kept beside its PDF: the item's text, not a file to open.
            return AttachmentRecord(
                itemID: itemID,
                index: index,
                role: BookTranscript.isTranscript(file, among: files) ? .transcript : .original,
                fileName: file.fileName,
                contentType: file.contentType,
                byteSize: file.byteSize,
                syncPolicy: .ifEnabled
            )
        }
    }
}
