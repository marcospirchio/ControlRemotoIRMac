import Foundation

enum TuyaCommandType: UInt32 {
    case control = 7
    case heartbeat = 9
}

struct TuyaReceivedFrame: Equatable {
    let sequence: UInt32
    let command: UInt32
    let payload: Data
}

/// Paquetes del protocolo Tuya 3.3 (big-endian):
/// `000055AA | seq | cmd | len | payload | crc32 | 0000AA55`, con `len` = payload + 8.
enum TuyaFrame {
    static let prefix: UInt32 = 0x0000_55AA
    static let suffix: UInt32 = 0x0000_AA55
    static let headerLength = 16
    static let trailerLength = 8
    static let versionHeader = Data("3.3".utf8) + Data(count: 12)

    static func encode(sequence: UInt32, command: TuyaCommandType, payload: Data) -> Data {
        var frame = Data()
        frame.appendBigEndian(prefix)
        frame.appendBigEndian(sequence)
        frame.appendBigEndian(command.rawValue)
        frame.appendBigEndian(UInt32(payload.count + trailerLength))
        frame.append(payload)
        frame.appendBigEndian(CRC32.checksum(frame))
        frame.appendBigEndian(suffix)
        return frame
    }

    /// Extrae los paquetes completos del buffer y deja en él los bytes sobrantes.
    static func decode(from buffer: inout Data) -> [TuyaReceivedFrame] {
        var frames: [TuyaReceivedFrame] = []
        while buffer.count >= headerLength + trailerLength {
            let bytes = [UInt8](buffer)
            guard bytes.readBigEndian(at: 0) == prefix else {
                buffer.removeFirst()
                continue
            }
            let length = Int(bytes.readBigEndian(at: 12))
            let total = headerLength + length
            guard bytes.count >= total else { break }

            let payloadEnd = total - trailerLength
            frames.append(TuyaReceivedFrame(
                sequence: bytes.readBigEndian(at: 4),
                command: bytes.readBigEndian(at: 8),
                payload: Data(bytes[headerLength..<payloadEnd])
            ))
            buffer.removeFirst(total)
        }
        return frames
    }
}

/// Mensajes concretos para un emisor IR Tuya 3.3 (formato verificado contra `tinytuya`).
struct TuyaMessageBuilder {
    let deviceId: String
    let localKey: Data

    func control(dps201 value: String, sequence: UInt32, timestamp: Int) throws -> Data {
        let json = #"{"devId":"\#(deviceId)","uid":"\#(deviceId)","t":"\#(timestamp)","dps":{"201":\#(Self.jsonString(value))}}"#
        let encrypted = try TuyaCrypto.encrypt(Data(json.utf8), key: localKey)
        return TuyaFrame.encode(sequence: sequence, command: .control, payload: TuyaFrame.versionHeader + encrypted)
    }

    func heartbeat(sequence: UInt32) throws -> Data {
        let json = #"{"gwId":"\#(deviceId)","devId":"\#(deviceId)"}"#
        let encrypted = try TuyaCrypto.encrypt(Data(json.utf8), key: localKey)
        return TuyaFrame.encode(sequence: sequence, command: .heartbeat, payload: encrypted)
    }

    /// Literal JSON de string (comillas incluidas) con escapes mínimos.
    static func jsonString(_ value: String) -> String {
        var escaped = "\""
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\"": escaped += "\\\""
            case "\\": escaped += "\\\\"
            case "\n": escaped += "\\n"
            case "\r": escaped += "\\r"
            case "\t": escaped += "\\t"
            case _ where scalar.value < 0x20: escaped += String(format: "\\u%04x", scalar.value)
            default: escaped.unicodeScalars.append(scalar)
            }
        }
        return escaped + "\""
    }
}

enum CRC32 {
    private static let table: [UInt32] = (0..<256).map { index in
        var value = UInt32(index)
        for _ in 0..<8 {
            value = value & 1 == 1 ? 0xEDB8_8320 ^ (value >> 1) : value >> 1
        }
        return value
    }

    static func checksum(_ data: Data) -> UInt32 {
        ~data.reduce(~UInt32(0)) { crc, byte in
            table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
    }
}

extension Data {
    mutating func appendBigEndian(_ value: UInt32) {
        Swift.withUnsafeBytes(of: value.bigEndian) { append(contentsOf: $0) }
    }
}

extension [UInt8] {
    func readBigEndian(at offset: Int) -> UInt32 {
        self[offset..<offset + 4].reduce(0) { $0 << 8 | UInt32($1) }
    }
}
