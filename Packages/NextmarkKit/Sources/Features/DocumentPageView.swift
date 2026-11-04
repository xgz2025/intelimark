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
import WebKit
import Model
import Library

/// A PDF's link, for the built-in browser: the site gave Laterwise a sign-in or a code
/// page instead of the PDF (a ticket's, a journal's). Hosted at the window's root
/// (`RowSheets`), as the shop page is.
struct DocumentPageRequest: Identifiable {
    let item: ItemRecord
    let url: URL
    var id: String { item.id }
}

/// The site's page inside Laterwise: the person signs in, or enters the code the site
/// asks for, and the PDF the site then sends is kept as the item's file and read (a
/// ticket becomes a trip). The browser keeps the site's sign-in for the next time, as
/// the shop page does; Safari's own sign-in isn't shared with apps.
struct DocumentPageSheet: View {
    let request: DocumentPageRequest
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    /// Made once the sheet is up: one page (and one web process) per sheet.
    @State private var page: DocumentPage?
    @State private var isKeeping = false

    private var host: String { request.url.host() ?? "" }

    var body: some View {
        NavigationStack {
            Group {
                if let page {
                    ShopWebView(view: page.view)
                } else {
                    Color.clear
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                status
            }
            .navigationTitle(host)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .task {
            let page = page ?? DocumentPage()
            self.page = page
            // Signed in before: still signed in.
            await ShopSession.restore()
            page.load(request.url)
        }
        .onChange(of: page?.pdf) { _, pdf in
            if let pdf { keep(pdf) }
        }
        #if os(macOS)
        .frame(minWidth: 900, minHeight: 700)
        #endif
    }

    private var status: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if page?.pdf != nil {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text("Got the PDF. Laterwise is reading it now.")
            } else if page?.isDownloading == true {
                ProgressView().controlSize(.small)
                Text("Getting the PDF…")
            } else if page?.failed == true {
                Image(systemName: "exclamationmark.circle").foregroundStyle(.orange)
                Text("The PDF didn't come through. Sign in on the page again, or try again.")
                Spacer(minLength: 0)
                Button("Try Again") { page?.retry() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .fixedSize()
            } else {
                Image(systemName: "person.crop.circle.badge.exclamationmark").foregroundStyle(.tint)
                Text("Sign in, or enter the code the site asks for. Laterwise keeps the PDF as soon as the site sends it.")
            }
            Spacer(minLength: 0)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    /// The PDF kept as the item's file and the item read from it; the sheet closes a
    /// moment after, once the person has seen it worked.
    private func keep(_ pdf: DocumentPage.ReceivedPDF) {
        guard !isKeeping, let directory = services.itemsDirectory else { return }
        isKeeping = true
        let (items, refresh, id) = (services.items, services.refresh, request.item.id)
        let name = pdf.suggestedName ?? request.url.lastPathComponent
        performEdit {
            try await items.attachPDF(pdf.data, named: name, forItem: id, itemsDirectory: directory)
            await refresh()
        }
        Task { @MainActor in
            await ShopSession.save()
            try? await Task.sleep(for: .seconds(1))
            dismiss()
        }
    }
}

/// The site's page and the PDF it sends: any page the site answers with a PDF (the link
/// itself once signed in, or the form a code was entered in) is downloaded, as this
/// browser has it, signed in, rather than shown.
@MainActor
@Observable
final class DocumentPage {
    struct ReceivedPDF: Equatable {
        let data: Data
        let suggestedName: String?
    }

    @ObservationIgnored let view: WKWebView
    private(set) var pdf: ReceivedPDF?
    private(set) var isDownloading = false
    /// A download that failed, or brought something other than a PDF.
    private(set) var failed = false
    @ObservationIgnored private let delegate = Delegate()
    @ObservationIgnored private var url: URL?

    init() {
        view = WKWebView(frame: .zero, configuration: ShopBrowser.configuration())
        view.customUserAgent = ShopBrowser.userAgent
        #if DEBUG
        view.isInspectable = true
        #endif
        view.allowsBackForwardNavigationGestures = true
        view.navigationDelegate = delegate
        view.uiDelegate = delegate
        delegate.page = self
    }

    func load(_ url: URL) {
        guard view.url == nil else { return }
        self.url = url
        view.load(URLRequest(url: url))
    }

    func retry() {
        failed = false
        guard let url else { return }
        view.load(URLRequest(url: url))
    }

    fileprivate func downloadStarted() {
        failed = false
        isDownloading = true
    }

    fileprivate func received(_ data: Data?, suggestedName: String?) {
        isDownloading = false
        guard let data, data.starts(with: Data([0x25, 0x50, 0x44, 0x46])) else {
            failed = true
            return
        }
        pdf = ReceivedPDF(data: data, suggestedName: suggestedName)
    }

    /// A response that is a PDF, whatever type it's served as ("binary/octet-stream" is
    /// common), by its name.
    static func isPDF(_ response: URLResponse) -> Bool {
        let type = response.mimeType?.lowercased() ?? ""
        if type.contains("pdf") { return true }
        let named = (response.suggestedFilename ?? response.url?.lastPathComponent ?? "").lowercased().hasSuffix(".pdf")
        return named && (type.isEmpty || type.contains("octet-stream") || type == "application/download" || type == "application/force-download")
    }

    @MainActor
    private final class Delegate: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
        weak var page: DocumentPage?
        /// Where each download is written, and the name the site gave it.
        private var destinations: [ObjectIdentifier: (file: URL, name: String?)] = [:]

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard ShopBrowser.isWebAddress(navigationAction.request.url) else { return .cancel }
            return navigationAction.shouldPerformDownload ? .download : .allow
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
            navigationResponse.isForMainFrame && DocumentPage.isPDF(navigationResponse.response) ? .download : .allow
        }

        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            download.delegate = self
            page?.downloadStarted()
        }

        func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            download.delegate = self
            page?.downloadStarted()
        }

        /// A link opening a new window opens here, in place.
        func webView(
            _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
            return nil
        }

        func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String) async -> URL? {
            let file = FileManager.default.temporaryDirectory.appending(path: "Laterwise-\(UUID().uuidString).pdf")
            destinations[ObjectIdentifier(download)] = (file, suggestedFilename.isEmpty ? nil : suggestedFilename)
            return file
        }

        func downloadDidFinish(_ download: WKDownload) {
            guard let destination = destinations.removeValue(forKey: ObjectIdentifier(download)) else { return }
            let data = try? Data(contentsOf: destination.file)
            try? FileManager.default.removeItem(at: destination.file)
            page?.received(data, suggestedName: destination.name)
        }

        func download(_ download: WKDownload, didFailWithError error: any Error, resumeData: Data?) {
            if let destination = destinations.removeValue(forKey: ObjectIdentifier(download)) {
                try? FileManager.default.removeItem(at: destination.file)
            }
            page?.received(nil, suggestedName: nil)
        }
    }
}
