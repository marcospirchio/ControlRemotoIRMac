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

    // Escenas
    private(set) var scenes: [HomeScene]
    /// Distinto de `nil` mientras se graba una escena: los botones anotan pasos en vez de enviar.
    private(set) var recorder: SceneRecorder?
    /// Se tocó el encendido de la TV grabando: falta elegir encender o apagar.
    private(set) var awaitingTVPowerChoice = false
    private(set) var runningSceneID: UUID?
    private(set) var runningStep = 0
    /// Escena abierta en el editor (nueva o existente).
    var sceneDraft: HomeScene?

    private let settingsStore = JSONStore<BlasterSettings>(fileName: "blaster.json")
    private let acStore = JSONStore<ACState>(fileName: "ac_state.json")
    private let sceneStore = JSONStore<[HomeScene]>(fileName: "scenes.json")
    /// Escena que se estaba editando al empezar a grabar (para "Grabar más pasos").
    private var recordingBase: HomeScene?
    /// Estado del aire antes de grabar: grabar no cambia el último estado enviado.
    private var acStateBeforeRecording: ACState?
    private let catalog: IRCodeCatalog
    private var client: TuyaClient?
    private var executor: CommandExecutor?
    private var statusTask: Task<Void, Never>?
    private var pendingACSend: Task<Void, Never>?

    var isConfigured: Bool { executor != nil }
    var isTransmitting: Bool { sendsInFlight > 0 }
    var isRecording: Bool { recorder != nil }

    init() {
        catalog = IRCodeCatalog(learnedCodes: Self.bundledLearnedCodes())
        acState = (try? acStore.load()) ?? ACState()
        scenes = (try? sceneStore.load()) ?? []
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
        if recorder != nil {
            record(command)
            return
        }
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
        if recorder != nil {
            recorder?.record(.ac(acState))
            return
        }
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

    // MARK: - Escenas

    /// Empieza a grabar. Con `base` (desde el editor) los pasos nuevos se agregan a los que ya tiene.
    func startRecording(extending base: HomeScene? = nil) {
        pendingACSend?.cancel()
        recordingBase = base
        recorder = SceneRecorder(steps: base?.steps ?? [])
        acStateBeforeRecording = acState
        sceneDraft = nil
    }

    func chooseTVPower(on: Bool) {
        awaitingTVPowerChoice = false
        recorder?.record(.tv(on ? .powerOn : .powerOff))
    }

    func cancelTVPowerChoice() {
        awaitingTVPowerChoice = false
    }

    /// Termina de grabar y abre el editor con los pasos grabados.
    func finishRecording() {
        guard let recorder else { return }
        var draft = recordingBase ?? HomeScene(name: "Escena \(scenes.count + 1)")
        draft.steps = recorder.steps
        endRecording()
        sceneDraft = draft
    }

    func cancelRecording() {
        let base = recordingBase
        endRecording()
        sceneDraft = base
    }

    func edit(_ scene: HomeScene) {
        sceneDraft = scene
    }

    func discardDraft() {
        sceneDraft = nil
    }

    /// Guarda la escena del editor. Devuelve el error a mostrar, o `nil` si se guardó.
    func saveDraft() -> String? {
        guard var draft = sceneDraft else { return nil }
        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !draft.name.isEmpty else { return "Poné un nombre a la escena." }
        guard draft.name.count <= HomeScene.nameMaxLength else {
            return "El nombre puede tener hasta \(HomeScene.nameMaxLength) caracteres."
        }
        guard !draft.steps.isEmpty else { return "La escena necesita al menos un paso." }

        var updated = scenes
        if let index = updated.firstIndex(where: { $0.id == draft.id }) {
            updated[index] = draft
        } else {
            updated.append(draft)
        }
        do {
            try sceneStore.save(updated)
        } catch {
            return "No se pudo guardar: \(Self.message(for: error))"
        }
        scenes = updated
        sceneDraft = nil
        return nil
    }

    func delete(_ scene: HomeScene) {
        let updated = scenes.filter { $0.id != scene.id }
        do {
            try sceneStore.save(updated)
            scenes = updated
            if sceneDraft?.id == scene.id { sceneDraft = nil }
        } catch {
            lastError = "No se pudo borrar la escena: \(Self.message(for: error))"
        }
    }

    func run(_ scene: HomeScene) async {
        guard let executor else {
            lastError = "Configurá el emisor IR en Ajustes."
            return
        }
        guard runningSceneID == nil else { return }
        runningSceneID = scene.id
        runningStep = 0
        sendsInFlight += 1
        defer {
            runningSceneID = nil
            sendsInFlight -= 1
        }
        do {
            try await executor.run(scene) { [weak self] step in
                await self?.setRunningStep(step)
            }
            lastError = nil
            applyACState(from: scene)
        } catch {
            let step = scene.steps[error.stepIndex]
            lastError = "\(scene.name): falló el paso \(error.stepIndex + 1) (\(step.command.title)). \(error.reason)"
        }
    }

    private func setRunningStep(_ step: Int) {
        runningStep = step
    }

    private func record(_ command: DeviceCommand) {
        if command == .tv(.power) {
            awaitingTVPowerChoice = true
        } else {
            recorder?.record(command)
        }
    }

    private func endRecording() {
        recorder = nil
        recordingBase = nil
        awaitingTVPowerChoice = false
        if let previous = acStateBeforeRecording { acState = previous }
        acStateBeforeRecording = nil
    }

    /// Después de una escena, el panel del aire muestra el último estado que envió.
    private func applyACState(from scene: HomeScene) {
        let lastAC = scene.steps.reversed().lazy.compactMap { step -> ACState? in
            if case .ac(let state) = step.command { return state }
            return nil
        }.first
        guard let lastAC else { return }
        acState = lastAC
        saveACState()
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
