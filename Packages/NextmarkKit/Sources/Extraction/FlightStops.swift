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
import Model

/// An airline's own e-ticket or confirmation, read as the stops of a journey: each
/// airport with the time it's left or reached ("Sydney, Australia (SYD)" by "10:40 AM",
/// "AMD" over "Tue, 20-Oct-2026 14:35"), put in the order they happen and joined into legs
/// where the airport changes. A picture's text comes out row by row or column by column,
/// so an airport is matched with the time nearest it in the order both are written, and
/// a page's summary (the whole journey's first and last times) only repeats stops that
/// its legs have too. Each airport's time zone tells which of two times is earlier.
extension TravelText {
    struct Port {
        var code: String?
        var city: String?
        /// Written with its name ("Chicago ORD", "Sydney, Australia (SYD)"), not as a
        /// bare code in a page's drawing of the route.
        var named: Bool
        var key: String { code ?? city?.lowercased() ?? "" }
    }

    /// Where a token is written: its line, and its place among the lines that hold
    /// anything to read (an airport, a time, a day or a flight).
    struct Mark: Equatable {
        var line: Int
        var rank: Int
    }

    struct Stop {
        var port: Port
        var portAt: Mark
        var hour: Int
        var minute: Int
        var clockAt: Mark
        var day: DateComponents?
        var instant: Date?
        /// Where the same stop is written again (a summary's, then its leg's).
        var alsoAt: [Int] = []
        /// Its day was written by it, not taken from another stop.
        var dayGiven: Bool { givenDay != nil }
        var givenDay: DateComponents?
    }

