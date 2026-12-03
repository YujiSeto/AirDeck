import Foundation

public struct SemanticVersion: Comparable, Equatable, Hashable, Sendable, CustomStringConvertible {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let prerelease: String?

    public init(major: Int, minor: Int, patch: Int, prerelease: String? = nil) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.prerelease = prerelease?.isEmpty == true ? nil : prerelease
    }

    public init?(string: String) {
        var cleaned = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("v") || cleaned.hasPrefix("V") {
            cleaned.removeFirst()
        }
        guard !cleaned.isEmpty else { return nil }

        // Strip optional build metadata (+...)
        if let plusIdx = cleaned.firstIndex(of: "+") {
            cleaned = String(cleaned[..<plusIdx])
        }

        let mainPart: String
        let prePart: String?
        if let dashIdx = cleaned.firstIndex(of: "-") {
            mainPart = String(cleaned[..<dashIdx])
            let pre = String(cleaned[cleaned.index(after: dashIdx)...])
            prePart = pre.isEmpty ? nil : pre
        } else {
            mainPart = cleaned
            prePart = nil
        }

        let parts = mainPart.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty, parts.count <= 3 else { return nil }

        var nums: [Int] = []
        for part in parts {
            guard let n = Int(part), n >= 0 else { return nil }
            nums.append(n)
        }

        self.major = nums[0]
        self.minor = nums.count > 1 ? nums[1] : 0
        self.patch = nums.count > 2 ? nums[2] : 0
        self.prerelease = prePart
    }

    public var description: String {
        let core = "\(major).\(minor).\(patch)"
        if let pre = prerelease {
            return "\(core)-\(pre)"
        }
        return core
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }

        switch (lhs.prerelease, rhs.prerelease) {
        case (nil, nil):
            return false
        case (_?, nil):
            // Prerelease is lower precedence than final release (1.0.0-beta < 1.0.0)
            return true
        case (nil, _?):
            return false
        case let (l?, r?):
            return l.localizedStandardCompare(r) == .orderedAscending
        }
    }
}

public struct GitHubReleaseAsset: Codable, Equatable, Sendable {
    public let name: String
    public let browserDownloadURL: URL
    public let size: Int
    public let digest: String?

    enum CodingKeys: String, CodingKey {
        case name
        case browserDownloadURL = "browser_download_url"
        case size
        case digest
    }

    public init(name: String, browserDownloadURL: URL, size: Int, digest: String? = nil) {
        self.name = name
        self.browserDownloadURL = browserDownloadURL
        self.size = size
        self.digest = digest
    }

    /// Extracts lowercase hex SHA-256 if GitHub returned `"sha256:<hex>"`.
    public var sha256Hex: String? {
        guard let digest else { return nil }
        let lower = digest.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower.hasPrefix("sha256:") {
            let hex = String(lower.dropFirst("sha256:".count))
            return hex.count == 64 ? hex : nil
        }
        return lower.count == 64 ? lower : nil
    }
}

public struct GitHubReleaseInfo: Codable, Equatable, Sendable {
    public let tagName: String
    public let name: String
    public let body: String
    public let htmlURL: URL
    public let publishedAt: String?
    public let prerelease: Bool
    public let draft: Bool
    public let assets: [GitHubReleaseAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlURL = "html_url"
        case publishedAt = "published_at"
        case prerelease
        case draft
        case assets
    }

    public init(
        tagName: String,
        name: String,
        body: String,
        htmlURL: URL,
        publishedAt: String?,
        prerelease: Bool,
        draft: Bool,
        assets: [GitHubReleaseAsset]
    ) {
        self.tagName = tagName
        self.name = name
        self.body = body
        self.htmlURL = htmlURL
        self.publishedAt = publishedAt
        self.prerelease = prerelease
        self.draft = draft
        self.assets = assets
    }

    public var semanticVersion: SemanticVersion? {
        SemanticVersion(string: tagName)
    }

