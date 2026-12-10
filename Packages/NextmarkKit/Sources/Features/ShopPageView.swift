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
#if os(macOS)
import AppKit
#else
import UIKit
#endif
import Model
import Library
import Extraction

/// How Laterwise opens shops' pages: as Safari, with the price script
/// (Extensions/Shared/ProductPrice.js, bundled with the app). Pages share the app's own
/// web data (not Safari's), so a "are you a person?" check passed once stays passed.
public enum ShopBrowser {
    public static let script: String? = Bundle.main.url(forResource: "ProductPrice", withExtension: "js")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) }

    public static var userAgent: String {
        #if os(iOS)
        // As Safari 26 says it (its system version stays 18_6): shops send an older
        // Safari other pages.
        "Mozilla/5.0 (iPhone; CPU iPhone OS 18_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1"
        #else
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"
        #endif
    }

    /// A page's configuration: the app's web data, media only on request, and no location.
    @MainActor
    public static func configuration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        declineLocation(in: configuration)
        return configuration
    }

    /// A page's asking for the person's location is declined at once, as a person
    /// declining would. Shops ask (Best Buy, for its nearest store) and show their prices
    /// all the same; asked, Laterwise's own location prompt (for a price tag's shops) would
    /// come up for something else, and from a page read out of sight, out of nowhere. The
    /// shop's location is the store or ZIP code the person picks on its page, kept.
    @MainActor
    private static func declineLocation(in configuration: WKWebViewConfiguration) {
        let source = """
            (function () {
              var geolocation = navigator.geolocation;
              if (!geolocation) return;
              function decline(success, failure) {
                if (typeof failure === "function") {
                  setTimeout(function () {
                    failure({ code: 1, message: "User denied Geolocation", PERMISSION_DENIED: 1, POSITION_UNAVAILABLE: 2, TIMEOUT: 3 });
                  }, 0);
                }
                return 0;
              }
              try {
                Object.defineProperty(geolocation, "getCurrentPosition", { value: decline, configurable: true });
                Object.defineProperty(geolocation, "watchPosition", { value: decline, configurable: true });
              } catch (error) {}
            })();
            """
        configuration.userContentController.addUserScript(
            WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .page)
        )
    }

    /// Loads of a page the shop dropped before it's given up as turned away: its drops come
    /// and go (Best Buy's), and the next load often gets through.
    public static let loadTries = 4

    /// The price the page shows now, if any.
    @MainActor
    public static func price(in view: WKWebView) async -> ShownPrice? {
        // Where the person showed Laterwise this shop's price: there first.
        if let path = PriceSpots().spot(forHost: view.url?.host()), let found = await price(atSpot: path, in: view) {
            return found
        }
        // JD sets its price's digits in a font of its own (JDZH-Regular-Price): the
        // characters in the page aren't the digits it shows. A picture of its price is.
        if ProductPage.isJD(view.url) {
            if let panel = await jdPricePanel(in: view), let price = panel.price { return price }
            if let found = await pictureOfPriceElement(in: view) { return found }
        }
        guard let script else { return nil }
        // In Laterwise's own script world: the page's scripts can't see or change it.
        let result = try? await view.callAsyncJavaScript(
            script + "\nreturn laterwisePrice();", arguments: [:], in: nil, contentWorld: .defaultClient
        )
        return result.flatMap { ShownPrice(script: $0) }
    }

    /// An address a browser opens: not a shop app's own ("bestbuy://", "openapp.jdmobile://").
    public static func isWebAddress(_ url: URL?) -> Bool {
        guard let scheme = url?.scheme?.lowercased() else { return true }
        return ["http", "https", "about", "data", "blob", "javascript"].contains(scheme)
    }

    /// A load that didn't fail for the shop: replaced by another (cancelled), stopped
    /// because it wasn't a web address, or one a browser can't open.
    public static func isQuietFailure(_ error: any Error) -> Bool {
        let error = error as NSError
        if error.domain == NSURLErrorDomain, [NSURLErrorCancelled, NSURLErrorUnsupportedURL].contains(error.code) { return true }
        // WebKit's "Frame load interrupted": a navigation stopped by the policy above.
        return error.domain == "WebKitErrorDomain" && error.code == 102
    }

    /// The page wants the person signed in before it shows the price: a prompt to sign in
    /// ("立即登录", "登录查看价格") in sight, or the price set with its digits masked
    /// ("¥9??9", as JD shows it to people not signed in). For a Chinese marketplace's page:
    /// its price, if any is read, isn't the price.
    @MainActor
    public static func asksToSignIn(in view: WKWebView) async -> Bool {
        let script = """
            function visible(element) {
              var box = element.getBoundingClientRect();
              return box.width > 0 && box.height > 0 && box.top < 2400;
            }
            var prompts = /^(立即登录|请登录|去登录|登录查看|登录后查看|登录查看价格|登录后查看价格|登录看价格|登录后可见|登录后显示价格|立即登錄|請登錄)$/;
            var all = document.querySelectorAll("a, button, span, div, p, em, b, strong, [role='button']");
            for (var i = 0; i < all.length && i < 6000; i++) {
              var text = (all[i].innerText || all[i].textContent || "").replace(/\\s+/g, "");
              if (text.length > 0 && text.length <= 10 && prompts.test(text) && visible(all[i])) return true;
            }
            var masked = /[0-9][?？]|[?？][0-9]|[¥￥][?？]/;
            var prices = document.querySelectorAll("[style*='JDZH'], [class*='price'], [class*='Price']");
            for (var j = 0; j < prices.length && j < 600; j++) {
              var shown = (prices[j].textContent || "").replace(/\\s+/g, "");
              if (shown.length > 0 && shown.length <= 16 && masked.test(shown) && visible(prices[j])) return true;
            }
            return false;
            """
        let asks = try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient)
        return asks as? Bool == true
    }

    /// Taps "Continue in browser" (or the like) where a shop urges its app over its page,
    /// in a banner or a page of its own (Best Buy's "Get it home, grab the app"): true when
    /// one was found. Only such words, in sight. The innermost element saying them, then
    /// the button or link around it; a link is followed here (opening it as a new window,
    /// from a script, a browser would block), anything else is tapped as a finger would.
    @MainActor
    public static func continueInBrowser(in view: WKWebView) async -> Bool {
        let script = """
            var words = /^(continue|stay|keep browsing|use)( (to|in|on|with))?( the)? (mobile )?(browser|website|web site|web|site)$|^(continue|stay|keep browsing) (in|on) (safari|mobile web)$|^继续(访问|浏览)(网页|网站)?$|^留在网页$|^(在)?浏览器(中)?继续$|^ブラウザで(続ける|見る)$/i;
            function said(text) {
              return (text || "").replace(/\\s+/g, " ").replace(/[›>→]+$/, "").trim();
            }
            function inSight(element) {
              var box = element.getBoundingClientRect();
              return box.width > 0 && box.height > 0;
            }
            var found = null;
            // A button or link saying it.
            var controls = document.querySelectorAll("button, a, [role='button'], [role='link']");
            for (var i = 0; i < controls.length && i < 2000 && !found; i++) {
              var text = said(controls[i].innerText || controls[i].textContent);
              if (text.length > 0 && text.length <= 40 && words.test(text) && inSight(controls[i])) found = controls[i];
            }
            // Else the words themselves, in whatever the page made tappable: short pieces of
            // text only, so a long page costs little.
            if (!found && document.body) {
              var walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
              for (var seen = 0; !found && seen < 20000 && walker.nextNode(); seen++) {
                var value = walker.currentNode.nodeValue || "";
                if (value.length > 60) continue;
                var element = walker.currentNode.parentElement;
                if (element && words.test(said(value)) && inSight(element)) found = element;
              }
            }
            if (!found) return null;
            var target = found.closest("a, button, [role='button'], [role='link'], [onclick]") || found;
            if (target.tagName === "A" && /^https?:/i.test(target.href || "") && target.href.split("#")[0] !== location.href.split("#")[0]) {
              return { href: target.href };
            }
            ["pointerdown", "mousedown", "pointerup", "mouseup", "click"].forEach(function (type) {
              var Kind = type.indexOf("pointer") === 0 && window.PointerEvent ? PointerEvent : MouseEvent;
              target.dispatchEvent(new Kind(type, { bubbles: true, cancelable: true, view: window }));
            });
            return { tapped: true };
            """
        let result = try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient)
        guard let answer = result as? [String: Any] else { return false }
        if let href = answer["href"] as? String, let url = URL(string: href), ShopBrowser.isWebAddress(url) {
            view.load(URLRequest(url: url))
            return true
        }
        return answer["tapped"] as? Bool == true
    }

    /// Taps on one page's "Continue in browser" before it's left alone: a page may not
    /// answer a tap before it has finished loading.
    public static let continueTries = 3

    /// The page's description tags as the browser got them. Not on a page titled only by
    /// the shop's name (a signed-in Pinduoduo page is "拼多多"): its description is the
    /// shop's.
    @MainActor
    public static func description(in view: WKWebView) async -> String? {
        guard !PageText.namesOnlyTheShop(view.title) else { return nil }
        let script = """
            var tag = document.querySelector("meta[name='description']")
              || document.querySelector("meta[property='og:description']")
              || document.querySelector("meta[name='twitter:description']");
            return tag ? tag.getAttribute("content") : null;
            """
        let text = try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? String
        return text.flatMap { PageText.isShopBlurb($0) ? nil : TypedFields.describing($0) }
    }

    /// The page's words as shown, for a summary: its main part when it marks one (menus
    /// and footers aren't what it's about). Nil when there's little.
    @MainActor
    public static func pageText(in view: WKWebView) async -> String? {
        let script = """
            var main = document.querySelector("main, [role='main'], #dp-container, #ppd");
            var node = main && main.innerText.length > 200 ? main : document.body;
            return node ? node.innerText.slice(0, 8000) : null;
            """
        let text = try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? String
        let cleaned = text.map(PageText.withoutFurniture)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return cleaned.count >= 200 ? cleaned : nil
    }

    /// The product's picture as the page shows it: its `og:image`, Amazon's main picture
    /// in its largest size, else the largest picture near the top (JD's, Taobao's, which
    /// a request without the shop's sign-in never sees). An absolute web address.
    @MainActor
    public static func productImage(in view: WKWebView) async -> String? {
        let script = """
            // Amazon keeps its products' pictures under /images/I/ and its own logos and
            // badges (Prime's) under /images/G/: on an Amazon page only the first are the product's.
            var amazon = /(^|\\.)amazon\\.[a-z.]+$/.test(location.hostname);
            function absolute(source) {
              if (!source || /^data:/i.test(source)) return null;
              try {
                var address = new URL(source, location.href).href;
                if (!/^https?:/.test(address)) return null;
                return !amazon || /\\/images\\/I\\//.test(address) ? address : null;
              } catch (error) { return null; }
            }
            // Not a logo or an icon: Pinduoduo's tag is its own logo, whatever the product.
            var tag = /(^|\\.)(yangkeduo|pinduoduo)\\.com$/.test(location.hostname)
              ? null : document.querySelector("meta[property='og:image'], meta[name='og:image']");
            var tagged = tag && absolute(tag.getAttribute("content"));
            if (tagged && !/logo|favicon|touch-icon|apple-icon|\\/icon/i.test(new URL(tagged).pathname)) return tagged;
            // Amazon's main picture, on the computer's page and the phone's: its largest size
            // (its "data-a-dynamic-image" lists them), as laterwiseShownImage reads it, looked
            // for by name, most specific first.
            var names = ["#landingImage", "#imgBlkFront", "#ebooksImgBlkFront", "#main-image", "#imgTagWrapperId img",
              "#main-image-container img[data-a-dynamic-image]", "#imageBlock img[data-a-dynamic-image]", "img[data-a-dynamic-image]"];
            for (var n = 0; n < names.length; n++) {
              var landing = document.querySelector(names[n]);
              if (!landing) continue;
              var largest = null;
              var largestArea = 0;
              try {
                var sizes = JSON.parse(landing.getAttribute("data-a-dynamic-image") || "null") || {};
                for (var address in sizes) {
                  var size = sizes[address];
                  var area = size && size.length === 2 ? size[0] * size[1] : 0;
                  if (area > largestArea && absolute(address)) {
                    largestArea = area;
                    largest = address;
                  }
                }
              } catch (error) {}
              var main = absolute(landing.getAttribute("data-old-hires")) || absolute(largest)
                || absolute(landing.currentSrc || landing.src);
              if (main) return main;
            }
            var best = null;
            var bestArea = 0;
            for (var i = 0; i < document.images.length && i < 400; i++) {
              var image = document.images[i];
              var box = image.getBoundingClientRect();
              if (box.top + window.scrollY > 1400 || box.width < 160 || box.height < 160) continue;
              var shape = box.width / box.height;
              if (shape > 2.2 || shape < 0.45) continue;
              var source = absolute(image.currentSrc || image.src);
              if (source && box.width * box.height > bestArea) {
                bestArea = box.width * box.height;
                best = source;
              }
            }
            return best;
            """
        return try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? String
    }

    /// The seller's shop on a marketplace's page: JD's (`.top-name` on the Mac,
    /// `.shopNameInfo .name` on the phone), Taobao's and Tmall's (a `.shopName--…` span
    /// whose title holds it, in `.shopNameWrap--…`), or a Tmall brand store's logo
    /// (`li.logo` in `.banner-box`), by its picture's or link's name.
    @MainActor
    public static func shopName(in view: WKWebView) async -> String? {
        guard ShopLink.isChineseMarketplace(view.url) else { return nil }
        let script = """
            function said(node) {
              if (!node) return null;
              var text = (node.getAttribute("title") || node.getAttribute("alt") || node.textContent || "").replace(/\\s+/g, " ").trim();
              return text.length >= 2 && text.length <= 40 ? text : null;
            }
            var places = ["[class*='shopNameWrap'] [class*='shopName--']", "[class*='shopName--']", ".top-name",
              ".shopNameInfo .name", ".banner-box li.logo img", ".banner-box li.logo a", "li.logo.first img", "li.logo.first a"];
            for (var i = 0; i < places.length; i++) {
              var name = said(document.querySelector(places[i]));
              if (name) return name;
            }
            return null;
            """
        return try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? String
    }

    /// The product's name as the page shows it: its title tags, its headline, or the
    /// element shops name their goods with; never the shop's own name.
    @MainActor
    public static func productName(in view: WKWebView) async -> String? {
        let script = """
            var shopOnly = /^(拼多多|拼多多商城|淘宝|淘宝网|手机淘宝|天猫|京东|商品详情页?|宝贝详情|登录)$/;
            // A price or a payment plan isn't a name ("￥10.80 x 3期"), nor a tab's label
            // with its count ("用户评价·600+").
            var priceLike = /[¥￥$€£]\\s*\\d|[x×*]\\s*\\d+\\s*期/;
            var tabLike = /[·•]\\s*\\d+\\+?$|^(用户)?(评价|评论|问大家)/;
            function name(text) {
              text = (text || "").replace(/\\s+/g, " ").trim();
              return text.length >= 6 && text.length <= 160 && !shopOnly.test(text) && !priceLike.test(text)
                && !tabLike.test(text) ? text : null;
            }
            var og = document.querySelector("meta[property='og:title']");
            var found = og && name(og.getAttribute("content"));
            if (found) return found;
            // Another product's name on the page (a carousel's: Best Buy's "Hisense…" on an
            // Insignia TV's page) shares at most a few words with the page's title; the
            // product's own, most of them. Names in words of three letters or more only.
            function words(text) { return (text || "").toLowerCase().match(/[a-z0-9]{3,}/g) || []; }
            var titleWords = words(document.title);
            function agrees(text) {
              var own = words(text);
              if (titleWords.length < 3 || own.length < 3) return true;
              var shared = own.filter(function (word) { return titleWords.indexOf(word) >= 0; }).length;
              return shared >= Math.max(2, Math.ceil(own.length / 2));
            }
            // Pinduoduo's class names change with each build; its name is the text one may select.
            // JD's Mac page names its product in .sku-title-name (in .sku-title); Taobao and
            // Tmall's in a .mainTitle--… span, whose title holds the whole of it.
            // Amazon names it in #productTitle (its phone page in #title), where its page's
            // title is "Amazon.com" alone.
            var selectors = (/(^|\\.)amazon\\./.test(location.hostname) ? ["#productTitle", "#title"] : []).concat([
              ".sku-title-name", ".sku-title", "[class*='mainTitle']", "[class*='MainTitle']", "h1", "span.enable-select",
              "[class*='goods-name']", "[class*='goodsName']", "[class*='goods_name']",
              "[class*='goods-title']", "[class*='goodsTitle']", "[class*='item-title']", "[class*='itemTitle']",
              "[class*='ItemTitle']", "[class*='product-name']", "[class*='productName']"]);
            for (var i = 0; i < selectors.length; i++) {
              var nodes = document.querySelectorAll(selectors[i]);
              for (var j = 0; j < nodes.length && j < 10; j++) {
                if (nodes[j].children.length > 6) continue;
                var rect = nodes[j].getBoundingClientRect();
                if (rect.width === 0 || rect.height === 0) continue;
                found = name(nodes[j].getAttribute("title")) || name(nodes[j].textContent);
                if (found && found.length >= 8 && agrees(found)) return found;
              }
            }
            // A marketplace's phone page whose classes change with each build (Taobao's):
            // the longest words set as a title near the top. Its other titles are short
            // ("商品详情", the shop's name, "评价"); the product's name is the long one.
            if (/(^|\\.)(taobao|tmall|jd|yangkeduo|pinduoduo)\\.com$/.test(location.hostname)) {
              var best = null;
              var titled = document.querySelectorAll("[class*='title' i], h1, h2, [role='heading']");
              for (var k = 0; k < titled.length && k < 400; k++) {
                if (titled[k].children.length > 6) continue;
                var box = titled[k].getBoundingClientRect();
                if (box.width === 0 || box.height === 0 || box.top + window.scrollY > 1400) continue;
                var candidate = name(titled[k].getAttribute("title")) || name(titled[k].textContent);
                if (candidate && candidate.length >= 8 && (!best || candidate.length > best.length)) best = candidate;
              }
              if (best) return best;
            }
            return name(document.title);
            """
        let text = try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? String
        return text.flatMap {
            PageText.namesOnlyTheShop($0) || PageText.isPriceLike($0) || PageText.isTabLabel($0) ? nil : ProductName.cleaned($0)
        }
    }

    /// Whether the product can be bought, as the page says once its scripts have run:
    /// its schema.org data (the offer of the variant in its address, else the only one,
    /// else sold out only if every offer is), its tags, or Amazon's own markers.
    @MainActor
    public static func availability(in view: WKWebView) async -> String? {
        let script = """
            function word(value) {
              if (!value) return null;
              if (typeof value === "object") value = value["@id"] || value.url || null;
              return value ? String(value).split("/").pop() : null;
            }
            var chosen = new URLSearchParams(location.search).get("variant") || new URLSearchParams(location.search).get("sku");
            var offers = [];
            function walk(node, depth) {
              if (!node || depth > 6) return;
              if (Array.isArray(node)) { node.forEach(function (n) { walk(n, depth + 1); }); return; }
              if (typeof node !== "object") return;
              if (node.availability) offers.push(node);
              for (var key in node) {
                if (key === "offers" || key === "hasVariant" || key === "@graph" || key === "itemOffered") walk(node[key], depth + 1);
              }
            }
            document.querySelectorAll("script[type='application/ld+json']").forEach(function (tag) {
              try { walk(JSON.parse(tag.textContent), 0); } catch (e) {}
            });
            if (chosen) {
              var own = offers.filter(function (o) { return [o.sku, o.url, o["@id"]].some(function (v) { return v && String(v).indexOf(chosen) >= 0; }); });
              if (own.length) return word(own[0].availability);
            }
            if (offers.length === 1) return word(offers[0].availability);
            if (offers.length > 1) {
              var words = offers.map(function (o) { return (word(o.availability) || "").toLowerCase(); });
              return words.every(function (w) { return w === "outofstock" || w === "soldout"; }) ? "OutOfStock" : null;
            }
            var tag = document.querySelector("meta[property='product:availability'], meta[property='og:availability'], [itemprop='availability']");
            if (tag) return word(tag.getAttribute("content") || tag.getAttribute("href"));
            if (/(^|\\.)amazon\\./.test(location.hostname)) {
              if (document.querySelector("#outOfStock")) return "OutOfStock";
              if (document.querySelector("#add-to-cart-button, #buy-now-button")) return "InStock";
            }
            return null;
            """
        return try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? String
    }

    /// The variant chosen on the page, as it shows it beside each choice (Amazon's
    /// "Style: Acai Mango"), as laterwiseShownVariant and `AmazonVariant` read it.
    @MainActor
    public static func productVariant(in view: WKWebView) async -> String? {
        let script = """
            if (!/(^|\\.)amazon\\./.test(location.hostname)) return null;
            var values = [];
            var seen = {};
            function add(dimension, node) {
              if (!node || seen[dimension]) return;
              var text = (node.textContent || "").replace(/\\s+/g, " ").trim();
              if (!text || text.length > 60) return;
              seen[dimension] = true;
              values.push(text);
            }
            var inline = document.querySelectorAll("[id^='inline-twister-expanded-dimension-text-']");
            for (var i = 0; i < inline.length && i < 12; i++) {
              add(inline[i].id.replace("inline-twister-expanded-dimension-text-", ""), inline[i]);
            }
            var rows = document.querySelectorAll("[id^='variation_']");
            for (var j = 0; j < rows.length && j < 12; j++) {
              add(rows[j].id.replace("variation_", ""), rows[j].querySelector(".selection"));
            }
            return values;
            """
        let values = try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? [String]
        return values.flatMap { list in ProductVariant.joined(list.map { Optional($0) }) }
    }

    /// The price as a picture of the page's top shows it (`PagePictureReader`): for a page
    /// whose text gave none, where the shop draws its digits as pictures (JD).
    @MainActor
    public static func pictureReading(of view: WKWebView) async -> PagePictureReader.Reading? {
        let top = CGRect(x: 0, y: 0, width: view.bounds.width, height: min(view.bounds.height, 1400))
        guard let data = await picture(of: view, rect: top, scale: 1) else { return nil }
        return await PagePictureReader.read(picture: data)
    }

    /// The price in the shop's own price element, read from a picture of it (enlarged, so
    /// small digits read well): JD's on the phone (`#main_price`, in `#priceWrap`) and on
    /// the Mac (`.product-price-panel`).
    @MainActor
    static func pictureOfPriceElement(in view: WKWebView) async -> ShownPrice? {
        let script = """
            function visible(element) {
              var box = element && element.getBoundingClientRect();
              return box && box.width > 0 && box.height > 0 ? box : null;
            }
            function boxOf(element) {
              var box = visible(element);
              return box ? [box.left, box.top, box.width, box.height] : null;
            }
            var element = document.querySelector("#main_price") || document.querySelector("#priceWrap .price")
              || document.querySelector(".product-price-panel");
            // Its parts, where the page sets them apart: the yuan, and the decimals.
            var yuan = null;
            var cents = null;
            if (!visible(element)) {
              // The phone's page today: a div.price holding the yuan in an <em> and the
              // decimals in span.price_decimals, set in JD's price font.
              element = null;
              var decimals = document.querySelectorAll(".price_decimals");
              for (var d = 0; d < decimals.length && !element; d++) {
                var holder = decimals[d].parentElement && decimals[d].parentElement.closest(".price");
                var held = visible(holder || decimals[d].parentElement);
                if (held && held.top < 1600 && held.height < 90) {
                  element = holder || decimals[d].parentElement;
                  var whole = element.querySelector("em");
                  if (visible(whole) && visible(decimals[d]) && !whole.contains(decimals[d])) {
                    yuan = whole;
                    cents = decimals[d];
                  }
                }
              }
            }
            if (!visible(element)) {
              // JD's price is what it sets in its own price font: the first such text near
              // the top, grown to the amount with its currency sign. Its characters aren't
              // digits (the font draws them as digits), so a short text in a box no bigger
              // than a price's: not a row the font is set on for its title, nor a picture
              // counter ("1/7").
              element = null;
              function amountLike(node) {
                var box = visible(node);
                var text = (node.textContent || "").replace(/\\s+/g, "");
                return box && box.top < 1600 && box.width < 400 && box.height < 90
                  && text.length > 0 && text.length <= 14 && text.indexOf("/") < 0;
              }
              var fonted = document.querySelectorAll("[style*='JDZH']");
              for (var i = 0; i < fonted.length && !element; i++) {
                if (amountLike(fonted[i])) element = fonted[i];
              }
              if (!element) {
                var all = document.querySelectorAll("span, em, i, b, strong, div");
                for (var j = 0; j < all.length && j < 4000 && !element; j++) {
                  if (/JDZH/i.test(getComputedStyle(all[j]).fontFamily || "") && amountLike(all[j])) element = all[j];
                }
              }
              for (var depth = 0; element && depth < 4; depth++) {
                var text = (element.textContent || "").replace(/\\s+/g, "");
                if (/[¥￥]/.test(text) || !element.parentElement) break;
                if ((element.parentElement.textContent || "").replace(/\\s+/g, "").length > 30) break;
                // Not grown into a picture or a row around it.
                var parentBox = visible(element.parentElement);
                if (!parentBox || parentBox.height > 90 || parentBox.width > 420) break;
                element = element.parentElement;
              }
            }
            var box = boxOf(element);
            return box ? { box: box, yuan: yuan ? boxOf(yuan) : null, decimals: cents ? boxOf(cents) : null } : null;
            """
        let boxes = try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? [String: Any]
        var found: ShownPrice?
        // The yuan and the decimals each read on their own, digits only, then put together:
        // read as one picture, what's beside them can join the digits ("1057.651").
        if let yuan = boxes?["yuan"] as? [Double], let decimals = boxes?["decimals"] as? [Double] {
            found = await splitPicturePrice(yuan: yuan, decimals: decimals, in: view)
        }
        if found == nil, let box = boxes?["box"] as? [Double] { found = await picturePrice(of: box, in: view) }
        // In yuan, whatever its small "¥" was read as ("$969").
        if found != nil { found?.currency = "CNY" }
        return found
    }

    /// A price whose yuan and decimals the page sets apart (JD's phone page): the digits
    /// of each, read from a picture of each box. Nil unless both read as digits alone.
    @MainActor
    private static func splitPicturePrice(yuan: [Double], decimals: [Double], in view: WKWebView) async -> ShownPrice? {
        guard let whole = await pictureDigits(of: yuan, in: view), let cents = await pictureDigits(of: decimals, in: view) else { return nil }
        return PagePictureReader.price(yuan: whole, decimals: cents)
    }

    /// The digits read in a picture of a box, nothing else read there but a currency sign
    /// or a decimal point.
    @MainActor
    private static func pictureDigits(of box: [Double], in view: WKWebView) async -> String? {
        guard box.count == 4, box[2] > 0, box[3] > 0 else { return nil }
        var offset = 0.0
        #if os(iOS)
        offset = view.scrollView.adjustedContentInset.top
        #endif
        let element = CGRect(x: box[0], y: box[1] + offset, width: box[2], height: box[3]).insetBy(dx: -4, dy: -6)
        let rect = element.intersection(view.bounds)
        guard !rect.isNull, rect.width > 0, rect.height > 0, let data = await picture(of: view, rect: rect, scale: 4) else {
            return nil
        }
        return PagePictureReader.digits(inLines: await PagePictureReader.recognizedLines(picture: data))
    }

    /// The price in a picture of the page's box `[left, top, width, height]` (its
    /// coordinates), enlarged so small digits read well.
    @MainActor
    private static func picturePrice(of box: [Double], in view: WKWebView) async -> ShownPrice? {
        guard box.count == 4, box[2] > 0, box[3] > 0 else { return nil }
        // The page's coordinates start below what covers the view's top (a bar); a margin
        // around the element keeps the digits in, should they be a little off.
        var offset = 0.0
        #if os(iOS)
        offset = view.scrollView.adjustedContentInset.top
        #endif
        // A small one gets a small margin: a wide one takes in the prices beside it.
        let margin = min(24, max(8, box[3] * 0.3))
        let element = CGRect(x: box[0], y: box[1] + offset, width: box[2], height: box[3]).insetBy(dx: -8, dy: -margin)
        let rect = element.intersection(view.bounds)
        guard !rect.isNull, rect.width > 0, rect.height > 0, let data = await picture(of: view, rect: rect, scale: 3) else {
            return nil
        }
        // In yuan on a Chinese shop's page, a point is always the decimal one.
        let isYuan = ProductPage.isJD(view.url) || ShopLink.isChineseMarketplace(view.url)
        return PagePictureReader.price(inElementText: await PagePictureReader.recognizedLines(picture: data), yuan: isYuan)
    }

    /// The price where the person showed Laterwise a shop's price (`PriceSpots`): its
    /// text where that says it, else a picture of it (JD's own font, digits as pictures).
    /// Nil where the page has no such element (another kind of page, or a changed one).
    @MainActor
    static func price(atSpot path: String, in view: WKWebView) async -> ShownPrice? {
        let script = """
            var element = null;
            try { element = document.querySelector(path); } catch (error) { return null; }
            if (!element) return null;
            var box = element.getBoundingClientRect();
            if (box.width === 0 || box.height === 0) return null;
            return {
              text: (element.textContent || "").replace(/\\s+/g, " ").trim(), scrambled: laterwiseScrambled(element),
              box: [box.left, box.top, box.width, box.height], parts: laterwiseParts(element)
            };
            """
        guard let found = try? await view.callAsyncJavaScript(
            scrambledScript + script, arguments: ["path": path], in: nil, contentWorld: .defaultClient
        ) as? [String: Any]
        else { return nil }
        return await price(of: found, in: view)
    }

    /// Whether an element's digits are set in JD's own price font (JDZH-Regular-Price),
    /// the element's or one inside it: then its characters aren't the digits it shows.
    static let scrambledScript = """
        function laterwiseScrambled(element) {
          var font = /JDZH/i;
          if (font.test(getComputedStyle(element).fontFamily || "")) return true;
          var inner = element.querySelectorAll("*");
          for (var i = 0; i < inner.length && i < 60; i++) {
            if (font.test(getComputedStyle(inner[i]).fontFamily || "")) return true;
          }
          return false;
        }
        // The yuan (an <em>) and the decimals (span.price_decimals) of a price JD's phone page
        // sets apart, in or around the element: their boxes, or null.
        function laterwiseParts(element) {
          function boxOf(node) {
            var box = node && node.getBoundingClientRect();
            return box && box.width > 0 && box.height > 0 ? [box.left, box.top, box.width, box.height] : null;
          }
          var holder = null;
          for (var node = element, up = 0; node && up < 4 && !holder; node = node.parentElement, up++) {
            if ((node.textContent || "").replace(/\\s+/g, "").length > 30) break;
            if (node.querySelector && node.querySelector(".price_decimals")) holder = node;
          }
          if (!holder) return null;
          var decimals = holder.querySelector(".price_decimals");
          var whole = holder.querySelector("em");
          if (!decimals || !whole || whole.contains(decimals) || decimals.contains(whole)) return null;
          var yuan = boxOf(whole);
          var cents = boxOf(decimals);
          return yuan && cents ? [yuan, cents] : null;
        }

        """

    /// An element's price, from what a script found of it (`{text, scrambled, box}`): its
    /// text, unless that can't be trusted for digits (JD's price font, "?" for a digit
    /// drawn as a picture); then a picture of the element. JD's prices are in yuan,
    /// whatever its small "¥" was read as in a picture ("$969").
    @MainActor
    private static func price(of found: [String: Any], in view: WKWebView) async -> ShownPrice? {
        var read: ShownPrice?
        // Its yuan and decimals set apart (JD's phone page): each read on its own.
        if let parts = found["parts"] as? [[Double]], parts.count == 2,
           let split = await splitPicturePrice(yuan: parts[0], decimals: parts[1], in: view) {
            return split
        }
        if let text = found["text"] as? String, found["scrambled"] as? Bool != true,
           !text.contains(where: { "?？\u{FFFD}".contains($0) }) {
            read = ShownPrice(script: ["price": text, "source": "selector"])
        }
        if read == nil, let box = found["box"] as? [Double] {
            read = await picturePrice(of: box, in: view)
        }
        if read != nil, ProductPage.isJD(view.url) { read?.currency = "CNY" }
        return read
    }

    /// A price the person tapped on the page, and where it is, to look there first next
    /// time (`PriceSpots`).
    struct PickedPrice {
        var price: ShownPrice?
        var host: String?
        var path: String?
    }

    /// Waits for the person to tap the price on the page, and reads it. The tap is the
    /// page's no more: it doesn't follow a link or open a menu. The element tapped grows
    /// to the smallest one holding a whole amount ("1820" → "¥1820.50"), is outlined for
    /// a moment, and its path is kept when it finds that element alone on the page.
    @MainActor
    static func pickPrice(in view: WKWebView) async -> PickedPrice? {
        let script = """
            return await new Promise(function (resolve) {
              if (window.__laterwisePick) window.__laterwisePick(null);
              var money = /(US\\$|C\\$|A\\$|HK\\$|S\\$|\\$|€|£|¥|￥|₩|₹|RMB)\\s?\\d|\\d\\s?(€|元|円)/;
              function clean(text) { return (text || "").replace(/\\s+/g, " ").trim(); }
              // Class names a shop writes, not ones its build tools make up ("tLYIg_Ju").
              function lasting(name) { return /^[a-z][a-z0-9]*([-_][a-z0-9]+)*$/.test(name); }
              function pathTo(element) {
                var parts = [];
                for (var node = element; node && node.nodeType === 1 && parts.length < 6; node = node.parentElement) {
                  if (node.id && /^[A-Za-z][\\w-]*$/.test(node.id) && document.querySelectorAll("#" + node.id).length === 1) {
                    parts.unshift("#" + node.id);
                    break;
                  }
                  var part = node.tagName.toLowerCase();
                  var classes = Array.prototype.filter.call(node.classList, lasting).slice(0, 3);
                  if (classes.length) part += "." + classes.join(".");
                  parts.unshift(part);
                  if (node === document.body) break;
                }
                var path = parts.join(" > ");
                try { return document.querySelector(path) === element ? path : null; } catch (error) { return null; }
              }
              // Where a touch began: one that moved was a scroll, not a tap.
              var start = null;
              function onStart(event) {
                var touch = event.touches && event.touches[0];
                start = touch ? [touch.clientX, touch.clientY] : null;
              }
              function finish(result) {
                window.removeEventListener("touchstart", onStart, true);
                window.removeEventListener("touchend", onTap, true);
                window.removeEventListener("click", onTap, true);
                window.__laterwisePick = null;
                resolve(result);
              }
              function onTap(event) {
                var touch = event.changedTouches && event.changedTouches[0];
                if (touch && start && Math.abs(touch.clientX - start[0]) + Math.abs(touch.clientY - start[1]) > 12) return;
                event.preventDefault();
                event.stopPropagation();
                event.stopImmediatePropagation();
                var target = touch ? document.elementFromPoint(touch.clientX, touch.clientY) : event.target;
                var chosen = null;
                for (var node = target, depth = 0; node && node.nodeType === 1 && depth < 5; node = node.parentElement, depth++) {
                  var text = clean(node.textContent);
                  if (text.length > 40) break;
                  // JD's price font: characters that aren't digits, drawn as digits. The
                  // whole price (its .price, the yuan and the jiao) where it has one.
                  if (laterwiseScrambled(node)) {
                    var whole = node.closest(".price");
                    var wholeBox = whole && whole.getBoundingClientRect();
                    chosen = wholeBox && wholeBox.height > 0 && wholeBox.height < 90 && clean(whole.textContent).length <= 40 ? whole : node;
                    break;
                  }
                  if (!/\\d/.test(text)) continue;
                  if (money.test(text)) { chosen = node; break; }
                  if (!chosen) chosen = node;
                }
                if (!chosen) { finish({ text: null }); return; }
                var box = chosen.getBoundingClientRect();
                var outline = chosen.style.outline;
                chosen.style.outline = "3px solid rgba(250, 107, 97, 0.9)";
                setTimeout(function () { chosen.style.outline = outline; }, 1200);
                finish({
                  text: clean(chosen.textContent), scrambled: laterwiseScrambled(chosen),
                  box: [box.left, box.top, box.width, box.height], path: pathTo(chosen)
                });
              }
              window.__laterwisePick = finish;
              window.addEventListener("touchstart", onStart, { capture: true, passive: true });
              window.addEventListener("touchend", onTap, true);
              window.addEventListener("click", onTap, true);
            });
            """
        let result = try? await view.callAsyncJavaScript(scrambledScript + script, arguments: [:], in: nil, contentWorld: .defaultClient)
        guard let found = result as? [String: Any] else { return nil }
        return PickedPrice(price: await price(of: found, in: view), host: view.url?.host(), path: found["path"] as? String)
    }

    /// Stops waiting for a tap on the page.
    @MainActor
    static func cancelPick(in view: WKWebView) {
        view.evaluateJavaScript("if (window.__laterwisePick) window.__laterwisePick(null);", in: nil, in: .defaultClient) { _ in }
    }

    /// A picture of part of the page as it shows it, `scale` times its size: PNG data.
    @MainActor
    private static func picture(of view: WKWebView, rect: CGRect, scale: CGFloat) async -> Data? {
        guard rect.width > 0, rect.height > 0 else { return nil }
        let configuration = WKSnapshotConfiguration()
        configuration.rect = rect
        configuration.snapshotWidth = NSNumber(value: Double(rect.width * scale))
        guard let image = try? await view.takeSnapshot(configuration: configuration) else { return nil }
        #if os(iOS)
        return image.pngData()
        #else
        guard let tiff = image.tiffRepresentation else { return nil }
        return NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        #endif
    }

    /// JD's desktop price panel (the Mac's JD page).
    struct JDPricePanel {
        var price: ShownPrice?
    }

    /// JD's desktop price panel, nil on a page without one: the price shown large
    /// (`.product-price--value`) is the price, as on the phone: after the national
    /// subsidy where the panel says so ("国补领后"), the full price set small and gray
    /// beside it. Its text, or a picture of it where the text is in JD's price font.
    @MainActor
    static func jdPricePanel(in view: WKWebView) async -> JDPricePanel? {
        let script = """
            var panel = document.querySelector(".product-price-panel");
            if (!panel) return null;
            var element = panel.querySelector("[class*='product-price--value']") || panel.querySelector("[class*='product-price--gray']");
            var box = element && element.getBoundingClientRect();
            if (!box || box.width === 0 || box.height === 0) return {};
            return {
              text: (element.textContent || "").replace(/\\s+/g, " ").trim(), scrambled: laterwiseScrambled(element),
              box: [box.left, box.top, box.width, box.height], parts: laterwiseParts(element)
            };
            """
        guard let found = try? await view.callAsyncJavaScript(scrambledScript + script, arguments: [:], in: nil, contentWorld: .defaultClient)
            as? [String: Any]
        else { return nil }
        guard !found.isEmpty else { return JDPricePanel(price: nil) }
        return JDPricePanel(price: await price(of: found, in: view))
    }

    /// The price before the subsidy or discount `price` is after, as the page shows it
    /// beside, small and gray or struck through: JD's Mac panel (`.product-price--gray`),
    /// the other amount in a shop's price box (Temu's `#goods_price`), or a shop's old
    /// price (Costco's `Text_promo-original-price`). Only one above the price, and not
    /// absurdly so.
    @MainActor
    public static func fullPrice(in view: WKWebView, above price: Double?) async -> Double? {
        guard let price else { return nil }
        if ProductPage.isJD(view.url) {
            let script = """
                var panel = document.querySelector(".product-price-panel");
                var element = panel && panel.querySelector("[class*='product-price--gray']");
                var box = element && element.getBoundingClientRect();
                if (!box || box.width === 0 || box.height === 0) return null;
                return {
                  text: (element.textContent || "").replace(/\\s+/g, " ").trim(), scrambled: laterwiseScrambled(element),
                  box: [box.left, box.top, box.width, box.height]
                };
                """
            guard let found = try? await view.callAsyncJavaScript(scrambledScript + script, arguments: [:], in: nil, contentWorld: .defaultClient)
                as? [String: Any],
                let full = await self.price(of: found, in: view)?.price, full > price + 0.005, full < price * 3
            else { return nil }
            return full
        }
        // Each amount alone in the box, the one paid now among them; or Costco's old
        // price, when it's reduced (Text_promo-original-price).
        let script = """
            // An amount said once or twice (a copy for screen readers: "$29.96$29.96").
            var each = /(?:US\\$|C\\$|A\\$|HK\\$|S\\$|NT\\$|R\\$|\\$|€|£|¥|￥|₩|₹|RMB)\\s?\\d(?:[\\d.,]*\\d)?|\\d(?:[\\d.,]*\\d)?\\s?(?:€|元|円)/g;
            var amounts = [];
            var box = document.querySelector("#goods_price");
            var parts = box ? Array.prototype.slice.call(box.querySelectorAll("*")) : [];
            var original = document.querySelector("[data-testid*='promo-original-price'], [class*='promo-original-price']");
            if (original) parts.push(original);
            // Best Buy's price before its saving, said with words ("Comp. Value: $299.99"): its first amount.
            var regular = document.querySelector("[data-testid='price-block-regular-price']");
            var regularAmount = regular ? (regular.textContent || "").replace(/\\s+/g, " ").match(each) : null;
            if (regularAmount) amounts.push(regularAmount[0]);
            for (var i = 0; i < parts.length && i < 300; i++) {
              var text = (parts[i].textContent || "").replace(/\\s+/g, " ").trim();
              var found = text.length <= 40 ? text.match(each) : null;
              if (!found) continue;
              var same = found.every(function (amount) { return amount.replace(/\\s/g, "") === found[0].replace(/\\s/g, ""); });
              if (same) amounts.push(found[0]);
            }
            return amounts;
            """
        let amounts = (try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? [String]) ?? []
        return amounts
            .compactMap { ShownPrice(script: ["price": $0, "source": "selector"])?.price }
            .filter { $0 > price + 0.005 && $0 < price * 3 }
            .max()
    }

    /// The page's words, for a price it labels as after a subsidy or a coupon.
    @MainActor
    public static func deal(in view: WKWebView, below regular: Double?) async -> ProductFields.Deal? {
        // JD's Mac page: its panel's price is already the one after the subsidy, and the
        // page's other labelled prices are other products' ("¥22949.00国补领后价").
        if ProductPage.isJD(view.url) {
            let hasPanel = try? await view.callAsyncJavaScript(
                "return !!document.querySelector('.product-price-panel');", arguments: [:], in: nil, contentWorld: .defaultClient
            ) as? Bool
            if hasPanel == true { return nil }
        }
        let text = try? await view.callAsyncJavaScript(
            "return document.body ? document.body.innerText.slice(0, 30000) : null;", arguments: [:], in: nil, contentWorld: .defaultClient
        ) as? String
        return text.flatMap { PriceText.deal(in: $0, below: regular) }
    }
}

