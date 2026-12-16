//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Capture
import Library
import Model
import Store
import SwiftUI
import WebKit

/// How the Reader shows text: kept for every article.
enum ReaderFont: String, CaseIterable, Identifiable {
    case system, serif, rounded
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .serif: "Serif"
        case .rounded: "Rounded"
        }
    }

    var css: String {
        switch self {
        case .system: "-apple-system, system-ui, sans-serif"
        case .serif: "ui-serif, 'New York', 'Iowan Old Style', Georgia, 'Songti SC', 'Hiragino Mincho ProN', serif"
        case .rounded: "ui-rounded, -apple-system, system-ui, sans-serif"
        }
    }
}

enum ReaderTheme: String, CaseIterable, Identifiable {
    case automatic, light, sepia, dark
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .automatic: "Automatic"
        case .light: "Light"
        case .sepia: "Sepia"
        case .dark: "Dark"
        }
    }

    /// Behind the page while it loads, so it doesn't flash white.
    var background: Color {
        switch self {
        case .automatic:
            #if os(iOS)
            Color(uiColor: .systemBackground)
            #else
            Color(nsColor: .textBackgroundColor)
            #endif
        case .light: .white
        case .sepia: Color(red: 0.957, green: 0.925, blue: 0.847)
        case .dark: Color(red: 0.11, green: 0.11, blue: 0.118)
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .automatic: nil
        case .light, .sepia: .light
        case .dark: .dark
        }
    }
}

enum ReaderWidth: String, CaseIterable, Identifiable {
    case narrow, medium, wide
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .narrow: "Narrow"
        case .medium: "Medium"
        case .wide: "Wide"
        }
    }

    var css: String {
        switch self {
        case .narrow: "30em"
        case .medium: "36em"
        case .wide: "46em"
        }
    }
}

/// Where each article was left, to open it there again: the fraction scrolled.
enum ReaderPlaces {
    static let key = "ReaderPlaces"
    static let limit = 500

    static func place(of itemID: String, in defaults: UserDefaults = .standard) -> Double {
        let places = defaults.dictionary(forKey: key) as? [String: [Double]] ?? [:]
        return places[itemID]?.first ?? 0
    }

    /// Kept with when, so the oldest go first past the limit.
    static func save(_ fraction: Double, of itemID: String, in defaults: UserDefaults = .standard, now: Date = Date()) {
        var places = defaults.dictionary(forKey: key) as? [String: [Double]] ?? [:]
        // Finished, or barely begun: opened at the top next time.
        places[itemID] = fraction > 0.98 || fraction < 0.01 ? nil : [fraction, now.timeIntervalSinceReferenceDate]
        if places.count > limit {
            let oldest = places.sorted { ($0.value.last ?? 0) < ($1.value.last ?? 0) }.prefix(places.count - limit)
            for (id, _) in oldest { places[id] = nil }
        }
        defaults.set(places, forKey: key)
    }
}

/// A saved article's reading copy, read with no connection (Docs/release_1.1.0.md §5.13,
/// O2 and O4): only the copy is shown, every network load blocked, in the person's type,
/// theme and width, opened where they left it or at a highlight. Its highlights are
/// drawn on it, and words selected are saved as highlights, as in Safari.
struct ReaderView: View {
    let item: ItemRecord
    /// The copy's page (`reader/index.html`).
    let document: URL
    let services: LibraryServices
    /// A highlight to open at, instead of the place reached.
    var focusedHighlight: String?

    @Environment(\.dismiss) private var dismiss
    @Environment(ProAccess.self) private var pro: ProAccess?
    @AppStorage("readerFont") private var font = ReaderFont.system
    @AppStorage("readerTheme") private var theme = ReaderTheme.automatic
    @AppStorage("readerWidth") private var width = ReaderWidth.medium
    @AppStorage("readerTextSize") private var textSize = ReaderView.defaultTextSize
    /// The body text's size, following Dynamic Type.
    @ScaledMetric(relativeTo: .body) private var baseSize: CGFloat = ReaderView.baseSize
    @State private var page = ReaderCoordinator()
    @State private var copy: ReadingCopy?
    @State private var progress = 0.0
    @State private var showsAppearance = false
    @State private var highlights: [HighlightRecord] = []
    /// The words selected now, to save as a highlight.
    @State private var selection: TextQuote?
    /// A highlight being saved with a note, the note first.
    @State private var noting: HighlightRecord?
    /// A highlight tapped on the page, for what to do with it.
    @State private var tapped: HighlightRecord?
    @State private var editing: HighlightRecord?
    @State private var showsHighlights = false
    @State private var showsPaywall = false
    @State private var failure: String?
    /// The bars hidden while reading on (iPhone and iPad): only the article on screen.
    @State private var chromeHidden = false
    @Environment(\.openURL) private var openPage
    #if os(iOS)
    // The bars stay for VoiceOver and Switch Control: Done and the toolbar would be out of
    // their reach while hidden.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    #endif

    static let textScales: [Double] = [0.8, 0.9, 1, 1.1, 1.25, 1.4, 1.6, 1.85]
    static let defaultTextSize = 2
    #if os(macOS)
    static let baseSize: CGFloat = 17
    #else
    static let baseSize: CGFloat = 19
    #endif

    private var original: URL? { item.canonicalURL.flatMap { URL(string: $0) } }

    /// The page with the item's highlights marked: Safari marks them from the link itself,
    /// whether or not the Safari extension is on or answers in time to draw them in their
    /// colours (it then draws them, and Safari's own marks give way). Safari scrolls to the
    /// first: the one the copy was opened at, else the first saved. No highlights, the
    /// page as it is.
    private func pageLink(to original: URL) -> URL {
        let ordered = highlights.filter { $0.id == focusedHighlight } + highlights.filter { $0.id != focusedHighlight }
        let quotes = ordered.compactMap(\.textQuote)
        guard !quotes.isEmpty else { return original }
        return TextFragment.url(for: original, quotes: quotes) ?? original
    }
    private var isPro: Bool { pro?.isPro == true }

    private var settings: ReaderSettings {
        let scale = Self.textScales[min(max(textSize, 0), Self.textScales.count - 1)]
        return ReaderSettings(
            theme: theme.rawValue, size: (Double(baseSize) * scale).rounded(), width: width.css, font: font.css
        )
    }

