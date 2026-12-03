import AirDeckProtocol
import Foundation
import Network

public struct AirDeckServerSnapshot: Equatable, Sendable {
    public let isRunning: Bool
    public let port: UInt16
    public let pin: String
    public let connectedClients: [ConnectedClientInfo]
    public let trustedDevices: [TrustedDevice]
    public let lastError: String?

    public init(
        isRunning: Bool,
        port: UInt16,
        pin: String,
        connectedClients: [ConnectedClientInfo],
        trustedDevices: [TrustedDevice],
        lastError: String?
    ) {
        self.isRunning = isRunning
        self.port = port
        self.pin = pin
        self.connectedClients = connectedClients
        self.trustedDevices = trustedDevices
        self.lastError = lastError
    }
}

public final class AirDeckServer: @unchecked Sendable {
    public let serverName: String
    public let trustStore: TrustStore
    public let input: InputDispatching
    public let accessibilityStatusProvider: @Sendable () -> Bool
    public let advertiseBonjour: Bool

    public var onStateChange: (@Sendable (AirDeckServerSnapshot) -> Void)?

    private let queue = DispatchQueue(label: "com.airdeck.server")
    private let pinLock = NSLock()
    private var listener: NWListener?
    private var sessions: [String: ClientSession] = [:]

    private var _isRunning = false
    private var _port: UInt16 = 0
    private var _currentPIN: String
    private var _lastError: String?

    public init(
        serverName: String = NetworkAddress.hostDisplayName(),
        trustStore: TrustStore = TrustStore(),
        input: InputDispatching = CGEventInputInjector(),
        advertiseBonjour: Bool = true,
        initialPIN: String = PairingHelper.generatePIN(),
        accessibilityStatusProvider: @escaping @Sendable () -> Bool = { AccessibilityHelper.isTrusted() }
    ) {
        self.serverName = serverName
        self.trustStore = trustStore
        self.input = input
        self.advertiseBonjour = advertiseBonjour
        self._currentPIN = initialPIN
        self.accessibilityStatusProvider = accessibilityStatusProvider
    }

    public var currentPIN: String {
        pinLock.withLock { _currentPIN }
    }

    public var boundPort: UInt16 {
        queue.sync { _port }
    }

    public func snapshot() -> AirDeckServerSnapshot {
        queue.sync { makeSnapshotLocked() }
    }

    public func start(preferredPort: UInt16? = AirDeckConstants.defaultPort) {
        queue.async { [self] in
            stopLocked()
            startListenerLocked(port: preferredPort, allowEphemeralFallback: preferredPort != nil)
        }
    }

    public func stop() {
        queue.async { [self] in
            stopLocked()
            notifyLocked()
        }
    }

    @discardableResult
    public func regeneratePIN() -> String {
        let newPIN = PairingHelper.generatePIN()
        pinLock.withLock { _currentPIN = newPIN }
        queue.async { [self] in
            notifyLocked()
        }
        return newPIN
    }

    public func broadcastAccessibilityStatus(_ granted: Bool) {
        queue.async { [self] in
            let msg = ServerMessage.status(accessibilityGranted: granted, serverName: serverName)
            for session in sessions.values where session.isAuthenticated {
                session.sendServerMessage(msg)
            }
        }
    }

    public func disconnectClient(sessionId: String) {
        queue.async { [self] in
            sessions[sessionId]?.disconnect()
        }
    }

    public func revokeTrustedDevice(deviceId: String) {
        queue.async { [self] in
            trustStore.revoke(deviceId: deviceId)
            for session in sessions.values where session.clientInfo?.deviceId == deviceId {
                session.disconnect()
            }
            notifyLocked()
        }
    }

    // MARK: - Internal callbacks from ClientSession