/// An item's shop page sheet, hosted at the window's root (`RowSheets`): from a section
/// of the item's list, it was presented again on every redraw of the list.
struct ShopPageRequest: Identifiable {
    let item: ItemRecord
    let url: URL
    var id: String { item.id }
}

/// The shop's page inside Laterwise, for when reading it out of sight isn't enough: the
/// shop wants to check you're a person, or shows the price only once you pick a size or
/// sign in. The person deals with the page; Laterwise fills in the price it shows, and
/// the person saves it as it is or as they'd pay it (their coupon, or a price the page
/// draws as a picture, as JD does). Nothing is saved without Save.
struct ShopPageSheet: View {
    let item: ItemRecord
    let url: URL
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    /// Made once the sheet is up: one page (and one web process) per sheet, not per redraw.
    @State private var page: ShopPage?
    @State private var priceText = ""
    /// Typed or picked by the person: what the page shows later no longer replaces it.
    @State private var typedByPerson = false
    @FocusState private var isEditingPrice: Bool
    /// Waiting for the person to tap the price on the page.
    @State private var isPicking = false
    @State private var picked: PickOutcome?
    /// Where the tapped price was: remembered for the shop on Save (`PriceSpots`).
    @State private var pickedSpot: (host: String, path: String)?

    private enum PickOutcome { case read, missed }
    @Environment(\.openURL) private var openURL

