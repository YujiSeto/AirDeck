import CryptoKit
import Foundation

public enum WebSocketOpcode: UInt8, Sendable, Equatable {
    case continuation = 0x0
    case text = 0x1
    case binary = 0x2
    case close = 0x8
    case ping = 0x9
    case pong = 0xA
}

public enum WebSocketEvent: Equatable, Sendable {
    case text(String)
    case binary(Data)
    case ping(Data)
    case pong(Data)
    case close(code: UInt16?)
}

public enum WebSocketCodecError: Error, Equatable, Sendable {
    case frameTooLarge
    case protocolViolation(String)
    case invalidUTF8
}

public enum WebSocketHandshake {
    private static let guid = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

    public static func acceptKey(for clientKey: String) -> String {
        let combined = clientKey.trimmingCharacters(in: .whitespacesAndNewlines) + guid
        let digest = Insecure.SHA1.hash(data: Data(combined.utf8))
        return Data(digest).base64EncodedString()
    }
}

public enum WebSocketEncoder {
    public static func encode(
        opcode: WebSocketOpcode,
        payload: Data,
        masked: Bool = false,
        maskKey: [UInt8]? = nil
    ) -> Data {
        var frame = Data()
        frame.append(0x80 | opcode.rawValue)

        let maskBit: UInt8 = masked ? 0x80 : 0x00
        let count = payload.count

        if count < 126 {
            frame.append(maskBit | UInt8(count))
        } else if count <= Int(UInt16.max) {
            frame.append(maskBit | 126)
            var len = UInt16(count).bigEndian
            withUnsafeBytes(of: &len) { frame.append(contentsOf: $0) }
        } else {
            frame.append(maskBit | 127)
            var len = UInt64(count).bigEndian
            withUnsafeBytes(of: &len) { frame.append(contentsOf: $0) }
        }

        if masked {
            let key: [UInt8]
            if let provided = maskKey, provided.count == 4 {
                key = provided
            } else {
                var rng = SystemRandomNumberGenerator()
                key = (0..<4).map { _ in UInt8.random(in: 0...255, using: &rng) }
            }
            frame.append(contentsOf: key)
            var maskedPayload = Data(count: payload.count)
            for i in 0..<payload.count {
                maskedPayload[i] = payload[payload.startIndex + i] ^ key[i % 4]
            }
            frame.append(maskedPayload)
        } else {
            frame.append(payload)
        }

        return frame
    }

    public static func encodeText(_ string: String, masked: Bool = false) -> Data {
        encode(opcode: .text, payload: Data(string.utf8), masked: masked)
    }

    public static func encodePong(_ payload: Data = Data()) -> Data {
        encode(opcode: .pong, payload: payload, masked: false)
    }

    public static func encodePing(_ payload: Data = Data()) -> Data {
        encode(opcode: .ping, payload: payload, masked: false)
    }

    public static func encodeClose(code: UInt16 = 1000) -> Data {
        var bigEndianCode = code.bigEndian
        let payload = withUnsafeBytes(of: &bigEndianCode) { Data($0) }
        return encode(opcode: .close, payload: payload, masked: false)
    }
}

public struct WebSocketDecoder: Sendable {
    public let maxMessageSize: Int
    public let requireMask: Bool

    private var buffer = Data()
    private var fragmentedOpcode: WebSocketOpcode?
    private var fragmentedData = Data()

    public init(maxMessageSize: Int = 1_048_576, requireMask: Bool = true) {
        self.maxMessageSize = maxMessageSize
        self.requireMask = requireMask
    }

    public mutating func append(_ chunk: Data) throws -> [WebSocketEvent] {
        buffer.append(chunk)
        var events: [WebSocketEvent] = []

        while let event = try decodeNext() {
            events.append(event)
        }

        return events
    }

