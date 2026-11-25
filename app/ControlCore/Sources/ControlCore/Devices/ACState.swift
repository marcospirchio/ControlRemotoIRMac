public enum ACMode: String, Codable, CaseIterable, Sendable {
    case cool, heat, dry, fan, auto
}

public enum ACFan: String, Codable, CaseIterable, Sendable {
    case auto, one, two, three
}

/// Acciones del aire que no forman parte del estado (Coolix las envía como comandos sueltos).
public enum ACAction: String, Codable, CaseIterable, Sendable {
    /// Activa/desactiva el movimiento automático de las aletas (alternar).
    case swing
    /// Mueve la aleta vertical una posición (como el botón del control original).
    case louverStep
}

/// Último estado enviado al aire. El IR es unidireccional: no refleja el estado real del equipo.
public struct ACState: Codable, Equatable, Sendable {
    public static let temperatureRange = 17...30

    public var power: Bool
    public var mode: ACMode
    public var temperature: Int
    public var fan: ACFan

    public init(power: Bool = false, mode: ACMode = .cool, temperature: Int = 24, fan: ACFan = .auto) {
        self.power = power
        self.mode = mode
        self.temperature = temperature
        self.fan = fan
    }

    var clampedTemperature: Int {
        min(max(temperature, Self.temperatureRange.lowerBound), Self.temperatureRange.upperBound)
    }
}
