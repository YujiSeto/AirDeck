import Foundation

public struct HTTPRequest: Equatable, Sendable {
    public let method: String
    public let target: String
    public let path: String
    public let version: String
    public let headers: [String: String]

    public var isWebSocketUpgrade: Bool {
        let upgrade = headers["upgrade"]?.lowercased() ?? ""
        let connection = headers["connection"]?.lowercased() ?? ""
        return upgrade == "websocket" && connection.contains("upgrade") && headers["sec-websocket-key"] != nil
    }

    public init(method: String, target: String, path: String, version: String, headers: [String: String]) {
        self.method = method
        self.target = target
        self.path = path
        self.version = version
        self.headers = headers
    }
}

public enum HTTPParseResult: Equatable, Sendable {
    case incomplete
    case parsed(HTTPRequest, remaining: Data)
    case invalid
}

public enum HTTPParser {
    public static let maxHeaderBytes = 16_384
    private static let separator = Data("\r\n\r\n".utf8)

    public static func parse(_ buffer: Data) -> HTTPParseResult {
        guard let range = buffer.range(of: separator) else {
            return buffer.count > maxHeaderBytes ? .invalid : .incomplete
        }

        let headerData = buffer.subdata(in: 0..<range.lowerBound)
        guard headerData.count <= maxHeaderBytes,
              let headerText = String(data: headerData, encoding: .utf8) else {
            return .invalid
        }

        let lines = headerText.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return .invalid }

        let parts = requestLine.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count == 3 else { return .invalid }

        let method = String(parts[0])
        let target = String(parts[1])
        let version = String(parts[2])
        guard version.hasPrefix("HTTP/1.") else { return .invalid }

        let path = target.split(separator: "?", maxSplits: 1).first.map(String.init) ?? target

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard !line.isEmpty else { continue }
            guard let colonIndex = line.firstIndex(of: ":") else { return .invalid }
            let name = line[..<colonIndex].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colonIndex)...].trimmingCharacters(in: .whitespaces)
            if let existing = headers[name] {
                headers[name] = "\(existing), \(value)"
            } else {
                headers[name] = value
            }
        }

        let remaining = buffer.subdata(in: range.upperBound..<buffer.endIndex)
        let request = HTTPRequest(method: method, target: target, path: path, version: version, headers: headers)
        return .parsed(request, remaining: remaining)
    }
}

public struct HTTPResponse: Sendable {
    public let statusCode: Int
    public let reasonPhrase: String
    public let headers: [(String, String)]
    public let body: Data

    public init(
        statusCode: Int,
        reasonPhrase: String,
        contentType: String? = nil,
        extraHeaders: [(String, String)] = [],
        body: Data = Data()
    ) {
        self.statusCode = statusCode
        self.reasonPhrase = reasonPhrase
        var allHeaders = extraHeaders
        if let contentType {
            allHeaders.append(("Content-Type", contentType))
        }
        allHeaders.append(("Content-Length", "\(body.count)"))
        allHeaders.append(("Connection", "close"))
        self.headers = allHeaders
        self.body = body
    }

    public func serialize() -> Data {
        var text = "HTTP/1.1 \(statusCode) \(reasonPhrase)\r\n"
        for (key, value) in headers {
            text += "\(key): \(value)\r\n"
        }
        text += "\r\n"
        var data = Data(text.utf8)
        data.append(body)
        return data
    }

    public static func switchingProtocols(acceptKey: String) -> Data {
        let response = [
            "HTTP/1.1 101 Switching Protocols",
            "Upgrade: websocket",
            "Connection: Upgrade",
            "Sec-WebSocket-Accept: \(acceptKey)",
            "",
            ""
        ].joined(separator: "\r\n")
        return Data(response.utf8)
    }

    public static func ok(contentType: String, body: Data, cacheControl: String = "no-cache") -> HTTPResponse {
        HTTPResponse(
            statusCode: 200,
            reasonPhrase: "OK",
            contentType: contentType,
            extraHeaders: [("Cache-Control", cacheControl)],
            body: body
        )
    }

    public static func notFound() -> HTTPResponse {
        HTTPResponse(
            statusCode: 404,
            reasonPhrase: "Not Found",
            contentType: "text/plain; charset=utf-8",
            body: Data("Not Found".utf8)
        )
    }

    public static func badRequest(_ message: String = "Bad Request") -> HTTPResponse {
        HTTPResponse(
            statusCode: 400,
            reasonPhrase: "Bad Request",
            contentType: "text/plain; charset=utf-8",
            body: Data(message.utf8)
        )
    }
}
