import Foundation

/// Secuencia de comandos que se ejecuta con un clic ("Modo peli"). Se persiste en `scenes.json`.
/// Se llama `HomeScene` para no chocar con el protocolo `Scene` de SwiftUI.
public struct HomeScene: Codable, Equatable, Identifiable, Sendable {
    public static let nameMaxLength = 30

    public var id: UUID
    public var name: String
    /// Nombre de un SF Symbol.
    public var symbol: String
    public var steps: [SceneStep]

    public init(id: UUID = UUID(), name: String, symbol: String = "sparkles", steps: [SceneStep] = []) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.steps = steps
    }
}

public struct SceneStep: Codable, Equatable, Identifiable, Sendable {
    public static let defaultDelayMs = 400
    public static let delayRangeMs = 0...10_000
    public static let repeatRange = 1...30
    /// Pausa entre repeticiones de un mismo paso (como mantener apretado el botón).
    public static let repeatIntervalMs = 200

    public var id: UUID
    public var command: DeviceCommand
    /// Veces que se envía seguido (volumen +5 = 5).
    public var repeatCount: Int
    /// Pausa después del paso, antes del siguiente.
    public var delayAfterMs: Int

    public init(id: UUID = UUID(), command: DeviceCommand, repeatCount: Int = 1, delayAfterMs: Int = SceneStep.defaultDelayMs) {
        self.id = id
        self.command = command
        self.repeatCount = repeatCount
        self.delayAfterMs = delayAfterMs
    }
}

/// Arma los pasos de una escena a partir de los botones que se tocan mientras se graba.
public struct SceneRecorder: Equatable, Sendable {
    public private(set) var steps: [SceneStep]

    public init(steps: [SceneStep] = []) {
        self.steps = steps
    }

    /// - Varios cambios seguidos del aire se guardan como un solo paso con el estado final.
    /// - El mismo botón tocado varias veces seguidas se guarda como un paso con repeticiones.
    public mutating func record(_ command: DeviceCommand) {
        guard let last = steps.indices.last else {
            steps.append(SceneStep(command: command))
            return
        }
        if case .ac = command, case .ac = steps[last].command {
            steps[last].command = command
        } else if steps[last].command == command, command.isRepeatable,
                  steps[last].repeatCount < SceneStep.repeatRange.upperBound {
            steps[last].repeatCount += 1
        } else {
            steps.append(SceneStep(command: command))
        }
    }
}

extension DeviceCommand {
    /// Comandos que tiene sentido enviar varias veces seguidas (volumen, flechas, aletas).
    /// Encender/apagar y estados del aire no se repiten.
    public var isRepeatable: Bool {
        switch self {
        case .tv(let key): ![.power, .powerOn, .powerOff].contains(key)
        case .speaker(let key): key != .power
        case .ac: false
        case .acAction(let action): action == .louverStep
        }
    }
}
