import ControlCore
import SwiftUI

/// Control del aire al estilo del original: cuerpo blanco con visor LCD que muestra el último estado enviado.
struct ACRemoteView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let state = model.acState
        VStack(spacing: 14) {
            ACDisplay(state: state, isTransmitting: model.isTransmitting) { mode in
                model.updateAC { $0.mode = mode }
            }

            HStack(spacing: 14) {
                Button("Encender / apagar") { model.updateAC { $0.power.toggle() } }
                    .buttonStyle(FaceButtonStyle { pressed in
                        PillKey(title: "ON/OFF", symbol: "power", pressed: pressed,
                                tint: state.power ? Color(red: 0.2, green: 0.55, blue: 0.95) : nil)
                    })
                    .help(state.power ? "Apagar" : "Encender")
                TemperatureRocker(temperature: state.temperature) { newValue in
                    model.updateAC { $0.temperature = newValue }
                }
            }

            HStack(spacing: 10) {
                Button("Modo") { model.updateAC { $0.mode = $0.mode.next } }
                    .buttonStyle(FaceButtonStyle { PillKey(title: "MODO", symbol: "circle.grid.cross", pressed: $0) })
                    .help("Cambiar modo (también podés tocar el ícono en el visor)")
                Button("Ventilador") { model.updateAC { $0.fan = $0.fan.next } }
                    .buttonStyle(FaceButtonStyle { PillKey(title: "VENT.", symbol: "fan", pressed: $0) })
                    .disabled(state.mode.forcesAutoFan)
                    .opacity(state.mode.forcesAutoFan ? 0.45 : 1)
                    .help(state.mode.forcesAutoFan ? "En este modo el aire usa ventilador automático" : "Velocidad del ventilador")
            }

            HStack(spacing: 10) {
                RemoteKey(command: .acAction(.swing), help: "Swing automático (activar / desactivar)") { pressed in
                    PillKey(title: "SWING", symbol: "arrow.up.and.down.circle", pressed: pressed)
                }
                RemoteKey(command: .acAction(.louverStep), help: "Mover aletas un paso (mantener para repetir)",
                          repeats: true) { pressed in
                    PillKey(title: "ALETAS", symbol: "arrow.up.and.down", pressed: pressed)
                }
            }
        }
        .padding(18)
        .frame(width: 270)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.98), Color(white: 0.88)], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        )
        .environment(\.colorScheme, .light)
    }
}

// MARK: - Visor

private enum LCD {
    static let background = Color(red: 0.72, green: 0.78, blue: 0.66)
    static let ink = Color(red: 0.11, green: 0.15, blue: 0.10)
    /// Segmentos apagados que se ven tenues, como en un LCD real.
    static let ghost = ink.opacity(0.09)
}

private struct ACDisplay: View {
    let state: ACState
    let isTransmitting: Bool
    let onSelectMode: (ACMode) -> Void

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                ForEach(ACMode.allCases, id: \.self) { mode in
                    Button(mode.label) { onSelectMode(mode) }
                        .buttonStyle(FaceButtonStyle { pressed in
                            VStack(spacing: 1) {
                                Image(systemName: mode.symbol).font(.system(size: 12, weight: .semibold))
                                Text(mode.shortLabel).font(.system(size: 7, weight: .bold))
                            }
                            .foregroundStyle(isOn(mode) ? LCD.ink : LCD.ghost)
                            .pressEffect(pressed)
                        })
                        .help(mode.label)
                }
                Spacer(minLength: 0)
                Image(systemName: "dot.radiowaves.up.forward")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(isTransmitting ? LCD.ink : LCD.ghost)
                    .help("Transmitiendo")
            }

            HStack(alignment: .bottom, spacing: 0) {
                FanIndicator(fan: state.mode.forcesAutoFan ? .auto : state.fan, isOn: state.power)
                Spacer()
                SevenSegmentNumber(value: state.power ? state.temperature : nil)
                Text("°C")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(state.power ? LCD.ink : LCD.ghost)
                    .padding(.leading, 3)
                    .padding(.bottom, 30)
            }

            HStack {
                Text(state.power ? "ÚLTIMO ESTADO ENVIADO" : "APAGADO")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(LCD.ink.opacity(0.55))
                Spacer()
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(LCD.background.opacity(state.power ? 1 : 0.8))
                .shadow(color: .black.opacity(0.25), radius: 1, x: 0, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.black.opacity(0.25), lineWidth: 1.5)
        )
        .animation(.easeOut(duration: 0.15), value: isTransmitting)
    }

    private func isOn(_ mode: ACMode) -> Bool {
        state.power && state.mode == mode
    }
}

private struct FanIndicator: View {
    let fan: ACFan
    let isOn: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(1...3, id: \.self) { level in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(isOn && level <= filledBars ? LCD.ink : LCD.ghost)
                        .frame(width: 6, height: CGFloat(6 + level * 5))
                }
            }
            Text("AUTO")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(isOn && fan == .auto ? LCD.ink : LCD.ghost)
            Text("FAN")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(isOn ? LCD.ink.opacity(0.55) : LCD.ghost)
        }
    }

    private var filledBars: Int {
        switch fan {
        case .auto: 0
        case .one: 1
        case .two: 2
        case .three: 3
        }
    }
}

/// Dos dígitos de 7 segmentos; `nil` deja solo los segmentos fantasma.
private struct SevenSegmentNumber: View {
    let value: Int?

