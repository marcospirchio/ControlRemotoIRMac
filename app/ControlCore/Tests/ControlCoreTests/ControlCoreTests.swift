import Foundation
import Testing
@testable import ControlCore

/// Vectores de referencia generados con `tinytuya` (scripts/) y validados en hardware.
enum Vectors {
    static let samsungPowerBase64 = "lBGUETMCmAYzApgGMwKYBjMCMwIzAjMCMwIzAjMCMwIzAjMCMwKYBjMCmAYzApgGMwIzAjMCMwIzAjMCMwIzAjMCMwIzAjMCMwKYBjMCMwIzAjMCMwIzAjMCMwIzAjMCMwIzAjMCmAYzAjMCMwKYBjMCmAYzApgGMwKYBjMCmAYzApgGMwIwdQ=="
    static let logitechVolUpBase64 = "KCOUETMCMwIzAjMCMwIzAjMCMwIzAjMCMwIzAjMCMwIzApgGMwIzAjMCMwIzAjMCMwIzAjMCmAYzApgGMwKYBjMCMwIzApgGMwKYBjMCmAYzAjMCMwIzAjMCMwIzApgGMwKYBjMCMwIzAjMCMwIzAjMCmAYzApgGMwKYBjMCMwIzAjMCMwIwdQ=="

    // tinytuya, key "0123456789abcdef", devId "testdevice0000000000aa", t = 1700000000.
    static let deviceId = "testdevice0000000000aa"
    static let localKey = Data("0123456789abcdef".utf8)
    static let controlFrameHex = "000055aa0000000100000007000000c7332e330000000000000000000000000d6545c9afde6f8747f491b90fc111ff72ea199e69c945742561e8269e1631597bd891fd10a842cae91739ef331064a98e489b6cc0d38aa0c3eb5fff87eb9212f9645c25b6fa8a9bfbe41e4dd4d1f330fa81a94cdee1520676b3b28b52da3d2a92b6ea679f423e529b983582c0fea3c526575ba183296d28ccc4b9366acbd212951341845b1373401932676434ef019304137781dce0ef83d6c38404cd787b9154c6348034eab4a9f7717693db8e19552c5398850000aa55"
    static let heartbeatFrameHex = "000055aa0000000200000009000000587b615f96a69a699ee142581f0a3270558e489b6cc0d38aa0c3eb5fff87eb921210089fa2f9fa339ebdfd389bea75d09872ea199e69c945742561e8269e1631590efea48a0091daa595a3a780fe13bd0e1fb48add0000aa55"
    static let controlDps201 = #"{"control":"send_ir","type":0,"head":"","key1":"1AQID"}"#
}

extension Data {
    var hex: String { map { String(format: "%02x", $0) }.joined() }
}

/// Decodifica los bytes de una trama Coolix (marca + espacio por bit, MSB primero).
func coolixBytes(_ signal: IRSignal) -> [UInt8] {
    let frameBits = signal.pulses[2..<98].enumerated()
        .filter { $0.offset.isMultiple(of: 2) == false }
        .map { $0.element > 1000 }
    return stride(from: 0, to: 48, by: 8).map { start in
        frameBits[start..<start + 8].reduce(0) { $0 << 1 | ($1 ? 1 : 0) }
    }
}

@Suite("Encoders IR")
struct EncoderTests {
    @Test("Samsung32 power reproduce el código validado en la TV")
    func samsungPower() {
        let signal = Samsung32Encoder.signal(address: 7, command: 2)
        #expect(TuyaIRCodec.base64(signal) == Vectors.samsungPowerBase64)
    }

    @Test("NEC extendido vol+ reproduce el código grabado del Logitech Z607")
    func logitechVolUp() {
        let signal = NECEncoder.signal(address: 0x8070, command: 199)
        #expect(TuyaIRCodec.base64(signal) == Vectors.logitechVolUpBase64)
    }

    @Test("Coolix frío 24 °C ventilador 3 = B23F40 (capturado del control original)")
    func coolixCapturedState() {
        let state = ACState(power: true, mode: .cool, temperature: 24, fan: .three)
        #expect(CoolixEncoder.code(for: state) == 0xB23F40)
    }

    @Test("Coolix: estado por defecto de IRremoteESP8266 (auto 25 °C) = B21FC8")
    func coolixDefaultState() {
        let state = ACState(power: true, mode: .auto, temperature: 25, fan: .three)
        #expect(CoolixEncoder.code(for: state) == 0xB21FC8)
    }

    @Test("Coolix apagado usa el comando especial B27BE0")
    func coolixOff() {
        #expect(CoolixEncoder.code(for: ACState(power: false)) == CoolixEncoder.offCode)
    }

    @Test("Coolix: cada byte va seguido de su complemento y la trama se repite")
    func coolixFrameLayout() {
        let signal = CoolixEncoder.signal(code: 0xB23F40)
        #expect(coolixBytes(signal) == [0xB2, 0x4D, 0x3F, 0xC0, 0x40, 0xBF])
        #expect(signal.pulses.count == 2 * (2 + 96 + 2))
    }

    @Test("Coolix: el paso de aleta se envía una sola vez, como el control original")
    func coolixLouverStepSingleFrame() throws {
        let signal = try IRCodeCatalog(learnedCodes: [:]).signal(for: .acAction(.louverStep))
        #expect(signal.pulses.count == 2 + 96 + 2)
        #expect(coolixBytes(signal) == [0xB2, 0x4D, 0x0F, 0xF0, 0xE0, 0x1F])
    }

    @Test("Coolix: temperatura fuera de rango se acota a 17…30")
    func coolixClampsTemperature() {
        let tooHot = ACState(power: true, mode: .cool, temperature: 40, fan: .auto)
        let max = ACState(power: true, mode: .cool, temperature: 30, fan: .auto)
        #expect(CoolixEncoder.code(for: tooHot) == CoolixEncoder.code(for: max))
    }
}

