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
import ImageIO
import Model
import Library
import DesignSystem

extension ItemRecord {
    /// Changes whenever what a row shows changes: its identity in lists, so a row is
    /// redrawn when the page is read, a price found or the title written.
    var rowVersion: Int {
        var hasher = Hasher()
        hasher.combine(id)
        hasher.combine(updatedAt)
        hasher.combine(typedFields)
        hasher.combine(siteName)
        hasher.combine(userTitle)
        hasher.combine(sourceTitle)
        hasher.combine(aiTitle)
        hasher.combine(summary)
        hasher.combine(heroImageURL)
        hasher.combine(intent)
        hasher.combine(suggestedIntent)
        hasher.combine(targetPrice)
        return hasher.finalize()
    }
}

extension ItemRecord {
    /// A list's identity for the row: the item and its version. The Mac's lists keep a
    /// row's content and height until its identity changes, so a row whose page was
    /// just read (a price, a summary) is replaced rather than left as it was.
    var listID: String {
        #if os(macOS)
        "\(id)#\(rowVersion)"
        #else
        // iOS lists redraw a row in place: it keeps its identity (and anything open from it).
        id
        #endif
    }
}

extension ItemRecord {
    /// Whether a list's search finds it: its title, note, summary, site or words hold
    /// the query, as Messages' search finds a conversation.
    func matches(_ query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        let words: [String?] = [
            card.title, displayTitle, note, summary, siteName, text, typedFields?.pageDescription,
            typedFields?.product?.store, typedFields?.article?.author, canonicalURL.flatMap { URL(string: $0)?.host() },
        ]
        return words.contains { $0?.localizedStandardContains(query) == true }
    }
}

extension EnvironmentValues {
    /// Items Auto Price Watch checks; empty without Pro, so rows show no badge.
    @Entry var watchedItemIDs: Set<String> = []
    /// Items with two highlights or more: how many, and the latest's words for their row.
    @Entry var highlightSummaries: [String: HighlightSummary] = [:]
}

struct ItemRow: View {
    let item: ItemRecord
    @Environment(\.itemsDirectory) private var itemsDirectory
    @Environment(\.watchedItemIDs) private var watchedItemIDs
    @Environment(\.highlightSummaries) private var highlightSummaries

    /// A link whose reading copy is on this device.
    private var isAvailableOffline: Bool {
        guard item.kind == .link, let itemsDirectory else { return false }
        return ReadingCopy.document(inItemDirectory: itemsDirectory.appending(path: item.id)) != nil
    }

