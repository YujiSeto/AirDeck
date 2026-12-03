import AppKit
import SwiftUI

final class AirDeckAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

@main
struct AirDeckMacApp: App {
    @NSApplicationDelegateAdaptor(AirDeckAppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(state: appState, updater: appState.updater)
        } label: {
            Image(systemName: appState.isConnected ? "dot.radiowaves.left.and.right" : "cursorarrow.rays")
                .accessibilityLabel("AirDeck")
        }
        .menuBarExtraStyle(.window)
    }
}