    public var macOSZipAsset: GitHubReleaseAsset? {
        assets.first { $0.name == "AirDeck-macOS.zip" }
            ?? assets.first { $0.name.lowercased().hasSuffix(".zip") && $0.name.lowercased().contains("macos") }
    }

    public var macOSDmgAsset: GitHubReleaseAsset? {
        assets.first { $0.name == "AirDeck-macOS.dmg" }
            ?? assets.first { $0.name.lowercased().hasSuffix(".dmg") }
    }

    public var iOSIpaAsset: GitHubReleaseAsset? {
        assets.first { $0.name == "AirDeck-iOS-unsigned.ipa" }
            ?? assets.first { $0.name.lowercased().hasSuffix(".ipa") }
    }

    public var checksumsAsset: GitHubReleaseAsset? {
        assets.first { $0.name == "SHA256SUMS.txt" }
    }
}

public struct AvailableUpdate: Equatable, Sendable {
    public let currentVersion: SemanticVersion
    public let latestVersion: SemanticVersion
    public let release: GitHubReleaseInfo

    public init(currentVersion: SemanticVersion, latestVersion: SemanticVersion, release: GitHubReleaseInfo) {
        self.currentVersion = currentVersion
        self.latestVersion = latestVersion
        self.release = release
    }
}

public enum UpdateCheckResult: Equatable, Sendable {
    case upToDate(current: SemanticVersion)
    case updateAvailable(AvailableUpdate)
}

public enum UpdateCheckError: Error, LocalizedError, Sendable {
    case invalidURL
    case invalidVersion(String)
    case httpStatus(Int)
    case decodingFailed

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid update URL."
        case let .invalidVersion(ver):
            return "Unrecognized release version: \(ver)"
        case let .httpStatus(code):
            return "GitHub returned HTTP \(code)."
        case .decodingFailed:
            return "Could not parse GitHub release metadata."
        }
    }
}

public enum ChecksumParser {
    /// Parses standard `shasum -a 256` output (`<64-hex>  <filename>`) into `[filename: lowercaseHex]`.
    public static func parseSHA256Sums(_ text: String) -> [String: String] {
        var result: [String: String] = [:]
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            let parts = line.split(maxSplits: 1, whereSeparator: \.isWhitespace)
            guard parts.count == 2 else { continue }
            let hash = String(parts[0]).lowercased()
            var filename = String(parts[1]).trimmingCharacters(in: .whitespaces)
            if filename.hasPrefix("*") {
                filename.removeFirst()
            }
            if hash.count == 64 {
                result[filename] = hash
            }
        }
        return result
    }
}

public enum GitHubUpdateChecker {
    public static func evaluate(
        currentVersionString: String,
        release: GitHubReleaseInfo
    ) throws -> UpdateCheckResult {
        guard let current = SemanticVersion(string: currentVersionString) else {
            throw UpdateCheckError.invalidVersion(currentVersionString)
        }
        guard let latest = release.semanticVersion else {
            throw UpdateCheckError.invalidVersion(release.tagName)
        }

        if !release.draft && !release.prerelease && latest > current {
            return .updateAvailable(AvailableUpdate(
                currentVersion: current,
                latestVersion: latest,
                release: release
            ))
        }
        return .upToDate(current: current)
    }

    public static func checkForUpdate(
        currentVersion: String,
        repo: String = AirDeckConstants.githubRepo,
        session: URLSession = .shared
    ) async throws -> UpdateCheckResult {
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else {
            throw UpdateCheckError.invalidURL
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("AirDeck/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw UpdateCheckError.httpStatus(http.statusCode)
        }

        let release: GitHubReleaseInfo
        do {
            release = try JSONDecoder().decode(GitHubReleaseInfo.self, from: data)
        } catch {
            throw UpdateCheckError.decodingFailed
        }

        return try evaluate(currentVersionString: currentVersion, release: release)
    }
}
