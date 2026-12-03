import AirDeckProtocol
import Foundation

@MainActor
final class UpdateManager: ObservableObject {
    @Published private(set) var availableUpdate: AvailableUpdate?
    @Published private(set) var isChecking = false
    @Published private(set) var statusMessage: String?

    private var hasPerformedInitialCheck = false

    static var currentAppVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            ?? AirDeckConstants.appVersion
    }

    var altStoreAddSourceURL: URL? {
        URL(string: "altstore://source?url=\(AirDeckConstants.altStoreSourceURL)")
    }

    var sideStoreAddSourceURL: URL? {
        URL(string: "sidestore://source?url=\(AirDeckConstants.altStoreSourceURL)")
    }

    func checkOnLaunchIfNeeded() {
        guard !hasPerformedInitialCheck else { return }
        hasPerformedInitialCheck = true
        Task {
            await checkForUpdates(userInitiated: false)
        }
    }

    func checkForUpdates(userInitiated: Bool) async {
        guard !isChecking else { return }
        isChecking = true
        if userInitiated {
            statusMessage = nil
        }

        defer { isChecking = false }

        do {
            let result = try await GitHubUpdateChecker.checkForUpdate(
                currentVersion: Self.currentAppVersion
            )
            switch result {
            case .upToDate:
                availableUpdate = nil
                if userInitiated {
                    statusMessage = "You're up to date (v\(Self.currentAppVersion))."
                }

            case let .updateAvailable(update):
                availableUpdate = update
                statusMessage = "AirDeck v\(update.latestVersion.description) is available."
            }
        } catch {
            if userInitiated {
                statusMessage = error.localizedDescription
            }
        }
    }
}
