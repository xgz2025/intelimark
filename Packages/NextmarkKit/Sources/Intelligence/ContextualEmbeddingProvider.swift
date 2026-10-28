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
import NaturalLanguage
import Model

/// Sentence vectors from `NLContextualEmbedding`, mean-pooled over its token vectors.
/// Works without Apple Intelligence (Docs/architecture.md §5.3). There is one model
/// per script (Latin, CJK…), so the model ID is part of every vector: an English
/// query is compared with English and French items, not with Japanese ones; full-text
/// search still covers those.
public actor ContextualEmbeddingProvider: EmbeddingProvider {
    /// Loaded models by identifier. Loading takes a moment, so models stay loaded.
    private var models: [String: NLContextualEmbedding] = [:]
    /// Each language's model identifier, and the languages without a model: looking a
    /// model up asks the system's language assets each time (and logs about it).
    private var modelIDsByLanguage: [String: String] = [:]
    private var languagesWithoutModel: Set<String> = []
    /// What `isCurrent` found, by model ID: the models don't change while the app runs.
    private var currentModelIDs: [String: Bool] = [:]
    /// Models whose download just failed, and when to try again. Until then embedding
    /// fails at once.
    private var unavailableUntil: [String: Date] = [:]
    static let retryDownloadAfter: TimeInterval = 10 * 60
    /// Models being downloaded, since when: embedding fails at once meanwhile, and the
    /// download isn't asked for again unless it's been this long without an answer.
    private var downloadsAsked: [String: Date] = [:]
    static let downloadAnswerWithin: TimeInterval = 10 * 60

    public init() {}

    public func embed(_ text: String) async throws -> TextEmbedding {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw EmbeddingError.emptyText }
        let language = NLLanguageRecognizer.dominantLanguage(for: String(trimmed.prefix(1_000)))
        let model = try await loadedModel(for: language)
        // Our estimate counts more tokens than the model's tokenizer, so this fits.
        let input = TokenBudget.truncate(trimmed, to: model.maximumSequenceLength)
        let result = try model.embeddingResult(for: input, language: language)
        var pool = VectorPool()
        result.enumerateTokenVectors(in: input.startIndex..<input.endIndex) { vector, _ in
            pool.add(vector)
            return true
        }
        guard let vector = pool.unitMean else { throw EmbeddingError.emptyText }
        return TextEmbedding(modelID: Self.modelID(of: model), vector: vector)
    }

    public func isCurrent(_ modelID: String) async -> Bool {
        if let known = currentModelIDs[modelID] { return known }
        let parts = modelID.split(separator: "#", maxSplits: 1).map(String.init)
        let current = parts.count == 2 && NLContextualEmbedding(modelIdentifier: parts[0]).map(Self.modelID) == modelID
        currentModelIDs[modelID] = current
        return current
    }

    /// Whether the model for a language is already on this device.
    public static func hasAssets(forLanguage code: String) -> Bool {
        NLContextualEmbedding(language: NLLanguage(rawValue: code))?.hasAvailableAssets ?? false
    }

    static func modelID(of model: NLContextualEmbedding) -> String {
        "\(model.modelIdentifier)#\(model.revision)"
    }

    private func loadedModel(for language: NLLanguage?) async throws -> NLContextualEmbedding {
        // English only when no language was detected: a language without a model is
        // skipped (full-text search still finds it), not embedded with the wrong one.
        let languageKey = (language ?? .english).rawValue
        if languagesWithoutModel.contains(languageKey) { throw EmbeddingError.unsupportedLanguage }
        if let id = modelIDsByLanguage[languageKey], let loaded = models[id] { return loaded }
        guard let candidate = NLContextualEmbedding(language: language ?? .english) else {
            languagesWithoutModel.insert(languageKey)
            throw EmbeddingError.unsupportedLanguage
        }
        modelIDsByLanguage[languageKey] = candidate.modelIdentifier
        if let loaded = models[candidate.modelIdentifier] { return loaded }
        if let until = unavailableUntil[candidate.modelIdentifier], until > Date() {
            throw EmbeddingError.assetsUnavailable
        }
        if !candidate.hasAvailableAssets {
            // Not waited for: on a slow network the download would hold the queue, and
            // everything after it, for minutes. It goes on in the background; the job
            // is tried again later and finds the model there.
            askForDownload(of: candidate)
            throw EmbeddingError.assetsUnavailable
        }
        try candidate.load()
        models[candidate.modelIdentifier] = candidate
        return candidate
    }

    private func askForDownload(of model: NLContextualEmbedding) {
        let id = model.modelIdentifier
        if let asked = downloadsAsked[id], Date().timeIntervalSince(asked) < Self.downloadAnswerWithin { return }
        downloadsAsked[id] = Date()
        // The answer arrives on a framework queue, hence @Sendable.
        model.requestAssets { @Sendable [weak self] result, _ in
            let available = result == .available
            Task { await self?.downloadEnded(id, available: available) }
        }
    }

    private func downloadEnded(_ id: String, available: Bool) {
        downloadsAsked[id] = nil
        // Arrived: the next embedding loads it. Failed: asked again in a while.
        unavailableUntil[id] = available ? nil : Date().addingTimeInterval(Self.retryDownloadAfter)
    }
}