    var body: some View {
        NavigationStack {
            ReaderWebView(
                page: page,
                document: document,
                source: original,
                settings: settings,
                place: focusedHighlight == nil ? ReaderPlaces.place(of: item.id) : 0,
                highlights: drawnHighlights,
                focus: focusedHighlight,
                onProgress: { fraction in
                    progress = fraction
                    ReaderPlaces.save(fraction, of: item.id)
                },
                onSelection: { selection = $0 },
                onTap: { id in tapped = highlights.first { $0.id == id } }
            )
            .background(theme.background)
            .ignoresSafeArea(edges: .bottom)
            .overlay(alignment: .top) {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .tint(.accentColor)
                    .frame(height: 2)
                    .accessibilityLabel(Text("Reading Progress"))
                    .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
            }
            .overlay(alignment: .bottomTrailing) { readingStatus }
            .safeAreaInset(edge: .bottom) {
                if let selection, original != nil {
                    highlightBar(for: selection)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.2), value: selection != nil)
            .navigationTitle(item.card.title)
            .navigationSubtitle(subtitle)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.background, for: .navigationBar)
            .toolbar(chromeHidden ? .hidden : .visible, for: .navigationBar)
            .statusBarHidden(chromeHidden)
            .animation(.easeInOut(duration: 0.25), value: chromeHidden)
            .onAppear {
                page.onScroll = { down in
                    if selection == nil, !voiceOver, !switchControl { chromeHidden = down }
                }
                page.onChrome = { if !voiceOver, !switchControl { chromeHidden.toggle() } }
            }
            .onChange(of: progress) { _, value in
                // The end of the article: the bars back, with the way to the page.
                if value >= 0.995 { chromeHidden = false }
            }
            .onChange(of: selection != nil) { _, selecting in
                if selecting { chromeHidden = false }
            }
            .onChange(of: voiceOver || switchControl) { _, on in
                if on { chromeHidden = false }
            }
            #endif
            .toolbar { toolbar }
            .task(id: item.id) {
                copy = ReadingCopy.load(fromItemDirectory: document.deletingLastPathComponent().deletingLastPathComponent())
                for await value in services.items.observeHighlights(forItem: item.id).ignoringErrors() {
                    highlights = value
                }
            }
            .confirmationDialog(
                Text("Highlight"), isPresented: Binding(get: { tapped != nil }, set: { if !$0 { tapped = nil } }),
                presenting: tapped
            ) { highlight in
                Button(highlight.note == nil ? LocalizedStringKey("Add Note…") : "Edit Note…") { editing = highlight }
                Button("Copy") { HighlightsSection.copy(highlight.shownQuote) }
                Button("Delete Highlight", role: .destructive) {
                    Task { try? await services.items.deleteHighlight(highlight.id) }
                }
            } message: { highlight in
                Text(highlight.shownQuote)
            }
            .sheet(item: $editing) { highlight in
                HighlightNoteEditor(highlight: highlight) { note in
                    Task { try? await services.items.setNote(note, forHighlight: highlight.id) }
                }
            }
            .sheet(item: $noting) { highlight in
                HighlightNoteEditor(highlight: highlight) { note in
                    if let quote = highlight.textQuote { save(quote, color: nil, note: note) }
                }
            }
            .sheet(isPresented: $showsHighlights) {
                ReaderHighlightsList(highlights: highlights, placements: copy?.placements ?? [:]) { highlight in
                    page.reveal(highlight.id)
                }
            }
            .sheet(isPresented: $showsPaywall) {
                ProPaywallView(feature: .highlights)
            }
            .alert(Text("Couldn't Save the Highlight"), isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(failure ?? "")
            }
            // A highlight kept apart at Free's limit says so here, with Pro offered.
            .alreadySavedBanner(open: { _ in dismiss() }, offerPro: { _ in showsPaywall = true })
        }
        .preferredColorScheme(theme.colorScheme)
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 860, maxWidth: .infinity, minHeight: 480, idealHeight: 1000, maxHeight: .infinity)
        #endif
    }

    /// How far the article is read, and the minutes left at an unhurried pace: shown with
    /// the bars, not over words being selected.
    @ViewBuilder private var readingStatus: some View {
        if selection == nil, !chromeHidden {
            HStack(spacing: 4) {
                Text(progress, format: .percent.precision(.fractionLength(0)))
                if let minutes = minutesLeft {
                    Text(verbatim: "·")
                    Text("\(minutes) min left")
                }
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.regularMaterial, in: Capsule())
            .padding(12)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transition(.opacity)
        }
    }

    /// Words read in a minute, unhurried: a paper's formulas and figures take longer.
    static let wordsPerMinute = 220.0

    private var minutesLeft: Int? {
        guard let words = copy?.wordCount, words >= 150, progress < 0.995 else { return nil }
        return max(1, Int(((1 - progress) * Double(words) / Self.wordsPerMinute).rounded(.up)))
    }

    /// The item's highlights as the copy has them: one that moved where it was found, one
    /// no longer on the page not drawn (O6).
    private var drawnHighlights: [PageHighlight] {
        highlights.compactMap { highlight in
            guard var drawn = highlight.pageHighlight else { return nil }
            switch copy?.placements?[highlight.id] {
            case .some(let placement) where placement.state == .missing:
                return nil
            case .some(let placement):
                guard let quote = placement.quote else { return drawn }
                drawn.exact = quote.exact
                drawn.prefix = quote.prefix
                drawn.suffix = quote.suffix
                return drawn
            case .none:
                return drawn
            }
        }
    }

    /// When the copy was made, and from where; once updated, when, and what that did to
    /// its highlights (O6).
    private var subtitle: Text {
        let site = copy?.siteName ?? original?.host() ?? ""
        guard let copy else { return Text(verbatim: site) }
        let when: String
        if let updatedAt = copy.updatedAt {
            let date = updatedAt.formatted(.dateTime.month(.abbreviated).day().year())
            let missing = copy.missingHighlights(among: highlights.map(\.id))
            when = missing > 0
                ? String(localized: "Updated \(date) · Highlights no longer on the page: \(missing)")
                : String(localized: "Updated \(date)")
        } else {
            let date = copy.madeAt.formatted(.dateTime.month(.abbreviated).day().year())
            when = String(localized: "Copy made \(date)")
        }
        return Text(verbatim: site.isEmpty ? when : "\(site) · \(when)")
    }

    /// Under words selected: save them as a highlight, in a colour (Pro: five; Free:
    /// yellow), or with a note.
    private func highlightBar(for quote: TextQuote) -> some View {
        HStack(spacing: 12) {
            if isPro {
                ForEach(HighlightColor.allCases, id: \.self) { color in
                    Button {
                        save(quote, color: color, note: nil)
                    } label: {
                        Circle()
                            .fill(color.tint)
                            .overlay(Circle().strokeBorder(.white.opacity(0.85), lineWidth: 2))
                            .frame(width: 28, height: 28)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(color.title))
                    .accessibilityHint(Text("Saves the words selected as a highlight in this color"))
                    .help(Text(color.title))
                }
            } else {
                Button {
                    save(quote, color: nil, note: nil)
                } label: {
                    Label("Highlight", systemImage: "highlighter")
                }
                .buttonStyle(.borderedProminent)
                .tint(.yellow)
                .foregroundStyle(.black)
            }
            Divider().frame(height: 24)
            Button {
                noting = HighlightRecord(id: ULID().rawValue, itemID: item.id, anchor: nil, quote: quote.exact, createdAt: Date())
                    .with(quote: quote, page: original)
            } label: {
                Label("Add Note…", systemImage: "square.and.pencil")
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .help(Text("Add Note…"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.15), radius: 10, y: 3)
        .padding(.bottom, 12)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Highlight"))
    }

    /// Saves the words as a highlight of the page, as one saved in Safari: the library
    /// adds it to this item (or, past Free's limit, keeps it as an item of its own).
    /// Drawn at once, under the ID it will have.
    private func save(_ quote: TextQuote, color: HighlightColor?, note: String?) {
        guard let url = original else { return }
        let chosen = isPro ? color : nil
        let envelope = CaptureEnvelope(
            id: ULID(), device: DeviceIdentity.current(), surface: .inApp, url: url, title: item.card.title,
            selection: quote, userNote: note.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 },
            highlightColor: chosen?.rawValue
        )
        do {
            try services.captureStore.commit(envelope)
            page.draw(PageHighlight(
                id: envelope.id.rawValue, exact: quote.exact, prefix: quote.prefix, suffix: quote.suffix,
                color: chosen == .yellow ? nil : chosen?.rawValue
            ))
            page.clearSelection()
            selection = nil
        } catch {
            failure = error.localizedDescription
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        #if os(iOS)
        ToolbarItem(placement: .cancellationAction) {
            Button("Done") { dismiss() }
        }
        #endif
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                showsHighlights = true
            } label: {
                Label("Highlights", systemImage: "highlighter")
            }
            .help(Text("Highlights"))
            Button {
                showsAppearance = true
            } label: {
                Label("Appearance", systemImage: "textformat.size")
            }
            .help(Text("Appearance"))
            .popover(isPresented: $showsAppearance) {
                ReaderAppearancePanel(font: $font, theme: $theme, width: $width, textSize: $textSize)
                    .presentationCompactAdaptation(.popover)
            }
            if let original {
                ShareLink(item: original) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
            }
        }
        if let original {
            // Named, not a bare compass: the way to the page, for what the copy can't carry.
            #if os(macOS)
            // A toolbar button of its own on the Mac: a link there has no padding of its own,
            // so its words met the edge of the group it shared with the icons.
            ToolbarSpacer(.fixed, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) {
                Button {
                    openPage(pageLink(to: original))
                } label: {
                    Text("Open Page")
                }
                .help(Text("Open the page in your browser"))
            }
            #else
            ToolbarItem(placement: .primaryAction) {
                Link(destination: pageLink(to: original)) {
                    Text("Open Page")
                }
                .help(Text("Open the page in your browser"))
            }
            #endif
        }
    }
}

