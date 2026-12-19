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
import Network
import Synchronization
#if os(iOS)
import UIKit
#else
import IOKit.ps
#endif
import Observation
import Model
import Capture
import Library
import Intelligence
import Pipeline
import Search
import Features
import Moments
import Sync
import Integrations
import Store
import UserNotifications
import WidgetKit

/// Composition root: owns the database and wires capture → ingest → pipeline.
@MainActor
@Observable
final class AppModel {
    let repository: ItemRepository
    let search: HybridSearch
    let store: EnvelopeStore
    @ObservationIgnored private(set) var services: LibraryServices!
    /// Where notification taps lead; RootView follows it.
    let navigator = AppNavigator()
    /// Opens the library window and brings the app forward (set by the window on the Mac).
    @ObservationIgnored var showLibrary: (@MainActor () -> Void)?
    /// Laterwise Pro (PRD P4): Moments, Briefs and unlimited smart groups.
    let pro = ProAccess()
    private(set) var lastError: String?
    /// The library couldn't be opened. Captures then stay in the Inbox untouched (an
    /// in-memory library would lose them) and the app says so.
    private(set) var startupError: String?
    @ObservationIgnored private var hasStarted = false
    /// Launch's work is done (`start`): coming to the front after this is coming back.
    @ObservationIgnored private var hasLaunched = false
    @ObservationIgnored private var widgetFeed: Task<Void, Never>?
    @ObservationIgnored private var reminderWatch: Task<Void, Never>?
    /// Keeps the highlights the Safari extension draws on their pages (Pro) current.
    @ObservationIgnored private var highlightIndexFeed: Task<Void, Never>?
    @ObservationIgnored private var highlightIndex: [String: [PageHighlight]] = [:]
    @ObservationIgnored private var isRescheduling = false
    @ObservationIgnored private var reschedulesAgain = false
    @ObservationIgnored private var priceWatchLoop: Task<Void, Never>?

    private let ingestor: Ingestor
    private let pipeline: PipelineRunner
    private let priceChecker: PriceChecker
    private let moments: MomentsEngine
    @ObservationIgnored private var cloudSync: CloudSync?
    /// Screenshot Rescue (PRD C9), on iPhone and iPad.
    @ObservationIgnored private(set) var rescue: RescueController?
    #if os(iOS)
    @ObservationIgnored private let continuedTasks = ContinuedTaskRunner()
    #endif
    @ObservationIgnored private var notificationRouter: NotificationRouter?
    @ObservationIgnored private var watcher: InboxWatcher?
    @ObservationIgnored private var isProcessing = false
    /// New saves read beside a busy pass (`readNewSaves`).
    @ObservationIgnored private var newSavesLane: Task<Void, Never>?
    @ObservationIgnored private var needsAnotherPass = false
    @ObservationIgnored private var isIngesting = false
    @ObservationIgnored private var needsAnotherIngest = false
    /// Wakes the pipeline when a postponed job (a fetch that failed offline) is due.
    @ObservationIgnored private var wake: Task<Void, Never>?
    @ObservationIgnored private var pathMonitor: NWPathMonitor?
    @ObservationIgnored private var wasOnline: Bool?
    /// Whether the network was Wi-Fi (or wired) last time, for reading copies (§5.13).
    @ObservationIgnored private var wasUnmetered = false
    /// The same, for the pipeline to read as each copy downloads (Download on Cellular, O7).
    @ObservationIgnored private let copyNetwork = CopyNetwork()
    @ObservationIgnored private var powerObservers: [any NSObjectProtocol] = []
    @ObservationIgnored private var lastPowerBudget = PowerBudget.full
    /// Whether Apple Intelligence was ready last time we looked, to catch it becoming
    /// ready (its model finished downloading, it was turned on) while the app runs.
    @ObservationIgnored private var wasIntelligenceAvailable = false