    /// In Safari itself: a shop link opened plainly would open the shop's own app.
    private func openInSafari() {
        #if os(iOS)
        let safari = URL(string: "x-safari-" + url.absoluteString) ?? url
        #else
        let safari = url
        #endif
        openURL(safari)
    }

    private var currency: String? { page?.price?.currency ?? item.typedFields?.product?.currency }
    private var price: Double? { ProductPriceSection.parse(priceText).flatMap { $0 > 0 ? $0 : nil } }

    var body: some View {
        NavigationStack {
            Group {
                if let page, page.isBlocked, page.price == nil {
                    // Turned away (Best Buy drops an app's connection): Safari is the way.
                    ContentUnavailableView {
                        Label("This Shop Doesn't Let Apps In", systemImage: "hand.raised")
                    } description: {
                        Text("\(url.host() ?? "The shop") doesn't let apps open its pages. Open it in Safari, then share it to Laterwise: the price is read from the page you see there.")
                    } actions: {
                        Button("Open in Safari", systemImage: "safari") { openInSafari() }
                            .buttonStyle(.borderedProminent)
                        Button("Try Again") { page.retry() }
                    }
                } else if let page {
                    ShopWebView(view: page.view)
                } else {
                    Color.clear
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                status
            }
            .navigationTitle(url.host() ?? "")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(price == nil)
                }
            }
        }
        .sheet(isPresented: Binding(get: { page?.popup != nil }, set: { if !$0 { page?.closePopup() } })) {
            if let popup = page?.popup {
                NavigationStack {
                    ShopWebView(view: popup)
                        .navigationTitle(popup.url?.host() ?? "")
                        #if os(iOS)
                        .navigationBarTitleDisplayMode(.inline)
                        #endif
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Close") { page?.closePopup() }
                            }
                        }
                }
                #if os(macOS)
                .frame(minWidth: 520, minHeight: 640)
                #endif
            }
        }
        .onChange(of: page?.price) { _, shown in
            if let shown, !typedByPerson { priceText = ProductPriceSection.text(for: shown.price) }
        }
        .onChange(of: isEditingPrice) { _, editing in
            if editing { typedByPerson = true }
        }
        .onDisappear {
            if isPicking, let page { ShopBrowser.cancelPick(in: page.view) }
            // A sign-in on the page is kept for the next time.
            Task { await ShopSession.save() }
        }
        .task {
            let page = page ?? ShopPage()
            self.page = page
            // Signed in before: still signed in (`ShopSession`).
            await ShopSession.restore()
            page.load(url)
            await page.watch()
        }
        #if os(macOS)
        .frame(minWidth: 900, minHeight: 700)
        #endif
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if isPicking {
                    Image(systemName: "hand.tap.fill").foregroundStyle(.tint)
                    Text("Tap the price on the page.")
                } else if picked == .read {
                    Image(systemName: "hand.tap.fill").foregroundStyle(.green)
                    Text("Picked from the page. Save, and Laterwise looks there first on this shop's pages.")
                } else if picked == .missed {
                    Image(systemName: "exclamationmark.circle").foregroundStyle(.orange)
                    Text("Couldn't read a price there. Tap the price itself, or type it.")
                } else if page?.isBlocked == true, page?.price == nil {
                    // Why, and Open in Safari, fill the page above.
                    Image(systemName: "hand.raised.fill").foregroundStyle(.orange)
                    Text("Or type the price you see in Safari here.")
                } else if page?.price != nil {
                    Image(systemName: "tag.fill").foregroundStyle(.green)
                    Text("Read on this page. Pick a size or color first if the price depends on it; change it to what you'd pay.")
                } else if ShopLink.isChineseMarketplace(url) {
                    // Taobao, JD, Pinduoduo show prices only to people signed in: here, on
                    // their page, as in their app.
                    ProgressView().controlSize(.small)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Sign in on the page if the shop asks. The price is read as soon as the page shows it; Save keeps it.")
                        if ShopLink.sharesItsLogo(url) {
                            // Pinduoduo keeps one sign-in per phone: its app's, or this one.
                            Text("Pinduoduo keeps you signed in in one place on a phone: signing in here may sign you out of its app. You can instead take a screenshot of the item in its app and read the price from it in the item.")
                        }
                    }
                } else {
                    ProgressView().controlSize(.small)
                    Text("Looking for the price… If the shop asks whether you're a person, answer it here. You can also type the price you see.")
                }
                Spacer(minLength: 0)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                LabeledContent {
                    HStack(spacing: 4) {
                        TextField("None", text: $priceText)
                            .multilineTextAlignment(.trailing)
                            .focused($isEditingPrice)
                            .onSubmit { if price != nil { save() } }
                            #if os(iOS)
                            .keyboardType(.decimalPad)
                            #endif
                        if let currency {
                            Text(ProductPriceSection.symbol(for: currency)).foregroundStyle(.secondary)
                        }
                    }
                    .font(.title3.weight(.semibold))
                } label: {
                    Text("Price")
                }
                Button {
                    togglePicking()
                } label: {
                    Label(isPicking ? "Stop Picking" : "Pick on Page", systemImage: "hand.tap")
                        .labelStyle(.titleAndIcon)
                        .lineLimit(1)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .fixedSize()
                .disabled(page == nil)
                .help(Text("Tap the price on the page to use it"))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    /// Waits for a tap on the price on the page, or stops waiting.
    private func togglePicking() {
        guard let page else { return }
        if isPicking {
            ShopBrowser.cancelPick(in: page.view)
            return
        }
        isPicking = true
        picked = nil
        isEditingPrice = false
        Task {
            let found = await ShopBrowser.pickPrice(in: page.view)
            isPicking = false
            // Stopped before a tap: nothing to say.
            guard let found else { return }
            guard let price = found.price else {
                picked = .missed
                return
            }
            priceText = ProductPriceSection.text(for: price.price)
            typedByPerson = true
            picked = .read
            if let host = found.host, let path = found.path { pickedSpot = (host, path) }
        }
    }

    private func save() {
        guard let price else { return }
        // Where the person tapped the price: looked at first on this shop's pages.
        if let pickedSpot { PriceSpots().remember(pickedSpot.path, forHost: pickedSpot.host) }
        let (items, id, currency) = (services.items, item.id, currency)
        let (description, name, text, image, store) = (page?.description, page?.name, page?.text, page?.image, page?.store)
        let variant = page?.variant
        let refresh = services.refresh
        // A deal below the price saved (the person may have typed theirs).
        let deal = page?.deal.flatMap { $0.price < price - 0.005 ? $0 : nil }
        let full = page?.fullPrice.flatMap { $0 > price + 0.005 ? $0 : nil }
        performEdit {
            // Seen, and saved, by the person: theirs.
            _ = try await items.recordPrice(price, currency: currency, origin: .user, forItem: id)
            try await items.recordDeal(deal, forItem: id)
            try await items.recordFullPrice(full, forItem: id)
            // What was kept of a page standing in for this one (the shop's home page)
            // gives way to this one's words, understood again once named.
            var replaced = false
            if let text { replaced = try await items.replaceStandInPage(text, name: name, forItem: id) }
            // Signed in, the page may name and describe the product as it didn't before.
            if let name { try await items.fillProductName(name, forItem: id) }
            if let description { try await items.fillPageDescription(description, forItem: id) }
            if let image { try await items.fillImage(image, forItem: id) }
            if let store { try await items.fillStore(store, forItem: id) }
            if let variant { try await items.fillVariant(variant, forItem: id) }
            if replaced { await refresh() }
        }
        dismiss()
    }
}

