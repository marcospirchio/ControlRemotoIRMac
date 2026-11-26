/// Punto único por el que pasan todos los comandos (panel, escenas, programaciones).
/// Los ejecuta de a uno, en el orden en que llegan: un clic durante un envío se encola detrás.
public actor CommandExecutor {
    private let catalog: IRCodeCatalog
    private let client: TuyaClient
    private var tail: Task<Void, Never>?

    public init(catalog: IRCodeCatalog, client: TuyaClient) {
        self.catalog = catalog
        self.client = client
    }

    public func run(_ command: DeviceCommand) async throws {
        let signal = try catalog.signal(for: command)
        let previous = tail
        let send = Task { [client] in
            await previous?.value
            try await client.sendIR(signal)
        }
        tail = Task { _ = await send.result }
        try await send.value
    }
}
