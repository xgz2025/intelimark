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
import Testing
import GRDB
import Model
@testable import Library
@testable import Moments

actor FakeScheduler: MomentScheduling {
    private(set) var plans: [[MomentCandidate]] = []
    private(set) var snoozed: [MomentCandidate] = []
    var delivered: [Date] = []

    func replaceMoments(with plan: [MomentCandidate]) async { plans.append(plan) }
    func snooze(_ moment: MomentCandidate) async { snoozed.append(moment) }

    func pruneSnoozes(keeping relevant: [MomentCandidate]) async {
        let kept = Set(relevant.map(\.identifier))
        snoozed.removeAll { !kept.contains($0.identifier) }
    }

    func committedFireDates() async -> [Date] { delivered + snoozed.map(\.fireDate) }

    func deliver(_ dates: [Date]) { delivered += dates }
}

struct MomentsEngineTests {
    let clock = MomentClock()
    let database: LibraryDatabase
    let scheduler = FakeScheduler()
    var engine: MomentsEngine { MomentsEngine(database: database, scheduler: scheduler, calendar: clock.calendar) }

    init() throws {
        database = try LibraryDatabase.inMemory()
    }

    func insert(_ record: ItemRecord) async throws {
        try await database.writer.write { db in try record.insert(db) }
    }

    @Test func schedulesWhatTheLibraryKnows() async throws {
        let sale = item("Aeron chair", dates: [ItemDate(date: clock.date(20), hasTime: false, role: .expiry, source: .structured)], createdAt: clock.now)
        try await insert(sale)
        try await ActionRepository(database: database).add(title: "Measure the desk", dueAt: clock.date(12), now: clock.now)

        let plan = try await engine.reschedule(settings: MomentSettings(), now: clock.now)
        #expect(Set(plan.map(\.reason)) == [.expiry, .actionDue, .weeklyReview])
        #expect(plan.map(\.fireDate) == plan.map(\.fireDate).sorted())
        #expect(await scheduler.plans.last == plan)
    }

    @Test func dateRemindersOffLeavesTheWeeklyReview() async throws {
        try await insert(item("Sale", dates: [ItemDate(date: clock.date(20), hasTime: false, role: .expiry, source: .structured)], createdAt: clock.now))
        var settings = MomentSettings()
        settings.isEnabled = false
        #expect(try await engine.reschedule(settings: settings, now: clock.now).map(\.reason) == [.weeklyReview])
        settings.isReviewEnabled = false
        #expect(try await engine.reschedule(settings: settings, now: clock.now).isEmpty)
        #expect(await scheduler.plans.last == [])
    }

    @Test func dismissedTypesAreMuted() async throws {
        try await insert(item("Sale", dates: [ItemDate(date: clock.date(20), hasTime: false, role: .expiry, source: .structured)], createdAt: clock.now))
        for daysAgo in 1...3 {
            let response = MomentResponse(action: .dismiss, reason: .expiry, targetID: "old\(daysAgo)", targetKind: .item)
            try await engine.handle(response, now: clock.now.addingTimeInterval(-Double(daysAgo) * 86_400))
        }
        let plan = try await engine.reschedule(settings: MomentSettings(), now: clock.now)
        #expect(!plan.contains { $0.reason == .expiry })
    }

    @Test func doneAndSnoozeAreCarriedOut() async throws {
        let actions = ActionRepository(database: database)
        let id = try await actions.add(title: "Book a table", dueAt: clock.date(12), now: clock.now)

        let done = MomentResponse(action: .done, reason: .actionDue, targetID: id, targetKind: .action)
        #expect(try await engine.handle(done, now: clock.now) == nil)
        #expect(try await actions.openActions().isEmpty)

        let concert = item("Concert", status: .active, createdAt: clock.now)
        try await insert(concert)
        let snooze = MomentResponse(action: .snooze, reason: .eventStart, targetID: concert.id, targetKind: .item, title: "Concert", body: "Soon")
        try await engine.handle(snooze, now: clock.now)
        let snoozed = try #require(await scheduler.snoozed.first)
        #expect(snoozed.fireDate == clock.date(11, 9))
        #expect(snoozed.title == "Concert")

        let entries = try await NotificationLedger(database: database).entries(since: clock.date(1))
        #expect(Set(entries.map(\.outcome)) == [.done, .snoozed])
    }