    private mutating func decodeNext() throws -> WebSocketEvent? {
        guard buffer.count >= 2 else { return nil }

        let base = buffer.startIndex
        let byte0 = buffer[base]
        let byte1 = buffer[base + 1]

        let fin = (byte0 & 0x80) != 0
        let rsv = byte0 & 0x70
        if rsv != 0 {
            throw WebSocketCodecError.protocolViolation("Non-zero RSV bits")
        }

        guard let opcode = WebSocketOpcode(rawValue: byte0 & 0x0F) else {
            throw WebSocketCodecError.protocolViolation("Unsupported opcode")
        }

        let isMasked = (byte1 & 0x80) != 0
        if requireMask && !isMasked {
            throw WebSocketCodecError.protocolViolation("Client frames must be masked")
        }

        var offset = 2
        var payloadLength = UInt64(byte1 & 0x7F)

        if payloadLength == 126 {
            guard buffer.count >= offset + 2 else { return nil }
            let hi = UInt64(buffer[base + offset])
            let lo = UInt64(buffer[base + offset + 1])
            payloadLength = (hi << 8) | lo
            offset += 2
        } else if payloadLength == 127 {
            guard buffer.count >= offset + 8 else { return nil }
            var len: UInt64 = 0
            for i in 0..<8 {
                len = (len << 8) | UInt64(buffer[base + offset + i])
            }
            payloadLength = len
            offset += 8
        }

        if payloadLength > UInt64(maxMessageSize) {
            throw WebSocketCodecError.frameTooLarge
        }

        let maskLength = isMasked ? 4 : 0
        let totalLength = offset + maskLength + Int(payloadLength)
        guard buffer.count >= totalLength else { return nil }

        var payload = Data(count: Int(payloadLength))
        if isMasked {
            let maskStart = base + offset
            let m0 = buffer[maskStart]
            let m1 = buffer[maskStart + 1]
            let m2 = buffer[maskStart + 2]
            let m3 = buffer[maskStart + 3]
            let mask = [m0, m1, m2, m3]
            let dataStart = maskStart + 4
            for i in 0..<Int(payloadLength) {
                payload[i] = buffer[dataStart + i] ^ mask[i & 3]
            }
        } else {
            let dataStart = base + offset
            payload = Data(buffer[dataStart..<(dataStart + Int(payloadLength))])
        }

        buffer.removeFirst(totalLength)

        // Control frames cannot be fragmented
        if opcode.rawValue >= 0x8 {
            if !fin || payload.count > 125 {
                throw WebSocketCodecError.protocolViolation("Invalid control frame")
            }
            switch opcode {
            case .ping:
                return .ping(payload)
            case .pong:
                return .pong(payload)
            case .close:
                let code: UInt16?
                if payload.count >= 2 {
                    code = (UInt16(payload[0]) << 8) | UInt16(payload[1])
                } else {
                    code = nil
                }
                return .close(code: code)
            default:
                throw WebSocketCodecError.protocolViolation("Unknown control opcode")
            }
        }

        // Data frames (text, binary, continuation)
        if opcode == .continuation {
            guard let activeOpcode = fragmentedOpcode else {
                throw WebSocketCodecError.protocolViolation("Unexpected continuation frame")
            }
            if fragmentedData.count + payload.count > maxMessageSize {
                throw WebSocketCodecError.frameTooLarge
            }
            fragmentedData.append(payload)
            if fin {
                let complete = fragmentedData
                fragmentedData.removeAll(keepingCapacity: false)
                fragmentedOpcode = nil
                return try makeDataEvent(opcode: activeOpcode, payload: complete)
            }
            return nil
        }

        if fragmentedOpcode != nil {
            throw WebSocketCodecError.protocolViolation("Expected continuation frame")
        }

        if fin {
            return try makeDataEvent(opcode: opcode, payload: payload)
        } else {
            fragmentedOpcode = opcode
            fragmentedData = payload
            return nil
        }
    }

    private func makeDataEvent(opcode: WebSocketOpcode, payload: Data) throws -> WebSocketEvent {
        switch opcode {
        case .text:
            guard let str = String(data: payload, encoding: .utf8) else {
                throw WebSocketCodecError.invalidUTF8
            }
            return .text(str)
        case .binary:
            return .binary(payload)
        default:
            throw WebSocketCodecError.protocolViolation("Invalid data opcode")
        }
    }
}
