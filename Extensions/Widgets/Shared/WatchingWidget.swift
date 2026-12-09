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
import WidgetKit
import ImageIO
import Model

/// The Watching widget (Docs/release_1.1.0.md §5.12): watched products, their prices and
/// what changed, those at or under their target or back in stock first. It reads the
/// snapshot the app writes after each price check; it never opens the database.
struct WatchingEntry: TimelineEntry {
    let date: Date
    let snapshot: WatchingSnapshot
}

struct WatchingProvider: TimelineProvider {
    func placeholder(in context: Context) -> WatchingEntry {
        WatchingEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (WatchingEntry) -> Void) {
        completion(entry(isPreview: context.isPreview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchingEntry>) -> Void) {
        // The app asks for a reload after each check; this keeps "Back in Stock" from staying
        // on past its week.
        let refresh = Calendar.current.date(byAdding: .hour, value: 2, to: .now) ?? .now
        completion(Timeline(entries: [entry(isPreview: false)], policy: .after(refresh)))
    }

    private func entry(isPreview: Bool) -> WatchingEntry {
        let snapshot: WatchingSnapshot = isPreview
            ? .placeholder
            : WatchingSnapshot.load() ?? WatchingSnapshot(generatedAt: .now, isPro: false, products: [])
        return WatchingEntry(date: .now, snapshot: snapshot)
    }
}

struct WatchingWidgetView: View {
    let entry: WatchingEntry
    @Environment(\.widgetFamily) private var family

    private var products: [WatchingSnapshot.Product] {
        entry.snapshot.ordered(at: entry.date)
    }

    var body: some View {
        if !entry.snapshot.isPro {
            unlock
                .widgetURL(WidgetLink.pro.url)
        } else {
            switch family {
            #if os(iOS)
            case .accessoryInline:
                inline
            case .accessoryRectangular:
                rectangular
            #endif
            case .systemSmall:
                small
            default:
                list(count: family == .systemLarge ? 6 : 3)
            }
        }
    }

    // MARK: Home Screen and desktop

    private var header: some View {
        Label("Watching", systemImage: "eye")
            .font(.caption.bold())
            .foregroundStyle(.secondary)
            // In the person's tint, where the Home Screen is tinted or clear.
            .widgetAccentable()
    }

