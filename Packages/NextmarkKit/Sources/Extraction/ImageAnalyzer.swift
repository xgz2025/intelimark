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

/// What Vision finds in an image: text, coarse labels and barcode payloads.
public struct ImageAnalysis: Sendable, Equatable {
    public var text: String?
    public var labels: [String]
    public var barcodes: [String]

    public init(text: String? = nil, labels: [String] = [], barcodes: [String] = []) {
        self.text = text
        self.labels = labels
        self.barcodes = barcodes
    }
}

public protocol ImageAnalyzing: Sendable {
    func analyze(imageAt url: URL) async throws -> ImageAnalysis
    func analyze(imageData data: Data) async throws -> ImageAnalysis
    /// A page as a picture (a PDF's that has no words of its own): its text in rows as
    /// it's laid out, and its barcodes.
    func analyze(pageData data: Data) async throws -> ImageAnalysis
}

extension ImageAnalyzing {
    public func analyze(pageData data: Data) async throws -> ImageAnalysis {
        try await analyze(imageData: data)
    }
}

#if canImport(Vision)
import Vision

/// On-device OCR, classification and barcode detection (Docs/architecture.md §5.2).
/// Works on every device, with or without Apple Intelligence.
public struct VisionImageAnalyzer: ImageAnalyzing {
    static let minimumLabelConfidence: Float = 0.35
    static let maxLabels = 8

    public init() {}

    public func analyze(imageAt url: URL) async throws -> ImageAnalysis {
        let text = try await Self.recognizedText { try await $0.perform(on: url) }
        let labels = (try? await ClassifyImageRequest().perform(on: url)) ?? []
        let barcodes = (try? await DetectBarcodesRequest().perform(on: url)) ?? []
        return Self.analysis(text: text, labels: labels, barcodes: barcodes)
    }

    public func analyze(imageData data: Data) async throws -> ImageAnalysis {
        let text = try await Self.recognizedText { try await $0.perform(on: data) }
        let labels = (try? await ClassifyImageRequest().perform(on: data)) ?? []
        let barcodes = (try? await DetectBarcodesRequest().perform(on: data)) ?? []
        return Self.analysis(text: text, labels: labels, barcodes: barcodes)
    }

    public func analyze(pageData data: Data) async throws -> ImageAnalysis {
        // A ticket's or an itinerary's small type too, by both readers.
        let text = await Self.pageText(data, smallType: true)
        let barcodes = (try? await DetectBarcodesRequest().perform(on: data)) ?? []
        var analysis = Self.analysis(text: [], labels: [], barcodes: barcodes)
        let rows = PageRows.ordered(text.compactMap { observation in
            observation.topCandidates(1).first.map { (box: observation.boundingBox.cgRect, text: $0.string) }
        })
        analysis.text = rows.isEmpty ? nil : rows.joined(separator: "\n")
        return analysis
    }

    /// A picture's text, read in its own language: once in the person's languages, then,
    /// when most of what was read is in another (a Chinese book on an English iPhone, a
    /// German price tag), again with that language first. Vision reads a language best
    /// first among those asked for, correcting its words as that language spells them.
    ///
    /// - Parameter smallType: Text down to a 250th of the picture's height (a page's
    ///   small print), not only to a 100th.
    public static func recognizedText(
        smallType: Bool = false,
        _ perform: (RecognizeTextRequest) async throws -> [RecognizedTextObservation]
    ) async throws -> [RecognizedTextObservation] {
        let request = textRequest(smallType: smallType)
        let observations = try await perform(request)
        let text = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        guard let language = TextLanguage.dominant(in: text),
              let lead = request.recognitionLanguages.first, !TextLanguage.isSame(lead, as: language)
        else { return observations }
        var again = textRequest(preferred: [language] + Locale.preferredLanguages, smallType: smallType)
        // Not guessed again: it's known now.
        again.automaticallyDetectsLanguage = false
        // Kept only when it's surer of more of its words: the language can be guessed
        // wrong from a few words (an English ticket's codes and names taken for Danish),
        // and read in that language its words come out misspelled or not at all.
        guard let reread = try? await perform(again), !reread.isEmpty, certainty(of: reread) > certainty(of: observations)
        else { return observations }
        return reread
    }

