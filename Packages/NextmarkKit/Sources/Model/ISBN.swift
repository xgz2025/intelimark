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

/// A book's number, as its barcode (EAN-13, starting 978 or 979) or its older
/// ten-digit form gives it, checked by its check digit: always the thirteen-digit form.
public enum ISBN {
    /// "978-0-374-27563-1", "9780374275631" or "0374275637" → "9780374275631"; nil for
    /// anything else (another product's barcode, a misread digit).
    public static func normalized(_ text: String) -> String? {
        let characters = text.uppercased().filter { $0.isNumber || $0 == "X" }
        if characters.count == 13, characters.allSatisfy(\.isNumber),
           characters.hasPrefix("978") || characters.hasPrefix("979"), checks13(characters) {
            return characters
        }
        if characters.count == 10, checks10(characters) {
            let body = "978" + characters.prefix(9)
            return body + String(checkDigit13(body))
        }
        return nil
    }

    /// The first book number among a picture's barcodes.
    public static func first(in payloads: [String]) -> String? {
        payloads.lazy.compactMap(normalized).first
    }

    static func checks13(_ digits: String) -> Bool {
        let values = digits.compactMap(\.wholeNumberValue)
        guard values.count == 13 else { return false }
        return checkDigit13(String(digits.prefix(12))) == values[12]
    }

    static func checkDigit13(_ first12: String) -> Int {
        let values = first12.compactMap(\.wholeNumberValue)
        let sum = values.enumerated().reduce(0) { total, pair in total + pair.element * (pair.offset.isMultiple(of: 2) ? 1 : 3) }
        return (10 - sum % 10) % 10
    }

    static func checks10(_ characters: String) -> Bool {
        var sum = 0
        for (index, character) in characters.enumerated() {
            let value: Int
            if character == "X", index == 9 {
                value = 10
            } else if let digit = character.wholeNumberValue {
                value = digit
            } else {
                return false
            }
            sum += value * (10 - index)
        }
        return sum % 11 == 0
    }
}
