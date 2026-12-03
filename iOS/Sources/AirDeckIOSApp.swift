import SwiftUI

@main
struct AirDeckIOSApp: App {
    @StateObject private var settings: SettingsStore
    @StateObject private var browser: BonjourBrowser
    @StateObject private var client: AirDeckClient
    @StateObject private var updater = UpdateManager()

    init() {
        let store = SettingsStore()
        _settings = StateObject(wrappedValue: store)
        _browser = StateObject(wrappedValue: BonjourBrowser())
        _client = StateObject(wrappedValue: AirDeckClient(settings: store))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(browser)
                .environmentObject(client)
                .environmentObject(updater)
                .preferredColorScheme(.dark)
        }
    }
}