    func handleHTTPGet(path: String) -> HTTPResponse {
        switch path {
        case "/", "/index.html":
            return .ok(
                contentType: "text/html; charset=utf-8",
                body: Data(WebClientAssets.indexHTML.utf8),
                cacheControl: "no-store"
            )
        case "/manifest.webmanifest":
            return .ok(
                contentType: "application/manifest+json; charset=utf-8",
                body: Data(WebClientAssets.manifestJSON.utf8),
                cacheControl: "public, max-age=3600"
            )
        case "/icon.svg":
            return .ok(
                contentType: "image/svg+xml",
                body: Data(WebClientAssets.iconSVG.utf8),
                cacheControl: "public, max-age=86400"
            )
        case "/health":
            let payload: [String: Any] = [
                "app": "AirDeck",
                "version": AirDeckConstants.appVersion,
                "protocolVersion": AirDeckConstants.protocolVersion,
                "serverId": trustStore.serverId,
                "name": serverName,
                "accessibilityGranted": accessibilityStatusProvider()
            ]
            let data = (try? JSONSerialization.data(withJSONObject: payload)) ?? Data("{}".utf8)
            return .ok(contentType: "application/json; charset=utf-8", body: data, cacheControl: "no-store")
        default:
            return .notFound()
        }
    }

    func sessionAuthenticated(_ session: ClientSession, info: ConnectedClientInfo) {
        // Called on `queue`
        notifyLocked()
    }

    func sessionClosed(sessionId: String, wasAuthenticated: Bool) {
        queue.async { [self] in
            sessions.removeValue(forKey: sessionId)
            if wasAuthenticated {
                input.releaseAllButtons()
            }
            notifyLocked()
        }
    }

    // MARK: - Private listener management

    private func startListenerLocked(port: UInt16?, allowEphemeralFallback: Bool) {
        let tcpOptions = NWProtocolTCP.Options()
        tcpOptions.noDelay = true
        tcpOptions.enableKeepalive = true
        tcpOptions.keepaliveIdle = 15

        let parameters = NWParameters(tls: nil, tcp: tcpOptions)
        parameters.allowLocalEndpointReuse = true

        do {
            let nwPort = port.flatMap { NWEndpoint.Port(rawValue: $0) }
            let newListener = try NWListener(using: parameters, on: nwPort ?? .any)

            if advertiseBonjour {
                let txt = NWTXTRecord([
                    "v": "\(AirDeckConstants.protocolVersion)",
                    "id": trustStore.serverId,
                    "name": serverName
                ])
                newListener.service = NWListener.Service(
                    name: serverName,
                    type: AirDeckConstants.serviceType,
                    txtRecord: txt
                )
            }

            newListener.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .ready:
                    self._isRunning = true
                    self._port = newListener.port?.rawValue ?? port ?? 0
                    self._lastError = nil
                    self.notifyLocked()

                case let .failed(error):
                    if allowEphemeralFallback && port != nil {
                        newListener.cancel()
                        self.startListenerLocked(port: nil, allowEphemeralFallback: false)
                    } else {
                        self._isRunning = false
                        self._lastError = error.localizedDescription
                        self.notifyLocked()
                    }

                case .cancelled:
                    self._isRunning = false
                    self.notifyLocked()

                default:
                    break
                }
            }

            newListener.newConnectionHandler = { [weak self] connection in
                guard let self else { return }
                let session = ClientSession(connection: connection, queue: self.queue, server: self)
                self.sessions[session.sessionId] = session
                session.start()
            }

            listener = newListener
            newListener.start(queue: queue)
        } catch {
            if allowEphemeralFallback && port != nil {
                startListenerLocked(port: nil, allowEphemeralFallback: false)
            } else {
                _isRunning = false
                _lastError = error.localizedDescription
                notifyLocked()
            }
        }
    }

    private func stopLocked() {
        listener?.cancel()
        listener = nil
        for session in sessions.values {
            session.disconnect()
        }
        sessions.removeAll()
        input.releaseAllButtons()
        _isRunning = false
        _port = 0
    }

    private func makeSnapshotLocked() -> AirDeckServerSnapshot {
        let active = sessions.values
            .compactMap(\.clientInfo)
            .sorted { $0.connectedAt < $1.connectedAt }
        return AirDeckServerSnapshot(
            isRunning: _isRunning,
            port: _port,
            pin: pinLock.withLock { _currentPIN },
            connectedClients: active,
            trustedDevices: trustStore.trustedDevices,
            lastError: _lastError
        )
    }

    private func notifyLocked() {
        let snap = makeSnapshotLocked()
        onStateChange?(snap)
    }
}
