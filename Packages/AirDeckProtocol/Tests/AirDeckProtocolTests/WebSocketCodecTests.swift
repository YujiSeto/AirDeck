import Foundation
import Testing
@testable import AirDeckProtocol

@Suite("WebSocketCodec")
struct WebSocketCodecTests {
    @Test func rfc6455HandshakeAcceptKey() {
        let accept = WebSocketHandshake.acceptKey(for: "dGhlIHNhbXBsZSBub25jZQ==")
        #expect(accept == "s3pPLMBiTxaQ9kYGzzhZRbK+xOo=")
    }

    @Test func httpParserUpgradeRequest() {
        let rawText = [
            "GET /ws HTTP/1.1",
            "Host: 192.168.1.10:5050",
            "Upgrade: websocket",
            "Connection: keep-alive, Upgrade",
            "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==",
            "Sec-WebSocket-Version: 13",
            "",
            "EXTRA"
        ].joined(separator: "\r\n")
        let raw = Data(rawText.utf8)

        guard case let .parsed(req, remaining) = HTTPParser.parse(raw) else {
            Issue.record("Expected parsed request")
            return
        }
        #expect(req.method == "GET")
        #expect(req.path == "/ws")
        #expect(req.isWebSocketUpgrade)
        #expect(String(data: remaining, encoding: .utf8) == "EXTRA")
    }

    @Test func maskedFramesCoalescedAndByteByByte() throws {
        let f1 = WebSocketEncoder.encodeText(#"{"t":"mm","dx":1,"dy":2}"#, masked: true)
        let longText = String(repeating: "a", count: 500)
        let f2 = WebSocketEncoder.encodeText(longText, masked: true)
        let f3 = WebSocketEncoder.encode(opcode: .ping, payload: Data("hi".utf8), masked: true)
        let f4 = WebSocketEncoder.encode(opcode: .close, payload: Data([0x03, 0xE8]), masked: true)

        var combined = Data()
        combined.append(f1)
        combined.append(f2)
        combined.append(f3)
        combined.append(f4)

        var decoder1 = WebSocketDecoder(requireMask: true)
        let events1 = try decoder1.append(combined)
        #expect(events1 == [
            .text(#"{"t":"mm","dx":1,"dy":2}"#),
            .text(longText),
            .ping(Data("hi".utf8)),
            .close(code: 1000)
        ])

        var decoder2 = WebSocketDecoder(requireMask: true)
        var events2: [WebSocketEvent] = []
        for byte in combined {
            events2.append(contentsOf: try decoder2.append(Data([byte])))
        }
        #expect(events2 == events1)
    }

    @Test func fragmentedMessageReassembly() throws {
        let mask: [UInt8] = [0x11, 0x22, 0x33, 0x44]
        func makeFrame(fin: Bool, opcode: UInt8, text: String) -> Data {
            var d = Data()
            d.append((fin ? 0x80 : 0x00) | opcode)
            let bytes = Array(text.utf8)
            d.append(0x80 | UInt8(bytes.count))
            d.append(contentsOf: mask)
            for (i, b) in bytes.enumerated() {
                d.append(b ^ mask[i % 4])
            }
            return d
        }

        var decoder = WebSocketDecoder(requireMask: true)
        let e1 = try decoder.append(makeFrame(fin: false, opcode: 0x1, text: "Hel"))
        #expect(e1.isEmpty)
        let e2 = try decoder.append(makeFrame(fin: true, opcode: 0x0, text: "lo"))
        #expect(e2 == [.text("Hello")])
    }

    @Test func rejectsUnmaskedClientFrameWhenRequired() {
        let unmasked = WebSocketEncoder.encodeText("hello", masked: false)
        var decoder = WebSocketDecoder(requireMask: true)
        #expect(throws: WebSocketCodecError.self) {
            _ = try decoder.append(unmasked)
        }
    }
}
