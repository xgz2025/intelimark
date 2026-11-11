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

/// Airlines' e-tickets and confirmations saved as PDFs that are pictures (dummy samples:
/// passenger details removed), as text recognition reads them: row by row across a page's
/// columns, a row's taller column after its shorter one.
struct AirlineTicketTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }()
    /// November 10, 2026.
    let reference = Date(timeIntervalSince1970: 1_794_268_800)

    /// Each leg as "JL9604 AMD-DEL 2026-10-20 14:35 → 2026-10-20 16:20".
    func legs(_ text: String) -> [String] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let trip = TravelText.parse(text, reference: reference, calendar: calendar)
        // Read in Chinese or Japanese, its punctuation comes out full-width: the same trip.
        #expect(TravelText.parse(Self.fullWidth(text), reference: reference, calendar: calendar) == trip)
        return trip?.legs.map { leg in
            let number = (leg.number ?? "?").replacingOccurrences(of: " ", with: "")
            let departure = leg.departure.map(formatter.string(from:)) ?? "?"
            let arrival = leg.arrival.map(formatter.string(from:)) ?? "?"
            return "\(number) \(leg.fromCode ?? leg.from ?? "?")-\(leg.toCode ?? leg.to ?? "?") \(departure) → \(arrival)"
        } ?? []
    }

    /// The text as Chinese text recognition gives it: "（SYD）", "14：35", "Mon，Nov 2".
    static func fullWidth(_ text: String) -> String {
        String(text.map { character in
            switch character {
            case "(": "（"
            case ")": "）"
            case ",": "，"
            case ":": "："
            case "/": "／"
            default: character
            }
        })
    }

    static let japanAirlines = """
        E TICKET
        PNR: JL - XXXXXX
        Passenger Name
        Passenger Type
        DOB
        Passport
        Passport Expiry
        Passport Issuing
        FFN
        Ms Sample Passenger
        Adult
        Flight Details
        Departure
        Arrival
        Departure Flight
        Japan Airlines JL 9604
        AMD
        DEL
        Economy, Class N
        (Sardar Vallabhbhai Patel International
        (Indira Gandhi Airport, Delhi)
        Aircraft 321
        Terminal: 3
        Airport, Ahmedabad)
        Operating Carrier: Indigo
        Tue, 20-Oct-2026 16:20
        Terminal: 1
        Airline PNR :
        Tue, 20-Oct-2026 14:35
        ---------- Layover : 2h 45m, Indira Gandhi Airport ----------
        Japan Airlines JL 30
        DEL
        HND
        Economy, Class N
        (Indira Gandhi Airport, Delhi)
        (Haneda, Tokyo)
        Aircraft 789
        Terminal: 3
        Terminal: 3
        Operating Carrier: NotSet
        Tue, 20-Oct-2026 19:05
        Wed, 21-Oct-2026 06:20
        Airline PNR :
        ---------- Layover : 2h 0m, Haneda ----------
        Japan Airlines JL 91
        HND
        GMP
        Economy, Class N
        (Haneda, Tokyo)
        (Gimpo International, Seoul)
        Aircraft 788
        Terminal: 3
        Terminal: I
        Operating Carrier: NotSet
        Wed, 21-Oct-2026 08:20
        Wed, 21-Oct-2026 10:40
        Airline PNR :
        Return Flight
        Japan Airlines JL 90
        GMP
        HND
        Economy, Class N
        (Gimpo International, Seoul)
        (Haneda, Tokyo)
        Aircraft 73H
        Terminal: I
        Terminal: 3
        Operating Carrier: NotSet
        Tue, 27-Oct-2026 08:15
        Tue, 27-Oct-2026 10:20
        Airline PNR :
        ---------- Layover : 1h 25m, Haneda ----------
        Japan Airlines JL 39
        HND
        DEL
        Economy, Class N
        (Haneda, Tokyo)
        (Indira Gandhi Airport, Delhi)
        Aircraft 789
        Terminal: 3
        Terminal: 3
        Operating Carrier: NotSet
        Tue, 27-Oct-2026 11:45
        Tue, 27-Oct-2026 18:05
        Airline PNR :
        ---------- Layover : 3h 50m, Indira Gandhi Airport ----------
        Japan Airlines JL 8455
        DEL
        AMD
        Economy, Class N
        (Indira Gandhi Airport, Delhi)
        (Sardar Vallabhbhai Patel International
        Aircraft 321
        Airport, Ahmedabad)
        Terminal: 2
        Operating Carrier: Indigo
        Terminal: 1
        Tue, 27-Oct-2026 21:55
        Airline PNR :
        Tue, 27-Oct-2026 23:40
        Ancillary Details
        Barcode
        Departure Flight
        Ms Sample Passenger
        Baggage
        Seat
        Meal
        Special Service
        AMD - DEL
        Cabin: 1 Pieces
        JL 9604
        Check-In: 2 Pieces
        Excess: --
        Sample for illustration - passenger details removed. dummyticketprice.com
        """

    @Test func japanAirlinesETicket() throws {
        #expect(legs(Self.japanAirlines) == [
            "JL9604 AMD-DEL 2026-10-20 14:35 → 2026-10-20 16:20",
            "JL30 DEL-HND 2026-10-20 19:05 → 2026-10-21 06:20",
            "JL91 HND-GMP 2026-10-21 08:20 → 2026-10-21 10:40",
            "JL90 GMP-HND 2026-10-27 08:15 → 2026-10-27 10:20",
            "JL39 HND-DEL 2026-10-27 11:45 → 2026-10-27 18:05",
            "JL8455 DEL-AMD 2026-10-27 21:55 → 2026-10-27 23:40",
        ])
        let trip = try #require(TravelText.parse(Self.japanAirlines, reference: reference, calendar: calendar))
        #expect(trip.bookingCode == "XXXXXX")
        #expect(trip.legs.first?.from == "Ahmedabad")
        #expect(trip.legs.first?.number == "JL 9604")
    }

    /// The same page read column by column: each airport's terminal under it.
    @Test func anETicketReadByColumns() throws {
        let text = """
            E TICKET
            PNR: SQ - XXXXXX
            Departure Flight
            Singapore Airlines SQ 525
            Economy, Class W
            Aircraft 7M8
            Operating Carrier: SingaporeAirline
            Airline PNR :
            MAA
            (Chennai International Airport, Chennai)
            Terminal: 2
            Fri, 23-Oct-2026 10:30
            SIN
            (Changi, Singapore)
            Terminal: 0
            Fri, 23-Oct-2026 17:40
            Ancillary Details
            MAA - SIN
            SQ 525
            """
        #expect(legs(text) == ["SQ525 MAA-SIN 2026-10-23 10:30 → 2026-10-23 17:40"])
        let leg = try #require(TravelText.parse(text, reference: reference, calendar: calendar)?.legs.first)
        #expect(leg.terminal == "2")
        #expect(leg.from == "Chennai")
    }

    @Test func singaporeAndUnitedETickets() {
        let singapore = """
            E TICKET
            PNR: SQ - XXXXXX
            Passenger Name
            Passenger Type
            DOB
            Passport
            Ms Sample Passenger
            Adult
            Miss Sample Passenger
            Infant
            Flight Details
            Departure
            Arrival
            Departure Flight
            Singapore Airlines SQ 525
            MAA
            SIN
            Economy, Class W
            (Chennai International Airport, Chennai)
            (Changi, Singapore)
            Aircraft 7M8
            Terminal: 2
            Terminal: 0
            Operating Carrier: SingaporeAirline
            Fri, 23-Oct-2026 10:30
            Fri, 23-Oct-2026 17:40
            Airline PNR :
            Ancillary Details
            Barcode
            MAA - SIN
            SQ 525
            Important: This is an Electronic Ticket. Passsengers must carry a valid photo ID for check-in at the airport.
            """
        #expect(legs(singapore) == ["SQ525 MAA-SIN 2026-10-23 10:30 → 2026-10-23 17:40"])
        let united = """
            E TICKET
            PNR: UA - XXXXXX
            Passenger Name
            Mr Sample Passenger
            Adult
            Flight Details
            Departure
            Arrival
            Departure Flight
            United Airlines UA 1916
            IAH
            AMP
            PTY
            Economy, Class Q
            (Houston Intercontinental, Houston)
            (Tocumen Int'l, Panama City)
            Aircraft 739
            Terminal: E
            Terminal: 2
            Operating Carrier: NotSet
            Wed, 30-Sep-2026 10:03
            Wed, 30-Sep-2026 14:14
            Ancillary Details
            IAH - PTY
            UA 1916
            """
        #expect(legs(united) == ["UA1916 IAH-PTY 2026-09-30 10:03 → 2026-09-30 14:14"])
    }

    @Test func emiratesItinerary() throws {
        let text = """
            Add Emirates to your safe senders list
            Emirates
            Booking reference
            Your itinerary
            XXXXXX
            Hello ,
            Travel agency
            booking reference
            Thanks for your booking – please find the details of your itinerary
            XXXXXX
            below.
            Multiple destinations
            DEL DXB
            You need a ticket in order to travel – if your booking is not fully
            DXB NRT
            paid for, please complete your payment online through Manage
            NRT DXB
            a booking, or contact your local Emirates office or your
            DXB DEL
            booking agent to issue your tickets.
            Manage booking
            We look forward to welcoming you on board.
            The Emirates team
            Your itinerary
            Outbound | Delhi to Dubai | Duration: 3 hr 50 min
            Depart
            Arrive
            Aircraft
            Flight
            Stops
            DEL
            DXB
            Boeing 777-
            EK517
            Non-stop
            Delhi
            Dubai
            300ER
            Class / Fare
            Duration
            Status
            16:15
            18:35
            03 hr 50 min
            Economy
            Confirmed
            Friday
            Friday
            06 Nov 26
            06 Nov 26
            *Operated by Emirates
            Onward | Dubai to Tokyo Narita | Duration: 9 hr 25 min
            Depart
            Arrive
            Aircraft
            Flight
            Stops
            DXB
            NRT
            Boeing 777-
            EK320
            Non-stop
            Dubai
            Tokyo Narita
            300ER
            Class / Fare
            Duration
            Status
            22:45
            13:10
            09 hr 25 min
            Economy
            Confirmed
            Friday
            Saturday
            06 Nov 26
            07 Nov 26
            *Operated by Emirates
            Onward | Tokyo Narita to Dubai | Duration: 12 hr 10 min
            Depart
            Arrive
            Aircraft
            Flight
            Stops
            NRT
            DXB
            EK319
            Airbus A380-800
            Non-stop
            Tokyo Narita
            Dubai
            Class / Fare
            Duration
            Status
            22:20
            05:30
            12 hr 10 min
            Economy
            Confirmed
            Friday
            Saturday
            27 Nov 26
            28 Nov 26
            *Operated by Emirates
            Inbound | Dubai to Delhi | Duration: 3 hr 15 min

            Depart
            Arrive
            Aircraft
            Flight
            Steps
            DXB
            DEL
            Boeing 777-
            EK514
            Non-stop
            Dubai
            Delhi
            300ER
            Duration
            Class / Fare
            Status
            15:10
            19:55
            03 hr 15 min
            Economy
            Confirmed
            Saturday
            Saturday
            28 Nov 26
            28 Nov 26
            *Operated by Emirates
            All times are local
            """
        #expect(legs(text) == [
            "EK517 DEL-DXB 2026-11-06 16:15 → 2026-11-06 18:35",
            "EK320 DXB-NRT 2026-11-06 22:45 → 2026-11-07 13:10",
            "EK319 NRT-DXB 2026-11-27 22:20 → 2026-11-28 05:30",
            "EK514 DXB-DEL 2026-11-28 15:10 → 2026-11-28 19:55",
        ])
        #expect(TravelText.parse(text, reference: reference, calendar: calendar)?.bookingCode == "XXXXXX")
    }

    /// Delta's: a summary of the whole journey, then each leg; 12-hour times; days without
    /// a year; a drawing of the route ("SYD LAX ATL") among the times.
    @Test func deltaConfirmation() throws {
        let text = """
            Atlanta, GA
            Confirmation #
            Mon, November 2
            One Way, 1 Passenger
            XXXXXX
            SYD › LAX › ATL Mon, Nov 2
            DL0040 Airbus A350-900 | DL0515 Airbus A321neo
            Duration 19h 45m
            On Time
            On Time
            Layover*
            10:40am
            2:25pm
            1h 35m
            On Time
            SYD
            LAX
            ATL
            MON, NOV 2
            MON, NOV 2
            Sydney, Australia (SYD)
            Atlanta, GA (ATL)
            Terminal 1
            Domestic Term-South
            (Gate TBD)
            (Gate TBD)
            This flight will change planes
            1 of 2
            DL0040
            Airbus A350-900
            Depart Mon, Nov 2
            Arrive Mon, Nov 2
            10:40 AM
            SYD
            On Time
            5:35 AM
            LAX
            Sydney, Australia (SYD)
            Los Angeles, CA (LAX)
            Terminal 1 (Gate TBD)
            Terminal B (Gate TBD)
            Mr Sample Passenger
            Basic Info, Contact & Travel Documents
            No Loyalty Added
            Delta Main Basic (E)
            Accessible Services (Optional)

            Layover | 1h 35m
            You change planes in Los Angeles, CA (LAX)
            2 of 2
            DL0515
            Airbus A321neo
            Depart Mon, Nov 2
            Arrive Mon, Nov 2
            7:10 AM
            2:25 PM
            LAX
            ATL
            Los Angeles, CA (LAX)
            Atlanta, GA (ATL)
            Terminal 3 (Gate TBD)
            Domestic Term-South (Gate TBD)
            Complete Delta Air Lines Baggage Information
            """
        #expect(legs(text) == [
            "DL0040 SYD-LAX 2026-11-02 10:40 → 2026-11-02 05:35",
            "DL0515 LAX-ATL 2026-11-02 07:10 → 2026-11-02 14:25",
        ])
        let trip = try #require(TravelText.parse(text, reference: reference, calendar: calendar))
        #expect(trip.bookingCode == "XXXXXX")
        // A row's two terminals, in order; the second leg's row prints only one.
        #expect(trip.legs.first?.terminal == "1")
        #expect(trip.legs.last?.terminal == nil)
    }

    /// British Airways': airports by name only, each with its terminal.
    @Test func britishAirwaysBooking() throws {
        let text = """
            BRITISH AIRWAYS
            XXXXXX
            London to New Delhi
            This is not a boarding pass. You
            Depart at 10:20, Sun 27 Sep 2026
            still need a boarding pass
            before you fly.
            Heathrow (London) Terminal 5
            BA0143, World Traveller ( S ), Confirmed, Boeing 777 jet
            8H 45M
            OPERATED BY BRITISH AIRWAYS
            Arrive at 23:35, Sun 27 Sep 2026
            Indira Gandhi Intl (New Delhi) Terminal 3
            Your flight choices
            Sample Passenger
            We are unable to display
            Drinks and meals included
            """
        #expect(legs(text) == ["BA0143 LHR-DEL 2026-09-27 10:20 → 2026-09-27 23:35"])
        let leg = try #require(TravelText.parse(text, reference: reference, calendar: calendar)?.legs.first)
        #expect(leg.terminal == "5")
        #expect(leg.from == "London")
        #expect(leg.to == "Delhi")
    }

    /// KLM's: the leg's summary (days, times, bare codes), then its detail without days;
    /// the arrival after midnight.
    @Test func klmFlightDetails() throws {
        let text = """
            Flight details
            KLM
            View your flight details and itinerary.
            Thursday, 28 January 2027
            Amsterdam to Mumbai Bombay
            KLM
            Thu, 28 Jan
            Fri, 29 Jan
            11:15
            00:30
            AMS
            BOM
            Scheduled
            11:15
            Amsterdam, Amsterdam Schiphol Airport (AMS)
            Scheduled
            Operated by KLM, KL877
            Boeing 787-10
            Duration: 8h45 , Economy Class
            00:30+1
            Mumbai Bombay, Chhatrapati Shivaji (BOM)
            Get ready for your trip
            Prepare all of your documents for a hassle-free trip. When applicable, enter any missing details and request assistance
            if needed.
            Sample Passenger
            Sample Passenger
            Manage my booking
            Booking code : XXXXXX
            """
        #expect(legs(text) == ["KL877 AMS-BOM 2027-01-28 11:15 → 2027-01-29 00:30"])
        #expect(TravelText.parse(text, reference: reference, calendar: calendar)?.bookingCode == "XXXXXX")
    }

    @Test func airFranceFlightDetails() throws {
        let text = """
            Flight details
            AIRFRANCE
            View your flight details and itinerary.
            Thursday, 12 November 2026
            Mumbai Bombay to Prague
            AIRFRANCE
            Thu, 12 Nov
            Thu, 12 Nov
            Thu, 12 Nov
            05:10
            15:20
            17:05
            BOM
            CDG
            PRG
            Scheduled
            Scheduled
            05:10
            Mumbai Bombay, Chhatrapati Shivaji (BOM)
            Scheduled
            Terminal 2
            Operated by Air France, AF207
            Boeing 777-200
            Duration: 10h10 , Economy Class
            10:50
            Paris, Paris-Charles de Gaulle airport (CDG)
            Terminal 2E
            Transfer time: 4h30
            15:20
            Paris, Paris-Charles de Gaulle airport (CDG)
            Scheduled
            Terminal 2F
            Operated by Air France, AF1082
            Airbus A220-300
            Duration: 1h45 , Economy Class
            17:05
            Prague, Václav Havel Airport (PRG)
            Terminal 2
            Get ready for your trip
            Sample Passenger
            Manage my booking
            Booking reference : XXXXXX
            Book an activity in Prague
            Save 15% or more
            """
        #expect(legs(text) == [
            "AF207 BOM-CDG 2026-11-12 05:10 → 2026-11-12 10:50",
            "AF1082 CDG-PRG 2026-11-12 15:20 → 2026-11-12 17:05",
        ])
        let trip = try #require(TravelText.parse(text, reference: reference, calendar: calendar))
        #expect(trip.legs.map(\.terminal) == ["2", "2F"])
    }

    /// Air Canada's: each airport its city and code, a row's two times under them, the
    /// arrival's day not written ("10:00 (+1 day)"); a printout's header time; the last
    /// row's arrival printed a little higher than its departure.
    @Test func airCanadaBookingConfirmation() throws {
        let text = """
            9/29/26, 2:08 PM
            Manage booking | Air Canada
            AIR CANADA
            Booking confirmation
            XXXXXX
            Thank you for choosing Air Canada. Below are your flight details and itinerary information for your trip.
            IMPORTANT: This is your official itinerary/receipt. You must bring it with you to the airport check-in. Please print or retain this page for your
            financial records (for taxation, expense claim or credit card reconciliation purposes).
            Flights
            Departure • Sun 18 Oct, 2026
            Economy Basic
            Chicago ORD
            Montréal YUL
            15:40
            19:00
            O'Hare International
            Montréal-Trudeau International
            Airport,Terminal 2
            Airport
            AC 8484 • Operated by Air Canada Express - Jazz
            Aircraft type:Mitsubishi CRJ900
            Duration: 2h 20m
            Cabin: Economy Class (T)
            Meal:Air Canada Bistro
            Montréal YUL
            London LHR
            22:10
            10:00 (+1 day)
            Montréal-Trudeau International
            London-Heathrow Airport,Terminal
            Airport
            2
            AC 864 • Operated by Air Canada
            Aircraft type:Airbus A330-300
            wifi
            Duration: 6h 50m
            Cabin: Economy Class (T)
            Meal:Meal, Breakfast
            This flight travels overnight.
            Return • Wed 25 Nov, 2026
            London LHR
            Zurich ZRH
            09:00
            11:55
            London-Heathrow Airport,Terminal
            Zurich Airport
            2
            LX 317 • Operated by Swiss International Air Lines
            Aircraft type:Airbus A321neo
            Duration: 1h 55m
            Cabin: Economy Class (T)
            Meal:Food for purchase on board
            Chicago ORD
            Zurich ZRH
            16:15
            13:05
            Zurich Airport
            O'Hare International
            Airport,Terminal 5
            LX 8 • Operated by Swiss International Air Lines
            Sample for illustration - passenger details removed. dummyticketprice.com

            9/29/26, 2:08 PM
            Manage booking | Air Canada
            Aircraft type:Airbus A340-300
            Duration: 10h 10m
            Cabin: Economy Class (T)
            Meal:Meal, Snack
            Passengers
            Sample Passenger
            Mrs Sample Passenger
            Ticket number:
            Seats
            ORD→YUL
            YUL→LHR
            LHR→ZRH
            ZRH→ORD
            Purchase summary
            Chicago ORD → London LHR
            1st Bag
            IN ₹8,626.00
            """
        #expect(legs(text) == [
            "AC8484 ORD-YUL 2026-10-18 15:40 → 2026-10-18 19:00",
            "AC864 YUL-LHR 2026-10-18 22:10 → 2026-10-19 10:00",
            "LX317 LHR-ZRH 2026-11-25 09:00 → 2026-11-25 11:55",
            "LX8 ZRH-ORD 2026-11-25 13:05 → 2026-11-25 16:15",
        ])
    }

    /// The same pages read column by column, each block whole before the next.
    @Test func pagesReadByColumns() {
        let emirates = """
            Booking reference
            XXXXXX
            DEL → DXB
            DXB → NRT
            Your itinerary
            Outbound | Delhi to Dubai | Duration: 3 hr 50 min
            Depart
            DEL
            Delhi
            16:15
            Friday
            06 Nov 26
            Arrive
            DXB
            Dubai
            18:35
            Friday
            06 Nov 26
            Flight
            EK517
            Onward | Dubai to Tokyo Narita | Duration: 9 hr 25 min
            Depart
            DXB
            Dubai
            22:45
            Friday
            06 Nov 26
            Arrive
            NRT
            Tokyo Narita
            13:10
            Saturday
            07 Nov 26
            Flight
            EK320
            """
        #expect(legs(emirates) == [
            "EK517 DEL-DXB 2026-11-06 16:15 → 2026-11-06 18:35",
            "EK320 DXB-NRT 2026-11-06 22:45 → 2026-11-07 13:10",
        ])
        let airCanada = """
            Departure • Sun 18 Oct, 2026
            Chicago ORD
            15:40
            O'Hare International
            Airport,Terminal 2
            Montréal YUL
            19:00
            Montréal-Trudeau International
            Airport
            AC 8484 • Operated by Air Canada Express - Jazz
            Montréal YUL
            22:10
            Montréal-Trudeau International
            Airport
            London LHR
            10:00 (+1 day)
            London-Heathrow Airport,Terminal 2
            AC 864 • Operated by Air Canada
            """
        #expect(legs(airCanada) == [
            "AC8484 ORD-YUL 2026-10-18 15:40 → 2026-10-18 19:00",
            "AC864 YUL-LHR 2026-10-18 22:10 → 2026-10-19 10:00",
        ])
        let delta = """
            Confirmation #
            XXXXXX
            SYD › LAX › ATL Mon, Nov 2
            DL0040 Airbus A350-900 | DL0515 Airbus A321neo
            On Time
            10:40am
            MON, NOV 2
            Sydney, Australia (SYD)
            Terminal 1
            SYD
            LAX
            ATL
            On Time
            2:25pm
            MON, NOV 2
            Atlanta, GA (ATL)
            1 of 2
            DL0040
            Depart Mon, Nov 2
            10:40 AM
            Sydney, Australia (SYD)
            Terminal 1 (Gate TBD)
            SYD
            LAX
            Arrive Mon, Nov 2
            5:35 AM
            Los Angeles, CA (LAX)
            Terminal B (Gate TBD)
            2 of 2
            DL0515
            Depart Mon, Nov 2
            7:10 AM
            Los Angeles, CA (LAX)
            Terminal 3 (Gate TBD)
            LAX
            ATL
            Arrive Mon, Nov 2
            2:25 PM
            Atlanta, GA (ATL)
            Domestic Term-South (Gate TBD)
            """
        #expect(legs(delta) == [
            "DL0040 SYD-LAX 2026-11-02 10:40 → 2026-11-02 05:35",
            "DL0515 LAX-ATL 2026-11-02 07:10 → 2026-11-02 14:25",
        ])
    }

    /// A page that only mentions airports and times isn't a ticket.
    @Test func airportsAndTimesAloneAreNoTrip() {
        #expect(legs("Arrivals\nLHR 10:20 Landed\nCDG 11:05 Delayed\nWeather in London 14:00") == [])
        #expect(legs("Meeting notes\nCall with the SYD team at 10:40\nLAX office 15:00\nAgenda: Q3") == [])
    }

    /// An IATA itinerary's table read in Chinese: "HGH／SYX" is still both airports.
    @Test func anItineraryReadWithFullWidthPunctuation() throws {
        let text = """
            ITINERARY
            AIRLINE PNR：PD9F14
            DATE OF ISSUE：2021-04-10
            ORIGIN／DES
            FLIGHT
            CLASS
            DEPART
            DATE
            DEPART
            TIME
            ARRIVE
            TIME
            DEPARTURE
            TERMINAL
            ARRIVAL
            TERMINAL
            HGH／SYX
            GJ8839
            ECONOMY
            2021-05-01
            13：15
            17：45
            T3
            T1
            FARE：CNY 2505.00
            """
        #expect(legs(text) == ["GJ8839 HGH-SYX 2021-05-01 13:15 → 2021-05-01 17:45"])
        let trip = try #require(TravelText.parse(text, reference: reference, calendar: calendar))
        #expect(trip.legs.first?.to == "Sanya")
        #expect(trip.bookingCode == "PD9F14")
        #expect(TravelText.halfWidth("～ （SYD）　１２") == "～ (SYD) 12")
    }

    /// A page's lines put in rows as laid out, whatever order recognition gave them; a
    /// watermark across the page after them.
    @Test func aPagesLinesInRows() {
        func box(_ x: CGFloat, _ top: CGFloat, height: CGFloat = 0.007, width: CGFloat = 0.1) -> CGRect {
            // Vision's coordinates: the origin at the bottom left.
            CGRect(x: x, y: 1 - top - height, width: width, height: height)
        }
        // As the Japan Airlines page lays them out (its rows at 401, 429, 454, 479 and 505
        // of 2042 pixels), given in another order.
        let lines: [(box: CGRect, text: String)] = [
            (box(0.68, 454 / 2042), "Terminal: 3"),
            (box(0.30, 401 / 2042), "AMD"),
            (box(0.20, 0.30, height: 0.5, width: 0.6), "SAMPLE"),
            (box(0.30, 505 / 2042), "Tue, 20-Oct-2026 14:35"),
            (box(0.10, 400 / 2042), "Japan Airlines JL 9604"),
            (box(0.68, 429 / 2042), "(Indira Gandhi Airport, Delhi)"),
            (box(0.68, 402 / 2042), "DEL"),
            (box(0.30, 429 / 2042), "(Sardar Vallabhbhai Patel International"),
            (box(0.68, 479 / 2042), "Tue, 20-Oct-2026 16:20"),
            (box(0.30, 454 / 2042), "Airport, Ahmedabad)"),
            (box(0.30, 479 / 2042), "Terminal: 1"),
        ]
        #expect(PageRows.ordered(lines) == [
            "Japan Airlines JL 9604", "AMD", "DEL",
            "(Sardar Vallabhbhai Patel International", "(Indira Gandhi Airport, Delhi)",
            "Airport, Ahmedabad)", "Terminal: 3",
            "Terminal: 1", "Tue, 20-Oct-2026 16:20",
            "Tue, 20-Oct-2026 14:35",
            "SAMPLE",
        ])
    }

    /// 1.pdf as a Mac's text recognition read it: each row of the table one line, the
    /// header's slash lost ("ORIGINDES"), a few words misread.
    @Test func anItineraryAsTextRecognitionReadIt() throws {
        let text = """
            ATI
            ITINERARY
            AIRLINE PNA. FD3P14
            IE PNG: PD9F14
            NAME: SAMPLE/JAMIE
            ETKT NBR: 8910000000000
            ID NUMBER: 526000000
            CONJ NBR:
            ISSUING AIRLINE: ZheJiang Loong Airlines
            DATE OF ISSUE: 2021-04-10
            ISSUING AGENT:
            IATA CODE: 08318995
            ORIGINDES FLIGHT CLASS OERTET DEPART ARALE DEENTURE FERRNAL
            HGH/SYX GJ8839 ECONOMY 2021-05-01 13:15 17:45
            FARE: CNY 2505.00
            TAX. ONY 50.00
            TOTAL: CNY 2555.00
            NOTICE:
            PLEASE ARRIVE AT RHE AIRPORT BEFORE THE CHECK-IN TIME SPECIFIED BE THE AIRLINE.
            """
        #expect(legs(text) == ["GJ8839 HGH-SYX 2021-05-01 13:15 → 2021-05-01 17:45"])
        let leg = try #require(TravelText.parse(text, reference: reference, calendar: calendar)?.legs.first)
        #expect(leg.from == "Hangzhou")
        #expect(leg.to == "Sanya")
        // Without the table: a flight and its route written "HGH/SYX".
        let single = try #require(TravelText.parse("Flight GJ8839 HGH/SYX\n2021-05-01 13:15", reference: reference, calendar: calendar)?.legs.first)
        #expect(single.fromCode == "HGH")
        #expect(single.toCode == "SYX")
    }

    /// Delta's page as a Mac read it with a wrongly guessed language: most of it missing,
    /// a piece of the watermark ("AMP"). What's there is read, nothing made up.
    @Test func aPoorlyReadPageGivesWhatItHas() {
        let text = """
            Atlanta, GA
            xxxXxx
            Mon, November 2 One Way, I Fassenger
            → SYD • LAX • ATL Mon, Nov2
            On me
            On Time
            †-onlmm
            MON, NOVZ
            LAX
            On Im
            SYD
            AMP

            • Layover | 1h35m
            Yeu change planes in Les Angeles, CA (LAX)
            2 or 2 DL0515 Airbus A32ines
            Depart Mon, Nov 2
            Arrive Mon. Nov
            7:10 AM
            On Timąłą
            2:25 PM
            ATL
            Domestic Term Shan (Gate 172)
            SAMPLE
            """
        for leg in legs(text) { #expect(!leg.contains("AMP") && !leg.contains("LAX-SYD")) }
        // Air Canada's, its times mostly unread: its printout's stamp ("9/29/26, 2:08 PM",
        // read as "9,29:26.2:08 PM") is no departure.
        let airCanada = """
            9,29:26.2:08 PM
            Monse beking I Air Consis
            + AIR CANADA
            Booking confirmation
            Flights
            Departure • Sun 18 Oct. 2026.
            Chicago ORD
            Montréal YUL
            Montréal YUL
            London LHR
            AC 864 • Operated by Air Canada 40
            • This flight travels overnight
            Return • Wed 25 Nov, 2026
            London LHK
            Zurich ZRH
            Zurich ZRH
            Zurich Airport
            LX B • Operated by Swiss Intemational Air Lines a
            929-26.2:08 PM］
            Manage bookie | Air Canade
            Incrat: type: Airbus A340-5
            Passengers
            ORD →YUI
            TOLLAR
            LHR →ZRE
            Checked baggage
            Chicago ORD → London LHR
            """
        for leg in TravelText.parse(airCanada, reference: reference, calendar: calendar)?.legs ?? [] {
            #expect(leg.departure.map { calendar.component(.hour, from: $0) } != 14)
        }
        #expect(TravelText.isPrintoutStamp("9,29:26.2:08 PM"))
        #expect(TravelText.isPrintoutStamp("9/29/26, 2:08 PM"))
        #expect(!TravelText.isPrintoutStamp("20.10.2026 14:35"))
        #expect(TravelText.isPrintoutStamp("929-26.2:08 PM］"))
        #expect(!TravelText.isPrintoutStamp("2026-10-20 10:40 AM"))
        #expect(!TravelText.isPrintoutStamp("10:40 AM"))
        #expect(!TravelText.isPrintoutStamp("Depart 9/29 2:08 PM"))
    }

    /// Text recognition giving a table's row as one line: a flight with its two airports,
    /// two airports with their cities, two times.
    @Test func rowsReadAsOneLine() {
        let japanAirlines = """
            E TICKET
            PNR: JL - XXXXXX
            Flight Details Departure Arrival
            Japan Airlines JL 9604 AMD DEL
            Economy, Class N (Sardar Vallabhbhai Patel International (Indira Gandhi Airport, Delhi)
            Aircraft 321 Airport, Ahmedabad) Terminal: 3
            Operating Carrier: Indigo Terminal: 1 Tue, 20-Oct-2026 16:20
            Airline PNR : Tue, 20-Oct-2026 14:35
            ---------- Layover : 2h 45m, Indira Gandhi Airport ----------
            Japan Airlines JL 30 DEL HND
            Economy, Class N (Indira Gandhi Airport, Delhi) (Haneda, Tokyo)
            Aircraft 789 Terminal: 3 Terminal: 3
            Operating Carrier: NotSet Tue, 20-Oct-2026 19:05 Wed, 21-Oct-2026 06:20
            Ancillary Details
            AMD - DEL JL 9604
            """
        #expect(legs(japanAirlines) == [
            "JL9604 AMD-DEL 2026-10-20 14:35 → 2026-10-20 16:20",
            "JL30 DEL-HND 2026-10-20 19:05 → 2026-10-21 06:20",
        ])
        let airCanada = """
            Departure • Sun 18 Oct, 2026
            Economy Basic
            Chicago ORD Montréal YUL
            15:40 19:00
            O'Hare International Montréal-Trudeau International
            Airport,Terminal 2 Airport
            AC 8484 • Operated by Air Canada Express - Jazz
            Montréal YUL London LHR
            22:10 10:00 (+1 day)
            AC 864 • Operated by Air Canada
            """
        #expect(legs(airCanada) == [
            "AC8484 ORD-YUL 2026-10-18 15:40 → 2026-10-18 19:00",
            "AC864 YUL-LHR 2026-10-18 22:10 → 2026-10-19 10:00",
        ])
    }

    /// Real e-tickets are mostly PDFs with their own text: each still reads as before.
    @Test func ticketsWithTheirOwnText() throws {
        let united = """
            eTicket Itinerary and Receipt
            Confirmation: K9X2PL
            Flight 1 of 2 UA857
            Tue, Oct 20, 2026
            Departing At: 11:20 AM
            San Francisco, CA, US (SFO)
            Arriving At: 4:35 PM Wed, Oct 21, 2026
            Shanghai, CN (PVG)
            Flight 2 of 2 UA858
            Mon, Oct 26, 2026
            Departing At: 12:30 PM
            Shanghai, CN (PVG)
            Arriving At: 8:35 AM
            San Francisco, CA, US (SFO)
            Baggage: 2 checked bags included
            """
        #expect(legs(united) == [
            "UA857 SFO-PVG 2026-10-20 11:20 → 2026-10-21 16:35",
            "UA858 PVG-SFO 2026-10-26 12:30 → 2026-10-26 08:35",
        ])
        #expect(TravelText.parse(united, reference: reference, calendar: calendar)?.bookingCode == "K9X2PL")
        // A Chinese airline's: its route with an arrow, one leg.
        let chinese = """
            航班 MU5101
            上海虹桥 SHA → 北京首都 PEK
            日期 2026-11-20 起飞 08:00 到达 10:15
            座位 32A 登机口 C12
            """
        let leg = try #require(TravelText.parse(chinese, reference: reference, calendar: calendar)?.legs.first)
        #expect(leg.number == "MU 5101" || leg.number == "MU5101")
        #expect(leg.fromCode == "SHA")
        #expect(leg.toCode == "PEK")
        #expect(leg.seat == "32A")
        // A boarding pass: its boarding time isn't the departure.
        let pass = """
            BOARDING PASS
            MU 523
            PVG Shanghai
            NRT Tokyo
            2026-12-20
            Boarding 13:20
            Departure 14:05
            Seat 32A Gate D12
            """
        let boarding = try #require(TravelText.parse(pass, reference: reference, calendar: calendar)?.legs.first)
        #expect(boarding.fromCode == "PVG")
        #expect(boarding.toCode == "NRT")
        #expect(boarding.seat == "32A")
        #expect(boarding.gate == "D12")
        #expect(boarding.departure == calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 14, minute: 5)))
    }

    // MARK: As a Mac read the samples (PDFs of pictures), recognition's misreadings kept

    static let deltaAsRead = """
        Atlanta, GA
        Confirmation #
        XXXXXX
        Mon, November 2 One Way, 1 Passenger
        → SYD • LAX • ATL Mon, Novz
        DL0040 Airbus A350-900 | DL0515 Airbus A321neo
        Duration 19h 45m
        On Time
        On Time
        LayoverẠi
        1h 35m
        10:40am
        2:25pm
        → - On Time-
        SYD
        LAX
        ATL
        MON, NOV 2
        MON, NOV 2
        Sydney, Australia (SYD)
        Atlanta, GA (ATL)
        Terminal 1
        Domestic Term-South
        (Gate TBD)
        (Gate TBD)
        • This flight will change planes
        1 of 2
        DL0040 Airbus A350-900
        Depart Mon, Nov 2
        Arrive Mon, Nov 2
        10:40 AM
        →
        - On Time -
        5:35 AM
        SYD
        LAX
        Sydney, Australia (SYD)
        Los Angeles, CA (LAX)
        Terminal 1 (Gate TBD)
        Terminal B (Gate TBD)
        Mr Sample Passenger
        Basic Info, Contact & Travel Documents
        No Loyalty Added
        Delta Main Basic (E)
        Accessible Services (Optional) •
        Sample for illustration - passenger details removed. dummyticketprice.com

        Layover | 1h 35m
        You change planes in Los Angeles, CA (LAX)
        2of2
        DL0515 Airbus A321neo
        Depart Mon, Nov 2
        Arrive Mon, Nov 2
        7:10 AM
        → On Time -
        2:25 PM
        LAX
        ATL
        Los Angeles, CA (LAX)
        Atlanta, GA (ATL)
        Terminal 3 (Gate TBD)
        Domestic Term-South (Gate TBD)
        Complete Delta Air Lines Baggage Information
        Baggage fees will be assessed at the time you check in
        Final baggage fees will be assessed and charged at time of check-in. Baggage fees may change based on the class of service or
        frequent flyer status.
        All prices are (USD) unless otherwise noted.If your travel qualifies for Trip Insurance, you can add it within Trip Details after
        booking or prior to purchasing a ticket.
        View Change & Cancellation Policies
        Sample for illustration - passenger details removed. dummyticketprice.com
        SAMPL
        """

    static let emiratesAsRead = """
        Add Emirates to your safe senders list
        Emirates
        Booking reference
        xxxxxx
        Your itinerary
        Travel agency
        Hello
        booking reference
        xxxxxx
        Thanks for your booking - please find the details of your itinerary
        Multiple destinations
        below.
        DEL + DXB
        You need a ticket in order to travel - if your booking is not fully
        DXB ( NRT
        paid for, please complete your payment online through Manage
        NRT + DXB
        a booking, or contact your local Emirates office or your
        booking agent to issue your tickets.
        DXB () DEL
        Please read our terms and conditions, conditions of
        Manage booking
        carriage and conditions of contract. If you have any
        questions, check our FAQS or please get in touch with
        us again.
        We look forward to welcoming you on board.
        Kind regards,
        The Emirates team
        The carriage of certain hazardous materials like aerosols, fireworks and inflammable liquids aboard the
        aircraft is forbidden. Personal motorised vehicles such as hoverboards, mini-Segways and smart or
        self-balancing wheels, are also forbidden on our flights as they contain large lithium batteries. For
        safety reasons, we can't accept these as part of checked-in baggage or as hand luggage. If you do not
        understand this restriction, further information may be obtained from your airline.
        The United Arab Emirates (UAE) has a very strict, zero-tolerance, anti-drugs policy. All airports within
        the UAE conduct thorough searches using highly sensitive equipment. Possession of any amounts of
        illegal drugs by travellers entering or transiting the UAE will be subject to punishment.
        Your itinerary
        > Outbound | Delhi to Dubai | Duration: 3 hr 50 min
        Depart
        Arrive
        DEL
        DXB
        Non-stop
        Dubai
        16:15
        18:35
        + Duratior
        Class / Fare
        Status
        3 hr 50 mir
        Economy
        Confirmed
        6 Nov 20
        *Operated by Emirates
        • Onward | Dubai to Tokyo Narita | Duration: 9 hr 25 min
        Depart
        Arrive
        DXB
        NRT
        * Non stop
        K32
        Dubai
        Tokyo Narita
        22:45
        13:10
        Duration
        • Class / Fare
        Statu
        09 hr 25 min
        Economy
        * Confirmed
        06 Nov 26
        07 Nov 20
        *Operated by Emirates
        > Onward | Tokyo Narita to Dubai | Duration: 12 hr 10 min
        Depart
        Arrive
        NRT
        DXB
        Aircrat
        Arous A380-800 + Son-sto
        Tokyo Narita
        Dubai
        22:20
        05:30
        C
        Duration
        • Class / Fare
        Of Statumed
        Friday
        baturda
        12 hr 10 min
        economy
        27 Nov 26
        28 Nov 26
        *Operated by Emirates
        C Inbound | Dubai to Delhi | Duration: 3 hr 15 min
        Sample for illustration - passenger details removed. dummyticketprice.com

        Depart
        DXB
        DEL
        • Fligh
        1+ Sons
        Dubai
        Delhi
        Non-stop
        15:10
        19:55
        Class / Fare
        Status
        3 hr 15 min
        Economy
        Confirmed
        28 Nov 26
        28 Nov 26
        ẠỊOperated by Emirates
        All times are local
        Passengers
        Mr Sample Passenger
        Add your membership number or join now to enjoy free Onboard Wi-Fi
        with Emirates Skywards
        Contact information for this booking
        Email
        Booking.com
        Dowered by B Z
        * CarTrawler
        CONF
        Emirates Skywards
        Emirates | Skywards
        Book a hotel and earn
        Book Home Check-in for safer
        Hire a car and earn Skywards
        Skywards Miles
        and smoother travel
        Miles
        Please do not reply to this email. Download and install Adobe PDF Reader to view the attachments
        This email has been sent to you by Emirates, a corporation established by Emiri Decree no. 2 of 1985 in Dubai.
        UAE. Corporate Headquarters: Emirates Group Headquarters, Airport Road, PO Box 686, Dubai, UAE
        © 2026 Emirates. All rights reserved.
        Follow Emirates
        Update your Emirates Skywards profile | Contact us | Privacy policy
        Sample for illustration - passenger details removed. dummyticketprice.com
        SAM
        """

    @Test func deltaAsAMacReadIt() throws {
        #expect(legs(Self.deltaAsRead) == [
            "DL0040 SYD-LAX 2026-11-02 10:40 → 2026-11-02 05:35",
            "DL0515 LAX-ATL 2026-11-02 07:10 → 2026-11-02 14:25",
        ])
    }

    /// Its years misread ("6 Nov 20" for "06 Nov 26"), most flight numbers unread.
    @Test func emiratesAsAMacReadIt() throws {
        #expect(legs(Self.emiratesAsRead).map { $0.split(separator: " ").dropFirst().joined(separator: " ") } == [
            "DEL-DXB 2026-11-06 16:15 → 2026-11-06 18:35",
            "DXB-NRT 2026-11-06 22:45 → 2026-11-07 13:10",
            "NRT-DXB 2026-11-27 22:20 → 2026-11-28 05:30",
            "DXB-DEL 2026-11-28 15:10 → 2026-11-28 19:55",
        ])
    }

    /// A 12306 order's screen in the app: its stations written without "站", beside the
    /// train number with the app's links ("经停站", "变更到站"); the times under them; a
    /// seat for each of two passengers; the phone's own clock at the top.
    @Test func a12306OrderScreenshot() throws {
        let rows = """
            20:22
            订单详情
            订单号:E100000001
            下单时间:2021-06-19
            长沙南
            G1348
            经停站
            上海虹桥
            09:19
            历时4小时23分
            13:42
            发车时间：2021年07月03日 周六
            检票口A20
            变更到站
            改签
            退票
            罗某某 (中国居民身份证)
            成人票
            ¥478
            二等座 04车 02F号
            详情 >
            已支付
            退改说明
            订餐
            购乘意险
            罗某某 (中国居民身份证)
            成人票
            ¥478
            二等座 04车 02D号
            详情 >
            已支付
            退改说明
            收起
            预订酒店 上海
            07-03 入住 1晚 07-04 离店
            领红包预订 >
            更多服务
            """
        // Read in rows, or with a row's words on one line.
        let merged = """
            20:22
            订单详情
            订单号:E100000001 下单时间:2021-06-19
            长沙南 G1348 经停站 上海虹桥
            09:19 历时4小时23分 13:42
            发车时间：2021年07月03日 周六 检票口A20
            变更到站 改签 退票
            二等座 04车 02F号
            二等座 04车 02D号
            """
        // As a Mac read it: the screen's columns one after another, the destination and its
        // time near the end; "周六" after the date.
        let columns = """
            20:221
            订单详情
            订单号：E100000001
            长沙南
            09:19
            G1348
            经停站
            历时4小时23分
            发车时间：2021年07月03日 周六
            变更到站
            罗…（中国居民身份证）
            二等座 04车 02F号
            已支付
            退改说明
            改签
            成人票
            罗某某（中国居民身份证）
            二等座 04车 02D号
            已支付
            退改说明
            成人票
            收起A
            预订酒店上海、
            07-03
            入住
            ：1晚
            订餐・特产
            去预定＞
            07-04离店
            更多服务
            约车服务
            去预定＞
            •••
            下单时间：2021-06-19
            上海虹桥
            13:42
            检票口A20
            退票
            · 478
            详情＞
            订䬸
            购乘意险
            领红包预订＞
            旅游服务
            去查看＞
            """
        for text in [rows, merged, columns] {
            let trip = try #require(TravelText.parse(text, reference: reference, calendar: calendar))
            #expect(trip.mode == .train)
            #expect(trip.bookingCode == "E100000001")
            let leg = try #require(trip.legs.first)
            #expect(leg.number == "G1348")
            #expect(leg.from == "长沙南")
            #expect(leg.to == "上海虹桥")
            #expect(leg.departure == calendar.date(from: DateComponents(year: 2021, month: 7, day: 3, hour: 9, minute: 19)))
            #expect(leg.arrival == calendar.date(from: DateComponents(year: 2021, month: 7, day: 3, hour: 13, minute: 42)))
            #expect(leg.seat == "04车02F号, 04车02D号")
            #expect(leg.gate == "A20")
        }
    }

    /// "￥" is yen in Japanese (Amazon's and Yodobashi's "￥1,980"), yuan in Chinese.
    @Test func yenOrYuanByTheWords() {
        #expect(ReceiptParser.currencyCode(in: "Amazon.co.jp 価格：￥1,980 税込") == "JPY")
        #expect(ReceiptParser.currencyCode(in: "ヨドバシ ￥1,980（税込）ポイント") == "JPY")
        #expect(ReceiptParser.currencyCode(in: "合计 ￥19.80 实付") == "CNY")
        #expect(ReceiptParser.currencyCode(in: "价格 ￥19.80 の 小林") == "CNY")
        #expect(PriceText.currency("￥", in: "価格：￥1,980 税込 送料無料") == "JPY")
        #expect(PriceText.currency("￥", in: "到手价 ￥19.80 包邮") == "CNY")
        #expect(PagePictureReader.currency("CNY", words: "カートに入れる ￥1,980 今すぐ買う") == "JPY")
        #expect(PagePictureReader.currency("CNY", words: "加入购物车 ￥19.80 立即购买") == "CNY")
        #expect(PagePictureReader.currency("CNY", words: "人民币 ￥19.80 カートに入れる") == "CNY")
    }

    @Test func newDayForms() {
        let days = TravelText.dayMentions(in: "Tue, 20-Oct-2026 · Sun 18 Oct, 2026 · Friday 06 Nov 26 · Mon, Nov 2 · 12 Nov 05:10")
        #expect(days.map { "\($0.year ?? 0)-\($0.month)-\($0.day)" } == ["2026-10-20", "2026-10-18", "2026-11-6", "0-11-2", "0-11-12"])
        #expect(TravelText.clocks(in: "10:40am · 2:25 PM · 12:05 a.m. · 00:30+1").map { "\($0.hour):\($0.minute)" } == ["10:40", "14:25", "0:5", "0:30"])
        #expect(TravelText.clocks(in: "9/29/26, 2:08 PM").isEmpty)
        #expect(TravelText.codedPorts(in: "Operated by KLM").isEmpty)
        #expect(TravelText.codedPorts(in: "You change planes in Los Angeles, CA (LAX)").isEmpty)
        #expect(TravelText.flightNumbers(in: "Airbus A350-900 | DL0515 Airbus A321neo · Aircraft 7M8").map(\.number) == ["DL0515"])
    }
}
