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
import Photos
#if os(iOS)
import UIKit
#endif
import Model
import Library
import Integrations
import DesignSystem

/// Screenshot Rescue (PRD C9): screenshots sorted into receipts, tickets, recipes,
/// quotes… as they are understood, with one step to clear them out of Photos.
struct ScreenshotRescueView: View {
    let services: LibraryServices
    let controller: RescueController
    @State private var items: [ItemRecord] = []
    @State private var confirmsCleanUp = false
    @State private var cleanUpError: String?
    /// The screenshot opened from the grid. Tapping a list row taps every link in it,
    /// so the grid's thumbnails are buttons that open one screenshot here.
    @State private var opened: ItemLink?

    /// The kinds screenshots tend to be, in the order people look for them.
    static let order: [SemanticKind] = [
        .receipt, .ticket, .event, .recipe, .quote, .product, .place, .article, .document, .video, .person, .other,
    ]

    var body: some View {
        List {
            status
            ForEach(Self.order, id: \.self) { kind in
                let members = items.filter { $0.semanticKind == kind }
                if !members.isEmpty {
                    Section {
                        ScreenshotSection(title: Text(kind.pluralTitle), items: members, services: services) { opened = $0 }
                    } header: {
                        Label { Text(kind.pluralTitle) } icon: { Image(systemName: kind.symbolName) }
                            .badge(members.count)
                    }
                }
            }
            let unsorted = items.filter { $0.semanticKind == nil }
            if !unsorted.isEmpty {
                Section {
                    ScreenshotSection(title: Text("Still Sorting"), items: unsorted, services: services) { opened = $0 }
                } header: {
                    Label("Still Sorting", systemImage: "hourglass")
                        .badge(unsorted.count)
                }
            }
        }
        .navigationTitle("Screenshots")
        .navigationDestination(item: $opened) { link in
            ItemDetailView(itemID: link.id, services: services)
        }
        .toolbar {
            if controller.inPhotosCount > 0, !controller.isImporting {
                ToolbarItem(placement: .primaryAction) {
                    Button("Clean Up Photos", systemImage: "trash") { confirmsCleanUp = true }
                }
            }
        }
        .confirmationDialog(
            "Delete \(controller.inPhotosCount) screenshots from Photos?",
            isPresented: $confirmsCleanUp,
            titleVisibility: .visible
        ) {
            Button("Delete from Photos", role: .destructive) {
                Task {
                    do {
                        try await controller.cleanUpPhotos()
                    } catch let error as PHPhotosError where error.code == .userCancelled {
                        // The user said no in the system's own prompt: nothing to report.
                    } catch {
                        cleanUpError = error.localizedDescription
                    }
                }
            }
        } message: {
            Text("They stay in Laterwise, searchable by their text. Photos keeps deleted items in Recently Deleted for 30 days.")
        }
        .alert("Couldn't Delete from Photos", isPresented: Binding(
            get: { cleanUpError != nil },
            set: { if !$0 { cleanUpError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(cleanUpError ?? "")
        }
        .task {
            await controller.refresh()
            for await snapshot in services.items.screenshots().ignoringErrors() {
                items = snapshot
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        switch controller.access {
        case .notDetermined:
            Section {
                RescuePitch(count: nil)
                Button("Allow Access to Photos") {
                    Task {
                        await controller.requestAccess()
                        controller.start()
                    }
                }
            }
        case .denied:
            Section {
                Label("Laterwise can't see your photos. Allow access in Settings › Privacy › Photos.", systemImage: "lock")
                    .foregroundStyle(.secondary)
                #if os(iOS)
                if let settings = URL(string: UIApplication.openSettingsURLString) {
                    Link("Open Settings", destination: settings)
                }
                #endif
            }
        case .granted:
            switch controller.phase {
            case .importing(let progress):
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        if progress.total == 0 {
                            Text("Looking for screenshots…")
                        } else {
                            Text("Importing \(progress.done) of \(progress.total)")
                        }
                        ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1)))
                    }
                    .padding(.vertical, 4)
                } footer: {
                    Text("They're sorted as they come in. You can leave the app; the import keeps going.")
                }
            case .failed(let message):
                Section {
                    Label(message, systemImage: "exclamationmark.triangle")
                    Button("Try Again") { controller.start() }
                }
            case .idle, .finished:
                if items.isEmpty {
                    Section {
                        RescuePitch(count: controller.screenshotCount)
                        Button("Sort My Screenshots") { controller.start() }
                            .disabled(controller.screenshotCount == 0)
                    }
                } else if controller.pendingCount > 0 {
                    // A rescue stopped partway (or new screenshots since): pick up the rest.
                    Section {
                        Button("Continue Importing (\(controller.pendingCount) Left)", systemImage: "arrow.down.circle") {
                            controller.start()
                        }
                    }
                }
            }
        }
    }
}

/// "You have 2,341 screenshots. Let's sort them."
struct RescuePitch: View {
    let count: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let count, count > 0 {
                Text("You have \(count) screenshots. Let's sort them.")
                    .font(.headline)
            } else {
                Text("Let's sort your screenshots.")
                    .font(.headline)
            }
            Text("Laterwise reads the text in each one and sorts out the receipts, tickets, recipes and quotes. Everything stays on your devices.")
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

/// A section's first screenshots, and the rest one tap away. A grid inside a list
/// row is laid out in full, so after a big rescue showing them all here would load
/// thousands of images at once.
private struct ScreenshotSection: View {
    static let previewCount = 24

    let title: Text
    let items: [ItemRecord]
    let services: LibraryServices
    let open: (ItemLink) -> Void

    var body: some View {
        ScreenshotGrid(items: Array(items.prefix(Self.previewCount)), services: services, open: open)
        if items.count > Self.previewCount {
            NavigationLink {
                ScrollView {
                    ScreenshotGrid(items: items, services: services)
                        .padding()
                }
                .navigationTitle(title)
            } label: {
                Text("Show All \(items.count)")
            }
        }
    }
}

private struct ScreenshotGrid: View {
    let items: [ItemRecord]
    let services: LibraryServices
    /// In a list row: opens the screenshot tapped (a link would fire with every other
    /// link in the row). Elsewhere, nil: each thumbnail is its own link.
    var open: ((ItemLink) -> Void)?

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 8)], spacing: 8) {
            ForEach(items) { item in
                cell(item)
                    .accessibilityLabel(Text(item.displayTitle))
                    .contextMenu {
                        Button("Move to Trash", systemImage: "trash", role: .destructive) {
                            let (repository, id) = (services.items, item.id)
                            performEdit { try await repository.setStatus(.trashed, forItem: id) }
                        }
                    }
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func cell(_ item: ItemRecord) -> some View {
        let thumbnail = ItemThumbnail(url: item.thumbnailURL(in: services.itemsDirectory), symbolName: "camera.viewfinder")
            .id(item.updatedAt)
            .frame(height: 140)
            .frame(maxWidth: .infinity)
        if let open {
            Button { open(ItemLink(id: item.id)) } label: { thumbnail }
                .buttonStyle(.borderless)
        } else {
            NavigationLink(value: ItemLink(id: item.id)) { thumbnail }
                .buttonStyle(.plain)
        }
    }
}
