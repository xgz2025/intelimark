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
import UniformTypeIdentifiers
import Model
import Capture
import DesignSystem

/// State for the share sheet. Owned by the extension's view controller.
@MainActor
@Observable
public final class CaptureDraft {
    public var content: SharedContent?
    public var intent: Intent?
    public var note = ""
    public var isLoading = true
    /// Why the last attempt to save failed; Save stays available to try again.
    public var error: String?
    /// Shown above the details, e.g. a screenshot about to be saved.
    public var thumbnail: Image?
    /// "Remind me to read it" at this time (`ReadReminder`), for a save to read.
    public var remindAt: Date?
    /// Free's one reminder isn't taken yet (or Pro), as the app last counted.
    public var canAddReminder = ReadReminder.canAddAnother()
    public var showsReminderLimit = false
    /// Words shared with no page, before Laterwise's Safari extension has ever run here.
    public var suggestsSafariExtension = false
    /// Safari shared a PDF as nothing: the link is the PDF last open in Safari, as the
    /// Safari extension noted it, which may not be the one on screen.
    public var usesRecentDocument = false

    public init() {}

    /// The reminder to save with it: only for something saved to read.
    public var reminderToSave: Date? {
        intent == .read ? remindAt.flatMap { $0 > Date() ? $0 : nil } : nil
    }

