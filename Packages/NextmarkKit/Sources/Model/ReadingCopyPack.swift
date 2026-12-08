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

/// An article's reading copy as one file, for iCloud (Docs/release_1.1.0.md §5.13, O7):
/// on the device the copy stays unpacked, to open at once; in iCloud it travels as one
/// asset. Its files (`index.html`, `copy.json`, `images/…`) one after the other, each
/// named with its size, the whole compressed with LZFSE.
public enum ReadingCopyPack {
    static let magic = Data("LWRC1\n".utf8)

    struct Entry: Codable {
        var path: String
        var size: Int
    }

    public enum Failure: Error {
        case notAPack, unsafePath, tooLarge
    }

    /// The copy in `itemDirectory/reader/`, packed, as `reader.pack` beside it. Returns
    /// the pack's size.
    @discardableResult
    public static func pack(itemDirectory: URL) throws -> Int64 {
        let directory = ReadingCopy.directory(inItemDirectory: itemDirectory)
        var paths = [ReadingCopy.documentName, ReadingCopy.infoName]
        let images = directory.appending(path: ReadingCopy.imagesName, directoryHint: .isDirectory)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: images.path(percentEncoded: false))) ?? []
        paths += names.filter { !$0.hasPrefix(".") }.sorted().map { "\(ReadingCopy.imagesName)/\($0)" }
        var entries: [Entry] = []
        var body = Data()
        for path in paths {
            let data = try Data(contentsOf: directory.appending(path: path))
            entries.append(Entry(path: path, size: data.count))
            body.append(data)
        }
        let manifest = try JSONEncoder().encode(entries)
        var raw = magic
        raw.append(withUnsafeBytes(of: UInt32(manifest.count).littleEndian) { Data($0) })
        raw.append(manifest)
        raw.append(body)
        let packed = try (raw as NSData).compressed(using: .lzfse) as Data
        let destination = itemDirectory.appending(path: ReadingCopy.packName)
        try packed.write(to: destination, options: .atomic)
        return Int64(packed.count)
    }

    /// The copy in a pack, unpacked into `itemDirectory/reader/` in place of the one
    /// there. Returns what's known of it.
    @discardableResult
    public static func unpack(_ pack: URL, into itemDirectory: URL) throws -> ReadingCopy {
        let raw = try (Data(contentsOf: pack) as NSData).decompressed(using: .lzfse) as Data
        guard raw.count > magic.count + 4, raw.prefix(magic.count) == magic else { throw Failure.notAPack }
        var offset = raw.startIndex + magic.count
        var length = 0
        for (shift, byte) in raw[offset..<(offset + 4)].enumerated() { length |= Int(byte) << (8 * shift) }
        offset += 4
        guard length > 0, offset + length <= raw.endIndex else { throw Failure.notAPack }
        let entries = try JSONDecoder().decode([Entry].self, from: raw[offset..<(offset + length)])
        offset += length
        guard entries.reduce(0, { $0 + $1.size }) <= ReadingCopy.maxPackedBytes else { throw Failure.tooLarge }

        let fileManager = FileManager.default
        let staging = itemDirectory.appending(path: ".\(ReadingCopy.directoryName)-unpacked", directoryHint: .isDirectory)
        try? fileManager.removeItem(at: staging)
        try fileManager.createDirectory(
            at: staging.appending(path: ReadingCopy.imagesName, directoryHint: .isDirectory), withIntermediateDirectories: true
        )
        do {
            for entry in entries {
                guard isSafe(entry.path), entry.size >= 0, offset + entry.size <= raw.endIndex else { throw Failure.unsafePath }
                try raw[offset..<(offset + entry.size)].write(to: staging.appending(path: entry.path))
                offset += entry.size
            }
            guard let copy = ReadingCopy.load(fromDirectory: staging),
                  fileManager.fileExists(atPath: staging.appending(path: ReadingCopy.documentName).path(percentEncoded: false))
            else { throw Failure.notAPack }
            let destination = ReadingCopy.directory(inItemDirectory: itemDirectory)
            if fileManager.fileExists(atPath: destination.path(percentEncoded: false)) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.moveItem(at: staging, to: destination)
            return copy
        } catch {
            try? fileManager.removeItem(at: staging)
            throw error
        }
    }

    /// Only the copy's own files: its page, its details, and pictures directly in `images/`.
    static func isSafe(_ path: String) -> Bool {
        if path == ReadingCopy.documentName || path == ReadingCopy.infoName { return true }
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0] == ReadingCopy.imagesName else { return false }
        let name = parts[1]
        return !name.isEmpty && !name.hasPrefix(".") && !name.contains("\\")
    }
}
