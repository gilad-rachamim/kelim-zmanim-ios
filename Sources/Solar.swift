import Foundation

// חישוב הזמנים: אלגוריתם NOAA, אותם קבועים ואותן זוויות כמו בכלי באתר (hebcal/KosherZmanim),
// בגובה פני הים. tests/main.swift משווה את התוצאות לאתר.

struct CivilDate: Equatable {
    let year: Int, month: Int, day: Int
}

struct SunDay {
    let date: CivilDate
    let lat: Double
    let lon: Double

    private func rad(_ d: Double) -> Double { d * .pi / 180 }
    private func deg(_ r: Double) -> Double { r * 180 / .pi }

    private var julianDay: Double {
        var y = date.year, m = date.month
        if m <= 2 { y -= 1; m += 12 }
        let a = y / 100
        let b = 2 - a + a / 4
        return floor(365.25 * Double(y + 4716)) + floor(30.6001 * Double(m + 1)) + Double(date.day) + Double(b) - 1524.5
    }
    private func centuries(_ jd: Double) -> Double { (jd - 2451545) / 36525 }
    private func meanLongitude(_ t: Double) -> Double {
        var v = (280.46646 + t * (36000.76983 + 3032e-7 * t)).truncatingRemainder(dividingBy: 360)
        if v < 0 { v += 360 }
        return v
    }
    private func meanAnomaly(_ t: Double) -> Double { 357.52911 + t * (35999.05029 - 1537e-7 * t) }
    private func eccentricity(_ t: Double) -> Double { 0.016708634 - t * (42037e-9 + 1.267e-7 * t) }
    private func apparentLongitude(_ t: Double) -> Double {
        let m = rad(meanAnomaly(t))
        let center = sin(m) * (1.914602 - t * (0.004817 + 14e-6 * t)) + sin(2 * m) * (0.019993 - 101e-6 * t) + 289e-6 * sin(3 * m)
        return meanLongitude(t) + center - 0.00569 - 0.00478 * sin(rad(125.04 - 1934.136 * t))
    }
    private func obliquity(_ t: Double) -> Double {
        let mean = 23 + (26 + (21.448 - t * (46.815 + t * (59e-5 - 0.001813 * t))) / 60) / 60
        return mean + 0.00256 * cos(rad(125.04 - 1934.136 * t))
    }
    private func declination(_ t: Double) -> Double { deg(asin(sin(rad(obliquity(t))) * sin(rad(apparentLongitude(t))))) }
    private func equationOfTime(_ t: Double) -> Double {
        let l = rad(meanLongitude(t)), m = rad(meanAnomaly(t)), e = eccentricity(t)
        var y = tan(rad(obliquity(t)) / 2)
        y *= y
        return 4 * deg(y * sin(2 * l) - 2 * e * sin(m) + 4 * e * y * sin(m) * cos(2 * l) - 0.5 * y * y * sin(4 * l) - 1.25 * e * e * sin(2 * m))
    }
    private func solarNoonUTC(_ t: Double, _ west: Double) -> Double {
        let first = centuries(t * 36525 + 2451545 + west / 360)
        let noon = 720 + 4 * west - equationOfTime(first)
        let second = centuries(t * 36525 + 2451545 - 0.5 + noon / 1440)
        return 720 + 4 * west - equationOfTime(second)
    }

    /// הרגע שבו מרכז השמש בזווית הזנית הנתונה. rising: בבוקר או בערב.
    private func moment(zenith: Double, rising: Bool) -> Date? {
        let z = zenith == 90 ? 90 + 0.8333333333333333 : zenith
        let jd = julianDay, west = -lon
        let t0 = centuries(jd)
        var t = centuries(jd + solarNoonUTC(t0, west) / 1440)
        var minutes = 0.0
        for _ in 0..<2 {
            let eq = equationOfTime(t), dec = rad(declination(t)), la = rad(lat)
            var h = acos(cos(rad(z)) / (cos(la) * cos(dec)) - tan(la) * tan(dec))
            if !rising { h = -h }
            if h.isNaN { return nil }
            minutes = 720 + 4 * (west - deg(h)) - eq
            t = centuries(t0 * 36525 + 2451545 + minutes / 1440)
        }
        var hours = minutes / 60
        while hours < 0 { hours += 24 }
        while hours >= 24 { hours -= 24 }
        var shift = 0.0
        let local = Int((lon / 15).rounded(.towardZero)) + Int(hours)
        if rising && local > 18 { shift = -1 } else if !rising && local < 6 { shift = 1 }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let midnight = utc.date(from: DateComponents(year: date.year, month: date.month, day: date.day))!
        // כמו באתר: דיוק של שנייה שלמה
        return Date(timeIntervalSince1970: floor(midnight.timeIntervalSince1970 + shift * 86400 + hours * 3600))
    }

