import SwiftUI

struct RootView: View {
    @EnvironmentObject private var client: AirDeckClient
    @EnvironmentObject private var browser: BonjourBrowser
    @EnvironmentObject private var updater: UpdateManager

    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.035, blue: 0.043)
                .ignoresSafeArea()

            if case let .connected(_, serverName) = client.state {
                ControlView(serverName: serverName)
                    .transition(.opacity)
            } else {
                ConnectView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: client.isConnected)
        .onAppear {
            browser.start()
            updater.checkOnLaunchIfNeeded()
        }
    }
}
