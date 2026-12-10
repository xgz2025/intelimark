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
#if os(iOS)
import UIKit
#else
import AppKit
#endif
import Model
import Library

/// What an item shared from Laterwise says of where it came from. The thing itself
/// comes first and whole: its link (which messaging apps preview) or its file. Where
/// a message has room for words (Messages, Mail, a chat app), one line follows it:
/// "Saved with Laterwise", with where to get it. Not on a link copied or a file
/// AirDropped or saved. The person can turn it off in Settings.
enum SharedFrom {
    static let attributionKey = "share.attribution"

    /// On unless the person has turned it off.
    static var isOn: Bool {
        UserDefaults.standard.object(forKey: attributionKey) as? Bool ?? true
    }

    /// "Saved with Laterwise · https://apps.apple.com/app/id…".
    static var line: String {
        let saved = String(localized: "Saved with Laterwise")
        guard let store = NextmarkLinks.appStore else { return saved }
        return "\(saved) · \(store.absoluteString)"
    }

    /// The line to send with a share, if the person wants it.
    static var note: String? { isOn ? line : nil }
}

/// An item as a picture to share where links don't preview well (WeChat Moments, a
/// story): its picture, its title, what it costs or says, where it's from, and a small
/// Laterwise mark at its foot. Drawn on this device; the picture is the item's own.
struct ShareCard: View {
    let card: ItemCard
    let picture: Image?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let picture {
                picture
                    .resizable()
                    .scaledToFill()
                    .frame(width: 360, height: 240)
                    .clipped()
            }
            VStack(alignment: .leading, spacing: 8) {
                if let source = card.source ?? card.byline {
                    Text(source)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(card.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
                if let figure = card.figure {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(figure)
                            .font(.title2.weight(.bold).monospacedDigit())
                        if let full = card.fullPrice {
                            Text(full)
                                .font(.subheadline.monospacedDigit())
                                .strikethrough()
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if let snippet = card.snippet {
                    Text(snippet)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(20)
            Divider()
            HStack(spacing: 8) {
                Image(systemName: "bookmark.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(Color.accentColor, in: .rect(cornerRadius: 6, style: .continuous))
                Text("Saved with Laterwise")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(width: 360)
        .background(Color.white)
        .clipShape(.rect(cornerRadius: 20, style: .continuous))
        .padding(16)
        .background(Color(white: 0.94))
        .environment(\.colorScheme, .light)
    }

    /// The card as a PNG file, ready to share: the item's own picture in it where it
    /// has one on this device or on the web.
    @MainActor
    static func render(_ item: ItemRecord, itemsDirectory: URL?) async -> URL? {
        let card = item.card
        let data = await pictureData(of: item, itemsDirectory: itemsDirectory)
        let renderer = ImageRenderer(content: ShareCard(card: card, picture: data.flatMap(Self.image)))
        renderer.scale = 3
        #if os(iOS)
        guard let png = renderer.uiImage?.pngData() else { return nil }
        #else
        guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        else { return nil }
        #endif
        let name = String(card.title.map { "/:\\".contains($0) ? "-" : $0 }.prefix(60))
        let url = FileManager.default.temporaryDirectory.appending(path: "\(name).png")
        do {
            try png.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// The item's picture: its preview kept on this device, else its product's or page's
    /// picture on the web (a few seconds at most).
    private static func pictureData(of item: ItemRecord, itemsDirectory: URL?) async -> Data? {
        if let local = item.thumbnailURL(in: itemsDirectory), let data = try? Data(contentsOf: local) { return data }
        guard let remote = (item.typedFields?.product?.imageURL ?? item.heroImageURL).flatMap({ URL(string: PageText.secureImage($0)) }),
              remote.scheme == "https"
        else { return nil }
        let request = URLRequest(url: remote, timeoutInterval: 5)
        return try? await URLSession.shared.data(for: request).0
    }

    private static func image(_ data: Data) -> Image? {
        #if os(iOS)
        UIImage(data: data).map { Image(uiImage: $0) }
        #else
        NSImage(data: data).map { Image(nsImage: $0) }
        #endif
    }
}
