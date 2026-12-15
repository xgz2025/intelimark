//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

#if canImport(UniformTypeIdentifiers)
import Foundation
import UniformTypeIdentifiers
import Model

/// Turns a share extension's `NSExtensionItem`s into `SharedContent`, copying files
/// into the capture's payload directory. Runs no AI and keeps memory low: the share
/// extension must commit in well under a second (Docs/architecture.md §2).
///
/// The `NSItemProvider` callbacks arrive on background queues, so each one is wrapped
/// in a nonisolated helper with a `@Sendable` completion and resumed from the main actor.
public enum ShareItemLoader {
    @MainActor
    public static func load(inputItems: [Any], payloadDirectory: URL) async -> SharedContent {
        var content = SharedContent()
        var fileIndex = 0
        for case let item as NSExtensionItem in inputItems {
            if content.title == nil, let title = item.attributedTitle?.string, !title.isEmpty {
                content.title = title
            }
            for provider in item.attachments ?? [] {
                if provider.hasItemConformingToTypeIdentifier(UTType.propertyList.identifier) {
                    let page = await withCheckedContinuation { continuation in
                        loadPage(from: provider) { continuation.resume(returning: $0) }
                    }
                    // A page with no web link of its own isn't the one shared: with a PDF,
                    // Safari's script may run in another page (its Start Page) and say so.
                    if let page, let scheme = page.url?.scheme?.lowercased(), ["http", "https", "file"].contains(scheme) {
                        content.apply(page)
                    }
                    if content.url == nil, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                        // Safari's page script gave nothing, or no link (a page that blocks
                        // scripts, or one too big to read in time): the link itself still is.
                        let url = await withCheckedContinuation { continuation in
                            loadURL(from: provider) { continuation.resume(returning: $0) }
                        }
                        if content.url == nil { content.url = url }
                    }
                    // Still no link (a PDF Safari shows, on iPad): the document it shares.
                    if content.url == nil, let file = await copyAnyFile(from: provider, to: payloadDirectory, index: fileIndex) {
                        content.files.append(file)
                        fileIndex += 1
                    }
                    if content.url == nil, content.files.isEmpty { content.safariGaveNoLink = true }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
                          !provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                    let url = await withCheckedContinuation { continuation in
                        loadURL(from: provider) { continuation.resume(returning: $0) }
                    }
                    if content.url == nil { content.url = url }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier), !isFile(provider) {
                    var text = await withCheckedContinuation { continuation in
                        loadText(from: provider) { continuation.resume(returning: $0) }
                    }
                    if text?.isEmpty ?? true {
                        text = await withCheckedContinuation { continuation in
                            loadPlainTextItem(from: provider) { continuation.resume(returning: $0) }
                        }
                    }
                    if let text { content.appendText(String(text.prefix(maxInlineTextCharacters))) }
                } else if let file = await copyAnyFile(from: provider, to: payloadDirectory, index: fileIndex) {
                    content.files.append(file)
                    fileIndex += 1
                }
            }
        }
        // Still no link, text or file: the item's own words, as Safari gives them. Text
        // selected on a page and shared from the Mac's context menu comes only this way,
        // with no attachment; a link alone among them is the link.
        if content.isEmpty {
            for case let item as NSExtensionItem in inputItems {
                guard let text = item.attributedContentText?.string.trimmingCharacters(in: .whitespacesAndNewlines),
                      !text.isEmpty
                else { continue }
                if let link = SharedText.firstLink(in: text), text == link.absoluteString {
                    content.url = link
                } else {
                    content.appendText(String(text.prefix(maxInlineTextCharacters)))
                }
                break
            }
        }
        // A link from a shopping app with the words it shares beside it (Sephora's "Check out
        // this product at Sephora.com - … - Berry", Amazon's), given as the item's words when
        // its text attachment gave none: they name the variant chosen, which the link,
        // the same for every one, doesn't. Not Safari's: its page script says more.
        if content.url != nil, content.page == nil, content.text?.isEmpty ?? true {
            for case let item as NSExtensionItem in inputItems {
                guard let text = item.attributedContentText?.string.trimmingCharacters(in: .whitespacesAndNewlines),
                      !text.isEmpty, text != content.url?.absoluteString, SharedText.firstLink(in: text)?.absoluteString != text
                else { continue }
                content.appendText(String(text.prefix(maxInlineTextCharacters)))
                break
            }
        }
        // Still no link, with a title or words from elsewhere: the item's own words, when
        // they're a link alone (Safari may give the page's link only there).
        if content.url == nil {
            for case let item as NSExtensionItem in inputItems {
                guard let text = item.attributedContentText?.string.trimmingCharacters(in: .whitespacesAndNewlines),
                      let link = SharedText.firstLink(in: text), text == link.absoluteString
                else { continue }
                content.url = link
                break
            }
        }
        content.promoteLinkText()
        content.useFileNameAsTitle()
        return content
    }

    /// Shared text longer than this is cut; a text *file* is copied, never read into memory.
    static let maxInlineTextCharacters = 100_000

    /// A shared document (a .txt or source file from Files or Finder) rather than a
    /// snippet of text: it has a file name.
    static func isFile(_ provider: NSItemProvider) -> Bool {
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) { return true }
        // A name like "notes.txt", not text that happens to contain a dot ("v1.2 notes").
        guard let name = provider.suggestedName else { return false }
        let pathExtension = (name as NSString).pathExtension
        return !pathExtension.isEmpty && UTType(filenameExtension: pathExtension).map { !$0.isDynamic } == true
    }

    static func loadPage(from provider: NSItemProvider, completion: @escaping @Sendable (PageCapture?) -> Void) {
        let asked = Date()
        provider.loadItem(forTypeIdentifier: UTType.propertyList.identifier, options: nil) { loaded, error in
            // The results may come as the property list's data rather than its dictionary.
            let item: Any? = (loaded as? Data).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) } ?? (loaded as Any?)
            #if DEBUG
            let keys = ((item as? NSDictionary)?.allKeys as? [String])?.joined(separator: ",") ?? item.map { String(describing: type(of: $0)) } ?? "nothing"
            let scriptResults = (item as? NSDictionary)?[NSExtensionJavaScriptPreprocessingResultsKey] as? [String: Any]
            let scriptLink = (scriptResults?["url"] as? String).flatMap { URL(string: $0)?.host() } ?? "none"
            let took = String(format: "%.1f", Date().timeIntervalSince(asked))
            // Why Safari gave nothing, as it says: its error's domain, code and description.
            let why = (error as NSError?).map { " error \($0.domain) \($0.code): \($0.localizedDescription)" } ?? ""
            let script = scriptResults?["laterwise:ms"].map { " script \($0) ms" } ?? ""
            // The page's copy: its size or why it wasn't sent, and its drawn figures.
            let copied = (scriptResults?["laterwise:page"] as? String).map { "; \($0)" } ?? ""
            ShareDiagnostics.note(
                "page script item: [\(keys)], results \(scriptResults.map { "\($0.count) keys" } ?? "none"), link \(scriptLink), in \(took)s\(script)\(why)\(copied)"
            )
            #endif
            guard
                let dictionary = item as? NSDictionary,
                let results = dictionary[NSExtensionJavaScriptPreprocessingResultsKey] as? [String: Any]
            else {
                // Not the page script's results (Safari with a PDF, on iPad): any web link
                // in what came instead.
                completion(firstWebLink(in: item).map { PageCapture(dictionary: ["url": $0.absoluteString]) })
                return
            }
            var page = PageCapture(dictionary: results)
            if page.url?.scheme?.hasPrefix("http") != true, let link = firstWebLink(in: item) { page.url = link }
            completion(page)
        }
    }

    /// The provider's file, in its own type, or where its file link points (a file
    /// offered only as a link to it): copied into the payload directory.
    @MainActor
    static func copyAnyFile(from provider: NSItemProvider, to directory: URL, index: Int) async -> PayloadFile? {
        if let typeIdentifier = fileTypeIdentifier(of: provider) {
            return await withCheckedContinuation { continuation in
                copyFile(from: provider, typeIdentifier: typeIdentifier, to: directory, index: index) {
                    continuation.resume(returning: $0)
                }
            }
        }
        guard provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) else { return nil }
        return await withCheckedContinuation { continuation in
            copyLinkedFile(from: provider, to: directory, index: index) { continuation.resume(returning: $0) }
        }
    }

    static func copyLinkedFile(
        from provider: NSItemProvider,
        to directory: URL,
        index: Int,
        completion: @escaping @Sendable (PayloadFile?) -> Void
    ) {
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            let url = (item as? URL) ?? (item as? Data).flatMap { URL(dataRepresentation: $0, relativeTo: nil) }
            guard let url, url.isFileURL else {
                completion(nil)
                return
            }
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let fileName = "\(index)-\(url.lastPathComponent)"
            let destination = directory.appending(path: fileName)
            do {
                try FileManager.default.copyItem(at: url, to: destination)
                let size = try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize
                let type = UTType(filenameExtension: url.pathExtension)?.identifier ?? UTType.data.identifier
                completion(PayloadFile(fileName: fileName, contentType: type, byteSize: size.map { Int64($0) }))
            } catch {
                completion(nil)
            }
        }
    }

    /// The first http(s) link anywhere in a property list's values.
    static func firstWebLink(in value: Any?, depth: Int = 0) -> URL? {
        guard depth < 6, let value else { return nil }
        if let url = value as? URL { return url.scheme?.hasPrefix("http") == true ? url : nil }
        if let string = value as? String {
            guard string.hasPrefix("http://") || string.hasPrefix("https://"), let url = URL(string: string), url.host() != nil else { return nil }
            return url
        }
        if let dictionary = value as? NSDictionary {
            for child in dictionary.allValues {
                if let url = firstWebLink(in: child, depth: depth + 1) { return url }
            }
        }
        if let array = value as? NSArray {
            for child in array {
                if let url = firstWebLink(in: child, depth: depth + 1) { return url }
            }
        }
        return nil
    }

    static func loadURL(from provider: NSItemProvider, completion: @escaping @Sendable (URL?) -> Void) {
        _ = provider.loadObject(ofClass: URL.self) { url, _ in completion(url) }
    }

    /// The provider's text, where it reads as a string.
    static func loadText(from provider: NSItemProvider, completion: @escaping @Sendable (String?) -> Void) {
        guard provider.canLoadObject(ofClass: NSString.self) else {
            completion(nil)
            return
        }
        _ = provider.loadObject(ofClass: String.self) { text, _ in completion(text) }
    }

    /// The provider's text as the app gave it, where it doesn't read as a string: its
    /// plain-text item as a string, attributed text, UTF-8 data or a link.
    static func loadPlainTextItem(from provider: NSItemProvider, completion: @escaping @Sendable (String?) -> Void) {
        provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
            switch item {
            case let text as String: completion(text)
            case let text as NSAttributedString: completion(text.string)
            case let data as Data: completion(String(data: data, encoding: .utf8))
            case let url as URL: completion(url.absoluteString)
            default: completion(nil)
            }
        }
    }

    /// The type a provider's file comes in: not a link, nor Safari's page-script results.
    static func fileTypeIdentifier(of provider: NSItemProvider) -> String? {
        provider.registeredTypeIdentifiers.first {
            $0 != UTType.fileURL.identifier && $0 != UTType.url.identifier && $0 != UTType.propertyList.identifier
                && UTType($0)?.conforms(to: .propertyList) != true
        }
    }

    static func copyFile(
        from provider: NSItemProvider,
        typeIdentifier: String,
        to directory: URL,
        index: Int,
        completion: @escaping @Sendable (PayloadFile?) -> Void
    ) {
        _ = provider.loadFileRepresentation(forTypeIdentifier: typeIdentifier) { url, _ in
            // The temporary file only exists until this handler returns: copy synchronously.
            guard let url else {
                completion(nil)
                return
            }
            let fileName = "\(index)-\(url.lastPathComponent)"
            let destination = directory.appending(path: fileName)
            do {
                try FileManager.default.copyItem(at: url, to: destination)
                let size = try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize
                completion(PayloadFile(fileName: fileName, contentType: typeIdentifier, byteSize: size.map { Int64($0) }))
            } catch {
                completion(nil)
            }
        }
    }
}
#endif
