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
import CoreLocation
import MapKit
import Model
import Capture
import Library
import Extraction
import DesignSystem

/// The camera, taking one photo (a shelf's price tag). Hands back the photo, or nil
/// when cancelled.
struct PriceTagCamera: UIViewControllerRepresentable {
    let onFinish: (UIImage?) -> Void

    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void

        init(onFinish: @escaping (UIImage?) -> Void) {
            self.onFinish = onFinish
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}

/// The shops around the person, from Apple Maps: what a price tag was most likely
/// photographed in. The location is asked for only here, while it's in use, and isn't
/// kept. Asked for once; a fix waited for only once it's allowed.
@MainActor @Observable
final class ShopLocator: NSObject, CLLocationManagerDelegate {
    enum State: Equatable {
        case idle, asking, locating
        /// Location is off for Laterwise, or for the device.
        case denied
        case found([String])
        /// Located, but Apple Maps knows no shop around.
        case none
        /// No fix in time (indoors, say).
        case failed
    }

    private(set) var state = State.idle
    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var timeout: Task<Void, Never>?

    /// How far a shop may be, in meters: the one the person is standing in.
    static let radius: CLLocationDistance = 200

    var names: [String] {
        if case .found(let names) = state { return names }
        return []
    }

    func start() {
        guard state == .idle || state == .failed else { return }
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        respond(to: manager.authorizationStatus)
    }

    private func respond(to status: CLAuthorizationStatus) {
        switch status {
        case .notDetermined:
            state = .asking
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            guard state == .idle || state == .asking || state == .failed else { return }
            state = .locating
            manager.requestLocation()
            timeout?.cancel()
            timeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(20))
                guard !Task.isCancelled, let self, self.state == .locating else { return }
                self.manager.stopUpdatingLocation()
                self.state = .failed
            }
        default:
            state = .denied
        }
    }

    private func located(_ here: CLLocationCoordinate2D) {
        guard state == .locating else { return }
        timeout?.cancel()
        Task {
            let names = await Self.shops(around: here)
            state = names.isEmpty ? .none : .found(names)
        }
    }

    private func failed(_ error: any Error) {
        // Not known yet: Core Location keeps trying.
        if (error as? CLError)?.code == .locationUnknown { return }
        guard state == .locating else { return }
        timeout?.cancel()
        state = (error as? CLError)?.code == .denied ? .denied : .failed
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.respond(to: status) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let here = locations.last?.coordinate else { return }
        Task { @MainActor in self.located(here) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        Task { @MainActor in self.failed(error) }
    }

    /// The names of the shops around, the nearest first: the kinds that sell what tags
    /// price, else any place Apple Maps knows there, else a search for a supermarket.
    static func shops(around here: CLLocationCoordinate2D, limit: Int = 8) async -> [String] {
        let center = CLLocation(latitude: here.latitude, longitude: here.longitude)
        let shopping = MKLocalPointsOfInterestRequest(center: here, radius: radius)
        shopping.pointOfInterestFilter = MKPointOfInterestFilter(including: [
            .store, .foodMarket, .bakery, .pharmacy, .cafe,
        ])
        var items = (try? await MKLocalSearch(request: shopping).start())?.mapItems ?? []
        if items.isEmpty {
            items = (try? await MKLocalSearch(request: MKLocalPointsOfInterestRequest(center: here, radius: radius)).start())?.mapItems ?? []
        }
        if items.isEmpty {
            let search = MKLocalSearch.Request()
            search.naturalLanguageQuery = String(localized: "supermarket")
            search.region = MKCoordinateRegion(center: here, latitudinalMeters: 1000, longitudinalMeters: 1000)
            search.resultTypes = .pointOfInterest
            items = (try? await MKLocalSearch(request: search).start())?.mapItems ?? []
        }
        var names: [String] = []
        for item in items.sorted(by: { $0.location.distance(from: center) < $1.location.distance(from: center) }) {
            guard let name = item.name, !names.contains(name) else { continue }
            names.append(name)
            if names.count == limit { break }
        }
        return names
    }
}

