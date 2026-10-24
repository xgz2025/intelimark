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
@testable import Extraction

struct ShelfTagTests {
    typealias Line = PagePictureReader.Line

    @Test func theTagsPriceIsTheLargestNotTheUnitPriceOrTheOldOne() {
        let lines = [
            Line(text: "Organic Bananas", height: 0.05, top: 0.05),
            Line(text: "Fairtrade, loose", height: 0.025, top: 0.12),
            Line(text: "$3.50", height: 0.2, top: 0.3),
            Line(text: "$1.17 per kg", height: 0.03, top: 0.6),
            Line(text: "Was $4.20", height: 0.04, top: 0.7),
            Line(text: "9 300601 123452", height: 0.02, top: 0.9),
        ]
        let reading = ShelfTag.read(lines: lines, barcodes: [], localCurrency: "AUD")
        #expect(reading.price == 3.5)
        #expect(reading.name == "Organic Bananas")
        #expect(reading.barcode == "9300601123452")
    }

    @Test func aPriceWithoutASignIsInTheLocalCurrency() {
        let lines = [
            Line(text: "Semi Skimmed Milk", height: 0.06, top: 0.05),
            Line(text: "4 Pints", height: 0.055, top: 0.12),
            Line(text: "£0.41/litre", height: 0.03, top: 0.5),
            Line(text: "1.55", height: 0.25, top: 0.3),
        ]
        let reading = ShelfTag.read(lines: lines, barcodes: [], localCurrency: "GBP")
        #expect(reading.price == 1.55)
        #expect(reading.currency == "GBP")
        // A second line in the same type is the name's too.
        #expect(reading.name == "Semi Skimmed Milk 4 Pints")
    }

    @Test func aChineseTagsUnitPriceAndMembersPriceArentThePrice() {
        let lines = [
            Line(text: "金龙鱼大米 5kg", height: 0.05, top: 0.05),
            Line(text: "会员价 ¥35.80", height: 0.06, top: 0.4),
            Line(text: "¥39.90", height: 0.18, top: 0.25),
            Line(text: "单价 ¥7.98/kg", height: 0.03, top: 0.6),
        ]
        let reading = ShelfTag.read(lines: lines, barcodes: [], localCurrency: "CNY")
        #expect(reading.price == 39.9)
        #expect(reading.name == "金龙鱼大米 5kg")
    }

    @Test func theCamerasBarcodeComesFirstAndBooksArentProducts() {
        let lines = [Line(text: "Coffee Beans", height: 0.05, top: 0.1), Line(text: "$12.99", height: 0.2, top: 0.3)]
        let reading = ShelfTag.read(lines: lines, barcodes: ["9780141036144", "036000291452"], localCurrency: "USD")
        #expect(reading.barcode == "0036000291452")
        // A wrong check digit isn't a barcode read right.
        #expect(ShelfTag.productCode("036000291453") == nil)
        // A UPC-A is the EAN-13 the camera reads.
        #expect(ShelfTag.productCode("0036000291452") == "0036000291452")
        #expect(ShelfTag.productCode("5012345678900") == "5012345678900")
        #expect(ShelfTag.productCode("9780141036144") == nil)
    }
}
