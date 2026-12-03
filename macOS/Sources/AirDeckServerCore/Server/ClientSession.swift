import AirDeckProtocol
import Foundation
import Network

public struct ConnectedClientInfo: Equatable, Identifiable, Sendable {
    public let id: String
    public let deviceId: String
    public let deviceName: String
    public let connectedAt: Date

    public init(id: String, deviceId: String, deviceName: String, connectedAt: Date) {
        self.id = id
        self.deviceId = deviceId
        self.deviceName = deviceName
        self.connectedAt = connectedAt
    }
}

final class ClientSession: @unchecked Sendable {
    let sessionId: String

    private enum Mode {
        case httpHandshake
        case webSocket
        case closed
    }

    private let connection: NWConnection
    private let queue: DispatchQueue
    private weak var server: AirDeckServer?
    private let engine: AirDeckSessionEngine

    private var mode: Mode = .httpHandshake
    private var didCleanup = false
    private var httpBuffer = Data()
    private var wsDecoder = WebSocketDecoder(maxMessageSize: 1_048_576, requireMask: true)
    private let jsonDecoder = JSONDecoder()
    private let jsonEncoder = JSONEncoder()

    var isAuthenticated: Bool { engine.isAuthenticated }
    var clientInfo: ConnectedClientInfo? { engine.clientInfo }

    init(connection: NWConnection, queue: DispatchQueue, server: AirDeckServer) {
        let id = UUID().uuidString
        self.sessionId = id
        self.connection = connection
        self.queue = queue
        self.server = server
        self.engine = AirDeckSessionEngine(
            sessionId: id,
            serverName: server.serverName,
            trustStore: server.trustStore,
            input: server.input,
            pinProvider: { [weak server] in server?.currentPIN ?? "" },
            accessibilityStatusProvider: server.accessibilityStatusProvider
        )
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.receiveNext()
            case .failed, .cancelled:
                self.cleanup()
            default:
                break
            }
        }
        connection.start(queue: queue)
    }

    func sendServerMessage(_ message: ServerMessage) {
        queue.async { [weak self] in
            guard let self, self.mode == .webSocket else { return }
            guard let data = try? self.jsonEncoder.encode(message),
                  let text = String(data: data, encoding: .utf8) else { return }
            let frame = WebSocketEncoder.encodeText(text, masked: false)
            self.sendRaw(frame)
        }
    }

    func disconnect() {
        queue.async { [weak self] in
            guard let self, self.mode != .closed else { return }
            if self.mode == .webSocket {
                let closeFrame = WebSocketEncoder.encodeClose(code: 1000)
                self.connection.send(content: closeFrame, completion: .contentProcessed { [weak self] _ in
                    self?.cleanup()
                })
            } else {
                self.cleanup()
            }
        }
    }

    // MARK: - Receive loop

    private func receiveNext() {
        guard mode != .closed else { return }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] content, _, isComplete, error in
            guard let self else { return }
            if let data = content, !data.isEmpty {
                self.handleIncoming(data)
            }
            if isComplete || error != nil {
                self.cleanup()
                return
            }
            self.receiveNext()
        }
    }

    private func handleIncoming(_ data: Data) {
        switch mode {
        case .httpHandshake:
            httpBuffer.append(data)
            switch HTTPParser.parse(httpBuffer) {
            case .incomplete:
                return
            case .invalid:
                sendHTTPAndClose(.badRequest("Malformed HTTP request"))
            case let .parsed(request, remaining):
                httpBuffer.removeAll(keepingCapacity: false)
                handleHTTPRequest(request, remaining: remaining)
            }

        case .webSocket:
            handleWebSocketBytes(data)

        case .closed:
            break
        }
    }

    private func handleHTTPRequest(_ request: HTTPRequest, remaining: Data) {
        guard let server else {
            cleanup()
            return
        }

        if (request.path == "/ws" || request.path == "/") && request.isWebSocketUpgrade,
           let clientKey = request.headers["sec-websocket-key"] {
            let acceptKey = WebSocketHandshake.acceptKey(for: clientKey)
            let upgradeResponse = HTTPResponse.switchingProtocols(acceptKey: acceptKey)
            mode = .webSocket
            sendRaw(upgradeResponse)
            if !remaining.isEmpty {
                handleWebSocketBytes(remaining)
            }
            return
        }

        guard request.method == "GET" || request.method == "HEAD" else {
            sendHTTPAndClose(HTTPResponse(statusCode: 405, reasonPhrase: "Method Not Allowed"))
            return
        }

        let response = server.handleHTTPGet(path: request.path)
        sendHTTPAndClose(response)
    }

    private func handleWebSocketBytes(_ data: Data) {
        do {
            let events = try wsDecoder.append(data)
            for event in events {
                switch event {
                case let .text(text):
                    handleTextMessage(text)
                case .binary:
                    break
                case let .ping(payload):
                    sendRaw(WebSocketEncoder.encodePong(payload))
                case .pong:
                    break
                case .close:
                    sendRaw(WebSocketEncoder.encodeClose(code: 1000))
                    cleanup()
                    return
                }
            }
        } catch {
            sendRaw(WebSocketEncoder.encodeClose(code: 1002))
            cleanup()
        }
    }

    private func handleTextMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let message = try? jsonDecoder.decode(ClientMessage.self, from: data) else {
            return
        }

        let result = engine.handle(message)
        if let reply = result.reply {
            sendServerMessage(reply)
        }
        if let info = result.newlyAuthenticated {
            server?.sessionAuthenticated(self, info: info)
        }
    }

    private func sendHTTPAndClose(_ response: HTTPResponse) {
        let data = response.serialize()
        mode = .closed
        connection.send(content: data, completion: .contentProcessed { [weak self] _ in
            self?.cleanup()
        })
    }

    private func sendRaw(_ data: Data) {
        connection.send(content: data, completion: .contentProcessed { [weak self] error in
            if error != nil {
                self?.cleanup()
            }
        })
    }

    private func cleanup() {
        guard !didCleanup else { return }
        didCleanup = true
        let wasAuthenticated = engine.handleDisconnect()
        mode = .closed
        connection.cancel()
        server?.sessionClosed(sessionId: sessionId, wasAuthenticated: wasAuthenticated)
    }
}
