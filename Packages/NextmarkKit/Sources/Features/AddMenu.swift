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
import PhotosUI
import UniformTypeIdentifiers
import Model
import Capture
import DesignSystem
import Store
#if os(iOS)
import UIKit
#endif

/// Saving from inside the app (PRD C8): a note or a link, photos, or files. Each
/// becomes a capture like one from the Share menu, so it's processed the same way.
struct AddMenu: View {
    let services: LibraryServices
    @State private var showsNote = false
    @State private var showsPhotos = false
    @State private var importsFiles = false
    @State private var photoItems: [PhotosPickerItem] = []
    #if os(iOS)
    @State private var scansBook = false
    @State private var scanned: [UIImage] = []
    @State private var bookPages: ScannedPages?
    @State private var photographsTag = false
    @State private var photographed: UIImage?
    @State private var priceTag: PhotographedTag?
    #endif

    var body: some View {
        Menu {
            Button("New Note or Link…", systemImage: "square.and.pencil") { showsNote = true }
            #if os(iOS)
            if DocumentScanner.isSupported {
                Button("Scan Book Pages…", systemImage: "book.pages") { scansBook = true }
            }
            if PriceTagCamera.isAvailable {
                Button("Scan Price Tag…", systemImage: "tag") { photographsTag = true }
            }
            #endif
            Button("Photos…", systemImage: "photo.on.rectangle") { showsPhotos = true }
            Button("Files…", systemImage: "doc") { importsFiles = true }
        } label: {
            Label("Add", systemImage: "plus")
        }
        .help(Text("Add a note, a link, photos or files"))
        #if os(iOS)
        // The scanner, then (once it's gone: one cover can't give way to a sheet at once)
        // the book and why.
        .fullScreenCover(isPresented: $scansBook, onDismiss: {
            if !scanned.isEmpty { bookPages = ScannedPages(pages: scanned) }
            scanned = []
        }) {
            DocumentScanner { pages in
                scanned = pages
                scansBook = false
            }
            .ignoresSafeArea()
        }
        .sheet(item: $bookPages) { scan in
            BookPageSheet(pages: scan.pages, services: services)
        }
        // The same for a shelf's price tag: the camera, then what it reads, to check.
        .fullScreenCover(isPresented: $photographsTag, onDismiss: {
            if let photographed { priceTag = PhotographedTag(photo: photographed) }
            photographed = nil
        }) {
            PriceTagCamera { photo in
                photographed = photo
                photographsTag = false
            }
            .ignoresSafeArea()
        }
        .sheet(item: $priceTag) { tag in
            PriceTagSheet(photo: tag.photo, services: services)
        }
        #endif
        .sheet(isPresented: $showsNote) {
            NewNoteSheet(services: services)
        }
        .photosPicker(isPresented: $showsPhotos, selection: $photoItems, maxSelectionCount: 20, matching: .images)
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            photoItems = []
            let (store, refresh) = (services.captureStore, services.refresh)
            performEdit {
                // Each photo on its own: one that can't be read doesn't stop the rest.
                var failure: (any Error)?
                for item in items {
                    do { try await Self.savePhoto(item, store: store) } catch { failure = failure ?? error }
                }
                await refresh()
                if let failure { throw failure }
            }
        }
        .fileImporter(isPresented: $importsFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result, !urls.isEmpty else { return }
            let (store, refresh) = (services.captureStore, services.refresh)
            performEdit {
                try await Self.saveFiles(urls, store: store)
                await refresh()
            }
        }
    }

    /// One item per photo, as if each had been shared. Off the main actor: a full-size
    /// photo takes a moment to write.
    nonisolated static func savePhoto(_ item: PhotosPickerItem, store: EnvelopeStore) async throws {
        guard let data = try await item.loadTransferable(type: Data.self) else { return }
        let type = item.supportedContentTypes.first { $0.conforms(to: .image) } ?? .jpeg
        let id = ULID()
        let file = try store.addPayload(
            data, fileName: "0-photo.\(type.preferredFilenameExtension ?? "jpg")", contentType: type, for: id
        )
        try CaptureWriter.commit(SharedContent(files: [file]), id: id, surface: .inApp, store: store)
    }

    /// One item per file. Copied off the main actor: a large file takes a while.
    static func saveFiles(_ urls: [URL], store: EnvelopeStore) async throws {
        try await Task.detached(priority: .userInitiated) {
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let id = ULID()
                var content = SharedContent()
                content.files = [try store.addPayloadFile(copying: url, for: id, index: 0)]
                content.useFileNameAsTitle()
                try CaptureWriter.commit(content, id: id, surface: .inApp, store: store)
            }
        }.value
    }
}

/// A note or a link typed or pasted in the app.
struct NewNoteSheet: View {
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var intent: Intent?
    @State private var remindAt: Date?
    @State private var canAddReminder = true
    @State private var showsPaywall = false
    @State private var error: String?
    @FocusState private var isFocused: Bool
    @Environment(ProAccess.self) private var pro: ProAccess?

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("A link, an idea, anything to come back to", text: $text, axis: .vertical)
                        .lineLimit(3...12)
                        .focused($isFocused)
                } footer: {
                    Text("A link is saved as its page. Anything else is kept as a note.")
                }
                Section("Why are you saving this?") {
                    IntentPicker(selection: $intent)
                }
                // Saved to read: when to come back to it (Free: one reminder at a time).
                if intent == .read {
                    Section("Remind Me to Read") {
                        ReadReminderPicker(date: $remindAt, isAllowed: canAddReminder) { showsPaywall = true }
                    }
                }
                if let error {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("New Note or Link")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(trimmed.isEmpty)
                        .keyboardShortcut(.return, modifiers: .command)
                }
            }
            .onAppear { isFocused = true }
            .task {
                canAddReminder = await services.canAddReminder(isPro: pro?.isPro == true)
            }
            .sheet(isPresented: $showsPaywall) {
                ProPaywallView(feature: .moments)
            }
        }
        #if os(macOS)
        .frame(minWidth: 440, minHeight: 340)
        #endif
    }

    private func save() {
        var content = SharedContent()
        content.appendText(trimmed)
        content.promoteLinkText()
        do {
            let reminder = intent == .read ? remindAt.flatMap { $0 > Date() ? $0 : nil } : nil
            try CaptureWriter.commit(content, surface: .inApp, intent: intent, remindAt: reminder, store: services.captureStore)
        } catch {
            self.error = String(localized: "Couldn't save: \(error.localizedDescription)")
            return
        }
        let refresh = services.refresh
        let asksToNotify = remindAt != nil && intent == .read
        Task {
            if asksToNotify { await NotificationAccess.request() }
            await refresh()
        }
        dismiss()
    }
}

#if os(iOS)
/// Pages just scanned, for the sheet that saves them.
struct ScannedPages: Identifiable {
    let id = UUID()
    let pages: [UIImage]
}
#endif
