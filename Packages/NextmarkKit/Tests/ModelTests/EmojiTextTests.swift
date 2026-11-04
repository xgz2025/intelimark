//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Testing
@testable import Model

struct EmojiTextTests {
    /// A group's icon keeps one emoji, the last typed, whole; text isn't one.
    @Test func onlyTheLastEmojiIsKept() {
        #expect(EmojiText.lastEmoji(in: "🧳") == "🧳")
        #expect(EmojiText.lastEmoji(in: "🧳🍜") == "🍜")
        #expect(EmojiText.lastEmoji(in: "Trip ✈️") == "✈️")
        #expect(EmojiText.lastEmoji(in: "👍🏽") == "👍🏽")
        #expect(EmojiText.lastEmoji(in: "👨‍👩‍👧") == "👨‍👩‍👧")
        #expect(EmojiText.lastEmoji(in: "🇯🇵") == "🇯🇵")
        #expect(EmojiText.lastEmoji(in: "1️⃣") == "1️⃣")
        #expect(EmojiText.lastEmoji(in: "abc") == nil)
        #expect(EmojiText.lastEmoji(in: "12#*") == nil)
        #expect(EmojiText.lastEmoji(in: "旅行") == nil)
        #expect(EmojiText.lastEmoji(in: "") == nil)
    }
}
