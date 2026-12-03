import Foundation
import Network

struct DiscoveredMac: Identifiable, Hashable {
    let id: String
    let name: String
    let serverId: String?
    let endpoint: NWEndpoint

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: DiscoveredMac, rhs: DiscoveredMac) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name && lhs.serverId == rhs.serverId
    }
}

struct SavedMac: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var lastHost: String?
    var lastPort: UInt16
    var lastConnectedAt: Date
}
