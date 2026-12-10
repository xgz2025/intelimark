//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import SwiftUI
import QuickLook
import UniformTypeIdentifiers
import Model
import Capture
import Library
import Intelligence
import Extraction
import DesignSystem
import Store

/// One item: what it is, what it says about itself (and where each fact came
/// from), why it was saved, its groups and its next steps.
struct ItemDetailView: View {
    let itemID: String
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @State private var item: ItemRecord?
    /// Deleted before it could be shown.
    @State private var isGone = false
    /// Its highlights (Docs/highlights.md), once read.
    @State private var highlights: [HighlightRecord] = []
    @State private var editingHighlight: HighlightRecord?
    @State private var showsHighlightPaywall = false
    @State private var context = ItemContext()
    @State private var newAction = ""
    @State private var showsAddToGroup = false
    @State private var showsDonePrompt = false
    @State private var showsFullText = false
    @State private var showsRecognizedText = false
    @State private var showsShare = false
    /// The item drawn as a card, to share where links don't preview well.
    @State private var card: URL?
    @State private var showsCardShare = false
    @State private var showsRename = false
    @State private var showsFieldsEditor = false
    @State private var showsReminder = false
    @State private var showsPassage = false
    /// A book scan's text, exported to a file to share or save.
    @State private var exportedText: URL?
    @State private var showsTextExport = false
    @State private var showsReminderPaywall = false
    @Environment(ProAccess.self) private var pro: ProAccess?
    @Environment(\.rowSheets) private var rowSheets
    @Environment(\.screenshotRescue) private var rescue
    @State private var titleDraft = ""
    @State private var noteDraft = ""
    @FocusState private var isEditingNote: Bool
    /// The saved photo, PDF or file itself, when it's on this device.
    @State private var original: URL?
    @State private var previewedFile: URL?
    /// The article's reading copy, where one has been made on this device.
    @State private var readingCopy: URL?
    /// What's known of it: when it was made or updated, and its highlights' places (O6).
    @State private var copyInfo: ReadingCopy?
    /// A PDF's link: the PDF kept on this device, to read offline.
    @State private var keptPDF: URL?
    @State private var showsReader = false
    /// The highlight the Reader opens at; nil opens it where it was left.
    @State private var readerFocus: String?
    @AppStorage(ArticleOpening.key) private var articleOpening = ArticleOpening.standard
    @State private var isRefreshingCopy = false
    /// What Refresh Copy did, said once it's done.
    @State private var copyRefresh: ReadingCopyOutcome?
    @State private var connection = ConnectionStatus.shared
    /// A paper's keyword tapped: Search for it, pushed.
    @State private var searchedKeyword: String?
    @Environment(\.openURL) private var openURL
    /// Laying out a very long text at once stalls the screen; longer text is shown on request.
    static let previewCharacters = 4_000

