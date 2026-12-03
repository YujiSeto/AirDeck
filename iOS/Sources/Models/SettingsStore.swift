import AirDeckProtocol
import Foundation

@MainActor
final class SettingsStore: ObservableObject {
    private enum Keys {
        static let pointerSpeed = "airdeck.pointerSpeed"
        static let scrollSpeed = "airdeck.scrollSpeed"
        static let naturalScroll = "airdeck.naturalScroll"
        static let tapToClick = "airdeck.tapToClick"
        static let hapticsEnabled = "airdeck.hapticsEnabled"
        static let deviceId = "airdeck.deviceId"
        static let savedMacs = "airdeck.savedMacs"
    }

    @Published var pointerSpeed: Double {
        didSet { UserDefaults.standard.set(pointerSpeed, forKey: Keys.pointerSpeed) }
    }

    @Published var scrollSpeed: Double {
        didSet { UserDefaults.standard.set(scrollSpeed, forKey: Keys.scrollSpeed) }
    }

    @Published var naturalScroll: Bool {
        didSet { UserDefaults.standard.set(naturalScroll, forKey: Keys.naturalScroll) }
    }

    @Published var tapToClick: Bool {
        didSet { UserDefaults.standard.set(tapToClick, forKey: Keys.tapToClick) }
    }

    @Published var hapticsEnabled: Bool {
        didSet { UserDefaults.standard.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    @Published private(set) var savedMacs: [SavedMac]

    let deviceId: String

    init() {
        let defaults = UserDefaults.standard

        let savedSpeed = defaults.object(forKey: Keys.pointerSpeed) as? Double
        self.pointerSpeed = savedSpeed ?? 1.4

        let savedScroll = defaults.object(forKey: Keys.scrollSpeed) as? Double
        self.scrollSpeed = savedScroll ?? 1.3

        let savedNatural = defaults.object(forKey: Keys.naturalScroll) as? Bool
        self.naturalScroll = savedNatural ?? true

        let savedTap = defaults.object(forKey: Keys.tapToClick) as? Bool
        self.tapToClick = savedTap ?? true

        let savedHaptics = defaults.object(forKey: Keys.hapticsEnabled) as? Bool
        self.hapticsEnabled = savedHaptics ?? true

        if let existingId = defaults.string(forKey: Keys.deviceId), !existingId.isEmpty {
            self.deviceId = existingId
        } else {
            let created = UUID().uuidString
            defaults.set(created, forKey: Keys.deviceId)
            self.deviceId = created
        }

        if let data = defaults.data(forKey: Keys.savedMacs),
           let decoded = try? JSONDecoder().decode([SavedMac].self, from: data) {
            self.savedMacs = decoded.sorted { $0.lastConnectedAt > $1.lastConnectedAt }
        } else {
            self.savedMacs = []
        }
    }

    func recordMac(serverId: String, name: String, host: String?, port: UInt16?) {
        let existingHost = savedMacs.first(where: { $0.id == serverId })?.lastHost
        let existingPort = savedMacs.first(where: { $0.id == serverId })?.lastPort
        let updated = SavedMac(
            id: serverId,
            name: name,
            lastHost: host ?? existingHost,
            lastPort: port ?? existingPort ?? AirDeckConstants.defaultPort,
            lastConnectedAt: Date()
        )
        savedMacs.removeAll { $0.id == serverId }
        savedMacs.insert(updated, at: 0)
        persistSavedMacs()
    }

    func removeSavedMac(serverId: String) {
        savedMacs.removeAll { $0.id == serverId }
        persistSavedMacs()
    }

    private func persistSavedMacs() {
        if let data = try? JSONEncoder().encode(savedMacs) {
            UserDefaults.standard.set(data, forKey: Keys.savedMacs)
        }
    }
}
