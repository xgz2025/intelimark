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
@testable import Extraction

struct ReadingAccuracyTests {
    @Test func aPerfectReadingHasNoErrors() {
        #expect(ReadingAccuracy.errorRate(truth: "The mind is a machine.", read: "the mind is a\nmachine.") == 0)
        #expect(ReadingAccuracy.errorRate(truth: "成年人的依恋关系，", read: "成年人的依恋关系,") == 0)
        #expect(ReadingAccuracy.errorRate(truth: "“Quoted” — text", read: "\"Quoted\" - text") == 0)
    }

    @Test func eachWrongCharacterCounts() {
        // One changed, one missing, one extra, over ten characters.
        #expect(ReadingAccuracy.errorRate(truth: "abcdefghij", read: "abXdefghijk") == 0.2)
        #expect(ReadingAccuracy.errorRate(truth: "abcdefghij", read: "abcdfghij") == 0.1)
        #expect(ReadingAccuracy.errorRate(truth: "abc", read: "") == 1)
        #expect(ReadingAccuracy.errorRate(truth: "", read: "") == 0)
    }

    /// Columns read across are far from the page's text.
    @Test func columnsReadAcrossAreWrong() {
        let truth = "aaaa bbbb cccc dddd"
        #expect(ReadingAccuracy.errorRate(truth: truth, read: "aaaa cccc bbbb dddd") >= 0.4)
    }
}
