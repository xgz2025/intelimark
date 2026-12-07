//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//
#if os(macOS)
import Foundation
import CoreGraphics
import CoreText
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import Testing

/// Pages of a book, made here rather than photographed: the same pages on every run, and
/// no book's words reproduced. Their text is our own. Each is set as a book sets it (a
/// running head, a page number, one column or two, footnotes, or Japanese set
/// vertically) and then worn as a phone's photo of a book wears it: tilted, soft and
/// grainy, shaded, curved near the spine. Its true text is what was set on it, in the
/// order it's read.
enum SyntheticPage {
    enum Language: String, Sendable {
        case english = "en", simplifiedChinese = "zh-Hans", japanese = "ja"
    }

    enum Layout: String, Sendable {
        case oneColumn, twoColumns, footnotes, vertical
    }

    enum Wear: String, Sendable {
        case clean, tilted, soft, shaded, curved
    }

    struct Spec: Sendable, CustomTestStringConvertible {
        var language: Language
        var layout: Layout
        var wear: Wear
        var passage: Int = 0

        var name: String { "\(language.rawValue)-\(layout.rawValue)-\(wear.rawValue)\(passage > 0 ? "-\(passage + 1)" : "")" }
        var testDescription: String { name }
    }

    struct Rendered {
        var jpeg: Data
        var truth: String
    }

    /// An A5 page at about 200 dots an inch, as a phone's photo of a book page is once
    /// the scanner has cropped it.
    static let size = CGSize(width: 1240, height: 1754)

