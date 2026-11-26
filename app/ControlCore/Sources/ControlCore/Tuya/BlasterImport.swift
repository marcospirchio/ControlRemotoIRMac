import Foundation

public enum BlasterImportError: Error, LocalizedError {
    case noBlaster
    case missingIP

    public var errorDescription: String? {
        switch self {
        case .noBlaster: "El archivo no tiene un emisor IR (categoría wnykq)."
        case .missingIP: "El emisor IR del archivo no tiene IP. Cargala a mano."
        }
    }
}

extension BlasterConfig {
    private struct DeviceEntry: Decodable {
        let id: String
        let key: String
        let ip: String?
        let category: String?
    }

    /// Lee el emisor IR del `devices.json` que genera `tinytuya wizard` (ver `scripts/`).
    public static func importingTinyTuyaDevices(_ data: Data) throws -> BlasterConfig {
        let devices = try JSONDecoder().decode([DeviceEntry].self, from: data)
        guard let blaster = devices.first(where: { $0.category == "wnykq" }) else { throw BlasterImportError.noBlaster }
        guard let ip = blaster.ip, !ip.isEmpty else { throw BlasterImportError.missingIP }
        return BlasterConfig(deviceId: blaster.id, host: ip, localKey: blaster.key)
    }
}