/// A shop's page and the price it shows, read every second or so.
@MainActor
@Observable
final class ShopPage {
    @ObservationIgnored let view: WKWebView
    private(set) var price: ShownPrice?
    @ObservationIgnored private(set) var description: String?
    @ObservationIgnored private(set) var name: String?
    @ObservationIgnored private(set) var deal: ProductFields.Deal?
    @ObservationIgnored private(set) var fullPrice: Double?
    /// The product's picture, for an item saved without one (`fillImage`).
    @ObservationIgnored private(set) var image: String?
    /// The seller's shop on a marketplace (`fillStore`).
    @ObservationIgnored private(set) var store: String?
    /// The variant chosen on the page (`fillVariant`).
    @ObservationIgnored private(set) var variant: String?
    /// The page's words, for an item whose words were another page's (`replaceStandInPage`).
    @ObservationIgnored private(set) var text: String?
    /// The shop's bot protection turned this browser away (Akamai's "Access Denied" at
    /// Next, a dropped connection at Best Buy), even as WebKit's own: Safari, which it
    /// lets in, is the way to the page.
    private(set) var isBlocked = false
    /// A window the page opened: a sign-in with Google, Apple or another account, shown
    /// over the page until it closes itself (or the person closes it).
    private(set) var popup: WKWebView?
    @ObservationIgnored private let failures = LoadFailures()
    @ObservationIgnored private let windows = Windows()
    /// Loads tried again after the shop turned the page away.
    @ObservationIgnored private var attempts = 0
    @ObservationIgnored private var url: URL?
    /// The page that sent the person to sign in, to come back to after.
    @ObservationIgnored private var beforeSignIn: URL?
    /// Pages whose "Continue in browser" was tapped, and how often.
    @ObservationIgnored private var continuedOn: [String: Int] = [:]

