import ControlCore
import SwiftUI

/// Los aparatos del living. Cada uno abre su propio control.
enum Appliance: String, CaseIterable, Identifiable {
    case tv, ac, speaker

    var id: Self { self }

    var title: String {
        switch self {
        case .tv: "TV"
        case .ac: "Aire"
        case .speaker: "Parlante"
        }
    }
}

/// Tecla de un control remoto: envía `command` al tocarla. Con `repeats`, lo repite mientras se mantiene
/// apretada (volumen, flechas, mover aletas). El aspecto lo define cada control con `face(isPressed)`.
struct RemoteKey<Face: View>: View {
    static var repeatInterval: Duration { .milliseconds(200) }
    static var maxRepeats: Int { 30 }

    @Environment(AppModel.self) private var model
    let command: DeviceCommand
    let help: String
    var repeats = false
    @ViewBuilder let face: (_ isPressed: Bool) -> Face

    @State private var repeatTask: Task<Void, Never>?

    var body: some View {
        if repeats {
            face(repeatTask != nil)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in startRepeating() }
                        .onEnded { _ in stopRepeating() }
                )
                .help(help)
                .accessibilityLabel(help)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { Task { await model.send(command) } }
        } else {
            Button(help) { Task { await model.send(command) } }
                .buttonStyle(FaceButtonStyle(face: face))
                .help(help)
        }
    }

    private func startRepeating() {
        guard repeatTask == nil else { return }
        repeatTask = Task {
            // El primer envío sale siempre, aunque el toque sea más corto que el arranque de la tarea.
            await model.send(command)
            for _ in 1..<Self.maxRepeats {
                try? await Task.sleep(for: Self.repeatInterval)
                guard !Task.isCancelled else { return }
                await model.send(command)
            }
        }
    }

    private func stopRepeating() {
        repeatTask?.cancel()
        repeatTask = nil
    }
}

/// Estilo de botón que delega todo el dibujo en `face(isPressed)`.
struct FaceButtonStyle<Face: View>: ButtonStyle {
    let face: (Bool) -> Face

    func makeBody(configuration: Configuration) -> some View {
        face(configuration.isPressed)
            .contentShape(Rectangle())
    }
}

extension View {
    /// Hundimiento leve al apretar, común a todas las teclas.
    func pressEffect(_ isPressed: Bool) -> some View {
        scaleEffect(isPressed ? 0.93 : 1)
            .animation(.easeOut(duration: 0.1), value: isPressed)
    }
}

extension CaseIterable where Self: Equatable, AllCases.Index == Int {
    /// Siguiente opción, volviendo a la primera (botones MODO / VENT. del aire).
    var next: Self {
        let all = Self.allCases
        let index = all.firstIndex(of: self) ?? 0
        return all[(index + 1) % all.count]
    }
}
