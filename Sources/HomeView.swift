import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: Model
    @AppStorage("seenGuide") private var seenGuide = false
    @State private var offset = 0
    @State private var scrub: Date?
    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable { case place, alerts; var id: String { rawValue } }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            content(Self.demo(context.date))
        }
        .sheet(item: $sheet) { kind in
            Group {
                switch kind {
                case .place: PlaceSheet()
                case .alerts: AlertsSheet()
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
        .fullScreenCover(isPresented: Binding(get: { !seenGuide }, set: { seenGuide = !$0 })) {
            GuideView { seenGuide = true }.environment(\.layoutDirection, .rightToLeft)
        }
        .onAppear {
            // לצילום האוטומטי בסימולטור בלבד
            let shot = UserDefaults.standard.string(forKey: "shot")
            if shot == "place" { sheet = .place }
            if shot == "alerts" { sheet = .alerts }
        }
    }

    /// לצילומי החנות בסימולטור בלבד: -demoNow 2026-12-25T10:00:00+02:00
    private static func demo(_ date: Date) -> Date {
        #if DEBUG
        if let s = UserDefaults.standard.string(forKey: "demoNow"), let d = ISO8601DateFormatter().date(from: s) { return d }
        #endif
        return date
    }

    private func content(_ now: Date) -> some View {
        let cal = model.calendar()
        let day = cal.date(byAdding: .day, value: offset, to: now)!
        let zmanim = Zmanim.list(model.sunDay(day))
        var next = offset == 0 ? zmanim.first { ($0.time ?? .distantPast) > now } : nil
        // אחרי הזמן האחרון של היום: הבא בתור הוא של מחר
        if offset == 0 && next == nil {
            next = Zmanim.list(model.sunDay(cal.date(byAdding: .day, value: 1, to: now)!)).first
        }
        let shabbat = model.shabbat(from: day)
        return ScrollViewReader { _ in
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 10) {
                        header(day)
                        SkyView(zmanim: zmanim, now: offset == 0 ? now : nil, scrub: $scrub, clock: model.clock)
                    }
                    .padding(.horizontal, 14).padding(.bottom, 14)
                    .background(
                        LinearGradient(colors: SkyView.colors(at: scrub ?? (offset == 0 ? now : nil), zmanim), startPoint: .top, endPoint: .bottom)
                            .padding(.top, -500)
                    )
                    .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30).inset(by: 0))
                    if let next, let t = next.time { nextRow(next, t, now) }
                    shabbatCard(shabbat)
                    listCard(zmanim, next: next, now: now)
                    footer(zmanim, day: day, shabbat: shabbat)
                }
                .padding(.bottom, 24)
            }
            .background(Color.sand.ignoresSafeArea())
        }
    }

    private func header(_ day: Date) -> some View {
        VStack(spacing: 8) {
            HStack {
                Button { seenGuide = false } label: { Image(systemName: "questionmark.circle").frame(width: 44, height: 44) }.accessibilityLabel("הדרכה")
                Spacer()
                Button { sheet = .place } label: {
                    Label(model.place.name, systemImage: "mappin.and.ellipse").font(.headline).lineLimit(1)
                }
                Spacer()
                Button { sheet = .alerts } label: {
                    Image(systemName: model.candleAlert + model.shmaAlert > 0 ? "bell.fill" : "bell").frame(width: 44, height: 44)
                }
                .accessibilityLabel("תזכורות ואודות")
            }
            HStack {
                Button { offset -= 1; scrub = nil } label: { Image(systemName: "chevron.right").frame(width: 44, height: 36) }.accessibilityLabel("יום קודם")
                Spacer()
                VStack(spacing: 1) {
                    Text(format(day, "EEEE, d בMMMM", .gregorian)).font(.subheadline.bold())
                    Text(format(day, "d בMMMM y", .hebrew)).font(.caption).opacity(0.85)
                }
                .onTapGesture { offset = 0; scrub = nil }
                Spacer()
                Button { offset += 1; scrub = nil } label: { Image(systemName: "chevron.left").frame(width: 44, height: 36) }.accessibilityLabel("יום הבא")
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .foregroundStyle(.white)
        .tint(.white)
    }

    private func format(_ d: Date, _ pattern: String, _ id: Calendar.Identifier) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: id)
        f.locale = Locale(identifier: id == .hebrew ? "he_IL@calendar=hebrew;numbers=hebr" : "he_IL")
        f.timeZone = model.zone
        f.dateFormat = pattern
        return f.string(from: d)
    }

    private func nextRow(_ z: Zman, _ t: Date, _ now: Date) -> some View {
        let minutes = max(1, Int((t.timeIntervalSince(now) / 60).rounded(.up)))
        let left = minutes >= 60 ? "\(minutes / 60):\(String(format: "%02d", minutes % 60)) שעות" : "\(minutes) דק׳"
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("הזמן הבא · בעוד \(left)").font(.caption.bold()).foregroundStyle(Color.petrol)
                Text(z.name).font(.headline)
            }
            Spacer()
            Text(model.clock(t)).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
        }
        .card()
    }

    private func shabbatCard(_ s: Shabbat) -> some View {
        VStack(spacing: 10) {
            Text(s.title).font(.system(.title3, design: .serif).bold()).multilineTextAlignment(.center)
            HStack(spacing: 0) {
                VStack(spacing: 2) {
                    Label("כניסה", systemImage: "flame").font(.caption)
                    Text(model.clock(s.candles)).font(.system(size: 38, weight: .bold, design: .rounded))
                    Text("\(model.place.minutes) דק׳ לפני השקיעה").font(.caption2).opacity(0.7)
                }
                .frame(maxWidth: .infinity)
                Rectangle().fill(.white.opacity(0.25)).frame(width: 1, height: 60)
                VStack(spacing: 2) {
                    Label("יציאה", systemImage: "sparkles").font(.caption)
                    Text(model.clock(s.havdala)).font(.system(size: 38, weight: .bold, design: .rounded))
                    Text("רבנו תם \(model.clock(s.rabenuTam))").font(.caption2).opacity(0.7)
                }
                .frame(maxWidth: .infinity)
            }
            ForEach(s.notes, id: \.self) { Text($0).font(.footnote).foregroundStyle(Color.marigold) }
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(Color.dusk, in: RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal, 14)
        .accessibilityElement(children: .combine)
    }

    private func listCard(_ zmanim: [Zman], next: Zman?, now: Date) -> some View {
        VStack(spacing: 0) {
            ForEach(zmanim) { z in
                let passed = offset == 0 && (z.time ?? .distantFuture) <= now
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(z.name).font(z.time == next?.time ? .body.bold() : .body)
                        if let m = z.mga { Text("מג״א: \(model.clock(m))").font(.caption).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    Text(model.clock(z.time)).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                }
                .padding(.vertical, 9)
                .opacity(passed ? 0.45 : 1)
                if z.id != zmanim.last?.id { Divider() }
            }
        }
        .card()
    }

    private func footer(_ zmanim: [Zman], day: Date, shabbat: Shabbat) -> some View {
        let text = "זמני היום, \(format(day, "d בMMMM y", .hebrew)) · \(model.place.name)\n" +
            zmanim.map { "\($0.name): \(model.clock($0.time))" }.joined(separator: "\n") +
            "\n\n\(shabbat.title)\nכניסת שבת: \(model.clock(shabbat.candles))\nצאת השבת: \(model.clock(shabbat.havdala))"
        return VStack(spacing: 10) {
            ShareLink(item: text) { Label("לשלוח את הזמנים", systemImage: "paperplane").frame(maxWidth: .infinity).padding(.vertical, 6) }
                .buttonStyle(.borderedProminent)
            Text("בחינם, בלי פרסומות ובלי הרשמה · מיזם הכלים של גילעד רחמים").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(.horizontal, 14)
    }
}

extension View {
    func card() -> some View {
        padding(.horizontal, 16).padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Color.shell, in: RoundedRectangle(cornerRadius: 20))
            .padding(.horizontal, 14)
    }
}
