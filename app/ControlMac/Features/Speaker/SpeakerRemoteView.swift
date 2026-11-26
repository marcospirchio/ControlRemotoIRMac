import ControlCore
import SwiftUI

/// Control del parlante: disco grafito con aro (volumen arriba/abajo, pista izquierda/derecha) y encendido al centro.
struct SpeakerRemoteView: View {
    static let diameter: CGFloat = 210
    static let ringOffset: CGFloat = 74
    static let accent = Color(red: 0.25, green: 0.6, blue: 1)

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Color(white: 0.22), Color(white: 0.10)], center: .center,
                                         startRadius: 10, endRadius: Self.diameter / 2))
                    .shadow(color: .black.opacity(0.4), radius: 12, y: 5)
                Circle()
                    .strokeBorder(Self.accent.opacity(0.35), lineWidth: 1.5)
                    .padding(36)

                ringKey(.speaker(.volUp), "plus", "Subir volumen", x: 0, y: -Self.ringOffset, repeats: true)
                ringKey(.speaker(.volDown), "minus", "Bajar volumen", x: 0, y: Self.ringOffset, repeats: true)
                ringKey(.speaker(.previous), "backward.end.fill", "Anterior", x: -Self.ringOffset, y: 0)
                ringKey(.speaker(.next), "forward.end.fill", "Siguiente", x: Self.ringOffset, y: 0)

                RemoteKey(command: .speaker(.power), help: "Encender / apagar") { pressed in
                    Image(systemName: "power")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Self.accent)
                        .frame(width: 70, height: 70)
                        .background(Circle().fill(Color(white: pressed ? 0.26 : 0.17)))
                        .overlay(Circle().strokeBorder(.white.opacity(0.08)))
                        .shadow(color: Self.accent.opacity(pressed ? 0.6 : 0.15), radius: pressed ? 10 : 4)
                        .pressEffect(pressed)
                }
            }
            .frame(width: Self.diameter, height: Self.diameter)

            HStack(spacing: 12) {
                RemoteKey(command: .speaker(.mute), help: "Silenciar") { pressed in
                    BarKey(title: "Mute", symbol: "speaker.slash.fill", pressed: pressed)
                }
                RemoteKey(command: .speaker(.bluetooth), help: "Bluetooth") { pressed in
                    BarKey(title: "Bluetooth", symbol: "dot.radiowaves.left.and.right", pressed: pressed)
                }
            }
            .frame(width: Self.diameter)
        }
        .padding(.vertical, 8)
        .environment(\.colorScheme, .dark)
    }

    private func ringKey(_ command: DeviceCommand, _ symbol: String, _ help: String,
                         x: CGFloat, y: CGFloat, repeats: Bool = false) -> some View {
        RemoteKey(command: command, help: help, repeats: repeats) { pressed in
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white.opacity(pressed ? 1 : 0.8))
                .frame(width: 46, height: 46)
                .background(Circle().fill(Self.accent.opacity(pressed ? 0.35 : 0)))
                .pressEffect(pressed)
        }
        .offset(x: x, y: y)
    }
}

private struct BarKey: View {
    let title: String
    let symbol: String
    let pressed: Bool

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(Capsule().fill(Color(white: pressed ? 0.30 : 0.18)))
            .overlay(Capsule().strokeBorder(.white.opacity(0.08)))
            .pressEffect(pressed)
    }
}
