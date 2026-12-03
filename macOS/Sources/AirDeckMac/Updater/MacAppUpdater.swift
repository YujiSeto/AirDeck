import AirDeckProtocol
import AppKit
import CryptoKit
import Foundation

enum MacUpdateState: Equatable {
    case idle
    case checking
    case upToDate
    case available(AvailableUpdate)
    case downloading(progress: Double, version: String)
    case installing(version: String)
    case error(String)
}

@MainActor
final class MacAppUpdater: ObservableObject {
    private enum Keys {
        static let autoUpdate = "airdeck.mac.autoUpdate"
    }

    @Published private(set) var state: MacUpdateState = .idle
    @Published var autoUpdateEnabled: Bool {
        didSet {
            UserDefaults.standard.set(autoUpdateEnabled, forKey: Keys.autoUpdate)
            if autoUpdateEnabled {
                schedulePeriodicChecks()
            } else {
                periodicTimer?.invalidate()
                periodicTimer = nil
            }
        }
    }

    var isClientConnectedProvider: () -> Bool = { false }
    var onReadyToRelaunch: (() -> Void)?

    private var periodicTimer: Timer?
    private var initialCheckTask: Task<Void, Never>?
    private var activeTask: Task<Void, Never>?

    static var currentAppVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            ?? AirDeckConstants.appVersion
    }

    init() {
        let saved = UserDefaults.standard.object(forKey: Keys.autoUpdate) as? Bool
        self.autoUpdateEnabled = saved ?? true
    }

    deinit {
        periodicTimer?.invalidate()
        initialCheckTask?.cancel()
        activeTask?.cancel()
    }

    func startAutomaticChecks() {
        guard autoUpdateEnabled else { return }
        schedulePeriodicChecks()

        initialCheckTask?.cancel()
        initialCheckTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.performCheck(userInitiated: false)
        }
    }

    func checkForUpdates(userInitiated: Bool = true) {
        activeTask?.cancel()
        activeTask = Task { [weak self] in
            await self?.performCheck(userInitiated: userInitiated)
        }
    }

    func installAvailableUpdate() {
        guard case let .available(update) = state else { return }
        activeTask?.cancel()
        activeTask = Task { [weak self] in
            await self?.downloadAndInstall(update)
        }
    }

    func openReleasePage() {
        if case let .available(update) = state {
            NSWorkspace.shared.open(update.release.htmlURL)
        } else if let url = URL(string: "https://github.com/\(AirDeckConstants.githubRepo)/releases/latest") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Private

    private func schedulePeriodicChecks() {
        periodicTimer?.invalidate()
        // Check every 4 hours
        periodicTimer = Timer.scheduledTimer(withTimeInterval: 4 * 60 * 60, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.performCheck(userInitiated: false)
            }
        }
    }

    private func performCheck(userInitiated: Bool) async {
        switch state {
        case .downloading, .installing:
            return
        default:
            break
        }

        if userInitiated {
            state = .checking
        }

        do {
            let result = try await GitHubUpdateChecker.checkForUpdate(
                currentVersion: Self.currentAppVersion
            )
            switch result {
            case .upToDate:
                state = userInitiated ? .upToDate : .idle
                if userInitiated {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                    if case .upToDate = state {
                        state = .idle
                    }
                }

            case let .updateAvailable(update):
                state = .available(update)
                // Auto-install seamlessly in the background only if enabled, app is writable .app, and no iOS client is actively controlling the Mac
                if !userInitiated && autoUpdateEnabled && !isClientConnectedProvider() && canSelfReplaceRunningBundle() {
                    await downloadAndInstall(update)
                }
            }
        } catch {
            if userInitiated {
                state = .error(error.localizedDescription)
            }
        }
    }

    private func downloadAndInstall(_ update: AvailableUpdate) async {
        let versionLabel = "v\(update.latestVersion.description)"

        guard let zipAsset = update.release.macOSZipAsset else {
            NSWorkspace.shared.open(update.release.htmlURL)
            state = .available(update)
            return
        }

        state = .downloading(progress: 0, version: versionLabel)

        let stagingRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("airdeck-update-\(UUID().uuidString)", isDirectory: true)
        let zipURL = stagingRoot.appendingPathComponent("AirDeck-macOS.zip")
        let extractDir = stagingRoot.appendingPathComponent("extracted", isDirectory: true)

        do {
            try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)

            let downloadedTmp = try await downloadFile(from: zipAsset.browserDownloadURL) { [weak self] progress in
                Task { @MainActor [weak self] in
                    self?.state = .downloading(progress: progress, version: versionLabel)
                }
            }
            try FileManager.default.moveItem(at: downloadedTmp, to: zipURL)

            state = .installing(version: versionLabel)

            // Verify SHA-256 checksum against GitHub asset digest or SHA256SUMS.txt
            let expectedHash = try await resolveExpectedSHA256(for: zipAsset, release: update.release)
            if let expectedHash {
                let actualHash = try computeFileSHA256(url: zipURL)
                guard PairingHelper.constantTimeEqual(actualHash, expectedHash) else {
                    try? FileManager.default.removeItem(at: stagingRoot)
                    state = .error("Update checksum mismatch. Download aborted.")
                    return
                }
            }

            // Extract with ditto
            try runCommandSync("/usr/bin/ditto", arguments: ["-x", "-k", zipURL.path, extractDir.path])

            let newAppURL = extractDir.appendingPathComponent("AirDeck.app")
            let newExecURL = newAppURL.appendingPathComponent("Contents/MacOS/AirDeck")
            guard FileManager.default.fileExists(atPath: newExecURL.path) else {
                try? FileManager.default.removeItem(at: stagingRoot)
                state = .error("Downloaded archive is missing AirDeck.app.")
                return
            }

            // Verify ad-hoc / developer code signature integrity
            try runCommandSync("/usr/bin/codesign", arguments: ["--verify", "--deep", "--strict", newAppURL.path])

            guard canSelfReplaceRunningBundle() else {
                // Running from read-only DMG, App Translocation, or CLI binary: open release or reveal extracted app
                NSWorkspace.shared.activateFileViewerSelecting([newAppURL])
                state = .error("Move AirDeck.app to Applications to enable automatic relaunch.")
                return
            }

            let targetAppURL = Bundle.main.bundleURL
            try launchSwapAndRelaunchHelper(
                pid: ProcessInfo.processInfo.processIdentifier,
                stagedAppURL: newAppURL,
                targetAppURL: targetAppURL,
                stagingRoot: stagingRoot
            )

            // Give the helper process a moment to start before shutting down
            try? await Task.sleep(nanoseconds: 150_000_000)
            onReadyToRelaunch?()
        } catch {
            try? FileManager.default.removeItem(at: stagingRoot)
            state = .error("Update failed: \(error.localizedDescription)")
        }
    }

    private func canSelfReplaceRunningBundle() -> Bool {
        let bundleURL = Bundle.main.bundleURL
        guard bundleURL.pathExtension == "app" else { return false }
        let path = bundleURL.path
        if path.contains("/AppTranslocation/") || path.hasPrefix("/Volumes/") {
            return false
        }
        let parent = bundleURL.deletingLastPathComponent().path
        return FileManager.default.isWritableFile(atPath: parent)
    }

    private func resolveExpectedSHA256(
        for asset: GitHubReleaseAsset,
        release: GitHubReleaseInfo
    ) async throws -> String? {
        if let direct = asset.sha256Hex {
            return direct
        }
        guard let sumsAsset = release.checksumsAsset else { return nil }
        var req = URLRequest(url: sumsAsset.browserDownloadURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        req.setValue("AirDeck/\(Self.currentAppVersion)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            return nil
        }
        guard let text = String(data: data, encoding: .utf8) else { return nil }
        return ChecksumParser.parseSHA256Sums(text)[asset.name]
    }

    private func computeFileSHA256(url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 65_536) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func downloadFile(
        from url: URL,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        let delegate = DownloadProgressDelegate(onProgress: onProgress)
        let session = URLSession(configuration: .ephemeral, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 120)
        request.setValue("AirDeck/\(Self.currentAppVersion)", forHTTPHeaderField: "User-Agent")

        return try await delegate.download(request: request, using: session)
    }

    private func runCommandSync(_ launchPath: String, arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            throw NSError(
                domain: "AirDeckUpdater",
                code: Int(process.terminationStatus),
                userInfo: [NSLocalizedDescriptionKey: "\(launchPath) exited with status \(process.terminationStatus)"]
            )
        }
    }

    private func launchSwapAndRelaunchHelper(
        pid: Int32,
        stagedAppURL: URL,
        targetAppURL: URL,
        stagingRoot: URL
    ) throws {
        let scriptURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("airdeck-apply-\(UUID().uuidString).sh")
        let backupPath = targetAppURL.path + ".old-backup"

        let script = """
        #!/bin/sh
        PID=\(pid)
        STAGED=\(shellQuote(stagedAppURL.path))
        TARGET=\(shellQuote(targetAppURL.path))
        BACKUP=\(shellQuote(backupPath))
        STAGING_ROOT=\(shellQuote(stagingRoot.path))
        SELF_SCRIPT=\(shellQuote(scriptURL.path))

        # Wait up to 15s for AirDeck to exit cleanly
        i=0
        while kill -0 "$PID" 2>/dev/null; do
          sleep 0.2
          i=$((i + 1))
          if [ "$i" -ge 75 ]; then
            break
          fi
        done

        rm -rf "$BACKUP"
        if [ -d "$TARGET" ]; then
          mv "$TARGET" "$BACKUP" || exit 1
        fi

        if mv "$STAGED" "$TARGET"; then
          rm -rf "$BACKUP"
          xattr -dr com.apple.quarantine "$TARGET" 2>/dev/null || true
          open "$TARGET"
        else
          # Rollback on failure
          if [ -d "$BACKUP" ]; then
            mv "$BACKUP" "$TARGET"
          fi
        fi

        rm -rf "$STAGING_ROOT" "$SELF_SCRIPT"
        """

        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: scriptURL.path)

        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = [scriptURL.path]
        helper.standardInput = nil
        helper.standardOutput = nil
        helper.standardError = nil
        try helper.run()
    }

    private func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

private final class DownloadProgressDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let onProgress: @Sendable (Double) -> Void
    private var continuation: CheckedContinuation<URL, Error>?

    init(onProgress: @escaping @Sendable (Double) -> Void) {
        self.onProgress = onProgress
    }

    func download(request: URLRequest, using session: URLSession) async throws -> URL {
        try await withCheckedThrowingContinuation { cont in
            self.continuation = cont
            let task = session.downloadTask(with: request)
            task.resume()
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let ratio = min(1.0, max(0.0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
        onProgress(ratio)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        let persistentTmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("airdeck-dl-\(UUID().uuidString).zip")
        do {
            try FileManager.default.moveItem(at: location, to: persistentTmp)
            continuation?.resume(returning: persistentTmp)
        } catch {
            continuation?.resume(throwing: error)
        }
        continuation = nil
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error, let cont = continuation else { return }
        continuation = nil
        cont.resume(throwing: error)
    }
}
