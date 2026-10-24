//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

#if os(iOS)
import SwiftUI
import UIKit
import VisionKit
import UniformTypeIdentifiers
import Model
import Capture
import Extraction
import DesignSystem

/// The system's document scanner: it finds the page, straightens it and takes as many
/// as the person scans. Hands back the pages, or none when cancelled.
struct DocumentScanner: UIViewControllerRepresentable {
    let onFinish: ([UIImage]) -> Void

    static var isSupported: Bool { VNDocumentCameraViewController.isSupported }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scanner = VNDocumentCameraViewController()
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: ([UIImage]) -> Void

        init(onFinish: @escaping ([UIImage]) -> Void) {
            self.onFinish = onFinish
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            onFinish((0..<scan.pageCount).map { scan.imageOfPage(at: $0) })
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onFinish([])
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: any Error) {
            onFinish([])
        }
    }
}

/// Scanned pages of a book, saved to read or refer to later: one item per page,
/// titled by the book and the page's printed number, kept together in the book's group.
/// The pictures stay in Laterwise (not Photos), at a size that reads well.
struct BookPageSheet: View {
    let pages: [UIImage]
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @AppStorage(BookPage.lastBookKey) private var lastBook = ""
    @State private var book = ""
    @State private var books: [String] = []
    @State private var intent: Intent? = .reference
    @State private var note = ""
    @State private var progress: Int?
    @State private var error: String?

    /// A page's longest side, in pixels: small type stays readable zoomed in.
    static let longestSide: CGFloat = 2400

    private var trimmedBook: String { book.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(pages.enumerated()), id: \.offset) { _, page in
                                Image(uiImage: page)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 72, height: 96)
                                    .clipShape(.rect(cornerRadius: 6, style: .continuous))
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } footer: {
                    Text("^[\(pages.count) page](inflect: true). Each is saved on its own, titled with its page number when it's printed on the page.")
                }
                Section {
                    TextField("Book Title", text: $book)
                        .textInputAutocapitalization(.words)
                    let others = books.filter { $0.localizedCaseInsensitiveCompare(trimmedBook) != .orderedSame }.prefix(6)
                    if !others.isEmpty {
                        FlowLayout(spacing: 8, lineSpacing: 8) {
                            ForEach(Array(others), id: \.self) { title in
                                Button {
                                    book = title
                                } label: {
                                    Label(title, systemImage: "book.closed")
                                        .font(.callout)
                                        .lineLimit(1)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.secondary.opacity(0.12), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("Book")
                } footer: {
                    Text("A book's pages are kept together in its own group.")
                }
                Section("Why are you saving this?") {
                    IntentPicker(selection: $intent)
                }
                Section("Note") {
                    TextField("Optional", text: $note, axis: .vertical)
                        .lineLimit(1...4)
                }
                if let error {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle("Save Book Pages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(progress != nil)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if let progress {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.small)
                            Text("\(progress) of \(pages.count)").monospacedDigit()
                        }
                    } else {
                        Button("Save") { save() }
                            .disabled(trimmedBook.isEmpty)
                    }
                }
            }
            .interactiveDismissDisabled(progress != nil)
            .task {
                if book.isEmpty { book = lastBook }
                books = (try? await services.groups.bookTitles()) ?? []
            }
        }
    }

    private func save() {
        let (title, intent, note) = (trimmedBook, intent, note.trimmingCharacters(in: .whitespacesAndNewlines))
        let (pages, store, groups, refresh) = (pages, services.captureStore, services.groups, services.refresh)
        progress = 0
        error = nil
        Task {
            do {
                let groupID = try await groups.bookGroup(named: title)
                let device = DeviceIdentity.current()
                for (index, page) in pages.enumerated() {
                    progress = index + 1
                    guard let data = Self.jpeg(page) else { continue }
                    let id = ULID()
                    let file = try store.addPayload(data, fileName: "0-page.jpg", contentType: .jpeg, for: id)
                    // Its printed number, read on this device from its first and last lines.
                    let number = BookPage.pageNumber(in: await PagePictureReader.recognizedLines(picture: data))
                    try store.commit(CaptureEnvelope(
                        id: id, device: device, surface: .inApp, payloadFiles: [file], userIntent: intent,
                        userNote: index == 0 && !note.isEmpty ? note : nil, userGroupID: groupID,
                        userTitle: Self.title(book: title, page: number)
                    ))
                }
                lastBook = title
                await refresh()
                dismiss()
            } catch {
                self.error = String(localized: "Couldn't save: \(error.localizedDescription)")
                progress = nil
            }
        }
    }

    /// "Thinking, Fast and Slow · p. 42", or the book alone where no number was read.
    static func title(book: String, page: String?) -> String {
        guard let page else { return book }
        return String(localized: "\(book) · p. \(page)")
    }

    /// The page as a JPEG no larger than `longestSide`: clear to read, a few hundred KB.
    static func jpeg(_ image: UIImage) -> Data? {
        let size = image.size
        let scale = min(1, longestSide / max(size.width, size.height, 1))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: 0.75)
    }
}
#endif
