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
import ImageIO
import UniformTypeIdentifiers
import Model

/// Writes what the Watching widget shows (Docs/release_1.1.0.md §5.12): the watched
/// products, and their pictures made small, in the App Group. The widget never opens the
/// database or the network; it reads these.
public enum WatchingWidgetFeed {
    /// Pixels on the picture's longer side: a 60-point picture on a 3× screen.
    static let pictureSize = 180

    /// Writes the snapshot, making only the pictures that are new or changed and taking
    /// away those no longer shown. Returns true when the widget has something new to show.
    @discardableResult
    public static func write(
        _ products: [WatchingSnapshot.Product], isPro: Bool, itemsDirectory: URL?,
        snapshotURL: URL = AppGroup.watchingSnapshotURL, picturesURL: URL = AppGroup.watchingPicturesURL,
        now: Date = Date()
    ) async -> Bool {
        let previous = WatchingSnapshot.load(from: snapshotURL)
        let before = Dictionary((previous?.products ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        try? FileManager.default.createDirectory(at: picturesURL, withIntermediateDirectories: true)
        var shown: [WatchingSnapshot.Product] = []
        // Without Pro the widget offers Pro, and shows no products.
        for var product in isPro ? products : [] {
            // A product saved from a picture (a screenshot, a price tag): its own thumbnail.
            if product.pictureSource == nil, let thumbnail = itemsDirectory?.appending(path: product.id).appending(path: "thumbnail.jpg"),
               FileManager.default.fileExists(atPath: thumbnail.path(percentEncoded: false)) {
                product.pictureSource = thumbnail.absoluteString
            }
            let name = "\(product.id).jpg"
            let file = picturesURL.appending(path: name)
            if let source = product.pictureSource {
                let kept = before[product.id].map { $0.pictureSource == source && $0.picture != nil } ?? false
                if kept, FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) {
                    product.picture = name
                } else if let url = URL(string: source), await makePicture(from: url, to: file) {
                    product.picture = name
                }
            }
            shown.append(product)
        }
        // Pictures of products no longer shown.
        let kept = Set(shown.compactMap(\.picture))
        for file in (try? FileManager.default.contentsOfDirectory(at: picturesURL, includingPropertiesForKeys: nil)) ?? []
        where !kept.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
        guard previous?.isPro != isPro || previous?.products != shown else { return false }
        try? WatchingSnapshot(generatedAt: now, isPro: isPro, products: shown).save(to: snapshotURL)
        return true
    }

    /// The picture at `url` (on the web, or a file), made small, as a JPEG at `file`.
    static func makePicture(from url: URL, to file: URL) async -> Bool {
        let url = PageText.secureImage(url) ?? url
        let data: Data?
        if url.isFileURL {
            data = try? Data(contentsOf: url)
        } else {
            data = try? await URLSession.shared.data(from: url).0
        }
        guard let data, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pictureSize,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let output = CGImageDestinationCreateWithURL(file as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
        else { return false }
        CGImageDestinationAddImage(output, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
        return CGImageDestinationFinalize(output)
    }
}
