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
import GRDB
import Model

extension LibraryDatabase {
    /// Schema v1 follows Docs/architecture.md §4.2. Tables for later milestones
    /// (groups, actions, moments, AI sessions) are created now so those features
    /// ship as additive changes rather than migrations of user data.
    ///
    /// v1 is still edited in place: nothing has shipped, and debug builds erase the
    /// database when the schema changes. Once 1.0 ships, changes become new migrations.
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        #if DEBUG
        migrator.eraseDatabaseOnSchemaChange = true
        #endif

        migrator.registerMigration("v1") { db in
            try db.create(table: "item") { t in
                t.primaryKey("id", .text)
                t.column("kind", .text).notNull()
                t.column("status", .text).notNull().indexed()
                t.column("createdAt", .datetime).notNull().indexed()
                t.column("updatedAt", .datetime).notNull()
                t.column("surface", .text).notNull()
                t.column("sourceApp", .text)
                t.column("capturedOn", .text).notNull()
                t.column("canonicalURL", .text).indexed()
                t.column("contentHash", .text)
                // Source facts (immutable after capture)
                t.column("sourceTitle", .text)
                t.column("text", .text)
                t.column("anchor", .text)            // JSON SelectionAnchor
                t.column("pageContext", .text)       // JSON PageContext
                // Derived (AI and extractors)
                t.column("aiTitle", .text)
                t.column("summary", .text)
                t.column("imageDescription", .text)
                t.column("ocrText", .text)
                t.column("contentText", .text)       // readable page text, PDF text
                t.column("siteName", .text)
                t.column("heroImageURL", .text)
                t.column("imageLabels", .text).notNull().defaults(to: "[]")
                t.column("barcodes", .text).notNull().defaults(to: "[]")
                t.column("structuredKind", .text)    // from schema.org; wins over the model's guess
                t.column("typedFields", .text)       // JSON TypedFields
                t.column("extractVersion", .integer).notNull().defaults(to: 0)
                t.column("semanticKind", .text)
                t.column("suggestedIntent", .text)
                t.column("keywords", .text).notNull().defaults(to: "[]")
                t.column("dates", .text).notNull().defaults(to: "[]")      // JSON [ItemDate]
                t.column("places", .text).notNull().defaults(to: "[]")     // JSON [ItemPlace]
                t.column("derivedVersion", .integer).notNull().defaults(to: 0)
                // User layer (never overwritten by AI)
                t.column("userTitle", .text)
                t.column("note", .text)
                t.column("intent", .text)
                t.column("pinned", .boolean).notNull().defaults(to: false)
                t.column("lastOpenedAt", .datetime)
                t.column("syncScope", .text).notNull().defaults(to: "cloud")
                // Screenshot Rescue: the Photos asset it came from, while it's still there (local only).
                t.column("sourceAssetID", .text).indexed()
            }

            try db.create(virtualTable: "item_fts", using: FTS5()) { t in
                t.synchronize(withTable: "item")
                t.tokenizer = .unicode61()
                t.column("sourceTitle")
                t.column("userTitle")
                t.column("aiTitle")
                t.column("summary")
                t.column("note")
                t.column("text")
                t.column("ocrText")
                t.column("imageDescription")
                t.column("contentText")
                t.column("siteName")
                t.column("imageLabels")
                t.column("places")
            }

            try db.create(table: "attachment") { t in
                t.primaryKey("id", .text)                    // <itemID>-<index>: the same on every device
                t.column("itemID", .text).notNull().indexed().references("item", onDelete: .cascade)
                t.column("role", .text).notNull()
                t.column("fileName", .text).notNull()
                t.column("contentType", .text).notNull()
                t.column("byteSize", .integer)
                t.column("syncPolicy", .text).notNull()
            }

            try db.create(table: "highlight") { t in
                t.primaryKey("id", .text)
                t.column("itemID", .text).notNull().indexed().references("item", onDelete: .cascade)
                t.column("anchor", .text)
                t.column("quote", .text).notNull()
                t.column("color", .text)
                t.column("note", .text)
                t.column("createdAt", .datetime).notNull()
            }

            try db.create(table: "itemGroup") { t in
                t.primaryKey("id", .text)
                t.column("kind", .text).notNull()            // manual · smart · plan · workstream
                t.column("state", .text).notNull().indexed() // suggested · accepted · dismissed
                t.column("userTitle", .text)
                t.column("aiTitle", .text)
                t.column("emoji", .text)
                t.column("color", .text)
                t.column("goal", .text)
                t.column("targetDate", .datetime)
                t.column("brief", .text)                     // JSON GroupBrief
                t.column("briefVersion", .integer).notNull().defaults(to: 0)
                t.column("briefInputsHash", .text)
                t.column("briefUpdatedAt", .datetime)
                t.column("status", .text).notNull()          // active · done
                t.column("outcome", .text)                   // what came of it, noted when done (PRD A5)
                t.column("createdAt", .datetime).notNull()
                t.column("updatedAt", .datetime).notNull()
            }

            try db.create(table: "membership") { t in
                t.column("groupID", .text).notNull().references("itemGroup", onDelete: .cascade)
                t.column("itemID", .text).notNull().indexed().references("item", onDelete: .cascade)
                t.column("origin", .text).notNull()          // user · ai
                t.column("score", .double)
                t.column("locked", .boolean).notNull().defaults(to: false)
                // The user took the item out: kept so the AI never suggests it again.
                t.column("excluded", .boolean).notNull().defaults(to: false)
                t.column("addedAt", .datetime).notNull()
                t.primaryKey(["groupID", "itemID"])
            }

            try db.create(table: "action") { t in
                t.primaryKey("id", .text)
                t.column("itemID", .text).indexed().references("item", onDelete: .cascade)
                t.column("groupID", .text).indexed().references("itemGroup", onDelete: .cascade)
                t.column("title", .text).notNull()
                t.column("dueAt", .datetime)
                t.column("status", .text).notNull().indexed() // open · done · dismissed
                t.column("origin", .text).notNull()          // user · aiSuggested · aiAccepted
                t.column("reminderID", .text)
                t.column("createdAt", .datetime).notNull()
                t.column("completedAt", .datetime)
            }

            try db.create(table: "moment") { t in
                t.primaryKey("id", .text)
                t.column("targetID", .text).notNull().indexed()
                t.column("targetKind", .text).notNull()      // item · group
                t.column("trigger", .text).notNull()         // JSON
                t.column("state", .text).notNull()
                t.column("deliveredAt", .datetime)
            }

            // Local only: how the user answered each notification, so Moment types they
            // keep dismissing are muted (PRD M5, Docs/architecture.md §8).
            try db.create(table: "notificationLedger") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("reason", .text).notNull().indexed() // eventStart · deadline · actionDue · weeklyReview…
                t.column("targetID", .text).notNull()
                t.column("outcome", .text).notNull()          // opened · done · snoozed · dismissed
                t.column("recordedAt", .datetime).notNull()
            }