    /// A page of text (a book's, a price tag), read as well as this device can: by the
    /// document reader, which knows 26 languages and a page's layout, and by the text
    /// reader in the page's own language; the reading surer of more of its words is kept.
    public static func pageText(_ data: Data, smallType: Bool = false) async -> [RecognizedTextObservation] {
        // One after the other: each keeps the device busy, and side by side they'd hold
        // the threads other work is waiting for.
        let page = await documentLines(data)
        let text = (try? await recognizedText(smallType: smallType) { try await $0.perform(on: data) }) ?? []
        var best = certainty(of: page) > certainty(of: text) ? page : text
        // A page's small print (a ticket's) also in English first, its language not
        // guessed: guessed region by region, an English ticket's lines came out in Thai or
        // Chinese, or empty. Kept when it's surer of more of its words.
        if smallType {
            var english = textRequest(preferred: ["en-US"] + Locale.preferredLanguages, smallType: true)
            english.automaticallyDetectsLanguage = false
            if let read = try? await english.perform(on: data), certainty(of: read) > certainty(of: best) { best = read }
        }
        return best
    }

    /// The document reader's lines, in reading order; none if it found no document.
    static func documentLines(_ data: Data) async -> [RecognizedTextObservation] {
        guard let document = try? await RecognizeDocumentsRequest().perform(on: data).first?.document else { return [] }
        return document.text.lines
    }

    /// How much of a reading is words read surely: each line's characters, by how sure
    /// the reader was of it.
    static func certainty(of lines: [RecognizedTextObservation]) -> Double {
        lines.reduce(0) { total, line in
            guard let best = line.topCandidates(1).first else { return total }
            return total + Double(best.confidence) * Double(best.string.count)
        }
    }

    /// Reads text in the person's languages as well as English: a Chinese receipt,
    /// a Japanese menu. Vision otherwise reads English only.
    static func textRequest(preferred: [String] = Locale.preferredLanguages, smallType: Bool = false) -> RecognizeTextRequest {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        // Small type too: by default text under a 32nd of the picture's height is passed
        // over, and a book page's lines, a tag's small print or a screenshot's are smaller.
        request.minimumTextHeightFraction = smallType ? 0.004 : 0.01
        let supported = request.supportedRecognitionLanguages
        var languages: [Locale.Language] = []
        for identifier in preferred + ["en-US"] {
            let wanted = Locale.Language(identifier: identifier)
            let match = supported.first { candidate in
                candidate.languageCode == wanted.languageCode
                    && (candidate.script == nil || wanted.script == nil || candidate.script == wanted.script)
            }
            if let match, !languages.contains(match) { languages.append(match) }
        }
        if !languages.isEmpty { request.recognitionLanguages = languages }
        return request
    }

    static func analysis(
        text: [RecognizedTextObservation],
        labels: [ClassificationObservation],
        barcodes: [BarcodeObservation]
    ) -> ImageAnalysis {
        let lines = text.compactMap { $0.topCandidates(1).first?.string }
        let topLabels = labels
            .filter { $0.confidence >= minimumLabelConfidence }
            .sorted { $0.confidence > $1.confidence }
            .prefix(maxLabels)
            .map { $0.identifier.replacingOccurrences(of: "_", with: " ") }
        var payloads: [String] = []
        for payload in barcodes.compactMap(\.payloadString) where !payloads.contains(payload) {
            payloads.append(payload)
        }
        return ImageAnalysis(
            text: lines.isEmpty ? nil : lines.joined(separator: "\n"),
            labels: Array(topLabels),
            barcodes: payloads
        )
    }
}
#endif