    var body: some View {
        let card = item.card
        HStack(alignment: .top, spacing: 12) {
            leading(card)
            VStack(alignment: .leading, spacing: 3) {
                if let source = card.source {
                    HStack(spacing: 4) {
                        Text(source)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if item.pinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                                .accessibilityLabel(Text("Pinned"))
                                .help(Text("Pinned"))
                        }
                        // Its reading copy is on this device (§5.13).
                        if isAvailableOffline {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .accessibilityLabel(Text("Available Offline"))
                                .help(Text("Available Offline"))
                        }
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(card.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(card.style == .web ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    if card.figure == nil, card.opensOnlyInApp {
                        Label("In App Only", systemImage: "iphone")
                            .labelStyle(.titleAndIcon)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                            .help(Text("Only the shop's app shows this item"))
                    } else if card.figure == nil, card.needsSignIn {
                        Label("Sign In", systemImage: "person.crop.circle.badge.exclamationmark")
                            .labelStyle(.titleAndIcon)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                            .help(Text("The shop shows this only to people signed in"))
                    } else if card.pdfNeedsSignIn {
                        Label("Sign In", systemImage: "person.crop.circle.badge.exclamationmark")
                            .labelStyle(.titleAndIcon)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                            .help(Text("The site gives this PDF only to people signed in. Open it to get the PDF."))
                    } else if card.figure == nil, card.isSoldOut {
                        Label("Sold Out", systemImage: "bag.badge.minus")
                            .labelStyle(.titleAndIcon)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .help(Text("The shop's page says it's sold out"))
                    } else if card.figure == nil, card.lacksPrice {
                        Label("No Price", systemImage: "tag")
                            .labelStyle(.titleAndIcon)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                            .help(Text("Open it to get its price from the shop's page"))
                    }
                    if let figure = card.figure {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(figure)
                                .font(.body.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.primary)
                            // Before the subsidy or discount, as shops show it: struck through.
                            if let full = card.fullPrice {
                                Text(full)
                                    .font(.caption.monospacedDigit())
                                    .strikethrough()
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .accessibilityLabel(Text("Full price \(full)"))
                            }
                            if card.isSoldOut {
                                Text("Sold Out")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .help(Text("The shop's page says it's sold out"))
                            } else if card.isUnderTarget {
                                Label("Under target", systemImage: "checkmark.circle.fill")
                                    .labelStyle(BylineLabelStyle())
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.green)
                            } else if let change = card.change {
                                Text(change)
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(card.isDrop ? .green : .red)
                            }
                            if let deal = card.deal {
                                Text(deal)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.orange)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                if let byline = card.byline {
                    Label {
                        Text(byline)
                    } icon: {
                        if item.typedFields?.photo?.placeName != nil, card.style == .photo || card.style == .receipt {
                            Image(systemName: "mappin")
                        }
                    }
                    .labelStyle(BylineLabelStyle())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
                // A page with several highlights: the latest one's words.
                if let latest = highlightSummaries[item.id]?.latest {
                    Text("“\(latest)”")
                        .font(.subheadline)
                        .italic()
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                } else if let snippet = card.snippet {
                    Text(snippet)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                HStack(spacing: 8) {
                    Text("Saved \(Self.savedTime(item.createdAt))")
                        .foregroundStyle(.tertiary)
                    if let count = highlightSummaries[item.id]?.count {
                        Label("\(count) highlights", systemImage: "highlighter")
                            .labelStyle(BylineLabelStyle())
                            .fontWeight(.semibold)
                            .foregroundStyle(.secondary)
                    }
                    if watchedItemIDs.contains(item.id) {
                        Label("Watching", systemImage: "eye")
                            .labelStyle(BylineLabelStyle())
                            .fontWeight(.semibold)
                            .foregroundStyle(.tint)
                            .help(Text("Auto Price Watch checks its price"))
                    }
                }
                .font(.caption2)
            }
            if let intent = item.intent ?? item.suggestedIntent {
                Image(systemName: intent.symbolName)
                    .font(.footnote)
                    .foregroundStyle(intent.tint)
                    .padding(.top, 2)
                    .accessibilityLabel(Text(intent.title))
            }
        }
        .padding(.vertical, 4)
        // The whole row is the link, gaps included.
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// "14:03" today, "Yesterday 14:03", "Oct 3" earlier.
    static func savedTime(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return String(localized: "yesterday at \(date.formatted(date: .omitted, time: .shortened))")
        }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    @ViewBuilder
    private func leading(_ card: ItemCard) -> some View {
        if card.style == .product, let image = item.typedFields?.product?.imageURL.flatMap(URL.init(string:)) ?? item.heroImageURL.flatMap(URL.init(string:)) {
            ItemThumbnail(url: image, symbolName: "bag")
                .frame(width: 48, height: 48)
        } else if item.kind == .link, card.style != .travel, card.style != .event,
                  let hero = item.heroImageURL.flatMap(URL.init(string:)) {
            // A page's own picture (a video's frame, an article's photo), as a search shows it.
            ItemThumbnail(url: hero, symbolName: card.style.symbolName(for: item.kind))
                .frame(width: 48, height: 48)
        } else if let thumbnail = item.thumbnailURL(in: itemsDirectory) {
            ItemThumbnail(url: thumbnail, symbolName: item.kind.symbolName)
                .frame(width: 48, height: 48)
                // The Extract stage writes the file later; a new `updatedAt` loads it again.
                .id(item.updatedAt)
        } else {
            CardBadge(card: card, item: item)
        }
    }
}

/// The site's initial for a web page, the kind's symbol for anything else, in a
/// softly tinted square.
struct CardBadge: View {
    let card: ItemCard
    let item: ItemRecord

    /// The site's own initial: its name, else its domain without "www.", "m." or "item.".
    static func initial(of item: ItemRecord) -> Character? {
        if let name = item.siteName?.trimmingCharacters(in: .whitespaces), let first = name.first { return first }
        guard var host = item.canonicalURL.flatMap({ URL(string: $0) })?.host()?.lowercased() else { return nil }
        for prefix in ["www.", "m.", "mobile.", "item.", "detail.", "en."] where host.hasPrefix(prefix) {
            host.removeFirst(prefix.count)
        }
        return host.first
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(card.style.tint.opacity(0.15))
            if card.style == .web, let initial = Self.initial(of: item) {
                Text(String(initial).uppercased())
                    .font(.headline.weight(.bold))
                    .foregroundStyle(card.style.tint)
            } else {
                Image(systemName: card.style == .travel ? item.travelSymbol : card.style.symbolName(for: item.kind))
                    .font(.headline)
                    .foregroundStyle(card.style.tint)
            }
        }
        .frame(width: 48, height: 48)
        .accessibilityHidden(true)
    }
}

/// An icon only when there is one, close to the text.
private struct BylineLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon
            configuration.title
        }
    }
}

extension ItemCard.Style {
    var tint: Color {
        switch self {
        case .web, .article: .blue
        case .document: .indigo
        case .receipt: .green
        case .photo: .orange
        case .product: .mint
        case .event: .red
        case .recipe: .pink
        case .place: .teal
        case .note: .gray
        case .travel: .purple
        }
    }

    func symbolName(for kind: ItemKind) -> String {
        switch self {
        case .web: "globe"
        case .article: "doc.text"
        case .document: "doc.richtext"
        case .receipt: "receipt"
        case .photo: "photo"
        case .product: "bag"
        case .event: "calendar"
        case .recipe: "fork.knife"
        case .place: "mappin.and.ellipse"
        case .note: kind.symbolName
        case .travel: "airplane"
        }
    }
}

extension ItemRecord {
    /// A plane, train, bus or boat, by how the trip goes.
    var travelSymbol: String {
        switch typedFields?.trip?.mode {
        case .train: "train.side.front.car"
        case .bus: "bus.fill"
        case .boat: "ferry.fill"
        default: "airplane"
        }
    }
}

/// A rounded preview; the kind's symbol until the thumbnail exists. Exactly the size
/// it's given, whatever the picture's shape: a picture fills it and is cut to it, so
/// a list's previews line up.
struct ItemThumbnail: View {
    let url: URL?
    let symbolName: String
    @State private var image: Thumbnail?

    var body: some View {
        // The clear square takes the size given; the picture, filling it, may be wider
        // or taller, and is cut to the square (not to its own, larger, size).
        Color.clear
            .overlay {
                if let image {
                    Image(decorative: image.cgImage, scale: 1)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: symbolName)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.quaternary)
                }
            }
            .clipShape(.rect(cornerRadius: 10, style: .continuous))
        .accessibilityHidden(true)
        .task(id: url) {
            guard let url else { return }
            image = await ThumbnailCache.shared.thumbnail(for: url)
        }
    }
}

