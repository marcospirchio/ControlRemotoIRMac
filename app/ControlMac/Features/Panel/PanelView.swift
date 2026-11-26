import ControlCore
import SwiftUI

/// Contenido del ícono de la barra de menú: el living y, al tocar un aparato, su control.
struct PanelView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings
    @State private var selected: Appliance?

    var body: some View {
        VStack(spacing: 10) {
            header

            if let error = model.lastError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if model.isRecording {
                RecordingBanner()
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            ZStack {
                if model.sceneDraft != nil {
                    SceneEditorView().transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    switch selected {
                    case nil:
                        home.transition(.move(edge: .leading).combined(with: .opacity))
                    case .tv:
                        TVRemoteView().transition(.move(edge: .trailing).combined(with: .opacity))
                    case .ac:
                        ACRemoteView().transition(.move(edge: .trailing).combined(with: .opacity))
                    case .speaker:
                        SpeakerRemoteView().transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(12)
        .frame(width: 340)
        .animation(.snappy(duration: 0.3), value: selected)
        .animation(.snappy(duration: 0.3), value: model.sceneDraft?.id)
        .animation(.snappy(duration: 0.3), value: model.isRecording)
        // Al abrir el editor (terminar de grabar), volver al inicio para que al salir se vea el living.
        .onChange(of: model.sceneDraft?.id) { _, id in if id != nil { selected = nil } }
    }

    private var header: some View {
        HStack {
            if model.sceneDraft != nil {
                Text(model.scenes.contains { $0.id == model.sceneDraft?.id } ? "Editar escena" : "Nueva escena")
                    .font(.system(size: 13, weight: .bold))
            } else if let selected {
                Button {
                    self.selected = nil
                } label: {
                    Label("Living", systemImage: "chevron.left")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.borderless)
                .keyboardShortcut(.cancelAction)
                Spacer()
                Text(selected.title)
                    .font(.system(size: 13, weight: .bold))
            } else {
                Text("ControlMac")
                    .font(.system(size: 13, weight: .bold))
            }
            Spacer()
            ConnectionBadge(status: model.connection, isConfigured: model.isConfigured)
        }
    }

    private var home: some View {
        VStack(spacing: 10) {
            LivingRoomView { selected = $0 }

            if model.isRecording {
                Text("Tocá un aparato y usá sus botones.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(height: 26)
            } else {
                ScenesBar()
            }

            HStack {
                Button("Ajustes…") {
                    NSApp.activate()
                    openSettings()
                }
                Spacer()
                Button("Salir") { NSApp.terminate(nil) }
            }
            .buttonStyle(.borderless)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
    }
}

/// Estado de la conexión con el emisor IR (F7).
struct ConnectionBadge: View {
    let status: ConnectionStatus
    let isConfigured: Bool

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(text)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .help(detail ?? text)
    }

    private var text: String {
        guard isConfigured else { return "Sin configurar" }
        switch status {
        case .connected: return "Conectado"
        case .connecting: return "Conectando…"
        case .disconnected: return "Desconectado"
        case .unreachable: return "No responde"
        }
    }

    private var detail: String? {
        if case .unreachable(let reason) = status { return reason }
        return nil
    }

    private var color: Color {
        guard isConfigured else { return .gray }
        switch status {
        case .connected: return .green
        case .connecting: return .yellow
        case .disconnected: return .gray
        case .unreachable: return .red
        }
    }
}
