import Foundation

public enum TuyaIRCodecError: Error, LocalizedError {
    case invalidBase64
    case oddByteCount

    public var errorDescription: String? {
        switch self {
        case .invalidBase64: "El código IR grabado no es base64 válido."
        case .oddByteCount: "El código IR grabado tiene una cantidad impar de bytes."
        }
    }
}

/// Formato de códigos IR del emisor Tuya: cada duración como `uint16` little-endian, en base64.
public enum TuyaIRCodec {
    public static func base64(_ signal: IRSignal) -> String {
        var data = Data(capacity: signal.pulses.count * 2)
        for pulse in signal.pulses {
            data.append(UInt8(pulse & 0xFF))
            data.append(UInt8(pulse >> 8))
        }
        return data.base64EncodedString()
    }

    public static func signal(fromBase64 code: String) throws -> IRSignal {
        guard let data = Data(base64Encoded: code) else { throw TuyaIRCodecError.invalidBase64 }
        guard data.count.isMultiple(of: 2) else { throw TuyaIRCodecError.oddByteCount }
        let bytes = [UInt8](data)
        let pulses = stride(from: 0, to: bytes.count, by: 2).map { UInt16(bytes[$0]) | UInt16(bytes[$0 + 1]) << 8 }
        return IRSignal(pulses: pulses)
    }

    /// Valor del DPS 201 para emitir una señal (mismo formato que `tinytuya`, control_type 1).
    public static func sendCommandValue(for signal: IRSignal) -> String {
        #"{"control":"send_ir","type":0,"head":"","key1":"1\#(base64(signal))"}"#
    }
}
