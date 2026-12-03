import AirDeckProtocol
import Foundation

public struct TrustedDevice: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public let tokenHash: String
    public let pairedAt: Date
    public var lastSeenAt: Date

    public init(id: String, name: String, tokenHash: String, pairedAt: Date, lastSeenAt: Date) {
        self.id = id
        self.name = name
        self.tokenHash = tokenHash
        self.pairedAt = pairedAt
        self.lastSeenAt = lastSeenAt
    }
}

public final class TrustStore: @unchecked Sendable {
    private struct PersistedState: Codable {
        var serverId: String
        var devices: [TrustedDevice]
    }

    private let lock = NSLock()
    private let fileURL: URL?
    private var state: PersistedState

    public init(storageURL: URL? = TrustStore.defaultStorageURL()) {
        self.fileURL = storageURL
        if let url = storageURL,
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(PersistedState.self, from: data) {
            self.state = decoded
        } else {
            self.state = PersistedState(serverId: UUID().uuidString, devices: [])
            saveLocked()
        }
    }

    public static func defaultStorageURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport
            .appendingPathComponent("AirDeck", isDirectory: true)
            .appendingPathComponent("trust-store.json")
    }

    public var serverId: String {
        lock.withLock { state.serverId }
    }

    public var trustedDevices: [TrustedDevice] {
        lock.withLock {
            state.devices.sorted { $0.lastSeenAt > $1.lastSeenAt }
        }
    }

    public func verify(deviceId: String, token: String) -> TrustedDevice? {
        let hash = PairingHelper.sha256Hex(token)
        return lock.withLock {
            guard let index = state.devices.firstIndex(where: { $0.id == deviceId }) else {
                return nil
            }
            guard PairingHelper.constantTimeEqual(state.devices[index].tokenHash, hash) else {
                return nil
            }
            state.devices[index].lastSeenAt = Date()
            saveLocked()
            return state.devices[index]
        }
    }

    public func register(deviceId: String, name: String) -> (device: TrustedDevice, rawToken: String) {
        let rawToken = PairingHelper.generateToken()
        let tokenHash = PairingHelper.sha256Hex(rawToken)
        let now = Date()
        let sanitizedName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "iOS Device" : name
        let device = TrustedDevice(
            id: deviceId,
            name: sanitizedName,
            tokenHash: tokenHash,
            pairedAt: now,
            lastSeenAt: now
        )

        lock.withLock {
            state.devices.removeAll { $0.id == deviceId }
            state.devices.append(device)
            saveLocked()
        }

        return (device, rawToken)
    }

    public func revoke(deviceId: String) {
        lock.withLock {
            state.devices.removeAll { $0.id == deviceId }
            saveLocked()
        }
    }

    public func revokeAll() {
        lock.withLock {
            state.devices.removeAll()
            saveLocked()
        }
    }

    private func saveLocked() {
        guard let url = fileURL else { return }
        let directory = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
