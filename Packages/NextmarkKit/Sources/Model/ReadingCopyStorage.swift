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

/// The reading copies on this device, all together (Settings › Reading; Docs/release_1.1.0.md
/// §5.13, O7): how much room they take, and removing them.
public enum ReadingCopyStorage {
    /// The size of every item's copy and pack in `itemsDirectory`.
    public static func size(in itemsDirectory: URL) -> Int64 {
        var total: Int64 = 0
        for item in itemDirectories(in: itemsDirectory) {
            total += directorySize(ReadingCopy.directory(inItemDirectory: item))
            total += fileSize(item.appending(path: ReadingCopy.packName))
        }
        return total
    }

    /// Removes every item's copy and pack from this device: articles then open as pages
    /// again, until a copy is made anew (Refresh Copy, or a new save). Returns how many
    /// articles had one.
    @discardableResult
    public static func removeAll(in itemsDirectory: URL) -> Int {
        let fileManager = FileManager.default
        var removed = 0
        for item in itemDirectories(in: itemsDirectory) {
            let copy = ReadingCopy.directory(inItemDirectory: item)
            let had = fileManager.fileExists(atPath: copy.path(percentEncoded: false))
            for url in [
                copy, item.appending(path: ReadingCopy.packName), item.appending(path: ".\(ReadingCopy.directoryName)-new"),
                item.appending(path: ReadingCopy.fetchedPDFName),
            ] {
                try? fileManager.removeItem(at: url)
            }
            if had { removed += 1 }
        }
        return removed
    }

    /// One item's copy (or kept PDF) on this device, as Settings › Offline Copies lists it.
    public struct StoredCopy: Sendable, Hashable, Identifiable {
        /// The item's ID (its folder's name).
        public var id: String
        public var title: String?
        /// The site's own name, where the copy has it ("The Verge").
        public var siteName: String?
        /// The site's address, without "www." ("theverge.com"): copies are grouped by it.
        public var host: String?
        public var sourceURL: URL?
        public var byteSize: Int64
        public var madeAt: Date?
        public var isPDF: Bool

        public init(
            id: String, title: String?, siteName: String?, host: String?, sourceURL: URL?, byteSize: Int64,
            madeAt: Date?, isPDF: Bool
        ) {
            self.id = id
            self.title = title
            self.siteName = siteName
            self.host = host
            self.sourceURL = sourceURL
            self.byteSize = byteSize
            self.madeAt = madeAt
            self.isPDF = isPDF
        }
    }

    /// Every item's copy on this device, with its size (its pack included), largest first.
    /// Read from the copies themselves, so it works where there's no library open (the
    /// Mac's Settings window).
    public static func copies(in itemsDirectory: URL) -> [StoredCopy] {
        var found: [StoredCopy] = []
        for item in itemDirectories(in: itemsDirectory) {
            let directory = ReadingCopy.directory(inItemDirectory: item)
            let size = directorySize(directory) + fileSize(item.appending(path: ReadingCopy.packName))
            guard size > 0 else { continue }
            let info = ReadingCopy.load(fromDirectory: directory)
            var host = info?.sourceURL.host()?.lowercased()
            if host?.hasPrefix("www.") == true { host?.removeFirst(4) }
            func named(_ text: String?) -> String? {
                text.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
            }
            found.append(StoredCopy(
                id: item.lastPathComponent, title: named(info?.title), siteName: named(info?.siteName), host: host,
                sourceURL: info?.sourceURL, byteSize: size, madeAt: info?.madeAt,
                isPDF: info?.isPDF == true || ReadingCopy.pdf(inItemDirectory: item) != nil
            ))
        }
        return found.sorted { $0.byteSize > $1.byteSize }
    }

    /// Removes these items' copies and packs, and marks them so they aren't made again by
    /// themselves (`ReadingCopy.removedMarkerName`). Returns the room freed.
    @discardableResult
    public static func remove(itemIDs: some Sequence<String>, in itemsDirectory: URL) -> Int64 {
        let fileManager = FileManager.default
        var freed: Int64 = 0
        for id in Set(itemIDs) where !id.isEmpty && !id.contains("/") && !id.hasPrefix(".") {
            let item = itemsDirectory.appending(path: id, directoryHint: .isDirectory)
            guard fileManager.fileExists(atPath: item.path(percentEncoded: false)) else { continue }
            let copy = ReadingCopy.directory(inItemDirectory: item)
            let pack = item.appending(path: ReadingCopy.packName)
            freed += directorySize(copy) + fileSize(pack)
            for url in [copy, pack, item.appending(path: ".\(ReadingCopy.directoryName)-new"), item.appending(path: ReadingCopy.fetchedPDFName)] {
                try? fileManager.removeItem(at: url)
            }
            try? Data().write(to: item.appending(path: ReadingCopy.removedMarkerName), options: .atomic)
        }
        return freed
    }

    static func itemDirectories(in itemsDirectory: URL) -> [URL] {
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: itemsDirectory, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]
        )) ?? []
        return contents.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
    }

    static func directorySize(_ directory: URL) -> Int64 {
        guard let files = FileManager.default.enumerator(
            at: directory, includingPropertiesForKeys: [.totalFileAllocatedSizeKey, .fileSizeKey, .isRegularFileKey]
        ) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in files {
            guard let values = try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey, .isRegularFileKey]),
                  values.isRegularFile == true
            else { continue }
            total += Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
        }
        return total
    }

    static func fileSize(_ file: URL) -> Int64 {
        let values = try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey])
        return Int64(values?.totalFileAllocatedSize ?? values?.fileSize ?? 0)
    }
}
