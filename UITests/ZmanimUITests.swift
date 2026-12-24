import CoreLocation
import XCTest

/// הזמנים הצפויים נלקחו מ-API של hebcal.com (גובה פני הים), לא מהאפליקציה.
final class ZmanimUITests: XCTestCase {
    private var app = XCUIApplication()

    /// יום שישי 8.1.2027, 10:00 בישראל
    private let friday = "2027-01-08T08:00:00Z"
    private let names = ["עלות השחר", "זמן ציצית ותפילין (משיכיר)", "הנץ החמה", "סוף זמן קריאת שמע", "סוף זמן תפילה", "חצות היום",
                         "מנחה גדולה", "מנחה קטנה", "פלג המנחה", "שקיעה", "צאת הכוכבים", "צאת הכוכבים לרבנו תם (72 דקות)"]
    private let jan8 = ["05:22", "05:45", "06:39", "09:12", "10:03", "11:45", "12:11", "14:44", "15:47", "16:51", "17:30", "18:03"]

    override func setUp() { continueAfterFailure = false }

    // MARK: עזרים

    private func launch(now: String? = nil, zone: String = "Asia/Jerusalem", reset: Bool = true, pending: Bool = false) {
        app.terminate()
        var env = ["TZ": zone]
        if let now { env["UITEST_NOW"] = now }
        if reset { env["UITEST_RESET"] = "1" }
        if pending { env["UITEST_PENDING"] = "1" }
        app.launchEnvironment = env
        app.launchArguments = ["-seenGuide", "YES"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func audit(_ name: String) {
        shot(name)
        do {
            try app.performAccessibilityAudit { issue in
                print("AUDIT \(name): \(issue.compactDescription) | \(issue.element?.label ?? "-")")
                return true
            }
        } catch { print("AUDIT \(name): failed to run \(error)") }
    }

    /// ‏SwiftUI עוטף ערכים משובצים בתווי כיווניות בלתי נראים; מתעלמים מהם בהשוואה
    private func loose(_ s: String) -> String {
        s.map { NSRegularExpression.escapedPattern(for: String($0)) }.joined(separator: "[\\u200e\\u200f\\u2066-\\u2069]*")
    }

    private func any(_ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES %@", "(?s).*" + loose(part) + ".*")).firstMatch
    }

    /// מה שכן על המסך, בשורה אחת, כדי שהכשל יהיה קריא בלוג
    private func dump() -> String {
        var out: [String] = []
        func walk(_ s: XCUIElementSnapshot) {
            if !s.label.isEmpty { out.append(s.label) }
            if let v = s.value as? String, !v.isEmpty { out.append(v) }
            s.children.forEach(walk)
        }
        if let s = try? app.snapshot() { walk(s) }
        return String(out.joined(separator: " ¦ ").replacingOccurrences(of: "\n", with: " ").prefix(1800))
    }

    private func see(_ part: String, _ wait: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        if any(part).waitForExistence(timeout: wait) { return }
        shot("missing")
        print("TREE \(app.debugDescription)")
        XCTFail("not on screen: \(part) | have: \(dump())", file: file, line: line)
    }

    private func tap(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let b = app.buttons[label].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 10), "missing button \(label)", file: file, line: line)
        for _ in 0..<5 where !b.isHittable { app.swipeUp() }
        b.tap()
    }

    private func texts() -> [String] {
        var out: [String] = []
        func walk(_ s: XCUIElementSnapshot) {
            if s.elementType == .staticText { out.append(s.label) }
            s.children.forEach(walk)
        }
        if let s = try? app.snapshot() { walk(s) }
        return out
    }

    /// השעה שמופיעה אחרי שם הזמן ברשימה (השורה האחרונה עם השם הזה)
    private func time(_ name: String, in all: [String]) -> String {
        guard let i = all.lastIndex(of: name) else { return "no row" }
        return all[(i + 1)...].first { $0.range(of: #"^(\d\d:\d\d|—)$"#, options: .regularExpression) != nil } ?? "no time"
    }

    private func checkList(_ expected: [String], file: StaticString = #filePath, line: UInt = #line) {
        see("עלות השחר")
        let all = texts()
        let got = names.map { time($0, in: all) }
        if got != expected { shot("list"); print("TEXTS \(all)") }
        XCTAssertEqual(got, expected, file: file, line: line)
    }

    private func openPlaces() {
        let b = app.buttons.matching(NSPredicate(format: "label IN %@ OR label BEGINSWITH %@", ["ירושלים", "חיפה", "באר שבע"], "המיקום שלי")).firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 10))
        b.tap()
        see("איפה אתם?")
    }

