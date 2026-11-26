import ControlCore
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    @State private var deviceId = ""
    @State private var host = ""
    @State private var localKey = ""
    @State private var feedback: Feedback?
    @State private var isImporting = false
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section {
                TextField("ID del dispositivo", text: $deviceId)
                TextField("IP", text: $host)
                SecureField("Local key", text: $localKey)
                HStack {
                    Button("Importar devices.json…") { isImporting = true }
                    Spacer()
                    Button("Guardar") { save(BlasterConfig(deviceId: trimmed(deviceId), host: trimmed(host),
                                                           localKey: trimmed(localKey))) }
                        .keyboardShortcut(.defaultAction)
                        .disabled([deviceId, host, localKey].contains { trimmed($0).isEmpty })
                }
                if let feedback {
                    Label(feedback.message, systemImage: feedback.isError ? "xmark.octagon.fill" : "checkmark.circle.fill")
                        .foregroundStyle(feedback.isError ? .red : .green)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text("Emisor IR")
            } footer: {
                Text("La local key se guarda en el llavero de macOS. devices.json lo genera `tinytuya wizard` en scripts/.")
                    .foregroundStyle(.secondary)
            }

            Section("General") {
                Toggle("Abrir al iniciar sesión", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear(perform: loadCurrent)
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            importDevices(result)
        }
    }

    private func loadCurrent() {
        deviceId = model.settings?.deviceId ?? ""
        host = model.settings?.host ?? ""
        localKey = model.storedLocalKey()
    }

    private func importDevices(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let config = try BlasterConfig.importingTinyTuyaDevices(Data(contentsOf: url))
            deviceId = config.deviceId
            host = config.host
            localKey = config.localKey
            save(config)
        } catch {
            feedback = Feedback(message: AppModel.message(for: error), isError: true)
        }
    }

    private func save(_ config: BlasterConfig) {
        do {
            try model.configure(config)
            feedback = Feedback(message: "Emisor guardado. Conectando…", isError: false)
        } catch {
            feedback = Feedback(message: AppModel.message(for: error), isError: true)
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            feedback = Feedback(message: "Inicio automático: \(AppModel.message(for: error))", isError: true)
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    private func trimmed(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct Feedback {
    let message: String
    let isError: Bool
}
