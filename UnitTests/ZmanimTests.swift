import XCTest
@testable import Zmanim

/// הזמנים הצפויים נלקחו מ-API של hebcal.com (גובה פני הים)
final class ZmanimTests: XCTestCase {
    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        // אפל דוחה העלאה בלי ארבעת הכיוונים
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
    }

    private func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    private func check(_ got: Date?, _ iso: String, _ what: String, tolerance: Double = 2) {
        guard let got else { return XCTFail("\(what): no time") }
        XCTAssertEqual(got.timeIntervalSince1970, date(iso).timeIntervalSince1970, accuracy: tolerance, what)
    }

    func testJerusalemWinterAgainstHebcal() {
        let list = Zmanim.list(SunDay(date: CivilDate(year: 2027, month: 1, day: 8), lat: 31.778, lon: 35.235))
        let want = ["05:22:50", "05:45:35", "06:39:55", "09:12:48", "10:03:46", "11:45:41", "12:11:10", "14:44:03", "15:47:45", "16:51:28", "17:30:46", "18:03:28"]
        for (z, t) in zip(list, want) { check(z.time, "2027-01-08T\(t)+02:00", z.id) }
        check(list[3].mga, "2027-01-08T08:36:48+02:00", "shma mga")
        check(list[4].mga, "2027-01-08T09:39:46+02:00", "tfila mga")
    }

    func testJerusalemSummerAgainstHebcal() {
        let list = Zmanim.list(SunDay(date: CivilDate(year: 2027, month: 6, day: 18), lat: 31.778, lon: 35.235))
        let want = ["04:05:48", "04:33:48", "05:33:29", "09:06:49", "10:17:56", "12:40:10", "13:15:43", "16:49:04", "18:17:58", "19:46:52", "20:29:10", "20:58:52"]
        for (z, t) in zip(list, want) { check(z.time, "2027-06-18T\(t)+03:00", z.id) }
    }

    func testShabbatCard() {
        for key in ["city", "useGPS"] { UserDefaults.standard.removeObject(forKey: key) }
        let model = Model()
        let s = model.shabbat(from: date("2027-01-05T12:00:00+02:00"))
        XCTAssertEqual(s.title, "שבת פרשת וארא")
        XCTAssertEqual(model.clock(s.candles), "16:11")
        XCTAssertEqual(model.clock(s.havdala), "17:32")
        XCTAssertEqual(model.clock(s.rabenuTam), "18:05")
        XCTAssertEqual(model.shabbat(from: date("2027-01-09T10:00:00+02:00")).title, "שבת פרשת וארא")
        XCTAssertEqual(model.shabbat(from: date("2027-01-09T19:00:00+02:00")).title, "שבת פרשת בא")
        XCTAssertEqual(model.shabbat(from: date("2027-01-10T10:00:00+02:00")).title, "שבת פרשת בא")
    }

    func testShabbatNamesCoverTheYearsAhead() {
        XCTAssertNotNil(Shabbat.names["20270109"])
        XCTAssertGreaterThan(Shabbat.names.count, 900)
    }
}
