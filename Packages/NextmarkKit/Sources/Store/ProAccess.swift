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
import Observation
import StoreKit

/// Laterwise Pro's products (PRD P4): one subscription group, plus a lifetime unlock.
/// Universal purchase: the same products on iPhone, iPad and Mac.
public enum ProProduct {
    public static let monthly = "com.veloworkspaces.nextmark.pro.monthly"
    public static let yearly = "com.veloworkspaces.nextmark.pro.yearly"
    public static let lifetime = "com.veloworkspaces.nextmark.pro.lifetime"
    /// In the order the paywall offers them.
    public static let all = [yearly, monthly, lifetime]
}

/// What Free keeps: capture, search and the library stay unlimited, and so does the
/// Weekly Review (Docs/product_strategy.md §5: never hold the user's data hostage).
public enum FreeTier {
    public static let smartGroups = 3
}

/// A transaction, reduced to what decides access.
public struct EntitlementSnapshot: Sendable, Equatable {
    public var productID: String
    public var expiresAt: Date?
    public var revokedAt: Date?
    public var isUpgraded: Bool

    public init(productID: String, expiresAt: Date? = nil, revokedAt: Date? = nil, isUpgraded: Bool = false) {
        self.productID = productID
        self.expiresAt = expiresAt
        self.revokedAt = revokedAt
        self.isUpgraded = isUpgraded
    }

    /// One of ours, not refunded, not replaced by an upgrade, and (for a subscription)
    /// not expired.
    func grantsPro(now: Date) -> Bool {
        ProProduct.all.contains(productID)
            && revokedAt == nil
            && !isUpgraded
            && (expiresAt.map { $0 > now } ?? true)
    }

    public static func isPro(_ snapshots: [EntitlementSnapshot], now: Date) -> Bool {
        snapshots.contains { $0.grantsPro(now: now) }
    }

    public static func hasLifetime(_ snapshots: [EntitlementSnapshot], now: Date) -> Bool {
        snapshots.contains { $0.grantsPro(now: now) && $0.productID == ProProduct.lifetime }
    }

    /// A subscription is current, so there's something to manage or cancel (even
    /// alongside a lifetime unlock).
    public static func hasSubscription(_ snapshots: [EntitlementSnapshot], now: Date) -> Bool {
        snapshots.contains { $0.grantsPro(now: now) && $0.productID != ProProduct.lifetime }
    }
}

/// What "Restore Purchases" found.
public enum RestoreOutcome: Sendable, Equatable {
    case restored
    case nothingToRestore
    /// The person dismissed the App Store sign-in.
    case cancelled
}

/// Whether this person has Pro, kept current from StoreKit. The last answer is
/// remembered so the app opens with the right features before StoreKit replies.
@MainActor
@Observable
public final class ProAccess {
    public static let cacheKey = "pro.active"

    public private(set) var isPro: Bool
    public private(set) var hasLifetime = false
    public private(set) var hasSubscription = false
    /// Called when `isPro` changes, so the app can schedule Moments and write Briefs.
    @ObservationIgnored public var onChange: (@MainActor (Bool) -> Void)?
    @ObservationIgnored private var updates: Task<Void, Never>?
    /// The purchase just made here, until the App Store lists it among the current
    /// entitlements: that list can lag a moment behind a purchase, and Pro would stay
    /// locked after the App Store said "You're all set".
    @ObservationIgnored private var justPurchased: EntitlementSnapshot?

    public init(isPro: Bool = UserDefaults.standard.bool(forKey: ProAccess.cacheKey)) {
        self.isPro = isPro
    }

    /// How many smart groups can be kept; nil for no limit.
    public var smartGroupLimit: Int? {
        Self.smartGroupLimit(isPro: isPro)
    }

    public nonisolated static func smartGroupLimit(isPro: Bool) -> Int? {
        isPro ? nil : FreeTier.smartGroups
    }

    /// Reads the current entitlements and keeps listening: renewals, refunds, Ask to
    /// Buy approvals and purchases made on another device arrive as updates.
    public func start() async {
        if updates == nil {
            updates = Task { [weak self] in
                for await result in Transaction.updates {
                    if case .verified(let transaction) = result {
                        await transaction.finish()
                    }
                    await self?.refresh()
                }
            }
        }
        await refresh()
    }

    public func refresh() async {
        var snapshots: [EntitlementSnapshot] = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            snapshots.append(EntitlementSnapshot(
                productID: transaction.productID,
                expiresAt: transaction.expirationDate,
                revokedAt: transaction.revocationDate,
                isUpgraded: transaction.isUpgraded
            ))
        }
        if let purchased = justPurchased {
            if snapshots.contains(where: { $0.productID == purchased.productID }) {
                justPurchased = nil
            } else {
                snapshots.append(purchased)
            }
        }
        let now = Date()
        #if DEBUG
        // Settings › Debug: try each plan without buying it. Never in a release build.
        if let plan = DebugPlan.current, plan != .store {
            hasLifetime = plan == .lifetime
            hasSubscription = plan == .monthly || plan == .yearly
            set(plan != .free)
            return
        }
        #endif
        hasLifetime = EntitlementSnapshot.hasLifetime(snapshots, now: now)
        hasSubscription = EntitlementSnapshot.hasSubscription(snapshots, now: now)
        set(EntitlementSnapshot.isPro(snapshots, now: now))
    }

    /// A purchase made in the app: kept as Pro's at once, finished, then entitlements read
    /// again. False when the App Store's record of it couldn't be verified on this device.
    @discardableResult
    public func handle(_ result: VerificationResult<Transaction>) async -> Bool {
        guard case .verified(let transaction) = result else {
            await refresh()
            return false
        }
        justPurchased = EntitlementSnapshot(
            productID: transaction.productID, expiresAt: transaction.expirationDate,
            revokedAt: transaction.revocationDate, isUpgraded: transaction.isUpgraded
        )
        await transaction.finish()
        await refresh()
        return true
    }

    /// "Restore Purchases": asks the App Store for this Apple Account's transactions.
    public func restore() async throws -> RestoreOutcome {
        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            return .cancelled
        }
        await refresh()
        return isPro ? .restored : .nothingToRestore
    }

    private func set(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: Self.cacheKey)
        guard value != isPro else { return }
        isPro = value
        onChange?(value)
    }
}

#if DEBUG
/// Debug builds only: which plan to act as, whatever StoreKit says (Settings › Debug).
public enum DebugPlan: String, CaseIterable, Sendable {
    /// What StoreKit says: the real purchases (or the StoreKit configuration's).
    case store, free, monthly, yearly, lifetime

    public static let key = "debug.plan"

    public static var current: DebugPlan? {
        UserDefaults.standard.string(forKey: key).flatMap(DebugPlan.init(rawValue:))
    }
}
#endif