private extension HighlightRecord {
    /// A highlight not saved yet, with its words in their place on the page.
    func with(quote: TextQuote, page: URL?) -> HighlightRecord {
        var copy = self
        if let page { copy.anchor = .web(textFragmentURL: page, quote: quote) }
        return copy
    }
}

/// The article's highlights, each opening the copy at itself.
struct ReaderHighlightsList: View {
    let highlights: [HighlightRecord]
    /// Highlights not where they were in the updated copy (O6).
    var placements: [String: HighlightPlacement] = [:]
    let open: (HighlightRecord) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if highlights.isEmpty {
                    ContentUnavailableView {
                        Label("No Highlights", systemImage: "highlighter")
                    } description: {
                        Text("Select words in the article to highlight them.")
                    }
                } else {
                    List(highlights) { highlight in
                        let placement = placements[highlight.id]?.state
                        Button {
                            dismiss()
                            open(highlight)
                        } label: {
                            HighlightCard(highlight: highlight, placement: placement)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        // Not on the page to go to.
                        .disabled(placement == .missing)
                    }
                }
            }
            .navigationTitle("Highlights")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 420)
        #else
        .presentationDetents([.medium, .large])
        #endif
    }
}

/// Type, text size, theme and line width.
///
/// Every choice is a tile of the same width with its name under a preview, so the rows fit in any
/// language and at large text sizes; segmented controls didn't (on the Mac they size to their words).
struct ReaderAppearancePanel: View {
    @Binding var font: ReaderFont
    @Binding var theme: ReaderTheme
    @Binding var width: ReaderWidth
    @Binding var textSize: Int

