import AirDeckProtocol
import Foundation
import Network
import UIKit

enum ConnectionState: Equatable {
    case disconnected
    case connecting(name: String)
    case needsPIN(serverId: String, serverName: String, errorMessage: String?)
    case connected(serverId: String, serverName: String)
}

@MainActor
final class AirDeckClient: ObservableObject {
    @Published private(set) var state: ConnectionState = .disconnected
    @Published private(set) var accessibilityGranted = true
    @Published private(set) var latencyMs: Int?
    @Published private(set) var lastError: String?

    private let settings: SettingsStore
    private let queue = DispatchQueue(label: "com.airdeck.client")
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private var connection: NWConnection?
    private var pingTimer: Timer?

    private var pendingPIN: String?
    private var expectedServerId: String?
    private var activeHost: String?
    private var activePort: UInt16?
    private var activeServerName: String = "Mac"
    private var activeServerId: String?

    init(settings: SettingsStore) {
        self.settings = settings
    }

    var isConnected: Bool {
        if case .connected = state { return true }
        return false
    }

    func connect(to mac: DiscoveredMac) {
        lastError = nil
        pendingPIN = nil
        expectedServerId = mac.serverId
        activeHost = nil
        activePort = nil
        activeServerName = mac.name
        activeServerId = mac.serverId
        openConnection(to: mac.endpoint, displayName: mac.name)
    }

    func connect(to saved: SavedMac) {
        guard let host = saved.lastHost, !host.isEmpty else {
            lastError = "Mac not found on local network."
            return
        }
        connect(host: host, port: saved.lastPort, pin: nil, serverId: saved.id, displayName: saved.name)
    }

    func connect(target: PairingTarget, displayName: String? = nil) {
        connect(
            host: target.host,
            port: target.port,
            pin: target.pin,
            serverId: target.serverId,
            displayName: displayName ?? target.host
        )
    }

