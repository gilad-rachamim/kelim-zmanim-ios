import SwiftUI

struct PlaceSheet: View {
    @EnvironmentObject private var model: Model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { model.locate() } label: { Label("המיקום שלי עכשיו", systemImage: "location.fill") }
                    if !model.status.isEmpty { Text(model.status).font(.footnote).foregroundStyle(.secondary) }
                }
                Section("ערים") {
                    ForEach(City.all.filter { search.isEmpty || $0.name.contains(search) }) { c in
                        Button { model.choose(c); dismiss() } label: {
                            HStack {
                                Text(c.name).foregroundStyle(.primary)
                                Spacer()
                                if model.place.id == c.id { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "חיפוש עיר")
            .navigationTitle("איפה אתם?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("סגור") { dismiss() } } }
            .onChange(of: model.place) { _, p in if p.id == "gps" { dismiss() } }
        }
    }
}

struct AlertsSheet: View {
    @EnvironmentObject private var model: Model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("תזכורות") {
                    Picker("לפני הדלקת נרות", selection: Binding(get: { model.candleAlert }, set: { model.setAlert(candle: $0) })) {
                        Text("כבוי").tag(0)
                        ForEach([10, 20, 30, 60], id: \.self) { Text("\($0) דק׳").tag($0) }
                    }
                    Picker("לפני סוף זמן ק״ש", selection: Binding(get: { model.shmaAlert }, set: { model.setAlert(shma: $0) })) {
                        Text("כבוי").tag(0)
                        ForEach([10, 20, 30, 60], id: \.self) { Text("\($0) דק׳").tag($0) }
                    }
                    if !model.status.isEmpty { Text(model.status).font(.footnote).foregroundStyle(.orange) }
                }
                Section("איך מחושבים הזמנים") {
                    Text("בגובה פני הים. עלות השחר 16.1°, משיכיר 11.5°, צאת הכוכבים 8.5°. שעות זמניות לפי הגר״א, ומג״א 72 דקות.")
                    Text("הדלקת נרות: ירושלים 40 דקות לפני השקיעה, חיפה ובית שמש 30, ושאר המקומות 20. בשאלה למעשה שואלים את הרב.")
                }
                Section("אודות") {
                    Text("מיזם חסד, בלי כוונת רווח. מיזם הכלים של גילעד רחמים. המיקום לא נשלח לשום מקום.")
                    Link("לכל הכלים בחינם", destination: URL(string: "https://hakelim.com/kelim/")!)
                }
            }
            .navigationTitle("תזכורות ואודות")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("סגור") { dismiss() } } }
        }
    }
}

struct GuideView: View {
    let done: () -> Void
    @State private var page = 0

    private let pages = [
        ("sun.horizon.fill", "היום שלכם על קשת", "גוררים את השמש ורואים בכל רגע איזה זמן כבר עבר ומה הבא."),
        ("mappin.and.ellipse", "לפי המקום שלכם", "בוחרים עיר, או לוחצים \"המיקום שלי\". נבקש אישור למיקום רק אז."),
        ("flame.fill", "לפני שבת", "כניסה ויציאה בכרטיס אחד, ואפשר לבקש תזכורת לפני הדלקת נרות. בחינם ובלי פרסומות.")
    ]

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.02, green: 0.22, blue: 0.30), Color(red: 0.08, green: 0.52, blue: 0.55)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack {
                HStack {
                    Button("דלג", action: done)
                    Spacer()
                }
                .padding()
                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { i in
                        VStack(spacing: 18) {
                            Image(systemName: pages[i].0).font(.system(size: 90)).foregroundStyle(Color.marigold)
                            Text(pages[i].1).font(.largeTitle.bold()).multilineTextAlignment(.center)
                            Text(pages[i].2).font(.title3).multilineTextAlignment(.center).opacity(0.9)
                        }
                        .padding(28).tag(i)
                    }
                }
                .tabViewStyle(.page)
                Button {
                    if page < pages.count - 1 { withAnimation { page += 1 } } else { done() }
                } label: {
                    Text(page < pages.count - 1 ? "המשך" : "לזמנים של היום").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent).tint(.marigold).foregroundStyle(Color.black)
                .padding(24)
            }
            .foregroundStyle(.white)
            .tint(.white)
        }
    }
}
