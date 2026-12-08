//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Model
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
/// O2): only the copy is shown, every network load blocked, in the person's type, theme
/// and width, opened where they left it.
struct ReaderView: View {
    let itemID: String
    /// The copy's page (`reader/index.html`).
    let document: URL
    let copy: ReadingCopy?
    let title: String
    /// The page it was made from.
    let original: URL?

    @Environment(\.dismiss) private var dismiss
    @AppStorage("readerFont") private var font = ReaderFont.system
    @AppStorage("readerTheme") private var theme = ReaderTheme.automatic
    @AppStorage("readerWidth") private var width = ReaderWidth.medium
    @AppStorage("readerTextSize") private var textSize = ReaderView.defaultTextSize
    /// The body text's size, following Dynamic Type.
    @ScaledMetric(relativeTo: .body) private var baseSize: CGFloat = ReaderView.baseSize
    @State private var progress = 0.0
    @State private var showsAppearance = false

    static let textScales: [Double] = [0.8, 0.9, 1, 1.1, 1.25, 1.4, 1.6, 1.85]
    static let defaultTextSize = 2
    #if os(macOS)
    static let baseSize: CGFloat = 17
    #else
    static let baseSize: CGFloat = 19
    #endif

    private var settings: ReaderSettings {
        let scale = Self.textScales[min(max(textSize, 0), Self.textScales.count - 1)]
        return ReaderSettings(
            theme: theme.rawValue, size: (Double(baseSize) * scale).rounded(), width: width.css, font: font.css
        )
    }

    var body: some View {
        NavigationStack {
            ReaderWebView(
                document: document,
                settings: settings,
                place: ReaderPlaces.place(of: itemID),
                onProgress: { fraction in
                    progress = fraction
                    ReaderPlaces.save(fraction, of: itemID)
                }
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
            .navigationTitle(title)
            .navigationSubtitle(subtitle)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(theme.background, for: .navigationBar)
            #endif
            .toolbar { toolbar }
        }
        .preferredColorScheme(theme.colorScheme)
        #if os(macOS)
        .frame(minWidth: 560, idealWidth: 780, minHeight: 520, idealHeight: 900)
        #endif
    }

    /// When the copy was made, and from where.
    private var subtitle: Text {
        let site = copy?.siteName ?? original?.host() ?? ""
        guard let madeAt = copy?.madeAt else { return Text(site) }
        let date = madeAt.formatted(.dateTime.month(.abbreviated).day().year())
        let made = String(localized: "Copy made \(date)")
        return Text(verbatim: site.isEmpty ? made : "\(site) · \(made)")
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Done") { dismiss() }
        }
        ToolbarItemGroup(placement: .primaryAction) {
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
                Link(destination: original) {
                    Label("Open Original", systemImage: "safari")
                }
                .help(Text(original.absoluteString))
            }
        }
    }
}