    var body: some View {
        HStack(spacing: 6) {
            SevenSegmentDigit(digit: value.map { $0 / 10 })
            SevenSegmentDigit(digit: value.map { $0 % 10 })
        }
    }
}

private struct SevenSegmentDigit: View {
    static let width: CGFloat = 30
    static let height: CGFloat = 54
    static let thickness: CGFloat = 6

    /// Segmentos encendidos por dígito: a (arriba), b, c, d (abajo), e, f, g (medio).
    private static let segmentsByDigit: [Int: Set<Character>] = [
        0: ["a", "b", "c", "d", "e", "f"], 1: ["b", "c"], 2: ["a", "b", "g", "e", "d"],
        3: ["a", "b", "g", "c", "d"], 4: ["f", "g", "b", "c"], 5: ["a", "f", "g", "c", "d"],
        6: ["a", "f", "g", "e", "d", "c"], 7: ["a", "b", "c"], 8: ["a", "b", "c", "d", "e", "f", "g"],
        9: ["a", "b", "c", "d", "f", "g"],
    ]

    let digit: Int?

    var body: some View {
        let lit = digit.flatMap { Self.segmentsByDigit[$0] } ?? []
        let w = Self.width, h = Self.height, t = Self.thickness
        let horizontal = CGSize(width: w - t * 1.4, height: t)
        let vertical = CGSize(width: t, height: h / 2 - t * 1.1)
        let segments: [(Character, CGSize, CGPoint)] = [
            ("a", horizontal, CGPoint(x: w / 2, y: t / 2)),
            ("g", horizontal, CGPoint(x: w / 2, y: h / 2)),
            ("d", horizontal, CGPoint(x: w / 2, y: h - t / 2)),
            ("f", vertical, CGPoint(x: t / 2, y: h / 4 + t / 4)),
            ("b", vertical, CGPoint(x: w - t / 2, y: h / 4 + t / 4)),
            ("e", vertical, CGPoint(x: t / 2, y: h * 3 / 4 - t / 4)),
            ("c", vertical, CGPoint(x: w - t / 2, y: h * 3 / 4 - t / 4)),
        ]
        ZStack {
            ForEach(segments, id: \.0) { name, size, center in
                Capsule()
                    .fill(lit.contains(name) ? LCD.ink : LCD.ghost)
                    .frame(width: size.width, height: size.height)
                    .position(center)
            }
        }
        .frame(width: w, height: h)
        .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.08, d: 1, tx: 4, ty: 0))
    }
}

// MARK: - Teclas

private struct PillKey: View {
    let title: String
    let symbol: String
    let pressed: Bool
    var tint: Color?

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold))
            Text(title).font(.system(size: 10, weight: .bold))
        }
        .foregroundStyle(tint == nil ? Color(white: 0.3) : .white)
        .frame(maxWidth: .infinity, minHeight: 34)
        .background(
            Capsule()
                .fill(tint ?? Color(white: pressed ? 0.86 : 0.97))
                .shadow(color: .black.opacity(pressed ? 0.05 : 0.2), radius: pressed ? 0 : 2, y: pressed ? 0 : 1.5)
        )
        .overlay(Capsule().strokeBorder(.black.opacity(0.08)))
        .pressEffect(pressed)
    }
}

private struct TemperatureRocker: View {
    let temperature: Int
    let onChange: (Int) -> Void

    var body: some View {
        let range = ACState.temperatureRange
        HStack(spacing: 0) {
            half(symbol: "minus", help: "Bajar temperatura", enabled: temperature > range.lowerBound) {
                onChange(temperature - 1)
            }
            Text("TEMP")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color(white: 0.45))
                .fixedSize()
            half(symbol: "plus", help: "Subir temperatura", enabled: temperature < range.upperBound) {
                onChange(temperature + 1)
            }
        }
        .background(
            Capsule()
                .fill(Color(white: 0.97))
                .shadow(color: .black.opacity(0.2), radius: 2, y: 1.5)
        )
        .overlay(Capsule().strokeBorder(.black.opacity(0.08)))
    }

    private func half(symbol: String, help: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(help, action: action)
            .buttonStyle(FaceButtonStyle { pressed in
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color(white: 0.3))
                    .frame(width: 38, height: 34)
                    .background(Capsule().fill(.black.opacity(pressed ? 0.08 : 0)))
            })
            .disabled(!enabled)
            .opacity(enabled ? 1 : 0.35)
            .help(help)
    }
}

extension ACMode {
    var label: String {
        switch self {
        case .cool: "Frío"
        case .heat: "Calor"
        case .dry: "Seco"
        case .fan: "Ventilación"
        case .auto: "Automático"
        }
    }

    /// Texto bajo el ícono del visor.
    var shortLabel: String {
        switch self {
        case .cool: "FRÍO"
        case .heat: "CALOR"
        case .dry: "SECO"
        case .fan: "VENT"
        case .auto: "AUTO"
        }
    }

    var symbol: String {
        switch self {
        case .cool: "snowflake"
        case .heat: "sun.max"
        case .dry: "drop"
        case .fan: "fan"
        case .auto: "a.circle"
        }
    }

    /// Coolix ignora la velocidad en seco y automático (ver ARCHITECTURE.md, edge cases).
    var forcesAutoFan: Bool { self == .dry || self == .auto }
}
