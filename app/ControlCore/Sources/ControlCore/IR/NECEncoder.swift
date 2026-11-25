/// Protocolo NEC (y NEC extendido con dirección de 16 bits). Bytes enviados LSB primero.
/// Tiempos idénticos a `tinytuya` (validados en hardware con el parlante Logitech Z607).
public enum NECEncoder {
    static let timing = PulseDistanceTiming(
        headerMark: 9000, headerSpace: 4500, bitMark: 563, oneSpace: 1688, zeroSpace: 563
    )
    static let trailingSpace: UInt16 = 30000

    /// - Parameters:
    ///   - address: 8 bits (se envía dirección + complemento) o 16 bits (byte alto primero).
    ///   - command: se envía comando + complemento.
    public static func signal(address: UInt16, command: UInt8) -> IRSignal {
        let addressBytes: [UInt8] = address <= 0xFF
            ? [UInt8(address), ~UInt8(address)]
            : [UInt8(address >> 8), UInt8(address & 0xFF)]
        let bytes = addressBytes + [command, ~command]
        let bits = bytes.flatMap { $0.bits(.lsbFirst) }
        return IRSignal(pulses: timing.header() + timing.pulses(for: bits) + [timing.bitMark, trailingSpace])
    }
}
