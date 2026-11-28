import Foundation
import Network
import Combine
import CryptoKit

final class BridgeServer: ObservableObject {
    @Published private(set) var status = "Puente detenido"
    @Published private(set) var isRunning = false

    private var listener: NWListener?
    private var connection: NWConnection?
    private let queue = DispatchQueue(label: "LetrasCine.WebSocket")

    func start() {
        guard listener == nil else { return }
        do {
            let port = NWEndpoint.Port(rawValue: 19131)!
            let server = try NWListener(using: .tcp, on: port)
            server.newConnectionHandler = { [weak self] conn in
                self?.connection = conn
                conn.start(queue: self?.queue ?? .main)
                self?.receiveHandshake(on: conn, buffer: Data())
            }
            server.stateUpdateHandler = { [weak self] state in
                DispatchQueue.main.async {
                    switch state {
                    case .ready:
                        self?.isRunning = true
                        self?.status = "Puente activo · esperando Minecraft"
                    case .failed(let error):
                        self?.status = "Error: \(error.localizedDescription)"
                        self?.isRunning = false
                        self?.listener?.cancel()
                        self?.listener = nil
                    default: break
                    }
                }
            }
            listener = server
            server.start(queue: queue)
        } catch {
            status = "No se pudo iniciar: \(error.localizedDescription)"
        }
    }

    func stop() {
        connection?.cancel()
        connection = nil
        listener?.cancel()
        listener = nil
        isRunning = false
        status = "Puente detenido"
    }

    func sendMinecraftCommand(_ commandLine: String) {
        let message: [String: Any] = [
            "header": [
                "version": 1,
                "requestId": UUID().uuidString,
                "messagePurpose": "commandRequest",
                "messageType": "commandRequest"
            ],
            "body": [
                "origin": ["type": "player"],
                "commandLine": commandLine,
                "version": 1
            ]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: message),
              let text = String(data: data, encoding: .utf8) else { return }
        sendWebSocketText(text)
    }

    private func receiveHandshake(on conn: NWConnection, buffer: Data) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, error in
            guard let self else { return }
            var bytes = buffer
            if let data { bytes.append(data) }
            if let request = String(data: bytes, encoding: .utf8),
               let range = request.range(of: "\r\n\r\n") {
                let headers = String(request[..<range.lowerBound])
                let keyLine = headers.components(separatedBy: "\r\n")
                    .first(where: { $0.lowercased().hasPrefix("sec-websocket-key:") })
                if let keyLine {
                    let key = keyLine.split(separator: ":", maxSplits: 1).last?
                        .trimmingCharacters(in: .whitespaces)
                    if let key {
                        let magic = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
                        let digest = Insecure.SHA1.hash(data: Data((key + magic).utf8))
                        let accept = Data(digest).base64EncodedString()
                        let response = "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: \(accept)\r\n\r\n"
                        conn.send(content: Data(response.utf8), completion: .contentProcessed { _ in
                            DispatchQueue.main.async {
                                self.status = "Minecraft conectado"
                            }
                            self.receiveFrames(on: conn, buffer: Data())
                        })
                    }
                }
            } else if error == nil {
                self.receiveHandshake(on: conn, buffer: bytes)
            }
        }
    }

    private func receiveFrames(on conn: NWConnection, buffer: Data) {
        conn.receive(minimumIncompleteLength: 2, maximumLength: 8192) { [weak self] data, _, _, error in
            guard let self else { return }
            var bytes = buffer
            if let data { bytes.append(data) }
            // Basic frame reader. Minecraft messages are handled as UTF-8 JSON.
            if bytes.count >= 2 {
                let length = Int(bytes[1] & 0x7f)
                var headerLength = 2
                var payloadLength = length
                if length == 126, bytes.count >= 4 {
                    payloadLength = Int(bytes[2]) << 8 | Int(bytes[3])
                    headerLength = 4
                } else if length == 127, bytes.count >= 10 {
                    payloadLength = bytes[2..<10].reduce(0) { ($0 << 8) | Int($1) }
                    headerLength = 10
                }
                let masked = (bytes[1] & 0x80) != 0
                if masked { headerLength += 4 }
                if bytes.count >= headerLength + payloadLength {
                    var payload = Array(bytes[headerLength..<(headerLength + payloadLength)])
                    if masked {
                        let maskStart = headerLength - 4
                        let mask = Array(bytes[maskStart..<headerLength])
                        for i in payload.indices { payload[i] ^= mask[i % 4] }
                    }
                    if let text = String(bytes: payload, encoding: .utf8), !text.isEmpty {
                        DispatchQueue.main.async { self.status = "Mensaje recibido de Minecraft" }
                    }
                    let remaining = Data(bytes.dropFirst(headerLength + payloadLength))
                    self.receiveFrames(on: conn, buffer: remaining)
                    return
                }
            }
            if error == nil { self.receiveFrames(on: conn, buffer: bytes) }
        }
    }

    private func sendWebSocketText(_ text: String) {
        guard let conn = connection else {
            DispatchQueue.main.async { self.status = "Minecraft aún no está conectado" }
            return
        }
        let payload = Data(text.utf8)
        var frame = Data([0x81])
        if payload.count < 126 {
            frame.append(UInt8(payload.count))
        } else if payload.count <= 65535 {
            frame.append(126)
            frame.append(UInt8((payload.count >> 8) & 0xff))
            frame.append(UInt8(payload.count & 0xff))
        } else {
            frame.append(127)
            for shift in stride(from: 56, through: 0, by: -8) {
                frame.append(UInt8((UInt64(payload.count) >> UInt64(shift)) & 0xff))
            }
        }
        frame.append(payload)
        conn.send(content: frame, completion: .contentProcessed { _ in })
    }
}
