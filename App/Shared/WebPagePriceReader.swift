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
import OSLog
import WebKit
import Model
import Extraction
import Features
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Reads a product page the way a person sees it: loads it in a WebKit view out of
/// sight, lets the shop's scripts run, then asks `laterwisePrice()`
/// (Extensions/Shared/ProductPrice.js) for the price and takes the page's text for a
/// summary. Amazon, Target and Shein state no price to a plain page request. The page
/// uses the app's own web data (`ShopBrowser`), so a shop's "are you a person?" check
/// passed in the shop page sheet stays passed here too.
///
/// WebKit's page process logs a lot while it runs (sandbox, pasteboard, RunningBoard
/// and image-decoding messages). They come from the system, not from Laterwise.
enum WebPagePriceReader {
    /// How long a page may take to show its price.
    static let timeout: Duration = .seconds(20)

    private static let logger = Logger(subsystem: "com.veloworkspaces.nextmark", category: "prices")

    static func read(_ url: URL) async -> RenderedPage? {
        await Gate.shared.run { await render(url) }
    }

    @MainActor
    private static func render(_ url: URL) async -> RenderedPage? {
        guard ShopBrowser.script != nil else { return nil }
        let configuration = ShopBrowser.configuration()
        // Out of sight, but run as if in sight: shops fill the price in with timers.
        configuration.preferences.inactiveSchedulingPolicy = .none
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: pageWidth, height: 2000), configuration: configuration)
        view.customUserAgent = ShopBrowser.userAgent
        #if DEBUG
        view.isInspectable = true
        #endif
        let loader = Loader()
        view.navigationDelegate = loader
        let unhost = host(view)
        defer {
            view.stopLoading()
            view.navigationDelegate = nil
            unhost()
        }
        // Signed in to the shop before: still signed in (`ShopSession`).
        await ShopSession.restore()
        view.load(URLRequest(url: url, timeoutInterval: 15))
        let host = url.host() ?? "?"
        let deadline = ContinuousClock.now.advanced(by: timeout)
        var price: ShownPrice?
        var lastRead: ShownPrice?
        // Shops fill the price in after loading: ask every second until it's there. The
        // shop's own price element is the price; one picked out of the layout must read
        // the same twice, since pages show placeholders while they load.
        try? await Task.sleep(for: .seconds(2))
        var followed = false
        var triedOwnIdentity = false
        while ContinuousClock.now < deadline, !Task.isCancelled {
            // Turned away by the shop's bot protection (Akamai's "Access Denied" at Next, a
            // dropped connection at Best Buy): once more as WebKit itself, whose name and
            // make agree, then it's given up.
            if loader.failed || PageText.isBlockPage(title: view.title) {
                guard !triedOwnIdentity else { break }
                triedOwnIdentity = true
                loader.failed = false
                view.customUserAgent = nil
                view.load(URLRequest(url: url, timeoutInterval: 15))
                try? await Task.sleep(for: .seconds(2))
                continue
            }
            // Sent to a page urging the shop's app (JD's): the product's own page instead.
            if !followed, let product = ProductPage.productLink(behind: view.url) {
                followed = true
                view.load(URLRequest(url: product, timeoutInterval: 15))
                try? await Task.sleep(for: .seconds(2))
                continue
            }
            let read = await ShopBrowser.price(in: view)
            if let read, read.origin == .page || read == lastRead {
                price = read
                break
            }
            lastRead = read
            try? await Task.sleep(for: .seconds(1))
        }
        price = price ?? lastRead
        // None in the page's text (JD draws some prices as pictures): what a picture of
        // the page shows, read on this device.
        var fromPicture = false
        var pictureDeal: ProductFields.Deal?
        // Not JD's: signed out, its page shows promotions where the price would be.
        if price == nil, !loader.failed, !Task.isCancelled, !PageText.isGate(title: view.title), !ProductPage.isJD(view.url ?? url),
           let reading = await ShopBrowser.pictureReading(of: view) {
            price = reading.price
            pictureDeal = reading.deal
            fromPicture = price != nil
        }
        // A sign-in or robot check in front of the page: its words aren't the item's.
        var text: String?
        var description: String?
        var name: String?
        var image: String?
        var store: String?
        if !PageText.isGate(title: view.title) {
            text = await ShopBrowser.pageText(in: view)
            description = await ShopBrowser.description(in: view)
            name = await ShopBrowser.productName(in: view)
            image = await ShopBrowser.productImage(in: view)
            store = await ShopBrowser.shopName(in: view)
        }
        #if DEBUG
        logger.notice("""
            Page on \(host, privacy: .public): name “\(name ?? "none", privacy: .public)”; \
            description “\(description.map { String($0.prefix(60)) } ?? "none", privacy: .public)”; \
            \(text?.count ?? 0, privacy: .public) characters
            """)
        #endif
        // None shown (Taobao's page needs a sign-in): the one in the shop's own link.
        let linkPrice = price == nil ? ProductPage.linkPrice(in: view.url ?? url) ?? ProductPage.linkPrice(in: url) : nil
        let deal = await ShopBrowser.deal(in: view, below: (price ?? linkPrice)?.price) ?? pictureDeal
        let fullPrice = await ShopBrowser.fullPrice(in: view, above: price?.price)
        if let price {
            let way = price.origin == .page ? "price element" : fromPicture ? "picture" : "layout"
            logger.info("Read a price on \(host, privacy: .public) (\(way, privacy: .public))")
            #if DEBUG
            // Picked out of the layout: what else the page showed, should it be wrong.
            if price.origin != .page, let found = try? await view.callAsyncJavaScript(
                Self.clues, arguments: [:], in: nil, contentWorld: .defaultClient
            ) as? String {
                logger.notice("Price clues on \(host, privacy: .public): \(found, privacy: .public)")
            }
            #endif
        } else if linkPrice != nil {
            logger.info("No price shown on \(host, privacy: .public); the link has one")
        } else {
            // Why not, for a bug report: a load failure, or the page it got (a sign-in or
            // robot check shows in its title).
            let title = view.title ?? ""
            logger.notice("""
                No price on \(host, privacy: .public): \(loader.failed ? "the page didn't load" : "none shown", privacy: .public); \
                page title “\(title, privacy: .private)”
                """)
            #if DEBUG
            if let found = try? await view.callAsyncJavaScript(Self.clues, arguments: [:], in: nil, contentWorld: .defaultClient) as? String {
                logger.notice("Price clues on \(host, privacy: .public): \(found, privacy: .public)")
            }
            #endif
        }
        // JD shows its prices only to signed-in people; Pinduoduo and Taobao send others
        // to their sign-in.
        let signInRequired = price == nil && (PageText.isGate(title: view.title) || ProductPage.isJD(view.url ?? url))
        guard price != nil || text != nil || description != nil || linkPrice != nil || name != nil || signInRequired else { return nil }
        return RenderedPage(
            price: price, text: text, description: description, linkPrice: linkPrice, name: name, deal: deal,
            fullPrice: fullPrice, imageURL: image, store: store, signInRequired: signInRequired
        )
    }

    #if DEBUG
    /// What a page that showed no price, or one picked out of its layout, has: where it
    /// ended up, the price elements the script looks for, the data it reads, and the
    /// amounts it shows, with their type size.
    private static let clues = """
        var element = document.querySelector("[data-test='product-price'], .productPrice, #productMainPriceId, .a-price .a-offscreen");
        var html = document.documentElement.innerHTML;
        return JSON.stringify({
          url: location.href,
          title: document.title,
          visibility: document.visibilityState,
          text: document.body ? document.body.innerText.length : 0,
          element: element ? element.outerHTML.slice(0, 300) : null,
          data: ["current_retail", "formatted_current_price", "salePrice", "amountWithSymbol"].filter(function (key) { return html.indexOf(key) >= 0; }),
          amounts: Array.prototype.slice.call(document.querySelectorAll("span, div, p, strong, b, em, i"))
            .filter(function (e) {
              var text = e.textContent.trim();
              return e.children.length <= 4 && text.length <= 24 && /[$€£¥￥]\\s?\\d|\\d\\s?元/.test(text);
            })
            .slice(0, 12)
            .map(function (e) { return e.textContent.trim().replace(/\\s+/g, " ") + " @" + getComputedStyle(e).fontSize; })
        });
        """
    #endif

    /// Puts the page in a window nobody sees: WebKit holds back drawing and some scripts
    /// on a page in no window, and shops wait for them to show a price. Returns what
    /// takes it out again.
    @MainActor
    private static func host(_ view: WKWebView) -> () -> Void {
        #if os(macOS)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: pageWidth, height: 2000),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = true
        window.alphaValue = 0
        window.hasShadow = false
        window.collectionBehavior = [.transient, .ignoresCycle, .fullScreenNone]
        window.contentView = view
        window.orderBack(nil)
        // Ordering in may move it onto a screen; move it well off them all.
        window.setFrameOrigin(NSPoint(x: -30_000, y: -30_000))
        return {
            window.orderOut(nil)
            window.contentView = nil
        }
        #else
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
        guard let window else { return {} }
        // Inside the window, under everything in it: some pages draw only in view.
        view.frame = CGRect(x: 0, y: 0, width: pageWidth, height: 2000)
        view.isUserInteractionEnabled = false
        view.accessibilityElementsHidden = true
        window.insertSubview(view, at: 0)
        return { view.removeFromSuperview() }
        #endif
    }

    private static var pageWidth: CGFloat {
        #if os(iOS)
        390
        #else
        1280
        #endif
    }

    /// Notes a page that failed to load, so the reader stops waiting for it.
    @MainActor
    private final class Loader: NSObject, WKNavigationDelegate {
        var failed = false

        // A load that another replaced (a retry, a followed link) is cancelled, not failed.
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            if (error as? URLError)?.code != .cancelled { failed = true }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            if (error as? URLError)?.code != .cancelled { failed = true }
        }
    }

    /// One page at a time: a group's Check Prices would otherwise open a page per product.
    private actor Gate {
        static let shared = Gate()
        private var busy = false
        private var waiting: [CheckedContinuation<Void, Never>] = []

        func run<T: Sendable>(_ work: @Sendable () async -> T) async -> T {
            if busy {
                await withCheckedContinuation { waiting.append($0) }
            }
            busy = true
            let result = await work()
            if waiting.isEmpty {
                busy = false
            } else {
                waiting.removeFirst().resume()
            }
            return result
        }
    }
}
