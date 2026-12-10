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
import Model
import Library
import Store
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// An item's highlights (Docs/highlights.md): a card each, in the order they were saved,
/// with its note. A tap opens the page at it, the others marked too (online in the
/// browser, offline in the Reader, from the article's copy). The note editor
/// and the paywall are the item screen's (`highlightSheets`): presented from a list's
/// row, a sheet comes back each time the list redraws it as it closes.
struct HighlightsSection: View {
    let item: ItemRecord
    let highlights: [HighlightRecord]
    let services: LibraryServices
    @Binding var editing: HighlightRecord?
    @Binding var showsPaywall: Bool
    /// Opens the page at a highlight, in the browser or the Reader as the item screen
    /// decides (§5.13); nil opens the page in the browser.
    var open: ((HighlightRecord) -> Void)?
    /// Highlights not where they were in the article's updated copy (O6).
    var placements: [String: HighlightPlacement] = [:]
    @Environment(ProAccess.self) private var pro: ProAccess?
    @Environment(\.openURL) private var openURL
    @State private var showsAll = false

    /// Cards shown before "Show All".
    static let shownAtFirst = 5

    var body: some View {
        Section {
            ForEach(showsAll ? highlights : Array(highlights.prefix(Self.shownAtFirst))) { highlight in
                HStack(alignment: .top, spacing: 8) {
                    if canOpen(highlight) {
                        Button {
                            openPage(at: highlight)
                        } label: {
                            HighlightCard(highlight: highlight, placement: placements[highlight.id]?.state, selectable: false)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .help(Text("Open the page at this highlight"))
                        .accessibilityHint(Text("Opens the page at this highlight"))
                    } else {
                        HighlightCard(highlight: highlight, placement: placements[highlight.id]?.state)
                    }
                    Spacer(minLength: 0)
                    Menu {
                        actions(for: highlight)
                    } label: {
                        Label("More", systemImage: "ellipsis.circle")
                            .labelStyle(.iconOnly)
                    }
                    .menuStyle(.button)
                    .buttonStyle(.borderless)
                    .fixedSize()
                    .help(Text("Open, copy, note or delete this highlight"))
                }
                .contextMenu { actions(for: highlight) }
                #if os(iOS)
                .swipeActions {
                    Button(role: .destructive) {
                        delete(highlight)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
                #endif
            }
            if !showsAll, highlights.count > Self.shownAtFirst {
                Button("Show All \(highlights.count) Highlights") { showsAll = true }
            }
            // All of them as Markdown, with the page's title and link (Pro).
            if highlights.count > 1 {
                Button("Copy All Highlights", systemImage: "doc.on.doc") {
                    if pro?.isPro == true {
                        Self.copy(HighlightRecord.markdown(title: item.card.title, link: item.canonicalURL, highlights: highlights))
                    } else {
                        showsPaywall = true
                    }
                }
            }
        } header: {
            if highlights.count > 1 { Text("Highlights") } else { Text("Highlight") }
        }
    }

    /// A highlight on a web page: it opens there.
    private func canOpen(_ highlight: HighlightRecord) -> Bool {
        highlight.pageHighlight != nil && highlight.pageLink(with: highlights) != nil
    }

    private func openPage(at highlight: HighlightRecord) {
        if let open {
            open(highlight)
        } else if let link = highlight.pageLink(with: highlights) {
            openURL(link)
        }
    }

    @ViewBuilder
    private func actions(for highlight: HighlightRecord) -> some View {
        if canOpen(highlight) {
            Button("Open at Highlight", systemImage: "safari") { openPage(at: highlight) }
        }
        Button("Copy", systemImage: "doc.on.doc") { Self.copy(highlight.shownQuote) }
        Button(highlight.note == nil ? LocalizedStringKey("Add Note…") : "Edit Note…", systemImage: "square.and.pencil") {
            editing = highlight
        }
        Menu {
            ForEach(HighlightColor.allCases, id: \.self) { color in
                Button {
                    if pro?.isPro == true {
                        Task { try? await services.items.setColor(color, forHighlight: highlight.id) }
                    } else {
                        showsPaywall = true
                    }
                } label: {
                    Label {
                        Text(color.title)
                    } icon: {
                        color.menuDot(isChosen: HighlightColor.of(highlight) == color)
                    }
                }
            }
        } label: {
            Label("Color", systemImage: "paintpalette")
        }
        Divider()
        Button("Delete Highlight", systemImage: "trash", role: .destructive) { delete(highlight) }
    }

    private func delete(_ highlight: HighlightRecord) {
        Task { try? await services.items.deleteHighlight(highlight.id) }
    }

    static func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }
}

extension View {
    /// The highlight note editor and the highlights paywall, for `HighlightsSection`.
    /// Attached outside the list.
    func highlightSheets(editing: Binding<HighlightRecord?>, showsPaywall: Binding<Bool>, services: LibraryServices) -> some View {
        sheet(item: editing) { highlight in
            HighlightNoteEditor(highlight: highlight) { note in
                Task { try? await services.items.setNote(note, forHighlight: highlight.id) }
            }
        }
        .sheet(isPresented: showsPaywall) {
            ProPaywallView(feature: .highlights)
        }
    }
}

/// One highlight: a bar in its colour, its words, and the person's note under them.
struct HighlightCard: View {
    let highlight: HighlightRecord
    /// Where it is in the article's updated copy, when not where it was (§5.13, O6).
    var placement: HighlightPlacement.State?
    /// Its words can be selected; not where a tap opens the page at it.
    var selectable = true

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(HighlightColor.of(highlight).tint)
                .frame(width: 3)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(highlight.shownQuote)
                    .italic()
                    .selectable(selectable)
                    .fixedSize(horizontal: false, vertical: true)
                if let note = highlight.note {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .selectable(selectable)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // Kept with its words, whatever the page became.
                if placement == .missing {
                    Label("No longer on the page", systemImage: "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if placement == .moved {
                    Label("Moved on the page", systemImage: "arrow.up.arrow.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// The note on one highlight, typed or changed.
struct HighlightNoteEditor: View {
    let highlight: HighlightRecord
    let save: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft: String
    @FocusState private var isFocused: Bool

    init(highlight: HighlightRecord, save: @escaping (String) -> Void) {
        self.highlight = highlight
        self.save = save
        _draft = State(initialValue: highlight.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(highlight.shownQuote)
                        .italic()
                        .lineLimit(4)
                        .foregroundStyle(.secondary)
                }
                Section("Note") {
                    TextField("Note", text: $draft, prompt: Text("Why it matters"), axis: .vertical)
                        .lineLimit(3...8)
                        .focused($isFocused)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Note on Highlight")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save(draft)
                        dismiss()
                    }
                }
            }
            .onAppear { isFocused = true }
        }
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 300)
        #endif
    }
}

extension HighlightColor {
    static func of(_ highlight: HighlightRecord) -> HighlightColor {
        highlight.color.flatMap(HighlightColor.init(rawValue:)) ?? .yellow
    }

    var tint: Color {
        switch self {
        case .yellow: .yellow
        case .green: .green
        case .blue: .blue
        case .pink: .pink
        case .purple: .purple
        }
    }

    /// A dot in this colour for a menu, with a check in it for the one chosen: a menu draws
    /// its symbols in one plain colour (black dots), so the dot is an image coloured
    /// already.
    func menuDot(isChosen: Bool) -> Image {
        let name = isChosen ? "checkmark.circle.fill" : "circle.fill"
        #if os(iOS)
        let symbol = UIImage(systemName: name)?.withTintColor(UIColor(tint), renderingMode: .alwaysOriginal)
        return symbol.map { Image(uiImage: $0) } ?? Image(systemName: name)
        #elseif os(macOS)
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [NSColor(tint)]))
        else { return Image(systemName: name) }
        symbol.isTemplate = false
        return Image(nsImage: symbol)
        #else
        return Image(systemName: name)
        #endif
    }

    var title: LocalizedStringKey {
        switch self {
        case .yellow: "Yellow"
        case .green: "Green"
        case .blue: "Blue"
        case .pink: "Pink"
        case .purple: "Purple"
        }
    }
}

private extension View {
    /// Text that can be selected, or not.
    @ViewBuilder
    func selectable(_ isSelectable: Bool) -> some View {
        if isSelectable {
            textSelection(.enabled)
        } else {
            textSelection(.disabled)
        }
    }
}
