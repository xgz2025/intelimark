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
import Model
import Library

/// A Taobao, JD or Pinduoduo link just pasted into Later: these shops' apps have only
/// Copy Link, and their pages often show a price only to people signed in.
struct PastedShopLink: Identifiable {
    let id: String
    let url: URL

    /// The shop's name, as people there call it.
    var shopName: String {
        let host = url.host()?.lowercased() ?? ""
        if host.contains("tmall") { return String(localized: "Tmall") }
        if host.contains("taobao") || host.contains("tb.cn") { return String(localized: "Taobao") }
        if host.contains("yangkeduo") || host.contains("pinduoduo") { return String(localized: "Pinduoduo") }
        return String(localized: "JD")
    }
}

/// While the pasted link's page is read: a moment's wait, then its price, or, where the
/// shop shows it only to people signed in, the choice to sign in on its page here (in
/// Laterwise's own browser, which keeps the sign-in for every check after). Asked, not
/// opened unasked: a full-screen page right after a paste would surprise, and once
/// signed in it's rarely needed again.
struct PastedShopLinkSheet: View {
    let link: PastedShopLink
    let services: LibraryServices
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rowSheets) private var rowSheets
    @State private var state = Stage.reading

    enum Stage {
        case reading
        case signIn(ItemRecord)
        case read(ItemRecord)
        /// Not read in time: it's saved all the same, and read when it can be.
        case slow
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                switch state {
                case .reading:
                    ProgressView()
                        .controlSize(.large)
                        .padding(.top, 8)
                    Text("Reading the page on \(link.shopName)…")
                        .font(.headline)
                    Text("Its price and picture come from the shop's page. Some shops show them only to people signed in.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                case .signIn(let item):
                    Image(systemName: "person.crop.circle.badge.exclamationmark")
                        .font(.system(size: 44))
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)
                    Text("Sign In to See Its Price")
                        .font(.headline)
                    Text("\(link.shopName) shows this item only to people signed in. Sign in once on its page here: Laterwise remembers it for next time.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    if ShopLink.sharesItsLogo(link.url) {
                        // Pinduoduo keeps one sign-in per phone: its app's, or this one.
                        Label(
                            "Pinduoduo keeps you signed in in one place on a phone: signing in here may sign you out of its app. You can instead take a screenshot of the item in its app and read the price from it in the item.",
                            systemImage: "exclamationmark.triangle"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Button {
                        signIn(item)
                    } label: {
                        Label("Sign In on the Shop's Page", systemImage: "globe")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    Button("Not Now") { dismiss() }
                case .read(let item):
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(.green)
                        .accessibilityHidden(true)
                    Text(item.card.title)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                    if let figure = item.card.figure {
                        Text(figure)
                            .font(.title2.bold().monospacedDigit())
                    }
                case .slow:
                    Image(systemName: "clock")
                        .font(.system(size: 44))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text("Saved in Later")
                        .font(.headline)
                    Text("Its page is taking a while. Its price comes in once it's been read; if the shop wants you signed in, its item will say so.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .task { await watch() }
    }

    /// Follows the item as its page is read: the price once there is one, the sign-in
    /// once the page asks for it. The shop's page is drawn as a browser does after the
    /// first reading, which can take a while: a page read that still shows no price at
    /// the end wants a sign-in (these shops show prices only to people signed in).
    private func watch() async {
        // Not signed in to Pinduoduo here: its page shows nothing without it, so the
        // sign-in is offered at once, not after the page has been read in vain.
        let signedIn = await ShopSession.isSignedIn(to: link.url)
        var last: ItemRecord?
        var checking: Task<Void, Never>?
        defer { checking?.cancel() }
        for _ in 0..<90 {
            guard !Task.isCancelled else { return }
            if let item = try? await services.items.item(id: link.id) {
                last = item
                // Its page read now, for the person waiting: not after whatever the
                // library was already reading (a fresh install's first saves).
                if checking == nil, signedIn != false {
                    let (checkPrices, id) = (services.checkPrices, link.id)
                    checking = Task { _ = await checkPrices([id]) }
                }
                if signedIn == false, item.typedFields?.product?.price == nil {
                    state = .signIn(item)
                    return
                }
                let product = item.typedFields?.product
                if item.typedFields?.needsSignIn == true, product?.price == nil {
                    state = .signIn(item)
                    return
                }
                if product?.price != nil {
                    await show(item)
                    return
                }
            }
            try? await Task.sleep(for: .milliseconds(500))
        }
        if let last, last.extractVersion > 0 {
            state = .signIn(last)
        } else {
            state = .slow
        }
    }

    private func show(_ item: ItemRecord) async {
        state = .read(item)
        try? await Task.sleep(for: .seconds(1.5))
        dismiss()
    }

    /// The shop's page in Laterwise's browser, once this sheet has gone.
    private func signIn(_ item: ItemRecord) {
        let url = item.canonicalURL.flatMap { URL(string: $0) } ?? link.url
        let sheets = rowSheets
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            sheets?.shopPage = ShopPageRequest(item: item, url: url)
        }
    }
}
#endif
