import SwiftUI

@main
struct VolleyPulseApp: App {
    @StateObject private var themeManager = ThemeManager()

    var body: some Scene {
        WindowGroup {
            ThemeScope(manager: themeManager) {
                ContentView()
            }
            .environmentObject(themeManager)
        }
    }
}