    var body: some View {
        Group {
            if let item {
                content(item)
            } else if isGone {
                ContentUnavailableView(
                    "Not in Laterwise Anymore", systemImage: "trash",
                    description: Text("It was deleted, perhaps on another device.")
                )
            } else {
                ProgressView()
            }
        }
        .task(id: itemID) {
            // Another item in the same screen (the Mac's detail column): shown afresh.
            isGone = false
            var wasShown = false
            for await value in services.items.observeItem(id: itemID).ignoringErrors() {
                defer { wasShown = value != nil }
                item = value
                // Kept as typed while editing; otherwise follows the item (another device).
                if !isEditingNote { noteDraft = value?.note ?? "" }
                guard value == nil else { continue }
                // Deleted for good while shown (Empty Trash, another device): nothing left
                // to show, so the screen closes. Gone before it was ever shown (opened from an
                // old notification, a link): it says so instead. Closing a screen still being
                // pushed ends the app.
                if wasShown { dismiss() } else { isGone = true }
            }
        }
        .task(id: itemID) {
            for await value in services.items.observeHighlights(forItem: itemID).ignoringErrors() {
                highlights = value
            }
        }
        // Again once the PDF a sign-in got is kept.
        .task(id: "\(itemID)-\(item?.card.pdfNeedsSignIn == true)") {
            original = await originalFile()
        }
        // Again as its copy is made, or made again (or removed in Settings): offline, Open
        // goes to it.
        .task(id: itemID) {
            for await _ in services.items.observeReadingCopy(forItem: itemID).ignoringErrors() {
                loadReadingCopy()
            }
        }
        .task(id: itemID) {
            // Opening an item keeps it out of the stale pile in the Weekly Review. After
            // the screen is up: the write redraws the lists behind it.
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            try? await services.items.markOpened(itemID)
        }
        .quickLookPreview($previewedFile)
        // On the screen, not in the list: a list's rows can't hold a destination.
        .navigationDestination(item: $searchedKeyword) { keyword in
            SearchView(services: services, text: keyword)
        }
        .alert(
            copyRefresh.map(Self.refreshTitle) ?? Text(verbatim: ""),
            isPresented: Binding(get: { copyRefresh != nil }, set: { if !$0 { copyRefresh = nil } }),
            presenting: copyRefresh
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { outcome in
            Self.refreshMessage(outcome)
        }
        .task(id: itemID) {
            for await value in services.groups.context(forItem: itemID).ignoringErrors() {
                context = value
            }
        }
    }

    private func content(_ item: ItemRecord) -> some View {
        let suggestions = ActionSuggester.suggestions(for: item.digest)
            .filter { !context.knownActionTitles.contains($0.title.lowercased()) }
        return List {
            Section {
                header(item)
            }

            if item.needsConfirmation, item.status != .trashed {
                CorrectionBanner(item: item, services: services) { showsFieldsEditor = true }
            }

            // A PDF's link the site gave Laterwise a sign-in or a code page for: the way to
            // the PDF, right under the title it would give.
            if item.card.pdfNeedsSignIn, let link = item.canonicalURL.flatMap({ URL(string: $0) }) {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(
                            "\(link.host() ?? "The site") didn't give Laterwise this PDF. It may want you to sign in, or to enter a code.",
                            systemImage: "person.crop.circle.badge.exclamationmark"
                        )
                        .font(.callout)
                        .foregroundStyle(.orange)
                        Button("Sign In to Get the PDF", systemImage: "arrow.down.doc") {
                            rowSheets?.documentPage = DocumentPageRequest(item: item, url: link)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
            }

            // The page's highlights, each its own card. A mail message's quote, or text an
            // app shared, as it came; an app's share text around a link ("【京东】https://…
            // 「…」") is how it arrived, not something to read: the title names it.
            if !highlights.isEmpty {
                HighlightsSection(
                    item: item, highlights: highlights, services: services,
                    editing: $editingHighlight, showsPaywall: $showsHighlightPaywall,
                    open: { highlight in openPage(at: highlight) },
                    placements: copyInfo?.placements ?? [:]
                )
            } else if let quote = item.text, !quote.isEmpty, !item.hasWebHighlight,
                      item.anchor != nil || !(item.kind == .link && quote.contains("http")) {
                Section {
                    longText(quote)
                        .italic(item.anchor != nil)
                } header: {
                    if item.anchor == nil { Text("Text") } else { Text("Highlight") }
                }
            }

            if let trip = item.typedFields?.trip {
                ForEach(Array(trip.legs.enumerated()), id: \.offset) { index, leg in
                    TripLegSection(leg: leg, mode: trip.mode, index: index, count: trip.legs.count, origin: trip.origin)
                }
            }

            Section("Details") {
                ForEach(item.facts) { fact in
                    FactRow(fact: fact, link: link(for: fact, of: item))
                }
            }

            // A paper's abstract, whole: what it found, before opening it. Its keywords
            // under it, each a search for the other things saved on it.
            let article = item.typedFields?.article
            let keywords = article?.keywords ?? []
            if let abstract = article?.abstract, !abstract.isEmpty {
                Section("Abstract") {
                    longText(MathText.unicode(abstract))
                    if !keywords.isEmpty { KeywordChips(keywords: keywords) { searchedKeyword = $0 } }
                }
            } else if !keywords.isEmpty, article?.isPaper == true {
                // A paper's own terms; a document's (a tool's, a template's) aren't shown.
                Section("Keywords") {
                    KeywordChips(keywords: keywords) { searchedKeyword = $0 }
                }
            }

            if item.saveType == .show || item.saveType == .travel {
                ItemRemindersSection(item: item, services: services)
            }

            if item.saveType == .product || isUnreadShopLink(item) {
                ProductPriceSection(item: item, services: services, groups: context.groups)
            }

            foundInText(item)

            if let recognized = recognizedText(of: item) {
                // Not a disclosure group: on the Mac its text keeps to a narrow column.
                Section {
                    if showsRecognizedText {
                        longText(recognized.text)
                            .font(.callout)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    // A book page's passage worth keeping, as a quote of its own.
                    Button("Save a Passage…", systemImage: "text.quote") { showsPassage = true }
                        .help(Text("Keep part of this text as a quote, with the page it's from"))
                    // A book scan's text, all of it, in paragraphs: to paste, read or keep elsewhere.
                    if BookTextExport.isBookScan(item, groups: context.groups) {
                        Button("Copy Text", systemImage: "doc.on.doc") { copyBookText(item) }
                            .help(Text("Copy the pages' text, in paragraphs"))
                        Button("Export Text as PDF…", systemImage: "doc.richtext") { exportBookText(item, as: .pdf) }
                            .help(Text("A PDF of the pages' text, set to read, with the book's page numbers"))
                            .sharePicker(isPresented: $showsTextExport, items: [exportedText].compactMap { $0 })
                        Button("Export as Markdown…", systemImage: "doc.plaintext") { exportBookText(item, as: .markdown) }
                            .help(Text("The pages' text as Markdown, for notes apps"))
                    }
                } header: {
                    HStack {
                        Text(recognized.title)
                        Spacer()
                        // "Show Text": "Show" alone is also a ticket's show (a performance).
                        Button(showsRecognizedText ? LocalizedStringKey("Hide") : "Show Text") {
                            withAnimation { showsRecognizedText.toggle() }
                        }
                        .buttonStyle(.borderless)
                        .font(.footnote)
                        .textCase(nil)
                    }
                }
            }

            Section("Why You Saved It") {
                IntentPicker(selection: Binding(
                    get: { item.intent },
                    set: { intent in
                        let (items, id) = (services.items, item.id)
                        // A binding's setter may run off the main actor: report from a main-actor task.
                        Task { @MainActor in
                            do {
                                try await items.setIntent(intent, forItem: id)
                            } catch {
                                EditFailure.shared.report(error)
                            }
                        }
                    }
                ))
                if item.intent == nil, let suggested = item.suggestedIntent {
                    Text("Looks like: \(Text(suggested.title))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                TextField("Add a note", text: $noteDraft, axis: .vertical)
                    .lineLimit(1...8)
                    .focused($isEditingNote)
                    .onSubmit { saveNote() }
                    .onChange(of: isEditingNote) { _, editing in
                        if !editing { saveNote() }
                    }
            }

            Section {
                ForEach(context.groups) { group in
                    NavigationLink(value: GroupLink(id: group.id)) {
                        GroupLabel(group: group)
                    }
                }
                Button("Add to Group…", systemImage: "plus") { showsAddToGroup = true }
            } header: {
                Text("Groups")
            }

            Section("Actions") {
                ForEach(context.actions) { action in
                    ActionRow(action: action) { toggle(action) }
                        .swipeActions {
                            Button("Delete", systemImage: "trash") { deleteAction(action) }
                                .tint(.red)
                        }
                        .contextMenu {
                            Button("Delete Action", systemImage: "trash", role: .destructive) { deleteAction(action) }
                        }
                }
                ForEach(suggestions, id: \.self) { suggestion in
                    SuggestedActionRow(suggestion: suggestion) {
                        let repository = services.actions
                        performEdit { _ = try await repository.accept(suggestion) }
                    } onDismiss: {
                        let repository = services.actions
                        performEdit { try await repository.dismiss(suggestion) }
                    }
                }
                reminderButton(item)
                TextField("Add an action", text: $newAction)
                    .onSubmit { addAction() }
                    .submitLabel(.done)
            }
        }
        // No title in the bar: the header says it, large (as Mail and Notes show a message).
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar { toolbar(item) }
        // On the list, not in its header: Open and Share are in the bar, tapped with the
        // header scrolled away (and a row off screen has nothing to present from).
        .modifier(OpenPresentations(
            showsShare: $showsShare, showsCardShare: $showsCardShare, showsReader: $showsReader,
            shared: [original ?? pageLink(item)].compactMap { $0 }, cardShared: [card, pageLink(item)].compactMap { $0 },
            reader: readingCopy.map { ReaderView(item: item, document: $0, services: services, focusedHighlight: readerFocus) }
        ))
        .sheet(isPresented: $showsPassage) {
            PassageSheet(item: item, groups: context.groups, services: services)
        }
        .highlightSheets(editing: $editingHighlight, showsPaywall: $showsHighlightPaywall, services: services)
        .readReminderSheets(
            itemID: item.id, title: Self.isToRead(item) ? ReadReminder.actionTitle : ReadReminder.returnTitle,
            services: services, isPresented: $showsReminder, showsPaywall: $showsReminderPaywall
        )
        // Leaving while still typing keeps the note.
        .onDisappear { saveNote() }
        .sheet(isPresented: $showsAddToGroup) {
            AddToGroupSheet(itemIDs: [item.id], services: services)
        }
        .sheet(isPresented: $showsFieldsEditor) {
            FieldsEditor(item: item, services: services)
        }
        .alert("Rename", isPresented: $showsRename) {
            TextField("Title", text: $titleDraft)
            Button("Save") {
                let (items, id, title) = (services.items, item.id, titleDraft)
                performEdit { try await items.setTitle(title, forItem: id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Leave it empty to use the title Laterwise found.")
        }
        .alert("All Actions Done", isPresented: $showsDonePrompt) {
            Button("Mark Item as Done") { finish(item, as: .done) }
            Button("Keep in Later", role: .cancel) {}
        } message: {
            Text("You've finished every action for “\(item.displayTitle)”. Mark the item as done too? It moves from Later to Done.")
        }
    }

    @ToolbarContentBuilder
    private func toolbar(_ item: ItemRecord) -> some ToolbarContent {
        // As Mail and Notes have them under a message: Share and Pin at the bottom's
        // leading end, Open at its trailing end, alike. On the Mac, in the window's bar.
        #if os(iOS)
        ToolbarItemGroup(placement: .bottomBar) {
            shareMenu(item)
            pinButton(item)
        }
        ToolbarSpacer(.flexible, placement: .bottomBar)
        ToolbarItem(placement: .bottomBar) {
            openMenu(item)
        }
        #else
        ToolbarItemGroup(placement: .primaryAction) {
            openMenu(item)
            shareMenu(item)
            pinButton(item)
        }
        #endif
        ToolbarItem(placement: .primaryAction) {
            switch item.status {
            case .done:
                Button { setStatus(.active) } label: {
                    Label("Mark as Not Done", systemImage: "arrow.uturn.backward.circle")
                }
                .help(Text("Not done after all: move it back to Later"))
            case .trashed:
                Button { setStatus(.active) } label: {
                    Label("Restore", systemImage: "arrow.uturn.backward")
                }
                .help(Text("Take it out of the Trash and back into Later"))
            default:
                Button { finish(item, as: .done) } label: {
                    Label("Mark as Done", systemImage: "checkmark.circle")
                }
                .help(Text("Mark as done: it leaves Later and waits in Done. It stays in its groups and in Search."))
            }
        }
        ToolbarItem(placement: .secondaryAction) {
            Button {
                titleDraft = item.userTitle ?? item.displayTitle
                showsRename = true
            } label: {
                Label("Rename…", systemImage: "pencil")
            }
            .help(Text("Give it your own title"))
        }
        // Refresh Copy, by hand, whatever the setting (Free; §5.13, O5).
        // Not for a link saved with its PDF, which is on this device already.
        if item.wantsReadingCopy, item.status != .trashed, linkPDF == nil || keptPDF != nil {
            ToolbarItem(placement: .secondaryAction) {
                Button {
                    refreshCopy(item)
                } label: {
                    Label(readingCopy == nil && keptPDF == nil ? LocalizedStringKey("Make Offline Copy") : "Refresh Copy", systemImage: "arrow.clockwise")
                }
                .disabled(isRefreshingCopy)
                .help(Text("Make the article's copy again if its page changed, to read offline"))
            }
        }
        if [.travel, .show, .receipt, .product].contains(item.saveType) {
            ToolbarItem(placement: .secondaryAction) {
                Button {
                    showsFieldsEditor = true
                } label: {
                    Label("Edit Details…", systemImage: "square.and.pencil")
                }
                .help(Text("Fix the details Laterwise read: times, places, prices"))
            }
        }
        if item.status != .trashed {
            if item.sourceAssetID != nil, rescue != nil {
                // A screenshot still in Photos: from there too, if the person wants. Both
                // choices in the bar itself: a dialog asked for from the bar's overflow
                // menu may not show.
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Move to Trash and Delete from Photos", systemImage: "photo.badge.minus", role: .destructive) {
                            trashScreenshots([item], alsoFromPhotos: true, services: services, rescue: rescue)
                            dismiss()
                        }
                        Button("Move to Trash Only", systemImage: "trash") { finish(item, as: .trashed) }
                    } label: {
                        Label("Move to Trash", systemImage: "trash")
                    }
                    .help(Text("Move to the Trash, and delete it from Photos too if you want"))
                }
            } else {
                ToolbarItem(placement: .secondaryAction) {
                    Button(role: .destructive) {
                        finish(item, as: .trashed)
                    } label: {
                        Label("Move to Trash", systemImage: "trash")
                    }
                    .help(Text("Move to the Trash: it leaves Later and its groups. You can restore it for 30 days."))
                }
            }
        }
    }

    private func header(_ item: ItemRecord) -> some View {
        let card = item.card
        return VStack(alignment: .leading, spacing: 8) {
            if item.thumbnailURL(in: services.itemsDirectory) == nil, card.style == .product || card.style == .web,
               let picture = (item.typedFields?.product?.imageURL ?? item.heroImageURL).flatMap({ URL(string: PageText.secureImage($0)) }) {
                // A product's (or page's) own picture, as its row shows it.
                AsyncImage(url: picture) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    EmptyView()
                }
                .frame(maxWidth: .infinity, maxHeight: card.style == .product ? 280 : 180)
                .clipShape(.rect(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            }
            if let preview = item.thumbnailURL(in: services.itemsDirectory) {
                Button {
                    previewedFile = original
                } label: {
                    AsyncImage(url: preview) { image in
                        image.resizable().scaledToFit()
                    } placeholder: {
                        EmptyView()
                    }
                    .frame(maxWidth: .infinity, maxHeight: 280)
                    .clipShape(.rect(cornerRadius: 12, style: .continuous))
                    .id(item.updatedAt)
                }
                .buttonStyle(.plain)
                .disabled(original == nil)
                .accessibilityLabel(Text(Self.openTitle(for: item.kind, file: original)))
                .help(Text(Self.openTitle(for: item.kind, file: original)))
            }
            if card.source != nil || readingCopy != nil || linkPDF != nil {
                HStack(spacing: 6) {
                    if let source = card.source {
                        Text(source)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    // Its reading copy, or its PDF, is on this device (§5.13).
                    if readingCopy != nil || linkPDF != nil {
                        Label("Available Offline", systemImage: "arrow.down.circle")
                            .labelStyle(.titleAndIcon)
                            .lineLimit(1)
                            .layoutPriority(1)
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(card.title)
                    .font(.title2.bold())
                    .textSelection(.enabled)
                Spacer(minLength: 0)
                if let figure = card.figure {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(figure)
                            .font(.title2.bold().monospacedDigit())
                            .foregroundStyle(.primary)
                        if let full = card.fullPrice {
                            Text(full)
                                .font(.subheadline.monospacedDigit())
                                .strikethrough()
                                .foregroundStyle(.secondary)
                                .accessibilityLabel(Text("Full price \(full)"))
                        }
                        if card.isSoldOut {
                            Text("Sold Out")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                } else if card.isSoldOut {
                    Text("Sold Out")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            if let byline = card.byline {
                Text(byline)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let snippet = Self.snippet(for: item, card: card) {
                Text(snippet)
                    .textSelection(.enabled)
            }
        }
        .padding(.vertical, 4)
    }

    /// What it is, in a line or two: the summary or what the picture shows, unless
    /// that's only the start of the recognized text (shown in full below) or the
    /// receipt's own lines (its facts say it better).
    static func snippet(for item: ItemRecord, card: ItemCard) -> String? {
        let candidates: [String?] = switch card.style {
        case .receipt, .travel: []
        // A Chinese marketplace's page says nothing more of the product than its name.
        case .product: ShopLink.isChineseMarketplace(item.canonicalURL.flatMap { URL(string: $0) }) ? []
            : [item.typedFields?.product?.description, item.typedFields?.pageDescription, item.summary]
        case .photo: [item.imageDescription, item.summary]
        // A paper's abstract has a section of its own.
        case .article where item.typedFields?.article?.abstract != nil: []
        // A summary Apple Intelligence wrote, else the page's own description (as search
        // results show it), else the first words.
        default: item.derivedVersion > 0 ? [item.summary, item.typedFields?.pageDescription]
            : [item.typedFields?.pageDescription, item.summary]
        }
        // The first that isn't only the start of the text shown in full below (a picture's,
        // a note's, a book scan's), or of a page's words.
        let shownBelow = [item.ocrText, item.text, item.kind == .link ? nil : item.contentText]
        let echoesPage = item.kind == .link ? item.contentText : nil
        for candidate in candidates {
            guard let text = candidate.map({ PageText.withoutFurniture(PageText.withoutTags($0)) })?
                    .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty,
                  text.caseInsensitiveCompare(card.title) != .orderedSame
            else { continue }
            let start = text.hasSuffix("…") ? String(text.dropLast()) : text
            let echoed = shownBelow.contains { source in
                source?.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(start) == true
            }
            // A page's first words as its summary (no Apple Intelligence): menus and bylines
            // as often as not; its description, or nothing, says it better.
            let firstWords = candidate == item.summary
                && echoesPage?.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(start) == true
            if !echoed, !firstWords { return text }
        }
        return nil
    }

    /// The text read from a picture, or from a book's scanned pages (a PDF in a book's
    /// group), with what to call it.
    private func recognizedText(of item: ItemRecord) -> (title: LocalizedStringKey, text: String)? {
        let isBookScan = item.kind == .pdf && context.groups.contains { $0.emoji == BookPage.emoji }
        let text = item.kind == .image ? item.ocrText : isBookScan ? item.contentText : nil
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return (item.kind == .image ? "Text in the Picture" : "Text on the Pages", text)
    }

    /// Saved to read: its purpose is Read, or, with none given, Read is what it looks like.
    static func isSavedToRead(_ item: ItemRecord) -> Bool {
        item.intent == .read || (item.intent == nil && item.suggestedIntent == .read)
    }

    /// Something to read: a page, an article or paper, a document.
    static func isToRead(_ item: ItemRecord) -> Bool {
        [.web, .article, .document].contains(item.card.style) || item.intent == .read
    }

    /// A time to come back to it, where none is set: once set, it's one of its actions.
    @ViewBuilder
    private func reminderButton(_ item: ItemRecord) -> some View {
        // Its reminder can't ring with notifications off: says so, with the way to turn them on.
        NotificationAccessRow(isNeeded: context.actions.contains { $0.isTimedReminder && ($0.remindAt ?? .distantPast) > Date() })
        // Only for what was saved to read, as the Save sheet offers it: a show or a trip
        // has reminders of its own, a product its price watch.
        if item.status != .trashed, Self.isSavedToRead(item), !context.actions.contains(where: \.isTimedReminder) {
            Button {
                askForReminder()
            } label: {
                Label("Remind Me to Read…", systemImage: "bell.badge")
            }
            .help(Text("Pick a time: Laterwise reminds you then"))
        }
    }

    /// The reminder sheet, or on Free with its one reminder taken, the paywall.
    private func askForReminder() {
        let (services, isPro) = (services, pro?.isPro == true)
        Task {
            if await services.canAddReminder(isPro: isPro) {
                showsReminder = true
            } else if let rowSheets {
                rowSheets.paywall = PaywallRequest(feature: .moments)
            } else {
                showsReminderPaywall = true
            }
        }
    }

    /// Where a fact leads, if anywhere: a photo's place in Maps, a paper's DOI page.
    private func link(for fact: ItemFact, of item: ItemRecord) -> URL? {
        switch fact.label {
        case .location: item.photoMapsURL
        case .doi: item.typedFields?.article?.doiURL
        default: nil
        }
    }

    /// A shop's link whose page showed no product without a sign-in (Pinduoduo): its
    /// price section has the shop page sheet, where the person signs in. Not once
    /// they've said it isn't a product.
    private func isUnreadShopLink(_ item: ItemRecord) -> Bool {
        guard item.typedFields?.product == nil, item.typedFields?.rejected?.contains(SaveType.product.rawValue) != true else { return false }
        return ProductPage.isShop(item.canonicalURL.flatMap { URL(string: $0) })
    }

    /// Dates and places found in the text, each with the words it was read from.
    @ViewBuilder
    private func foundInText(_ item: ItemRecord) -> some View {
        let dates = item.inferredDates
        let places = item.inferredPlaces
        if !dates.isEmpty || !places.isEmpty {
            Section {
                ForEach(dates, id: \.self) { date in
                    InferredFactRow(
                        title: Text(date.role.title),
                        value: date.date.formatted(date: .abbreviated, time: date.hasTime ? .shortened : .omitted),
                        systemImage: date.role == .deadline || date.role == .expiry ? "hourglass" : "calendar",
                        evidence: date.evidence.map { item.context(of: $0) ?? $0 },
                        source: date.source
                    )
                }
                ForEach(places, id: \.self) { place in
                    let row = InferredFactRow(
                        title: Text("Place"),
                        value: [place.name, place.address].compactMap { $0 }.joined(separator: " · "),
                        systemImage: "mappin.and.ellipse",
                        evidence: nil,
                        source: place.source
                    )
                    if let maps = place.mapsURL {
                        Link(destination: maps) { row }
                            .help(Text("Show in Maps"))
                    } else {
                        row
                    }
                }
            } header: {
                Text("Found in the Text")
            } footer: {
                Text("Read from the words in this item. Check them before you rely on them.")
            }
        }
    }

    private func longText(_ text: String) -> some View {
        let isLong = text.count > Self.previewCharacters
        return VStack(alignment: .leading, spacing: 8) {
            Text(isLong && !showsFullText ? String(text.prefix(Self.previewCharacters)) + "…" : text)
                .textSelection(.enabled)
            if isLong && !showsFullText {
                Button("Show All") { showsFullText = true }
            }
        }
    }

    /// The page: with every highlight marked, at the first; a mail message at its place.
    private func pageLink(_ item: ItemRecord) -> URL? {
        HighlightRecord.pageLink(for: highlights)
            ?? (item.hasWebHighlight ? nil : item.anchorURL)
            ?? item.canonicalURL.flatMap { URL(string: $0) }
    }

    /// Where Open goes.
    private enum OpenTarget {
        /// The saved file (a PDF, a photo), in Quick Look.
        case file(URL)
        /// The article's copy, in the Reader.
        case reader
        /// The page, in the browser.
        case page(URL)
    }

    /// A file saved (a PDF, a photo) opens itself; an article opens from its copy, in the
    /// Reader (always offline; online unless Settings says Safari or the copy looks short),
    /// else as the page (§5.13).
    private func openTarget(_ item: ItemRecord) -> OpenTarget? {
        let link = pageLink(item)
        if let original, item.kind != .link || link == nil { return .file(original) }
        // A PDF's link with the PDF on this device: the PDF, offline always, and online
        // unless Settings says Safari.
        if item.kind == .link, let pdf = linkPDF, let link {
            return connection.isOnline && articleOpening == .safari ? .page(link) : .file(pdf)
        }
        if opensInReader { return .reader }
        if let link { return .page(link) }
        if let original { return .file(original) }
        return readingCopy == nil ? nil : .reader
    }

    /// Open: the page, its copy or the file, as `openTarget` decides; held (or clicked
    /// on its arrow on the Mac), the other ways it can open.
    @ViewBuilder
    private func openMenu(_ item: ItemRecord) -> some View {
        if let target = openTarget(item) {
            let link = pageLink(item)
            Menu {
                if let link {
                    Button("Open Page", systemImage: "safari") { openURL(link) }
                }
                if readingCopy != nil {
                    Button("Open in Reader", systemImage: "doc.plaintext") { openReader(at: nil) }
                }
                if let file = original ?? keptPDF {
                    Button(Self.openTitle(for: item.kind, file: file), systemImage: "eye") { previewedFile = file }
                }
            } label: {
                // In words, not an icon among icons: the one button nearly every visit is for.
                Text(Self.openWord(target, item.kind))
                    .accessibilityLabel(Text(Self.openName(target, item.kind)))
            } primaryAction: {
                open(target, item)
            }
            .help(Text(Self.openHelp(target)))
        }
    }

    private func open(_ target: OpenTarget, _ item: ItemRecord) {
        switch target {
        case .file(let file):
            previewedFile = file
        case .reader:
            // With one highlight, the Reader opens at it, as the page would.
            let only = highlights.count == 1 ? highlights[0] : nil
            let found = only.map { $0.pageHighlight != nil && copyInfo?.placements?[$0.id]?.state != .missing } ?? false
            openReader(at: found ? only?.id : nil)
        case .page(let link):
            openURL(link)
        }
    }

    /// Open's word: Read, or View for a photo.
    private static func openWord(_ target: OpenTarget, _ kind: ItemKind) -> LocalizedStringKey {
        guard case .file(let file) = target else { return "Read" }
        let isPhoto = kind == .image || UTType(filenameExtension: file.pathExtension)?.conforms(to: .image) == true
        return isPhoto ? "View" : "Read"
    }

    /// What Open does, for VoiceOver.
    private static func openName(_ target: OpenTarget, _ kind: ItemKind) -> LocalizedStringKey {
        switch target {
        case .file(let file): openTitle(for: kind, file: file)
        case .reader: "Open in Reader"
        case .page: "Open Page"
        }
    }

    private static func openHelp(_ target: OpenTarget) -> LocalizedStringKey {
        switch target {
        case .file: "Quick Look"
        case .reader: "Read the saved copy, online or offline"
        case .page: "Open the page in your browser"
        }
    }

    /// The item, its file, or a card of it for where links don't preview well.
    private func shareMenu(_ item: ItemRecord) -> some View {
        Menu {
            if original != nil || pageLink(item) != nil {
                Button("Share…", systemImage: "square.and.arrow.up") { showsShare = true }
            }
            Button("Share as Card…", systemImage: "photo.on.rectangle") { shareCard(item) }
            if BookTextExport.isBookScan(item, groups: context.groups) {
                Divider()
                Button("Export Text as PDF…", systemImage: "doc.richtext") { exportBookText(item, as: .pdf) }
                Button("Export as Markdown…", systemImage: "doc.plaintext") { exportBookText(item, as: .markdown) }
            }
        } label: {
            Label("Share", systemImage: "square.and.arrow.up")
        }
        .help(Text("Share it, or a card of it for where links don't show well"))
    }

    /// Pinned at the top of Later (as Mail and Notes pin).
    @ViewBuilder
    private func pinButton(_ item: ItemRecord) -> some View {
        if item.status != .trashed {
            Button {
                let (items, id, pinned) = (services.items, item.id, !item.pinned)
                performEdit { try await items.setPinned(pinned, forItem: id) }
            } label: {
                Label(item.pinned ? "Unpin" : "Pin", systemImage: item.pinned ? "pin.fill" : "pin")
            }
            .help(item.pinned ? Text("Take it off the top of Later") : Text("Keep it at the top of Later"))
        }
    }

    /// A highlight tapped: the article's copy at it, in the Reader, where it's drawn for
    /// sure (online too, whatever opens the article); else the page at it, in the browser
    /// (§5.13).
    private func openPage(at highlight: HighlightRecord) {
        let inCopy = highlight.pageHighlight != nil && copyInfo?.placements?[highlight.id]?.state != .missing
        let link = highlight.pageLink(with: highlights)
        if inCopy, readingCopy != nil, copyInfo?.isComplete == true || !connection.isOnline || link == nil {
            openReader(at: highlight.id)
        } else if let link {
            openURL(link)
        } else if readingCopy != nil {
            openReader(at: nil)
        }
    }

    private func loadReadingCopy() {
        let directory = services.itemsDirectory?.appending(path: itemID)
        readingCopy = directory.flatMap { ReadingCopy.document(inItemDirectory: $0) }
        keptPDF = directory.flatMap { ReadingCopy.pdf(inItemDirectory: $0) }
        copyInfo = readingCopy == nil ? nil : directory.flatMap { ReadingCopy.load(fromItemDirectory: $0) }
        remakeIfShort()
    }

    /// A copy that looks short, or was made an older way, is made again quietly when its
    /// item is opened (an automatic Refresh Copy): the article opens as the page until
    /// then. Once a day at most for one that came out short again, and as Download on
    /// Cellular allows.
    private func remakeIfShort() {
        guard let copy = copyInfo, !copy.isComplete, !isRefreshingCopy, connection.allowsCopyDownloads,
              copy.version < ReadingCopy.currentVersion || (copy.checkedAt ?? copy.madeAt) < Date().addingTimeInterval(-86_400),
              QuietRemakes.shared.start(itemID)
        else { return }
        let (services, itemID) = (services, itemID)
        Task {
            _ = await services.refreshReadingCopy(itemID)
            loadReadingCopy()
        }
    }

    private func refreshCopy(_ item: ItemRecord) {
        isRefreshingCopy = true
        let (services, itemID) = (services, item.id)
        Task {
            let outcome = await services.refreshReadingCopy(itemID)
            loadReadingCopy()
            isRefreshingCopy = false
            copyRefresh = outcome
        }
    }

    /// The PDF a link leads to, on this device: saved with it, or kept to read offline.
    private var linkPDF: URL? {
        if let original, UTType(filenameExtension: original.pathExtension)?.conforms(to: .pdf) == true { return original }
        return keptPDF
    }

    /// Whether the article opens in its reading copy: online as Settings says (where the
    /// copy is whole), and always offline, where the copy is all there is (§5.13).
    private var opensInReader: Bool {
        _ = connection.isOnline
        return articleOpening.opensInReader(copy: readingCopy == nil ? nil : copyInfo)
    }

    private func openReader(at highlight: String?) {
        readerFocus = highlight
        showsReader = true
    }

    /// A book scan's text, laid out in paragraphs, on the clipboard.
    private func copyBookText(_ item: ItemRecord) {
        let (groups, services) = (context.groups, services)
        Task {
            guard let document = await BookTextExport.document(for: item, groups: groups, services: services) else { return }
            HighlightsSection.copy(document.text.text)
        }
    }

    /// A book scan's text as a reading PDF or as Markdown, made now, then shared or saved.
    private func exportBookText(_ item: ItemRecord, as format: BookTextExport.Format) {
        let (groups, services) = (context.groups, services)
        Task {
            guard let document = await BookTextExport.document(for: item, groups: groups, services: services),
                  let file = BookTextExport.file(for: document, as: format)
            else { return }
            exportedText = file
            showsTextExport = true
        }
    }

    /// The item drawn as a card (its picture, title, price or words, and a small
    /// Laterwise mark), shared with its link.
    private func shareCard(_ item: ItemRecord) {
        let directory = services.itemsDirectory
        Task {
            guard let rendered = await ShareCard.render(item, itemsDirectory: directory) else { return }
            card = rendered
            showsCardShare = true
        }
    }

    static func openTitle(for kind: ItemKind, file: URL? = nil) -> LocalizedStringKey {
        // A link's file says what it is by its own kind: the product's picture.
        let type = file.flatMap { UTType(filenameExtension: $0.pathExtension) }
        if kind == .image || type?.conforms(to: .image) == true { return "View Photo" }
        if kind == .pdf || type?.conforms(to: .pdf) == true { return "View PDF" }
        return "View File"
    }

    /// The original file, if it's on this device (originals may not sync). Not a link's
    /// file of no known kind: a shopping app (Taobao) sends its link with data of its own,
    /// which nothing can show.
    private func originalFile() async -> URL? {
        guard let directory = services.itemsDirectory,
              let attachment = try? await services.items.attachments(forItem: itemID).first(where: { $0.role == .original })
        else { return nil }
        if let type = UTType(attachment.contentType), type.isDynamic || [UTType.data, .item, .content].contains(type),
           (try? await services.items.item(id: itemID))?.canonicalURL != nil {
            return nil
        }
        let url = directory.appending(path: itemID).appending(path: attachment.fileName)
        return FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) ? url : nil
    }

    private func addAction() {
        let title = newAction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        newAction = ""
        let (repository, id) = (services.actions, itemID)
        performEdit { _ = try await repository.add(title: title, itemID: id) }
    }

    private func deleteAction(_ action: ActionRecord) {
        let repository = services.actions
        performEdit { try await repository.delete(action.id) }
    }

    private func toggle(_ action: ActionRecord) {
        let (repository, id) = (services.actions, itemID)
        performEdit {
            let completion = try await repository.setDone(action.status != .done, forAction: action.id)
            if completion.finishedItemID == id { showsDonePrompt = true }
        }
    }

    private func saveNote() {
        guard let item, noteDraft.trimmingCharacters(in: .whitespacesAndNewlines) != (item.note ?? "") else { return }
        let (items, id, note) = (services.items, item.id, noteDraft)
        performEdit { try await items.setNote(note, forItem: id) }
    }

    private func setStatus(_ status: ItemStatus) {
        guard let item else { return }
        changeStatus(status, of: [item], using: services.items)
    }

    /// Done or trashed, the item leaves the list it was opened from: go back to it
    /// (the banner there offers Undo).
    private func finish(_ item: ItemRecord, as status: ItemStatus) {
        changeStatus(status, of: [item], using: services.items)
        dismiss()
    }
}

/// The item's share sheets and its Reader.
private struct OpenPresentations: ViewModifier {
    @Binding var showsShare: Bool
    @Binding var showsCardShare: Bool
    @Binding var showsReader: Bool
    let shared: [URL]
    let cardShared: [URL]
    let reader: ReaderView?

    func body(content: Content) -> some View {
        content
            .sharePicker(isPresented: $showsShare, items: shared)
            .sharePicker(isPresented: $showsCardShare, items: cardShared)
            .readerPresentation(isPresented: $showsReader) {
                if let reader { reader }
            }
    }
}

/// A fact the item states about itself, with where it came from underneath.
private struct FactRow: View {
    let fact: ItemFact
    /// Where the fact leads: a photo's place in Maps, a paper's DOI.
    var link: URL?
    /// A long list of authors shows its first few until asked for all.
    @State private var showsAllAuthors = false

    /// Authors shown before "Show All".
    static let shortAuthorList = 3

    var body: some View {
        // Side by side while the value fits on one line (a date, a price); else the label
        // over the value, both from the leading edge, as Contacts lays out a long address.
        let row = ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                label(stacked: false)
                Spacer(minLength: 12)
                Text(shownValue)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(link == nil ? Color.primary : Color.accentColor)
                    .textSelection(.enabled)
            }
            VStack(alignment: .leading, spacing: 3) {
                label(stacked: true)
                Text(shownValue)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(link == nil ? Color.primary : Color.accentColor)
                    .textSelection(.enabled)
                if hiddenAuthors > 0 {
                    Button {
                        withAnimation { showsAllAuthors = true }
                    } label: {
                        Text("Show All \(authors.count) Authors")
                            .font(.subheadline)
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        if let link {
            Link(destination: link) { row }
                .help(fact.label == .doi ? Text("Open the paper's DOI page") : Text("Show in Maps"))
        } else {
            row
        }
    }

    private func label(stacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Self.title(for: fact.label))
                .font(stacked ? .subheadline : .body)
                .foregroundStyle(.secondary)
            // Where a fact came from, only where Laterwise read or worked it out (a receipt's
            // text, Apple Intelligence) or you corrected it: what a page, a file or a pass
            // states of itself needs no note.
            if Self.notesSource(fact.source) {
                Text(Self.source(for: fact.source))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private var authors: [String] {
        guard fact.label == .author, case .text(let text) = fact.value else { return [] }
        return text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private var hiddenAuthors: Int {
        showsAllAuthors || authors.count <= Self.shortAuthorList + 1 ? 0 : authors.count - Self.shortAuthorList
    }

    private var shownValue: String {
        guard hiddenAuthors > 0 else { return value }
        return authors.prefix(Self.shortAuthorList).joined(separator: ", ") + ", …"
    }

    static func notesSource(_ source: ItemFact.Source) -> Bool {
        switch source {
        case .page, .documentInfo, .photoMetadata, .walletPass, .calendarFile: false
        case .receiptText, .photoLocation, .barcode, .textRules, .model, .shownOnPage, .user, .capture: true
        }
    }

    private var value: String {
        switch fact.value {
        case .text(let text): text
        case .date(let date, let hasTime): date.formatted(date: .abbreviated, time: hasTime ? .shortened : .omitted)
        }
    }

    static func title(for label: ItemFact.Label) -> LocalizedStringKey {
        switch label {
        case .merchant: "Merchant"
        case .total: "Total"
        case .purchased: "Date on Receipt"
        case .taken: "Taken"
        case .location: "Location"
        case .author: "Author"
        case .publisher: "Publisher"
        case .published: "Published"
        case .publishedIn: "Published In"
        case .doi: "DOI"
        case .created: "Created"
        case .price: "Price"
        case .brand: "Brand"
        case .availability: "Availability"
        case .starts: "Starts"
        case .ends: "Ends"
        case .venue: "Venue"
        case .address: "Address"
        case .phone: "Phone"
        case .cookTime: "Total Time"
        case .servings: "Servings"
        case .saved: "Saved"
        case .priceWhenSaved: "Price When Saved"
        case .lowestPrice: "Lowest Price"
        case .deal: "Deal Price"
        case .fullPrice: "Full Price"
        case .priceChecked: "Price Checked"
        case .variant: "Variant"
        case .store: "Store"
        case .doors: "Doors Open"
        case .seat: "Seat"
        case .bookingCode: "Booking Code"
        }
    }

    static func source(for source: ItemFact.Source) -> LocalizedStringKey {
        switch source {
        case .receiptText: "Read from the receipt"
        case .photoMetadata: "From the photo's camera data"
        case .photoLocation: "From the photo's location, named by Apple Maps"
        case .documentInfo: "From the document's properties"
        case .page: "From the page's own data"
        case .walletPass: "From the Wallet pass"
        case .calendarFile: "From the calendar file"
        case .barcode: "From the boarding pass barcode"
        case .textRules: "Read from the text"
        case .model: "Found by Apple Intelligence"
        case .shownOnPage: "As the shop's page showed it"
        case .user: "Corrected by you"
        case .capture(let surface): surface.savedFrom
        }
    }
}

/// One leg of a trip: where from and to, when, and the details that get you aboard.
private struct TripLegSection: View {
    let leg: TripLeg
    let mode: TripFields.Mode
    let index: Int
    let count: Int
    let origin: FieldOrigin?

    var body: some View {
        Section {
            row("From", leg.fromLabel)
            row("To", leg.toLabel)
            if let departure = leg.departure {
                row("Departs", departure.formatted(date: .abbreviated, time: leg.departureHasTime ? .shortened : .omitted))
            }
            if let arrival = leg.arrival {
                row("Arrives", arrival.formatted(date: .abbreviated, time: FactMerge.hasTimeOfDay(arrival) ? .shortened : .omitted))
            }
            row("Terminal", leg.terminal)
            row("Gate", leg.gate)
            row("Platform", leg.platform)
            row("Seat", leg.seat)
        } header: {
            Text(title)
        } footer: {
            Text(FactRow.source(for: ItemRecord.source(origin)))
        }
    }

    private var title: String {
        let number = ItemRecord.legNumber(leg) ?? ""
        let kind: String = switch mode {
        case .flight: String(localized: "Flight")
        case .train: String(localized: "Train")
        case .bus: String(localized: "Bus")
        case .boat: String(localized: "Boat")
        case .other: String(localized: "Trip")
        }
        let part = count > 1 ? String(localized: "Leg \(index + 1) of \(count)") : nil
        return [kind, number.isEmpty ? nil : number, part].compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder
    private func row(_ label: LocalizedStringKey, _ value: String?) -> some View {
        if let value, !value.isEmpty {
            LabeledContent(label) {
                Text(value)
                    .multilineTextAlignment(.trailing)
                    .textSelection(.enabled)
            }
        }
    }
}

/// A date or place found in the text, with the words it came from.
private struct InferredFactRow: View {
    let title: Text
    let value: String
    let systemImage: String
    let evidence: String?
    let source: FactSource

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    title
                    Spacer(minLength: 8)
                    Text(value)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
                Group {
                    if let evidence, !evidence.isEmpty {
                        Text("“\(evidence)” · \(Text(Self.method(for: source)))")
                            .lineLimit(3)
                    } else {
                        Text(Self.method(for: source))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            }
        } icon: {
            Image(systemName: systemImage)
        }
    }

    static func method(for source: FactSource) -> LocalizedStringKey {
        switch source {
        case .structured: "From the item's own data"
        case .model: "Found by Apple Intelligence"
        case .detector: "Found in the text"
        }
    }
}

extension ItemDate.Role {
    var title: LocalizedStringKey {
        switch self {
        case .eventStart: "Starts"
        case .eventEnd: "Ends"
        case .deadline: "Deadline"
        case .expiry: "Expires"
        case .reservation: "Reservation"
        case .mentioned: "Date"
        case .departure: "Departs"
        }
    }
}

extension CaptureSurface {
    /// How something was saved, for its Details.
    var savedFrom: LocalizedStringKey {
        switch self {
        case .shareSheet: "From the Share menu"
        case .safariExtension: "From Safari"
        case .services: "From the Services menu"
        case .quickCapture: "With Quick Capture"
        case .appIntent: "With Shortcuts"
        case .inApp: "In Laterwise"
        case .screenshotImport: "From your screenshots"
        }
    }
}

extension ItemPlace {
    /// Opens the place in Apple Maps: at its coordinates when known, else by name.
    var mapsURL: URL? {
        var components = URLComponents(string: "https://maps.apple.com/")
        var query = [URLQueryItem(name: "q", value: [name, address].compactMap { $0 }.joined(separator: ", "))]
        if let latitude, let longitude {
            query.append(URLQueryItem(name: "ll", value: "\(latitude),\(longitude)"))
        }
        components?.queryItems = query
        return components?.url
    }
}

extension ItemRecord {
    /// Saved with a highlight on a web page: its highlights are its own records, which
    /// may since have been deleted, so they're what's shown and opened.
    var hasWebHighlight: Bool {
        if case .web = anchor { return true }
        return false
    }

    /// The text-fragment or message link that returns to the exact place (PRD F5).
    var anchorURL: URL? {
        switch anchor {
        // Built again from the quote, so a highlight saved before the way it's found
        // improved (Chinese and Japanese) opens at its place too.
        case .web(let url, let quote): TextFragment.url(for: url, quote: quote) ?? url
        case .mail(let url): url
        default: nil
        }
    }

    /// Where the photo was taken, in Apple Maps.
    var photoMapsURL: URL? {
        guard let photo = typedFields?.photo, let latitude = photo.latitude, let longitude = photo.longitude else { return nil }
        return ItemPlace(
            name: photo.placeName ?? "", latitude: latitude, longitude: longitude, source: .structured
        ).mapsURL
    }
}

extension ItemDetailView {
    /// What Refresh Copy did (§5.13, O5).
    static func refreshTitle(_ outcome: ReadingCopyOutcome) -> Text {
        switch outcome {
        case .made: Text("Offline Copy Made")
        case .updated: Text("Copy Updated")
        case .unchanged: Text("Copy Up to Date")
        case .kept: Text("Copy Kept")
        case .none: Text("No Offline Copy")
        case .failed: Text("Couldn't Refresh the Copy")
        }
    }

    static func refreshMessage(_ outcome: ReadingCopyOutcome) -> Text {
        switch outcome {
        case .made: Text("You can read this article with no connection.")
        case .updated: Text("The article changed since its copy was made. Your highlights were found again where they could be.")
        case .unchanged: Text("The article hasn't changed since its copy was made.")
        case .kept: Text("The page didn't give the article just now, so the copy you have stays.")
        case .none: Text("This page isn't an article to keep a copy of.")
        case .failed: Text("Check your connection, then try again.")
        }
    }
}

/// Items whose short copies were made again quietly in this run of the app: once each.
@MainActor
private final class QuietRemakes {
    static let shared = QuietRemakes()
    private var started: Set<String> = []

    /// Whether the item's copy may be made again now; noted if so.
    func start(_ itemID: String) -> Bool {
        started.insert(itemID).inserted
    }
}

/// A paper's keywords as chips; each opens Search for it. Buttons, not links: a list row
/// holding several links opens only one of them, whichever is tapped.
private struct KeywordChips: View {
    let keywords: [String]
    let search: (String) -> Void

    var body: some View {
        FlowLayout(spacing: 8, lineSpacing: 8) {
            ForEach(keywords, id: \.self) { keyword in
                Button {
                    search(keyword)
                } label: {
                    Text(keyword)
                        .font(.callout)
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.secondary.opacity(0.12), in: Capsule())
                        .foregroundStyle(Color.primary)
                        .contentShape(Capsule())
                }
                .buttonStyle(.borderless)
                .accessibilityHint(Text("Search for \(keyword)"))
            }
        }
        .padding(.vertical, 4)
    }
}
