import Testing
@testable import AirDeckProtocol

@Suite("Pairing")
struct PairingTests {
    @Test func pinGenerationAndFormatting() {
        let pin = PairingHelper.generatePIN()
        #expect(pin.count == 6)
        let allDigits = pin.allSatisfy(\.isNumber)
        #expect(allDigits)
        #expect(PairingHelper.formatPIN("048291") == "048 291")
        #expect(PairingHelper.normalizePIN("048 291") == "048291")
    }

    @Test func tokenAndHashing() {
        let t1 = PairingHelper.generateToken()
        let t2 = PairingHelper.generateToken()
        #expect(t1 != t2)
        #expect(t1.count >= 40)

        let h1 = PairingHelper.sha256Hex(t1)
        let h2 = PairingHelper.sha256Hex(t1)
        #expect(h1.count == 64)
        #expect(PairingHelper.constantTimeEqual(h1, h2))
        #expect(!PairingHelper.constantTimeEqual(h1, PairingHelper.sha256Hex(t2)))
    }

    @Test func pairingURLRoundTripAndVariants() {
        let url = PairingHelper.buildPairingURL(
            host: "192.168.1.42",
            port: 5050,
            pin: "123456",
            serverId: "server-uuid-1"
        )
        #expect(url == "http://192.168.1.42:5050/#pin=123456&sid=server-uuid-1")

        let parsed = PairingHelper.parsePairingURL(url)
        #expect(
            parsed == PairingTarget(host: "192.168.1.42", port: 5050, pin: "123456", serverId: "server-uuid-1")
        )

        let parsedQuery = PairingHelper.parsePairingURL("airdeck://mac.local:5055/?pin=999888")
        #expect(
            parsedQuery == PairingTarget(host: "mac.local", port: 5055, pin: "999888", serverId: nil)
        )

        let parsedHost = PairingHelper.parsePairingURL("10.0.0.12")
        #expect(
            parsedHost == PairingTarget(host: "10.0.0.12", port: AirDeckConstants.defaultPort, pin: nil, serverId: nil)
        )

        #expect(PairingHelper.parsePairingURL("   ") == nil)
    }
}
