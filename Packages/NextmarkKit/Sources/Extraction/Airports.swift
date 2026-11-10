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

/// The world's busier airports: each one's city, and the words its name is printed with,
/// so a ticket that gives only a code ("HGH/SYX") or only a name ("Pudong International
/// Airport T1") reads as a city and its code ("Hangzhou (HGH)", "Shanghai (PVG)").
/// A code or a name not here keeps what the ticket printed.
enum Airports {
    struct Airport {
        let code: String
        let city: String
        /// Words of its name, lowercased, that no other airport's has ("pudong", "indira gandhi").
        let names: [String]
    }

    static func city(forCode code: String) -> String? {
        byCode[code.uppercased()]?.city
    }

    /// The airport a printed name is, by its own words ("Pudong International Airport"),
    /// else by its city's name at its start ("Changchun Longjia International Airport").
    static func airport(named name: String) -> Airport? {
        let lowered = name.lowercased()
        if let found = all.first(where: { airport in airport.names.contains { lowered.contains($0) } }) { return found }
        let cities = Dictionary(all.map { ($0.city.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        let words = lowered.split(whereSeparator: { !$0.isLetter }).map(String.init)
        for count in stride(from: min(3, words.count), through: 1, by: -1) {
            if let found = cities[words.prefix(count).joined(separator: " ")] { return found }
        }
        return nil
    }

    static let byCode: [String: Airport] = Dictionary(all.map { ($0.code, $0) }, uniquingKeysWith: { first, _ in first })

    static let all: [Airport] = [
        // China mainland, Hong Kong, Macau, Taiwan
        .init(code: "PEK", city: "Beijing", names: ["beijing capital"]),
        .init(code: "PKX", city: "Beijing", names: ["daxing"]),
        .init(code: "PVG", city: "Shanghai", names: ["pudong"]),
        .init(code: "SHA", city: "Shanghai", names: ["hongqiao"]),
        .init(code: "CAN", city: "Guangzhou", names: ["baiyun"]),
        .init(code: "SZX", city: "Shenzhen", names: ["bao'an", "baoan"]),
        .init(code: "CTU", city: "Chengdu", names: ["shuangliu"]),
        .init(code: "TFU", city: "Chengdu", names: ["tianfu"]),
        .init(code: "CKG", city: "Chongqing", names: ["jiangbei"]),
        .init(code: "KMG", city: "Kunming", names: ["changshui"]),
        .init(code: "XIY", city: "Xi'an", names: ["xianyang"]),
        .init(code: "HGH", city: "Hangzhou", names: ["xiaoshan"]),
        .init(code: "NKG", city: "Nanjing", names: ["lukou"]),
        .init(code: "WUH", city: "Wuhan", names: ["tianhe"]),
        .init(code: "CSX", city: "Changsha", names: ["huanghua"]),
        .init(code: "XMN", city: "Xiamen", names: ["gaoqi"]),
        .init(code: "FOC", city: "Fuzhou", names: ["changle"]),
        .init(code: "TAO", city: "Qingdao", names: ["jiaodong", "liuting"]),
        .init(code: "TSN", city: "Tianjin", names: ["binhai"]),
        .init(code: "SHE", city: "Shenyang", names: ["taoxian"]),
        .init(code: "DLC", city: "Dalian", names: ["zhoushuizi"]),
        .init(code: "HRB", city: "Harbin", names: ["taiping"]),
        .init(code: "CGQ", city: "Changchun", names: ["longjia"]),
        .init(code: "CGO", city: "Zhengzhou", names: ["xinzheng"]),
        .init(code: "TNA", city: "Jinan", names: ["yaoqiang"]),
        .init(code: "HFE", city: "Hefei", names: ["xinqiao"]),
        .init(code: "NNG", city: "Nanning", names: ["wuxu"]),
        .init(code: "KWE", city: "Guiyang", names: ["longdongbao"]),
        .init(code: "KWL", city: "Guilin", names: ["liangjiang"]),
        .init(code: "HAK", city: "Haikou", names: ["meilan"]),
        .init(code: "SYX", city: "Sanya", names: ["phoenix international"]),
        .init(code: "URC", city: "Ürümqi", names: ["diwopu", "tianshan"]),
        .init(code: "LHW", city: "Lanzhou", names: ["zhongchuan"]),
        .init(code: "TYN", city: "Taiyuan", names: ["wusu"]),
        .init(code: "NGB", city: "Ningbo", names: ["lishe"]),
        .init(code: "WNZ", city: "Wenzhou", names: ["longwan"]),
        .init(code: "HKG", city: "Hong Kong", names: ["chek lap kok", "hong kong international"]),
        .init(code: "MFM", city: "Macau", names: ["macau international"]),
        .init(code: "TPE", city: "Taipei", names: ["taoyuan"]),
        .init(code: "TSA", city: "Taipei", names: ["songshan"]),
        .init(code: "KHH", city: "Kaohsiung", names: ["kaohsiung international"]),
        // Japan, Korea
        .init(code: "HND", city: "Tokyo", names: ["haneda"]),
        .init(code: "NRT", city: "Tokyo", names: ["narita"]),
        .init(code: "KIX", city: "Osaka", names: ["kansai"]),
        .init(code: "ITM", city: "Osaka", names: ["itami"]),
        .init(code: "NGO", city: "Nagoya", names: ["chubu", "centrair"]),
        .init(code: "CTS", city: "Sapporo", names: ["new chitose", "chitose"]),
        .init(code: "FUK", city: "Fukuoka", names: ["fukuoka airport"]),
        .init(code: "OKA", city: "Okinawa", names: ["naha"]),
        .init(code: "KOJ", city: "Kagoshima", names: ["kagoshima airport"]),
        .init(code: "SDJ", city: "Sendai", names: ["sendai airport"]),
        .init(code: "HIJ", city: "Hiroshima", names: ["hiroshima airport"]),
        .init(code: "ICN", city: "Seoul", names: ["incheon"]),
        .init(code: "GMP", city: "Seoul", names: ["gimpo"]),
        .init(code: "PUS", city: "Busan", names: ["gimhae"]),
        .init(code: "CJU", city: "Jeju", names: ["jeju international"]),
        // Southeast and South Asia
        .init(code: "SIN", city: "Singapore", names: ["changi"]),
        .init(code: "BKK", city: "Bangkok", names: ["suvarnabhumi"]),
        .init(code: "DMK", city: "Bangkok", names: ["don mueang"]),
        .init(code: "HKT", city: "Phuket", names: ["phuket international"]),
        .init(code: "CNX", city: "Chiang Mai", names: ["chiang mai international"]),
        .init(code: "KUL", city: "Kuala Lumpur", names: ["kuala lumpur international", "klia"]),
        .init(code: "CGK", city: "Jakarta", names: ["soekarno", "hatta"]),
        .init(code: "DPS", city: "Bali", names: ["ngurah rai"]),
        .init(code: "MNL", city: "Manila", names: ["ninoy aquino"]),
        .init(code: "CEB", city: "Cebu", names: ["mactan"]),
        .init(code: "SGN", city: "Ho Chi Minh City", names: ["tan son nhat"]),
        .init(code: "HAN", city: "Hanoi", names: ["noi bai"]),
        .init(code: "DAD", city: "Da Nang", names: ["da nang international"]),
        .init(code: "PNH", city: "Phnom Penh", names: ["techo", "phnom penh international"]),
        .init(code: "RGN", city: "Yangon", names: ["yangon international"]),
        .init(code: "DEL", city: "Delhi", names: ["indira gandhi"]),
        .init(code: "BOM", city: "Mumbai", names: ["chhatrapati shivaji"]),
        .init(code: "BLR", city: "Bengaluru", names: ["kempegowda"]),
        .init(code: "MAA", city: "Chennai", names: ["chennai international"]),
        .init(code: "CCU", city: "Kolkata", names: ["netaji subhas", "subhas chandra bose"]),
        .init(code: "HYD", city: "Hyderabad", names: ["rajiv gandhi"]),
        .init(code: "COK", city: "Kochi", names: ["cochin international"]),
        .init(code: "GOI", city: "Goa", names: ["dabolim", "mopa"]),
        .init(code: "AMD", city: "Ahmedabad", names: ["sardar vallabhbhai patel"]),
        .init(code: "CMB", city: "Colombo", names: ["bandaranaike"]),
        .init(code: "KTM", city: "Kathmandu", names: ["tribhuvan"]),
        .init(code: "DAC", city: "Dhaka", names: ["hazrat shahjalal"]),
        .init(code: "MLE", city: "Malé", names: ["velana"]),
        // Middle East, Africa
        .init(code: "DXB", city: "Dubai", names: ["dubai international"]),
        .init(code: "DWC", city: "Dubai", names: ["al maktoum"]),
        .init(code: "AUH", city: "Abu Dhabi", names: ["zayed international", "abu dhabi international"]),
        .init(code: "DOH", city: "Doha", names: ["hamad international"]),
        .init(code: "RUH", city: "Riyadh", names: ["king khalid"]),
        .init(code: "JED", city: "Jeddah", names: ["king abdulaziz"]),
        .init(code: "BAH", city: "Bahrain", names: ["bahrain international"]),
        .init(code: "MCT", city: "Muscat", names: ["muscat international"]),
        .init(code: "KWI", city: "Kuwait City", names: ["kuwait international"]),
        .init(code: "TLV", city: "Tel Aviv", names: ["ben gurion"]),
        .init(code: "AMM", city: "Amman", names: ["queen alia"]),
        .init(code: "IST", city: "Istanbul", names: ["istanbul airport"]),
        .init(code: "SAW", city: "Istanbul", names: ["sabiha"]),
        .init(code: "CAI", city: "Cairo", names: ["cairo international"]),
        .init(code: "ADD", city: "Addis Ababa", names: ["bole international"]),
        .init(code: "NBO", city: "Nairobi", names: ["jomo kenyatta"]),
        .init(code: "JNB", city: "Johannesburg", names: ["o. r. tambo", "or tambo", "o.r. tambo"]),
        .init(code: "CPT", city: "Cape Town", names: ["cape town international"]),
        .init(code: "CMN", city: "Casablanca", names: ["mohammed v"]),
        .init(code: "LOS", city: "Lagos", names: ["murtala muhammed"]),
        // Europe
        .init(code: "LHR", city: "London", names: ["heathrow"]),
        .init(code: "LGW", city: "London", names: ["gatwick"]),
        .init(code: "STN", city: "London", names: ["stansted"]),
        .init(code: "LTN", city: "London", names: ["luton"]),
        .init(code: "LCY", city: "London", names: ["london city"]),
        .init(code: "MAN", city: "Manchester", names: ["manchester airport"]),
        .init(code: "EDI", city: "Edinburgh", names: ["edinburgh airport"]),
        .init(code: "DUB", city: "Dublin", names: ["dublin airport"]),
        .init(code: "CDG", city: "Paris", names: ["charles de gaulle", "roissy"]),
        .init(code: "ORY", city: "Paris", names: ["orly"]),
        .init(code: "NCE", city: "Nice", names: ["côte d'azur", "cote d'azur"]),
        .init(code: "LYS", city: "Lyon", names: ["saint-exupéry", "saint exupery"]),
        .init(code: "AMS", city: "Amsterdam", names: ["schiphol"]),
        .init(code: "BRU", city: "Brussels", names: ["brussels airport", "zaventem"]),
        .init(code: "FRA", city: "Frankfurt", names: ["frankfurt am main", "frankfurt airport"]),
        .init(code: "MUC", city: "Munich", names: ["franz josef strauss", "munich airport", "flughafen münchen"]),
        .init(code: "BER", city: "Berlin", names: ["brandenburg"]),
        .init(code: "HAM", city: "Hamburg", names: ["hamburg airport"]),
        .init(code: "DUS", city: "Düsseldorf", names: ["düsseldorf airport", "dusseldorf airport"]),
        .init(code: "ZRH", city: "Zurich", names: ["zurich airport", "zürich airport"]),
        .init(code: "GVA", city: "Geneva", names: ["geneva airport", "cointrin"]),
        .init(code: "VIE", city: "Vienna", names: ["vienna international", "schwechat"]),
        .init(code: "PRG", city: "Prague", names: ["václav havel", "vaclav havel"]),
        .init(code: "BUD", city: "Budapest", names: ["ferenc liszt"]),
        .init(code: "WAW", city: "Warsaw", names: ["chopin"]),
        .init(code: "CPH", city: "Copenhagen", names: ["kastrup", "copenhagen airport"]),
        .init(code: "ARN", city: "Stockholm", names: ["arlanda"]),
        .init(code: "OSL", city: "Oslo", names: ["gardermoen"]),
        .init(code: "HEL", city: "Helsinki", names: ["helsinki-vantaa", "helsinki vantaa"]),
        .init(code: "KEF", city: "Reykjavík", names: ["keflavík", "keflavik"]),
        .init(code: "MAD", city: "Madrid", names: ["barajas"]),
        .init(code: "BCN", city: "Barcelona", names: ["el prat"]),
        .init(code: "AGP", city: "Málaga", names: ["costa del sol"]),
        .init(code: "PMI", city: "Palma de Mallorca", names: ["palma de mallorca airport"]),
        .init(code: "LIS", city: "Lisbon", names: ["humberto delgado"]),
        .init(code: "OPO", city: "Porto", names: ["francisco sá carneiro", "francisco sa carneiro"]),
        .init(code: "FCO", city: "Rome", names: ["fiumicino", "leonardo da vinci"]),
        .init(code: "MXP", city: "Milan", names: ["malpensa"]),
        .init(code: "LIN", city: "Milan", names: ["linate"]),
        .init(code: "VCE", city: "Venice", names: ["marco polo"]),
        .init(code: "NAP", city: "Naples", names: ["capodichino"]),
        .init(code: "ATH", city: "Athens", names: ["eleftherios venizelos"]),
        // Americas
        .init(code: "JFK", city: "New York", names: ["john f. kennedy", "john f kennedy", "jfk international"]),
        .init(code: "EWR", city: "Newark", names: ["newark liberty"]),
        .init(code: "LGA", city: "New York", names: ["laguardia", "la guardia"]),
        .init(code: "BOS", city: "Boston", names: ["logan"]),
        .init(code: "IAD", city: "Washington", names: ["dulles"]),
        .init(code: "DCA", city: "Washington", names: ["reagan national"]),
        .init(code: "PHL", city: "Philadelphia", names: ["philadelphia international"]),
        .init(code: "ATL", city: "Atlanta", names: ["hartsfield"]),
        .init(code: "MIA", city: "Miami", names: ["miami international"]),
        .init(code: "MCO", city: "Orlando", names: ["orlando international"]),
        .init(code: "ORD", city: "Chicago", names: ["o'hare", "ohare"]),
        .init(code: "MDW", city: "Chicago", names: ["midway"]),
        .init(code: "DFW", city: "Dallas", names: ["dallas/fort worth", "dallas fort worth"]),
        .init(code: "IAH", city: "Houston", names: ["george bush intercontinental"]),
        .init(code: "DEN", city: "Denver", names: ["denver international"]),
        .init(code: "PHX", city: "Phoenix", names: ["sky harbor"]),
        .init(code: "LAS", city: "Las Vegas", names: ["harry reid", "mccarran"]),
        .init(code: "LAX", city: "Los Angeles", names: ["los angeles international"]),
        .init(code: "SFO", city: "San Francisco", names: ["san francisco international"]),
        .init(code: "SJC", city: "San Jose", names: ["mineta"]),
        .init(code: "SAN", city: "San Diego", names: ["san diego international"]),
        .init(code: "SEA", city: "Seattle", names: ["seattle-tacoma", "sea-tac"]),
        .init(code: "PDX", city: "Portland", names: ["portland international"]),
        .init(code: "MSP", city: "Minneapolis", names: ["minneapolis-saint paul", "minneapolis–saint paul"]),
        .init(code: "DTW", city: "Detroit", names: ["detroit metropolitan"]),
        .init(code: "HNL", city: "Honolulu", names: ["daniel k. inouye", "inouye"]),
        .init(code: "YYZ", city: "Toronto", names: ["pearson"]),
        .init(code: "YVR", city: "Vancouver", names: ["vancouver international"]),
        .init(code: "YUL", city: "Montreal", names: ["trudeau"]),
        .init(code: "YYC", city: "Calgary", names: ["calgary international"]),
        .init(code: "MEX", city: "Mexico City", names: ["benito juárez", "benito juarez"]),
        .init(code: "CUN", city: "Cancún", names: ["cancún international", "cancun international"]),
        .init(code: "GRU", city: "São Paulo", names: ["guarulhos"]),
        .init(code: "GIG", city: "Rio de Janeiro", names: ["galeão", "galeao"]),
        .init(code: "EZE", city: "Buenos Aires", names: ["ezeiza", "ministro pistarini"]),
        .init(code: "SCL", city: "Santiago", names: ["arturo merino benítez", "arturo merino benitez"]),
        .init(code: "BOG", city: "Bogotá", names: ["el dorado"]),
        .init(code: "LIM", city: "Lima", names: ["jorge chávez", "jorge chavez"]),
        // Oceania
        .init(code: "SYD", city: "Sydney", names: ["kingsford smith"]),
        .init(code: "MEL", city: "Melbourne", names: ["tullamarine"]),
        .init(code: "BNE", city: "Brisbane", names: ["brisbane airport"]),
        .init(code: "PER", city: "Perth", names: ["perth airport"]),
        .init(code: "AKL", city: "Auckland", names: ["auckland airport"]),
    ]
}
