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

    @Test func aChineseTagsLabelledFieldsAreRead() {
        let lines = [
            Line(text: "品名：蒙牛纯牛奶 250ml×24", height: 0.05, top: 0.1),
            Line(text: "产地：内蒙古", height: 0.04, top: 0.18),
            Line(text: "规格：250ml×24", height: 0.04, top: 0.24),
            Line(text: "零售价", height: 0.04, top: 0.32),
            Line(text: "69.90", height: 0.2, top: 0.36),
            Line(text: "价格举报电话：12315", height: 0.02, top: 0.9),
        ]
        let reading = ShelfTag.read(lines: lines, barcodes: [], localCurrency: "CNY")
        #expect(reading.name == "蒙牛纯牛奶 250ml×24")
        #expect(reading.price == 69.9)
        #expect(reading.currency == "CNY")
    }

    @Test func aJapaneseTagsPriceIsTheOneWithTax() {
        let lines = [
            Line(text: "おいしい牛乳", height: 0.06, top: 0.08),
            Line(text: "1000ml", height: 0.04, top: 0.16),
            Line(text: "本体価格", height: 0.03, top: 0.3),
            Line(text: "398", height: 0.25, top: 0.34),
            Line(text: "税込429円", height: 0.05, top: 0.62),
            Line(text: "100mlあたり42.9円", height: 0.02, top: 0.75),
        ]
        let reading = ShelfTag.read(lines: lines, barcodes: [], localCurrency: "JPY")
        #expect(reading.price == 429)
        #expect(reading.currency == "JPY")
        #expect(reading.name?.hasPrefix("おいしい牛乳") == true)
    }

    @Test func aGermanTagsCentsSetSmallAreTheirPrice() {
        let lines = [
            Line(text: "Bio Vollmilch 3,8 %", height: 0.06, top: 0.06, left: 0.05, right: 0.7),
            Line(text: "1 Liter", height: 0.05, top: 0.14, left: 0.05, right: 0.3),
            Line(text: "1", height: 0.3, top: 0.3, left: 0.4, right: 0.55),
            Line(text: "19", height: 0.12, top: 0.31, left: 0.56, right: 0.7),
            Line(text: "Grundpreis: 1 l = 1,19 €", height: 0.025, top: 0.8, left: 0.05, right: 0.6),
            Line(text: "statt 1,49 €", height: 0.03, top: 0.86, left: 0.05, right: 0.35),
        ]
        let reading = ShelfTag.read(lines: lines, barcodes: [], localCurrency: "EUR")
        #expect(reading.price == 1.19)
        #expect(reading.currency == "EUR")
        #expect(reading.name == "Bio Vollmilch 3,8 % 1 Liter")
    }

    @Test func frenchAndSpanishTagsSkipTheirUnitAndOldPrices() {
        let french = [
            Line(text: "Camembert de Normandie", height: 0.06, top: 0.08),
            Line(text: "2,49 €", height: 0.22, top: 0.3),
            Line(text: "Prix au kg : 9,96 €", height: 0.03, top: 0.7),
            Line(text: "au lieu de 2,99 €", height: 0.04, top: 0.78),
        ]
        let fromFrance = ShelfTag.read(lines: french, barcodes: [], localCurrency: "EUR")
        #expect(fromFrance.price == 2.49)
        #expect(fromFrance.name == "Camembert de Normandie")

        let spanish = [
            Line(text: "OFERTA", height: 0.07, top: 0.04),
            Line(text: "Aceite de oliva virgen extra", height: 0.05, top: 0.14),
            Line(text: "PVP 6,95 €", height: 0.15, top: 0.35),
            Line(text: "Precio por litro: 6,95 €", height: 0.03, top: 0.7),
            Line(text: "2 por 12 €", height: 0.06, top: 0.8),
        ]
        let fromSpain = ShelfTag.read(lines: spanish, barcodes: [], localCurrency: "EUR")
        #expect(fromSpain.price == 6.95)
        // The banner above it isn't the name.
        #expect(fromSpain.name == "Aceite de oliva virgen extra")
    }

    @Test func aWeightIsntAPrice() {
        let lines = [
            Line(text: "Granny Smith Apples", height: 0.06, top: 0.05),
            Line(text: "500 g", height: 0.1, top: 0.2),
            Line(text: "2.99", height: 0.08, top: 0.4),
        ]
        #expect(ShelfTag.read(lines: lines, barcodes: [], localCurrency: "USD").price == 2.99)
    }
}
