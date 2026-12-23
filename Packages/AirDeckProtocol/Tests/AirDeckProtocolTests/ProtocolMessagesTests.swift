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
            .scroll(dx: -3.0, dy: 24.5, phase: nil),
            .scroll(dx: 0, dy: -12.0, phase: .began),
            .scroll(dx: 0, dy: 0, phase: .ended),
            .scroll(dx: 0, dy: 4.5, phase: .momentumChanged),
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

    @Test func trackpadAccelerationIsFrameRateIndependentAndMonotonic() {
        // Same physical velocity (200 pt/s): 1.6pt over 8ms (120Hz) vs 3.2pt over 16ms (60Hz)
        let fastFrame = TrackpadMath.pointerDelta(dx: 1.6, dy: 0, dt: 0.008, sensitivity: 1.3)
        let slowFrame = TrackpadMath.pointerDelta(dx: 3.2, dy: 0, dt: 0.016, sensitivity: 1.3)
        #expect(abs(fastFrame.dx * 2.0 - slowFrame.dx) < 0.01)

        // Higher velocity yields higher gain per input point
        let slowGain = TrackpadMath.pointerDelta(dx: 0.4, dy: 0, dt: 0.016, sensitivity: 1.3).dx / 0.4
        let fastGain = TrackpadMath.pointerDelta(dx: 12.0, dy: 0, dt: 0.016, sensitivity: 1.3).dx / 12.0
        #expect(fastGain > slowGain * 2.5)

        // Scroll axis-bias suppresses tiny horizontal jitter during vertical scroll
        let vScroll = TrackpadMath.scrollDelta(dx: 0.6, dy: 8.0, scrollSpeed: 1.2, naturalScroll: true)
        #expect(vScroll.dx == 0)
        #expect(vScroll.dy > 0)
    }
}
