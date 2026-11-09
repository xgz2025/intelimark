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
import Model
@testable import Extraction

/// Itineraries, flights and trains as their tickets print them (the passengers' names
/// and numbers here are made up).
struct ItineraryTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }()
    let reference = Date(timeIntervalSince1970: 1_794_000_000)   // November 2026

    func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
    }

    /// An agent's itinerary page, as a PDF's text comes out of it: by rows, as laid out.
    static let rows = """
        ITINERARY
        AIRLINE PNR:BR46D5 GDS PNR:CD77TW
        NAME: SAMPLE/ALEX MR ETKT NBR:7810000000001
        ID NUMBER:EK04 CONJ NBR:7810000000001
        ISSUNING AIRLINE: DATE OF ISSUE:28May25
        TEL:01000000000 FAX:
        TERMINAL
        ORIGIN/DES FLIGHT OPERATED BY CABIN DATE TIME ARRTIME ALLOW Takeoff Arrival
        PVG - Shanghai JL086 Economy 07Jun 16:05 20:05 T1 T3
        HND - Tokyo
        HND - Tokyo JL089 Economy 10Jun 17:25 19:45 T3 T1
        PVG - Shanghai
        FORM OF PAYMENT:CASH TAX: CNY 873
        FARE: CNY 1037
        TOTAL: CNY 1910
        NOTICE:
        """

    /// The same page with its text in the order it was drawn: a column at a time.
    static let columns = """
        ITINERARY
        AIRLINE PNR:BR46D5
        NAME: SAMPLE/
        MR
        GDS PNR:CD77TW
        ETKT NBR:7810000000001
        ID NUMBER:EK04
        ISSUNING AIRLINE:
        CONJ NBR:7810000000001
        DATE OF ISSUE:28May25
        TEL:01000000000
        FAX:
        ORIGIN/DES
        FLIGHT
        PVG - Shanghai
        HND - Tokyo
        HND - Tokyo
        PVG - Shanghai
        ALLOW
        TERMINAL
        Takeoff Arrival
        CABIN
        DATE
        TIME
        ARRTIME
        JL086
        Economy
        07Jun
        16:05
        20:05
        T1
        T3
        JL089
        Economy
        10Jun
        17:25
        19:45
        T3
        T1
        FORM OF PAYMENT:CASH
        FARE: CNY 1037
        TOTAL: CNY 1910
        RESTRICTIONS:
        NOTICE:
        OPERATED BY
        TAX: CNY 873
        """

    /// And in reading order, line by line, its airports above their row.
    static let lines = """
        ITINERARY
        AIRLINE PNR:BR46D5 GDS PNR:CD77TW
        SAMPLE/ MR
        NAME: ETKT NBR:7810000000001
        ID NUMBER:EK04 CONJ NBR:7810000000001
        ISSUNING AIRLINE: DATE OF ISSUE:28May25
        TEL:01000000000 FAX:
        ORIGIN/DES FLIGHT OPERATED BY CABIN DATE TIME ARRTIME ALLOW
        TERMINAL
        Takeoff Arrival
        PVG - Shanghai
        HND - Tokyo
        JL086 Economy 07Jun 16:05 20:05 T1 T3
        HND - Tokyo
        PVG - Shanghai
        JL089 Economy 10Jun 17:25 19:45 T3 T1
        FORM OF PAYMENT:CASH TAX: CNY 873
        FARE: CNY 1037
        """

    @Test(arguments: [rows, columns, lines])
    func readsAnIATAItineraryHoweverItsTextComesOut(_ text: String) throws {
        let trip = try #require(TravelText.parse(text, reference: reference, calendar: calendar))
        #expect(trip.mode == .flight)
        #expect(trip.bookingCode == "BR46D5")
        #expect(trip.legs.count == 2)
        let out = try #require(trip.legs.first)
        // As printed, not "JL 86"; not the booking reference ("BR46D5") or the ID ("EK04").
        #expect(out.number == "JL086")
        #expect(out.fromCode == "PVG")
        #expect(out.from == "Shanghai")
        #expect(out.toCode == "HND")
        #expect(out.to == "Tokyo")
        // The day in the table, in the year it was issued; not the issue date.
        #expect(out.departure == date(2025, 6, 7, 16, 5))
        #expect(out.departureHasTime)
        #expect(out.arrival == date(2025, 6, 7, 20, 5))
        #expect(out.terminal == "1")
        let back = try #require(trip.legs.last)
        #expect(back.number == "JL089")
        #expect(back.fromCode == "HND")
        #expect(back.toCode == "PVG")
        #expect(back.to == "Shanghai")
        #expect(back.departure == date(2025, 6, 10, 17, 25))
        #expect(back.terminal == "3")
    }

    /// One page for each passenger: one trip, its legs once.
    @Test func anItineraryForEachPassengerIsOneTrip() throws {
        let text = [Self.rows, Self.rows.replacing("SAMPLE/ALEX", with: "SAMPLE/JO"), Self.rows].joined(separator: "\n\n")
        let trip = try #require(TravelText.parse(text, reference: reference, calendar: calendar))
        #expect(trip.legs.map(\.number) == ["JL086", "JL089"])
    }

    /// A day after the issue date's day is in its year; one before it, in the next.
    @Test func aDayWithoutItsYearFollowsTheIssueDate() throws {
        let text = Self.rows.replacing("28May25", with: "20Dec25").replacing("07Jun", with: "05Jan").replacing("10Jun", with: "09Jan")
        let trip = try #require(TravelText.parse(text, reference: reference, calendar: calendar))
        #expect(trip.legs.first?.departure == date(2026, 1, 5, 16, 5))
    }

    /// A flight's number as the ticket prints it, past the booking reference before it;
    /// the flight's day, not the day the ticket was issued.
    @Test func aTicketsFlightIsItsOwnNumberAndDay() throws {
        let text = """
            E-ticket receipt
            Booking reference: QX7B2K
            Date of issue: 2026-09-01 10:12
            Flight No. MU5101  PVG → PEK
            Departure 2026-10-20 14:05
            """
        let trip = try #require(TravelText.parse(text, reference: reference, calendar: calendar))
        let leg = try #require(trip.legs.first)
        #expect(leg.number == "MU5101")
        #expect(leg.fromCode == "PVG")
        #expect(leg.toCode == "PEK")
        #expect(leg.departure == date(2026, 10, 20, 14, 5))
        #expect(trip.bookingCode == "QX7B2K")
    }

    @Test func readsAShinkansenTicket() throws {
        let text = """
            EX予約 ご乗車票
            11月20日(金) のぞみ 23号
            東京(14:03発) → 新大阪(16:30着)
            7号車 12番A席
            予約番号 KX12345
            """
        let trip = try #require(TravelText.parse(text, reference: reference, calendar: calendar))
        #expect(trip.mode == .train)
        let leg = try #require(trip.legs.first)
        #expect(leg.number == "のぞみ23号")
        #expect(leg.from == "東京")
        #expect(leg.to == "新大阪")
        #expect(leg.departure == date(2026, 11, 20, 14, 3))
        #expect(leg.seat == "7号車 12A")
    }

    @Test func readsAEuropeanTrainTicket() throws {
        let text = """
            Deutsche Bahn Online-Ticket
            ICE 597
            München Hbf → Berlin Hbf
            Date 2026-12-04  Departure 08:54
            Coach 12 Seat 45
            """
        let trip = try #require(TravelText.parse(text, reference: reference, calendar: calendar))
        #expect(trip.mode == .train)
        let leg = try #require(trip.legs.first)
        #expect(leg.number == "ICE 597")
        #expect(leg.from == "München Hbf")
        #expect(leg.to == "Berlin Hbf")
        #expect(leg.departure == date(2026, 12, 4, 8, 54))
        #expect(leg.seat == "12 · 45")
    }

    @Test func wordsThatOnlyLookLikeTravelAreNot() {
        #expect(TravelText.parse("Market trend report: IC 2025 results, Q3 → Q4 growth", reference: reference, calendar: calendar) == nil)
        #expect(TravelText.parse("Order ID: AB1234\nDelivered 2026-10-20 14:05", reference: reference, calendar: calendar) == nil)
        #expect(TravelText.dayMentions(in: "15 Separate bags, 3 Marbles").isEmpty)
        #expect(TravelText.dayMentions(in: "07JUN25 · 7 June 2026 · 20 Sept").count == 3)
    }
}
