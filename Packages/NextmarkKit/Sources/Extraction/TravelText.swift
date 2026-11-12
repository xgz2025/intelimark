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

/// Flights and trains read from text: a ticket's or itinerary's PDF, the text in a
/// screenshot of one, a calendar event's name. Says nothing unless the text clearly
/// is one: an itinerary's table of legs, a flight number with a route or the word
/// "flight", or a train number between two stations.
public enum TravelText {
    /// - Parameter needsDate: False when the date comes from elsewhere (a calendar
    ///   event's start): the route and number are enough.
    public static func parse(
        _ text: String, reference: Date = Date(), calendar: Calendar = .current, needsDate: Bool = true
    ) -> TripFields? {
        let text = halfWidth(text)
        return itinerary(text, reference: reference, calendar: calendar)
            ?? stopLegs(text, byName: false, reference: reference, calendar: calendar)
            ?? legList(text, reference: reference, calendar: calendar)
            ?? stopLegs(text, byName: true, reference: reference, calendar: calendar)
            ?? chineseTrain(text, reference: reference, calendar: calendar, needsDate: needsDate)
            ?? japaneseTrain(text, reference: reference, calendar: calendar, needsDate: needsDate)
            ?? train(text, reference: reference, calendar: calendar, needsDate: needsDate)
            ?? flight(text, reference: reference, calendar: calendar, needsDate: needsDate)
    }