    private func search(_ text: String) {
        let f = app.searchFields.firstMatch
        if !f.waitForExistence(timeout: 3) { app.swipeDown() }
        XCTAssertTrue(f.waitForExistence(timeout: 5), "no search field")
        f.tap()
        f.typeText(text)
    }

    private func choose(_ title: String, _ value: String) {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "no picker \(title)")
        for _ in 0..<5 where !row.isHittable { app.swipeUp() }
        row.tap()
        let item = app.buttons[value].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5), "no option \(value)")
        item.tap()
    }

    private func springboard(_ label: String, _ wait: TimeInterval = 8) -> Bool {
        let b = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons[label]
        guard b.waitForExistence(timeout: wait) else { return false }
        b.tap()
        // במכשיר קטן עם טקסט ענק הלחיצה הראשונה לפעמים לא נקלטת בזמן שהחלון עוד נפתח
        if !b.waitForNonExistence(timeout: 3) {
            print("TEST note: system alert still up after tap: \(label)")
            b.tap()
        }
        return true
    }

    private func pendingLines(prefix: Int? = nil, where ok: @escaping ([String]) -> Bool) -> [String] {
        let probe = app.staticTexts["pending"]
        XCTAssertTrue(probe.waitForExistence(timeout: 10))
        var lines: [String] = []
        for _ in 0..<20 {
            lines = probe.label.components(separatedBy: "\n")
            if ok(Array(lines.dropFirst())) { break }
            sleep(1)
        }
        print("PENDING \(probe.label)")
        XCTAssertTrue(ok(Array(lines.dropFirst())), "pending: \(lines)")
        return Array(lines.dropFirst())
    }

    /// "yyyy-MM-dd EEE HH:mm|כותרת ב-HH:mm": ההתראה צריכה לצאת בדיוק minutes לפני השעה שבכותרת
    private func gap(_ line: String) -> (day: String, minutes: Int) {
        let p = line.components(separatedBy: "|")
        let fire = p[0].suffix(5).split(separator: ":").compactMap { Int($0) }
        let target = p[1].suffix(5).split(separator: ":").compactMap { Int($0) }
        guard fire.count == 2, target.count == 2 else { return ("?", -999) }
        return (String(p[0].split(separator: " ")[1]), target[0] * 60 + target[1] - fire[0] * 60 - fire[1])
    }

    // MARK: מדריך

    func testGuide() {
        app.launchEnvironment = ["UITEST_RESET": "1"]
        app.launch()
        see("היום שלכם על קשת")
        audit("0-guide")
        tap("המשך")
        see("לפי המקום שלכם")
        tap("המשך")
        see("לפני שבת")
        tap("לזמנים של היום")
        see("עלות השחר")
        app.terminate()
        app.launchEnvironment = [:]
        app.launch()
        see("עלות השחר")
        XCTAssertFalse(app.buttons["דלג"].exists, "guide shown again")
        tap("הדרכה")
        tap("דלג")
        see("עלות השחר")
    }

    // MARK: זמנים

    func testJerusalemFridayTimes() {
        launch(now: friday)
        see("יום שישי, 8 בינואר")
        see("כ״ט בטבת ה׳תשפ״ז")
        see("הזמן הבא · בעוד 4 דק׳")
        checkList(jan8)
        see("מג״א: 08:36")
        see("מג״א: 09:39")
        see("שבת פרשת וארא")
        see("16:11")
        see("17:32")
        see("רבנו תם 18:05")
        see("40 דק׳ לפני השקיעה")
        audit("1-home")
    }

    func testSummerTimeShabbat() {
        launch(now: "2027-06-18T06:00:00Z")
        checkList(["04:05", "04:33", "05:33", "09:06", "10:17", "12:40", "13:15", "16:49", "18:17", "19:46", "20:29", "20:58"])
        see("שבת פרשת בהעלתך")
        see("19:06")
        see("20:30")
        see("רבנו תם 21:00")
    }

    func testPhoneInNewYorkStillShowsIsraelTimes() {
        // 00:30 ביום שבת בישראל, 17:30 ביום שישי בניו יורק
        launch(now: "2027-01-08T22:30:00Z", zone: "America/New_York")
        see("יום שבת, 9 בינואר")
        see("05:22")
        see("16:52")
        see("16:11")
        see("17:32")
    }

    func testPhoneInUTCShowsIsraelTimes() {
        launch(now: friday, zone: "UTC")
        see("יום שישי, 8 בינואר")
        checkList(jan8)
    }

    func testAfterNightfallNextIsTomorrowsDawn() {
        launch(now: "2027-01-08T20:00:00Z") // 22:00
        see("הזמן הבא · בעוד 7:23 שעות")
        see("שבת פרשת וארא")
    }

    func testAfterShabbatShowsNextShabbat() {
        launch(now: "2027-01-09T17:00:00Z") // מוצאי שבת 19:00
        see("שבת פרשת בא")
    }

    func testDayNavigation() {
        launch(now: friday)
        tap("יום הבא")
        see("יום שבת, 9 בינואר")
        see("א׳ בשבט ה׳תשפ״ז")
        see("16:52")
        XCTAssertFalse(any("הזמן הבא").exists)
        tap("יום קודם")
        tap("יום קודם")
        see("יום חמישי, 7 בינואר")
        any("יום חמישי, 7 בינואר").tap()
        see("יום שישי, 8 בינואר")
    }

    // MARK: מקום

    func testChooseCitySearchAndPersist() {
        launch(now: friday)
        openPlaces()
        search("חיפה")
        XCTAssertFalse(app.buttons["אילת"].exists, "search did not filter")
        XCTAssertTrue(app.buttons["חיפה"].firstMatch.isHittable, "result hidden by keyboard")
        shot("2-search")
        tap("חיפה")
        see("30 דק׳ לפני השקיעה")
        see("06:43")
        see("16:20")
        launch(now: friday, reset: false)
        see("חיפה")
        see("06:43")
        openPlaces()
        search("באר")
        tap("באר שבע")
        see("20 דק׳ לפני השקיעה")
    }

    func testMyLocationInIsrael() {
        app.resetAuthorizationStatus(for: .location)
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 32.79, longitude: 34.99))
        launch(now: friday)
        openPlaces()
        tap("המיקום שלי עכשיו")
        XCTAssertTrue(springboard("Allow While Using App"), "no location prompt")
        see("המיקום שלי, ליד חיפה", 30)
        see("16:20")
        launch(now: friday, reset: false)
        see("המיקום שלי, ליד חיפה")
    }

    func testMyLocationAbroadUsesPhoneZone() {
        app.resetAuthorizationStatus(for: .location)
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 40.7128, longitude: -74.006))
        launch(now: "2027-01-08T15:00:00Z", zone: "America/New_York")
        openPlaces()
        tap("המיקום שלי עכשיו")
        XCTAssertTrue(springboard("Allow While Using App"), "no location prompt")
        see("07:19", 30)
        see("16:45")
        see("16:25")
        shot("3-newyork")
    }

    func testLocationDenied() {
        app.resetAuthorizationStatus(for: .location)
        launch(now: friday)
        openPlaces()
        tap("המיקום שלי עכשיו")
        XCTAssertTrue(springboard("Don’t Allow"), "no location prompt")
        see("אין הרשאת מיקום")
        tap("סגור")
        see("ירושלים")
    }

    // MARK: תזכורות

    func testCandleAndShmaAlerts() {
        launch(pending: true)
        tap("תזכורות ואודות")
        choose("לפני הדלקת נרות", "30 דק׳")
        _ = springboard("Allow")
        tap("סגור")
        let candles = pendingLines { $0.count == 7 || $0.count == 8 }
        for line in candles {
            XCTAssertTrue(line.contains("|הדלקת נרות ב-"), line)
            let g = gap(line)
            XCTAssertEqual(g.day, "Fri", line)
            XCTAssertTrue(abs(g.minutes - 30) <= 2, "\(line): \(g.minutes) minutes before")
        }

        tap("תזכורות ואודות")
        choose("לפני הדלקת נרות", "כבוי")
        choose("לפני סוף זמן ק״ש", "10 דק׳")
        audit("4-alerts")
        tap("סגור")
        let shma = pendingLines { $0.count >= 39 && $0.count <= 40 && $0.allSatisfy { $0.contains("קריאת שמע") } }
        for line in shma {
            XCTAssertTrue(abs(gap(line).minutes - 10) <= 2, "\(line): \(gap(line).minutes) minutes before")
        }

        launch(reset: false, pending: true)
        tap("תזכורות ואודות")
        see("10 דק׳")
        choose("לפני סוף זמן ק״ש", "כבוי")
        tap("סגור")
        _ = pendingLines { $0.isEmpty }
    }
}
