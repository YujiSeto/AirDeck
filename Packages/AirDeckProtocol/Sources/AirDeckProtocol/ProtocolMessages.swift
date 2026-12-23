import Foundation

public enum AirDeckConstants {
    public static let serviceType = "_airdeck._tcp"
    public static let defaultPort: UInt16 = 5050
    public static let protocolVersion = 1
    public static let appVersion = "1.2.0"
    public static let githubRepo = "YujiSeto/AirDeck"
    public static let altStoreSourceURL = "https://yujiseto.github.io/AirDeck/apps.json"
    public static let maxFailedPINAttempts = 5
    public static let lockoutDurationSeconds: TimeInterval = 30
}

public enum MouseButton: String, Codable, Sendable, Equatable, CaseIterable {
    case left
    case right
    case middle
}

public enum AirDeckScrollPhase: String, Codable, Sendable, Equatable, CaseIterable {
    case began
    case changed
    case ended
    case momentumBegan
    case momentumChanged
    case momentumEnded
}

public enum KeyModifier: String, Codable, Sendable, Equatable, Hashable, CaseIterable {
    case cmd
    case ctrl
    case opt
    case shift
}

public enum SpecialKey: String, Codable, Sendable, Equatable, CaseIterable {
    // Navigation
    case up
    case down
    case left
    case right
    case home
    case end
    case pageUp
    case pageDown

    // Editing
    case `return` = "return"
    case backspace
    case forwardDelete
    case tab
    case escape
    case space

    // Function keys
    case f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12

    // Media & system keys
    case volumeUp
    case volumeDown
    case mute
    case playPause
    case nextTrack
    case prevTrack
    case brightnessUp
    case brightnessDown
}

public enum ClientMessage: Equatable, Sendable {
    case hello(deviceId: String, deviceName: String, token: String?)
    case pair(deviceId: String, deviceName: String, pin: String)
    case mouseMove(dx: Double, dy: Double)
    case mouseClick(button: MouseButton, count: Int)
    case mouseDown(button: MouseButton)
    case mouseUp(button: MouseButton)
    case scroll(dx: Double, dy: Double, phase: AirDeckScrollPhase? = nil)
    case text(string: String)
    case key(code: String, modifiers: [KeyModifier])
    case ping(ts: Double)
}

extension ClientMessage: Codable {
    private enum CodingKeys: String, CodingKey {
        case t
        case deviceId
        case deviceName
        case token
        case pin
        case dx
        case dy
        case p
        case b
        case c
        case s
        case code
        case m
        case ts
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .t)

        switch type {
        case "hello":
            let deviceId = try container.decode(String.self, forKey: .deviceId)
            let deviceName = try container.decode(String.self, forKey: .deviceName)
            let token = try container.decodeIfPresent(String.self, forKey: .token)
            self = .hello(deviceId: deviceId, deviceName: deviceName, token: token)

        case "pair":
            let deviceId = try container.decode(String.self, forKey: .deviceId)
            let deviceName = try container.decode(String.self, forKey: .deviceName)
            let pin = try container.decode(String.self, forKey: .pin)
            self = .pair(deviceId: deviceId, deviceName: deviceName, pin: pin)

        case "mm":
            let dx = try container.decode(Double.self, forKey: .dx)
            let dy = try container.decode(Double.self, forKey: .dy)
            self = .mouseMove(dx: dx, dy: dy)

        case "mc":
            let button = try container.decodeIfPresent(MouseButton.self, forKey: .b) ?? .left
            let count = try container.decodeIfPresent(Int.self, forKey: .c) ?? 1
            self = .mouseClick(button: button, count: max(1, min(count, 3)))

        case "md":
            let button = try container.decodeIfPresent(MouseButton.self, forKey: .b) ?? .left
            self = .mouseDown(button: button)

        case "mu":
            let button = try container.decodeIfPresent(MouseButton.self, forKey: .b) ?? .left
            self = .mouseUp(button: button)

        case "sc":
            let dx = try container.decodeIfPresent(Double.self, forKey: .dx) ?? 0
            let dy = try container.decodeIfPresent(Double.self, forKey: .dy) ?? 0
            let phase = try container.decodeIfPresent(AirDeckScrollPhase.self, forKey: .p)
            self = .scroll(dx: dx, dy: dy, phase: phase)

        case "tx":
            let s = try container.decode(String.self, forKey: .s)
            self = .text(string: s)

        case "k":
            let code = try container.decode(String.self, forKey: .code)
            let mods = try container.decodeIfPresent([KeyModifier].self, forKey: .m) ?? []
            self = .key(code: code, modifiers: mods)

        case "ping":
            let ts = try container.decodeIfPresent(Double.self, forKey: .ts) ?? 0
            self = .ping(ts: ts)

        default:
            throw DecodingError.dataCorruptedError(
                forKey: .t,
                in: container,
                debugDescription: "Unknown client message type: \(type)"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case let .hello(deviceId, deviceName, token):
            try container.encode("hello", forKey: .t)
            try container.encode(deviceId, forKey: .deviceId)
            try container.encode(deviceName, forKey: .deviceName)
            try container.encodeIfPresent(token, forKey: .token)

        case let .pair(deviceId, deviceName, pin):
            try container.encode("pair", forKey: .t)
            try container.encode(deviceId, forKey: .deviceId)
            try container.encode(deviceName, forKey: .deviceName)
            try container.encode(pin, forKey: .pin)

        case let .mouseMove(dx, dy):
            try container.encode("mm", forKey: .t)
            try container.encode(dx, forKey: .dx)
            try container.encode(dy, forKey: .dy)

        case let .mouseClick(button, count):
            try container.encode("mc", forKey: .t)
            try container.encode(button, forKey: .b)
            if count != 1 {
                try container.encode(count, forKey: .c)
            }

        case let .mouseDown(button):
            try container.encode("md", forKey: .t)
            try container.encode(button, forKey: .b)

        case let .mouseUp(button):
            try container.encode("mu", forKey: .t)
            try container.encode(button, forKey: .b)

        case let .scroll(dx, dy, phase):
            try container.encode("sc", forKey: .t)
            try container.encode(dx, forKey: .dx)
            try container.encode(dy, forKey: .dy)
            try container.encodeIfPresent(phase, forKey: .p)

        case let .text(string):
            try container.encode("tx", forKey: .t)
            try container.encode(string, forKey: .s)

        case let .key(code, modifiers):
            try container.encode("k", forKey: .t)
            try container.encode(code, forKey: .code)
            if !modifiers.isEmpty {
                try container.encode(modifiers, forKey: .m)
            }

        case let .ping(ts):
            try container.encode("ping", forKey: .t)
            try container.encode(ts, forKey: .ts)
        }
    }
}