    init(database: LibraryDatabase, store: EnvelopeStore = EnvelopeStore()) {
        self.store = store
        repository = ItemRepository(database: database)
        let embedder = ContextualEmbeddingProvider()
        search = HybridSearch(repository: repository, embedder: embedder)
        ingestor = Ingestor(store: store, database: database, itemsDirectory: AppGroup.itemsURL)
        pipeline = PipelineRunner(
            database: database,
            itemsDirectory: AppGroup.itemsURL,
            understander: IntelligenceRouter.makeUnderstander(),
            embedder: embedder,
            briefWriter: IntelligenceRouter.makeBriefWriter()
        )
        moments = MomentsEngine(database: database, scheduler: UserNotificationScheduler())
        let priceChecker = PriceChecker(database: database) { url in await WebPagePriceReader.read(url) }
        self.priceChecker = priceChecker
        services = LibraryServices(
            database: database,
            search: search,
            itemsDirectory: AppGroup.itemsURL,
            captureStore: store,
            refresh: { [weak self] in
                await self?.updateSync()
                await self?.processInbox()
            },
            syncNow: { [weak self] in
                await self?.syncNow()
            },
            checkPrices: { [weak self] ids in
                let results = await priceChecker.check(ids)
                for (id, result) in results {
                    await self?.announce(id, result)
                }
                await self?.updateWatchingWidget()
                // A page read in place of one standing in for it (a shop's home page) is
                // understood again: not kept waiting for the check's result.
                let model = self
                Task { await model?.processInbox() }
                return results.mapValues(\.outcome)
            },
            refreshReadingCopy: { [weak self] id in
                await self?.refreshReadingCopy(id) ?? .failed
            }
        )
        cloudSync = CloudSync(store: SyncStore(database: database, itemsDirectory: AppGroup.itemsURL)) { [weak self] result in
            await self?.didSync(result)
        }
        #if os(iOS)
        let importer = ScreenshotImporter(database: database, itemsDirectory: AppGroup.itemsURL, device: DeviceIdentity.current())
        let rescue = RescueController(rescue: ScreenshotRescue(source: PhotosScreenshotSource(), importer: importer)) { [weak self] in
            await self?.processInbox()
        }
        rescue.runner = continuedTasks
        self.rescue = rescue
        #endif
        // Set before launch finishes, so a tap that launched the app is delivered.
        UserNotificationScheduler.registerCategories()
        let router = NotificationRouter { [weak self] response, scene in
            await self?.handle(response, scene: scene)
        }
        UNUserNotificationCenter.current().delegate = router
        notificationRouter = router
        // Buying or losing Pro changes which Moments are scheduled and whether Briefs are written.
        pro.onChange = { [weak self] _ in
            guard let self else { return }
            Task { await self.processInbox() }
            // On the page with Pro only: drawn from now, or no more.
            SavedHighlights.setKeepsAll(self.pro.isPro)
            self.writeHighlightIndex()
        }
    }

    /// A notification answer: record it, carry it out, and go where Open leads.
    func handle(_ response: MomentResponse, scene: String? = nil) async {
        let destination = try? await moments.handle(response)
        if let destination {
            navigator.open(destination, scene: scene)
        }
        // Opened, the library shows, even when what it was about has gone since.
        if response.action == .open {
            showLibrary?()
            // A price that dropped or reached its target, a trip about to leave: Laterwise
            // was useful just now, a good moment for a rating.
            if response.reason == .priceDrop || response.reason == .departure {
                ReviewMoment.shared.succeeded()
            }
        }
        await rescheduleMoments()
    }

    /// Starts or stops iCloud sync to match Settings (PRD P1, P2).
    func updateSync() async {
        // An in-memory library must never sync: it would look like everything was deleted.
        guard startupError == nil else { return }
        await cloudSync?.update(enabled: SyncSettings.isEnabled(), originals: SyncSettings.syncsOriginals())
    }

    func syncNow() async {
        await cloudSync?.syncNow()
    }

    /// Another device's changes arrived: give new and changed items vectors here, and
    /// understand them with the on-device model if their sender couldn't (PRD U6).
    func didSync(_ result: SyncApplyResult) async {
        await pipeline.enqueueSyncedItems(
            Array(result.changedItemIDs), canUnderstand: IntelligenceStatus.current == .available
        )
        await processInbox()
    }

