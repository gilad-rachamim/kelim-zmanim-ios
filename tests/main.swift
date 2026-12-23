import Foundation

// משווה את Sources/Solar.swift לתוצאות של הכלי באתר, בסטייה של עד שנייה
struct Row: Decodable { let y: Int; let m: Int; let d: Int; let lat: Double; let lon: Double; let mins: Int; let z: [Int]; let mga: [Int]; let candle: Int; let havdala: Int }

let rows = try JSONDecoder().decode([Row].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
var bad = 0, worst = 0
func check(_ got: Date?, _ want: Int, _ what: String, tolerance: Int = 1) {
    let diff = abs(Int(got?.timeIntervalSince1970 ?? 0) - want)
    if tolerance <= 1 { worst = max(worst, diff) }
    if diff <= tolerance { return }
    bad += 1
    if bad <= 25 { print("\(what): off by \(diff)s") }
}
for r in rows {
    let s = SunDay(date: CivilDate(year: r.y, month: r.m, day: r.d), lat: r.lat, lon: r.lon)
    let list = Zmanim.list(s), tag = "\(r.d)/\(r.m)/\(r.y) \(r.lat)"
    for (i, z) in list.enumerated() { check(z.time, r.z[i], "\(tag) \(z.id)") }
    check(list[3].mga, r.mga[0], "\(tag) shma mga")
    check(list[4].mga, r.mga[1], "\(tag) tfila mga")
    check(Zmanim.candles(s, minutes: r.mins), r.candle, "\(tag) candles", tolerance: 0)
    check(Zmanim.havdala(s), r.havdala, "\(tag) havdala", tolerance: 0)
}
print("rows \(rows.count), mismatches \(bad), worst \(worst)s")
exit(bad == 0 ? 0 : 1)