            // Recorded for every item from 1.0; Recap reads it (Docs/ai_sessions_spec.md §2).
            try db.create(table: "activitySpan") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("itemID", .text).notNull().indexed().references("item", onDelete: .cascade)
                t.column("start", .datetime).notNull().indexed()
                t.column("end", .datetime).notNull()
                t.column("source", .text).notNull()          // observed · exportTimestamp · agentLog
            }

            try db.create(table: "sessionMeta") { t in
                t.primaryKey("itemID", .text).references("item", onDelete: .cascade)
                t.column("tool", .text).notNull()
                t.column("conversationKey", .text).notNull()
                t.column("privateURL", .text)
                t.column("workingDirectory", .text)
                t.column("repo", .text)
                t.column("turnCount", .integer).notNull().defaults(to: 0)
                t.column("lastTurnHash", .text)
                t.column("adapterVersion", .integer).notNull().defaults(to: 0)
                t.uniqueKey(["tool", "conversationKey"])
            }

            // Local only (never synced).
            try db.create(table: "embedding") { t in
                t.column("itemID", .text).notNull().references("item", onDelete: .cascade)
                t.column("modelID", .text).notNull()
                t.column("vector", .blob).notNull()
                t.primaryKey(["itemID", "modelID"])
            }

            try db.create(table: "job") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("itemID", .text).notNull().indexed()
                t.column("stage", .integer).notNull()
                t.column("attempts", .integer).notNull().defaults(to: 0)
                t.column("notBefore", .datetime).notNull().indexed()
            }

            // Local only: Photos screenshots deleted from the library for good, so Screenshot
            // Rescue doesn't bring them back while they're still in Photos.
            try db.create(table: "ignoredAsset") { t in
                t.primaryKey("assetID", .text)
            }

            // Local only: items and groups the on-device model (or embedding model)
            // can't handle, so they aren't tried again at every launch. Tried again
            // after an OS update, which may bring a model that can.
            try db.create(table: "modelSkip") { t in
                t.column("subjectID", .text).notNull()
                t.column("stage", .text).notNull()
                t.column("osVersion", .text).notNull()
                t.primaryKey(["subjectID", "stage"])
            }

            // iCloud sync bookkeeping and change tracking (Docs/architecture.md §4.3).
            try SyncCatalog.createSchema(db)
        }

        // Reminders chosen for one show or trip (Docs/save_types.md); NULL uses the defaults.
        migrator.registerMigration("v2-reminders") { db in
            try db.alter(table: "item") { t in
                t.add(column: "reminders", .text)
            }
            // The change-tracking triggers list the item's columns: make them again.
            try SyncCatalog.recreateTriggers(forTable: "item", in: db)
        }

        // The price a product is wanted at ("tell me when it's under ¥299").
        migrator.registerMigration("v3-target-price") { db in
            try db.alter(table: "item") { t in
                t.add(column: "targetPrice", .double)
            }
            try SyncCatalog.recreateTriggers(forTable: "item", in: db)
        }

        // How often a product's price is checked, on the item or its group (Pro).
        migrator.registerMigration("v4-price-watch") { db in
            try db.alter(table: "item") { t in
                t.add(column: "priceWatch", .text)
            }
            try db.alter(table: "itemGroup") { t in
                t.add(column: "priceWatch", .text)
            }
            try SyncCatalog.recreateTriggers(forTable: "item", in: db)
            try SyncCatalog.recreateTriggers(forTable: "itemGroup", in: db)
        }

        // A reminder set for a time ("Read it" tonight at 20:00).
        migrator.registerMigration("v5-action-remind-at") { db in
            try db.alter(table: "action") { t in
                t.add(column: "remindAt", .datetime)
            }
            try SyncCatalog.recreateTriggers(forTable: "action", in: db)
        }

        // Several highlights per page (Docs/highlights.md): the highlight table syncs, each
        // item saved with a highlight has it as its first, and an item can come back to
        // the top of Later.
        migrator.registerMigration("v6-highlights") { db in
            try db.alter(table: "item") { t in
                t.add(column: "resurfacedAt", .datetime)
            }
            try SyncCatalog.recreateTriggers(forTable: "item", in: db)
            try SyncCatalog.recreateTriggers(forTable: "highlight", in: db)
            try LibraryDatabase.backfillHighlights(db)
        }

        // Search finds an item by any of its highlights' words and notes.
        migrator.registerMigration("v7-highlight-search") { db in
            try db.create(virtualTable: "highlight_fts", using: FTS5()) { t in
                t.synchronize(withTable: "highlight")
                t.tokenizer = .unicode61()
                t.column("quote")
                t.column("note")
            }
        }

        // What search finds an item by beyond its own text (Docs/release_1.1.0.md §4, B1 and
        // B2): a paper's authors, journal, DOI and keywords, and Chinese and Japanese in
        // pairs. On this device only (no sync trigger, nothing sent), derived, filled in the
        // background (`refreshSearchTerms`): nothing to read through here at launch.
        migrator.registerMigration("v8-search-terms") { db in
            try LibraryDatabase.createSearchTerms(db)
        }

        // An article's reading copy, whole, for search (1.1.1): what it says past the start
        // of the page Safari shared, which is all the item keeps. On this device only (no
        // sync trigger, nothing sent), derived from the copy, filled in the background
        // (`copyTextsNeeded`): nothing to read through here at launch.
        migrator.registerMigration("v9-copy-text") { db in
            try LibraryDatabase.createCopyText(db)
        }
        return migrator
    }

    /// The columns of an item search reads: a change to one makes its terms out of date.
    static let searchedItemColumns = [
        "sourceTitle", "userTitle", "aiTitle", "summary", "note", "text", "ocrText", "imageDescription",
        "contentText", "siteName", "places", "typedFields", "keywords",
    ]

    static func createCopyText(_ db: Database) throws {
        try db.create(table: "copy_text") { t in
            t.primaryKey("itemID", .text).references("item", onDelete: .cascade)
            t.column("text", .text).notNull().defaults(to: "")
            t.column("pairs", .text).notNull().defaults(to: "")
            // Below `CopyText.version`: read from the copy again (or the copy arrived anew).
            t.column("version", .integer).notNull().defaults(to: 0).indexed()
        }
        try db.create(virtualTable: "copy_text_fts", using: FTS5()) { t in
            t.synchronize(withTable: "copy_text")
            t.tokenizer = .unicode61()
            t.column("text")
            t.column("pairs")
        }
    }

    static func createSearchTerms(_ db: Database) throws {
        try db.create(table: "search_terms") { t in
            t.primaryKey("itemID", .text).references("item", onDelete: .cascade)
            t.column("facets", .text).notNull().defaults(to: "")
            t.column("pairs", .text).notNull().defaults(to: "")
            t.column("version", .integer).notNull().defaults(to: 0)
            // Raised by each change to what it's made from; made again while above 0.
            t.column("stale", .integer).notNull().defaults(to: 0).indexed()
        }
        try db.create(virtualTable: "search_terms_fts", using: FTS5()) { t in
            t.synchronize(withTable: "search_terms")
            t.tokenizer = .unicode61()
            t.column("facets")
            t.column("pairs")
        }
        let columns = searchedItemColumns.joined(separator: ", ")
        try db.execute(sql: """
            CREATE TRIGGER search_terms_item_changed AFTER UPDATE OF \(columns) ON item BEGIN
                UPDATE search_terms SET stale = stale + 1 WHERE itemID = NEW.id;
            END;
            CREATE TRIGGER search_terms_highlight_added AFTER INSERT ON highlight BEGIN
                UPDATE search_terms SET stale = stale + 1 WHERE itemID = NEW.itemID;
            END;
            CREATE TRIGGER search_terms_highlight_changed AFTER UPDATE OF quote, note ON highlight BEGIN
                UPDATE search_terms SET stale = stale + 1 WHERE itemID = NEW.itemID;
            END;
            CREATE TRIGGER search_terms_highlight_deleted AFTER DELETE ON highlight BEGIN
                UPDATE search_terms SET stale = stale + 1 WHERE itemID = OLD.itemID;
            END;
            """)
    }

    /// The highlight each item was saved with, under the item's own ID: the same row on
    /// every device, sent so a device that joins later has it too. Ones there already stay.
    static func backfillHighlights(_ db: Database) throws {
        let decoder = JSONDecoder()
        for row in try Row.fetchAll(db, sql: "SELECT id, anchor, createdAt FROM item WHERE anchor IS NOT NULL") {
            let id: String = row["id"]
            let stored: DatabaseValue = row["anchor"]
            let created: DatabaseValue = row["createdAt"]
            guard let json = Data.fromDatabaseValue(stored), let anchor = try? decoder.decode(SelectionAnchor.self, from: json),
                  case .web(_, let quote) = anchor, !quote.exact.isEmpty
            else { continue }
            try db.execute(
                sql: "INSERT OR IGNORE INTO highlight (id, itemID, anchor, quote, createdAt) VALUES (?, ?, ?, ?, ?)",
                arguments: [id, id, stored, quote.exact, created]
            )
        }
    }
}
