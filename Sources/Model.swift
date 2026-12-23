import CoreLocation
import SwiftUI
import UserNotifications

/// מקום ותזכורות. הכול נשמר בטלפון בלבד.
final class Model: NSObject, ObservableObject, CLLocationManagerDelegate {
    @AppStorage("city") private var cityID = "yerushalaim"
    @AppStorage("gpsLat") private var gpsLat = 0.0
    @AppStorage("gpsLon") private var gpsLon = 0.0
    @AppStorage("useGPS") private var useGPS = false
    @AppStorage("candleAlert") var candleAlert = 0      // דקות לפני הדלקת הנרות, 0 = כבוי
    @AppStorage("shmaAlert") var shmaAlert = 0          // דקות לפני סוף זמן קריאת שמע, 0 = כבוי
    @Published var status = ""
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    /// העיר הקרובה למיקום; עד 10 ק״מ ממנה הולכים לפי מנהג ההדלקה שלה
    private func nearest(_ lat: Double, _ lon: Double) -> (City, Double) {
        let here = CLLocation(latitude: lat, longitude: lon)
        return City.all.map { ($0, here.distance(from: CLLocation(latitude: $0.lat, longitude: $0.lon)) / 1000) }.min { $0.1 < $1.1 }!
    }

    var place: City {
        if useGPS {
            let (city, km) = nearest(gpsLat, gpsLon)
            return City(id: "gps", name: km <= 10 ? "המיקום שלי, ליד \(city.name)" : "המיקום שלי", lat: gpsLat, lon: gpsLon, minutes: km <= 10 ? city.minutes : 20)
        }
        return City.all.first { $0.id == cityID } ?? City.all[0]
    }

    var zone: TimeZone { useGPS && nearest(gpsLat, gpsLon).1 > 150 ? .current : TimeZone(identifier: "Asia/Jerusalem")! }

    func choose(_ city: City) {
        objectWillChange.send()
        cityID = city.id
        useGPS = false
        status = ""
        reschedule()
    }

    func locate() {
        status = "מאתר…"
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: status = "אין הרשאת מיקום. אפשר לאשר בהגדרות, או לבחור עיר."
        default: manager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        if status == "מאתר…" && m.authorizationStatus != .notDetermined { locate() }
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        objectWillChange.send()
        gpsLat = c.latitude
        gpsLon = c.longitude
        useGPS = true
        status = ""
        reschedule()
    }
    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        status = "לא קיבלתי מיקום. אפשר לבחור עיר מהרשימה."
    }

    // MARK: ימים

    func calendar() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        return c
    }

    func sunDay(_ date: Date) -> SunDay {
        let c = calendar().dateComponents([.year, .month, .day], from: date)
        return SunDay(date: CivilDate(year: c.year!, month: c.month!, day: c.day!), lat: place.lat, lon: place.lon)
    }

    func clock(_ d: Date?) -> String {
        guard let d else { return "—" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.timeZone = zone
        f.dateFormat = "HH:mm"
        return f.string(from: d)
    }

    /// השבת הקרובה: בשבת עצמה השבת הזו, ואחרי צאת השבת הבאה
    func shabbat(from now: Date) -> Shabbat {
        let cal = calendar()
        let noon = cal.date(bySettingHour: 12, minute: 0, second: 0, of: now)!
        let weekday = cal.component(.weekday, from: noon)     // 6 = שישי, 7 = שבת
        var friday = cal.date(byAdding: .day, value: weekday == 7 ? -1 : (6 - weekday + 7) % 7, to: noon)!
        if weekday == 7, let out = Zmanim.havdala(sunDay(noon)), now > out { friday = cal.date(byAdding: .day, value: 7, to: friday)! }
        let saturday = cal.date(byAdding: .day, value: 1, to: friday)!
        let c = cal.dateComponents([.year, .month, .day], from: saturday)
        let info = Shabbat.names[String(c.year! * 10000 + c.month! * 100 + c.day!)] ?? ["שבת"]
        return Shabbat(title: info[0], notes: Array(info.dropFirst()), friday: friday, saturday: saturday,
                       candles: Zmanim.candles(sunDay(friday), minutes: place.minutes),
                       havdala: Zmanim.havdala(sunDay(saturday)), rabenuTam: Zmanim.rabenuTam(sunDay(saturday)))
    }

    // MARK: תזכורות

    func setAlert(candle: Int? = nil, shma: Int? = nil) {
        let value = candle ?? shma ?? 0
        let apply = { [self] in
            objectWillChange.send()
            if let candle { candleAlert = candle }
            if let shma { shmaAlert = shma }
            reschedule()
        }
        guard value > 0 else { apply(); return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in
            DispatchQueue.main.async {
                if ok { apply() } else { self.status = "ההתראות חסומות. אפשר לאשר בהגדרות הטלפון." }
            }
        }
    }

    /// מתזמנים קדימה: 8 שבתות ו-40 ימים (אפל מרשה עד 64), ומתחדשים בכל פתיחה
    func reschedule() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        let now = Date(), cal = calendar()
        func add(_ id: String, _ fire: Date, _ title: String, _ body: String) {
            guard fire > now else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            center.add(UNNotificationRequest(identifier: id, content: content,
                                             trigger: UNTimeIntervalNotificationTrigger(timeInterval: fire.timeIntervalSince(now), repeats: false)))
        }
        if candleAlert > 0 {
            for w in 0..<8 {
                let s = shabbat(from: cal.date(byAdding: .day, value: 7 * w, to: now)!)
                if let c = s.candles { add("candle\(w)", c.addingTimeInterval(-Double(candleAlert) * 60), "הדלקת נרות ב-\(clock(c))", "\(s.title) · \(place.name)") }
            }
        }
        if shmaAlert > 0 {
            for i in 0..<40 {
                let day = cal.date(byAdding: .day, value: i, to: now)!
                if let t = Zmanim.list(sunDay(day)).first(where: { $0.id == "shma" })?.time {
                    add("shma\(i)", t.addingTimeInterval(-Double(shmaAlert) * 60), "סוף זמן קריאת שמע ב-\(clock(t))", "לפי הגר״א · \(place.name)")
                }
            }
        }
    }
}

struct Shabbat {
    let title: String
    let notes: [String]
    let friday: Date
    let saturday: Date
    let candles: Date?
    let havdala: Date?
    let rabenuTam: Date?

    static let names: [String: [String]] = {
        guard let url = Bundle.main.url(forResource: "shabbat", withExtension: "json"), let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: [String]].self, from: data)) ?? [:]
    }()
}