@Suite("Formato Tuya")
struct TuyaFormatTests {
    @Test("base64 de pulsos ida y vuelta")
    func codecRoundTrip() throws {
        let signal = IRSignal(pulses: [9000, 4500, 563, 1688, 30000])
        #expect(try TuyaIRCodec.signal(fromBase64: TuyaIRCodec.base64(signal)) == signal)
    }

    @Test("base64 inválido da error descriptivo")
    func codecInvalid() {
        #expect(throws: TuyaIRCodecError.self) { try TuyaIRCodec.signal(fromBase64: "no es base64!") }
    }

    @Test("Paquete CONTROL idéntico byte a byte al de tinytuya")
    func controlFrame() throws {
        let builder = TuyaMessageBuilder(deviceId: Vectors.deviceId, localKey: Vectors.localKey)
        let frame = try builder.control(dps201: Vectors.controlDps201, sequence: 1, timestamp: 1_700_000_000)
        #expect(frame.hex == Vectors.controlFrameHex)
    }

    @Test("Paquete HEARTBEAT idéntico byte a byte al de tinytuya")
    func heartbeatFrame() throws {
        let builder = TuyaMessageBuilder(deviceId: Vectors.deviceId, localKey: Vectors.localKey)
        #expect(try builder.heartbeat(sequence: 2).hex == Vectors.heartbeatFrameHex)
    }

    @Test("decode extrae paquetes completos y conserva el resto")
    func decodeFrames() {
        let frame = TuyaFrame.encode(sequence: 7, command: .heartbeat, payload: Data([0, 0, 0, 0]))
        var buffer = frame + frame.prefix(10)
        let decoded = TuyaFrame.decode(from: &buffer)
        #expect(decoded == [TuyaReceivedFrame(sequence: 7, command: 9, payload: Data([0, 0, 0, 0]))])
        #expect(buffer.count == 10)
    }

    @Test("AES cifra y descifra")
    func cryptoRoundTrip() throws {
        let plain = Data("hola emisor".utf8)
        let encrypted = try TuyaCrypto.encrypt(plain, key: Vectors.localKey)
        #expect(try TuyaCrypto.decrypt(encrypted, key: Vectors.localKey) == plain)
    }

    @Test("local key de largo incorrecto se rechaza")
    func invalidKey() {
        #expect(throws: TuyaCryptoError.self) { try TuyaCrypto.encrypt(Data(), key: Data("corta".utf8)) }
    }
}

@Suite("Catálogo de códigos")
struct CatalogTests {
    @Test("encendido del parlante sin código grabado da error")
    func missingSpeakerPower() {
        let catalog = IRCodeCatalog(learnedCodes: [:])
        #expect(throws: IRCodeCatalogError.self) { try catalog.signal(for: .speaker(.power)) }
    }

    @Test("encendido del parlante usa el código grabado")
    func learnedSpeakerPower() throws {
        let learned = IRSignal(pulses: [1, 2, 3])
        let catalog = IRCodeCatalog(learnedCodes: ["logitech_z607.power": learned])
        #expect(try catalog.signal(for: .speaker(.power)) == learned)
    }

    @Test("DeviceCommand se serializa y deserializa")
    func commandCodable() throws {
        let command = DeviceCommand.ac(ACState(power: true, mode: .heat, temperature: 22, fan: .two))
        let decoded = try JSONDecoder().decode(DeviceCommand.self, from: JSONEncoder().encode(command))
        #expect(decoded == command)
    }
}

@Suite("Escenas")
struct SceneTests {
    @Test("varios cambios seguidos del aire quedan como un paso con el estado final")
    func coalescesACChanges() {
        var recorder = SceneRecorder()
        recorder.record(.ac(ACState(power: true, mode: .cool, temperature: 24)))
        recorder.record(.ac(ACState(power: true, mode: .cool, temperature: 23)))
        recorder.record(.ac(ACState(power: true, mode: .cool, temperature: 22)))
        #expect(recorder.steps.map(\.command) == [.ac(ACState(power: true, mode: .cool, temperature: 22))])
    }

    @Test("el mismo botón repetido suma repeticiones")
    func countsRepeats() {
        var recorder = SceneRecorder()
        for _ in 0..<5 { recorder.record(.speaker(.volUp)) }
        #expect(recorder.steps.count == 1)
        #expect(recorder.steps[0].repeatCount == 5)
    }

    @Test("encender no se agrupa: dos toques son dos pasos")
    func powerIsNotRepeated() {
        var recorder = SceneRecorder()
        recorder.record(.tv(.powerOn))
        recorder.record(.tv(.powerOn))
        #expect(recorder.steps.count == 2)
    }

    @Test("comandos distintos quedan en orden")
    func keepsOrder() {
        var recorder = SceneRecorder()
        recorder.record(.tv(.powerOn))
        recorder.record(.ac(ACState(power: true)))
        recorder.record(.tv(.volUp))
        recorder.record(.ac(ACState(power: false)))
        #expect(recorder.steps.map(\.command) == [.tv(.powerOn), .ac(ACState(power: true)), .tv(.volUp), .ac(ACState(power: false))])
    }

    @Test("una escena se serializa y deserializa")
    func sceneCodable() throws {
        let scene = HomeScene(name: "Modo peli", symbol: "film", steps: [
            SceneStep(command: .tv(.powerOn)),
            SceneStep(command: .speaker(.volUp), repeatCount: 3, delayAfterMs: 0),
        ])
        let decoded = try JSONDecoder().decode(HomeScene.self, from: JSONEncoder().encode(scene))
        #expect(decoded == scene)
    }
}
