import SwiftUI

extension Color {
    private static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { t in
            let v = t.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
        })
    }
    static let sand = dyn(0xF6F1E7, 0x081216)
    static let shell = dyn(0xFFFFFF, 0x132127)
    static let petrol = dyn(0x0B6670, 0x6FCBD1)
    static let dusk = dyn(0x123A46, 0x17424E)
    static let marigold = Color(red: 1.0, green: 0.74, blue: 0.22)
}

@main
struct ZmanimApp: App {
    @StateObject private var model = Model()
    @Environment(\.scenePhase) private var phase

    init() { TestHooks.reset() }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .pendingProbe()
                .environmentObject(model)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "he_IL"))
                .tint(.petrol)
                .onChange(of: phase) { _, p in if p == .active { model.reschedule() } }
        }
    }
}
