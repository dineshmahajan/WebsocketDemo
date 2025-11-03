import Foundation

final class WebSocketManager: NSObject {
    static let shared = WebSocketManager(url: URL(string: "wss://api-mvp.lumalife.de/ws/agents/999")!)

    private var webSocketTask: URLSessionWebSocketTask?
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        return URLSession(configuration: config, delegate: self, delegateQueue: OperationQueue())
    }()
    let url: URL

    var onText: ((String)->Void)?
    var onJSON: (([String:Any])->Void)?
    var onBinary: ((Data)->Void)?
    var onConnect: (()->Void)?
    var onDisconnect: ((Error?)->Void)?

    private var pingTimer: Timer?

    init(url: URL) {
        self.url = url
        super.init()
    }

    func connect() {
        disconnect()
        webSocketTask = session.webSocketTask(with: url)
        webSocketTask?.resume()
        listen()
        startPing()
    }

    func disconnect() {
        stopPing()
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
    }

    private func listen() {
        webSocketTask?.receive { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .failure(let error):
                DispatchQueue.main.async { self.onDisconnect?(error) }
            case .success(let message):
                switch message {
                case .string(let text):
                    // try parse as JSON control message
                    if let data = text.data(using: .utf8) {
                        if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String:Any] {
                            DispatchQueue.main.async { self.onJSON?(json) }
                        } else {
                            DispatchQueue.main.async { self.onText?(text) }
                        }
                    } else {
                        DispatchQueue.main.async { self.onText?(text) }
                    }
                case .data(let data):
                    DispatchQueue.main.async { self.onBinary?(data) }
                @unknown default:
                    break
                }
                // continue listening
                self.listen()
            }
        }
    }

    func sendText(_ text: String, completion: ((Error?)->Void)? = nil) {
        webSocketTask?.send(.string(text)) { error in
            DispatchQueue.main.async { completion?(error) }
        }
    }

    func sendJSON(_ json: [String:Any], completion: ((Error?)->Void)? = nil) {
        guard let data = try? JSONSerialization.data(withJSONObject: json, options: []) else { return }
        if let s = String(data: data, encoding: .utf8) {
            sendText(s, completion: completion)
        }
    }

    func sendBinary(_ data: Data, completion: ((Error?)->Void)? = nil) {
        webSocketTask?.send(.data(data)) { error in
            DispatchQueue.main.async { completion?(error) }
        }
    }

    private func startPing() {
        DispatchQueue.main.async {
            self.pingTimer?.invalidate()
            self.pingTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
                self?.webSocketTask?.sendPing { error in
                    if let e = error { print("ping error: \(e)") }
                }
            }
        }
    }

    private func stopPing() {
        DispatchQueue.main.async {
            self.pingTimer?.invalidate()
            self.pingTimer = nil
        }
    }
}

extension WebSocketManager: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        DispatchQueue.main.async { self.onConnect?() }
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        var err: Error? = nil
        if let reason = reason, let str = String(data: reason, encoding: .utf8) {
            err = NSError(domain: "WebSocket", code: Int(closeCode.rawValue), userInfo: [NSLocalizedDescriptionKey: str])
        }
        DispatchQueue.main.async { self.onDisconnect?(err) }
    }
}
