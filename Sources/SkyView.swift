import SwiftUI

/// קשת היום: הנץ מימין, שקיעה משמאל. גוררים את השמש ורואים מה הזמן בכל רגע.
struct SkyView: View {
    let zmanim: [Zman]
    let now: Date?          // nil כשמסתכלים על יום אחר
    @Binding var scrub: Date?
    let clock: (Date?) -> String

    private var start: Date? { zmanim.first { $0.id == "alot" }?.time }
    private var end: Date? { zmanim.first { $0.id == "tzet" }?.time }
    private var shown: Date? { scrub ?? now }

    private func fraction(_ d: Date) -> Double {
        guard let start, let end else { return 0.5 }
        return min(1, max(0, d.timeIntervalSince(start) / end.timeIntervalSince(start)))
    }

    private func point(_ f: Double, _ size: CGSize) -> CGPoint {
        CGPoint(x: size.width - 24 - (size.width - 48) * f, y: size.height - 18 - (size.height - 72) * sin(.pi * f))
    }

    /// הזמן האחרון שעבר ברגע המוצג
    private var period: String {
        guard let t = shown else { return "גררו את השמש לאורך היום" }
        if let last = zmanim.last(where: { ($0.time ?? .distantFuture) <= t }) { return "אחרי \(last.name)" }
        return "לפני עלות השחר"
    }

    var body: some View {
        VStack(spacing: 6) {
            Text(shown.map { clock($0) } ?? clock(zmanim.first { $0.id == "chatzot" }?.time))
                .font(.system(size: 46, weight: .bold, design: .rounded)).monospacedDigit()
            Text(period).font(.subheadline.weight(.medium)).opacity(0.9).lineLimit(1).minimumScaleFactor(0.7)
            GeometryReader { geo in
                let size = geo.size
                ZStack {
                    Path { p in
                        p.move(to: point(0, size))
                        for i in 1...60 { p.addLine(to: point(Double(i) / 60, size)) }
                    }
                    .stroke(.white.opacity(0.55), style: StrokeStyle(lineWidth: 2, dash: [2, 5]))
                    Rectangle().fill(.white.opacity(0.35)).frame(height: 1).position(x: size.width / 2, y: size.height - 18)
                    ForEach(zmanim.filter { ["sunrise", "shma", "chatzot", "plag", "sunset"].contains($0.id) }) { z in
                        if let t = z.time {
                            Circle().fill(.white).frame(width: 7, height: 7).position(point(fraction(t), size))
                        }
                    }
                    if let t = shown {
                        Circle().fill(Color.marigold)
                            .frame(width: 30, height: 30)
                            .shadow(color: .marigold, radius: 14)
                            .position(point(fraction(t), size))
                    }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        guard let start, let end else { return }
                        let f = min(1, max(0, (size.width - 24 - v.location.x) / (size.width - 48)))
                        scrub = start.addingTimeInterval(end.timeIntervalSince(start) * f)
                    }
                    .onEnded { _ in if now != nil { withAnimation(.easeInOut) { scrub = nil } } })
            }
            .frame(height: 150)
            .environment(\.layoutDirection, .leftToRight)
            HStack {
                Text("עלות \(clock(start))")
                Spacer()
                Text("צאת הכוכבים \(clock(end))")
            }
            .font(.caption).opacity(0.85).padding(.horizontal, 8)
        }
        .foregroundStyle(.white)
        .sensoryFeedback(.selection, trigger: zmanim.last { ($0.time ?? .distantFuture) <= (scrub ?? .distantPast) }?.id)
        .accessibilityElement(children: .combine)
    }

    /// צבעי השמיים לפי השעה המוצגת
    static func colors(at t: Date?, _ zmanim: [Zman]) -> [Color] {
        func time(_ id: String) -> Date { zmanim.first { $0.id == id }?.time ?? .distantPast }
        let night = [Color(red: 0.03, green: 0.09, blue: 0.16), Color(red: 0.06, green: 0.21, blue: 0.27)]
        guard let t else { return [Color(red: 0.02, green: 0.30, blue: 0.38), Color(red: 0.08, green: 0.52, blue: 0.55)] }
        if t < time("alot") || t >= time("tzet") { return night }
        if t < time("sunrise").addingTimeInterval(1800) { return [Color(red: 0.10, green: 0.22, blue: 0.36), Color(red: 0.80, green: 0.45, blue: 0.30)] }
        if t >= time("plag") { return [Color(red: 0.11, green: 0.20, blue: 0.34), Color(red: 0.76, green: 0.36, blue: 0.22)] }
        return [Color(red: 0.02, green: 0.30, blue: 0.38), Color(red: 0.08, green: 0.52, blue: 0.55)]
    }
}
