/// Señal IR como duraciones alternadas en microsegundos: marca, espacio, marca, espacio...
public struct IRSignal: Equatable, Sendable {
    public var pulses: [UInt16]

    public init(pulses: [UInt16]) {
        self.pulses = pulses
    }
}

/// Tiempos (µs) de un protocolo de codificación por distancia de pulso (NEC, Samsung, Coolix).
struct PulseDistanceTiming: Sendable {
    let headerMark: UInt16
    let headerSpace: UInt16
    let bitMark: UInt16
    let oneSpace: UInt16
    let zeroSpace: UInt16

    func header() -> [UInt16] {
        [headerMark, headerSpace]
    }

    func pulses(for bits: [Bool]) -> [UInt16] {
        bits.flatMap { [bitMark, $0 ? oneSpace : zeroSpace] }
    }
}

enum BitOrder {
    case lsbFirst
    case msbFirst
}

extension UInt8 {
    func bits(_ order: BitOrder) -> [Bool] {
        let indices: [Int] = order == .lsbFirst ? Array(0..<8) : Array((0..<8).reversed())
        return indices.map { (self >> $0) & 1 == 1 }
    }
}
