import ControlCore
import Foundation
import Observation

/// Emisor guardado en `blaster.json`. La local key va aparte, en el llavero.
struct BlasterSettings: Codable, Equatable {
    var deviceId: String
    var host: String
}

/// Estado de la app y composición de servicios (DI manual). Las vistas solo hablan con este modelo.
@MainActor
@Observable
final class AppModel {
    static let keychain = KeychainStore(service: "ControlMac.tuya")
    /// Espera antes de mandar el estado del aire, para no disparar un IR por cada clic de temperatura.
    static let acSendDelay: Duration = .milliseconds(350)

    private(set) var settings: BlasterSettings?
    private(set) var connection: ConnectionStatus = .disconnected
    private(set) var lastError: String?
    private(set) var acState: ACState
    /// Comandos enviándose ahora mismo (el visor del aire muestra el ícono de transmisión).
    private(set) var sendsInFlight = 0

    private let settingsStore = JSONStore<BlasterSettings>(fileName: "blaster.json")
    private let acStore = JSONStore<ACState>(fileName: "ac_state.json")
    private let catalog: IRCodeCatalog
    private var client: TuyaClient?
    private var executor: CommandExecutor?
    private var statusTask: Task<Void, Never>?
    private var pendingACSend: Task<Void, Never>?

    var isConfigured: Bool { executor != nil }
    var isTransmitting: Bool { sendsInFlight > 0 }

    init() {
        catalog = IRCodeCatalog(learnedCodes: Self.bundledLearnedCodes())
        acState = (try? acStore.load()) ?? ACState()
        do {
            settings = try settingsStore.load()
            if let settings, let key = try Self.keychain.string(for: settings.deviceId) {
                try connect(BlasterConfig(deviceId: settings.deviceId, host: settings.host, localKey: key))
            }
        } catch {
            lastError = Self.message(for: error)
        }
    }

    // MARK: - Comandos

    func send(_ command: DeviceCommand) async {
        guard let executor else {
            lastError = "Configurá el emisor IR en Ajustes."
            return
        }
        sendsInFlight += 1
        defer { sendsInFlight -= 1 }
        do {
            try await executor.run(command)
            lastError = nil
        } catch {
            lastError = Self.message(for: error)
        }
    }

    /// Cambia el estado del aire en el panel y lo envía (con una pequeña espera para agrupar clics seguidos).
    /// Con el aire apagado solo se guarda: se aplica al prenderlo.
    func updateAC(_ change: (inout ACState) -> Void) {
        let wasOn = acState.power
        change(&acState)
        let range = ACState.temperatureRange
        acState.temperature = min(max(acState.temperature, range.lowerBound), range.upperBound)
        guard acState.power || wasOn else {
            saveACState()
            return
        }
        pendingACSend?.cancel()
        let state = acState
        pendingACSend = Task {
            try? await Task.sleep(for: Self.acSendDelay)
            guard !Task.isCancelled else { return }
            await send(.ac(state))
            if lastError == nil { saveACState() }
        }
    }

    // MARK: - Configuración del emisor

    func configure(_ config: BlasterConfig) throws {
        let newSettings = BlasterSettings(deviceId: config.deviceId, host: config.host)
        try connect(config)
        try Self.keychain.set(config.localKey, for: config.deviceId)
        try settingsStore.save(newSettings)
        settings = newSettings
        lastError = nil
    }

    func storedLocalKey() -> String {
        guard let settings else { return "" }
        return (try? Self.keychain.string(for: settings.deviceId)) ?? ""
    }

    private func connect(_ config: BlasterConfig) throws {
        let newClient = try TuyaClient(config: config)
        statusTask?.cancel()
        if let oldClient = client { Task { await oldClient.stop() } }

        client = newClient
        executor = CommandExecutor(catalog: catalog, client: newClient)
        statusTask = Task { [weak self] in
            for await status in newClient.statusUpdates {
                self?.connection = status
            }
        }
        Task { await newClient.start() }
    }

    // MARK: - Helpers

    private func saveACState() {
        try? acStore.save(acState)
    }

    private static func bundledLearnedCodes() -> [String: IRSignal] {
        guard let url = Bundle.main.url(forResource: "learned_codes", withExtension: "json") else { return [:] }
        return (try? IRCodeCatalog.loadLearnedCodes(from: url)) ?? [:]
    }

    static func message(for error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}
