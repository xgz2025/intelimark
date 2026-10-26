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

    /// A picture's text, read in its own language: once in the person's languages, then,
    /// when most of what was read is in another (a Chinese book on an English iPhone, a
    /// German price tag), again with that language first. Vision reads a language best
    /// first among those asked for, correcting its words as that language spells them.
    public static func recognizedText(
        _ perform: (RecognizeTextRequest) async throws -> [RecognizedTextObservation]
    ) async throws -> [RecognizedTextObservation] {
        let request = textRequest()
        let observations = try await perform(request)
        let text = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        guard let language = TextLanguage.dominant(in: text),
              let lead = request.recognitionLanguages.first, !TextLanguage.isSame(lead, as: language)
        else { return observations }
        var again = textRequest(preferred: [language] + Locale.preferredLanguages)
        // Not guessed again: it's known now.
        again.automaticallyDetectsLanguage = false
        guard let reread = try? await perform(again), !reread.isEmpty else { return observations }
        return reread
    }

    /// Reads text in the person's languages as well as English: a Chinese receipt,
    /// a Japanese menu. Vision otherwise reads English only.
    static func textRequest(preferred: [String] = Locale.preferredLanguages) -> RecognizeTextRequest {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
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
