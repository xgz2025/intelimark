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

/// Where a scanned page's words go in its PDF's unseen text layer, so that selecting,
/// highlighting or finding a word marks the place it's printed (§3.1 B4). The words
/// are the best reading (Live Text's, which reads a paragraph as one line); the places
/// are the document reader's lines. The two readings are matched character by
/// character, not line by line, and each line of words is cut where its characters
/// pass from one printed line to the next: a paragraph is laid over its printed lines,
/// and two lines of words read off one printed line share it, side by side.
public enum PageTextPlacement {
    /// The words placed: each piece with the box of the printed line it's on (or the
    /// part of it), in the order of the words. The document reader's own lines where the
    /// readings hardly agree (their words a little worse, their places right); nil where
    /// no line's place is known.
    public static func place(_ text: [String], on lines: [PagePictureReader.Line]) -> [PagePictureReader.Line]? {
        let printed = lines.filter { $0.right > $0.left && $0.height > 0 && !$0.text.allSatisfy(\.isWhitespace) }
        guard !printed.isEmpty else { return nil }

        // The printed lines' characters, spaces left out, each with its line and its place in it.
        var shown: [String] = []
        var shownLine: [Int] = []
        var shownOffset: [Int] = []
        var lineLength = [Int](repeating: 0, count: printed.count)
        for (index, line) in printed.enumerated() {
            for character in line.text where !character.isWhitespace {
                shown.append(String(character).lowercased())
                shownLine.append(index)
                shownOffset.append(lineLength[index])
                lineLength[index] += 1
            }
        }
        // The words' characters, likewise, each with its line of words and where it is in it.
        var read: [String] = []
        var readLine: [Int] = []
        var readIndex: [String.Index] = []
        for (index, line) in text.enumerated() {
            for position in line.indices where !line[position].isWhitespace {
                read.append(String(line[position]).lowercased())
                readLine.append(index)
                readIndex.append(position)
            }
        }
        guard !read.isEmpty else { return [] }

        // The characters both readings have, in order.
        var removed = Set<Int>()
        var inserted = Set<Int>()
        for change in read.difference(from: shown) {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
        var match = [Int?](repeating: nil, count: read.count)
        var (i, j, matched) = (0, 0, 0)
        while i < shown.count, j < read.count {
            if removed.contains(i) {
                i += 1
            } else if inserted.contains(j) {
                j += 1
            } else {
                match[j] = i
                matched += 1
                i += 1
                j += 1
            }
        }
        // Readings this far apart: the printed lines as the document reader read them.
        guard matched * 5 >= read.count * 2 else { return printed }

        // Each character's printed line: its match's, else its nearest matched neighbour's
        // in its line of words, else in all the words.
        var onLine = [Int?](repeating: nil, count: read.count)
        for k in read.indices { onLine[k] = match[k].map { shownLine[$0] } }
        var carried: Int?
        for k in read.indices {
            if k > 0, readLine[k] != readLine[k - 1] { carried = nil }
            if let line = onLine[k] { carried = line } else { onLine[k] = carried }
        }
        carried = nil
        for k in read.indices.reversed() {
            if k + 1 < read.count, readLine[k] != readLine[k + 1] { carried = nil }
            if let line = onLine[k] { carried = line } else { onLine[k] = carried }
        }
        var nearest: Int?
        for k in read.indices {
            if let line = onLine[k] { nearest = line } else { onLine[k] = nearest }
        }
        nearest = nil
        for k in read.indices.reversed() {
            if let line = onLine[k] { nearest = line } else { onLine[k] = nearest }
        }

        // A few characters matched by chance to another printed line, out of sequence with
        // their neighbours (a paragraph's "Th" to the "TH" of a running head Live Text left
        // out), go with their neighbours. A paragraph's last line of a word or two, which
        // follows on from the line before, stays.
        let runs = Self.runs(lines: readLine, on: onLine)
        for (index, run) in runs.enumerated() where run.upperBound - run.lowerBound < 3 {
            let previous = index > 0 && readLine[runs[index - 1].lowerBound] == readLine[run.lowerBound] ? runs[index - 1] : nil
            let next = index + 1 < runs.count && readLine[runs[index + 1].lowerBound] == readLine[run.lowerBound] ? runs[index + 1] : nil
            let matches = run.compactMap { match[$0] }
            guard previous != nil || next != nil, let first = matches.first, let last = matches.last else { continue }
            let apartFromPrevious = previous.map { range in range.compactMap { match[$0] }.last.map { first - $0 > 3 } ?? false } ?? true
            let apartFromNext = next.map { range in range.compactMap { match[$0] }.first.map { $0 - last > 3 } ?? false } ?? true
            guard apartFromPrevious, apartFromNext, let neighbour = previous ?? next else { continue }
            for k in run { onLine[k] = onLine[neighbour.lowerBound] }
        }

        // Runs of characters on one printed line, within one line of words, are a piece.
        return Self.runs(lines: readLine, on: onLine).compactMap { run -> PagePictureReader.Line? in
            guard let lineIndex = onLine[run.lowerBound] else { return nil }
            let words = text[readLine[run.lowerBound]]
            let piece = String(words[readIndex[run.lowerBound]...readIndex[run.upperBound]])
            // Where on its line its characters were matched, stretched by those at either
            // end that weren't (read differently, or matched elsewhere by chance).
            let placed = run.compactMap { k -> (character: Int, offset: Int)? in
                guard let shownIndex = match[k], shownLine[shownIndex] == lineIndex else { return nil }
                return (k, shownOffset[shownIndex])
            }
            var span: (Int, Int)?
            if let first = placed.first, let last = placed.last {
                span = (first.offset - (first.character - run.lowerBound), last.offset + 1 + (run.upperBound - last.character))
            }
            return Self.piece(piece, of: printed[lineIndex], length: lineLength[lineIndex], span: span)
        }
    }

    /// The runs of characters on one printed line within one line of words, in order.
    static func runs(lines: [Int], on onLine: [Int?]) -> [ClosedRange<Int>] {
        var runs: [ClosedRange<Int>] = []
        var start = 0
        for k in lines.indices where k + 1 == lines.count || lines[k + 1] != lines[k] || onLine[k + 1] != onLine[k] {
            runs.append(start...k)
            start = k + 1
        }
        return runs
    }

    /// A piece of words on a printed line: across the part its characters span (from
    /// one character to before another), or all of it; within a character or two of
    /// either end is the line's end.
    static func piece(_ text: String, of line: PagePictureReader.Line, length: Int, span: (Int, Int)?) -> PagePictureReader.Line {
        var placed = line
        placed.text = text
        guard let span, length > 0 else { return placed }
        let from = span.0 <= 1 ? 0 : min(span.0, length)
        let to = span.1 >= length - 1 ? length : max(span.1, from)
        let width = line.right - line.left
        placed.left = line.left + width * Double(from) / Double(length)
        placed.right = line.left + width * Double(to) / Double(length)
        return placed
    }
}