    static func render(_ spec: Spec) -> Rendered? {
        guard let context = CGContext(
            data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        // Paper, not pure white.
        context.setFillColor(CGColor(red: 0.98, green: 0.97, blue: 0.94, alpha: 1))
        context.fill(CGRect(origin: .zero, size: size))

        let text = SyntheticText.passage(spec.language, spec.passage)
        let margin: CGFloat = 120
        let top = size.height - 110
        var truth: [String] = []
        // The running head, then the body, then any footnotes, then the page's number:
        // the order they're read in, as the reader is asked to give them.
        truth.append(draw(SyntheticText.runningHead(spec.language), font: font(spec.language, size: 24),
                          in: CGRect(x: margin, y: top - 40, width: size.width - margin * 2, height: 40), centred: true, context: context))
        let bodyTop = top - 90
        let bottom: CGFloat = 150
        switch spec.layout {
        case .oneColumn:
            truth.append(draw(text, font: font(spec.language, size: 31), in: CGRect(
                x: margin, y: bottom, width: size.width - margin * 2, height: bodyTop - bottom
            ), context: context))
        case .twoColumns:
            let gutter: CGFloat = 50
            let width = (size.width - margin * 2 - gutter) / 2
            let body = font(spec.language, size: 27)
            let left = draw(text, font: body, in: CGRect(x: margin, y: bottom, width: width, height: bodyTop - bottom), context: context)
            let rest = String(text.dropFirst(left.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            let right = draw(rest, font: body, in: CGRect(x: margin + width + gutter, y: bottom, width: width, height: bodyTop - bottom), context: context)
            truth += [left, right]
        case .footnotes:
            let notesHeight: CGFloat = 230
            truth.append(draw(text, font: font(spec.language, size: 31), in: CGRect(
                x: margin, y: bottom + notesHeight + 30, width: size.width - margin * 2, height: bodyTop - bottom - notesHeight - 30
            ), context: context))
            context.setFillColor(CGColor(gray: 0.2, alpha: 1))
            context.fill(CGRect(x: margin, y: bottom + notesHeight + 10, width: 300, height: 2))
            truth.append(draw(SyntheticText.footnotes(spec.language), font: font(spec.language, size: 22), in: CGRect(
                x: margin, y: bottom, width: size.width - margin * 2, height: notesHeight
            ), context: context))
        case .vertical:
            truth.append(draw(text, font: font(spec.language, size: 31), in: CGRect(
                x: margin, y: bottom, width: size.width - margin * 2, height: bodyTop - bottom
            ), vertical: true, context: context))
        }
        truth.append(draw("\(42 + spec.passage)", font: font(spec.language, size: 24),
                          in: CGRect(x: margin, y: 70, width: size.width - margin * 2, height: 40), centred: true, context: context))

        guard let page = context.makeImage(), let worn = wear(page, spec.wear), let jpeg = jpeg(worn, quality: spec.wear == .soft ? 0.55 : 0.85)
        else { return nil }
        return Rendered(jpeg: jpeg, truth: truth.joined(separator: "\n"))
    }

    // MARK: Type

    /// A book's typeface for the language: a serif, as books are set.
    static func font(_ language: Language, size: CGFloat) -> CTFont {
        let names: [String] = switch language {
        case .english: ["Georgia", "Times New Roman"]
        case .simplifiedChinese: ["Songti SC", "STSong", "PingFang SC"]
        case .japanese: ["Hiragino Mincho ProN", "HiraMinProN-W3", "Hiragino Sans"]
        }
        for name in names {
            let font = CTFontCreateWithName(name as CFString, size, nil)
            if (CTFontCopyFamilyName(font) as String).lowercased().hasPrefix(name.lowercased().prefix(5)) { return font }
        }
        return CTFontCreateWithName(names[0] as CFString, size, nil)
    }

    /// Sets as much of `text` as fits in `rect` and gives back what was set.
    @discardableResult
    static func draw(_ text: String, font: CTFont, in rect: CGRect, centred: Bool = false, vertical: Bool = false, context: CGContext) -> String {
        let paragraph: CTParagraphStyle = {
            var alignment: CTTextAlignment = centred ? .center : .justified
            var spacing: CGFloat = CTFontGetSize(font) * 0.45
            return withUnsafeBytes(of: &alignment) { alignmentBytes in
                withUnsafeBytes(of: &spacing) { spacingBytes in
                    let settings = [
                        CTParagraphStyleSetting(spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: alignmentBytes.baseAddress!),
                        CTParagraphStyleSetting(spec: .lineSpacingAdjustment, valueSize: MemoryLayout<CGFloat>.size, value: spacingBytes.baseAddress!),
                    ]
                    return CTParagraphStyleCreate(settings, settings.count)
                }
            }
        }()
        var attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0.08, alpha: 1),
            NSAttributedString.Key(kCTParagraphStyleAttributeName as String): paragraph,
        ]
        if vertical { attributes[NSAttributedString.Key(kCTVerticalFormsAttributeName as String)] = true }
        let string = NSAttributedString(string: text, attributes: attributes)
        let setter = CTFramesetterCreateWithAttributedString(string as CFAttributedString)
        let frameAttributes: [String: Any] = vertical ? [kCTFrameProgressionAttributeName as String: CTFrameProgression.rightToLeft.rawValue] : [:]
        let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), CGPath(rect: rect, transform: nil), frameAttributes as CFDictionary)
        CTFrameDraw(frame, context)
        let visible = CTFrameGetVisibleStringRange(frame)
        guard let range = Range(NSRange(location: visible.location, length: visible.length), in: text) else { return "" }
        return String(text[range])
    }

    // MARK: Wear

    static func wear(_ page: CGImage, _ wear: Wear) -> CGImage? {
        let image = CIImage(cgImage: page)
        let extent = image.extent
        let paper = CIImage(color: CIColor(red: 0.98, green: 0.97, blue: 0.94)).cropped(to: extent)
        var worn: CIImage
        switch wear {
        case .clean:
            worn = image
        case .tilted:
            // A page photographed a little askew, the scanner not quite straightening it.
            let turn = CGAffineTransform(translationX: extent.midX, y: extent.midY).rotated(by: 1.6 * .pi / 180)
                .translatedBy(x: -extent.midX, y: -extent.midY)
            worn = image.transformed(by: turn).composited(over: paper).cropped(to: extent)
        case .soft:
            // Out of focus a little, and grainy, as in dim light.
            let blurred = image.clampedToExtent().applyingGaussianBlur(sigma: 1.1).cropped(to: extent)
            let grain = CIFilter(name: "CIRandomGenerator")?.outputImage?.cropped(to: extent)
                .applyingFilter("CIColorMatrix", parameters: [
                    "inputRVector": CIVector(x: 0.12, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0.12, y: 0, z: 0, w: 0),
                    "inputBVector": CIVector(x: 0.12, y: 0, z: 0, w: 0), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                    "inputBiasVector": CIVector(x: -0.06, y: -0.06, z: -0.06, w: 0),
                ])
            worn = grain.map { blurred.applyingFilter("CIAdditionCompositing", parameters: [kCIInputBackgroundImageKey: $0]) } ?? blurred
        case .shaded:
            // A hand's or a lamp's shadow across the page.
            worn = image.applyingFilter("CIMultiplyCompositing", parameters: [kCIInputBackgroundImageKey: shade(extent, darkest: 0.62)])
        case .curved:
            // Lines bowing as the page curves into the spine on the left, darker there.
            let bowed = image.applyingFilter("CIBumpDistortionLinear", parameters: [
                kCIInputCenterKey: CIVector(x: extent.minX + 60, y: extent.midY), kCIInputRadiusKey: 260,
                kCIInputAngleKey: Double.pi / 2, kCIInputScaleKey: -0.35,
            ]).composited(over: paper).cropped(to: extent)
            worn = bowed.applyingFilter("CIMultiplyCompositing", parameters: [kCIInputBackgroundImageKey: shade(extent, darkest: 0.75)])
        }
        return CIContext(options: [.useSoftwareRenderer: false]).createCGImage(worn.cropped(to: extent), from: extent)
    }

    /// Grey to white across the page, from its left.
    static func shade(_ extent: CGRect, darkest: CGFloat) -> CIImage {
        let gradient = CIFilter(name: "CILinearGradient", parameters: [
            "inputPoint0": CIVector(x: extent.minX, y: extent.midY), "inputPoint1": CIVector(x: extent.minX + extent.width * 0.6, y: extent.midY),
            "inputColor0": CIColor(red: darkest, green: darkest, blue: darkest), "inputColor1": CIColor(red: 1, green: 1, blue: 1),
        ])
        return (gradient?.outputImage ?? CIImage(color: .white)).cropped(to: extent)
    }

    static func jpeg(_ image: CGImage, quality: Double) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality as String: quality] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
#endif