/// A decoded thumbnail. Read-only once made.
final class Thumbnail: @unchecked Sendable {
    let cgImage: CGImage

    init(_ cgImage: CGImage) {
        self.cgImage = cgImage
    }
}

/// Thumbnails, small and kept in memory: lists show the same ones again and again, and
/// a row moved or scrolled away while its picture loaded would otherwise come back empty.
actor ThumbnailCache {
    static let shared = ThumbnailCache()
    static let limit = 300
    /// Big enough for a 48-point thumbnail on a 3× screen.
    static let pixels = 192

    private var images: [String: Thumbnail] = [:]
    private var order: [String] = []
    private var loading: [String: Task<Thumbnail?, Never>] = [:]

    func thumbnail(for url: URL) async -> Thumbnail? {
        let key = Self.key(for: url)
        if let image = images[key] { return image }
        if let task = loading[key] { return await task.value }
        let task = Task { await Self.load(url) }
        loading[key] = task
        let image = await task.value
        loading[key] = nil
        if let image {
            images[key] = image
            order.append(key)
            if order.count > Self.limit {
                images[order.removeFirst()] = nil
            }
        }
        return image
    }

    /// A file's thumbnail is written again when its item is read again: its date is part
    /// of the key.
    static func key(for url: URL) -> String {
        guard url.isFileURL else { return url.absoluteString }
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        return url.path + "#" + String(modified?.timeIntervalSince1970 ?? 0)
    }

    static func load(_ url: URL) async -> Thumbnail? {
        // Saved before such addresses were made loadable: "//img.example.com/a.jpg" and
        // "http://…" (a Shopify shop's) are https.
        let url = PageText.secureImage(url) ?? url
        let data: Data?
        if url.isFileURL {
            data = try? Data(contentsOf: url)
        } else {
            data = try? await URLSession.shared.data(from: url).0
        }
        guard let data, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map(Thumbnail.init)
    }
}