/// Type, text size, theme and line width.
struct ReaderAppearancePanel: View {
    @Binding var font: ReaderFont
    @Binding var theme: ReaderTheme
    @Binding var width: ReaderWidth
    @Binding var textSize: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 0) {
                Button {
                    textSize = max(0, textSize - 1)
                } label: {
                    Image(systemName: "textformat.size.smaller")
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .accessibilityLabel(Text("Smaller"))
                .disabled(textSize <= 0)
                Divider().frame(height: 24)
                Button {
                    textSize = min(ReaderView.textScales.count - 1, textSize + 1)
                } label: {
                    Image(systemName: "textformat.size.larger")
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .accessibilityLabel(Text("Larger"))
                .disabled(textSize >= ReaderView.textScales.count - 1)
            }
            .buttonStyle(.borderless)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Text Size"))

            panelRow("Font") {
                Picker("Font", selection: $font) {
                    ForEach(ReaderFont.allCases) { Text($0.title).tag($0) }
                }
            }
            panelRow("Theme") {
                Picker("Theme", selection: $theme) {
                    ForEach(ReaderTheme.allCases) { Text($0.title).tag($0) }
                }
            }
            panelRow("Line Width") {
                Picker("Line Width", selection: $width) {
                    ForEach(ReaderWidth.allCases) { Text($0.title).tag($0) }
                }
            }
        }
        .pickerStyle(.segmented)
        .padding()
        .frame(width: 320)
    }

    private func panelRow(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
                .labelsHidden()
        }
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
/// none: the copy keeps none). Links open in the browser.
@MainActor
final class ReaderCoordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    static let rulesIdentifier = "LaterwiseReaderOffline"
    /// Blocks every load, then lets the copy's own files through.
    static let rules = """
        [{"trigger":{"url-filter":".*"},"action":{"type":"block"}},\
        {"trigger":{"url-filter":"^file:"},"action":{"type":"ignore-previous-rules"}}]
        """
    static let messageName = "reader"

    var onProgress: (Double) -> Void
    var openURL: OpenURLAction?
    var settings: ReaderSettings?

    init(onProgress: @escaping (Double) -> Void) {
        self.onProgress = onProgress
    }

    func makeWebView(document: URL, settings: ReaderSettings, place: Double) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        let controller = configuration.userContentController
        controller.addUserScript(WKUserScript(
            source: Self.script(settings: settings, place: place), injectionTime: .atDocumentEnd, forMainFrameOnly: true,
            in: .defaultClient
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

    func apply(_ settings: ReaderSettings, to webView: WKWebView) {
        guard settings != self.settings else { return }
        self.settings = settings
        webView.evaluateJavaScript("window.lwApply && window.lwApply(\(settings.json))", in: nil, in: .defaultClient, completionHandler: nil)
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
            return navigationAction.targetFrame?.isMainFrame == true || navigationAction.targetFrame == nil ? .allow : .cancel
        }
        if navigationAction.navigationType == .linkActivated, let scheme = url.scheme?.lowercased(),
           ["http", "https", "mailto"].contains(scheme) {
            openURL?(url)
        }
        return .cancel
    }

    // MARK: WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.messageName, let fraction = message.body as? Double, fraction.isFinite else { return }
        onProgress(min(1, max(0, fraction)))
    }

    // MARK: The page's script and style

    /// Runs in the app's own script world, apart from the page's: styles the copy,
    /// opens it at its place, and reports how far it's read.
    static func script(settings: ReaderSettings, place: Double) -> String {
        let css = (try? JSONEncoder().encode(style)).map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
        return """
        (function () {
          var settings = \(settings.json);
          var place = \(place.isFinite ? place : 0);
          var style = document.createElement("style");
          style.id = "lw-reader";
          style.textContent = \(css);
          (document.head || document.documentElement).appendChild(style);
          function room() { return Math.max(1, document.documentElement.scrollHeight - window.innerHeight); }
          function fraction() { return Math.min(1, Math.max(0, window.scrollY / room())); }
          function scrollTo(value) { window.scrollTo(0, value * room()); }
          function apply(next) {
            var root = document.documentElement;
            root.setAttribute("data-lw-theme", next.theme);
            root.style.setProperty("--lw-size", next.size + "px");
            root.style.setProperty("--lw-width", next.width);
            root.style.setProperty("--lw-font", next.font);
          }
          window.lwApply = function (next) {
            var at = fraction();
            apply(next);
            requestAnimationFrame(function () { scrollTo(at); });
          };
          var waiting = false;
          function report() {
            waiting = false;
            var read = document.documentElement.scrollHeight <= window.innerHeight + 2 ? 1 : fraction();
            window.webkit.messageHandlers.\(messageName).postMessage(read);
          }
          window.addEventListener("scroll", function () {
            if (!waiting) { waiting = true; setTimeout(report, 250); }
          }, { passive: true });
          apply(settings);
          function open() { if (place > 0) scrollTo(place); report(); }
          if (document.readyState === "complete") { open(); } else { window.addEventListener("load", open); }
        })();
        """
    }

    /// The person's type, theme and width over the copy's own style.
    static let style = """
        :root{--lw-size:19px;--lw-width:36em;--lw-font:-apple-system,system-ui,sans-serif;\
        --lw-bg:#ffffff;--lw-fg:#1d1d1f;--lw-soft:#6e6e73;--lw-link:#0a64d8;--lw-rule:rgba(0,0,0,.12);color-scheme:light}
        html[data-lw-theme=sepia]{--lw-bg:#f4ecd8;--lw-fg:#3b2f20;--lw-soft:#7a6a55;--lw-link:#8a4b0f;--lw-rule:rgba(59,47,32,.18)}
        html[data-lw-theme=dark]{--lw-bg:#1c1c1e;--lw-fg:#e5e5ea;--lw-soft:#a1a1a6;--lw-link:#5aa5ff;--lw-rule:rgba(255,255,255,.16);color-scheme:dark}
        @media (prefers-color-scheme:dark){html[data-lw-theme=automatic]{--lw-bg:#1c1c1e;--lw-fg:#e5e5ea;--lw-soft:#a1a1a6;\
        --lw-link:#5aa5ff;--lw-rule:rgba(255,255,255,.16);color-scheme:dark}}
        html,body{background:var(--lw-bg)!important;color:var(--lw-fg)!important}
        body{font-family:var(--lw-font)!important;font-size:var(--lw-size)!important;line-height:1.6;padding:20px 20px 72px}
        .lw-article{max-width:var(--lw-width)!important}
        .lw-site,.lw-byline,figcaption{color:var(--lw-soft)!important;opacity:1}
        a{color:var(--lw-link)!important}
        blockquote{border-left-color:var(--lw-rule)!important}
        td,th{border-color:var(--lw-rule)!important}
        hr{border:0;border-top:1px solid var(--lw-rule)}
        ::selection{background:rgba(255,204,0,.45)}
        """
}

#if os(macOS)
struct ReaderWebView: NSViewRepresentable {
    let document: URL
    let settings: ReaderSettings
    let place: Double
    let onProgress: (Double) -> Void
    @Environment(\.openURL) private var openURL

    func makeCoordinator() -> ReaderCoordinator { ReaderCoordinator(onProgress: onProgress) }

    func makeNSView(context: Context) -> WKWebView {
        context.coordinator.openURL = openURL
        return context.coordinator.makeWebView(document: document, settings: settings, place: place)
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.onProgress = onProgress
        context.coordinator.openURL = openURL
        context.coordinator.apply(settings, to: webView)
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: ReaderCoordinator) {
        coordinator.dismantle(webView)
    }
}
#else
struct ReaderWebView: UIViewRepresentable {
    let document: URL
    let settings: ReaderSettings
    let place: Double
    let onProgress: (Double) -> Void
    @Environment(\.openURL) private var openURL

    func makeCoordinator() -> ReaderCoordinator { ReaderCoordinator(onProgress: onProgress) }

    func makeUIView(context: Context) -> WKWebView {
        context.coordinator.openURL = openURL
        return context.coordinator.makeWebView(document: document, settings: settings, place: place)
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onProgress = onProgress
        context.coordinator.openURL = openURL
        context.coordinator.apply(settings, to: webView)
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: ReaderCoordinator) {
        coordinator.dismantle(webView)
    }
}
#endif

extension View {
    /// The Reader over everything on iPhone and iPad; a sheet the size of a window on Mac.
    func readerPresentation(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> some View) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented, content: content)
        #else
        sheet(isPresented: isPresented, content: content)
        #endif
    }
}
