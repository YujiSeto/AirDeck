import AirDeckProtocol
import Foundation
import Network

@MainActor
final class BonjourBrowser: ObservableObject {
    @Published private(set) var discoveredMacs: [DiscoveredMac] = []
    @Published private(set) var isSearching = false
    @Published private(set) var localNetworkDenied = false

    private var browser: NWBrowser?
    private let queue = DispatchQueue(label: "com.airdeck.bonjour")

    func start() {
        stop()

        let params = NWParameters()
        params.includePeerToPeer = true

        let descriptor = NWBrowser.Descriptor.bonjourWithTXTRecord(
            type: AirDeckConstants.serviceType,
            domain: "local."
        )
        let nwBrowser = NWBrowser(for: descriptor, using: params)

        nwBrowser.stateUpdateHandler = { [weak self] state in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch state {
                case .ready:
                    self.isSearching = true
                    self.localNetworkDenied = false
                case let .waiting(error):
                    if case let .dns(dnsErr) = error, dnsErr == -65570 {
                        self.localNetworkDenied = true
                    }
                case let .failed(error):
                    self.isSearching = false
                    if case let .posix(code) = error, code == .EPERM {
                        self.localNetworkDenied = true
                    }
                case .cancelled:
                    self.isSearching = false
                default:
                    break
                }
            }
        }

        nwBrowser.browseResultsChangedHandler = { [weak self] results, _ in
            let parsed: [DiscoveredMac] = results.compactMap { result in
                guard case let .service(serviceName, _, _, _) = result.endpoint else {
                    return nil
                }
                var displayName = serviceName
                var serverId: String?

                if case let .bonjour(record) = result.metadata {
                    if let txtName = record["name"], !txtName.isEmpty {
                        displayName = txtName
                    }
                    if let txtId = record["id"], !txtId.isEmpty {
                        serverId = txtId
                    }
                }

                let stableId = serverId ?? serviceName
                return DiscoveredMac(
                    id: stableId,
                    name: displayName,
                    serverId: serverId,
                    endpoint: result.endpoint
                )
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

            Task { @MainActor [weak self] in
                self?.discoveredMacs = parsed
            }
        }

        self.browser = nwBrowser
        nwBrowser.start(queue: queue)
    }

    func stop() {
        browser?.cancel()
        browser = nil
        isSearching = false
    }
}
