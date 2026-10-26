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
#if canImport(NaturalLanguage)
import NaturalLanguage
#endif

/// The language a picture's text is in, from a first reading of it: what text
/// recognition should try first when it reads it again. Vision reads a language best
/// when it's first among the ones asked for: a Chinese page read with English first
/// comes out "简老行对话" where it says "同步性对话".
public enum TextLanguage {
    /// The languages a second reading is worth it for, as Vision names them.
    static let latin = ["en", "de", "fr", "es", "it", "pt", "nl", "sv", "da", "nb", "pl", "cs", "tr", "ro", "id", "vi"]

    /// "zh-Hans", "zh-Hant", "ja-JP", "ko-KR", or a Latin-script language ("de", "fr"):
    /// the one most of the text is in; nil when there's too little to tell.
    public static func dominant(in text: String) -> String? {
        var han = 0, kana = 0, hangul = 0, latinLetters = 0
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x4E00...0x9FFF, 0x3400...0x4DBF: han += 1
            case 0x3040...0x30FF: kana += 1
            case 0xAC00...0xD7AF: hangul += 1
            case 0x41...0x5A, 0x61...0x7A, 0xC0...0x24F: latinLetters += 1
            default: break
            }
        }
        // Japanese writes kana among its kanji; Chinese never does.
        if kana >= 3, kana * 10 >= han { return "ja-JP" }
        if hangul >= 3, hangul >= han { return "ko-KR" }
        // A Chinese page quoting English (its references) is still a Chinese page: one
        // character says what about four letters do.
        if han >= 4, han * 4 >= latinLetters { return isTraditional(text) ? "zh-Hant" : "zh-Hans" }
        guard latinLetters >= 20 else { return nil }
        return latinLanguage(of: text)
    }

    /// Whether `identifier` is the language `language` names (its script too, for Chinese).
    public static func isSame(_ language: Locale.Language, as identifier: String) -> Bool {
        let other = Locale.Language(identifier: identifier)
        guard language.languageCode == other.languageCode else { return false }
        return language.script == nil || other.script == nil || language.script == other.script
    }

    private static func isTraditional(_ text: String) -> Bool {
        #if canImport(NaturalLanguage)
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.simplifiedChinese, .traditionalChinese]
        recognizer.processString(String(text.prefix(2000)))
        return recognizer.dominantLanguage == .traditionalChinese
        #else
        return false
        #endif
    }

    private static func latinLanguage(of text: String) -> String? {
        #if canImport(NaturalLanguage)
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = latin.map { NLLanguage(rawValue: $0) }
        recognizer.processString(String(text.prefix(2000)))
        guard let (language, confidence) = recognizer.languageHypotheses(withMaximum: 1).first, confidence >= 0.5 else {
            return nil
        }
        return language.rawValue
        #else
        return nil
        #endif
    }
}