    var sunrise: Date? { moment(zenith: 90, rising: true) }
    var sunset: Date? { moment(zenith: 90, rising: false) }
    func dawn(degrees: Double) -> Date? { moment(zenith: 90 + degrees, rising: true) }
    func dusk(degrees: Double) -> Date? { moment(zenith: 90 + degrees, rising: false) }
}

/// זמן אחד ברשימה
struct Zman: Identifiable {
    let id: String
    let name: String
    let time: Date?
    var mga: Date? = nil
}

enum Zmanim {
    static func list(_ s: SunDay) -> [Zman] {
        let rise = s.sunrise, set = s.sunset
        // שעה זמנית: מהנץ עד השקיעה (גר״א), ומ-72 דקות לפני עד 72 אחרי (מג״א)
        func hours(_ n: Double, _ a: Date?, _ b: Date?) -> Date? {
            guard let a, let b else { return nil }
            let length = floor((b.timeIntervalSince(a) * 1000).rounded() / 12)
            return a.addingTimeInterval(floor(n * length) / 1000)
        }
        let early = rise?.addingTimeInterval(-72 * 60), late = set?.addingTimeInterval(72 * 60)
        return [
            Zman(id: "alot", name: "עלות השחר", time: s.dawn(degrees: 16.1)),
            Zman(id: "misheyakir", name: "זמן ציצית ותפילין (משיכיר)", time: s.dawn(degrees: 11.5)),
            Zman(id: "sunrise", name: "הנץ החמה", time: rise),
            Zman(id: "shma", name: "סוף זמן קריאת שמע", time: hours(3, rise, set), mga: hours(3, early, late)),
            Zman(id: "tfila", name: "סוף זמן תפילה", time: hours(4, rise, set), mga: hours(4, early, late)),
            Zman(id: "chatzot", name: "חצות היום", time: hours(6, rise, set)),
            Zman(id: "gedola", name: "מנחה גדולה", time: hours(6.5, rise, set)),
            Zman(id: "ketana", name: "מנחה קטנה", time: hours(9.5, rise, set)),
            Zman(id: "plag", name: "פלג המנחה", time: hours(10.75, rise, set)),
            Zman(id: "sunset", name: "שקיעה", time: set),
            Zman(id: "tzet", name: "צאת הכוכבים", time: s.dusk(degrees: 8.5)),
            Zman(id: "rt", name: "צאת הכוכבים לרבנו תם (72 דקות)", time: late)
        ]
    }

    static func floorMinute(_ d: Date) -> Date { Date(timeIntervalSince1970: floor(d.timeIntervalSince1970 / 60) * 60) }
    static func ceilMinute(_ d: Date) -> Date { Date(timeIntervalSince1970: ceil(d.timeIntervalSince1970 / 60) * 60) }

    /// הדלקת נרות: שקיעה פחות הדקות של העיר, מעוגל למטה
    static func candles(_ friday: SunDay, minutes: Int) -> Date? {
        friday.sunset.map { floorMinute($0.addingTimeInterval(-Double(minutes) * 60)) }
    }
    /// צאת שבת: השמש 8.5° מתחת לאופק, מעוגל למעלה
    static func havdala(_ saturday: SunDay) -> Date? { saturday.dusk(degrees: 8.5).map(ceilMinute) }
    static func rabenuTam(_ saturday: SunDay) -> Date? { saturday.sunset.map { ceilMinute($0.addingTimeInterval(72 * 60)) } }
}

struct City: Identifiable, Equatable {
    let id: String
    let name: String
    let lat: Double
    let lon: Double
    /// דקות הדלקה לפני השקיעה
    let minutes: Int
}
