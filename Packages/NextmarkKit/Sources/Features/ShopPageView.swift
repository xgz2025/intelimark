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
        "Mozilla/5.0 (iPhone; CPU iPhone OS 18_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.6 Mobile/15E148 Safari/604.1"
        #else
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.6 Safari/605.1.15"
        #endif
    }

    /// A page's configuration: the app's web data, media only on request.
    @MainActor
    public static func configuration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        return configuration
    }

    /// The price the page shows now, if any.
    @MainActor
    public static func price(in view: WKWebView) async -> ShownPrice? {
        // JD sets its price's digits in a font of its own (JDZH-Regular-Price): the
        // characters in the page aren't the digits it shows. A picture of its price is.
        if ProductPage.isJD(view.url) { return await pictureOfPriceElement(in: view) }
        guard let script else { return nil }
        // In Laterwise's own script world: the page's scripts can't see or change it.
        let result = try? await view.callAsyncJavaScript(
            script + "\nreturn laterwisePrice();", arguments: [:], in: nil, contentWorld: .defaultClient
        )
        return result.flatMap { ShownPrice(script: $0) }
    }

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
        return text.flatMap(TypedFields.describing)
    }

    /// The product's name as the page shows it: its title tags, its headline, or the
    /// element shops name their goods with; never the shop's own name.
    @MainActor
    public static func productName(in view: WKWebView) async -> String? {
        let script = """
            var shopOnly = /^(拼多多|拼多多商城|淘宝|淘宝网|手机淘宝|天猫|京东|商品详情页?|宝贝详情|登录)$/;
            function name(text) {
              text = (text || "").replace(/\\s+/g, " ").trim();
              return text.length >= 6 && text.length <= 160 && !shopOnly.test(text) ? text : null;
            }
            var og = document.querySelector("meta[property='og:title']");
            var found = og && name(og.getAttribute("content"));
            if (found) return found;
            // Pinduoduo's class names change with each build; its name is the text one may select.
            var selectors = ["h1", "span.enable-select", "[class*='goods-name']", "[class*='goodsName']", "[class*='goods_name']",
              "[class*='goods-title']", "[class*='goodsTitle']", "[class*='item-title']", "[class*='itemTitle']",
              "[class*='ItemTitle']", "[class*='product-name']", "[class*='productName']", "[class*='mainTitle']",
              "[class*='MainTitle']"];
            for (var i = 0; i < selectors.length; i++) {
              var nodes = document.querySelectorAll(selectors[i]);
              for (var j = 0; j < nodes.length && j < 10; j++) {
                if (nodes[j].children.length > 6) continue;
                var rect = nodes[j].getBoundingClientRect();
                if (rect.width === 0 || rect.height === 0) continue;
                found = name(nodes[j].textContent);
                if (found && found.length >= 8) return found;
              }
            }
            return name(document.title);
            """
        let text = try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? String
        return text.flatMap { PageText.namesOnlyTheShop($0) ? nil : ProductName.cleaned($0) }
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
            var element = document.querySelector("#main_price, #priceWrap, .product-price-panel");
            if (!element) return null;
            var box = element.getBoundingClientRect();
            return box.width > 0 && box.height > 0 ? [box.left, box.top, box.width, box.height] : null;
            """
        guard let box = try? await view.callAsyncJavaScript(script, arguments: [:], in: nil, contentWorld: .defaultClient) as? [Double],
              box.count == 4
        else { return nil }
        // The page's coordinates start below what covers the view's top (a bar); a margin
        // around the element keeps the digits in, should they be a little off.
        var offset = 0.0
        #if os(iOS)
        offset = view.scrollView.adjustedContentInset.top
        #endif
        let element = CGRect(x: box[0], y: box[1] + offset, width: box[2], height: box[3]).insetBy(dx: -8, dy: -24)
        let rect = element.intersection(view.bounds)
        guard !rect.isNull, rect.width > 0, rect.height > 0, let data = await picture(of: view, rect: rect, scale: 3) else {
            return nil
        }
        return await PagePictureReader.readPrice(picture: data)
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

    /// The page's words, for a price it labels as after a subsidy or a coupon.
    @MainActor
    public static func deal(in view: WKWebView, below regular: Double?) async -> ProductFields.Deal? {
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
    /// Typed by the person: what the page shows later no longer replaces it.
    @State private var typedByPerson = false
    @FocusState private var isEditingPrice: Bool

    private var currency: String? { page?.price?.currency ?? item.typedFields?.product?.currency }
    private var price: Double? { ProductPriceSection.parse(priceText).flatMap { $0 > 0 ? $0 : nil } }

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
        .onChange(of: page?.price) { _, shown in
            if let shown, !typedByPerson { priceText = ProductPriceSection.text(for: shown.price) }
        }
        .onChange(of: isEditingPrice) { _, editing in
            if editing { typedByPerson = true }
        }
        .task {
            let page = page ?? ShopPage()
            self.page = page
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
                if page?.price != nil {
                    Image(systemName: "tag.fill").foregroundStyle(.green)
                    Text("Read on this page. Pick a size or color first if the price depends on it; change it to what you'd pay.")
                } else {
                    ProgressView().controlSize(.small)
                    Text("Looking for the price… If the shop asks whether you're a person, answer it here. You can also type the price you see.")
                }
                Spacer(minLength: 0)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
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
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func save() {
        guard let price else { return }
        let (items, id, currency) = (services.items, item.id, currency)
        let (description, name) = (page?.description, page?.name)
        // A deal below the price saved (the person may have typed theirs).
        let deal = page?.deal.flatMap { $0.price < price - 0.005 ? $0 : nil }
        performEdit {
            // Seen, and saved, by the person: theirs.
            _ = try await items.recordPrice(price, currency: currency, origin: .user, forItem: id)
            try await items.recordDeal(deal, forItem: id)
            // Signed in, the page may name and describe the product as it didn't before.
            if let name { try await items.fillProductName(name, forItem: id) }
            if let description { try await items.fillPageDescription(description, forItem: id) }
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

    init() {
        view = WKWebView(frame: .zero, configuration: ShopBrowser.configuration())
        view.customUserAgent = ShopBrowser.userAgent
        view.allowsBackForwardNavigationGestures = true
    }

    func load(_ url: URL) {
        guard view.url == nil else { return }
        view.load(URLRequest(url: url))
    }

    func watch() async {
        var tick = 0
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            tick += 1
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
        }
    }
}

#if os(macOS)
private struct ShopWebView: NSViewRepresentable {
    let view: WKWebView
    func makeNSView(context: Context) -> WKWebView { view }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#else
private struct ShopWebView: UIViewRepresentable {
    let view: WKWebView
    func makeUIView(context: Context) -> WKWebView { view }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#endif