    private static let panelWidth: CGFloat = 320

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        .frame(width: Self.panelWidth)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            sizeRow
            panelRow("Font") {
                ForEach(ReaderFont.allCases) { option in
                    AppearanceOption(option.title, isSelected: font == option) {
                        font = option
                    } preview: {
                        Text(verbatim: "Aa")
                            .font(.system(size: 22, design: option.design))
                            .foregroundStyle(.primary)
                    }
                }
            }
            panelRow("Theme") {
                ForEach(ReaderTheme.allCases) { option in
                    AppearanceOption(option.title, isSelected: theme == option) {
                        theme = option
                    } preview: {
                        option.swatch
                    }
                }
            }
            panelRow("Line Width") {
                ForEach(ReaderWidth.allCases) { option in
                    AppearanceOption(option.title, isSelected: width == option) {
                        width = option
                    } preview: {
                        option.sample
                    }
                }
            }
        }
        .padding()
    }

    /// Smaller and Larger either side of the size now shown.
    private var sizeRow: some View {
        let last = ReaderView.textScales.count - 1
        let index = min(max(textSize, 0), last)
        return HStack(spacing: 0) {
            sizeButton("textformat.size.smaller", label: "Smaller", enabled: index > 0) {
                textSize = max(0, index - 1)
            }
            Divider().frame(height: 24)
            Text(ReaderView.textScales[index], format: .percent.precision(.fractionLength(0)))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 12)
                .accessibilityHidden(true)
            Divider().frame(height: 24)
            sizeButton("textformat.size.larger", label: "Larger", enabled: index < last) {
                textSize = min(last, index + 1)
            }
        }
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Text Size"))
    }

    private func sizeButton(_ symbol: String, label: LocalizedStringKey, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body)
                .frame(maxWidth: .infinity, minHeight: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
        .disabled(!enabled)
        .accessibilityLabel(Text(label))
    }

    private func panelRow(_ title: LocalizedStringKey, @ViewBuilder options: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            HStack(alignment: .top, spacing: 8) {
                options()
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(title))
        }
    }
}

/// One choice in the Appearance panel: a preview with its name under it, the chosen one outlined.
private struct AppearanceOption<Preview: View>: View {
    let title: LocalizedStringKey
    let isSelected: Bool
    let action: () -> Void
    let preview: Preview

