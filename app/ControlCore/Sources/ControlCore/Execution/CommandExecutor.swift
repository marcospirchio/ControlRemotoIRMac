import Foundation

public struct SceneError: Error, LocalizedError {
    /// Posición del paso que falló (empieza en 0).
    public let stepIndex: Int
    public let reason: String

    public var errorDescription: String? {
        "Falló el paso \(stepIndex + 1): \(reason)"
    }
}

/// Punto único por el que pasan todos los comandos (panel, escenas, programaciones).
/// Los ejecuta de a uno, en el orden en que llegan: un clic durante un envío se encola detrás.
public actor CommandExecutor {
    private let catalog: IRCodeCatalog
    private let client: TuyaClient
    private var tail: Task<Void, Never>?

    public init(catalog: IRCodeCatalog, client: TuyaClient) {
        self.catalog = catalog
        self.client = client
    }

    public func run(_ command: DeviceCommand) async throws {
        let signal = try catalog.signal(for: command)
        let previous = tail
        let send = Task { [client] in
            await previous?.value
            try await client.sendIR(signal)
        }
        tail = Task { _ = await send.result }
        try await send.value
    }

    /// Ejecuta los pasos en orden, con sus repeticiones y pausas. Se detiene en el primer paso que falla.
    /// - Parameter onStep: se llama antes de cada paso con su posición (para mostrar el avance).
    public func run(_ scene: HomeScene, onStep: @Sendable (Int) async -> Void = { _ in }) async throws(SceneError) {
        for (index, step) in scene.steps.enumerated() {
            await onStep(index)
            do {
                for repetition in 0..<max(step.repeatCount, 1) {
                    if repetition > 0 { try await Task.sleep(for: .milliseconds(SceneStep.repeatIntervalMs)) }
                    try await run(step.command)
                }
                if index < scene.steps.count - 1, step.delayAfterMs > 0 {
                    try await Task.sleep(for: .milliseconds(step.delayAfterMs))
                }
            } catch {
                let reason = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                throw SceneError(stepIndex: index, reason: reason)
            }
        }
    }
}