    init() {
        view = WKWebView(frame: .zero, configuration: ShopBrowser.configuration())
        view.customUserAgent = ShopBrowser.userAgent
        #if DEBUG
        // Safari's Web Inspector (Develop menu) can show the shop's page as Laterwise got it.
        view.isInspectable = true
        #endif
        view.allowsBackForwardNavigationGestures = true
        view.navigationDelegate = failures
        view.uiDelegate = windows
        windows.page = self
    }

    func closePopup() {
        popup?.stopLoading()
        popup = nil
    }

    /// New windows the page asks for. A link to open in a new tab opens here, in place;
    /// a window a script opens (a sign-in with Google or Apple, which tells the page when
    /// it's done) opens over it, with the page's own settings, as Safari's would.
    @MainActor
    private final class Windows: NSObject, WKUIDelegate {
        weak var page: ShopPage?

        func webView(
            _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard navigationAction.targetFrame == nil else { return nil }
            if navigationAction.navigationType == .linkActivated || page == nil {
                webView.load(navigationAction.request)
                return nil
            }
            let popup = WKWebView(frame: .zero, configuration: configuration)
            popup.customUserAgent = ShopBrowser.userAgent
            popup.uiDelegate = self
            #if DEBUG
            popup.isInspectable = true
            #endif
            page?.popup = popup
            return popup
        }