    init(_ title: LocalizedStringKey, isSelected: Bool, action: @escaping () -> Void, @ViewBuilder preview: () -> Preview) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
        self.preview = preview()
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                preview
                    .frame(maxWidth: .infinity, minHeight: 40, maxHeight: 40)
                    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.accentColor, lineWidth: 2)
                            .opacity(isSelected ? 1 : 0)
                    }
                Text(title)
                    .font(.caption)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .allowsTightening(true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private extension ReaderFont {
    var design: Font.Design {
        switch self {
        case .system: .default
        case .serif: .serif
        case .rounded: .rounded
        }
    }
}

private extension ReaderTheme {
    /// A round sample of the page: Automatic is half light, half dark.
    @ViewBuilder var swatch: some View {
        let dark = ReaderTheme.dark.background
        switch self {
        case .automatic:
            Circle()
                .fill(LinearGradient(stops: [.init(color: .white, location: 0.5), .init(color: dark, location: 0.5)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(width: 26, height: 26)
                .overlay { Circle().strokeBorder(.secondary.opacity(0.35), lineWidth: 1) }
        case .light, .sepia, .dark:
            Circle()
                .fill(background)
                .frame(width: 26, height: 26)
                .overlay { Circle().strokeBorder(.secondary.opacity(0.35), lineWidth: 1) }
                .overlay {
                    Text(verbatim: "A")
                        .font(.system(size: 12, weight: .semibold, design: .serif))
                        .foregroundStyle(sampleText)
                }
        }
    }

    private var sampleText: Color {
        switch self {
        case .sepia: Color(red: 0.36, green: 0.27, blue: 0.17)
        case .dark: .white
        case .automatic, .light: .black
        }
    }
}

private extension ReaderWidth {
    /// Three lines of text as wide as this setting reads.
    var sample: some View {
        let lineWidth: CGFloat = switch self {
        case .narrow: 14
        case .medium: 20
        case .wide: 30
        }
        return VStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { _ in
                Capsule().frame(width: lineWidth, height: 2.5)
            }
        }
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }
}

/// What the page's style is given.
struct ReaderSettings: Equatable, Encodable {
    var theme: String
    var size: Double
    var width: String
    var font: String

    var json: String {
        (try? JSONEncoder().encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }
}

// MARK: - The page

/// The copy in a web view that loads nothing from the network: a content rule blocks
/// every load but the copy's own files, and the page's own scripts don't run (it has
/// none: the copy keeps none). Links open in the browser. Owned by the Reader, which
/// asks it to draw, show and clear.
@MainActor
final class ReaderCoordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    static let rulesIdentifier = "LaterwiseReaderOffline"
    /// Blocks every load, then lets the copy's own files through.
    static let rules = """
        [{"trigger":{"url-filter":".*"},"action":{"type":"block"}},\
        {"trigger":{"url-filter":"^file:"},"action":{"type":"ignore-previous-rules"}}]
        """
    static let messageName = "reader"
    /// The highlight script shared with the Safari extension (Extensions/Shared/Highlights.js).
    static let highlightScript: String = Bundle.main.url(forResource: "Highlights", withExtension: "js")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""

    var onProgress: (Double) -> Void = { _ in }
    var onSelection: (TextQuote?) -> Void = { _ in }
    var onTap: (String) -> Void = { _ in }
    /// Scrolled on into the article (true) or back (false): the bars hide or show.
    var onScroll: (Bool) -> Void = { _ in }
    /// The text tapped, not a highlight or a link: the bars shown or hidden.
    var onChrome: () -> Void = {}
    var openURL: OpenURLAction?
    private var settings: ReaderSettings?
    private var highlights: [PageHighlight] = []
    /// The highlight to show once the page and its highlights are drawn.
    private var pendingFocus: String?
    private var isLoaded = false
    private weak var webView: WKWebView?

    func makeWebView(document: URL, source: URL?, settings: ReaderSettings, place: Double, focus: String?) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        let controller = configuration.userContentController
        controller.addUserScript(WKUserScript(
            source: Self.highlightScript + "\n" + Self.script(settings: settings, place: place, source: source),
            injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient
        ))
        controller.add(self, contentWorld: .defaultClient, name: Self.messageName)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        #if os(iOS)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        #else
        webView.underPageBackgroundColor = .clear
        #endif
        self.settings = settings
        self.pendingFocus = focus
        self.webView = webView
        // The rule first, then the page; without it (it can't be made), the copy is shown
        // all the same, as it holds nothing to load.
        let directory = document.deletingLastPathComponent()
        WKContentRuleListStore.default()?.compileContentRuleList(
            forIdentifier: Self.rulesIdentifier, encodedContentRuleList: Self.rules
        ) { [weak webView] list, _ in
            MainActor.assumeIsolated {
                guard let webView else { return }
                if let list { webView.configuration.userContentController.add(list) }
                webView.loadFileURL(document, allowingReadAccessTo: directory)
            }
        }
        return webView
    }

    func apply(_ settings: ReaderSettings) {
        guard settings != self.settings else { return }
        self.settings = settings
        run("window.lwApply && window.lwApply(\(settings.json))")
    }

    /// The item's highlights, drawn as they change; a highlight no longer there is erased.
    func show(_ highlights: [PageHighlight]) {
        guard highlights != self.highlights else { return }
        self.highlights = highlights
        guard isLoaded else { return }
        run("window.lwSetHighlights && window.lwSetHighlights(\(Self.json(highlights)))")
        revealPendingFocus()
    }

    /// One just saved, drawn at once.
    func draw(_ highlight: PageHighlight) {
        run("drawHighlights(\(Self.json([highlight])))")
    }

    func reveal(_ id: String) {
        run("revealHighlight(\(Self.json(id)))")
    }

    func clearSelection() {
        run("window.getSelection() && window.getSelection().removeAllRanges()")
    }

    private func revealPendingFocus() {
        guard let focus = pendingFocus, highlights.contains(where: { $0.id == focus }) else { return }
        pendingFocus = nil
        reveal(focus)
    }

    private func run(_ script: String) {
        webView?.evaluateJavaScript(script, in: nil, in: .defaultClient, completionHandler: nil)
    }

    static func json(_ value: some Encodable) -> String {
        (try? JSONEncoder().encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "null"
    }

    func dismantle(_ webView: WKWebView) {
        webView.configuration.userContentController.removeAllScriptMessageHandlers()
        webView.navigationDelegate = nil
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .cancel }
        if url.isFileURL {
            // The copy itself, or a place in it (a footnote).
            return navigationAction.targetFrame?.isMainFrame == true ? .allow : .cancel
        }
        if navigationAction.navigationType == .linkActivated, let scheme = url.scheme?.lowercased(),
           ["http", "https", "mailto"].contains(scheme) {
            openURL?(url)
        }
        return .cancel
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoaded = true
        run("window.lwSetHighlights && window.lwSetHighlights(\(Self.json(highlights)))")
        revealPendingFocus()
    }

    // MARK: WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.messageName, let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "progress":
            if let fraction = body["value"] as? Double, fraction.isFinite { onProgress(min(1, max(0, fraction))) }
        case "selection":
            if let quote = body["quote"] as? [String: Any], let exact = quote["exact"] as? String, !exact.isEmpty {
                onSelection(TextQuote(exact: exact, prefix: quote["prefix"] as? String, suffix: quote["suffix"] as? String))
            } else {
                onSelection(nil)
            }
        case "tap":
            if let id = body["id"] as? String { onTap(id) }
        case "scroll":
            onScroll(body["down"] as? Bool ?? false)
        case "chrome":
            onChrome()
        case "missing":
            #if DEBUG && canImport(os)
            // A highlight the copy doesn't have its words for: what it is, to see why.
            let ids = Set(body["ids"] as? [String] ?? [])
            for highlight in highlights where ids.contains(highlight.id) {
                DebugTiming.event(
                    "reader highlight not found: \(highlight.exact.prefix(160)) | before: \((highlight.prefix ?? "").suffix(40)) | after: \((highlight.suffix ?? "").prefix(40))"
                )
            }
            #endif
            break
        default:
            break
        }
    }

    // MARK: The page's script and style

    /// Runs in the app's own script world, apart from the page's, after the shared
    /// highlight script: styles the copy, opens it at its place, reports how far it's
    /// read, the words selected and a highlight tapped. Ends the article with the way to
    /// its page, for what a copy can't carry (comments, videos, a missing part).
    static func script(settings: ReaderSettings, place: Double, source: URL?) -> String {
        """
        (function () {
          var settings = \(settings.json);
          var place = \(place.isFinite ? place : 0);
          var source = \(json(source?.absoluteString ?? ""));
          var article = document.querySelector(".lw-article") || document.body;
          if (source && article) {
            var line = document.createElement("p");
            line.className = "lw-missing";
            line.setAttribute("data-laterwise-ui", "");
            line.appendChild(document.createTextNode(\(json(String(localized: "Something missing?"))) + " "));
            var link = document.createElement("a");
            link.href = source;
            link.textContent = \(json(String(localized: "Open the original page.")));
            line.appendChild(link);
            article.appendChild(line);
          }
          // A display formula sits in its own scroller, so at large text sizes it scrolls
          // sideways instead of running over the text or its equation number (WebKit doesn't
          // scroll a <math> element itself). The words around it are unchanged, so highlights
          // still find their places.
          Array.prototype.forEach.call(document.querySelectorAll('math[display="block"]'), function (formula) {
            if (formula.closest("table.lw-equation, .lw-math")) return;
            var outer = formula.parentNode && formula.parentNode.nodeName === "MARK" ? formula.parentNode : formula;
            var box = document.createElement("div");
            box.className = "lw-math";
            outer.parentNode.insertBefore(box, outer);
            box.appendChild(outer);
          });
          // MathML drops the spaces at the ends of a text run ("f(x) for all x" reads
          // "f(x)for allx"); fixed spaces keep them.
          Array.prototype.forEach.call(document.querySelectorAll("mtext"), function (run) {
            var node = run.firstChild;
            if (!node || node.nodeType !== 3 || run.childNodes.length !== 1) return;
            var text = node.nodeValue;
            var kept = text.replace(/^[ \\t\\n]+/, "\\u00a0").replace(/[ \\t\\n]+$/, "\\u00a0");
            if (kept !== text && kept.trim() !== "") node.nodeValue = kept;
          });
          var style = document.createElement("style");
          style.id = "lw-reader";
          style.setAttribute("data-laterwise-ui", "");
          style.textContent = \(json(style));
          (document.head || document.documentElement).appendChild(style);
          function post(message) { window.webkit.messageHandlers.\(messageName).postMessage(message); }
          function room() { return Math.max(1, document.documentElement.scrollHeight - window.innerHeight); }
          function fraction() { return Math.min(1, Math.max(0, window.scrollY / room())); }
          function scrollToFraction(value) { window.scrollTo(0, value * room()); }
          function apply(next) {
            var root = document.documentElement;
            root.setAttribute("data-lw-theme", next.theme);
            root.style.setProperty("--lw-size", next.size + "px");
            root.style.setProperty("--lw-width", next.width);
            root.style.setProperty("--lw-font", next.font);
          }
          // A display formula wider than the column is set smaller to fit, down to 70% of the
          // text; one still wider scrolls sideways, its right edge fading while there's more.
          function formulaScrollers() {
            var list = Array.prototype.slice.call(document.querySelectorAll(".lw-math"));
            Array.prototype.forEach.call(document.querySelectorAll("table.lw-equation td"), function (cell) {
              if (cell.querySelector("math")) list.push(cell);
            });
            return list;
          }
          function showMore(scroller) {
            var more = scroller.scrollLeft + scroller.clientWidth < scroller.scrollWidth - 2;
            scroller.classList.toggle("lw-more", more);
          }
          // All measured in one pass, then only the formulas whose size changes are set, so a
          // paper with hundreds of formulas lays out once or twice, not once per formula. A
          // formula's own width is that of what's inside it (the <math> box is at least the
          // column's width), taken back to full size by the scale it's set at now.
          var fittedWidth = 0;
          function contentWidth(formula) {
            var left = Infinity, right = -Infinity;
            Array.prototype.forEach.call(formula.children, function (child) {
              var box = child.getBoundingClientRect();
              if (box.width === 0) return;
              left = Math.min(left, box.left);
              right = Math.max(right, box.right);
            });
            return right > left ? right - left : formula.scrollWidth;
          }
          function fitFormulas() {
            fittedWidth = window.innerWidth;
            var items = [];
            formulaScrollers().forEach(function (scroller) {
              var formula = scroller.querySelector('math[display="block"]') || scroller.querySelector("math");
              if (formula) items.push({ scroller: scroller, formula: formula });
            });
            items.forEach(function (item) {
              var now = parseFloat(item.formula.style.fontSize) / 100 || 1;
              var room = item.scroller.clientWidth;
              var natural = contentWidth(item.formula) / now;
              item.now = now;
              item.scale = room > 0 && natural > room + 1 ? Math.max(0.7, Math.floor(room / natural * 100) / 100) : 1;
            });
            items.forEach(function (item) {
              if (Math.abs(item.scale - item.now) > 0.005) {
                item.formula.style.fontSize = item.scale === 1 ? "" : Math.round(item.scale * 100) + "%";
              }
              if (!item.scroller.lwWatched) {
                item.scroller.lwWatched = true;
                item.scroller.addEventListener("scroll", function () { showMore(item.scroller); }, { passive: true });
              }
            });
            var more = items.map(function (item) {
              var scroller = item.scroller;
              return scroller.scrollLeft + scroller.clientWidth < scroller.scrollWidth - 2;
            });
            items.forEach(function (item, index) {
              if (item.scroller.classList.contains("lw-more") !== more[index]) item.scroller.classList.toggle("lw-more", more[index]);
            });
          }
          var refit = null;
          // Only a change of width: the bars hiding change the height, not the column.
          window.addEventListener("resize", function () {
            if (window.innerWidth === fittedWidth) return;
            clearTimeout(refit);
            refit = setTimeout(fitFormulas, 150);
          });
          window.lwApply = function (next) {
            var at = fraction();
            apply(next);
            requestAnimationFrame(function () { fitFormulas(); scrollToFraction(at); });
          };
          window.lwSetHighlights = function (list) {
            var keep = {};
            (list || []).forEach(function (highlight) { keep[highlight.id] = highlight.color || ""; });
            eraseHighlights(keep);
            drawHighlights(list || []);
            // Those whose words weren't found in the copy, for a development build's log.
            var missing = (list || []).filter(function (highlight) {
              return highlight && highlight.id &&
                !document.querySelector('mark[data-laterwise-highlight="' + CSS.escape(highlight.id) + '"]');
            }).map(function (highlight) { return highlight.id; });
            if (missing.length) post({ type: "missing", ids: missing });
          };
          var waiting = false;
          function report() {
            waiting = false;
            post({ type: "progress", value: document.documentElement.scrollHeight <= window.innerHeight + 2 ? 1 : fraction() });
          }
          // Reading on hides the bars, scrolling back shows them (iPhone and iPad).
          var lastY = window.scrollY;
          var goingDown = null;
          window.addEventListener("scroll", function () {
            if (!waiting) { waiting = true; setTimeout(report, 250); }
            var y = window.scrollY;
            if (Math.abs(y - lastY) < 24) return;
            var down = y > lastY;
            lastY = y;
            if (down !== goingDown) {
              goingDown = down;
              post({ type: "scroll", down: down && y > 80 });
            }
          }, { passive: true });
          var selected = false;
          var settle = null;
          document.addEventListener("selectionchange", function () {
            clearTimeout(settle);
            settle = setTimeout(function () {
              var quote = selectionQuote(window.getSelection());
              var usable = quote && quote.exact.length >= 2;
              if (usable || selected) post({ type: "selection", quote: usable ? quote : null });
              selected = Boolean(usable);
            }, 200);
          });
          document.addEventListener("click", function (event) {
            var mark = event.target && event.target.closest ? event.target.closest("mark[data-laterwise-highlight]") : null;
            var selection = window.getSelection();
            if (mark && (!selection || selection.isCollapsed)) post({ type: "tap", id: mark.getAttribute("data-laterwise-highlight") });
            else if (!(event.target && event.target.closest && event.target.closest("a")) && (!selection || selection.isCollapsed)) post({ type: "chrome" });
          });
          apply(settings);
          function open() { fitFormulas(); if (place > 0) scrollToFraction(place); report(); }
          // The math face can arrive after the page: formulas are measured again in it.
          if (document.fonts && document.fonts.ready) document.fonts.ready.then(fitFormulas);
          if (document.readyState === "complete") { open(); } else { window.addEventListener("load", open); }
        })();
        """
    }

    /// The person's type, theme and width over the copy's own style; set for long reading
    /// and for papers: formulas in a math face, equations centred with their numbers to the
    /// side, tables, code and figures that scroll or fit rather than overflow, and higher
    /// contrast when the person asks for it (Increase Contrast).
    static let style = """
        :root{--lw-size:19px;--lw-width:36em;--lw-font:-apple-system,system-ui,sans-serif;\
        --lw-bg:#ffffff;--lw-fg:#1d1d1f;--lw-soft:#6e6e73;--lw-link:#0a64d8;--lw-rule:rgba(0,0,0,.12);\
        --lw-tint:rgba(0,0,0,.045);color-scheme:light}
        html[data-lw-theme=sepia]{--lw-bg:#f4ecd8;--lw-fg:#3b2f20;--lw-soft:#7a6a55;--lw-link:#8a4b0f;--lw-rule:rgba(59,47,32,.18);\
        --lw-tint:rgba(59,47,32,.07)}
        html[data-lw-theme=dark]{--lw-bg:#1c1c1e;--lw-fg:#e5e5ea;--lw-soft:#a1a1a6;--lw-link:#5aa5ff;--lw-rule:rgba(255,255,255,.16);\
        --lw-tint:rgba(255,255,255,.07);color-scheme:dark}
        @media (prefers-color-scheme:dark){html[data-lw-theme=automatic]{--lw-bg:#1c1c1e;--lw-fg:#e5e5ea;--lw-soft:#a1a1a6;\
        --lw-link:#5aa5ff;--lw-rule:rgba(255,255,255,.16);--lw-tint:rgba(255,255,255,.07);color-scheme:dark}}
        @media (prefers-contrast:more){:root{--lw-fg:#000;--lw-soft:#3a3a3c;--lw-link:#0040dd;--lw-rule:rgba(0,0,0,.3)}\
        html[data-lw-theme=sepia]{--lw-fg:#24190c;--lw-soft:#4f412e;--lw-link:#6b3500}\
        html[data-lw-theme=dark]{--lw-bg:#000;--lw-fg:#fff;--lw-soft:#d1d1d6;--lw-link:#8cc4ff;--lw-rule:rgba(255,255,255,.35)}}
        @media (prefers-contrast:more) and (prefers-color-scheme:dark){html[data-lw-theme=automatic]{--lw-bg:#000;--lw-fg:#fff;\
        --lw-soft:#d1d1d6;--lw-link:#8cc4ff;--lw-rule:rgba(255,255,255,.35)}}
        html,body{background:var(--lw-bg)!important;color:var(--lw-fg)!important}
        body{font-family:var(--lw-font)!important;font-size:var(--lw-size)!important;line-height:1.62;padding:20px 20px 88px;\
        text-rendering:optimizeLegibility;font-kerning:normal;-webkit-font-smoothing:antialiased}
        .lw-article{max-width:var(--lw-width)!important}
        .lw-title{font-weight:700;letter-spacing:-.015em}
        .lw-site,.lw-byline,figcaption,caption{color:var(--lw-soft)!important;opacity:1}
        .lw-body p{margin:0 0 1.05em}
        .lw-body p,.lw-body li,.lw-body dd{-webkit-hyphens:auto;hyphens:auto}
        .lw-body h2,.lw-body h3,.lw-body h4,.lw-body h5,.lw-body h6{line-height:1.3;margin:1.9em 0 .6em;font-weight:650;letter-spacing:-.01em}
        .lw-body h2{font-size:1.32em}.lw-body h3{font-size:1.16em}.lw-body h4,.lw-body h5,.lw-body h6{font-size:1.03em}
        .lw-body li{margin:.3em 0}
        .lw-body li.lw-plain{list-style:none}
        a{color:var(--lw-link)!important;text-decoration-thickness:.06em;text-underline-offset:.16em;overflow-wrap:anywhere}
        sup,sub{line-height:0;font-size:.72em}
        blockquote{border-left-color:var(--lw-rule)!important}
        hr{border:0;border-top:1px solid var(--lw-rule)}
        math{font-family:"STIX Two Math","Latin Modern Math","Cambria Math",math;font-size:1.08em}
        math[display=block]{display:block;display:block math;text-align:center;margin:1em 0;padding:.25em 0}
        .lw-math{overflow-x:auto;overflow-y:hidden;margin:1em 0;padding:.25em 0;-webkit-overflow-scrolling:touch}
        .lw-math math[display=block]{margin:0;padding:0}
        table.lw-equation{display:block;overflow:hidden;margin:1em 0}
        table.lw-equation tbody{display:block}
        table.lw-equation tr{display:flex;align-items:center;gap:.6em}
        table.lw-equation td{border:0!important;padding:0!important;background:none!important}
        table.lw-equation td:has(math){flex:1 1 auto;min-width:0;text-align:center;overflow-x:auto;overflow-y:hidden;-webkit-overflow-scrolling:touch}
        table.lw-equation td:has(math) math[display=block]{margin:0}
        .lw-math math[display=block],.lw-math>mark,table.lw-equation td:has(math) math[display=block],table.lw-equation td>mark{width:max-content;min-width:100%;box-sizing:border-box}
        .lw-math.lw-more,table.lw-equation td.lw-more{-webkit-mask-image:linear-gradient(to right,#000 calc(100% - 2.5em),transparent);mask-image:linear-gradient(to right,#000 calc(100% - 2.5em),transparent)}
        table.lw-equation td:last-child:not(:has(math)){flex:none;color:var(--lw-soft);font-size:.85em;white-space:nowrap}
        table:not(.lw-equation){margin:1.2em 0;font-variant-numeric:tabular-nums;max-width:100%}
        td,th{border-color:var(--lw-rule)!important;vertical-align:top}
        th{background:var(--lw-tint);font-weight:600;text-align:start}
        caption{caption-side:top;text-align:start;font-size:.85em;padding:0 0 .4em}
        code,kbd,samp,pre{font-family:ui-monospace,"SF Mono",Menlo,monospace}
        pre{background:var(--lw-tint);padding:.8em 1em;border-radius:8px;white-space:pre;overflow-x:auto;tab-size:4;line-height:1.45;font-size:.82em}
        :not(pre)>code{background:var(--lw-tint);padding:.08em .32em;border-radius:4px;font-size:.86em}
        figure{margin:1.6em 0}
        figcaption{text-align:start;font-size:.85em;line-height:1.45;margin-top:.6em}
        img{border-radius:6px}
        html[data-lw-theme=dark] img{background:#fff}
        @media (prefers-color-scheme:dark){html[data-lw-theme=automatic] img{background:#fff}}
        .lw-missing{margin-top:2.5em;padding-top:1em;border-top:1px solid var(--lw-rule);color:var(--lw-soft)!important;\
        font-size:.85em;-webkit-user-select:none;user-select:none}
        ::selection{background:rgba(255,204,0,.45)}
        """
}

