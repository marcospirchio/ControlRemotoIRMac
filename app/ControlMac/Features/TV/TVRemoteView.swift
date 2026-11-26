import ControlCore
import SwiftUI

/// Control de la TV: cuerpo oscuro alargado, aro de navegación y balancines de volumen y canal.
struct TVRemoteView: View {
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                RemoteKey(command: .tv(.power), help: "Encender / apagar") { pressed in
                    RoundKey(symbol: "power", pressed: pressed, size: 38, fill: Color(red: 0.85, green: 0.2, blue: 0.2))
                }
                Spacer()
                RemoteKey(command: .tv(.source), help: "Fuente") { pressed in
                    RoundKey(symbol: "rectangle.portrait.and.arrow.right", pressed: pressed, size: 34)
                }
            }

            NavigationRing()

            HStack(spacing: 18) {
                Rocker(title: "VOL", up: .tv(.volUp), down: .tv(.volDown), upHelp: "Subir volumen",
                       downHelp: "Bajar volumen", upSymbol: "plus", downSymbol: "minus")
                VStack(spacing: 12) {
                    RemoteKey(command: .tv(.mute), help: "Silenciar") { pressed in
                        RoundKey(symbol: "speaker.slash.fill", pressed: pressed, size: 34)
                    }
                    RemoteKey(command: .tv(.home), help: "Inicio") { pressed in
                        RoundKey(symbol: "house.fill", pressed: pressed, size: 34)
                    }
                }
                Rocker(title: "CH", up: .tv(.chUp), down: .tv(.chDown), upHelp: "Canal siguiente",
                       downHelp: "Canal anterior", upSymbol: "chevron.up", downSymbol: "chevron.down", repeats: false)
            }

            HStack(spacing: 14) {
                RemoteKey(command: .tv(.back), help: "Volver") { pressed in
                    RoundKey(symbol: "arrow.uturn.backward", pressed: pressed, size: 32)
                }
                RemoteKey(command: .tv(.menu), help: "Menú") { pressed in
                    RoundKey(symbol: "line.3.horizontal", pressed: pressed, size: 32)
                }
                RemoteKey(command: .tv(.exit), help: "Salir") { pressed in
                    RoundKey(symbol: "xmark", pressed: pressed, size: 32)
                }
            }

            HStack(spacing: 10) {
                RemoteKey(command: .tv(.channelList), help: "Lista de canales (menú lateral)") { pressed in
                    TextKey(title: "Canales", symbol: "sidebar.left", pressed: pressed)
                }
                RemoteKey(command: .tv(.guide), help: "Guía de programación (pantalla completa)") { pressed in
                    TextKey(title: "Guía", symbol: "rectangle.split.1x2", pressed: pressed)
                }
            }
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 22)
        .frame(width: 236)
        .background(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.20), Color(white: 0.10)], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .strokeBorder(.white.opacity(0.08))
        )
        .environment(\.colorScheme, .dark)
    }
}

private struct NavigationRing: View {
    static let diameter: CGFloat = 150
    static let arrowOffset: CGFloat = 54

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(white: 0.24))
                .overlay(Circle().strokeBorder(.white.opacity(0.06)))
            arrow(.tv(.up), "chevron.up", "Arriba", x: 0, y: -Self.arrowOffset)
            arrow(.tv(.down), "chevron.down", "Abajo", x: 0, y: Self.arrowOffset)
            arrow(.tv(.left), "chevron.left", "Izquierda", x: -Self.arrowOffset, y: 0)
            arrow(.tv(.right), "chevron.right", "Derecha", x: Self.arrowOffset, y: 0)
            RemoteKey(command: .tv(.ok), help: "OK") { pressed in
                Circle()
                    .fill(Color(white: pressed ? 0.42 : 0.32))
                    .frame(width: 58, height: 58)
                    .overlay(Text("OK").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white))
                    .pressEffect(pressed)
            }
        }
        .frame(width: Self.diameter, height: Self.diameter)
    }

    private func arrow(_ command: DeviceCommand, _ symbol: String, _ help: String, x: CGFloat, y: CGFloat) -> some View {
        RemoteKey(command: command, help: help, repeats: true) { pressed in
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white.opacity(pressed ? 1 : 0.75))
                .frame(width: 40, height: 40)
                .background(Circle().fill(.white.opacity(pressed ? 0.15 : 0)))
                .pressEffect(pressed)
        }
        .offset(x: x, y: y)
    }
}

/// Balancín vertical (VOL / CH).
private struct Rocker: View {
    let title: String
    let up: DeviceCommand
    let down: DeviceCommand
    let upHelp: String
    let downHelp: String
    let upSymbol: String
    let downSymbol: String
    var repeats = true

    var body: some View {
        VStack(spacing: 0) {
            half(up, upSymbol, upHelp)
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white.opacity(0.6))
            half(down, downSymbol, downHelp)
        }
        .frame(width: 44)
        .background(Capsule().fill(Color(white: 0.26)))
    }

    private func half(_ command: DeviceCommand, _ symbol: String, _ help: String) -> some View {
        RemoteKey(command: command, help: help, repeats: repeats) { pressed in
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 40)
                .background(Capsule().fill(.white.opacity(pressed ? 0.18 : 0)))
                .pressEffect(pressed)
        }
    }
}

/// Tecla alargada con ícono y texto (lista de canales, guía).
private struct TextKey: View {
    let title: String
    let symbol: String
    let pressed: Bool

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white.opacity(0.85))
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(Capsule().fill(Color(white: pressed ? 0.40 : 0.28)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.08)))
            .pressEffect(pressed)
    }
}

private struct RoundKey: View {
    let symbol: String
    let pressed: Bool
    let size: CGFloat
    var fill = Color(white: 0.28)

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.38, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(fill.opacity(pressed ? 0.7 : 1)))
            .overlay(Circle().strokeBorder(.white.opacity(0.08)))
            .pressEffect(pressed)
    }
}