    /// Plans notifications from the library's dates and the user's settings (PRD M1, M2, M5).
    /// One plan at a time, planned again if asked meanwhile: an older plan finishing last
    /// would bring back the reminders of an item just moved to the Trash.
    func rescheduleMoments() async {
        guard !isRescheduling else {
            reschedulesAgain = true
            return
        }
        isRescheduling = true
        defer { isRescheduling = false }
        repeat {
            reschedulesAgain = false
            await planMoments()
        } while reschedulesAgain
    }

    private func planMoments() async {
        var settings = MomentSettings(defaults: .standard)
        settings.includesTimeMoments = pro.isPro
        _ = try? await moments.reschedule(settings: settings)
        // Whether Free's one reading reminder is free, for the share sheet to know.
        let reminders = (try? await services.actions.timedReminderCount()) ?? 0
        ReadReminder.setCanAddAnother(pro.isPro || reminders < ReadReminder.freeLimit)
        // Whether a page's highlights are all kept together, for the share sheet to say.
        SavedHighlights.setKeepsAll(pro.isPro)
        // A reminder set in the share sheet, which can't ask: asked here, once, as it's
        // the reason. Without permission it would never ring.
        if reminders > 0 { await NotificationAccess.request() }
    }

    /// The app is running only to host unit tests (StoreKit Testing).
    static var isHostingTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    static func live() -> AppModel {
        do {
            let url = LibraryDatabase.moveLegacyDatabase(from: AppGroup.legacyDatabaseURL, to: LibraryDatabase.defaultURL)
            return AppModel(database: try LibraryDatabase.onDisk(at: url))
        } catch {
            // Keep the UI usable and surface the problem instead of crashing at launch.
            // swiftlint:disable:next force_try
            let model = AppModel(database: try! LibraryDatabase.inMemory())
            model.startupError = error.localizedDescription
            // Rescued screenshots would only reach the throwaway library, and "Clean Up
            // Photos" could then delete originals the real one never got.
            model.rescue = nil
            return model
        }
    }

