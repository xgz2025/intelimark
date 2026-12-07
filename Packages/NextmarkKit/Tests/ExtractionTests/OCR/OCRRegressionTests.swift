//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//
#if os(macOS) && canImport(Vision)
import Foundation
import Testing
@testable import Extraction

/// The book scan reader against pages whose text is known (§3.1, C6): each page is read
/// as a scan's page is (`PagePictureReader.lines(picture:inColumns:)`, the document reader
/// and the text reader, the surer kept, in reading order) and its character error rate
/// measured. A change that reads worse fails here, on the Mac CI runs on.
///
/// Targets (Docs/release_1.1.0.md §3.1): 1% for clean English pages, 2% for clean Chinese
/// and Japanese set across. Worn pages have ceilings of their own, to catch a reading
/// that gets worse; Japanese set vertically is measured and reported, with no target yet.
@Suite(.serialized)
struct OCRRegressionTests {
    typealias Spec = SyntheticPage.Spec

    static let pages: [Spec] = {
        var pages: [Spec] = []
        // English: one column worn every way, a second passage, two columns, footnotes.
        for wear in [SyntheticPage.Wear.clean, .tilted, .soft, .shaded, .curved] {
            pages.append(Spec(language: .english, layout: .oneColumn, wear: wear))
        }
        pages += [
            Spec(language: .english, layout: .oneColumn, wear: .clean, passage: 1),
            Spec(language: .english, layout: .oneColumn, wear: .soft, passage: 1),
            Spec(language: .english, layout: .twoColumns, wear: .clean, passage: 1),
            Spec(language: .english, layout: .twoColumns, wear: .tilted),
            Spec(language: .english, layout: .twoColumns, wear: .shaded, passage: 1),
            Spec(language: .english, layout: .footnotes, wear: .clean),
            Spec(language: .english, layout: .footnotes, wear: .soft, passage: 1),
        ]
        // Simplified Chinese.
        for wear in [SyntheticPage.Wear.clean, .tilted, .soft, .shaded, .curved] {
            pages.append(Spec(language: .simplifiedChinese, layout: .oneColumn, wear: wear))
        }
        pages += [
            Spec(language: .simplifiedChinese, layout: .twoColumns, wear: .clean, passage: 1),
            Spec(language: .simplifiedChinese, layout: .twoColumns, wear: .shaded),
            Spec(language: .simplifiedChinese, layout: .footnotes, wear: .clean, passage: 1),
            Spec(language: .simplifiedChinese, layout: .footnotes, wear: .tilted),
        ]
        // Japanese, across and down.
        for wear in [SyntheticPage.Wear.clean, .tilted, .soft, .shaded] {
            pages.append(Spec(language: .japanese, layout: .oneColumn, wear: wear))
        }
        pages += [
            Spec(language: .japanese, layout: .twoColumns, wear: .clean, passage: 1),
            Spec(language: .japanese, layout: .footnotes, wear: .clean),
            Spec(language: .japanese, layout: .vertical, wear: .clean),
            Spec(language: .japanese, layout: .vertical, wear: .tilted, passage: 1),
            Spec(language: .japanese, layout: .vertical, wear: .soft),
        ]
        return pages
    }()

    /// The most a page's reading may get wrong; nil where it's only measured.
    static func ceiling(_ spec: Spec) -> Double? {
        if spec.layout == .vertical { return nil }
        let english = spec.language == .english
        switch spec.wear {
        case .clean: return english ? 0.01 : 0.02
        case .tilted, .shaded: return english ? 0.02 : 0.04
        case .soft: return english ? 0.04 : 0.06
        case .curved: return english ? 0.08 : 0.10
        }
    }

    @Test func theSetIsThirtyPages() {
        #expect(Self.pages.count == 30)
        #expect(Set(Self.pages.map(\.name)).count == 30)
    }

    @Test(arguments: OCRRegressionTests.pages)
    func pageIsReadWithinItsTarget(_ spec: Spec) async throws {
        let page = try #require(SyntheticPage.render(spec), "\(spec.name) couldn't be made")
        let lines = await PagePictureReader.lines(picture: page.jpeg, inColumns: true)
        let read = lines.map(\.text).joined(separator: "\n")
        let rate = ReadingAccuracy.errorRate(truth: page.truth, read: read)
        let ceiling = Self.ceiling(spec)
        let percent = String(format: "%.2f%%", rate * 100)
        print("OCR \(spec.name): \(percent)" + (ceiling.map { String(format: " (at most %.0f%%)", $0 * 100) } ?? " (measured)"))
        if let ceiling {
            // Where each line was found, to see why it was read out of order.
            let boxes = lines.map { String(format: "%.3f %.3f %.3f %.3f ", $0.top, $0.height, $0.left, $0.right) + $0.text }
            #expect(rate <= ceiling, "\(spec.name) read with \(percent) of characters wrong. Read (top, height, left, right):\n\(boxes.joined(separator: "\n"))")
        }
    }
}
#endif