    /// - Parameter byName: Airports by their names ("Heathrow (London) Terminal 5"), for
    ///   a page that gives no codes.
    static func stopLegs(_ text: String, byName: Bool, reference: Date, calendar: Calendar) -> TripFields? {
        // A ticket's or a booking's words: not an article that names flights and their times.
        let lowered = text.lowercased()
        guard ticketWords.contains(where: lowered.contains) else { return nil }
        let lines = text.components(separatedBy: .newlines)
        guard lines.count <= 600 else { return nil }
        var ports: [(port: Port, at: Mark)] = []
        var clocks: [(hour: Int, minute: Int, at: Mark)] = []
        var days: [(day: DayMention, at: Mark)] = []
        var flights: [(carrier: String, number: String, key: String, at: Mark)] = []
        var terminals: [Int: [String]] = [:]
        var busy = Set<Int>()
        var rank = 0
        for (index, line) in lines.enumerated() {
            let linePorts = byName ? namedPorts(in: line) : codedPorts(in: line)
            let lineClocks = Self.clocks(in: line)
            let lineDays = dayMentions(in: line).filter { !isIssueContext(line[..<$0.range.lowerBound]) }
            let lineFlights = flightNumbers(in: line)
            let isRoute = line.firstMatch(of: routeLine) != nil
            if let terminal = line.firstMatch(of: terminalLabel) { terminals[index, default: []].append(String(terminal.output.1)) }
            guard !linePorts.isEmpty || !lineClocks.isEmpty || !lineDays.isEmpty || !lineFlights.isEmpty || isRoute else { continue }
            rank += 1
            let at = Mark(line: index, rank: rank)
            if !isRoute { ports += linePorts.map { ($0, at) } }
            clocks += lineClocks.map { ($0.hour, $0.minute, at) }
            days += lineDays.map { ($0, at) }
            flights += lineFlights.map { ($0.carrier, $0.number, $0.key, at) }
            if !linePorts.isEmpty || !lineClocks.isEmpty || !lineFlights.isEmpty { busy.insert(index) }
        }
        let portLines = Set(ports.map { $0.at.line })
        guard !flights.isEmpty, ports.count >= 2, clocks.count >= 2, ports.count <= 200, clocks.count <= 200 else { return nil }

        // A year far from the one most of the page's days have is a misreading ("6 Nov 20"
        // for "06 Nov 26"): theirs.
        let years = days.compactMap(\.day.year)
        if let usual = Dictionary(grouping: years, by: { $0 }).max(by: { $0.value.count < $1.value.count }),
           usual.value.count >= 2 {
            for index in days.indices {
                if let year = days[index].day.year, abs(year - usual.key) > 1 { days[index].day.year = usual.key }
            }
        }
        // The journey's first day: the year of days written without one, and the day of
        // stops written without any.
        let issued = issueDate(in: text, calendar: calendar)
        func components(_ mention: DayMention) -> DateComponents? {
            resolve(mention, issued: issued, reference: reference, calendar: calendar)
                .map { calendar.dateComponents([.year, .month, .day], from: $0) }
        }
        let firstDay = days.lazy.compactMap { components($0.day) }.first
        // Each time's day: on its line, else the one written nearest it.
        var clockDays: [Int: DateComponents] = [:]
        for (dayIndex, clockIndex) in align(days.map { $0.at }, clocks.map { $0.at }) {
            clockDays[clockIndex] = components(days[dayIndex].day)
        }

        // The airports written with their names, unless they make no journey: then the
        // bare codes too ("AMD" over its airport's name in brackets).
        var legs = journey(
            ports: ports.filter { $0.port.named }, clocks: clocks, clockDays: clockDays,
            portLines: portLines, firstDay: firstDay, calendar: calendar
        )
        if legs.isEmpty {
            legs = journey(ports: ports, clocks: clocks, clockDays: clockDays, portLines: portLines, firstDay: firstDay, calendar: calendar)
        }
        guard !legs.isEmpty else { return nil }

        // Each leg's flight: in order, when there's one for each; else the one written
        // nearest its departure.
        var distinct: [(carrier: String, number: String, key: String, at: Mark)] = []
        for flight in flights where !distinct.contains(where: { $0.key == flight.key }) { distinct.append(flight) }
        var used = Set<String>()
        var result: [TripLeg] = []
        for (index, leg) in legs.enumerated() {
            let flight = distinct.count == legs.count ? distinct[index] : distinct
                .filter { !used.contains($0.key) && abs($0.at.rank - leg.from.portAt.rank) <= 6 }
                .min { abs($0.at.rank - leg.from.portAt.rank) < abs($1.at.rank - leg.from.portAt.rank) }
            if let flight { used.insert(flight.key) }
            var trip = TripLeg(
                carrier: flight?.carrier, number: flight?.number,
                from: leg.from.port.code.flatMap(Airports.city(forCode:)) ?? leg.from.port.city, fromCode: leg.from.port.code,
                to: leg.to.port.code.flatMap(Airports.city(forCode:)) ?? leg.to.port.city, toCode: leg.to.port.code,
                departure: localDate(leg.from, calendar: calendar), arrival: localDate(leg.to, calendar: calendar)
            )
            // Its terminal where any of its mentions has one.
            trip.terminal = ([leg.from.portAt.line] + leg.from.alsoAt).lazy
                .compactMap { terminal(of: $0, lines: lines.count, terminals: terminals, busy: busy, portLines: portLines) }.first
            result.append(trip)
        }
        guard result.contains(where: { $0.number != nil }) else { return nil }
        if result.count == 1 {
            result[0].seat = text.firstMatch(of: #/(?:seat|座位|座席)[:：\s]*(\d{1,2}[A-K])\b/#.ignoresCase()).map { String($0.output.1) }
            result[0].gate = text.firstMatch(of: #/(?:gate|登机口|搭乗口)[:：\s]*([A-Z]?\d{1,3}[A-Z]?)\b/#.ignoresCase()).map { String($0.output.1) }
        }
        return TripFields(mode: .flight, legs: result, bookingCode: booking(in: text), origin: .text)
    }

    /// The legs the stops make: each airport matched with its time, given its day, put in
    /// the order they happen; where the airport changes from one stop to the next (within
    /// a day), a leg.
    static func journey(
        ports: [(port: Port, at: Mark)], clocks: [(hour: Int, minute: Int, at: Mark)], clockDays: [Int: DateComponents],
        portLines: Set<Int>, firstDay: DateComponents?, calendar: Calendar
    ) -> [(from: Stop, to: Stop)] {
        let bare = Set(ports.indices.filter { !ports[$0].port.named })
        var stops = pair(ports.map { $0.at }, clocks.map { $0.at }, portLines: portLines, bare: bare).map { portIndex, clockIndex in
            Stop(
                port: ports[portIndex].port, portAt: ports[portIndex].at,
                hour: clocks[clockIndex].hour, minute: clocks[clockIndex].minute, clockAt: clocks[clockIndex].at,
                day: clockDays[clockIndex], givenDay: clockDays[clockIndex]
            )
        }
        guard stops.count >= 2 else { return [] }
        // Each leg's two stops together: the one written first is where it leaves from,
        // unless the journey is already at the other (a row whose arrival is printed a
        // little higher). A stop without its day takes the day of the stop before it
        // (or the next, not to come before it); an arrival without its day, its
        // departure's (or the next, landing after midnight).
        var resolved: [Stop] = []
        var index = 0
        while index < stops.count {
            guard index + 1 < stops.count, stops[index].port.key != stops[index + 1].port.key else {
                resolved.append(leaving(stops[index], after: resolved.last, firstDay: firstDay, calendar: calendar))
                index += 1
                continue
            }
            var first = stops[index], second = stops[index + 1]
            if let previous = resolved.last, previous.port.key == second.port.key { swap(&first, &second) }
            first = leaving(first, after: resolved.last, firstDay: firstDay, calendar: calendar)
            second = arriving(second, after: first, calendar: calendar)
            // Two columns read row by row: the arrival's time and day, in a shorter column,
            // may come before the departure's.
            if let leaves = first.instant, let arrives = second.instant, arrives < leaves, first.day != nil, second.day != nil,
               stops[index].dayGiven, stops[index + 1].dayGiven,
               max(first.portAt.line, second.portAt.line) < min(first.clockAt.line, second.clockAt.line)
                || min(first.portAt.line, second.portAt.line) > max(first.clockAt.line, second.clockAt.line) {
                var departing = first
                var arrival = second
                (departing.hour, departing.minute, departing.day, departing.givenDay, departing.clockAt) =
                    (second.hour, second.minute, second.day, second.givenDay, second.clockAt)
                (arrival.hour, arrival.minute, arrival.day, arrival.givenDay, arrival.clockAt) =
                    (first.hour, first.minute, first.day, first.givenDay, first.clockAt)
                departing.instant = departing.day.flatMap { instant(departing, day: $0, calendar: calendar) }
                arrival.instant = arrival.day.flatMap { instant(arrival, day: $0, calendar: calendar) }
                if let newLeaves = departing.instant, let newArrives = arrival.instant,
                   isFlightLength(newArrives.timeIntervalSince(newLeaves)) {
                    first = departing
                    second = arrival
                }
            }
            resolved += [first, second]
            index += 2
        }
        stops = resolved
        // Each stop once (a summary repeats them), in the order they happen.
        var timeline: [(stop: Stop, instant: Date)] = []
        for stop in stops {
            guard let when = stop.instant else { continue }
            if let same = timeline.firstIndex(where: { $0.stop.port.key == stop.port.key && $0.instant == when }) {
                timeline[same].stop.alsoAt.append(stop.portAt.line)
            } else {
                timeline.append((stop, when))
            }
        }
        timeline.sort { $0.instant < $1.instant }
        var legs: [(from: Stop, to: Stop)] = []
        var position = 0
        while position + 1 < timeline.count {
            let from = timeline[position], to = timeline[position + 1]
            if from.stop.port.key != to.stop.port.key, isFlightLength(to.instant.timeIntervalSince(from.instant)) {
                legs.append((from.stop, to.stop))
                // An arrival is no departure: the next leg leaves from a later stop.
                position += 2
            } else {
                position += 1
            }
        }
        return legs
    }

    /// A departure's day: its own, else the day of the stop before it, or the next day
    /// that doesn't put it before that stop.
    static func leaving(_ stop: Stop, after previous: Stop?, firstDay: DateComponents?, calendar: Calendar) -> Stop {
        var stop = stop
        if let day = stop.day {
            stop.instant = instant(stop, day: day, calendar: calendar)
            return stop
        }
        guard let base = previous?.day ?? firstDay else { return stop }
        return dated(stop, from: base, calendar: calendar) { when in
            previous?.instant.map { when >= $0 } ?? true
        }
    }

    /// An arrival's day: its own, else its departure's, or the next day that makes the
    /// flight a flight's length (landing after midnight).
    static func arriving(_ stop: Stop, after departure: Stop, calendar: Calendar) -> Stop {
        var stop = stop
        if let day = stop.day {
            stop.instant = instant(stop, day: day, calendar: calendar)
            return stop
        }
        guard let base = departure.day else { return stop }
        return dated(stop, from: base, calendar: calendar) { when in
            departure.instant.map { isFlightLength(when.timeIntervalSince($0)) } ?? true
        }
    }

    /// The stop on the first of three days from `base` that suits it, else on `base`.
    static func dated(_ stop: Stop, from base: DateComponents, calendar: Calendar, suits: (Date) -> Bool) -> Stop {
        guard let baseDate = calendar.date(from: base) else { return stop }
        var stop = stop
        for offset in [0, 1, 2, 0] {
            guard let date = calendar.date(byAdding: .day, value: offset, to: baseDate) else { continue }
            let day = calendar.dateComponents([.year, .month, .day], from: date)
            stop.day = day
            stop.instant = instant(stop, day: day, calendar: calendar)
            if let when = stop.instant, suits(when) { return stop }
        }
        return stop
    }

    static func isFlightLength(_ interval: TimeInterval) -> Bool {
        interval >= 15 * 60 && interval <= 21 * 3600
    }

    /// The moment a stop is, in its airport's time zone (the calendar's for an airport
    /// whose zone isn't known).
    static func instant(_ stop: Stop, day: DateComponents, calendar: Calendar) -> Date? {
        var local = calendar
        if let zone = stop.port.code.flatMap(Airports.timeZone(forCode:)) { local.timeZone = zone }
        return local.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: stop.hour, minute: stop.minute))
    }