    public var trimmedNote: String? {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// The capture UI shared by the iOS and macOS share extensions (PRD C1, C3) and
/// the Mac quick capture panel (C5). Buttons live in the view rather than a toolbar
/// so the layout is identical in an iOS share sheet and a macOS popover or panel.
/// `accessory` appears above the preview (the quick capture panel's source picker).
public struct CaptureSheet<Accessory: View>: View {
    @Bindable private var draft: CaptureDraft
    /// When this link was saved before, if it was: saving it again brings that one back.
    @State private var savedAt: Date?
    /// How many highlights its page has already, for a highlight: it joins them.
    @State private var highlightCount = 0
    private let onSave: () -> Void
    private let onCancel: () -> Void
    private let accessory: Accessory

    public init(
        draft: CaptureDraft,
        onSave: @escaping () -> Void,
        onCancel: @escaping () -> Void,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.draft = draft
        self.onSave = onSave
        self.onCancel = onCancel
        self.accessory = accessory()
    }

    /// The link filled in for a PDF Safari shared as nothing.
    private static var recentDocumentNote: LocalizedStringKey {
        "Safari shared this PDF without its link: this is the PDF last open in Safari. If it isn't the one on screen, save it with Laterwise in Safari's Extensions menu."
    }

    /// Nothing came: Safari shares a PDF so, unless its Laterwise extension noted it.
    private static var nothingSharedNote: LocalizedStringKey {
        "Nothing was shared. For a PDF open in Safari, save it with Laterwise in Safari's Extensions menu."
    }

    /// How to turn on Laterwise's Safari extension, where it's done on this device.
    private static var safariExtensionNote: LocalizedStringKey {
        #if os(macOS)
        "From Safari? To save the page with the words and open it at their place, turn on Laterwise in Safari › Settings › Extensions, and allow it on every website."
        #else
        "From Safari? To save the page with the words and open it at their place, turn on Laterwise in Settings › Apps › Safari › Extensions, and allow it on every website."
        #endif
    }

    public var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            Form {
                if Accessory.self != EmptyView.self {
                    Section { accessory }
                }
                if let error = draft.error {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .labelStyle(.note)
                            .foregroundStyle(.red)
                    }
                }
                Section {
                    preview
                    if draft.content?.selection != nil {
                        highlightNote
                    } else if let savedAt {
                        Label {
                            Text("Already in Laterwise, saved \(savedAt.formatted(date: .abbreviated, time: .omitted)). Saving it again brings it back to Later.")
                        } icon: {
                            Image(systemName: "checkmark.seal")
                        }
                        .labelStyle(.note)
                        .font(.callout)
                        .foregroundStyle(.tint)
                    }
                }
                .task(id: draft.content?.url) {
                    let link = draft.content?.url ?? draft.content?.page?.canonicalURL
                    savedAt = SavedLinks.savedAt(link)
                    highlightCount = max(SavedHighlights.count(for: draft.content?.url), SavedHighlights.count(for: draft.content?.page?.canonicalURL))
                }
                if draft.usesRecentDocument || (!draft.isLoading && draft.content?.isEmpty == true) {
                    Section {
                        Label(
                            draft.usesRecentDocument ? Self.recentDocumentNote : Self.nothingSharedNote,
                            systemImage: "doc.richtext"
                        )
                        .labelStyle(.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
                if draft.suggestsSafariExtension {
                    Section {
                        Label(Self.safariExtensionNote, systemImage: "safari")
                        .labelStyle(.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
                Section("Why are you saving this?") {
                    IntentPicker(selection: $draft.intent)
                }
                // Saved to read: when to come back to it.
                if draft.intent == .read {
                    Section {
                        ReadReminderPicker(date: $draft.remindAt, isAllowed: draft.canAddReminder) {
                            draft.showsReminderLimit = true
                        }
                        if draft.showsReminderLimit {
                            Label(
                                "Free includes one reading reminder at a time. Open Laterwise to get more with Pro.",
                                systemImage: "sparkles"
                            )
                            .labelStyle(.note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    } header: {
                        Text("Remind Me to Read")
                    }
                }
                Section("Note") {
                    noteField
                }
            }
            .formStyle(.grouped)
        }
    }

    /// Where a highlight goes (Docs/highlights.md): with its page's others, or on its own
    /// when the page has as many as Free keeps together.
    @ViewBuilder
    private var highlightNote: some View {
        if highlightCount >= SavedHighlights.freeLimitPerPage, !SavedHighlights.keepsAll() {
            Label(
                "This page has \(highlightCount) highlights in Laterwise, as many as Free keeps together: this one is saved on its own. Pro keeps them all in one item.",
                systemImage: "sparkles"
            )
            .labelStyle(.note)
            .font(.callout)
            .foregroundStyle(.secondary)
        } else if highlightCount > 0 {
            Label("Adds to this page's \(highlightCount) highlights in Laterwise.", systemImage: "highlighter")
                .labelStyle(.note)
                .font(.callout)
                .foregroundStyle(.tint)
        } else if savedAt != nil {
            Label("This page is in Laterwise: the highlight is added to it.", systemImage: "highlighter")
                .labelStyle(.note)
                .font(.callout)
                .foregroundStyle(.tint)
        }
    }

    private var canSave: Bool {
        !draft.isLoading && !(draft.content?.isEmpty ?? true)
    }

    /// On the Mac, Return saves from anywhere in the sheet, the note included (a
    /// multi-line field would take it for a new line); Option-Return still adds one.
    @ViewBuilder
    private var noteField: some View {
        #if os(macOS)
        TextField("Optional", text: $draft.note, axis: .vertical)
            .lineLimit(1...4)
            .onKeyPress(.return, phases: .down) { press in
                guard !press.modifiers.contains(.option) else { return .ignored }
                if canSave { onSave() }
                return .handled
            }
        #else
        TextField("Optional", text: $draft.note, axis: .vertical)
            .lineLimit(1...4)
        #endif
    }

    private var header: some View {
        HStack {
            Button("Cancel", role: .cancel, action: onCancel)
            Spacer()
            Text("Save to Laterwise").font(.headline)
            Spacer()
            Button("Save", action: onSave)
                .bold()
                .disabled(!canSave)
                .keyboardShortcut(.defaultAction)
        }
        .padding()
    }

    @ViewBuilder
    private var preview: some View {
        if draft.isLoading {
            ProgressView().frame(maxWidth: .infinity)
        } else if let content = draft.content, !content.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                if let thumbnail = draft.thumbnail {
                    thumbnail
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 160)
                        .clipShape(.rect(cornerRadius: 6))
                        .accessibilityHidden(true)
                }
                Text(content.title ?? content.url?.host() ?? Self.placeholderTitle(for: content))
                    .font(.headline)
                    .lineLimit(2)
                if let quote = content.selection?.exact ?? content.text {
                    Text(quote).font(.callout).foregroundStyle(.secondary).lineLimit(4)
                }
                if let url = content.url {
                    Text(url.absoluteString).font(.caption).foregroundStyle(.tertiary).lineLimit(1)
                }
                if !content.files.isEmpty {
                    Label("\(content.files.count) file(s)", systemImage: "paperclip").font(.caption)
                }
            }
        } else {
            Text("Nothing here can be saved yet.").foregroundStyle(.secondary)
        }
    }
}

extension CaptureSheet {
    /// What to show for content without a title: what kind of file it is.
    static func placeholderTitle(for content: SharedContent) -> String {
        guard let file = content.files.first else { return String(localized: "Untitled") }
        let type = UTType(file.contentType)
        if type?.conforms(to: .image) == true { return String(localized: "Photo") }
        if type?.conforms(to: .pdf) == true { return String(localized: "PDF Document") }
        return String(localized: "File")
    }
}

extension CaptureSheet where Accessory == EmptyView {
    public init(draft: CaptureDraft, onSave: @escaping () -> Void, onCancel: @escaping () -> Void) {
        self.init(draft: draft, onSave: onSave, onCancel: onCancel, accessory: { EmptyView() })
    }
}
