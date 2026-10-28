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
import Security
import WebKit
import Extraction
import Model

/// Sign-ins to shops, kept across launches. WebKit keeps a page's cookies on disk, but
/// not the ones a site sets to last only "for the session" (no expiry), which many shops
/// keep their sign-in in (Pinduoduo): the system drops them when Laterwise quits, as it
/// may whenever another app is opened, and the shop asks to sign in again. Those of shops
/// are kept here, in the Keychain, on this device only, and put back before a shop's
/// page is opened. A shop can still end a sign-in itself (Pinduoduo may, when its app
/// signs in); then it asks once more.
@MainActor
public enum ShopSession {
    static let service = "com.veloworkspaces.nextmark.shop-session"
    static let account = "cookies"
    private static var restored = false

    /// Puts the kept sign-ins back, once per launch, before a shop's page loads.
    public static func restore(into store: WKHTTPCookieStore = WKWebsiteDataStore.default().httpCookieStore) async {
        guard !restored else { return }
        restored = true
        let present = Set(await store.allCookies().map(key))
        for cookie in load() where !present.contains(key(cookie)) {
            await store.setCookie(cookie)
        }
    }

    /// Keeps the session cookies shops set now (after a page was open: a sign-in may
    /// have happened). Expired or replaced ones go with the old list.
    public static func save(from store: WKHTTPCookieStore = WKWebsiteDataStore.default().httpCookieStore) async {
        let cookies = await store.allCookies().filter { cookie in
            cookie.expiresDate == nil && ProductPage.isShop(URL(string: "https://" + cookie.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))))
        }
        let lists = cookies.compactMap { cookie -> [String: Any]? in
            guard let properties = cookie.properties else { return nil }
            var list: [String: Any] = [:]
            for (key, value) in properties {
                // What a property list holds: text, numbers, dates.
                if let url = value as? URL {
                    list[key.rawValue] = url.absoluteString
                } else if value is String || value is NSNumber || value is Date {
                    list[key.rawValue] = value
                }
            }
            return list
        }
        guard let data = try? PropertyListSerialization.data(fromPropertyList: lists, format: .binary, options: 0) else { return }
        write(data)
    }

    /// Whether Laterwise's browser is signed in to the shop, where its cookies tell:
    /// Pinduoduo keeps its sign-in in `PDDAccessToken`. Nil for a shop Laterwise can't tell
    /// of.
    public static func isSignedIn(
        to url: URL, store: WKHTTPCookieStore = WKWebsiteDataStore.default().httpCookieStore, now: Date = Date()
    ) async -> Bool? {
        guard ShopLink.sharesItsLogo(url) else { return nil }
        await restore(into: store)
        return await store.allCookies().contains { cookie in
            cookie.name == "PDDAccessToken" && !cookie.value.isEmpty
                && (cookie.domain.hasSuffix("yangkeduo.com") || cookie.domain.hasSuffix("pinduoduo.com"))
                && (cookie.expiresDate.map { $0 > now } ?? true)
        }
    }

    /// Forgets every kept sign-in (with the shops' website data).
    public static func clear() {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service]
        SecItemDelete(query as CFDictionary)
    }

    private static func key(_ cookie: HTTPCookie) -> String {
        "\(cookie.domain)|\(cookie.path)|\(cookie.name)"
    }

    private static func load() -> [HTTPCookie] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
            kSecAttrAccount as String: account, kSecReturnData as String: true,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data,
              let lists = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]]
        else { return [] }
        return lists.compactMap { list in
            HTTPCookie(properties: Dictionary(uniqueKeysWithValues: list.map { (HTTPCookiePropertyKey($0.key), $0.value) }))
        }
    }

    private static func write(_ data: Data) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account,
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            // On this device only, never in a backup or iCloud Keychain.
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        if SecItemUpdate(query as CFDictionary, attributes as CFDictionary) == errSecItemNotFound {
            SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
        }
    }
}