    @Test func snoozesEndWithTheirSubject() async throws {
        let concert = item(
            "Concert", dates: [ItemDate(date: clock.date(11, 19), hasTime: true, role: .eventStart, source: .structured)],
            status: .active, createdAt: clock.now
        )
        try await insert(concert)
        let plan = try await engine.reschedule(settings: MomentSettings(), now: clock.now)
        let moment = try #require(plan.first { $0.targetID == concert.id })
        #expect(moment.latest == clock.date(11, 19))

        // Remind me tomorrow at 9, the day of the concert: kept while the concert is ahead.
        let response = try #require(MomentResponse(
            actionIdentifier: "moment.snooze", userInfo: MomentResponse.userInfo(for: moment), title: "Concert", body: ""
        ))
        try await engine.handle(response, now: clock.now)
        try await engine.reschedule(settings: MomentSettings(), now: clock.now)
        #expect(await scheduler.snoozed.count == 1)

        // Trashed: the snooze goes too.
        try await ItemRepository(database: database).setStatus(.trashed, forItem: concert.id, now: clock.now)
        try await engine.reschedule(settings: MomentSettings(), now: clock.now)
        #expect(await scheduler.snoozed.isEmpty)
    }

    /// A trashed item's reminders, of its date and of its actions, aren't planned.
    @Test func aTrashedItemIsNotRemindedOf() async throws {
        let concert = item(
            "Concert", dates: [ItemDate(date: clock.date(11, 19), hasTime: true, role: .eventStart, source: .structured)],
            status: .active, createdAt: clock.now
        )
        try await insert(concert)
        let reminder = try await ActionRepository(database: database).remind(itemID: concert.id, at: clock.date(13, 9), now: clock.now)
        let before = try await engine.reschedule(settings: MomentSettings(), now: clock.now)
        #expect(before.contains { $0.targetID == concert.id })
        #expect(before.contains { $0.targetID == reminder })

        try await ItemRepository(database: database).setStatus(.trashed, forItem: concert.id, now: clock.now)
        let after = try await engine.reschedule(settings: MomentSettings(), now: clock.now)
        #expect(!after.contains { $0.targetID == concert.id || $0.targetID == reminder })
    }

    /// An item marked Done isn't reminded of; marked not done, it is again.
    @Test func anItemMarkedDoneIsNotRemindedOf() async throws {
        let paper = item("Scaling Laws", status: .active, createdAt: clock.now)
        try await insert(paper)
        let reminder = try await ActionRepository(database: database).remind(itemID: paper.id, at: clock.date(13, 20), now: clock.now)
        let items = ItemRepository(database: database)
        #expect(try await engine.reschedule(settings: MomentSettings(), now: clock.now).contains { $0.targetID == reminder })

        try await items.setStatus(.done, forItem: paper.id, now: clock.now)
        let whileDone = try await engine.reschedule(settings: MomentSettings(), now: clock.now)
        #expect(!whileDone.contains { $0.targetID == reminder })

        try await items.setStatus(.active, forItem: paper.id, now: clock.now)
        #expect(try await engine.reschedule(settings: MomentSettings(), now: clock.now).contains { $0.targetID == reminder })
    }

    @Test func noSnoozePastTheEvent() async throws {
        // Tonight's concert can't wait until tomorrow morning.
        let concert = item("Concert", status: .active, createdAt: clock.now)
        try await insert(concert)
        let response = MomentResponse(
            action: .snooze, reason: .eventStart, targetID: concert.id, targetKind: .item, latest: clock.date(10, 20)
        )
        try await engine.handle(response, now: clock.now)
        #expect(await scheduler.snoozed.isEmpty)
    }

    @Test func deliveredMomentsUseUpTheDay() async throws {
        let actions = ActionRepository(database: database)
        for index in 0..<3 {
            try await actions.add(title: "Errand \(index)", dueAt: clock.date(12), now: clock.now)
        }
        var settings = MomentSettings()
        settings.isReviewEnabled = false
        #expect(try await engine.reschedule(settings: settings, now: clock.now).count == 3)

        await scheduler.deliver([clock.date(12, 8), clock.date(12, 8, 30)])
        #expect(try await engine.reschedule(settings: settings, now: clock.date(12, 8, 45)).count == 1)
    }

    @Test func openingLeadsToTheTarget() async throws {
        let saved = item("A trip", createdAt: clock.now)
        try await insert(saved)
        let groupID = try await GroupRepository(database: database).createGroup(title: "Trip", now: clock.now)
        let open = { (id: String, kind: MomentCandidate.TargetKind) in
            MomentResponse(action: .open, reason: .planDate, targetID: id, targetKind: kind)
        }
        #expect(try await engine.handle(open(groupID, .group), now: clock.now) == .group(groupID))
        #expect(try await engine.handle(open(saved.id, .item), now: clock.now) == .item(saved.id))
        #expect(try await engine.handle(open("r", .review), now: clock.now) == .weeklyReview)
    }

    /// A notification about something deleted since, or moved to the Trash (perhaps on
    /// another device): Open leads nowhere, and Done and Remind Me Tomorrow do nothing,
    /// so an item isn't brought back out of the Trash nor reminded of again.
    @Test func answersAboutWhatsGoneDoNothing() async throws {
        let trashed = item("Gone", status: .trashed, createdAt: clock.now)
        try await insert(trashed)
        let respond = { (action: MomentResponse.Action, id: String, kind: MomentCandidate.TargetKind) in
            MomentResponse(action: action, reason: .deadline, targetID: id, targetKind: kind)
        }
        #expect(try await engine.handle(respond(.open, trashed.id, .item), now: clock.now) == nil)
        #expect(try await engine.handle(respond(.open, "deleted", .item), now: clock.now) == nil)
        #expect(try await engine.handle(respond(.open, "deleted", .group), now: clock.now) == nil)
        #expect(try await engine.handle(respond(.open, "deleted", .action), now: clock.now) == nil)
        try await engine.handle(respond(.done, trashed.id, .item), now: clock.now)
        #expect(try await ItemRepository(database: database).item(id: trashed.id)?.status == .trashed)
        try await engine.handle(respond(.snooze, trashed.id, .item), now: clock.now)
        #expect(await scheduler.snoozed.isEmpty)
    }

    /// A reminder set for an item opens the item; one for a group, the group; one whose
    /// item is in the Trash, or on its own, Next Actions.
    @Test func openingAnActionsReminderLeadsToWhatItIsFor() async throws {
        let actions = ActionRepository(database: database)
        let paper = item("A paper", createdAt: clock.now)
        let gone = item("Gone", status: .trashed, createdAt: clock.now)
        try await insert(paper)
        try await insert(gone)
        let groupID = try await GroupRepository(database: database).createGroup(title: "Trip", now: clock.now)
        let read = try await actions.remind(itemID: paper.id, at: clock.date(12, 20), now: clock.now)
        let trashed = try await actions.remind(itemID: gone.id, at: clock.date(12, 20), now: clock.now)
        let pack = try await actions.add(title: "Pack", dueAt: clock.date(12), groupID: groupID, now: clock.now)
        let errand = try await actions.add(title: "Errand", dueAt: clock.date(12), now: clock.now)
        let open = { (id: String) in MomentResponse(action: .open, reason: .actionDue, targetID: id, targetKind: .action) }
        #expect(try await engine.handle(open(read), now: clock.now) == .item(paper.id))
        #expect(try await engine.handle(open(pack), now: clock.now) == .group(groupID))
        #expect(try await engine.handle(open(trashed), now: clock.now) == .nextActions)
        #expect(try await engine.handle(open(errand), now: clock.now) == .nextActions)
    }

    @Test func responsesAreReadFromNotifications() {
        let moment = MomentCandidate(targetID: "abc", targetKind: .item, fireDate: clock.now, reason: .deadline, title: "T", body: "B")
        let userInfo: [AnyHashable: Any] = MomentResponse.userInfo(for: moment)
        let tapped = MomentResponse(
            actionIdentifier: "com.apple.UNNotificationDefaultActionIdentifier", userInfo: userInfo, title: "T", body: "B"
        )
        #expect(tapped == MomentResponse(action: .open, reason: .deadline, targetID: "abc", targetKind: .item, title: "T", body: "B"))
        let swiped = MomentResponse(actionIdentifier: "com.apple.UNNotificationDismissActionIdentifier", userInfo: userInfo, title: "", body: "")
        #expect(swiped?.action == .dismiss)
        #expect(MomentResponse(actionIdentifier: "moment.done", userInfo: userInfo, title: "", body: "")?.action == .done)
        #expect(MomentResponse(actionIdentifier: "x", userInfo: [:], title: "", body: "") == nil)
    }
}

struct ReviewQueueTests {
    let clock = MomentClock()

    @Test func upcomingAndActionableFirstThenNewThenStale() {
        let now = clock.now
        let upcoming = item("Concert", dates: [ItemDate(date: clock.date(15), hasTime: false, role: .eventStart, source: .structured)],
                            status: .active, createdAt: clock.date(1, month: 9))
        let actionable = item("Desk", status: .active, createdAt: clock.date(1, month: 10))
        let new = item("Ramen", createdAt: clock.date(8))
        let stale = item("Old article", status: .active, createdAt: clock.date(1, month: 8))
        let fresh = item("Recent, opened", status: .active, createdAt: clock.date(9))
        let cards = ItemRepository.reviewCards(
            items: [new, fresh, actionable, upcoming, stale], openActions: [actionable.id: 2], now: now, limit: 15
        )
        #expect(cards.map(\.item.id) == [actionable.id, upcoming.id, new.id, stale.id])
        #expect(cards.map(\.reason) == [.hasActions(2), .comingUp(clock.date(15)), .new, .stale])
    }
}