        func webViewDidClose(_ webView: WKWebView) {
            if webView === page?.popup { page?.popup = nil }
        }
    }

    /// Notes a page that didn't load at all (a connection the shop dropped).
    @MainActor
    private final class LoadFailures: NSObject, WKNavigationDelegate {
        var failed = false

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            failed = false
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            if !ShopBrowser.isQuietFailure(error) { failed = true }
        }

        /// A link to the shop's own app ("bestbuy://…", from a banner urging it) isn't for a
        /// browser: not followed, and not taken for the shop turning the page away.
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            ShopBrowser.isWebAddress(navigationAction.request.url) ? .allow : .cancel
        }
    }

    /// Turned away: once more as it was (a connection dropped once may not be again),
    /// then as WebKit itself (some shops refuse a browser whose name and make don't
    /// agree), then it's Safari's.
    private func checkBlocked() {
        guard failures.failed || PageText.isBlockPage(title: view.title) else { return }
        guard let url, attempts < ShopBrowser.loadTries - 1 else {
            isBlocked = true
            return
        }
        attempts += 1
        failures.failed = false
        // As Safari, then as WebKit itself (some shops refuse a browser whose name and make
        // don't agree), in turn.
        view.customUserAgent = attempts.isMultiple(of: 2) ? nil : ShopBrowser.userAgent
        view.load(URLRequest(url: url))
    }

    /// The page tried again from the start, as the person asked.
    func retry() {
        guard let url else { return }
        attempts = 0
        isBlocked = false
        failures.failed = false
        view.customUserAgent = ShopBrowser.userAgent
        view.load(URLRequest(url: url))
    }

    func load(_ url: URL) {
        guard view.url == nil else { return }
        self.url = url
        view.load(URLRequest(url: url))
    }

    func watch() async {
        var tick = 0
        var followed: URL?
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            tick += 1
            // A page urging the shop's app (Best Buy's "Get it home, grab the app", or a
            // banner over the product): its "Continue in browser", as the person would tap
            // it, before anything else. Such a page isn't the shop turning Laterwise away.
            let address = view.url?.absoluteString ?? ""
            if continuedOn[address, default: 0] < ShopBrowser.continueTries, await ShopBrowser.continueInBrowser(in: view) {
                continuedOn[address, default: 0] += 1
                failures.failed = false
                isBlocked = false
                continue
            }
            if !isBlocked { checkBlocked() }
            // Signed in on the page: kept now, should Laterwise be closed before the sheet is.
            if tick % 8 == 0 { await ShopSession.save() }
            // Sent to a page urging the shop's app (JD's): the product's own page instead.
            if let product = ProductPage.productLink(behind: view.url), product != followed {
                followed = product
                view.load(URLRequest(url: product))
                continue
            }
            // Signed in, the shop may land on its home page (JD's) rather than the product:
            // back to the page that asked for the sign-in.
            if PageText.isSignInPage(view.url) || PageText.isGate(title: view.title) {
                if beforeSignIn == nil { beforeSignIn = view.backForwardList.backItem?.url ?? url }
            } else if let product = beforeSignIn, popup == nil {
                beforeSignIn = nil
                if let current = view.url, current.path() != product.path() {
                    view.load(URLRequest(url: product))
                    continue
                }
            }
            // A Chinese marketplace asking to sign in first (JD's "¥9??9"): no price yet.
            if ShopLink.isChineseMarketplace(view.url), await ShopBrowser.asksToSignIn(in: view) {
                price = nil
                continue
            }
            if let found = await ShopBrowser.price(in: view) {
                price = found
            } else if tick % 3 == 0, !ProductPage.isJD(view.url), let reading = await ShopBrowser.pictureReading(of: view),
                      let found = reading.price {
                // None in the page's text (JD draws some prices as pictures): what the
                // person sees, read from a picture of it every few seconds.
                price = found
            }
            // Also where the price is a picture (JD): the page's name and description
            // once the person has signed in, and a price it labels as after a subsidy.
            description = await ShopBrowser.description(in: view) ?? description
            name = await ShopBrowser.productName(in: view) ?? name
            deal = await ShopBrowser.deal(in: view, below: price?.price)
            fullPrice = await ShopBrowser.fullPrice(in: view, above: price?.price)
            if tick % 4 == 1 || text == nil { text = await ShopBrowser.pageText(in: view) ?? text }
            if image == nil, !PageText.isGate(title: view.title) { image = await ShopBrowser.productImage(in: view) }
            if store == nil, !PageText.isGate(title: view.title) { store = await ShopBrowser.shopName(in: view) }
            variant = await ShopBrowser.productVariant(in: view) ?? variant
        }
    }
}

#if os(macOS)
struct ShopWebView: NSViewRepresentable {
    let view: WKWebView
    func makeNSView(context: Context) -> WKWebView { view }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#else
struct ShopWebView: UIViewRepresentable {
    let view: WKWebView
    func makeUIView(context: Context) -> WKWebView { view }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#endif
