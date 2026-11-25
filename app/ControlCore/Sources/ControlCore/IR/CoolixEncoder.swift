/// Protocolo Coolix (aires Midea/Carrier). Código de 24 bits; cada byte se envía MSB primero
/// seguido de su complemento, y la trama completa se repite dos veces.
///
/// Estructura del estado (referencia: IRremoteESP8266 `ir_Coolix.h`), con el código como `0xB2_XX_YY`:
/// - byte 2 (`XX`): bits 7-5 ventilador, bits 4-0 sensor de temperatura (`11111` = sin sensor)
/// - byte 1 (`YY`): bits 7-4 temperatura, bits 3-2 modo
/// Vector validado en hardware: frío, 24 °C, ventilador 3 → `0xB23F40`.
public enum CoolixEncoder {
    public static let offCode: UInt32 = 0xB27BE0
    /// Alterna el swing automático de las aletas (validado en el MSBI-12H-01F; el visor muestra on/off).
    public static let swingCode: UInt32 = 0xB26BE0
    /// Mueve la aleta vertical un paso por envío. Grabado del control del MSBI-12H-01F.
    public static let louverStepCode: UInt32 = 0xB20FE0

    // Tiempos medidos en la captura del control original del aire.
    static let timing = PulseDistanceTiming(
        headerMark: 4570, headerSpace: 4570, bitMark: 550, oneSpace: 1600, zeroSpace: 550
    )
    static let frameGap: UInt16 = 4570
    static let trailingSpace: UInt16 = 30000

    static let temperatureRange = 17...30
    /// Código de temperatura para 17…30 °C (no es binario lineal).
    static let temperatureCodes: [UInt32] = [
        0b0000, 0b0001, 0b0011, 0b0010, 0b0110, 0b0111, 0b0101,
        0b0100, 0b1100, 0b1101, 0b1001, 0b1000, 0b1010, 0b1011,
    ]
    static let fanModeTemperatureCode: UInt32 = 0b1110
    static let noSensorTemperature: UInt32 = 0b11111

    public static func code(for state: ACState) -> UInt32 {
        guard state.power else { return offCode }

        let modeBits: UInt32
        var temperatureCode = temperatureCodes[state.clampedTemperature - temperatureRange.lowerBound]
        switch state.mode {
        case .cool: modeBits = 0b00
        case .dry: modeBits = 0b01
        case .auto: modeBits = 0b10
        case .heat: modeBits = 0b11
        case .fan:
            modeBits = 0b01
            temperatureCode = fanModeTemperatureCode
        }

        return 0xB2_00_00
            | (fanBits(for: state) << 13)
            | (noSensorTemperature << 8)
            | (temperatureCode << 4)
            | (modeBits << 2)
    }

    /// - Parameter repeats: el control original repite 2 veces los estados y envía 1 sola vez los
    ///   comandos sueltos (paso de aleta); repetirlos podría alternarlos dos veces.
    public static func signal(code: UInt32, repeats: Int = 2) -> IRSignal {
        let bytes = [UInt8((code >> 16) & 0xFF), UInt8((code >> 8) & 0xFF), UInt8(code & 0xFF)]
        let bits = bytes.flatMap { $0.bits(.msbFirst) + (~$0).bits(.msbFirst) }
        let frame = timing.header() + timing.pulses(for: bits)
        let gaps = Array(repeating: [timing.bitMark, frameGap], count: max(repeats, 1) - 1) + [[timing.bitMark, trailingSpace]]
        return IRSignal(pulses: gaps.flatMap { frame + $0 })
    }

    public static func signal(for state: ACState) -> IRSignal {
        signal(code: code(for: state))
    }

    /// En modos seco y automático el equipo controla el ventilador (Coolix "auto0").
    private static func fanBits(for state: ACState) -> UInt32 {
        if state.mode == .dry || state.mode == .auto { return 0b000 }
        switch state.fan {
        case .auto: return 0b101
        case .one: return 0b100
        case .two: return 0b010
        case .three: return 0b001
        }
    }
}
