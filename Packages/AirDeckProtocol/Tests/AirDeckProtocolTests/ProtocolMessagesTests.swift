import Foundation
import Testing
@testable import AirDeckProtocol

@Suite("ProtocolMessages")
struct ProtocolMessagesTests {
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    @Test func clientMessageRoundTrip() throws {
        let messages: [ClientMessage] = [
            .hello(deviceId: "dev-1", deviceName: "Yuji's iPhone", token: "abc123"),
            .hello(deviceId: "dev-2", deviceName: "iPad", token: nil),
            .pair(deviceId: "dev-1", deviceName: "Yuji's iPhone", pin: "482910"),
            .mouseMove(dx: 12.5, dy: -4.25),
            .mouseClick(button: .left, count: 1),
            .mouseClick(button: .right, count: 2),
            .mouseDown(button: .left),
            .mouseUp(button: .middle),
            .scroll(dx: -3.0, dy: 24.5),
            .text(string: "Olá, AirDeck 🚀"),
            .key(code: "c", modifiers: [.cmd]),
            .key(code: SpecialKey.volumeUp.rawValue, modifiers: []),
            .ping(ts: 1700000000.123)
        ]

        for message in messages {
            let data = try encoder.encode(message)
            let decoded = try decoder.decode(ClientMessage.self, from: data)
            #expect(decoded == message)
        }
    }

    @Test func serverMessageRoundTrip() throws {
        let messages: [ServerMessage] = [
            .authRequired(serverId: "srv-1", serverName: "MacBook Pro", protocolVersion: 1),
            .authOk(serverId: "srv-1", serverName: "MacBook Pro", token: "tok-xyz", accessibilityGranted: true),
            .authOk(serverId: "srv-1", serverName: "MacBook Pro", token: nil, accessibilityGranted: false),
            .authError(reason: "Invalid PIN", locked: false),
            .authError(reason: "Too many attempts", locked: true),
            .status(accessibilityGranted: true, serverName: "MacBook Pro"),
            .pong(ts: 42.5)
        ]

        for message in messages {
            let data = try encoder.encode(message)
            let decoded = try decoder.decode(ServerMessage.self, from: data)
            #expect(decoded == message)
        }
    }

    @Test func unknownMessageFails() {
        let json = Data(#"{"t":"unknown"}"#.utf8)
        #expect(throws: Error.self) {
            _ = try decoder.decode(ClientMessage.self, from: json)
        }
        #expect(throws: Error.self) {
            _ = try decoder.decode(ServerMessage.self, from: json)
        }
    }
}
