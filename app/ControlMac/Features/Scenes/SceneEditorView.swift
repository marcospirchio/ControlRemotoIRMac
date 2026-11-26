import ControlCore
import SwiftUI

/// Editor de la escena abierta (`AppModel.sceneDraft`): nombre, ícono y pasos.
struct SceneEditorView: View {
    static let symbols = [
        "sparkles", "film", "moon.zzz", "sun.max", "snowflake", "flame",
        "music.note", "tv", "gamecontroller", "bed.double", "cup.and.saucer", "power",
    ]
    static let delayOptionsMs = [0, 400, 1_000, 2_000, 5_000, 10_000]

    @Environment(AppModel.self) private var model
    @State private var error: String?
    @State private var confirmingDelete = false

    var body: some View {
        if let draft = model.sceneDraft {
            content(Binding(get: { model.sceneDraft ?? draft }, set: { model.sceneDraft = $0 }))
        }
    }

    private func content(_ scene: Binding<HomeScene>) -> some View {
        let isSaved = model.scenes.contains { $0.id == scene.wrappedValue.id }
        return VStack(alignment: .leading, spacing: 10) {
            TextField("Nombre (ej: Modo peli)", text: scene.name)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13, weight: .semibold))

            HStack(spacing: 2) {
                ForEach(Self.symbols, id: \.self) { symbol in
                    let isSelected = scene.wrappedValue.symbol == symbol
                    Button {
                        scene.wrappedValue.symbol = symbol
                    } label: {
                        Image(systemName: symbol)
                            .font(.system(size: 11))
                            .frame(width: 24, height: 24)
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .background(Circle().fill(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.clear)))
                    }
                    .buttonStyle(.plain)
                }
            }

            steps(scene)

            HStack {
                Button {
                    model.startRecording(extending: scene.wrappedValue)
                } label: {
                    Label("Grabar más", systemImage: "record.circle")
                }
                Button {
                    Task { await model.run(scene.wrappedValue) }
                } label: {
                    Label("Probar", systemImage: "play.fill")
                }
                .disabled(scene.wrappedValue.steps.isEmpty || model.runningSceneID != nil)
                .help("Ejecuta los pasos ahora, sin guardar")
                Spacer()
            }
            .controlSize(.small)

            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
            }

            HStack {
                if isSaved {
                    Button(confirmingDelete ? "¿Borrar? Confirmar" : "Borrar", role: .destructive) {
                        if confirmingDelete {
                            model.delete(scene.wrappedValue)
                        } else {
                            confirmingDelete = true
                        }
                    }
                    .foregroundStyle(.red)
                }
                Spacer()
                Button("Cancelar") { model.discardDraft() }
                Button("Guardar") { error = model.saveDraft() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.small)
        }
    }

    @ViewBuilder
    private func steps(_ scene: Binding<HomeScene>) -> some View {
        let count = scene.wrappedValue.steps.count
        if count == 0 {
            Text("Sin pasos. Tocá \"Grabar más\" y usá los controles.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 60)
                .background(RoundedRectangle(cornerRadius: 8).fill(.quaternary.opacity(0.5)))
        } else {
            List {
                ForEach(Array(scene.wrappedValue.steps.enumerated()), id: \.element.id) { index, step in
                    StepRow(step: binding(for: step, in: scene), number: index + 1, isLast: index == count - 1) {
                        scene.wrappedValue.steps.removeAll { $0.id == step.id }
                    }
                }
                .onMove { scene.wrappedValue.steps.move(fromOffsets: $0, toOffset: $1) }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(height: min(CGFloat(count) * 34 + 4, 210))
            .background(RoundedRectangle(cornerRadius: 8).fill(.quaternary.opacity(0.5)))
            Text("Arrastrá los pasos para cambiar el orden.")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
    }

    /// Binding por id (no por posición), para que borrar o mover pasos no apunte al paso equivocado.
    private func binding(for step: SceneStep, in scene: Binding<HomeScene>) -> Binding<SceneStep> {
        Binding(
            get: { scene.wrappedValue.steps.first { $0.id == step.id } ?? step },
            set: { updated in
                guard let index = scene.wrappedValue.steps.firstIndex(where: { $0.id == step.id }) else { return }
                scene.wrappedValue.steps[index] = updated
            }
        )
    }
}

private struct StepRow: View {
    @Binding var step: SceneStep
    let number: Int
    let isLast: Bool
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text("\(number)")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.secondary)
                .frame(width: 14)
            Image(systemName: step.command.symbol)
                .font(.system(size: 11))
                .frame(width: 16)
            Text(step.command.title)
                .font(.system(size: 11))
                .lineLimit(1)
                .truncationMode(.tail)
                .help(step.command.title)
            Spacer(minLength: 2)

            if step.command.isRepeatable {
                Menu("×\(step.repeatCount)") {
                    ForEach([1, 2, 3, 5, 10, 15, 20], id: \.self) { count in
                        Button("×\(count)") { step.repeatCount = count }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Cuántas veces se envía")
            }

            if !isLast {
                Menu {
                    ForEach(SceneEditorView.delayOptionsMs, id: \.self) { ms in
                        Button(Self.format(ms)) { step.delayAfterMs = ms }
                    }
                } label: {
                    Label(Self.format(step.delayAfterMs), systemImage: "timer")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Pausa antes del paso siguiente")
            }

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 10))
            }
            .buttonStyle(.borderless)
            .help("Quitar paso")
        }
        .frame(height: 26)
    }

    static func format(_ ms: Int) -> String {
        "\((Double(ms) / 1000).formatted(.number.precision(.fractionLength(0...1)))) s"
    }
}