public enum ServerMessage: Equatable, Sendable {
    case authRequired(serverId: String, serverName: String, protocolVersion: Int)
    case authOk(serverId: String, serverName: String, token: String?, accessibilityGranted: Bool)
    case authError(reason: String, locked: Bool)
    case status(accessibilityGranted: Bool, serverName: String)
    case pong(ts: Double)
}

extension ServerMessage: Codable {
    private enum CodingKeys: String, CodingKey {
        case t
        case serverId
        case serverName
        case protocolVersion
        case token
        case accessibilityGranted
        case reason
        case locked
        case ts
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .t)

        switch type {
        case "authRequired":
            self = .authRequired(
                serverId: try container.decode(String.self, forKey: .serverId),
                serverName: try container.decode(String.self, forKey: .serverName),
                protocolVersion: try container.decodeIfPresent(Int.self, forKey: .protocolVersion) ?? 1
            )

        case "authOk":
            self = .authOk(
                serverId: try container.decode(String.self, forKey: .serverId),
                serverName: try container.decode(String.self, forKey: .serverName),
                token: try container.decodeIfPresent(String.self, forKey: .token),
                accessibilityGranted: try container.decodeIfPresent(Bool.self, forKey: .accessibilityGranted) ?? true
            )

        case "authError":
            self = .authError(
                reason: try container.decode(String.self, forKey: .reason),
                locked: try container.decodeIfPresent(Bool.self, forKey: .locked) ?? false
            )

        case "status":
            self = .status(
                accessibilityGranted: try container.decode(Bool.self, forKey: .accessibilityGranted),
                serverName: try container.decode(String.self, forKey: .serverName)
            )

        case "pong":
            self = .pong(ts: try container.decodeIfPresent(Double.self, forKey: .ts) ?? 0)

        default:
            throw DecodingError.dataCorruptedError(
                forKey: .t,
                in: container,
                debugDescription: "Unknown server message type: \(type)"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case let .authRequired(serverId, serverName, protocolVersion):
            try container.encode("authRequired", forKey: .t)
            try container.encode(serverId, forKey: .serverId)
            try container.encode(serverName, forKey: .serverName)
            try container.encode(protocolVersion, forKey: .protocolVersion)

        case let .authOk(serverId, serverName, token, accessibilityGranted):
            try container.encode("authOk", forKey: .t)
            try container.encode(serverId, forKey: .serverId)
            try container.encode(serverName, forKey: .serverName)
            try container.encodeIfPresent(token, forKey: .token)
            try container.encode(accessibilityGranted, forKey: .accessibilityGranted)

        case let .authError(reason, locked):
            try container.encode("authError", forKey: .t)
            try container.encode(reason, forKey: .reason)
            try container.encode(locked, forKey: .locked)

        case let .status(accessibilityGranted, serverName):
            try container.encode("status", forKey: .t)
            try container.encode(accessibilityGranted, forKey: .accessibilityGranted)
            try container.encode(serverName, forKey: .serverName)

        case let .pong(ts):
            try container.encode("pong", forKey: .t)
            try container.encode(ts, forKey: .ts)
        }
    }
}