    /// Runs once, at launch: capture, sync and Moments work with no window open (the
    /// Mac's menu bar, hotkey and Services).
    func start() async {
        guard !hasStarted else { return }
        hasStarted = true
        await pro.start()
        // For the Safari extension (colours and highlights on pages, Pro) from launch:
        // its App Group may be new, as after reinstalling.
        SavedHighlights.setKeepsAll(pro.isPro)
        guard startupError == nil else { return }
        // Items in the Trash longer than 30 days are deleted for good.
        _ = try? await repository.purgeTrash(itemsDirectory: AppGroup.itemsURL)
        await updateSync()
        await requeueForModelIfReady()
        // Items saved before the embedding model was on the device, or embedded by
        // a model an OS update replaced, get vectors for semantic search.
        await pipeline.requeueStaleEmbeddings()
        // Links saved offline whose page never arrived get another try.
        await pipeline.requeueMissingPages()
        watchNetwork()
        watchPower()
        feedWidget()
        feedHighlightIndex()
        watchFinishedItems()
        if watcher == nil {
            let watcher = InboxWatcher(url: store.inboxURL) { [weak self] in
                guard let self else { return }
                Task { @MainActor in await self.processInbox() }
            }
            watcher.start()
            self.watcher = watcher
        }
        hasLaunched = true
        await processInbox()
        // Price Watch while Laterwise stays open (the Mac, mostly): every few hours.
        priceWatchLoop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3 * 3600))
                guard let self else { return }
                await self.checkProductPrices()
                await self.updateCopiesIfDue()
            }
        }
    }

    /// Keeps the Next Actions widget's snapshot current: the widget never opens the
    /// database, it reads this file (Docs/architecture.md §2).
    private func feedWidget() {
        guard widgetFeed == nil else { return }
        let actions = services.actions
        widgetFeed = Task {
            var last: [WidgetSnapshot.Action]?
            do {
                for try await open in actions.nextActions() {
                    let snapshot = WidgetSnapshot(generatedAt: Date(), actions: open.prefix(8).map { context in
                        WidgetSnapshot.Action(
                            id: context.id,
                            // A bare reminder ("Read it") as its item, as the app's list shows it.
                            title: context.headline,
                            groupTitle: context.subject,
                            dueDate: context.action.dueAt
                        )
                    })
                    guard snapshot.actions != last else { continue }
                    last = snapshot.actions
                    try? snapshot.save()
                    WidgetCenter.shared.reloadAllTimelines()
                }
            } catch {
                // The observation ended; the widget keeps its last snapshot.
            }
        }
    }

    /// The saved highlights of each page, for Laterwise's Safari extension to draw when the
    /// page is open again (Pro; Docs/highlights.md): it never opens the database, it reads
    /// these files. Rewritten as highlights change, here or on another device.
    private func feedHighlightIndex() {
        guard highlightIndexFeed == nil else { return }
        let pages = repository.highlightIndex()
        highlightIndexFeed = Task { [weak self] in
            do {
                for try await index in pages {
                    guard let self else { return }
                    self.highlightIndex = index
                    self.writeHighlightIndex()
                }
            } catch {
                // The observation ended; the files stay as last written.
            }
        }
    }

    private func writeHighlightIndex() {
        if pro.isPro {
            try? HighlightIndex.write(highlightIndex)
        } else {
            HighlightIndex.clear()
        }
    }

    /// An item moved to the Trash or marked Done, here or on another device, takes its
    /// reminders with it at once; restored or not done, it gets them back.
    private func watchFinishedItems() {
        guard reminderWatch == nil else { return }
        let finished = repository.finishedReminderTargets()
        reminderWatch = Task { [weak self] in
            var last: Set<String>?
            do {
                for try await ids in finished {
                    let before = last
                    last = ids
                    // The first value is how things were at launch, already planned for.
                    guard let before, ids != before else { continue }
                    await UserNotificationScheduler.removeDelivered(for: ids.subtracting(before))
                    await self?.rescheduleMoments()
                }
            } catch {
                // The observation ended; reminders are planned again after the next save.
            }
        }
    }

    /// Back in the foreground: new screenshots (once a rescue has run), new captures.
    func becameActive() async {
        #if DEBUG && canImport(os)
        DebugTiming.event("Laterwise came to the front")
        // What the share extension was handed since (its own log doesn't reach this console).
        if let shared = ShareDiagnostics.take() { DebugTiming.event("share extension said:\n\(shared)") }
        #endif
        ReviewPrompt.noteActiveDay()
        // Back from another app: what was shared there while Laterwise was suspended is
        // what the person came to see, so it's taken in and read first, not after
        // Photos' new screenshots and the rest below (which join the same pass).
        let shared: Task<Void, Never>? = hasLaunched ? Task { await self.processInbox() } : nil
        // A subscription can lapse while the app runs; StoreKit sends no update for that.
        await pro.refresh()
        guard startupError == nil else { return }
        await requeueForModelIfReady()
        await rescue?.importNew()
        await finishPastShowsAndTrips()
        // Smart groups whose items were all taken out or trashed leave the lists.
        _ = try? await services.groups.retireEmptySmartGroups()
        await processInbox()
        // Watched products' pages are read after the new saves', not in their way.
        await shared?.value
        await checkProductPrices()
        await updateCopiesIfDue()
        #if os(iOS)
        CopyUpdateTask.schedule()
        #endif
    }

    /// Pro, Price Watch: watched products due for a check (daily or weekly, set on the
    /// product or its group) are read a few at a time while Laterwise runs, when it
    /// comes to the front and every few hours while it's open, and a drop is
    /// announced. Those Laterwise can't read itself are reminded of instead.
    private func checkProductPrices() async {
        guard startupError == nil else { return }
        guard pro.isPro else {
            await UserNotificationScheduler.replacePriceCheckReminders(with: [])
            await updateWatchingWidget()
            return
        }
        if let ids = try? await repository.productIDsDueForPriceCheck(limit: 10), !ids.isEmpty {
            for (id, result) in await priceChecker.check(ids) {
                await announce(id, result)
            }
            // Items whose pages were read again in place of others' are understood again.
            await processInbox()
        }
        await schedulePriceCheckReminders()
        await updateWatchingWidget()
    }

    /// The Watching widget shows the watched products as the last checks found them
    /// (Pro); it reads a snapshot, and is asked to show it again when it changed.
    func updateWatchingWidget() async {
        guard startupError == nil else { return }
        let products = pro.isPro ? (try? await repository.watchingProducts()) ?? [] : []
        if await WatchingWidgetFeed.write(products, isPro: pro.isPro, itemsDirectory: AppGroup.itemsURL) {
            WidgetCenter.shared.reloadTimelines(ofKind: WatchingSnapshot.widgetKind)
        }
    }

    /// A tap on a widget: the product it showed, or Pro to unlock it.
    func open(_ url: URL) {
        switch WidgetLink(url: url) {
        case .item(let id):
            showLibrary?()
            navigator.open(.item(id))
        case .pro:
            navigator.offer(.priceWatch)
        case nil:
            break
        }
    }

    /// Reminders to look at watched products whose prices Laterwise can't read: a
    /// shop that shows them only once signed in, a link only the shop's app opens.
    private func schedulePriceCheckReminders() async {
        let reminders = (try? await repository.priceCheckReminders()) ?? []
        await UserNotificationScheduler.replacePriceCheckReminders(with: reminders.map { reminder in
            let product = reminder.product
            return MomentCandidate(
                targetID: product.id, fireDate: reminder.at, reason: .priceCheck,
                title: String(localized: "Time to Check the Price"),
                body: product.opensOnlyInApp
                    ? String(localized: "\(product.title): its price shows only in the shop's app.")
                    : String(localized: "\(product.title): the shop shows its price once you sign in. Open its page in Laterwise.")
            )
        })
    }

    /// What a check found: a price that reached its target, a drop, a product back in stock.
    private func announce(_ id: String, _ result: PriceCheckResult) async {
        await announcePrice(of: id, result.outcome)
        if result.isBackInStock { await announceBackInStock(id) }
    }

    /// A watched product that was sold out can be bought again (Pro, with the price
    /// watch): its variant named, so the right size or shade is the one said.
    private func announceBackInStock(_ id: String) async {
        guard pro.isPro, let item = try? await repository.item(id: id) else { return }
        let card = item.card
        let product = item.typedFields?.product
        let variant = product?.variant.flatMap { ProductVariant.isNamed($0, in: card.title) ? nil : $0 }
        let name = [card.title, variant].compactMap { $0 }.joined(separator: ", ")
        await UserNotificationScheduler.notifyBackInStock(
            itemID: id,
            title: String(localized: "Back in stock: \(name)"),
            body: product?.price.map { String(localized: "Available again, now \(ItemRecord.money($0, currency: product?.currency)).") }
                ?? String(localized: "Available again.")
        )
    }

    /// A price that reached its target is announced to everyone; a drop, to Pro.
    func announcePrice(of id: String, _ outcome: PriceCheckOutcome) async {
        guard let item = try? await repository.item(id: id),
              let alert = PriceAlert.notice(for: outcome, target: item.targetPrice, includesDrops: pro.isPro)
        else { return }
        let currency = item.typedFields?.product?.currency
        let title = item.card.title
        switch alert {
        case .reachedTarget(let price, let target):
            await UserNotificationScheduler.notifyPriceDrop(
                itemID: id,
                title: String(localized: "Under your target: \(title)"),
                body: String(localized: "Now \(ItemRecord.money(price, currency: currency)), your target is \(ItemRecord.money(target, currency: currency)).")
            )
        case .dropped(let from, let to):
            await UserNotificationScheduler.notifyPriceDrop(
                itemID: id,
                title: String(localized: "Price drop: \(title)"),
                body: String(localized: "Now \(ItemRecord.money(to, currency: currency)), was \(ItemRecord.money(from, currency: currency)).")
            )
        }
    }

    /// Shows and trips that ended move to Done the morning after (Docs/save_types.md),
    /// with Undo.
    private func finishPastShowsAndTrips() async {
        guard let finished = try? await repository.finishPastShowsAndTrips(), !finished.isEmpty else { return }
        announceFinishedShowsAndTrips(finished)
    }

    /// Items understood without the model (or with an older prompt), and Briefs written
    /// without it, get another pass once the model is ready: at launch, or when it
    /// becomes ready while the app runs.
    private func requeueForModelIfReady() async {
        let isAvailable = IntelligenceStatus.current == .available
        let becameAvailable = isAvailable && !wasIntelligenceAvailable
        // Before awaiting: launch calls this from start() and becameActive() at once,
        // and only one of them should queue the work.
        wasIntelligenceAvailable = isAvailable
        guard becameAvailable else { return }
        await pipeline.requeueStaleUnderstanding()
        await pipeline.requeueStaleBriefs()
    }

    /// Ingests new captures, then runs enrichment. Coalesces overlapping calls.
    func processInbox() async {
        guard startupError == nil else { return }
        #if DEBUG && canImport(os)
        // A share taken in without Laterwise coming to the front (the Mac's share sheet over
        // Safari): what the share extension noted, before its capture is read.
        if let shared = ShareDiagnostics.take() { DebugTiming.event("share extension said:\n\(shared)") }
        #endif
        await pipeline.setComparesProductsAutomatically(pro.isPro)
        // Reading copies (§5.13, O7): packed for iCloud with Pro and original files
        // syncing; downloaded on cellular only if Settings says so.
        await pipeline.setKeepsCopiesInCloud(pro.isPro && SyncSettings.isEnabled() && SyncSettings.syncsOriginals())
        let copyNetwork = copyNetwork
        await pipeline.setCopyDownloadsAllowed { copyNetwork.isUnmetered || ReadingCopySettings.downloadsOnCellular() }
        await pipeline.setPriceObserver { [weak self] id, outcome in
            await self?.announcePrice(of: id, outcome)
        }
        await pipeline.setPageRenderer { url in await WebPagePriceReader.read(url) }
        // New saves appear in the Inbox at once, even while enrichment is busy with
        // earlier ones (a slow page, image analysis, a model download).
        await ingestNow()
        guard !isProcessing else {
            needsAnotherPass = true
            // The pass may be busy with something long (a model's download, a picture's
            // analysis): new saves are read beside it, not after it.
            readNewSaves()
            return
        }
        isProcessing = true
        // Its own task: a caller being cancelled (an expiring background task) mustn't
        // cut a pass short, drop the passes folded into it, or lose the next wake.
        let run = Task {
            await self.runPasses()
            // Straight after the last check of `needsAnotherPass`, with no suspension in
            // between, so a save that arrives now starts a new run rather than being missed.
            self.isProcessing = false
            await self.scheduleWake()
        }
        await run.value
    }

    private func runPasses() async {
        repeat {
            needsAnotherPass = false
            // Each stage runs even if the one before it failed.
            await ingestNow()
            // A full batch means more is waiting (e.g. a screenshot rescue): go round again,
            // unless the device is hot or in Low Power Mode, when a few jobs at a time will do.
            let budget = PowerBudget.current
            #if DEBUG && canImport(os)
            let passStarted = ContinuousClock.now
            #endif
            if budget.batchSize > 0, await pipeline.drain(limit: budget.batchSize) == budget.batchSize, budget == .full {
                needsAnotherPass = true
            }
            #if DEBUG && canImport(os)
            DebugTiming.log("pass jobs", nil, since: passStarted)
            let groupsStarted = ContinuousClock.now
            #endif
            // Suggested groups and Briefs follow the items they're built from. Not while the
            // device is critically hot; no model-written Briefs while it's warm or saving power.
            if budget != .paused {
                await pipeline.maintainGroups(writesBriefs: pro.isPro && budget == .full)
            }
            #if DEBUG && canImport(os)
            DebugTiming.log("pass groups", nil, since: groupsStarted)
            #endif
            // The same product saved from another shop: saved all the same, as every save
            // is; comparing them is Pro, offered now and then, not at every match.
            let found = await pipeline.takeFoundComparisons()
            if !pro.isPro, Self.offersComparison(for: found) {
                navigator.offer(.groupPrices)
            }
            await rescheduleMoments()
            // What search finds new and changed items by: their facets, and Chinese and
            // Japanese in pairs (§4). Each pass does a share; the rest at the next.
            if budget != .paused { await pipeline.refreshSearchTerms(batches: budget == .full ? 40 : 4) }
            // What articles' copies say past their start, for search (1.1.1): copies made
            // before, or from iCloud. Each pass reads a share of them.
            if budget != .paused { await pipeline.refreshCopyTexts(batches: budget == .full ? 20 : 2) }
        } while needsAnotherPass
    }

    /// Whether a newly found comparison is worth the paywall: once for each comparison
    /// group, and not more than once a week. The group's own page offers Pro every time.
    static func offersComparison(for groups: Set<String>, now: Date = Date(), defaults: UserDefaults = .standard) -> Bool {
        let offeredKey = "offer.comparison.groups", lastKey = "offer.comparison.lastAt"
        let offered = Set(defaults.stringArray(forKey: offeredKey) ?? [])
        let new = groups.subtracting(offered)
        guard !new.isEmpty else { return false }
        // Each group's first time is spent, shown or not: it doesn't come back later.
        defaults.set(Array(offered.union(new).suffix(500)), forKey: offeredKey)
        let last = defaults.double(forKey: lastKey)
        guard last == 0 || now.timeIntervalSinceReferenceDate - last >= 7 * 24 * 3600 else { return false }
        defaults.set(now.timeIntervalSinceReferenceDate, forKey: lastKey)
        return true
    }

    /// New saves' pages read now, beside the pass that's running: one lane at a time,
    /// none while the device is critically hot. What follows a save's read (its
    /// understanding, its vector) waits for the pass, folded into it already.
    private func readNewSaves() {
        let budget = PowerBudget.current
        guard newSavesLane == nil, budget.batchSize > 0 else { return }
        newSavesLane = Task {
            await self.pipeline.readNewSaves(limit: budget.batchSize)
            self.newSavesLane = nil
        }
    }

    /// Moves committed captures into the library. Quick, and kept apart from enrichment
    /// so a save never waits behind it. Coalesces overlapping calls.
    private func ingestNow() async {
        guard !isIngesting else {
            needsAnotherIngest = true
            return
        }
        isIngesting = true
        defer { isIngesting = false }
        repeat {
            needsAnotherIngest = false
            do {
                // Pro keeps any number of a page's highlights together (Docs/highlights.md).
                let report = try await ingestor.ingestPendingReportingFailures(keepsAllHighlights: pro.isPro)
                lastError = report.lastFailure?.localizedDescription
                // Saved again, or a highlight added to its page (or kept apart, at Free's
                // limit): said so, at the top of the window.
                AlreadySavedNotice.shared.announce(report.notices)
                // The 10th save is a good moment for a rating (`ReviewMoment`).
                ReviewMoment.shared.saved(max(0, report.ingested.count - report.notices.count))
                // A page's highlights saved on two devices before either had the other's
                // item: together in one, as on every device.
                _ = try? await repository.mergeItemsOfSamePage()
                // What's saved, for the share sheet to say "Already in Laterwise" next time.
                if let saved = try? await repository.savedLinkDates() {
                    try? SavedLinks.write(saved)
                }
                // And how many highlights each page has, for it to say where one goes.
                if let counts = try? await repository.highlightCountsByLink() {
                    try? SavedHighlights.write(counts)
                }
            } catch {
                lastError = error.localizedDescription
            }
            // What's still waiting couldn't be added; the Inbox says so, and why.
            let waiting = ingestor.waitingCount()
            CaptureStatus.shared.stuckCount = waiting
            CaptureStatus.shared.reason = waiting > 0 ? lastError : nil
        } while needsAnotherIngest
    }

    /// Runs the pipeline again when the next postponed job is due, while the app runs
    /// (the Mac app can run for weeks).
    private func scheduleWake() async {
        wake?.cancel()
        guard let due = await pipeline.nextDueDate() else { return }
        // At least a few seconds out, so a job due now can't make this spin; minutes
        // out while the device is hot or in Low Power Mode.
        let delay = min(max(due.timeIntervalSinceNow, PowerBudget.current.minimumWakeDelay), 6 * 60 * 60)
        wake = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            // This task is done waiting: the run it starts must not cancel it as the
            // previous wake (which would stop the chain of wakes).
            self.wake = nil
            await self.processInbox()
        }
    }

    /// Cooler, or out of Low Power Mode: catch up on what waited.
    private func watchPower() {
        guard powerObservers.isEmpty else { return }
        lastPowerBudget = PowerBudget.current
        let names = [ProcessInfo.thermalStateDidChangeNotification, Notification.Name.NSProcessInfoPowerStateDidChange]
        powerObservers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self else { return }
                Task { @MainActor in await self.powerChanged() }
            }
        }
    }

    private func powerChanged() async {
        let budget = PowerBudget.current
        defer { lastPowerBudget = budget }
        guard budget == .full, lastPowerBudget != .full else { return }
        await processInbox()
    }

    /// Back online: links saved meanwhile get their pages now instead of after backoff.
    private func watchNetwork() {
        guard pathMonitor == nil else { return }
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let online = path.status == .satisfied
            let unmetered = online && !path.isExpensive && !path.isConstrained
            Task { @MainActor in await self.networkChanged(online: online, unmetered: unmetered) }
        }
        monitor.start(queue: DispatchQueue(label: "com.veloworkspaces.nextmark.network"))
        pathMonitor = monitor
    }

    private func networkChanged(online: Bool, unmetered: Bool) async {
        copyNetwork.set(unmetered)
        // On Wi-Fi, from launch too: copies of articles saved before 1.1.0, or on another
        // device, a few at a time (§5.13, O3); copies put off on cellular, now (O7); copies
        // due to be brought up to date, while charging (Pro, O5).
        if unmetered, !wasUnmetered {
            wasUnmetered = true
            await pipeline.retryCopiesNow()
            await pipeline.requeueMissingReadingCopies(savedAfter: ReadingCopySettings.removedAt())
            // The copies put off run now, not when the pipeline next wakes (up to an hour).
            if wasOnline != false { await processInbox() }
            await updateCopiesIfDue()
        }
        wasUnmetered = unmetered
        defer { wasOnline = online }
        guard online, wasOnline == false else { return }
        await pipeline.retryFetchesNow()
        await pipeline.requeueMissingPages()
        await processInbox()
    }

    // MARK: Reading copies (Docs/release_1.1.0.md §5.13)

    /// Refresh Copy, by hand (O5).
    func refreshReadingCopy(_ itemID: String) async -> ReadingCopyOutcome {
        await pipeline.refreshReadingCopy(itemID: itemID)
    }

    /// Pro, Update Saved Copies (O5): copies last checked longer ago than Settings says,
    /// a few at a time, on Wi-Fi while charging; asked at most every few hours (coming to
    /// the front, Wi-Fi back, every few hours while open, and in the background on
    /// iPhone and iPad).
    func updateCopiesIfDue(now: Date = Date()) async {
        guard startupError == nil, wasUnmetered, PowerSource.isCharging,
              let interval = ReadingCopySettings.updateInterval(isPro: pro.isPro)
        else { return }
        let defaults = UserDefaults.standard
        if let last = defaults.object(forKey: Self.copyUpdatesAskedKey) as? Date, now.timeIntervalSince(last) < 6 * 3600 { return }
        defaults.set(now, forKey: Self.copyUpdatesAskedKey)
        if await pipeline.queueCopyUpdates(every: interval, now: now) > 0 {
            await processInbox()
        }
    }

    static let copyUpdatesAskedKey = "copyUpdatesAskedAt"

    /// The system's background task (iPhone and iPad, charging and connected): copies
    /// brought up to date, once the network is known.
    func updateCopiesInBackground() async {
        for _ in 0..<20 where wasOnline == nil {
            try? await Task.sleep(for: .milliseconds(250))
        }
        await updateCopiesIfDue()
    }
}

/// Whether the network is Wi-Fi or wired now, read by the pipeline as each reading copy
/// downloads (Download on Cellular off: not on cellular).
final class CopyNetwork: Sendable {
    private let unmetered = Mutex(false)

    var isUnmetered: Bool { unmetered.withLock { $0 } }

    func set(_ value: Bool) {
        unmetered.withLock { $0 = value }
    }
}

/// Whether the device is on power: copies are brought up to date only then (§5.13, O5).
enum PowerSource {
    @MainActor
    static var isCharging: Bool {
        #if os(iOS)
        UIDevice.current.isBatteryMonitoringEnabled = true
        return [.charging, .full].contains(UIDevice.current.batteryState)
        #else
        // kIOPSTimeRemainingUnlimited: on a power adapter.
        return IOPSGetTimeRemainingEstimate() == -2
        #endif
    }
}
