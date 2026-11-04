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
import Model

struct ISBNTests {
    @Test func aBooksBarcodeIsItsISBN() {
        #expect(ISBN.normalized("9780374275631") == "9780374275631")
        #expect(ISBN.normalized("978-0-374-27563-1") == "9780374275631")
        // The ten-digit form, in its thirteen-digit one.
        #expect(ISBN.normalized("0374275637") == "9780374275631")
        #expect(ISBN.normalized("080442957X") == "9780804429573")
    }

    @Test func anotherBarcodeOrAMisreadDigitIsNone() {
        #expect(ISBN.normalized("9780374275632") == nil)     // its check digit doesn't agree
        #expect(ISBN.normalized("4006381333931") == nil)     // a product's EAN, not a book's
        #expect(ISBN.first(in: ["4006381333931", "9780374275631"]) == "9780374275631")
    }
}
