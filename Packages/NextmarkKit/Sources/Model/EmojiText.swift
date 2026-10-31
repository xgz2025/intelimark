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

/// A group's icon is one emoji: what's typed for it keeps the last emoji in it, and
/// nothing else (letters, digits and punctuation aren't icons).
public enum EmojiText {
    /// The last emoji in the text, whole (with its skin tone, joined people, a flag's
    /// two letters), or nil when there's none.
    public static func lastEmoji(in text: String) -> String? {
        text.last(where: isEmoji).map(String.init)
    }

    /// Shown as an emoji: one that's drawn as an emoji by default (😀, 🧳), or one made so
    /// by its variation selector or a keycap (☺️, 1️⃣). A plain digit, "#" or "*" is
    /// text, though Unicode counts it among the emoji.
    public static func isEmoji(_ character: Character) -> Bool {
        let scalars = character.unicodeScalars
        guard let first = scalars.first else { return false }
        if scalars.contains(where: { $0.properties.isEmojiPresentation }) { return true }
        return first.properties.isEmoji && scalars.count > 1
            && scalars.contains { $0.value == 0xFE0F || $0.value == 0x20E3 || $0.value == 0x200D }
    }
}