#if os(macOS)
struct ReaderWebView: NSViewRepresentable {
    let page: ReaderCoordinator
    let document: URL
    /// The page the copy was made from, offered at the article's end.
    let source: URL?
    let settings: ReaderSettings
    let place: Double
    let highlights: [PageHighlight]
    let focus: String?
    let onProgress: (Double) -> Void
    let onSelection: (TextQuote?) -> Void
    let onTap: (String) -> Void
    @Environment(\.openURL) private var openURL

    func makeCoordinator() -> ReaderCoordinator { page }

    func makeNSView(context: Context) -> WKWebView {
        connect(context.coordinator)
        let webView = context.coordinator.makeWebView(
            document: document, source: source, settings: settings, place: place, focus: focus
        )
        context.coordinator.show(highlights)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        connect(context.coordinator)
        context.coordinator.apply(settings)
        context.coordinator.show(highlights)
    }

    private func connect(_ coordinator: ReaderCoordinator) {
        coordinator.onProgress = onProgress
        coordinator.onSelection = onSelection
        coordinator.onTap = onTap
        coordinator.openURL = openURL
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: ReaderCoordinator) {
        coordinator.dismantle(webView)
    }
}
#else
struct ReaderWebView: UIViewRepresentable {
    let page: ReaderCoordinator
    let document: URL
    /// The page the copy was made from, offered at the article's end.
    let source: URL?
    let settings: ReaderSettings
    let place: Double
    let highlights: [PageHighlight]
    let focus: String?
    let onProgress: (Double) -> Void
    let onSelection: (TextQuote?) -> Void
    let onTap: (String) -> Void
    @Environment(\.openURL) private var openURL

