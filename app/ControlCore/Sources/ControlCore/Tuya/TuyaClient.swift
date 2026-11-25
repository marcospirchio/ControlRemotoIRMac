import Foundation
@preconcurrency import Network

public struct BlasterConfig: Codable, Equatable, Sendable {
    public var deviceId: String
    public var host: String
    public var localKey: String

    public init(deviceId: String, host: String, localKey: String) {
        self.deviceId = deviceId
        self.host = host
        self.localKey = localKey
    }
}

public enum ConnectionStatus: Equatable, Sendable {
    case disconnected
    case connecting
    case connected
    case unreachable(String)
}

public enum TuyaClientError: Error, LocalizedError {
    case connectionTimeout
    case connectionFailed(String)
    case sendFailed(String)
    case unreachable(attempts: Int, lastError: String)

    public var errorDescription: String? {
        switch self {
        case .connectionTimeout: "El emisor IR no respondió a tiempo."
        case .connectionFailed(let reason): "No se pudo conectar con el emisor IR: \(reason)"
        case .sendFailed(let reason): "No se pudo enviar el comando: \(reason)"
        case .unreachable(let attempts, let lastError):
            "El emisor IR no responde después de \(attempts) intentos. Último error: \(lastError)"
        }
    }
}

/// Conexión LAN con el emisor IR Tuya (protocolo 3.3). Ver ARCHITECTURE.md, ADR-1 y ADR-2.
/// Mantiene una conexión TCP persistente con heartbeat para que el emisor no se duerma.
public actor TuyaClient {
    static let port: NWEndpoint.Port = 6668
    static let connectTimeout: Duration = .seconds(3)
    static let heartbeatInterval: Duration = .seconds(10)
    static let retryDelays: [Duration] = [.milliseconds(500), .seconds(1), .seconds(2)]

    public nonisolated let statusUpdates: AsyncStream<ConnectionStatus>
    private let statusContinuation: AsyncStream<ConnectionStatus>.Continuation

    private let config: BlasterConfig
    private let messages: TuyaMessageBuilder
    private let queue = DispatchQueue(label: "ControlCore.TuyaClient")
    private var connection: NWConnection?
    private var sequence: UInt32 = 0
    private var heartbeatTask: Task<Void, Never>?
    private var receiveBuffer = Data()
    public private(set) var status: ConnectionStatus = .disconnected

    public init(config: BlasterConfig) throws {
        let key = Data(config.localKey.utf8)
        guard key.count == 16 else { throw TuyaCryptoError.invalidKeyLength(key.count) }
        self.config = config
        self.messages = TuyaMessageBuilder(deviceId: config.deviceId, localKey: key)
        (statusUpdates, statusContinuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    /// Conecta y arranca el heartbeat. Si falla, se reintenta en el próximo envío o heartbeat.
    public func start() async {
        guard heartbeatTask == nil else { return }
        try? await ensureConnected()
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.heartbeatInterval)
                await self?.sendHeartbeat()
            }
        }
    }

    public func stop() {
        heartbeatTask?.cancel()
        heartbeatTask = nil
        dropConnection()
        updateStatus(.disconnected)
    }

    /// Emite una señal IR. Reintenta con backoff si el emisor está dormido o la conexión se cayó.
    public func sendIR(_ signal: IRSignal) async throws {
        let value = TuyaIRCodec.sendCommandValue(for: signal)
        var lastError = "desconocido"
        for attempt in 0...Self.retryDelays.count {
            if attempt > 0 { try await Task.sleep(for: Self.retryDelays[attempt - 1]) }
            do {
                try await ensureConnected()
                let frame = try messages.control(dps201: value, sequence: nextSequence(), timestamp: Self.now())
                try await send(frame)
                return
            } catch let error as TuyaCryptoError {
                throw error
            } catch {
                lastError = error.localizedDescription
                dropConnection()
            }
        }
        let failure = TuyaClientError.unreachable(attempts: Self.retryDelays.count + 1, lastError: lastError)
        updateStatus(.unreachable(failure.localizedDescription))
        throw failure
    }

    // MARK: - Conexión

    private func ensureConnected() async throws {
        if connection != nil, status == .connected { return }
        dropConnection()
        updateStatus(.connecting)

        let newConnection = NWConnection(host: NWEndpoint.Host(config.host), port: Self.port, using: .tcp)
        connection = newConnection
        do {
            try await waitUntilReady(newConnection)
        } catch {
            dropConnection()
            updateStatus(.unreachable(error.localizedDescription))
            throw error
        }
        newConnection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled:
                Task { await self?.connectionClosed(newConnection) }
            default:
                break
            }
        }
        updateStatus(.connected)
        receive(on: newConnection)
    }

    private func waitUntilReady(_ connection: NWConnection) async throws {
        let gate = ResumeOnce()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            gate.set(continuation)
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    gate.resume(with: .success(()))
                case .waiting(let error), .failed(let error):
                    gate.resume(with: .failure(TuyaClientError.connectionFailed(error.localizedDescription)))
                case .cancelled:
                    gate.resume(with: .failure(TuyaClientError.connectionFailed("cancelada")))
                default:
                    break
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + Self.connectTimeout.timeInterval) {
                gate.resume(with: .failure(TuyaClientError.connectionTimeout))
            }
        }
    }

    private func send(_ data: Data) async throws {
        guard let connection else { throw TuyaClientError.sendFailed("sin conexión") }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error {
                    continuation.resume(throwing: TuyaClientError.sendFailed(error.localizedDescription))
                } else {
                    continuation.resume()
                }
            })
        }
    }

    /// Lee y descarta las respuestas del emisor; sirve para detectar que cerró la conexión
    /// (por ejemplo, si la local key es incorrecta).
    private nonisolated func receive(on connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, isComplete, error in
            Task {
                guard let self else { return }
                if let data, !data.isEmpty { await self.consume(data) }
                if isComplete || error != nil {
                    await self.connectionClosed(connection)
                } else {
                    self.receive(on: connection)
                }
            }
        }
    }

    private func consume(_ data: Data) {
        receiveBuffer.append(data)
        _ = TuyaFrame.decode(from: &receiveBuffer)
    }

    private func connectionClosed(_ closed: NWConnection) {
        guard closed === connection else { return }
        dropConnection()
        updateStatus(.disconnected)
    }

    private func sendHeartbeat() async {
        do {
            try await ensureConnected()
            try await send(messages.heartbeat(sequence: nextSequence()))
        } catch {
            dropConnection()
            updateStatus(.unreachable(error.localizedDescription))
        }
    }

    private func dropConnection() {
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        connection = nil
        receiveBuffer.removeAll()
    }

    private func updateStatus(_ newStatus: ConnectionStatus) {
        guard newStatus != status else { return }
        status = newStatus
        statusContinuation.yield(newStatus)
    }

    private func nextSequence() -> UInt32 {
        sequence &+= 1
        return sequence
    }

    private static func now() -> Int {
        Int(Date().timeIntervalSince1970)
    }
}

/// Garantiza que una continuación se reanude una sola vez (conexión lista vs. timeout).
private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Error>?

    func set(_ continuation: CheckedContinuation<Void, Error>) {
        lock.withLock { self.continuation = continuation }
    }

    func resume(with result: Result<Void, Error>) {
        let pending = lock.withLock {
            defer { continuation = nil }
            return continuation
        }
        pending?.resume(with: result)
    }
}

extension Duration {
    var timeInterval: TimeInterval {
        let (seconds, attoseconds) = components
        return TimeInterval(seconds) + TimeInterval(attoseconds) / 1e18
    }
}
