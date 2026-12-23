import AirDeckProtocol
import Foundation

public final class AirDeckSessionEngine: @unchecked Sendable {
    public let sessionId: String
    private let serverName: String
    private let trustStore: TrustStore
    private let input: InputDispatching
    private let pinProvider: @Sendable () -> String
    private let accessibilityStatusProvider: @Sendable () -> Bool
    private let nowProvider: @Sendable () -> Date

    public private(set) var isAuthenticated = false
    public private(set) var clientInfo: ConnectedClientInfo?

    private var failedAttempts = 0
    private var lockedUntil: Date?

    public init(
        sessionId: String = UUID().uuidString,
        serverName: String,
        trustStore: TrustStore,
        input: InputDispatching,
        pinProvider: @escaping @Sendable () -> String,
        accessibilityStatusProvider: @escaping @Sendable () -> Bool,
        nowProvider: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.sessionId = sessionId
        self.serverName = serverName
        self.trustStore = trustStore
        self.input = input
        self.pinProvider = pinProvider
        self.accessibilityStatusProvider = accessibilityStatusProvider
        self.nowProvider = nowProvider
    }

    public struct HandleResult: Equatable, Sendable {
        public let reply: ServerMessage?
        public let newlyAuthenticated: ConnectedClientInfo?
    }

    public func handle(_ message: ClientMessage) -> HandleResult {
        switch message {
        case let .hello(deviceId, deviceName, token):
            if let token, let trusted = trustStore.verify(deviceId: deviceId, token: token) {
                return authenticate(
                    deviceId: trusted.id,
                    deviceName: deviceName.isEmpty ? trusted.name : deviceName,
                    issuedToken: nil
                )
            }
            return HandleResult(
                reply: .authRequired(
                    serverId: trustStore.serverId,
                    serverName: serverName,
                    protocolVersion: AirDeckConstants.protocolVersion
                ),
                newlyAuthenticated: nil
            )

        case let .pair(deviceId, deviceName, pin):
            let now = nowProvider()
            if let until = lockedUntil, now < until {
                let remaining = max(1, Int(ceil(until.timeIntervalSince(now))))
                return HandleResult(
                    reply: .authError(reason: "Too many attempts. Try again in \(remaining)s.", locked: true),
                    newlyAuthenticated: nil
                )
            }

            let normalized = PairingHelper.normalizePIN(pin)
            if PairingHelper.constantTimeEqual(normalized, pinProvider()) {
                failedAttempts = 0
                lockedUntil = nil
                let (trusted, rawToken) = trustStore.register(deviceId: deviceId, name: deviceName)
                return authenticate(
                    deviceId: trusted.id,
                    deviceName: trusted.name,
                    issuedToken: rawToken
                )
            }

            failedAttempts += 1
            if failedAttempts >= AirDeckConstants.maxFailedPINAttempts {
                lockedUntil = now.addingTimeInterval(AirDeckConstants.lockoutDurationSeconds)
                failedAttempts = 0
                return HandleResult(
                    reply: .authError(reason: "Too many wrong PINs. Locked for 30s.", locked: true),
                    newlyAuthenticated: nil
                )
            }

            return HandleResult(
                reply: .authError(reason: "Incorrect PIN. Try again.", locked: false),
                newlyAuthenticated: nil
            )

        case let .ping(ts):
            return HandleResult(reply: .pong(ts: ts), newlyAuthenticated: nil)

        case let .mouseMove(dx, dy):
            if isAuthenticated { input.moveMouse(dx: dx, dy: dy) }
            return HandleResult(reply: nil, newlyAuthenticated: nil)

        case let .mouseClick(button, count):
            if isAuthenticated { input.clickMouse(button: button, count: count) }
            return HandleResult(reply: nil, newlyAuthenticated: nil)

        case let .mouseDown(button):
            if isAuthenticated { input.mouseDown(button: button) }
            return HandleResult(reply: nil, newlyAuthenticated: nil)

        case let .mouseUp(button):
            if isAuthenticated { input.mouseUp(button: button) }
            return HandleResult(reply: nil, newlyAuthenticated: nil)

        case let .scroll(dx, dy, phase):
            if isAuthenticated { input.scroll(dx: dx, dy: dy, phase: phase) }
            return HandleResult(reply: nil, newlyAuthenticated: nil)

        case let .text(string):
            if isAuthenticated { input.typeText(string) }
            return HandleResult(reply: nil, newlyAuthenticated: nil)

        case let .key(code, modifiers):
            if isAuthenticated { input.pressKey(code: code, modifiers: modifiers) }
            return HandleResult(reply: nil, newlyAuthenticated: nil)
        }
    }

    public func handleDisconnect() -> Bool {
        let wasAuth = isAuthenticated
        isAuthenticated = false
        clientInfo = nil
        if wasAuth {
            input.releaseAllButtons()
        }
        return wasAuth
    }

    private func authenticate(deviceId: String, deviceName: String, issuedToken: String?) -> HandleResult {
        isAuthenticated = true
        let info = ConnectedClientInfo(
            id: sessionId,
            deviceId: deviceId,
            deviceName: deviceName,
            connectedAt: nowProvider()
        )
        clientInfo = info
        let reply = ServerMessage.authOk(
            serverId: trustStore.serverId,
            serverName: serverName,
            token: issuedToken,
            accessibilityGranted: accessibilityStatusProvider()
        )
        return HandleResult(reply: reply, newlyAuthenticated: info)
    }
}