    func makeCoordinator() -> ReaderCoordinator { page }

    func makeUIView(context: Context) -> WKWebView {
        connect(context.coordinator)
        let webView = context.coordinator.makeWebView(
            document: document, source: source, settings: settings, place: place, focus: focus
        )
        context.coordinator.show(highlights)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        connect(context.coordinator)
        context.coordinator.apply(settings)
        context.coordinator.show(highlights)
    }

    private func connect(_ coordinator: ReaderCoordinator) {
        coordinator.onProgress = onProgress
        coordinator.onSelection = onSelection
        coordinator.onTap = onTap
        coordinator.openURL = openURL
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: ReaderCoordinator) {
        coordinator.dismantle(webView)
    }
}
#endif

extension View {
    /// The Reader over everything on iPhone and iPad; on the Mac, in a window of its own,
    /// sized as the person likes and full screen if they want (`ReaderWindow`).
    func readerPresentation(isPresented: Binding<Bool>, reader: ReaderView?) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented) {
            if let reader { reader }
        }
        #else
        modifier(ReaderWindowOpener(
            isPresented: isPresented,
            request: reader.map { ReaderWindowRequest(itemID: $0.item.id, focusedHighlight: $0.focusedHighlight) }
        ))
        #endif
    }

    func readerPresentation(request: Binding<ReaderRequest?>, services: LibraryServices) -> some View {
        #if os(iOS)
        fullScreenCover(item: request) { request in
            ReaderView(item: request.item, document: request.document, services: services)
        }
        #else
        modifier(ReaderWindowOpener(
            isPresented: Binding(get: { request.wrappedValue != nil }, set: { if !$0 { request.wrappedValue = nil } }),
            request: request.wrappedValue.map { ReaderWindowRequest(itemID: $0.item.id, focusedHighlight: nil) }
        ))
        #endif
    }
}

