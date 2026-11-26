import Foundation

public enum IRCodeCatalogError: Error, LocalizedError {
    case missingLearnedCode(String)

    public var errorDescription: String? {
        switch self {
        case .missingLearnedCode(let name): "Falta el código grabado \"\(name)\"."
        }
    }
}

/// Traduce cada `DeviceCommand` a la señal IR de su aparato. Ver `docs/DECISIONS.md` (D-002).
public struct IRCodeCatalog: Sendable {
    static let samsungAddress: UInt8 = 7
    static let logitechAddress: UInt16 = 0x8070
    static let speakerPowerLearnedKey = "logitech_z607.power"

    private let learnedCodes: [String: IRSignal]

    /// - Parameter learnedCodes: códigos grabados, con clave `"aparato.tecla"`.
    public init(learnedCodes: [String: IRSignal]) {
        self.learnedCodes = learnedCodes
    }

    /// Carga `learned_codes.json` (formato de `scripts/ir_lab.py`: `{aparato: {tecla: base64}}`).
    public static func loadLearnedCodes(from url: URL) throws -> [String: IRSignal] {
        let data = try Data(contentsOf: url)
        let appliances = try JSONDecoder().decode([String: [String: String]].self, from: data)
        var codes: [String: IRSignal] = [:]
        for (appliance, keys) in appliances {
            for (key, base64) in keys {
                codes["\(appliance).\(key)"] = try TuyaIRCodec.signal(fromBase64: base64)
            }
        }
        return codes
    }

    public func signal(for command: DeviceCommand) throws -> IRSignal {
        switch command {
        case .tv(let key):
            return Samsung32Encoder.signal(address: Self.samsungAddress, command: Self.samsungCommand(for: key))
        case .speaker(.power):
            guard let signal = learnedCodes[Self.speakerPowerLearnedKey] else {
                throw IRCodeCatalogError.missingLearnedCode(Self.speakerPowerLearnedKey)
            }
            return signal
        case .speaker(let key):
            return NECEncoder.signal(address: Self.logitechAddress, command: Self.logitechCommand(for: key))
        case .ac(let state):
            return CoolixEncoder.signal(for: state)
        case .acAction(.swing):
            return CoolixEncoder.signal(code: CoolixEncoder.swingCode)
        case .acAction(.louverStep):
            return CoolixEncoder.signal(code: CoolixEncoder.louverStepCode, repeats: 1)
        }
    }

    static func samsungCommand(for key: TVKey) -> UInt8 {
        switch key {
        case .power: 2
        case .powerOn: 153
        case .powerOff: 152
        case .source: 1
        case .volUp: 7
        case .volDown: 11
        case .mute: 15
        case .chUp: 18
        case .chDown: 16
        case .menu: 26
        case .home: 121
        case .up: 96
        case .down: 97
        case .left: 101
        case .right: 98
        case .ok: 104
        case .back: 88
        case .exit: 45
        case .guide: 79
        case .channelList: 107
        }
    }

    /// `power` del parlante no sigue el patrón NEC: se usa el código grabado.
    static func logitechCommand(for key: SpeakerKey) -> UInt8 {
        switch key {
        case .volUp: 199
        case .volDown: 200
        case .mute: 185
        case .bluetooth: 186
        case .next: 175
        case .previous: 174
        case .power: preconditionFailure("power del parlante usa código grabado")
        }
    }
}
