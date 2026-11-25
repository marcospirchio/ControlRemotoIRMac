/// Protocolo Samsung32: dirección repetida + comando + complemento, LSB primero.
/// Validado en hardware con la TV Samsung UN50AU7000.
public enum Samsung32Encoder {
    static let timing = PulseDistanceTiming(
        headerMark: 4500, headerSpace: 4500, bitMark: 563, oneSpace: 1688, zeroSpace: 563
    )
    static let trailingSpace: UInt16 = 30000

    public static func signal(address: UInt8, command: UInt8) -> IRSignal {
        let bytes: [UInt8] = [address, address, command, ~command]
        let bits = bytes.flatMap { $0.bits(.lsbFirst) }
        return IRSignal(pulses: timing.header() + timing.pulses(for: bits) + [timing.bitMark, trailingSpace])
    }
}
