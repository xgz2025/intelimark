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
import Testing
@testable import Extraction

struct TextLanguageTests {
    @Test func aChinesePageQuotingEnglishIsChinese() {
        let page = """
            同步性对话（Oppenheim, Koren-Kaire, & Sagi-Schwartz, 2007）；而且缺乏迎接
            挑战的热情（Moss & St-Laurent, 2001），在向大学过渡时，难以建设性地应
            对社交和学习压力（Larose, Bernier, Tarabulsy, 2005）
            """
        #expect(TextLanguage.dominant(in: page) == "zh-Hans")
    }

    @Test func kanaMakesItJapanese() {
        #expect(TextLanguage.dominant(in: "本体価格 398円 税込 429円 おいしい牛乳 1000ml") == "ja-JP")
    }

    @Test func latinScriptTextIsTold() {
        #expect(TextLanguage.dominant(in: "Frische Vollmilch aus der Region, 3,5 % Fett. Grundpreis je Liter") == "de")
        #expect(TextLanguage.dominant(in: "Lait demi-écrémé de nos régions, la bouteille d'un litre") == "fr")
        // Too little to tell.
        #expect(TextLanguage.dominant(in: "1,99 €") == nil)
    }

    @Test func languagesCompareByCodeAndChineseScript() {
        #expect(TextLanguage.isSame(Locale.Language(identifier: "zh-Hans"), as: "zh-Hans"))
        #expect(!TextLanguage.isSame(Locale.Language(identifier: "zh-Hans"), as: "zh-Hant"))
        #expect(TextLanguage.isSame(Locale.Language(identifier: "de-DE"), as: "de"))
        #expect(!TextLanguage.isSame(Locale.Language(identifier: "en-US"), as: "ja-JP"))
    }
}
