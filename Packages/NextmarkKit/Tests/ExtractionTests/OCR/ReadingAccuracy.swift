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

/// How far a reading is from a page's true text: the character error rate, the number
/// of characters to insert, delete or change to turn one into the other, over the true
/// text's length. Spaces and line breaks don't count, nor letter case, and characters
/// that print alike are taken as one (a full-width comma and a comma, curly and straight
/// quotes, Chinese and Latin full stops): what a reader can't be blamed for.
enum ReadingAccuracy {
    static func errorRate(truth: String, read: String) -> Double {
        let truth = normalized(truth)
        let read = normalized(read)
        guard !truth.isEmpty else { return read.isEmpty ? 0 : 1 }
        return Double(distance(truth, read)) / Double(truth.count)
    }

    static func normalized(_ text: String) -> [Character] {
        let folded = text.precomposedStringWithCompatibilityMapping.lowercased()
        let alike: [Character: Character] = [
            "‘": "'", "’": "'", "“": "\"", "”": "\"", "「": "\"", "」": "\"", "『": "\"", "』": "\"",
            "–": "-", "—": "-", "―": "-", "‐": "-", "。": ".", "、": ",", "・": "·", "•": "·",
        ]
        return folded.filter { !$0.isWhitespace }.map { alike[$0] ?? $0 }
    }

    /// The edit distance between two runs of characters, two rows at a time.
    static func distance(_ a: [Character], _ b: [Character]) -> Int {
        guard !a.isEmpty else { return b.count }
        guard !b.isEmpty else { return a.count }
        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            current[0] = i
            for j in 1...b.count {
                let change = previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)
                current[j] = min(change, previous[j] + 1, current[j - 1] + 1)
            }
            swap(&previous, &current)
        }
        return previous[b.count]
    }
}
