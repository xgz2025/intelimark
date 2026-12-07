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
import StoreKit
import SwiftUI

/// Asks for an App Store rating at a good moment: right after something went well
/// (a Weekly Review finished, every action on a save done), once the person has used
/// Laterwise on a few days, and at most once a version and every four months. The
/// system decides whether to show it, and shows it at most three times a year.
public enum ReviewPrompt {
    static let activeDaysKey = "review.activeDays"
    static let lastActiveDayKey = "review.lastActiveDay"
    static let successesKey = "review.successes"
    static let lastAskedKey = "review.lastAsked"
    static let lastAskedVersionKey = "review.lastAskedVersion"
    static let savesKey = "review.saves"
    static let tenthSaveCountedKey = "review.tenthSaveCounted"
    static let savesMilestone = 10

    static let minimumActiveDays = 3
    static let minimumSuccesses = 2
    static let minimumInterval: TimeInterval = 120 * 86_400

    /// Counts the days Laterwise is used. Call when it comes to the foreground.
    public static func noteActiveDay(now: Date = Date(), defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        if let last = defaults.object(forKey: lastActiveDayKey) as? Date, calendar.isDate(last, inSameDayAs: today) { return }
        defaults.set(today, forKey: lastActiveDayKey)
        defaults.set(defaults.integer(forKey: activeDaysKey) + 1, forKey: activeDaysKey)
    }

    /// Records something that went well; true when it's a good moment to ask now.
    static func noteSuccess(now: Date = Date(), version: String?, defaults: UserDefaults = .standard) -> Bool {
        let successes = defaults.integer(forKey: successesKey) + 1
        defaults.set(successes, forKey: successesKey)
        guard shouldAsk(
            activeDays: defaults.integer(forKey: activeDaysKey),
            successes: successes,
            lastAsked: defaults.object(forKey: lastAskedKey) as? Date,
            lastAskedVersion: defaults.string(forKey: lastAskedVersionKey),
            version: version,
            now: now
        ) else { return false }
        defaults.set(now, forKey: lastAskedKey)
        defaults.set(version, forKey: lastAskedVersionKey)
        return true
    }

    /// Counts new saves; true once, when the 10th is made: a success of its own.
    static func noteSaves(_ count: Int, defaults: UserDefaults = .standard) -> Bool {
        guard count > 0, !defaults.bool(forKey: tenthSaveCountedKey) else { return false }
        let saves = defaults.integer(forKey: savesKey) + count
        defaults.set(saves, forKey: savesKey)
        guard saves >= savesMilestone else { return false }
        defaults.set(true, forKey: tenthSaveCountedKey)
        return true
    }

    static func shouldAsk(
        activeDays: Int, successes: Int, lastAsked: Date?, lastAskedVersion: String?, version: String?, now: Date
    ) -> Bool {
        guard activeDays >= minimumActiveDays, successes >= minimumSuccesses else { return false }
        if let version, version == lastAskedVersion { return false }
        if let lastAsked, now.timeIntervalSince(lastAsked) < minimumInterval { return false }
        return true
    }

    static var currentVersion: String? {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
    }
}

/// Something that went well away from a screen of its own: a price-drop or trip
/// notification opened, the 10th save, a book scan saved, a group marked done. The root
/// view asks for a rating when one makes it a good moment (`ReviewPrompt`).
@MainActor
@Observable
public final class ReviewMoment {
    public static let shared = ReviewMoment()

    /// Grows by one each time it's a good moment to ask.
    public private(set) var due = 0

    /// Records a success; asks soon after, if it's a good moment.
    public func succeeded() {
        guard ReviewPrompt.noteSuccess(version: ReviewPrompt.currentVersion) else { return }
        due += 1
    }

    /// New saves made (`count` of them); the 10th is a success.
    public func saved(_ count: Int) {
        if ReviewPrompt.noteSaves(count) { succeeded() }
    }
}

extension View {
    /// Asks for a rating each time `ReviewMoment` says it's a good moment, after a pause
    /// that lets what went well show first (a sheet closing, the item opening).
    public func requestsReviewWhenDue() -> some View {
        modifier(DueReviewRequest())
    }

    /// Asks for a rating when `success` changes to true, if it's a good moment
    /// (`ReviewPrompt`). A short pause lets the success show first.
    func requestsReview(after success: Bool) -> some View {
        modifier(ReviewRequest(success: success))
    }
}

private struct DueReviewRequest: ViewModifier {
    @Environment(\.requestReview) private var requestReview

    func body(content: Content) -> some View {
        content.onChange(of: ReviewMoment.shared.due) { _, _ in
            Task {
                try? await Task.sleep(for: .seconds(2))
                requestReview()
            }
        }
    }
}

private struct ReviewRequest: ViewModifier {
    let success: Bool
    @Environment(\.requestReview) private var requestReview

    func body(content: Content) -> some View {
        // `initial`: a "done" screen can appear already done.
        content.onChange(of: success, initial: true) { _, succeeded in
            guard succeeded, ReviewPrompt.noteSuccess(version: ReviewPrompt.currentVersion) else { return }
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                requestReview()
            }
        }
    }
}
