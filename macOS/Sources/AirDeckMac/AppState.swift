import AirDeckProtocol
import AirDeckServerCore
import AppKit
import Foundation
import ServiceManagement

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var port: UInt16 = AirDeckConstants.defaultPort
    @Published private(set) var pin: String = ""
    @Published private(set) var localIP: String?
    @Published private(set) var connectedClients: [ConnectedClientInfo] = []
    @Published private(set) var trustedDevices: [TrustedDevice] = []
    @Published private(set) var accessibilityGranted: Bool = AccessibilityHelper.isTrusted()
    @Published private(set) var lastError: String?
    @Published var launchAtLogin: Bool = false
    @Published var copiedToast: String?
    @Published var showTrustedDevices: Bool = false

    let serverName: String
    let updater: MacAppUpdater
    private let server: AirDeckServer
    private var pollTimer: Timer?
    private var toastTask: Task<Void, Never>?

    var formattedPIN: String {
        PairingHelper.formatPIN(pin)
    }

    var pairingURL: String? {
        guard isRunning, port > 0, let ip = localIP else { return nil }
        return PairingHelper.buildPairingURL(
            host: ip,
            port: port,
            pin: pin,
            serverId: server.trustStore.serverId
        )
    }

    var displayAddress: String? {
        guard isRunning, port > 0, let ip = localIP else { return nil }
        return "http://\(ip):\(port)"
    }

    var isConnected: Bool {
        !connectedClients.isEmpty
    }

    init() {
        let name = NetworkAddress.hostDisplayName()
        self.serverName = name
        self.server = AirDeckServer(serverName: name)
        self.updater = MacAppUpdater()
        self.pin = server.currentPIN
        self.localIP = NetworkAddress.primaryLocalIPv4()
        self.trustedDevices = server.trustStore.trustedDevices
        self.launchAtLogin = Self.readLaunchAtLoginState()

        server.onStateChange = { [weak self] snapshot in
            Task { @MainActor [weak self] in
                self?.apply(snapshot)
            }
        }

        updater.isClientConnectedProvider = { [weak self] in
            self?.isConnected ?? false
        }
        updater.onReadyToRelaunch = { [weak self] in
            self?.quit()
        }

        server.start(preferredPort: AirDeckConstants.defaultPort)
        updater.startAutomaticChecks()
        startPolling()
    }

    deinit {
        pollTimer?.invalidate()
    }

    func setServerEnabled(_ enabled: Bool) {
        if enabled {
            refreshNetwork()
            server.start(preferredPort: AirDeckConstants.defaultPort)
        } else {
            server.stop()
        }
    }

    func regeneratePIN() {
        pin = server.regeneratePIN()
        showToast("New PIN generated")
    }

    func copyAddress() {
        guard let address = displayAddress else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(address, forType: .string)
        showToast("Address copied")
    }

    func copyPIN() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(pin, forType: .string)
        showToast("PIN copied")
    }

    func refreshNetwork() {
        localIP = NetworkAddress.primaryLocalIPv4()
    }

    func requestAccessibilityPermission() {
        let granted = AccessibilityHelper.requestPermissionPrompt()
        accessibilityGranted = granted
        if !granted {
            AccessibilityHelper.openAccessibilitySettings()
        }
        server.broadcastAccessibilityStatus(granted)
    }

    func openAccessibilitySettings() {
        AccessibilityHelper.openAccessibilitySettings()
    }

    func disconnectClient(_ id: String) {
        server.disconnectClient(sessionId: id)
    }

    func revokeTrustedDevice(_ id: String) {
        server.revokeTrustedDevice(deviceId: id)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                launchAtLogin = Self.readLaunchAtLoginState()
            } catch {
                launchAtLogin = Self.readLaunchAtLoginState()
                showToast("Move AirDeck to Applications first")
            }
        }
    }

    func quit() {
        server.stop()
        NSApplication.shared.terminate(nil)
    }

    // MARK: - Private

    private func apply(_ snapshot: AirDeckServerSnapshot) {
        isRunning = snapshot.isRunning
        port = snapshot.port
        pin = snapshot.pin
        connectedClients = snapshot.connectedClients
        trustedDevices = snapshot.trustedDevices
        lastError = snapshot.lastError
        if localIP == nil {
            localIP = NetworkAddress.primaryLocalIPv4()
        }
    }

    private func startPolling() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let granted = AccessibilityHelper.isTrusted()
                if granted != self.accessibilityGranted {
                    self.accessibilityGranted = granted
                    self.server.broadcastAccessibilityStatus(granted)
                }
                let latestIP = NetworkAddress.primaryLocalIPv4()
                if latestIP != self.localIP {
                    self.localIP = latestIP
                }
            }
        }
    }

    private func showToast(_ text: String) {
        toastTask?.cancel()
        copiedToast = text
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            guard !Task.isCancelled else { return }
            self?.copiedToast = nil
        }
    }

    private static func readLaunchAtLoginState() -> Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }
}
