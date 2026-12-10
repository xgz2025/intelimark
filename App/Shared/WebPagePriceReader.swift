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

    static func read(_ url: URL) async -> RenderedPage? {
        #if DEBUG && canImport(os)
        let asked = ContinuousClock.now
        return await Gate.shared.run {
            DebugTiming.log("render waited", url, since: asked)
            let started = ContinuousClock.now
            let page = await render(url)
            var outcome = page == nil ? "nothing" : page?.price != nil ? "price" : page?.signInRequired == true ? "sign-in" : "no price"
            // Which price, and on which page (its path, which names Amazon's ASIN), to see a
            // variant's wrong price.
            if let price = page?.price {
                outcome += " \(price.price) \(price.currency ?? "?") (\(price.origin == .page ? "shop's element" : "picked out"))"
            }
            if let path = page?.finalURL?.path() { outcome += " at \(path.prefix(80))" }
            DebugTiming.log("render", url, since: started, outcome)
            return page
        }
        #else
        await Gate.shared.run { await render(url) }
        #endif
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
        view.uiDelegate = loader
        let unhost = host(view)
        defer {
            view.stopLoading()
            view.navigationDelegate = nil
            view.uiDelegate = nil
            unhost()
        }
        // Signed in to the shop before: still signed in (`ShopSession`).
        await ShopSession.restore()
        view.load(URLRequest(url: url, timeoutInterval: 15))
        let started = ContinuousClock.now
        let deadline = started.advanced(by: timeout)
        var price: ShownPrice?
        var lastRead: ShownPrice?
        // Shops fill the price in after loading: ask every second until it's there. The
        // shop's own price element is the price; one picked out of the layout must read
        // the same twice, since pages show placeholders while they load.
        try? await Task.sleep(for: .seconds(2))
        var followed = false
        var selected = false
        var loads = 1
        var continued = 0
        var askedToSignIn = false
        while ContinuousClock.now < deadline, !Task.isCancelled {
            // A page urging the shop's app (Best Buy's "Get it home, grab the app", or a
            // banner over the product): its "Continue in browser", before anything else,
            // and again if the page didn't answer the tap yet. Such a page isn't the shop
            // turning Laterwise away.
            if continued < ShopBrowser.continueTries, await ShopBrowser.continueInBrowser(in: view) {
                continued += 1
                loader.failed = false
                try? await Task.sleep(for: .seconds(2))
                continue
            }
            // Turned away by the shop's bot protection (Akamai's "Access Denied" at Next, a
            // dropped connection at Best Buy, which comes and goes): loaded again a few
            // times, as WebKit itself (whose name and make agree) and as Safari in turn,
            // then it's given up.
            if loader.failed || PageText.isBlockPage(title: view.title) {
                guard loads < ShopBrowser.loadTries else { break }
                loads += 1
                loader.failed = false
                view.customUserAgent = loads.isMultiple(of: 2) ? nil : ShopBrowser.userAgent
                view.load(URLRequest(url: url, timeoutInterval: 15))
                try? await Task.sleep(for: .seconds(2))
                continue
            }
            // Sent to the shop's sign-in: no price is coming. Said at once, not after the
            // whole wait (Pinduoduo, Taobao and JD send people who aren't signed in there).
            if PageText.isGate(title: view.title) || PageText.isSignInPage(view.url) {
                break
            }
            // A Chinese marketplace asking to sign in on the product's page ("立即登录"), or
            // masking its price's digits (JD's "¥9??9"): no price is coming either, and a
            // picture of the masked one would read as another ("9229").
            if ShopLink.isChineseMarketplace(view.url ?? url), await ShopBrowser.asksToSignIn(in: view) {
                askedToSignIn = true
                price = nil
                lastRead = nil
                break
            }
            // Sent to a page urging the shop's app (JD's): the product's own page instead.
            if !followed, let product = ProductPage.productLink(behind: view.url) {
                followed = true
                view.load(URLRequest(url: product, timeoutInterval: 15))
                try? await Task.sleep(for: .seconds(2))
                continue
            }
            // An Amazon variant's page (a short link from its app leads there): with the
            // variant selected, whose price it then shows, not the range of all of them.
            if !selected, let variant = ShopLink.amazonVariantSelected(view.url) {
                selected = true
                view.load(URLRequest(url: variant, timeoutInterval: 15))
                try? await Task.sleep(for: .seconds(2))
                continue
            }
            let read = await ShopBrowser.price(in: view)
            if let read, read.origin == .page || read == lastRead {
                price = read
                break
            }
            lastRead = read
            // A Chinese marketplace that shows no price within a few seconds of loading
            // shows it only to people signed in, wherever its page has sent them.
            if read == nil, ShopLink.isChineseMarketplace(view.url ?? url), !ShopLink.opensOnlyInApp(view.url ?? url),
               ContinuousClock.now > started.advanced(by: .seconds(8)) {
                break
            }
            try? await Task.sleep(for: .seconds(1))
        }
        price = price ?? lastRead
        // None in the page's text (JD draws some prices as pictures): what a picture of
        // the page shows, read on this device.
        var pictureDeal: ProductFields.Deal?
        // Not JD's: signed out, its page shows promotions where the price would be.
        if price == nil, !askedToSignIn, !loader.failed, !Task.isCancelled, !PageText.isGate(title: view.title), !PageText.isSignInPage(view.url),
           !ProductPage.isJD(view.url ?? url),
           let reading = await ShopBrowser.pictureReading(of: view) {
            price = reading.price
            pictureDeal = reading.deal
        }
        // A sign-in or robot check in front of the page: its words aren't the item's.
        var text: String?
        var description: String?
        var name: String?
        var image: String?
        var store: String?
        var variant: String?
        var availability: String?
        if !PageText.isGate(title: view.title), !PageText.isSignInPage(view.url) {
            text = await ShopBrowser.pageText(in: view)
            description = await ShopBrowser.description(in: view)
            name = await ShopBrowser.productName(in: view)
            image = await ShopBrowser.productImage(in: view)
            store = await ShopBrowser.shopName(in: view)
            variant = await ShopBrowser.productVariant(in: view)
            availability = await ShopBrowser.availability(in: view)
        }
        // None shown (Taobao's page needs a sign-in): the one in the shop's own link.
        // Not where the page asks to sign in first: the sign-in is what's wanted, and the
        // page's amounts are masked.
        let linkPrice = price == nil && !askedToSignIn ? ProductPage.linkPrice(in: view.url ?? url) ?? ProductPage.linkPrice(in: url) : nil
        let deal = askedToSignIn ? nil : await ShopBrowser.deal(in: view, below: (price ?? linkPrice)?.price) ?? pictureDeal
        let fullPrice = askedToSignIn ? nil : await ShopBrowser.fullPrice(in: view, above: price?.price)
        // JD shows its prices only to signed-in people; Pinduoduo and Taobao send others
        // to their sign-in, or (Pinduoduo) show only their name and logo, with an
        // ordinary title. A Chinese marketplace's page with no price wants a sign-in. A shop's
        // bot protection turning the page away ("Access Denied", Sephora's) isn't a sign-in.
        let page = view.url ?? url
        let signInRequired = price == nil && linkPrice == nil && (
            askedToSignIn || PageText.isGate(title: view.title) && !PageText.isBlockPage(title: view.title)
                || PageText.isSignInPage(view.url) || ProductPage.isJD(page)
                || (ShopLink.isChineseMarketplace(page) && !ShopLink.opensOnlyInApp(page))
        )
        guard price != nil || text != nil || description != nil || linkPrice != nil || name != nil || signInRequired else { return nil }
        return RenderedPage(
            price: price, text: text, description: description, linkPrice: linkPrice, name: name, deal: deal,
            fullPrice: fullPrice, imageURL: image, store: store, signInRequired: signInRequired, finalURL: page,
            variant: variant, availability: availability
        )
    }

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

    /// Notes a page that failed to load, so the reader stops waiting for it; opens in place
    /// what the page would open in a new window (a "Continue in browser" link).
    @MainActor
    private final class Loader: NSObject, WKNavigationDelegate, WKUIDelegate {
        var failed = false

        func webView(
            _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil, navigationAction.navigationType == .linkActivated {
                webView.load(navigationAction.request)
            }
            return nil
        }

        // A load that another replaced (a retry, a followed link) is cancelled, not failed;
        // so is one to the shop's own app, which a browser doesn't open.
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            if !ShopBrowser.isQuietFailure(error) { failed = true }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            if !ShopBrowser.isQuietFailure(error) { failed = true }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            ShopBrowser.isWebAddress(navigationAction.request.url) ? .allow : .cancel
        }
    }

    /// Two pages at a time, not one per product (a group's Check Prices would open a page
    /// for each): several products shared in a row don't each wait for the one before.
    /// One at a time in Low Power Mode or when the device is hot.
    private actor Gate {
        static let shared = Gate()
        private var running = 0
        private var waiting: [CheckedContinuation<Void, Never>] = []

        private var width: Int {
            let info = ProcessInfo.processInfo
            return info.isLowPowerModeEnabled || info.thermalState == .serious || info.thermalState == .critical ? 1 : 2
        }

        func run<T: Sendable>(_ work: @Sendable () async -> T) async -> T {
            if running >= width {
                // Woken with the place of the page that finished.
                await withCheckedContinuation { waiting.append($0) }
            } else {
                running += 1
            }
            let result = await work()
            // Its place to the next page waiting, unless the device now wants fewer at once.
            if !waiting.isEmpty, running <= width {
                waiting.removeFirst().resume()
            } else {
                running -= 1
            }
            return result
        }
    }
}