    func connect(host: String, port: UInt16, pin: String?, serverId: String?, displayName: String?) {
        lastError = nil
        pendingPIN = pin.map(PairingHelper.normalizePIN).flatMap { $0.isEmpty ? nil : $0 }
        expectedServerId = serverId
        activeHost = host
        activePort = port
        activeServerName = displayName ?? host
        activeServerId = serverId

        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            lastError = "Invalid port number."
            return
        }
        let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host), port: nwPort)
        openConnection(to: endpoint, displayName: activeServerName)
    }

    func submitPIN(_ pin: String) {
        let digits = PairingHelper.normalizePIN(pin)
        guard digits.count == 6 else { return }
        send(.pair(
            deviceId: settings.deviceId,
            deviceName: UIDevice.current.name,
            pin: digits
        ))
    }

    func disconnect() {
        stopPing()
        let current = connection
        connection = nil
        current?.cancel()
        state = .disconnected
        latencyMs = nil
    }

    func forgetCurrentMac() {
        if let sid = activeServerId {
            TokenKeychain.delete(for: sid)
            settings.removeSavedMac(serverId: sid)
        }
        disconnect()
    }

    // MARK: - Input Commands

    func sendMouseMove(dx: Double, dy: Double) {
        guard isConnected else { return }
        send(.mouseMove(dx: dx, dy: dy))
    }

    func sendMouseClick(button: MouseButton, count: Int = 1) {
        guard isConnected else { return }
        send(.mouseClick(button: button, count: count))
    }

    func sendMouseDown(button: MouseButton) {
        guard isConnected else { return }
        send(.mouseDown(button: button))
    }

    func sendMouseUp(button: MouseButton) {
        guard isConnected else { return }
        send(.mouseUp(button: button))
    }

    func sendScroll(dx: Double, dy: Double, phase: AirDeckScrollPhase? = nil) {
        guard isConnected else { return }
        send(.scroll(dx: dx, dy: dy, phase: phase))
    }

    func sendText(_ string: String) {
        guard isConnected, !string.isEmpty else { return }
        send(.text(string: string))
    }

    func sendKey(code: String, modifiers: [KeyModifier] = []) {
        guard isConnected else { return }
        send(.key(code: code, modifiers: modifiers))
    }

    // MARK: - Connection Internals

    private func openConnection(to endpoint: NWEndpoint, displayName: String) {
        disconnect()
        state = .connecting(name: displayName)
        accessibilityGranted = true

        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 15

        let ws = NWProtocolWebSocket.Options()
        ws.autoReplyPing = true

        let params = NWParameters(tls: nil, tcp: tcp)
        params.defaultProtocolStack.applicationProtocols.insert(ws, at: 0)

        let conn = NWConnection(to: endpoint, using: params)
        self.connection = conn

        conn.stateUpdateHandler = { [weak self] nwState in
            Task { @MainActor [weak self] in
                guard let self, self.connection === conn else { return }
                switch nwState {
                case .ready:
                    self.captureRemoteAddress(from: conn)
                    self.receiveNext(on: conn)
                    self.sendInitialAuth()

                case let .waiting(error):
                    self.lastError = "Unable to reach \(displayName): \(error.localizedDescription)"

                case let .failed(error):
                    self.lastError = error.localizedDescription
                    self.disconnect()

                case .cancelled:
                    if self.state != .disconnected {
                        self.state = .disconnected
                    }

                default:
                    break
                }
            }
        }

        conn.start(queue: queue)
    }

    private func captureRemoteAddress(from conn: NWConnection) {
        guard activeHost == nil else { return }
        if case let .hostPort(host, port) = conn.currentPath?.remoteEndpoint {
            var hostString = "\(host)"
            if let percent = hostString.firstIndex(of: "%") {
                hostString = String(hostString[..<percent])
            }
            activeHost = hostString
            activePort = port.rawValue
        }
    }

    private func sendInitialAuth() {
        let deviceName = UIDevice.current.name
        if let pin = pendingPIN {
            pendingPIN = nil
            send(.pair(deviceId: settings.deviceId, deviceName: deviceName, pin: pin))
            return
        }

        let savedToken = expectedServerId.flatMap { TokenKeychain.token(for: $0) }
        send(.hello(deviceId: settings.deviceId, deviceName: deviceName, token: savedToken))
    }

    private func send(_ message: ClientMessage) {
        guard let conn = connection,
              let data = try? encoder.encode(message) else { return }
        let metadata = NWProtocolWebSocket.Metadata(opcode: .text)
        let context = NWConnection.ContentContext(identifier: "airdeck.text", metadata: [metadata])
        conn.send(content: data, contentContext: context, isComplete: true, completion: .contentProcessed { _ in })
    }

    private func receiveNext(on conn: NWConnection) {
        conn.receiveMessage { [weak self] data, context, _, error in
            Task { @MainActor [weak self] in
                guard let self, self.connection === conn else { return }

                if let error {
                    self.lastError = error.localizedDescription
                    self.disconnect()
                    return
                }

                if let wsMeta = context?.protocolMetadata(definition: NWProtocolWebSocket.definition)
                    as? NWProtocolWebSocket.Metadata {
                    switch wsMeta.opcode {
                    case .text:
                        if let data {
                            self.handleServerData(data)
                        }
                    case .close:
                        self.disconnect()
                        return
                    default:
                        break
                    }
                } else if let data, !data.isEmpty {
                    self.handleServerData(data)
                }

                self.receiveNext(on: conn)
            }
        }
    }

    private func handleServerData(_ data: Data) {
        guard let message = try? decoder.decode(ServerMessage.self, from: data) else {
            return
        }

        switch message {
        case let .authRequired(serverId, serverName, _):
            activeServerId = serverId
            activeServerName = serverName

            // If we hadn't known serverId before (e.g. manual IP), try saved Keychain token once!
            if expectedServerId != serverId, let token = TokenKeychain.token(for: serverId) {
                expectedServerId = serverId
                send(.hello(deviceId: settings.deviceId, deviceName: UIDevice.current.name, token: token))
                return
            }

            state = .needsPIN(serverId: serverId, serverName: serverName, errorMessage: nil)

        case let .authError(reason, _):
            let sid = activeServerId ?? ""
            state = .needsPIN(serverId: sid, serverName: activeServerName, errorMessage: reason)

        case let .authOk(serverId, serverName, token, accGranted):
            activeServerId = serverId
            activeServerName = serverName
            accessibilityGranted = accGranted
            lastError = nil
            if let token {
                TokenKeychain.save(token: token, for: serverId)
            }
            settings.recordMac(serverId: serverId, name: serverName, host: activeHost, port: activePort)
            state = .connected(serverId: serverId, serverName: serverName)
            startPing()

        case let .status(accGranted, serverName):
            accessibilityGranted = accGranted
            if case let .connected(sid, _) = state {
                state = .connected(serverId: sid, serverName: serverName)
            }

        case let .pong(ts):
            let rtt = max(0, Int((Date().timeIntervalSince1970 - ts) * 1000))
            latencyMs = rtt
        }
    }

    private func startPing() {
        stopPing()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isConnected else { return }
                self.send(.ping(ts: Date().timeIntervalSince1970))
            }
        }
    }

    private func stopPing() {
        pingTimer?.invalidate()
        pingTimer = nil
    }
}