/// A shelf's price tag, photographed in a shop: the product's name, its price and the
/// shop, read on this device and checked before they're saved. The same product saved
/// from the same shop before gets today's price added to its history; the same barcode
/// in another shop is the same product, to compare. The photo stays in Laterwise (not
/// Photos), at a size the tag reads well in.
struct PriceTagSheet: View {
    let photo: UIImage
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @State private var picture: Data?
    @State private var isReading = true
    @State private var name = ""
    @State private var priceText = ""
    @State private var currency = Locale.current.currency?.identifier
    @State private var barcode: String?
    @State private var shop = ""
    @State private var locator = ShopLocator()
    @State private var recent: [String] = []
    @State private var match: ItemRecord?
    @State private var intent: Intent? = .buy
    @State private var isSaving = false
    @State private var error: String?

    /// The photo's longest side, in pixels: the tag's small print stays readable.
    static let longestSide: CGFloat = 1600

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedShop: String { shop.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var price: Double? { ProductPriceSection.parse(priceText) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 220)
                        .clipShape(.rect(cornerRadius: 10, style: .continuous))
                        .overlay {
                            if isReading {
                                Label("Reading the tag…", systemImage: "text.viewfinder")
                                    .font(.callout)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(.regularMaterial, in: Capsule())
                            }
                        }
                        .accessibilityHidden(true)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section {
                    TextField("Product Name", text: $name, axis: .vertical)
                        .lineLimit(1...3)
                        .textInputAutocapitalization(.words)
                    LabeledContent("Price") {
                        HStack(spacing: 4) {
                            TextField("0.00", text: $priceText)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.decimalPad)
                            if let currency {
                                Text(ProductPriceSection.symbol(for: currency)).foregroundStyle(.secondary)
                            }
                        }
                    }
                    if let barcode {
                        LabeledContent("Barcode") {
                            Text(verbatim: barcode)
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                } header: {
                    Text("Product")
                } footer: {
                    Text("Read from the tag on this iPhone. Check it before saving.")
                }

                Section {
                    TextField("Shop", text: $shop)
                        .textInputAutocapitalization(.words)
                    shopChoices
                } header: {
                    Text("Shop")
                } footer: {
                    Text("Nearby shops come from Apple Maps, with your location used only while this is open.")
                }

                if let match {
                    Section {
                        matchRow(match)
                    }
                } else {
                    Section("Why are you saving this?") {
                        IntentPicker(selection: $intent)
                    }
                }

                if let error {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle("Save Price Tag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView().controlSize(.small)
                    } else {
                        Button(match == nil ? LocalizedStringKey("Save") : "Update") { save() }
                            .disabled(trimmedName.isEmpty || price == nil)
                    }
                }
            }
            .interactiveDismissDisabled(isSaving)
            .task { await read() }
            .task { await findShops() }
            // Standing in a shop: it's the one, more likely than the last one.
            .onChange(of: locator.names) { _, names in
                if let here = names.first, shop.isEmpty || shop == recent.first { shop = here }
            }
            // The product saved from this shop before: re-checked as the fields change.
            .task(id: MatchKey(name: trimmedName, shop: trimmedShop, barcode: barcode)) {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                guard !trimmedName.isEmpty else {
                    match = nil
                    return
                }
                match = try? await services.items.shelfProduct(barcode: barcode, name: trimmedName, store: trimmedShop)
            }
        }
    }

    private struct MatchKey: Equatable {
        let name: String
        let shop: String
        let barcode: String?
    }

    /// The shops around, then the ones tags were scanned in before.
    @ViewBuilder
    private var shopChoices: some View {
        let choices = (locator.names.map { ($0, "location.fill") } + recent.map { ($0, "clock") })
            .filter { $0.0.localizedCaseInsensitiveCompare(trimmedShop) != .orderedSame }
        let unique = choices.reduce(into: [(String, String)]()) { kept, choice in
            if !kept.contains(where: { $0.0.localizedCaseInsensitiveCompare(choice.0) == .orderedSame }) { kept.append(choice) }
        }
        locationStatus
        // A row each: its pin (a shop around) or clock (one scanned in before), and its
        // name, whole. The icon and the words are set out explicitly: a list may otherwise
        // draw a label in a button as its icon alone.
        ForEach(Array(unique.prefix(6)), id: \.0) { choice in
            Button {
                shop = choice.0
            } label: {
                Label {
                    Text(choice.0)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                } icon: {
                    Image(systemName: choice.1)
                        .foregroundStyle(.tint)
                }
                .labelStyle(.titleAndIcon)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    /// Already saved from this shop: what it cost then, and that today's price is added.
    private func matchRow(_ item: ItemRecord) -> some View {
        let product = item.typedFields?.product
        return Label {
            VStack(alignment: .leading, spacing: 4) {
                Text("Already saved from \(trimmedShop)")
                    .font(.callout.weight(.semibold))
                if let before = product?.price {
                    Text("Last price \(ItemRecord.money(before, currency: product?.currency ?? currency)). Updating adds today's price to its history.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Updating adds today's price to its history.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: "chart.line.uptrend.xyaxis")
        }
    }

    /// The tag read on this device: the photo made smaller first, as it's kept.
    private func read() async {
        let data = Self.jpeg(photo)
        picture = data
        guard let data else {
            isReading = false
            return
        }
        // Read from the photo as taken, at full size: a tag's small print reads better
        // before it's made smaller to keep.
        let full = photo.uprightJPEG ?? data
        let reading = await ShelfTag.read(picture: full, localCurrency: Locale.current.currency?.identifier)
        if name.isEmpty, let found = reading.name { name = found }
        if priceText.isEmpty, let found = reading.price { priceText = ProductPriceSection.text(for: found) }
        if let found = reading.currency { currency = found }
        barcode = reading.barcode
        isReading = false
    }

    private func findShops() async {
        locator.start()
        recent = (try? await services.items.shelfShops()) ?? []
        if shop.isEmpty, let last = recent.first { shop = last }
    }

    /// Where finding the shops around is at, and what to do when it can't.
    @ViewBuilder
    private var locationStatus: some View {
        switch locator.state {
        case .asking, .locating:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Finding shops nearby…").foregroundStyle(.secondary)
            }
            .font(.callout)
        case .denied:
            VStack(alignment: .leading, spacing: 6) {
                Label("Location is off for Laterwise, so shops nearby can't be listed.", systemImage: "location.slash")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        case .none:
            Label("Apple Maps knows no shops right here. Type the shop's name.", systemImage: "mappin.slash")
                .font(.callout)
                .foregroundStyle(.secondary)
        case .failed:
            HStack {
                Label("Couldn't find where you are.", systemImage: "location.slash")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Try Again") { locator.start() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        case .idle, .found:
            EmptyView()
        }
    }

    private func save() {
        guard let price else { return }
        let (name, shop, currency, barcode, intent) = (trimmedName, trimmedShop, currency, barcode, intent)
        let (items, store, refresh) = (services.items, services.captureStore, services.refresh)
        let match = match
        let picture = picture ?? Self.jpeg(photo)
        isSaving = true
        error = nil
        Task {
            do {
                if let match {
                    try await items.recordPrice(price, currency: currency, origin: .user, forItem: match.id)
                } else {
                    guard let picture else { throw CocoaError(.fileWriteUnknown) }
                    let id = ULID()
                    let now = Date()
                    let file = try store.addPayload(picture, fileName: "0-tag.jpg", contentType: .jpeg, for: id)
                    let product = ProductFields(
                        name: name, price: price, currency: currency, store: shop.isEmpty ? nil : shop,
                        originalPrice: price, priceHistory: [PricePoint(at: now, price: price)], checkedAt: now,
                        origin: .user, barcode: barcode
                    )
                    // A tag is a product, never a receipt, whatever its print says.
                    let fields = TypedFields(product: product, rejected: [SaveType.receipt.rawValue])
                    try store.commit(CaptureEnvelope(
                        id: id, device: DeviceIdentity.current(), surface: .inApp, payloadFiles: [file],
                        userIntent: intent, userTitle: name, userFields: fields
                    ))
                }
                await refresh()
                dismiss()
            } catch {
                self.error = String(localized: "Couldn't save: \(error.localizedDescription)")
                isSaving = false
            }
        }
    }

    /// The photo as a JPEG no larger than `longestSide`.
    static func jpeg(_ image: UIImage) -> Data? {
        let size = image.size
        let scale = min(1, longestSide / max(size.width, size.height, 1))
        let target = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: 0.8)
    }
}

/// A price tag just photographed, for the sheet that saves it.
struct PhotographedTag: Identifiable {
    let id = UUID()
    let photo: UIImage
}
#endif
