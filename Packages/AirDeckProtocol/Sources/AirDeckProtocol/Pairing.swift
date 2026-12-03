import CryptoKit
import Foundation

public struct PairingTarget: Equatable, Sendable {
    public let host: String
    public let port: UInt16
    public let pin: String?
    public let serverId: String?

    public init(host: String, port: UInt16, pin: String? = nil, serverId: String? = nil) {
        self.host = host
        self.port = port
        self.pin = pin
        self.serverId = serverId
    }
}

public enum PairingHelper {
    public static func generatePIN() -> String {
        var rng = SystemRandomNumberGenerator()
        let number = UInt32.random(in: 0..<1_000_000, using: &rng)
        return String(format: "%06u", number)
    }

    public static func formatPIN(_ pin: String) -> String {
        let digits = normalizePIN(pin)
        guard digits.count == 6 else { return digits }
        let idx = digits.index(digits.startIndex, offsetBy: 3)
        return "\(digits[..<idx]) \(digits[idx...])"
    }

    public static func normalizePIN(_ raw: String) -> String {
        String(raw.filter(\.isNumber))
    }

    public static func generateToken() -> String {
        var rng = SystemRandomNumberGenerator()
        var bytes = [UInt8](repeating: 0, count: 32)
        for i in bytes.indices {
            bytes[i] = UInt8.random(in: 0...255, using: &rng)
        }
        return Data(bytes)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    public static func sha256Hex(_ value: String) -> String {
        let digest = SHA256.hash(data: Data(value.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public static func constantTimeEqual(_ lhs: String, _ rhs: String) -> Bool {
        let a = Array(lhs.utf8)
        let b = Array(rhs.utf8)
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for i in a.indices {
            diff |= a[i] ^ b[i]
        }
        return diff == 0
    }

    public static func buildPairingURL(host: String, port: UInt16, pin: String, serverId: String) -> String {
        let formattedHost = host.contains(":") ? "[\(host)]" : host
        var fragmentParts = ["pin=\(normalizePIN(pin))"]
        if !serverId.isEmpty {
            let encodedSid = serverId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? serverId
            fragmentParts.append("sid=\(encodedSid)")
        }
        return "http://\(formattedHost):\(port)/#\(fragmentParts.joined(separator: "&"))"
    }

    public static func parsePairingURL(_ raw: String) -> PairingTarget? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let candidate: String
        if trimmed.contains("://") {
            candidate = trimmed
        } else {
            candidate = "http://\(trimmed)"
        }

        guard let components = URLComponents(string: candidate),
              let host = components.host,
              !host.isEmpty else {
            return nil
        }

        let port: UInt16
        if let parsedPort = components.port, parsedPort > 0, parsedPort <= Int(UInt16.max) {
            port = UInt16(parsedPort)
        } else {
            port = AirDeckConstants.defaultPort
        }

        var params: [String: String] = [:]

        if let queryItems = components.queryItems {
            for item in queryItems {
                if let value = item.value {
                    params[item.name] = value
                }
            }
        }

        if let fragment = components.fragment, !fragment.isEmpty {
            let fragmentComponents = URLComponents(string: "http://example.invalid/?\(fragment)")
            for item in fragmentComponents?.queryItems ?? [] {
                if let value = item.value {
                    params[item.name] = value
                }
            }
        }

        let pin = params["pin"].map(normalizePIN).flatMap { $0.isEmpty ? nil : $0 }
        let serverId = params["sid"].flatMap { $0.isEmpty ? nil : $0 }

        return PairingTarget(host: host, port: port, pin: pin, serverId: serverId)
    }
}
