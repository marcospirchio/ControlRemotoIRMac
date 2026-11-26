import ControlCore
import SwiftUI

/// Fila de escenas debajo del living: un clic la ejecuta, clic derecho para editar o borrar.
struct ScenesBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(model.scenes) { scene in
                    SceneChip(scene: scene)
                }
                Button {
                    model.startRecording()
                } label: {
                    Label(model.scenes.isEmpty ? "Nueva escena" : "Nueva", systemImage: "plus")
                        .labelStyle(.titleAndIcon)
                        .padding(.horizontal, model.scenes.isEmpty ? 10 : 2)
                }
                .buttonStyle(ChipStyle(prominent: false))
                .help("Grabar una escena: tocá los botones de los controles y se anotan como pasos")
            }
            .padding(.horizontal, 2)
        }
        .scrollClipDisabled()
    }
}

private struct SceneChip: View {
    @Environment(AppModel.self) private var model
    let scene: HomeScene

    var body: some View {
        let isRunning = model.runningSceneID == scene.id
        Button {
            Task { await model.run(scene) }
        } label: {
            HStack(spacing: 5) {
                if isRunning {
                    ProgressView().controlSize(.mini)
                    Text("\(model.runningStep + 1)/\(scene.steps.count)")
                        .monospacedDigit()
                } else {
                    Image(systemName: scene.symbol)
                }
                Text(scene.name)
            }
        }
        .buttonStyle(ChipStyle(prominent: isRunning))
        .disabled(model.runningSceneID != nil && !isRunning)
        .help("Ejecutar \"\(scene.name)\" · clic derecho para editar")
        .contextMenu {
            Button("Ejecutar") { Task { await model.run(scene) } }
            Button("Editar…") { model.edit(scene) }
            Divider()
            Button("Borrar", role: .destructive) { model.delete(scene) }
        }
    }
}

struct ChipStyle: ButtonStyle {
    var prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .background(
                Capsule().fill(prominent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary))
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
            .pressEffect(configuration.isPressed)
    }
}

/// Aviso fijo arriba del panel mientras se graba una escena.
struct RecordingBanner: View {
    @Environment(AppModel.self) private var model
    @State private var blink = false

    var body: some View {
        let count = model.recorder?.steps.count ?? 0
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle()
                    .fill(.red)
                    .frame(width: 8, height: 8)
                    .opacity(blink ? 0.3 : 1)
                    .onAppear {
                        withAnimation(.easeInOut(duration: 0.8).repeatForever()) { blink = true }
                    }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Grabando · \(count) \(count == 1 ? "paso" : "pasos")")
                        .font(.system(size: 12, weight: .semibold))
                        .contentTransition(.numericText())
                        .animation(.snappy, value: count)
                    Text("Usá los controles: los botones se anotan y no envían nada.")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Button("Cancelar") { model.cancelRecording() }
                    .controlSize(.small)
                Button("Terminar") { model.finishRecording() }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .disabled(count == 0)
            }

            if model.awaitingTVPowerChoice {
                HStack(spacing: 6) {
                    Image(systemName: "tv")
                    Text("¿La escena enciende o apaga la TV?")
                        .font(.system(size: 11, weight: .medium))
                    Spacer(minLength: 4)
                    Button("Encender") { model.chooseTVPower(on: true) }
                    Button("Apagar") { model.chooseTVPower(on: false) }
                    Button {
                        model.cancelTVPowerChoice()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.borderless)
                    .help("No agregar este paso")
                }
                .controlSize(.small)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.red.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.red.opacity(0.35)))
        .animation(.snappy, value: model.awaitingTVPowerChoice)
    }
}
