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

/// A page's lines of text in the order it's laid out: row by row from the top, each row
/// from the left. Text recognition gives its lines in an order of its own, which moves
/// with the page; a ticket's columns ("AMD" beside "DEL", a time under each) are read
/// the same way every time once its lines are put in rows.
enum PageRows {
    /// - Parameter lines: Each line's box, in the picture's normalized coordinates (the
    ///   origin at the bottom left, as Vision gives them), and its text.
    static func ordered(_ lines: [(box: CGRect, text: String)]) -> [String] {
        // Lines read as nothing (a region recognition couldn't read) leave no blank line.
        let lines = lines.filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
        guard lines.count > 1 else { return lines.map(\.text) }
        // A line many times taller than most (a watermark across the page, "SAMPLE") would
        // gather everything beside it into its row: it comes last.
        let heights = lines.map(\.box.height).sorted()
        let usual = heights[heights.count / 2]
        let tall = lines.filter { $0.box.height > usual * 3 }
        let rest = lines.filter { $0.box.height <= usual * 3 }.sorted { $0.box.midY > $1.box.midY }
        var rows: [(top: CGFloat, bottom: CGFloat, lines: [(box: CGRect, text: String)])] = []
        for line in rest {
            // In the row whose first line it's level with: its middle within that line's height.
            if let last = rows.last, line.box.midY <= last.top, line.box.midY >= last.bottom {
                rows[rows.count - 1].lines.append(line)
            } else {
                rows.append((line.box.maxY, line.box.minY, [line]))
            }
        }
        return rows.flatMap { row in row.lines.sorted { $0.box.minX < $1.box.minX }.map(\.text) } + tall.map(\.text)
    }
}