    /// A stop's day and time as written (the airport's own clock), as times are kept.
    static func localDate(_ stop: Stop, calendar: Calendar) -> Date? {
        guard let day = stop.day else { return nil }
        return calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: stop.hour, minute: stop.minute))
    }

    /// The terminal written on an airport's line, else under it before anything else is.
    /// A row of two airports ("(SYD)" beside "(LAX)") has its two terminals under it in
    /// the same order; with only one there, whose it is isn't known.
    static func terminal(of line: Int, lines: Int, terminals: [Int: [String]], busy: Set<Int>, portLines: Set<Int>) -> String? {
        if let own = terminals[line] { return Set(own).count == 1 ? own.first : nil }
        let pairedBelow = portLines.contains(line + 1), pairedAbove = portLines.contains(line - 1)
        var found: [String] = []
        var next = pairedBelow ? line + 2 : line + 1
        while next < min(lines, line + 5), !busy.contains(next) {
            found += terminals[next] ?? []
            next += 1
        }
        if pairedBelow { return found.count == 2 ? found[0] : nil }
        if pairedAbove { return found.count == 2 ? found[1] : nil }
        return Set(found).count == 1 ? found.first : nil
    }

    /// Each airport with its time. A row's airports ("AMD", "DEL") come together and its
    /// times together, before or after them: each run of airports goes with the run of
    /// times beside it when they're as many, in order. What's left is aligned as written.
    /// A bare code (no name by it, "LAX") goes only with a time a few lines from it: one
    /// further off is more likely a drawing's of the route than a stop.
    static func pair(_ ports: [Mark], _ clocks: [Mark], portLines: Set<Int>, bare: Set<Int> = [], skip: Double = 4) -> [(Int, Int)] {
        func near(_ port: Int, _ clock: Int) -> Bool { !bare.contains(port) || abs(ports[port].rank - clocks[clock].rank) <= 3 }
        // Runs: tokens of one kind one after another, a few lines apart at most, no airport
        // between (a code left out: the summary's "AMS" between its times and the leg's).
        typealias Token = (port: Bool, index: Int, at: Mark)
        var tokens: [Token] = ports.indices.map { (port: true, index: $0, at: ports[$0]) }
            + clocks.indices.map { (port: false, index: $0, at: clocks[$0]) }
        tokens.sort { ($0.at.line, $0.port ? 0 : 1) < ($1.at.line, $1.port ? 0 : 1) }
        var runs: [[Token]] = []
        for token in tokens {
            if let last = runs.last?.last, last.port == token.port, token.at.line - last.at.line <= 4,
               token.port || !portLines.contains(where: { $0 > last.at.line && $0 < token.at.line }) {
                runs[runs.count - 1].append(token)
            } else {
                runs.append([token])
            }
        }
        func cost(_ a: Mark, _ b: Mark) -> Double { Double(abs(a.rank - b.rank)) + Double(abs(a.line - b.line)) / 4 }
        var pairs: [(Int, Int)] = []
        var pairedPorts = Set<Int>(), pairedClocks = Set<Int>()
        // Each run with the one beside it, as many each, from the top; then, further apart, a
        // row's runs of two or more left beside each other (a summary's times, then its
        // airports under the route's drawing).
        var usedRuns = Set<Int>()
        for (limit, smallest) in [(2 * skip, 1), (4 * skip, 2)] {
            var index = 0
            while index + 1 < runs.count {
                let first = runs[index], second = runs[index + 1]
                let zipped = zip(first, second).map { $0.port ? ($0, $1) : ($1, $0) }
                if !usedRuns.contains(index), !usedRuns.contains(index + 1), first[0].port != second[0].port,
                   first.count == second.count, first.count >= smallest,
                   zipped.allSatisfy({ cost($0.0.at, $0.1.at) < limit && near($0.0.index, $0.1.index) }) {
                    usedRuns.formUnion([index, index + 1])
                    for (port, clock) in zipped {
                        pairs.append((port.index, clock.index))
                        pairedPorts.insert(port.index)
                        pairedClocks.insert(clock.index)
                    }
                    index += 2
                } else {
                    index += 1
                }
            }
        }
        let restPorts = ports.indices.filter { !pairedPorts.contains($0) }
        let restClocks = clocks.indices.filter { !pairedClocks.contains($0) }
        for (portIndex, clockIndex) in align(restPorts.map { ports[$0] }, restClocks.map { clocks[$0] }, skip: skip, allowed: { near(restPorts[$0], restClocks[$1]) }) {
            pairs.append((restPorts[portIndex], restClocks[clockIndex]))
        }
        return pairs.sorted { $0.0 < $1.0 }
    }

    /// Two-way alignment of tokens written in order (airports and times, days and times):
    /// each pair as near as can be, each token at most once, neither order crossed. A token
    /// with nothing near stays alone.
    static func align(_ left: [Mark], _ right: [Mark], skip: Double = 4, allowed: (Int, Int) -> Bool = { _, _ in true }) -> [(Int, Int)] {
        let n = left.count, m = right.count
        guard n > 0, m > 0, n * m <= 40_000 else { return [] }
        // A pair not allowed costs more than leaving both alone.
        func cost(_ i: Int, _ j: Int) -> Double {
            guard allowed(i, j) else { return 4 * skip }
            return Double(abs(left[i].rank - right[j].rank)) + Double(abs(left[i].line - right[j].line)) / 4
        }
        var table = Array(repeating: Array(repeating: 0.0, count: m + 1), count: n + 1)
        for i in 0...n { table[i][0] = Double(i) * skip }
        for j in 0...m { table[0][j] = Double(j) * skip }
        for i in 1...n {
            for j in 1...m {
                table[i][j] = min(table[i - 1][j] + skip, table[i][j - 1] + skip, table[i - 1][j - 1] + cost(i - 1, j - 1))
            }
        }
        var pairs: [(Int, Int)] = []
        var i = n, j = m
        while i > 0, j > 0 {
            let paired = cost(i - 1, j - 1)
            if paired < 2 * skip, table[i][j] == table[i - 1][j - 1] + paired {
                pairs.append((i - 1, j - 1))
                i -= 1
                j -= 1
            } else if table[i][j] == table[i - 1][j] + skip {
                i -= 1
            } else {
                j -= 1
            }
        }
        return pairs.reversed()
    }

    /// Words every airline's e-ticket or confirmation has one of.
    static let ticketWords = [
        "ticket", "itinerary", "booking", "confirmation", "reservation", "pnr", "depart", "flight", "boarding",
        "航班", "机票", "行程", "订单", "搭乗", "予約", "航空券", "便名",
    ]

    // MARK: Tokens

    /// "ORD→YUL", "AMD - DEL JL 9604", "SYD › LAX › ATL", "SYD • LAX • ATL", "Chicago ORD → London LHR": a
    /// route, its airports' times written elsewhere.
    static var routeLine: Regex<Substring> {
        #/\b[A-Z]{3}\b[ \t]*(?:→|->|➔|➝|⟶|›|»|>|–|—|-|•|·|✈|\bto\b)[ \t]*(?:\p{L}[\p{L}'’.]*[ \t]+){0,3}[A-Z]{3}\b/#
    }

    static var terminalLabel: Regex<(Substring, Substring)> {
        #/(?:[Tt]erminal|TERMINAL|航站楼|ターミナル)[ \t]*[:：]?[ \t]*T?(\d{1,2}[A-Z]?|[A-Z])(?![\p{L}\d])/#
    }

    /// An airport by its code: in brackets after its name ("Sydney, Australia (SYD)"),
    /// after its city ("Chicago ORD") or before it ("DEL Delhi"); or alone, as a page's
    /// columns print it ("AMD"). Text recognition may give a table's row as one line
    /// ("Japan Airlines JL 9604 AMD DEL", "Chicago ORD Montréal YUL"): each one in it.
    static func codedPorts(in line: String) -> [Port] {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        func usable(_ code: Substring) -> Bool { !notAirports.contains(String(code)) }
        func known(_ code: Substring) -> Bool { usable(code) && Airports.byCode[String(code)] != nil }
        let bracketed = trimmed.matches(of: #/\(([A-Z]{3})\)/#).filter { usable($0.output.1) }
        if !bracketed.isEmpty {
            // Each one's name: what's written since the one before.
            let small: Set<String> = ["de", "du", "des", "la", "le", "del", "di", "da", "van", "von", "der", "airport", "international", "intl", "y"]
            var ports: [Port] = []
            var from = trimmed.startIndex
            for match in bracketed {
                let before = trimmed[from..<match.range.lowerBound]
                from = match.range.upperBound
                // Not one in a sentence ("You change planes in Los Angeles, CA (LAX)").
                let lowerWords = before.split(whereSeparator: { $0 == " " || $0 == "," })
                    .filter { $0.first?.isLowercase == true && !small.contains($0.lowercased()) }
                if lowerWords.count >= 2 { continue }
                let name = before.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) }
                ports.append(Port(code: String(match.output.1), city: name.flatMap { $0.isEmpty ? nil : $0 }, named: true))
            }
            return ports
        }
        // Each of the city's words a capital's ("Chicago ORD", not "Operated by KLM"); a
        // code not known only when it's the whole line.
        if let match = trimmed.wholeMatch(of: #/(\p{Lu}[\p{L}'’.\-]*(?:[ ,]+\p{Lu}[\p{L}'’.\-]*){0,3})[ ]+([A-Z]{3})/#),
           usable(match.output.2), match.output.1.contains(where: \.isLowercase),
           // Not two airports in a row ("Chicago ORD Montréal YUL").
           !match.output.1.split(whereSeparator: { $0 == " " || $0 == "," }).contains(where: { $0.count == 3 && known($0) }) {
            return [Port(code: String(match.output.2), city: String(match.output.1), named: true)]
        }
        let cityCodes = trimmed.matches(of: #/(\p{Lu}\p{Ll}[\p{L}'’.\-]*(?:[ ]\p{Lu}\p{Ll}[\p{L}'’.\-]*){0,2})[ ]([A-Z]{3})(?![\p{L}\d])/#)
            .filter { known($0.output.2) }
        if !cityCodes.isEmpty {
            return cityCodes.map { Port(code: String($0.output.2), city: String($0.output.1), named: true) }
        }
        if let match = trimmed.wholeMatch(of: #/([A-Z]{3})[ ]*[-–]?[ ]*(\p{Lu}\p{Ll}[\p{L}'’.\-]*(?:[ ]\p{L}[\p{L}'’.\-]*){0,2})/#),
           known(match.output.1) {
            return [Port(code: String(match.output.1), city: String(match.output.2), named: true)]
        }
        // Codes alone ("AMD", a drawing's "SYD LAX ATL", a row's "… JL 9604 AMD DEL"):
        // known airports only, not a piece of a watermark's "SAMPLE"; not in a sentence.
        guard trimmed.split(separator: " ").count <= 10 else { return [] }
        return trimmed.matches(of: #/\b([A-Z]{3})\b/#).filter { known($0.output.1) }
            .map { Port(code: String($0.output.1), city: nil, named: false) }
    }

    /// An airport by its name: a known one ("Heathrow (London) Terminal 5"), or one the
    /// line calls an airport.
    static func namedPorts(in line: String) -> [Port] {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.count <= 80 else { return [] }
        let lowered = trimmed.lowercased()
        if let known = Airports.all.first(where: { airport in airport.names.contains { lowered.contains($0) } }) {
            return [Port(code: known.code, city: known.city, named: true)]
        }
        guard let named = trimmed.firstMatch(of: #/(\p{Lu}[\p{L}.'’\-]*(?:[ ]\p{L}[\p{L}.'’\-]*){0,5}?[ ](?:International[ ])?Airport|\p{Han}{2,12}机场)/#)
        else { return [] }
        let airport = Airports.airport(named: String(named.output.1))
        return [Port(code: airport?.code, city: airport?.city ?? shortAirportName(String(named.output.1)), named: true)]
    }

    /// The times of day on a line: "14:35", "10:40 AM", "2:25pm". Not one when it was
    /// booked or issued, a boarding or check-in time, or a printout's ("9/29/26, 2:08 PM").
    static func clocks(in line: String) -> [(hour: Int, minute: Int)] {
        let lowered = line.lowercased()
        guard !isIssueContext(lowered), line.firstMatch(of: #/\b\d{1,2}/\d{1,2}/\d{2,4}\b/#) == nil, !isPrintoutStamp(line[...]),
              !["board", "check-in", "check in", "gate clos", "登机", "搭乗", "集合"].contains(where: lowered.contains)
        else { return [] }
        return line.matches(of: #/(?:^|[^\d:：/.])([01]?\d|2[0-3])[:：]([0-5]\d)(?![\d:：])(?:[ ]?([AaPp])\.?[ ]?[Mm](?![\p{L}])\.?)?/#)
            .compactMap { match in
                guard var hour = Int(match.output.1), let minute = Int(match.output.2) else { return nil }
                if let half = match.output.3 {
                    guard (1...12).contains(hour) else { return nil }
                    if half.lowercased() == "p", hour < 12 { hour += 12 }
                    if half.lowercased() == "a", hour == 12 { hour = 0 }
                }
                return (hour, minute)
            }
    }

    /// Flight numbers as printed ("JL 9604", "DL0040", "Flight EK517"): not an aircraft's
    /// type ("A350-900", "A321neo"), not a code labelled as something else.
    static func flightNumbers(in line: String) -> [(carrier: String, number: String, key: String)] {
        line.matches(of: #/\b([A-Z][A-Z0-9]|[0-9][A-Z])([ ]?)(\d{1,4})(?![\d:：\p{L}\-])/#).compactMap { match in
            let carrier = String(match.output.1)
            let before = String(line[..<match.range.lowerBound].suffix(14))
            let labelledOther = before.firstMatch(of: notFlightLabels) != nil && before.firstMatch(of: flightLabels) == nil
            guard isFlightNumber(carrier), !carrier.allSatisfy(\.isNumber), !labelledOther,
                  !before.lowercased().contains("aircraft"), let digits = Int(match.output.3) else { return nil }
            return (carrier, carrier + String(match.output.2) + String(match.output.3), carrier + String(digits))
        }
    }
}
