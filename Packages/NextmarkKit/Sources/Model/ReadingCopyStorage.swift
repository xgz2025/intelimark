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
            for url in [copy, item.appending(path: ReadingCopy.packName), item.appending(path: ".\(ReadingCopy.directoryName)-new")] {
                try? fileManager.removeItem(at: url)
            }
            if had { removed += 1 }
        }
        return removed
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