#if os(macOS)
/// Which article a Reader window shows, and a highlight to open it at.
public struct ReaderWindowRequest: Codable, Hashable, Sendable {
    /// The Reader's windows (`WindowGroup(id:for:)` in the app).
    public static let windowID = "reader"

    public var itemID: String
    public var focusedHighlight: String?

    public init(itemID: String, focusedHighlight: String? = nil) {
        self.itemID = itemID
        self.focusedHighlight = focusedHighlight
    }
}

/// Opens the Reader's window when asked to show it. The same request (the same article,
/// at the same highlight or none) brings its open window to the front instead of another;
/// opening an article at a different highlight opens a window scrolled to that one.
private struct ReaderWindowOpener: ViewModifier {
    @Binding var isPresented: Bool
    let request: ReaderWindowRequest?
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.onChange(of: isPresented) { _, shown in
            guard shown else { return }
            isPresented = false
            if let request { openWindow(id: ReaderWindowRequest.windowID, value: request) }
        }
    }
}

/// The Reader in a window of its own on the Mac (§5.21): resized, zoomed or full screen
/// like any window, the article read beside the library rather than in a fixed sheet.
public struct ReaderWindow: View {
    let request: ReaderWindowRequest
    let services: LibraryServices
    @State private var item: ItemRecord?
    @State private var looked = false

    public init(request: ReaderWindowRequest, services: LibraryServices) {
        self.request = request
        self.services = services
    }

    private var document: URL? {
        guard let item, let directory = services.itemsDirectory else { return nil }
        return ReadingCopy.document(inItemDirectory: directory.appending(path: item.id))
    }

    public var body: some View {
        Group {
            if let item, let document {
                ReaderView(item: item, document: document, services: services, focusedHighlight: request.focusedHighlight)
            } else if looked {
                ContentUnavailableView(
                    "No Offline Copy", systemImage: "doc.plaintext",
                    description: Text("This article's offline copy isn't on this Mac.")
                )
                .frame(minWidth: 420, minHeight: 320)
            } else {
                ProgressView()
                    .frame(minWidth: 420, minHeight: 320)
            }
        }
        .task(id: request.itemID) {
            item = try? await services.items.item(id: request.itemID)
            looked = true
        }
    }
}
#endif