    /// Full-width letters, digits and punctuation as plain ones: text recognition in
    /// Chinese or Japanese reads "(SYD)" as "（SYD）", "HGH/SYX" as "HGH／SYX", "14:35" as
    /// "14：35". Not "～", which Japanese tickets write between stations.
    static func halfWidth(_ text: String) -> String {
        guard text.unicodeScalars.contains(where: { (0xFF01...0xFF5D).contains($0.value) || $0.value == 0x3000 }) else { return text }
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            if (0xFF01...0xFF5D).contains(scalar.value), let plain = Unicode.Scalar(scalar.value - 0xFEE0) {
                scalars.append(plain)
            } else {
                scalars.append(scalar.value == 0x3000 ? " " : scalar)
            }
        }
        return String(scalars)
    }

    // MARK: Itineraries (an agent's or an airline's table of legs, IATA style)

    /// The header of an itinerary's table of legs: "ORIGIN/DES FLIGHT … DATE TIME ARRTIME".
    /// Text recognition may lose its slash ("ORIGINDES").
    static var tableHeader: Regex<Substring> { #/\b(?:ORIGIN\s*/?\s*DES(?:T(?:INATION)?)?|FROM\s*/\s*TO)\b/#.ignoresCase() }
    /// What follows the table: the fare, the payment, the notices, another passenger's page.
    static let tableEnds = ["FORM OF PAYMENT", "FARE:", "TOTAL:", "TAX:", "RESTRICTIONS", "NOTICE", "AIRLINE PNR", "ITINERARY", "ENDORSEMENT"]

    /// An itinerary laid out as a table, one row a leg: each airport its code and city
    /// ("PVG - Shanghai" over "HND - Tokyo"), the flight as printed ("JL086"), the day
    /// without its year ("07Jun", in the year of the itinerary's issue date), the
    /// departure and arrival times, the takeoff and arrival terminals. A PDF's text may
    /// come out by rows or by columns; within the table, the airports, flights, days,
    /// times and terminals keep their order either way, so each is read in order. An
    /// itinerary repeated for each passenger (one page each) is one trip.
    static func itinerary(_ text: String, reference: Date, calendar: Calendar) -> TripFields? {
        let headers = text.matches(of: tableHeader)
        guard !headers.isEmpty else { return nil }
        let issued = issueDate(in: text, calendar: calendar)
        var legs: [TripLeg] = []
        for (index, header) in headers.enumerated() {
            var end = index + 1 < headers.count ? headers[index + 1].range.lowerBound : text.endIndex
            let rest = text[header.range.upperBound..<end]
            for marker in tableEnds {
                if let found = rest.range(of: marker), found.lowerBound < end { end = found.lowerBound }
            }
            let table = String(text[header.range.upperBound..<end].prefix(3000))
            for leg in tableLegs(table, issued: issued, reference: reference, calendar: calendar)
            where !legs.contains(where: { $0.number == leg.number && $0.departure == leg.departure }) {
                legs.append(leg)
            }
        }
        guard !legs.isEmpty else { return nil }
        return TripFields(mode: .flight, legs: legs, bookingCode: booking(in: text), origin: .text)
    }

    static func tableLegs(_ table: String, issued: Date?, reference: Date, calendar: Calendar) -> [TripLeg] {
        // Each airport as its code and city ("PVG - Shanghai"), else each leg's two codes
        // ("HGH/SYX"), its cities from the code.
        var airports: [(code: String, city: String?)] = table
            .matches(of: #/\b([A-Z]{3})[ \t]*[-–—][ \t]*(\p{Lu}[\p{L}.'’]*(?:[ ]\p{Lu}[\p{L}.'’]+\b){0,2})/#)
            // Not "PVG - SYX": a second code, not a city.
            .filter { !notAirports.contains(String($0.output.1)) && !($0.output.2.count == 3 && $0.output.2.allSatisfy(\.isUppercase)) }
            .map { (code: String($0.output.1), city: Optional(String($0.output.2))) }
        if airports.count < 2 {
            airports = table.matches(of: #/\b([A-Z]{3})[ \t]*[/\-–—][ \t]*([A-Z]{3})\b/#)
                .filter { !notAirports.contains(String($0.output.1)) && !notAirports.contains(String($0.output.2)) }
                .flatMap { match in [String(match.output.1), String(match.output.2)] }
                .map { (code: $0, city: Airports.city(forCode: $0)) }
        }
        let flights = table.matches(of: #/\b([A-Z][A-Z0-9]|[0-9][A-Z])([ ]?)(\d{1,4})\b/#)
            .filter { isFlightNumber(String($0.output.1)) && !$0.output.1.allSatisfy(\.isNumber) }
        let days = dayMentions(in: table)
        var times = table.matches(of: #/(?:^|[^\d:])([01]?\d|2[0-3])[:：]([0-5]\d)(?![\d:])/#)
            .map { (hour: Int($0.output.1) ?? 0, minute: Int($0.output.2) ?? 0) }
        let terminals = table.matches(of: #/\bT(\d)\b/#).map { String($0.output.1) }
        let count = min(airports.count / 2, flights.count, days.count)
        guard count > 0 else { return [] }
        // Times as reservation systems print them, without a colon ("1015"), standing alone
        // after the day, not part of a flight's number.
        if times.count < count {
            let flightSpans = flights.map(\.range)
            times = table.matches(of: #/(?:^|[\s|])([01]\d|2[0-3])([0-5]\d)(?=$|[\s|])/#)
                .filter { match in !flightSpans.contains { $0.overlaps(match.range) } }
                .filter { match in days.contains { $0.range.upperBound <= match.range.lowerBound } }
                .map { (hour: Int($0.output.1) ?? 0, minute: Int($0.output.2) ?? 0) }
        }
        // A row may print more than one day (a fare's "not valid before/after"): each
        // row's first. Its times: departure and arrival, or the departure alone.
        let dayStride = days.count % count == 0 ? days.count / count : 1
        let timeStride = times.count >= 2 * count && times.count % count == 0 ? times.count / count : (times.count >= count ? 1 : 0)
        var legs: [TripLeg] = []
        for i in 0..<count {
            let flight = flights[i]
            let carrier = String(flight.output.1)
            let from = airports[2 * i]
            let to = airports[2 * i + 1]
            var leg = TripLeg(
                carrier: carrier,
                // As the itinerary prints it: "JL086", "MU 523".
                number: carrier + String(flight.output.2) + String(flight.output.3),
                from: from.city, fromCode: from.code, to: to.city, toCode: to.code
            )
            guard let day = resolve(days[i * dayStride], issued: issued, reference: reference, calendar: calendar) else { continue }
            let departure = timeStride > 0 ? times[i * timeStride] : nil
            if let departure, let leaves = calendar.date(bySettingHour: departure.hour, minute: departure.minute, second: 0, of: day) {
                leg.departure = leaves
                if timeStride >= 2 {
                    let arrival = times[i * timeStride + 1]
                    if var arrives = calendar.date(bySettingHour: arrival.hour, minute: arrival.minute, second: 0, of: day) {
                        // Landing after midnight.
                        if arrives < leaves { arrives = calendar.date(byAdding: .day, value: 1, to: arrives) ?? arrives }
                        leg.arrival = arrives
                    }
                }
            } else {
                leg.departure = day
                leg.departureHasTime = false
            }
            // Each row's takeoff and arrival terminals: the takeoff one is where to go.
            if terminals.count == 2 * count { leg.terminal = terminals[2 * i] }
            legs.append(leg)
        }
        return legs
    }

    /// When the ticket was issued ("DATE OF ISSUE:28May25"): the year of an itinerary's
    /// days, which it prints without one.
    static func issueDate(in text: String, calendar: Calendar) -> Date? {
        let label = #/(?:DATE\s+OF\s+ISSUE|ISSUE\s+DATE|DATE\s+ISSUED|ISSUED(?:\s+ON)?|出票日期|出票时间|开票日期|発券日)[:：\s]*/#.ignoresCase()
        for match in text.matches(of: label) {
            let after = String(text[match.range.upperBound...].prefix(24))
            if let day = dayMentions(in: after).first, after[..<day.range.lowerBound].allSatisfy(\.isWhitespace),
               let year = day.year, let date = calendar.date(from: DateComponents(year: year, month: day.month, day: day.day)) {
                return date
            }
            // "2025-05-28", "2025年5月28日".
            if let iso = after.firstMatch(of: #/^\s*(20\d{2})\s*[-/.年]\s*(\d{1,2})\s*[-/.月]\s*(\d{1,2})/#),
               let year = Int(iso.output.1), let month = Int(iso.output.2), let day = Int(iso.output.3),
               let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) {
                return date
            }
        }
        return nil
    }

    // MARK: Itineraries listed leg by leg (Trip.com's, an airline's confirmation)

    /// "08:10, January 31, 2020 · Changchun Longjia International Airport T2 · FM9160 /
    /// 11:00, January 31, 2020 · Pudong International Airport T1": each leg its departure
    /// and arrival (a time with its day), its two airports by name (and the terminal after
    /// one), and its flight. An airport's name gives its city and code where it's a known
    /// one (Pudong is Shanghai's PVG).
    static func legList(_ text: String, reference: Date, calendar: Calendar) -> TripFields? {
        let days = dayMentions(in: text)
        guard !days.isEmpty else { return nil }
        // Each time with the day beside it, either way round ("08:10, January 31, 2020",
        // "2020-01-31 08:10").
        var stamps: [(date: Date, range: Range<String.Index>)] = []
        for time in text.matches(of: #/\b([01]?\d|2[0-3])[:：]([0-5]\d)\b/#) {
            // Not when it was booked ("Booked On: 19:06, January 29, 2020").
            guard !isIssueContext(text[..<time.range.lowerBound].suffix(28)), let day = days.first(where: { day in
                let gap = day.range.lowerBound >= time.range.upperBound
                    ? text[time.range.upperBound..<day.range.lowerBound] : day.range.upperBound <= time.range.lowerBound
                    ? text[day.range.upperBound..<time.range.lowerBound] : nil
                return gap.map { $0.count <= 3 && $0.allSatisfy { $0 == "," || $0 == " " } } ?? false
            }), let date = resolve(day, issued: nil, reference: reference, calendar: calendar),
            let stamp = calendar.date(bySettingHour: Int(time.output.1) ?? 0, minute: Int(time.output.2) ?? 0, second: 0, of: date)
            else { continue }
            stamps.append((stamp, time.range))
        }
        guard stamps.count >= 2, let first = stamps.first?.range.lowerBound, let last = stamps.last?.range.upperBound else { return nil }
        // The legs' part of the page: from the first time to a little after the last.
        let end = text.index(last, offsetBy: 400, limitedBy: text.endIndex) ?? text.endIndex
        let part = String(text[first..<end])
        let airports = part.matches(of: #/(\p{Lu}[\p{L}.'’\-]*(?:[ ]\p{L}[\p{L}.'’\-]*){0,7}?[ ]Airport|\p{Han}{2,12}机场)(?:[ ]*(?:Terminal[ ]*|航站楼[ ]*)?T?(\d)\b)?/#)
            .map { (name: String($0.output.1), terminal: $0.output.2.map(String.init)) }
        let flights = part.matches(of: #/\b([A-Z][A-Z0-9]|[0-9][A-Z])([ ]?)(\d{2,4})(?![\d:：A-Za-z])/#)
            .filter { isFlightNumber(String($0.output.1)) && !$0.output.1.allSatisfy(\.isNumber) }
        let count = min(flights.count, stamps.count / 2, airports.count / 2)
        guard count > 0 else { return nil }
        var legs: [TripLeg] = []
        for i in 0..<count {
            let flight = flights[i]
            let carrier = String(flight.output.1)
            let from = airports[2 * i]
            let to = airports[2 * i + 1]
            let fromPort = Airports.airport(named: from.name)
            let toPort = Airports.airport(named: to.name)
            var leg = TripLeg(
                carrier: carrier,
                number: carrier + String(flight.output.2) + String(flight.output.3),
                from: fromPort?.city ?? Self.shortAirportName(from.name), fromCode: fromPort?.code,
                to: toPort?.city ?? Self.shortAirportName(to.name), toCode: toPort?.code,
                departure: stamps[2 * i].date, arrival: stamps[2 * i + 1].date, terminal: from.terminal
            )
            leg.departureHasTime = true
            legs.append(leg)
        }
        return TripFields(mode: .flight, legs: legs, bookingCode: booking(in: text), origin: .text)
    }

    /// "Netaji Subhas Chandra Bose International Airport" → "Netaji Subhas Chandra Bose".
    static func shortAirportName(_ name: String) -> String {
        let short = name.replacing(#/(?:[ ]International)?[ ]Airport$|(?:国际)?机场$/#, with: "")
        return short.isEmpty ? name : short
    }

    // MARK: Flights

    static let flightWords = ["flight", "boarding pass", "boarding", "itinerary", "e-ticket", "航班", "登机", "机票", "行程单", "搭乗", "便名", "航空券"]
    static let departureWords = ["departure", "departs", "depart", "dep", "起飞", "出发", "计划起飞", "出発"]
    /// Labels before a code that isn't a flight's: a booking reference, a ticket's or an
    /// ID's number ("PNR:", "ID NUMBER:"), unless they're the flight's ("Flight No.").
    static var notFlightLabels: Regex<Substring> { #/\b(?:pnr|nbr|number|no|id|order|code|ref|booking|ticket|conj|tel|fax)\b|订单|证件/#.ignoresCase() }
    static var flightLabels: Regex<Substring> { #/flight|航班|便名/#.ignoresCase() }

    static func flight(_ text: String, reference: Date, calendar: Calendar, needsDate: Bool) -> TripFields? {
        let lowered = text.lowercased()
        // "PVG → NRT", or "HGH/SYX" between two known airports.
        // A Chinese ticket's city may sit between ("SHA → 北京首都 PEK").
        let pair = text.firstMatch(of: #/\b([A-Z]{3})\s*(?:→|->|–|—|-|>|to|至|飞往)\s*(?:\p{Han}{1,10}\s*)?([A-Z]{3})\b/#)
            ?? text.matches(of: #/\b([A-Z]{3})[ ]?/[ ]?([A-Z]{3})\b/#).first { match in
                Airports.byCode[String(match.output.1)] != nil && Airports.byCode[String(match.output.2)] != nil
            }
        // A code part of a longer one ("BR46D5", a booking reference) isn't a flight, nor
        // one labelled as something else ("ID NUMBER:EK04").
        let numbers = text.matches(of: #/\b([A-Z][A-Z0-9]|[0-9][A-Z])(\s?)(\d{2,4})(?![\d:：A-Za-z])/#)
        guard pair != nil || flightWords.contains(where: lowered.contains),
              let number = numbers.first(where: { match in
                  let before = String(text[..<match.range.lowerBound].suffix(14))
                  let labelledOther = before.firstMatch(of: notFlightLabels) != nil && before.firstMatch(of: flightLabels) == nil
                  return isFlightNumber(String(match.output.1)) && !match.output.1.allSatisfy(\.isNumber) && !labelledOther
              })
        else { return nil }
        let carrier = String(number.output.1)
        // "PVG → NRT" on a line, else each airport in its own column: its code, with its
        // city under or after it ("JFK / New York … MUC / Munich").
        let columns = pair == nil ? Self.airports(in: text) : []
        var leg = TripLeg(
            carrier: carrier,
            // As the ticket prints it: "MU 523", "JL086".
            number: carrier + (number.output.2.isEmpty ? "" : " ") + String(number.output.3),
            from: columns.count == 2 ? columns[0].city : nil,
            fromCode: pair.map { String($0.output.1) } ?? (columns.count == 2 ? columns[0].code : nil),
            to: columns.count == 2 ? columns[1].city : nil,
            toCode: pair.map { String($0.output.2) } ?? (columns.count == 2 ? columns[1].code : nil)
        )
        // A known airport's city where the ticket gives only its code ("PVG → NRT").
        leg.from = leg.from ?? leg.fromCode.flatMap(Airports.city(forCode:))
        leg.to = leg.to ?? leg.toCode.flatMap(Airports.city(forCode:))
        let when = departure(in: text, keywords: departureWords, reference: reference, calendar: calendar)
        guard when != nil || !needsDate else { return nil }
        leg.departure = when?.date
        leg.departureHasTime = when?.hasTime ?? true
        leg.seat = text.firstMatch(of: #/(?:seat|座位|座席)[:：\s]*(\d{1,2}[A-K])\b/#.ignoresCase()).map { String($0.output.1) }
        leg.gate = text.firstMatch(of: #/(?:gate|登机口|搭乗口)[:：\s]*([A-Z]?\d{1,3}[A-Z]?)\b/#.ignoresCase()).map { String($0.output.1) }
        leg.terminal = text.firstMatch(of: #/(?:terminal|航站楼|ターミナル)[:：\s]*T?(\d|[A-Z])\b/#.ignoresCase()).map { String($0.output.1) }
        return TripFields(mode: .flight, legs: [leg], bookingCode: booking(in: text), origin: .text)
    }

    /// Words of three capitals that aren't airports.
    static let notAirports: Set<String> = [
        "FOR", "NEW", "THE", "AND", "VIA", "PNR", "UTC", "GMT", "USD", "EUR", "CNY", "RMB", "JPY", "GBP", "AIR", "ETA", "ETD",
        "ARR", "DEP", "TBA", "TBD", "VAT", "TAX", "FEE", "PAX", "ADT", "CHD", "INF", "ONE", "WAY", "NON", "YES",
        "DOB", "FFN", "MRS", "MOB", "TEL", "FAX", "OUT", "ALL", "AED", "INR", "SGD", "HKD", "AUD", "CAD", "KRW", "THB",
        // Airlines' names in capitals.
        "KLM", "JAL", "ANA", "SAS", "TAP", "LOT",
        // A ticket's days and months: "SAT Nov 21".
        "MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN",
        "JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC",
    ]

    /// The first two airports given as a code with its city beside or under it, each
    /// once: an itinerary's columns.
    static func airports(in text: String) -> [(code: String, city: String)] {
        var found: [(code: String, city: String)] = []
        for match in text.matches(of: #/\b([A-Z]{3})[ \t]*\n?[ \t]*([A-Z][a-z]+(?:[ -][A-Z][a-z]+){0,2})\b/#) {
            let code = String(match.output.1)
            guard !notAirports.contains(code), !found.contains(where: { $0.code == code }) else { continue }
            found.append((code, String(match.output.2)))
            if found.count == 2 { break }
        }
        return found
    }

    /// A carrier code, and not a common look-alike: a time of day, a size, a unit.
    static func isFlightNumber(_ carrier: String) -> Bool {
        let notCarriers: Set<String> = [
            "AM", "PM", "UK", "US", "EU", "NO", "ID", "PO", "TV", "MB", "GB", "KG", "CM", "MM", "T1", "T2", "T3", "T4", "T5",
        ]
        return !notCarriers.contains(carrier)
    }

    // MARK: Chinese railway tickets (12306)

    /// Whether a picture's text looks like a ticket's, read or not: development builds
    /// write such a picture's text to the console, to see why it isn't read.
    static func mayBeTravel(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return flightWords.contains(where: lowered.contains) || chineseTrainWords.contains(where: text.contains)
            || text.firstMatch(of: trainWords) != nil
    }

    /// Words of a 12306 order's screen that are no station: its links and labels
    /// ("经停站", "变更到站", "改签", "二等座", "成人票", "订单详情").
    static let chineseAppWords = [
        "经停", "变更", "改签", "退", "订单", "详情", "检票", "历时", "支付", "订餐", "乘意险", "酒店", "入住", "离店",
        "收起", "服务", "预订", "预定", "票", "座", "候补", "查看", "特产", "红包", "证", "时间", "乘车", "出行", "车次", "日期",
    ]
    /// Words only a train ticket or order has: its stations may be written without "站".
    static let chineseTrainWords = ["12306", "车次", "发车", "检票", "二等座", "一等座", "商务座", "硬座", "硬卧", "软卧", "无座", "列车", "高铁", "动车", "经停站"]

    /// A 12306 ticket ("上海虹桥站 G1234 北京南站 … 14:05开 05车12A号"), or the order's screen in
    /// the app ("长沙南" over "09:19", "G1348", "上海虹桥" over "13:42", "发车时间：2021年07月03日",
    /// a seat for each passenger, "检票口A20").
    static func chineseTrain(_ text: String, reference: Date, calendar: Calendar, needsDate: Bool) -> TripFields? {
        guard let number = text.firstMatch(of: #/(?:^|[^A-Za-z0-9])([GDCZTKYLS]\d{1,4})(?!\d)/#) else { return nil }
        // Not the app's links and labels, nor a day of the week ("周六"; "周口东" is a station).
        func isAppWord(_ word: some StringProtocol) -> Bool {
            chineseAppWords.contains { word.contains($0) } || String(word).wholeMatch(of: #/(?:周|星期)[一二三四五六日天]/#) != nil
        }
        func isStation(_ word: some StringProtocol) -> Bool {
            (2...7).contains(word.count) && word.allSatisfy({ $0.unicodeScalars.allSatisfy(\.properties.isIdeographic) }) && !isAppWord(word)
        }
        var stations = text.matches(of: #/(\p{Han}{2,8})\s?站/#).map { String($0.output.1) + "站" }.filter { !isAppWord($0) }
        // The order's screen: each station written alone, the train number between them
        // (lines as counted below, by "\n" alone).
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\r")) }
        let numberLine = text[..<number.output.1.startIndex].filter { $0 == "\n" }.count
        var departureLine: Int?
        var stationTimes: [(hour: Int, minute: Int)] = []
        let isTrainPage = chineseTrainWords.contains(where: text.contains)
        // Each station alone on its line, its time on the next ("长沙南" over "09:19"), however
        // far apart recognition gives the screen's columns: the first two, leaving and arriving.
        if stations.count < 2 || stations[0] == stations[1], isTrainPage {
            let trimmed = lines.map { $0.trimmingCharacters(in: .whitespaces) }
            var found: [(name: String, hour: Int, minute: Int)] = []
            for index in trimmed.indices.dropLast() where isStation(trimmed[index]) && !found.contains(where: { $0.name == trimmed[index] }) {
                if let time = trimmed[index + 1].wholeMatch(of: #/([01]?\d|2[0-3])[:：]([0-5]\d)/#),
                   let hour = Int(time.output.1), let minute = Int(time.output.2) {
                    found.append((trimmed[index], hour, minute))
                }
            }
            if found.count >= 2 {
                stations = [found[0].name, found[1].name]
                stationTimes = [(found[0].hour, found[0].minute), (found[1].hour, found[1].minute)]
            }
        }
        if stations.count < 2 || stations[0] == stations[1], isTrainPage {
            let numberColumn = lines[numberLine].split(separator: " ").firstIndex { $0.contains(number.output.1) } ?? 0
            var before: (name: String, line: Int)?
            var after: String?
            for index in max(0, numberLine - 3)...min(lines.count - 1, numberLine + 3) {
                for (column, word) in lines[index].split(separator: " ").enumerated() where isStation(word) {
                    if (index, column) < (numberLine, numberColumn) {
                        before = (String(word), index)
                    } else if after == nil, (index, column) > (numberLine, numberColumn) {
                        after = String(word)
                    }
                }
            }
            if let before, let after, before.name != after {
                stations = [before.name, after]
                departureLine = before.line
            }
        }
        guard stations.count >= 2, stations[0] != stations[1] else { return nil }
        var leg = TripLeg(carrier: nil, number: String(number.output.1), from: stations[0], to: stations[1])
        var when = departure(in: text, keywords: ["开", "发车", "出发"], reference: reference, calendar: calendar, keywordsFollowTime: true)
        // On the order's screen, the times under the stations: leaving, then arriving.
        if let day = when?.date, when?.hasTime == false, departureLine != nil || !stationTimes.isEmpty {
            let times = !stationTimes.isEmpty ? stationTimes.map { ($0.hour, $0.minute) } : lines[(departureLine ?? 0)..<min(lines.count, numberLine + 7)]
                .filter { !isIssueContext($0) }
                .flatMap { $0.matches(of: #/(?:^|[^\d:：])([01]?\d|2[0-3])[:：]([0-5]\d)(?![\d:：])/#) }
                .compactMap { match in Int(match.output.1).flatMap { hour in Int(match.output.2).map { (hour, $0) } } }
            if let leaves = times.first, let date = calendar.date(bySettingHour: leaves.0, minute: leaves.1, second: 0, of: day) {
                when = (date, true)
                if times.count > 1, var arrives = calendar.date(bySettingHour: times[1].0, minute: times[1].1, second: 0, of: day) {
                    if arrives < date { arrives = calendar.date(byAdding: .day, value: 1, to: arrives) ?? arrives }
                    leg.arrival = arrives
                }
            }
        }
        guard when != nil || !needsDate else { return nil }
        leg.departure = when?.date
        leg.departureHasTime = when?.hasTime ?? true
        // Each passenger's seat ("04车 02F号", "04车 02D号").
        var seats: [String] = []
        for seat in text.matches(of: #/(\d{1,2})\s*车\s*(\d{1,3}[A-F]?)\s*号/#) {
            let written = "\(seat.output.1)车\(seat.output.2)号"
            if !seats.contains(written) { seats.append(written) }
        }
        if !seats.isEmpty { leg.seat = seats.joined(separator: ", ") }
        leg.gate = text.firstMatch(of: #/检票口\s*[:：]?\s*([A-Z]?\d{1,3}[A-Z]?)/#).map { String($0.output.1) }
        return TripFields(mode: .train, legs: [leg], bookingCode: booking(in: text), origin: .text)
    }

    // MARK: Japanese railway tickets (Shinkansen and limited expresses)

    static var japaneseTrains: Regex<(Substring, Substring, Substring)> { #/(のぞみ|ひかり|こだま|みずほ|さくら|つばめ|はやぶさ|はやて|やまびこ|なすの|こまち|つばさ|かがやき|はくたか|あさま|つるぎ|とき|たにがわ|かもめ|サンダーバード|しらさぎ|ひだ|しなの|あずさ|かいじ|ひたち|ときわ|踊り子|成田エクスプレス|スカイライナー|はるか)\s*(\d{1,4})\s*号/# }

    /// "のぞみ 23号 東京(14:03発) → 新大阪(16:30着) 11月20日 7号車 12番A席": the train and its
    /// number, the stations it leaves and reaches (by an arrow, or by 発 and 着), the day
    /// and time it leaves, the car and seat.
    static func japaneseTrain(_ text: String, reference: Date, calendar: Calendar, needsDate: Bool) -> TripFields? {
        guard let train = text.firstMatch(of: japaneseTrains) else { return nil }
        var from: String?
        var to: String?
        var leaves: (Int, Int)?
        if let route = text.firstMatch(of: #/([\p{Han}\p{Katakana}ー]{1,10})\s*(?:[（(]\s*(\d{1,2})[:：](\d{2})\s*(?:発)?\s*[)）])?\s*(?:発)?\s*(?:→|⇒|➡|▶|〜|～|->)\s*([\p{Han}\p{Katakana}ー]{1,10})/#) {
            from = String(route.output.1)
            to = String(route.output.4)
            if let hour = route.output.2.flatMap({ Int($0) }), let minute = route.output.3.flatMap({ Int($0) }) { leaves = (hour, minute) }
        } else {
            let departs = text.firstMatch(of: #/([\p{Han}\p{Katakana}ー]{1,10})\s*(?:[（(]?\s*(\d{1,2})[:：](\d{2})\s*[)）]?)?\s*発(?![券行売送車表])/#)
            let arrives = text.firstMatch(of: #/([\p{Han}\p{Katakana}ー]{1,10})\s*(?:[（(]?\s*(\d{1,2})[:：](\d{2})\s*[)）]?)?\s*着/#)
            from = departs.map { String($0.output.1) }
            to = arrives.map { String($0.output.1) }
            if let departs, let hour = departs.output.2.flatMap({ Int($0) }), let minute = departs.output.3.flatMap({ Int($0) }) {
                leaves = (hour, minute)
            }
        }
        guard let from, let to, from != to else { return nil }
        var leg = TripLeg(carrier: nil, number: "\(train.output.1)\(train.output.2)号", from: from, to: to)
        if leaves == nil, let time = text.firstMatch(of: #/(\d{1,2})[:：](\d{2})\s*発/#), let hour = Int(time.output.1), let minute = Int(time.output.2) {
            leaves = (hour, minute)
        }
        let day = firstDay(in: text, reference: reference, calendar: calendar)
        guard day != nil || !needsDate else { return nil }
        if let day {
            if let leaves, (0...23).contains(leaves.0), (0...59).contains(leaves.1),
               let date = calendar.date(bySettingHour: leaves.0, minute: leaves.1, second: 0, of: day) {
                leg.departure = date
            } else {
                leg.departure = day
                leg.departureHasTime = false
            }
        }
        if let seat = text.firstMatch(of: #/(\d{1,2})\s*号車\s*(\d{1,2})\s*番?\s*([A-E])\s*席?/#) {
            leg.seat = "\(seat.output.1)号車 \(seat.output.2)\(seat.output.3)"
        }
        return TripFields(mode: .train, legs: [leg], bookingCode: booking(in: text), origin: .text)
    }

    // MARK: Other railway tickets (Europe's, America's)

    /// Whole words: "tren" isn't "trend", "rail" isn't "trail".
    static var trainWords: Regex<Substring> { #/\b(?:train|rail|railway|bahn|deutsche bahn|sncf|eurostar|amtrak|trenitalia|renfe|ouigo|italo|zug|treno|tren|carriage|wagen|voiture)\b/#.ignoresCase() }

    /// A train ticket that names its train ("ICE 123", "TGV INOUI 6201", "Train 2150"),
    /// its stations ("Paris Gare de Lyon → Lyon Part-Dieu", or "From: … To: …") and its day.
    static func train(_ text: String, reference: Date, calendar: Calendar, needsDate: Bool) -> TripFields? {
        guard text.firstMatch(of: trainWords) != nil,
              let number = text.firstMatch(of: #/\b(ICE|IC|EC|ECE|RJX?|NJ|TGV(?: INOUI)?|OUIGO|Eurostar|AVE|ALVIA|Italo|Amtrak|Acela|Train|Zug|Treno|Tren)\s*(?:No\.?|Nr\.?|#)?\s*(\d{1,5})\b/#)
        else { return nil }
        var from: String?
        var to: String?
        if let route = text.firstMatch(of: #/(\p{Lu}[\p{L}.'’\-]*(?:[ ][\p{L}.'’\-]+){0,4})[ \t]*(?:→|->|➔|►)[ \t]*(\p{Lu}[\p{L}.'’\-]*(?:[ ][\p{L}.'’\-]+){0,4})/#) {
            from = String(route.output.1)
            to = String(route.output.2)
        } else if let fromLabel = text.firstMatch(of: #/(?:From|Von|De|Da|Departure station)[:：]\s*([^\n]{2,40})/#),
                  let toLabel = text.firstMatch(of: #/(?:To|Nach|Arrival station)[:：]\s*([^\n]{2,40})/#) {
            from = String(fromLabel.output.1).trimmingCharacters(in: .whitespaces)
            to = String(toLabel.output.1).trimmingCharacters(in: .whitespaces)
        }
        guard let from, let to, from != to else { return nil }
        var leg = TripLeg(carrier: nil, number: "\(number.output.1) \(number.output.2)", from: from, to: to)
        let when = departure(in: text, keywords: ["departure", "departs", "depart", "dep", "abfahrt", "ab ", "départ", "partenza", "salida"],
                             reference: reference, calendar: calendar)
        guard when != nil || !needsDate else { return nil }
        leg.departure = when?.date
        leg.departureHasTime = when?.hasTime ?? true
        let car = text.firstMatch(of: #/(?:coach|car|carriage|wagen|voiture|carrozza)\s*[:#]?\s*(\d{1,3})\b/#.ignoresCase()).map { String($0.output.1) }
        let seat = text.firstMatch(of: #/(?:seat|platz|place|posto|asiento)\s*[:#]?\s*(\d{1,3}[A-F]?)\b/#.ignoresCase()).map { String($0.output.1) }
        if let seat { leg.seat = car.map { "\($0) · \(seat)" } ?? seat }
        leg.platform = text.firstMatch(of: #/(?:platform|track|gleis|voie|binario|vía)\s*[:#]?\s*(\d{1,2}[A-Z]?)\b/#.ignoresCase()).map { String($0.output.1) }
        return TripFields(mode: .train, legs: [leg], bookingCode: booking(in: text), origin: .text)
    }

    // MARK: Dates

    /// The departure: a full date in the text, at the time next to a departure word
    /// (or the first time after the date that isn't a boarding time).
    static func departure(
        in text: String, keywords: [String], reference: Date, calendar: Calendar, keywordsFollowTime: Bool = false
    ) -> (date: Date, hasTime: Bool)? {
        guard let day = firstDay(in: text, reference: reference, calendar: calendar) else { return nil }
        let times = text.matches(of: #/(?:^|\D)([01]?\d|2[0-3])[:：]([0-5]\d)(?!\d)/#)
        var chosen: (Int, Int)?
        for match in times {
            // A word after the time on its line ("14:05开"), not a label under it ("发车时间").
            let around = keywordsFollowTime
                ? String(text[match.range.upperBound...].prefix(5).prefix { $0 != "\n" }).replacingOccurrences(of: "时间", with: "")
                : String(text[..<match.range.lowerBound].suffix(24)).lowercased()
            if keywords.contains(where: around.contains) {
                chosen = (Int(match.output.1) ?? 0, Int(match.output.2) ?? 0)
                break
            }
        }
        if chosen == nil, !keywordsFollowTime {
            let before = times.first { match in
                let preceding = String(text[..<match.range.lowerBound].suffix(16)).lowercased()
                let start = text[..<match.range.upperBound].lastIndex(of: "\n").map { text.index(after: $0) } ?? text.startIndex
                let end = text[match.range.upperBound...].firstIndex(of: "\n") ?? text.endIndex
                let line = text[start..<end]
                return !preceding.contains("board") && !preceding.contains("登机") && !preceding.contains("check")
                    && !Self.isIssueContext(preceding) && !Self.isPrintoutStamp(line)
            }
            chosen = before.map { (Int($0.output.1) ?? 0, Int($0.output.2) ?? 0) }
        }
        guard let chosen else { return (day, false) }
        let (hour, minute) = chosen
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day).map { ($0, true) } ?? (day, false)
    }

    /// A browser's printout stamp heading each page ("9/29/26, 2:08 PM", which text
    /// recognition reads as "9,29:26.2:08 PM" or "929-26.2:08 PM］"): not the journey's
    /// time. A line of a short date's digits and a 12-hour time, nothing else; not a
    /// departure's line with words or a whole year ("2026-10-20 10:40 AM").
    static func isPrintoutStamp(_ line: Substring) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let time = trimmed.firstMatch(of: #/(\d{1,2})[:：](\d{2})\s*[AaPp]\.?[Mm]\.?/#),
              trimmed[time.range.upperBound...].allSatisfy({ !$0.isLetter && !$0.isNumber })
        else { return false }
        let date = trimmed[..<time.range.lowerBound]
        guard !date.contains(where: \.isLetter) else { return false }
        let groups = date.split(whereSeparator: { !$0.isNumber })
        let digits = groups.reduce(0) { $0 + $1.count }
        return (3...6).contains(digits) && groups.count >= 2 && groups.allSatisfy { $0.count <= 3 }
    }

    /// Words before a date that isn't the journey's: when the ticket was issued, booked,
    /// bought or printed.
    static func isIssueContext(_ before: some StringProtocol) -> Bool {
        let lowered = before.lowercased()
        return ["issue", "booking date", "booked", "order date", "ordered", "purchase", "printed", "created",
                "出票", "订票", "预订日期", "下单", "开票", "購入", "発券", "予約日", "申込"].contains { lowered.contains($0) }
    }

    /// The first date of the journey: "2026-10-20", "2026年10月20日", "17.11.2026" (day
    /// first, as Europe writes it), "07Jun" or "07JUN26" (as itineraries print it),
    /// "11月20日", or one the system reads ("20 Oct 2026", "Oct 20, 2026"); a date labelled
    /// as the issue or booking date is passed over. A day printed without its year is in
    /// the year that puts it soonest after `reference` (a ticket is saved before its trip).
    static func firstDay(in text: String, reference: Date, calendar: Calendar) -> Date? {
        func journey(_ range: Range<String.Index>) -> Bool {
            !isIssueContext(text[..<range.lowerBound].suffix(28))
        }
        for match in text.matches(of: #/(20\d{2})\s*[-/.年]\s*(\d{1,2})\s*[-/.月]\s*(\d{1,2})日?/#) where journey(match.range) {
            if let year = Int(match.output.1), let month = Int(match.output.2), let day = Int(match.output.3),
               (1...12).contains(month), (1...31).contains(day),
               let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) {
                return date
            }
        }
        // Day first, with dots, as Europe writes it: "17.11.2026".
        for match in text.matches(of: #/\b(\d{1,2})\.(\d{1,2})\.(20\d{2})\b/#) where journey(match.range) {
            if let day = Int(match.output.1), let month = Int(match.output.2), let year = Int(match.output.3),
               (1...12).contains(month), (1...31).contains(day),
               let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) {
                return date
            }
        }
        // As itineraries and tickets print it ("07Jun", "07JUN26", "7 Jun 2026") and as
        // Japanese and Chinese tickets do without a year ("11月20日").
        if let mention = dayMentions(in: text).first(where: { journey($0.range) }),
           let date = resolve(mention, issued: nil, reference: reference, calendar: calendar) {
            return date
        }
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return nil }
        for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let date = match.date, let range = Range(match.range, in: text), journey(range),
                  text[range].contains(where: \.isNumber), text[range].contains(where: \.isLetter)
                    || text[range].firstMatch(of: #/\b20\d{2}\b/#) != nil,
                  abs(date.timeIntervalSince(reference)) < 2 * 365 * 86_400
            else { continue }
            return calendar.startOfDay(for: date)
        }
        return nil
    }

    /// A day as an itinerary or a ticket prints it, with its year when it has one.
    struct DayMention {
        var range: Range<String.Index>
        var year: Int?
        var month: Int
        var day: Int
    }

    static let monthNames = ["JAN": 1, "FEB": 2, "MAR": 3, "APR": 4, "MAY": 5, "JUN": 6, "JUL": 7, "AUG": 8, "SEP": 9, "OCT": 10, "NOV": 11, "DEC": 12]

    /// "07Jun", "07JUN26", "7 Jun 2026", "20-Oct-2026", "Sun 18 Oct, 2026", "06 Nov 26",
    /// "Nov 2", "11月20日", in the order they're written. Not a time after it ("07Jun 16:05"
    /// has no year 16).
    static func dayMentions(in text: String) -> [DayMention] {
        var found: [DayMention] = []
        // Whole month names only: "15 Separate bags" names no day.
        let english = #/\b(\d{1,2})[ \-]?(JAN(?:UARY)?|FEB(?:RUARY)?|MAR(?:CH)?|APR(?:IL)?|MAY|JUNE?|JULY?|AUG(?:UST)?|SEP(?:T(?:EMBER)?)?|OCT(?:OBER)?|NOV(?:EMBER)?|DEC(?:EMBER)?)\.?(?:,?[ \-]((?:19|20)\d{2})|[ ]([23]\d)|((?:19|20)?\d{2}))?(?![\p{L}\d:：])/#.ignoresCase()
        // A year after a space is a whole one ("7 June 2026"; "15MAR 1015" is a time), or
        // this decade's or the next's in two digits ("06 Nov 26"); other two digits only
        // joined on ("07JUN25").
        for match in text.matches(of: english) {
            guard let day = Int(match.output.1), (1...31).contains(day),
                  let month = monthNames[String(match.output.2.prefix(3)).uppercased()] else { continue }
            let year = (match.output.3 ?? match.output.4 ?? match.output.5).flatMap { Int($0) }.map { $0 < 100 ? 2000 + $0 : $0 }
            found.append(DayMention(range: match.range, year: year, month: month, day: day))
        }
        // Month first, as American and Trip.com's itineraries write it: "January 31, 2020",
        // "Mon, Nov 2" (its year from the issue date or the reference). Not a day already
        // read the other way round ("06 Nov 26" has no "Nov 26").
        let monthFirst = #/\b(JAN(?:UARY)?|FEB(?:RUARY)?|MAR(?:CH)?|APR(?:IL)?|MAY|JUNE?|JULY?|AUG(?:UST)?|SEP(?:T(?:EMBER)?)?|OCT(?:OBER)?|NOV(?:EMBER)?|DEC(?:EMBER)?)\.?[ ]?(\d{1,2})(?:st|nd|rd|th)?(?:,?[ ](\d{4})\b)?(?![\p{L}\d:：])/#.ignoresCase()
        for match in text.matches(of: monthFirst) where !found.contains(where: { $0.range.overlaps(match.range) }) {
            guard let month = monthNames[String(match.output.1.prefix(3)).uppercased()], let day = Int(match.output.2),
                  (1...31).contains(day) else { continue }
            found.append(DayMention(range: match.range, year: match.output.3.flatMap { Int($0) }, month: month, day: day))
        }
        // In full, year first: "2021-05-01", "2026/11/20", "2026年11月20日".
        for match in text.matches(of: #/\b(20\d{2})\s*[-/.年]\s*(\d{1,2})\s*[-/.月]\s*(\d{1,2})日?/#) {
            guard let year = Int(match.output.1), let month = Int(match.output.2), let day = Int(match.output.3),
                  (1...12).contains(month), (1...31).contains(day) else { continue }
            found.append(DayMention(range: match.range, year: year, month: month, day: day))
        }
        for match in text.matches(of: #/(\d{1,2})\s*月\s*(\d{1,2})\s*日/#) {
            guard let month = Int(match.output.1), let day = Int(match.output.2), (1...12).contains(month), (1...31).contains(day) else { continue }
            // "2026年11月20日" is read with its year above.
            let before = text[..<match.range.lowerBound]
            if before.suffix(6).contains("年") || before.last?.isNumber == true { continue }
            found.append(DayMention(range: match.range, year: nil, month: month, day: day))
        }
        return found.sorted { $0.range.lowerBound < $1.range.lowerBound }
    }

    /// The day a mention names: in its own year; else in the issue date's year (or the
    /// next, if that's before the issue date); else in the year that puts it soonest after
    /// `reference`, allowing a trip that began up to 60 days before.
    static func resolve(_ mention: DayMention, issued: Date?, reference: Date, calendar: Calendar) -> Date? {
        if let year = mention.year {
            return calendar.date(from: DateComponents(year: year, month: mention.month, day: mention.day))
        }
        let anchor = issued ?? calendar.date(byAdding: .day, value: -60, to: reference) ?? reference
        let year = calendar.component(.year, from: anchor)
        guard let candidate = calendar.date(from: DateComponents(year: year, month: mention.month, day: mention.day)) else { return nil }
        if candidate < calendar.startOfDay(for: anchor) {
            return calendar.date(from: DateComponents(year: year + 1, month: mention.month, day: mention.day))
        }
        return candidate
    }

    static func booking(in text: String) -> String? {
        // "PNR: JL - ABC123": the airline's code, then the booking's.
        let pattern = #/(?:PNR|booking (?:ref(?:erence)?|code)|confirmation(?: (?:code|number))?|record locator|订座记录|确认号|订单号|予約番号|予約コード)[:：#\s]*(?:[A-Z0-9]{2}[ ]*-[ ]*)?([A-Z0-9]{5,12})\b/#
        // The code in capitals and digits: not the next word ("Booking confirmation Thank").
        func isCode(_ code: String) -> Bool { code == code.uppercased() && code.contains(where: \.isLetter) || code.allSatisfy(\.isNumber) }
        if let code = text.matches(of: pattern.ignoresCase()).lazy.map({ String($0.output.1) }).first(where: isCode) { return code }
        // A label on its own, its code a few lines on (a page's columns read row by row:
        // "Confirmation #" … "ABC123").
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        let label = #/(?:PNR|booking (?:ref(?:erence)?|code)|confirmation(?: (?:code|number))?|record locator|订座记录|确认号|予約番号)[ ]*[:：#]?/#.ignoresCase()
        for (index, line) in lines.enumerated() where line.wholeMatch(of: label) != nil {
            if let code = lines[(index + 1)..<min(lines.count, index + 4)].first(where: { $0.wholeMatch(of: #/[A-Z0-9]{5,8}/#) != nil && isCode($0) }) {
                return code
            }
        }
        return nil
    }
}
