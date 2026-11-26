import Foundation

/// Guarda un valor `Codable` como archivo JSON (escritura atómica). Ver ARCHITECTURE.md, ADR-4.
public struct JSONStore<Value: Codable>: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// `~/Library/Application Support/ControlMac/<fileName>` (dentro del contenedor si la app tiene sandbox).
    public init(fileName: String) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.init(url: base.appendingPathComponent("ControlMac", isDirectory: true).appendingPathComponent(fileName))
    }

    /// `nil` si el archivo todavía no existe.
    public func load() throws -> Value? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(Value.self, from: Data(contentsOf: url))
    }

    public func save(_ value: Value) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(value).write(to: url, options: .atomic)
    }
}
