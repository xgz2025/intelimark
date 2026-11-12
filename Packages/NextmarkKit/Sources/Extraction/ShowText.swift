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

/// A ticket for a show, concert, game or film read from text: an e-ticket's PDF, a
/// screenshot of one. In English, Chinese and Japanese. Says nothing unless the text
/// clearly is one: a ticket's word, a full day, and what a ticket names (when the show
/// starts or the doors open, the venue, the seat), so it works without Apple
/// Intelligence. Flights and trains are TravelText's, read first.
public enum ShowText {
    static var ticketWords: Regex<Substring> {
        // Not a receipt's or a support desk's "Ticket #45".
        #/\b(?:e-?tickets?|tickets?|admission|admit one|mobile entry)\b(?!\s*(?:#|no\b|no\.|number|id\b))|门票|电子票|入场券|演出票|观演|チケット|入場券|電子チケット|公演/#.ignoresCase()
    }
    static let startWords = ["show starts", "show time", "showtime", "start time", "starts", "begins", "performance", "event time",
                             "kick-off", "kickoff", "开演", "演出时间", "开始时间", "開演", "開始"]
    static let doorsWords = ["doors", "gates open", "door open", "开场", "入场时间", "検票", "開場"]

    /// Longer than a ticket: a paper or a report that mentions tickets isn't one.
    static let maxLength = 6000

    public static func parse(_ text: String, reference: Date = Date(), calendar: Calendar = .current) -> TicketFields? {
        guard text.count <= maxLength, text.firstMatch(of: ticketWords) != nil,
              let day = TravelText.firstDay(in: text, reference: reference, calendar: calendar)
        else { return nil }
        let start = time(near: startWords, in: text)
        let doors = time(near: doorsWords, in: text)
        let venue = labelled(#/(?:venue|location|place|场馆|演出场馆|演出地点|地点|会場|会场)\s*[:：]\s*([^\n]{2,60})/#.ignoresCase(), in: text)
        let name = labelled(#/(?:event|show|演出名称|演出项目|项目名称|公演名|イベント名|タイトル)\s*[:：]\s*([^\n]{2,80})/#.ignoresCase(), in: text)
        let seat = seat(in: text)
        // A ticket names more than a day: when it starts or opens, where, or which seat.
        guard start != nil || doors != nil || venue != nil || seat != nil else { return nil }
        // Without a start, the first time on it that isn't the doors' (or the doors' own).
        let startTime = start ?? firstTime(in: text, besides: doors) ?? doors
        func at(_ time: (Int, Int)?) -> Date? {
            time.flatMap { calendar.date(bySettingHour: $0.0, minute: $0.1, second: 0, of: day) }
        }
        return TicketFields(
            name: name,
            startDate: at(startTime) ?? day,
            startHasTime: startTime != nil,
            doorsAt: at(doors),
            venue: venue,
            seat: seat,
            bookingCode: TravelText.booking(in: text)
                ?? labelled(#/(?:order|confirmation|订单号|订单编号|受付番号|予約番号)\s*(?:no\.?|number|#)?\s*[:：#]?\s*([A-Z0-9-]{5,20})\b/#.ignoresCase(), in: text),
            origin: .text
        )
    }

    /// The time next to one of `words`: after it ("Doors 19:00", "開演 13:00"), else
    /// before it ("19:30 开演"). The word just before a time is its own.
    static func time(near words: [String], in text: String) -> (Int, Int)? {
        let times = text.matches(of: #/(?:^|\D)([01]?\d|2[0-3])[:：]([0-5]\d)(?!\d)/#)
        for match in times {
            let before = text[..<match.range.lowerBound].suffix(14).lowercased()
            // The nearest word before the time: "開場 12:15 開演 13:00" opens at 12:15.
            if let word = words.compactMap({ word in before.range(of: word).map { (word, $0.upperBound) } }).max(by: { $0.1 < $1.1 }),
               before[word.1...].allSatisfy({ !$0.isLetter || $0 == ":" }) {
                return (Int(match.output.1) ?? 0, Int(match.output.2) ?? 0)
            }
        }
        for match in times {
            let after = text[match.range.upperBound...].prefix(6).lowercased().trimmingCharacters(in: .whitespaces)
            if words.contains(where: { after.hasPrefix($0) }) {
                return (Int(match.output.1) ?? 0, Int(match.output.2) ?? 0)
            }
        }
        return nil
    }

    static func firstTime(in text: String, besides other: (Int, Int)?) -> (Int, Int)? {
        for match in text.matches(of: #/(?:^|\D)([01]?\d|2[0-3])[:：]([0-5]\d)(?!\d)/#) {
            let time = (Int(match.output.1) ?? 0, Int(match.output.2) ?? 0)
            let before = text[..<match.range.lowerBound].suffix(28)
            if let other, other == time { continue }
            if TravelText.isIssueContext(before) { continue }
            return time
        }
        return nil
    }

    static func labelled(_ pattern: Regex<(Substring, Substring)>, in text: String) -> String? {
        text.firstMatch(of: pattern).map { String($0.output.1).trimmingCharacters(in: .whitespacesAndNewlines) }
            .flatMap { $0.isEmpty ? nil : $0 }
    }

    /// "Section 112 · Row F · Seat 7", "5排12座", "1階 A列 12番".
    static func seat(in text: String) -> String? {
        if let chinese = text.firstMatch(of: #/(\d{1,3})\s*排\s*(\d{1,3})\s*[号座]/#) {
            return "\(chinese.output.1)排\(chinese.output.2)座"
        }
        if let japanese = text.firstMatch(of: #/([A-Z]|\d{1,3})\s*列\s*(\d{1,3})\s*番/#) {
            return "\(japanese.output.1)列\(japanese.output.2)番"
        }
        let parts = [
            text.firstMatch(of: #/\b(?:section|sec\.?|block)\s*[:#]?\s*([A-Z0-9]{1,5})\b/#.ignoresCase()).map { "Section \($0.output.1)" },
            text.firstMatch(of: #/\brow\s*[:#]?\s*([A-Z0-9]{1,4})\b/#.ignoresCase()).map { "Row \($0.output.1)" },
            text.firstMatch(of: #/\bseat\s*[:#]?\s*([A-Z0-9]{1,4})\b/#.ignoresCase()).map { "Seat \($0.output.1)" },
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
