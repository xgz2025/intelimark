//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//
#if canImport(UIKit) || canImport(AppKit)
import Foundation
import NaturalLanguage
import Model
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// The device's spelling dictionary, in the text's own language: which words split by a
/// hyphen at a line's end are words when joined ("infor-" "mation" is "information";
/// "well-" "known" stays "well-known").
enum WordChecker {
    /// The words among `words` the dictionary knows, in the language `sample` is written
    /// in; nil where it has no dictionary for that language.
    @MainActor
    static func knownWords(among words: Set<String>, in sample: String) -> Set<String>? {
        guard !words.isEmpty, let code = NLLanguageRecognizer.dominantLanguage(for: sample)?.rawValue else { return nil }
        #if canImport(UIKit)
        let available = UITextChecker.availableLanguages
        #else
        let available = NSSpellChecker.shared.availableLanguages
        #endif
        guard let language = available.first(where: { $0 == code || $0.hasPrefix(code + "_") || $0.hasPrefix(code + "-") })
        else { return nil }
        #if canImport(UIKit)
        let checker = UITextChecker()
        return words.filter { word in
            let range = NSRange(location: 0, length: (word as NSString).length)
            return checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: language).location == NSNotFound
        }
        #else
        let checker = NSSpellChecker.shared
        return words.filter { word in
            checker.checkSpelling(of: word, startingAt: 0, language: language, wrap: false, inSpellDocumentWithTag: 0, wordCount: nil)
                .location == NSNotFound
        }
        #endif
    }
}

extension PageTextLayout {
    /// The scan's text laid out, its words split at a line's end looked up in this
    /// device's dictionary, in the scan's language.
    public static func checkedLayout(of transcript: BookTranscript) async -> LaidOutText {
        let split = splitWords(in: transcript)
        let known = split.isEmpty ? nil : await WordChecker.knownWords(among: split, in: transcript.text ?? "")
        return layout(of: transcript, knownWords: known)
    }
}
#endif
