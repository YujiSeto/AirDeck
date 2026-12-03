import Foundation
import Testing
@testable import AirDeckProtocol

@Suite("UpdateChecker")
struct UpdateCheckerTests {
    @Test func semanticVersionParsingAndOrdering() {
        let v100 = SemanticVersion(string: "v1.0.0")
        let v101 = SemanticVersion(string: "1.0.1")
        let v120 = SemanticVersion(string: "1.2.0")
        let v1100 = SemanticVersion(string: "v1.10.0")
        let v200Beta = SemanticVersion(string: "2.0.0-beta.1")
        let v200 = SemanticVersion(string: "2.0.0")

        #expect(v100 != nil)
        #expect(v101 != nil)
        #expect(v120 != nil)
        #expect(v1100 != nil)
        #expect(v200Beta != nil)
        #expect(v200 != nil)

        #expect(v100! < v101!)
        #expect(v101! < v120!)
        #expect(v120! < v1100!)
        #expect(v1100! < v200Beta!)
        #expect(v200Beta! < v200!)
        #expect(SemanticVersion(string: "not-a-version") == nil)
    }

    @Test func evaluatesGitHubReleasePayload() throws {
        let json = """
        {
          "tag_name": "v1.2.0",
          "name": "AirDeck v1.2.0",
          "body": "Auto-update support!",
          "html_url": "https://github.com/YujiSeto/AirDeck/releases/tag/v1.2.0",
          "published_at": "2026-12-04T00:00:00Z",
          "prerelease": false,
          "draft": false,
          "assets": [
            {
              "name": "AirDeck-macOS.zip",
              "browser_download_url": "https://github.com/YujiSeto/AirDeck/releases/download/v1.2.0/AirDeck-macOS.zip",
              "size": 1700000,
              "digest": "sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
            },
            {
              "name": "AirDeck-iOS-unsigned.ipa",
              "browser_download_url": "https://github.com/YujiSeto/AirDeck/releases/download/v1.2.0/AirDeck-iOS-unsigned.ipa",
              "size": 1600000
            }
          ]
        }
        """

        let release = try JSONDecoder().decode(GitHubReleaseInfo.self, from: Data(json.utf8))
        #expect(release.macOSZipAsset?.name == "AirDeck-macOS.zip")
        #expect(release.macOSZipAsset?.sha256Hex == "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")
        #expect(release.iOSIpaAsset?.name == "AirDeck-iOS-unsigned.ipa")

        let res1 = try GitHubUpdateChecker.evaluate(currentVersionString: "1.1.0", release: release)
        guard case let .updateAvailable(update) = res1 else {
            Issue.record("Expected updateAvailable")
            return
        }
        #expect(update.latestVersion.description == "1.2.0")

        let res2 = try GitHubUpdateChecker.evaluate(currentVersionString: "1.2.0", release: release)
        #expect(res2 == .upToDate(current: SemanticVersion(major: 1, minor: 2, patch: 0)))
    }

    @Test func parsesSHA256SumsFile() {
        let h1 = String(repeating: "a", count: 64)
        let h2 = String(repeating: "b", count: 64)
        let text = """
        \(h1)  AirDeck-macOS.zip
        \(h2) *AirDeck-iOS-unsigned.ipa
        """
        let map = ChecksumParser.parseSHA256Sums(text)
        #expect(map["AirDeck-macOS.zip"] == h1)
        #expect(map["AirDeck-iOS-unsigned.ipa"] == h2)
    }
}