    @ViewBuilder
    private var small: some View {
        if let product = products.first {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    WatchingPicture(name: product.picture, size: 44)
                    Spacer(minLength: 0)
                    if products.count > 1 {
                        Text(verbatim: "+\(products.count - 1)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Text(product.name)
                    .font(.caption.weight(.semibold))
                    .lineLimit(2)
                if let price = product.price {
                    Text(price)
                        .font(.title3.bold().monospacedDigit())
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }
                WatchingStatus(product: product, date: entry.date)
                    .font(.caption2.weight(.semibold))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetURL(WidgetLink.item(product.id).url)
        } else {
            empty
        }
    }

    @ViewBuilder
    private func list(count: Int) -> some View {
        if products.isEmpty {
            empty
        } else {
            VStack(alignment: .leading, spacing: family == .systemLarge ? 10 : 6) {
                header
                ForEach(products.prefix(count)) { product in
                    Link(destination: WidgetLink.item(product.id).url) {
                        WatchingRow(product: product, date: entry.date)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 4) {
            header
            Spacer(minLength: 0)
            Text("No Products Watched")
                .font(.callout.weight(.semibold))
            Text("Turn on Auto Price Watch for a product to see it here.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var unlock: some View {
        switch family {
        #if os(iOS)
        case .accessoryInline:
            Label("Laterwise Pro", systemImage: "eye")
        case .accessoryRectangular:
            VStack(alignment: .leading) {
                Label("Watching", systemImage: "eye").font(.headline)
                Text("Watch Prices with Pro").font(.caption)
            }
        #endif
        default:
            VStack(alignment: .leading, spacing: 4) {
                header
                Spacer(minLength: 0)
                Text("Watch Prices with Pro")
                    .font(.callout.weight(.semibold))
                Text("See price drops and products back in stock here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    // MARK: Lock Screen

    #if os(iOS)
    @ViewBuilder
    private var inline: some View {
        let drops = entry.snapshot.dropCount
        if drops > 0 {
            Label("^[\(drops) price drop](inflect: true)", systemImage: "arrow.down.circle")
        } else {
            Label("No Price Drops", systemImage: "eye")
        }
    }

    @ViewBuilder
    private var rectangular: some View {
        if let product = products.first {
            VStack(alignment: .leading, spacing: 1) {
                Text(product.name)
                    .font(.headline)
                    .lineLimit(1)
                if let price = product.price {
                    Text(price)
                        .font(.body.monospacedDigit())
                        .lineLimit(1)
                }
                WatchingStatus(product: product, date: entry.date)
                    .font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(WidgetLink.item(product.id).url)
        } else {
            VStack(alignment: .leading) {
                Label("Watching", systemImage: "eye").font(.headline)
                Text("No Products Watched").font(.caption)
            }
        }
    }
    #endif
}

/// A product in the list: its picture, name and variant, price, and what changed.
struct WatchingRow: View {
    let product: WatchingSnapshot.Product
    let date: Date

    var body: some View {
        HStack(spacing: 8) {
            WatchingPicture(name: product.picture, size: 32)
            VStack(alignment: .leading, spacing: 0) {
                Text(product.name)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                if let variant = product.variant {
                    Text(variant)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 0) {
                if let price = product.price {
                    Text(price)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .lineLimit(1)
                }
                WatchingStatus(product: product, date: date)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
            .layoutPriority(1)
        }
    }
}

/// What's new about a product, in a word or two: under its target, back in stock, sold
/// out, or its change since it was saved, with the target beside it.
struct WatchingStatus: View {
    let product: WatchingSnapshot.Product
    let date: Date

    var body: some View {
        // What's news stands out in the person's tint where colours aren't shown (a tinted
        // or clear Home Screen); its words and arrow say it without colour.
        status
            .widgetAccentable(isNews)
    }

    private var isNews: Bool {
        !product.isSoldOut && (product.isBackInStock(at: date) || product.isUnderTarget || product.isDrop)
    }

    @ViewBuilder
    private var status: some View {
        if product.isSoldOut {
            Text("Sold Out").foregroundStyle(.secondary)
        } else if product.isBackInStock(at: date) {
            Text("Back in Stock").foregroundStyle(.blue)
        } else if product.isUnderTarget {
            Text("Under target").foregroundStyle(.green)
        } else if let change = product.change {
            Text(change)
                .monospacedDigit()
                .foregroundStyle(product.isDrop ? .green : .red)
        } else if let target = product.target {
            Text("Target \(target)")
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}

/// A product's picture, made small by the app; a tag where there's none.
struct WatchingPicture: View {
    let name: String?
    let size: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    // Faded into the person's tint on a tinted or clear Home Screen, not a
                    // block of flat colour; as it is everywhere else.
                    .widgetAccentedRenderingMode(.accentedDesaturated)
                    .scaledToFill()
            } else {
                Image(systemName: "tag")
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.fill.tertiary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.2, style: .continuous))
    }

    private var image: CGImage? {
        guard let name,
              let source = CGImageSourceCreateWithURL(AppGroup.watchingPicturesURL.appending(path: name) as CFURL, nil)
        else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

struct WatchingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WatchingSnapshot.widgetKind, provider: WatchingProvider()) { entry in
            WatchingWidgetView(entry: entry)
                // Solid, as Apple's own widgets are: read at a glance over any wallpaper. A
                // clear or tinted Home Screen takes it away and blends the widget in itself.
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Watching")
        .description("Watched products: their prices, drops and stock.")
        .supportedFamilies(Self.families)
    }

    static var families: [WidgetFamily] {
        #if os(iOS)
        [.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline]
        #else
        [.systemSmall, .systemMedium, .systemLarge]
        #endif
    }
}

#Preview("Small", as: .systemSmall) {
    WatchingWidget()
} timeline: {
    WatchingEntry(date: .now, snapshot: .placeholder)
}

#Preview("Large, long names", as: .systemLarge) {
    WatchingWidget()
} timeline: {
    WatchingEntry(date: .now, snapshot: WatchingSnapshot(generatedAt: .now, isPro: true, products: [
        .init(id: "1", name: "リネン100％ オーバーサイズシャツ 長袖 ナチュラル", variant: "セージ · M", price: "¥6,990", change: "↓ ¥1,000", isDrop: true),
        .init(id: "2", name: "Edelstahl-Wasserkocher mit Temperaturwahl", price: "79,99 €", isSoldOut: true),
        .init(id: "3", name: "Trail Running Shoes", variant: "Size 42", price: "$129.00", restockedAt: .now),
    ]))
}

#Preview("Not Pro", as: .systemMedium) {
    WatchingWidget()
} timeline: {
    WatchingEntry(date: .now, snapshot: WatchingSnapshot(generatedAt: .now, isPro: false, products: []))
}
