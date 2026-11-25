import ControlCore
import Foundation

let usage = """
Uso: cmc <aparato> <comando> [opciones]   (ejecutar desde la raíz del repo)

  cmc tv <\(TVKey.allCases.map(\.rawValue).joined(separator: "|"))>
  cmc speaker <\(SpeakerKey.allCases.map(\.rawValue).joined(separator: "|"))>
  cmc ac off
  cmc ac <\(ACMode.allCases.map(\.rawValue).joined(separator: "|"))> <17-30> [\(ACFan.allCases.map(\.rawValue).joined(separator: "|"))]
  cmc ac <swing|louverStep>

Lee el emisor de scripts/devices.json y los códigos grabados de scripts/learned_codes.json.
"""

struct CLIError: Error, CustomStringConvertible {
    let description: String
}

struct DeviceEntry: Decodable {
    let id: String
    let key: String
    let ip: String?
    let category: String?
}

func parseCommand(_ args: [String]) throws -> DeviceCommand {
    guard args.count >= 2 else { throw CLIError(description: usage) }
    let (appliance, action) = (args[0], args[1])
    switch appliance {
    case "tv":
        guard let key = TVKey(rawValue: action) else { throw CLIError(description: "Tecla de TV desconocida: \(action)") }
        return .tv(key)
    case "speaker":
        guard let key = SpeakerKey(rawValue: action) else { throw CLIError(description: "Tecla de parlante desconocida: \(action)") }
        return .speaker(key)
    case "ac":
        if action == "off" { return .ac(ACState(power: false)) }
        if let acAction = ACAction(rawValue: action) { return .acAction(acAction) }
        guard let mode = ACMode(rawValue: action),
              args.count >= 3, let temperature = Int(args[2]), ACState.temperatureRange.contains(temperature)
        else { throw CLIError(description: "Uso: cmc ac <modo> <17-30> [ventilador]") }
        let fan = args.count >= 4 ? ACFan(rawValue: args[3]) : .auto
        guard let fan else { throw CLIError(description: "Ventilador desconocido: \(args[3])") }
        return .ac(ACState(power: true, mode: mode, temperature: temperature, fan: fan))
    default:
        throw CLIError(description: usage)
    }
}

func loadBlasterConfig(from url: URL) throws -> BlasterConfig {
    let devices = try JSONDecoder().decode([DeviceEntry].self, from: Data(contentsOf: url))
    guard let blaster = devices.first(where: { $0.category == "wnykq" }) else {
        throw CLIError(description: "No hay un emisor IR (categoría wnykq) en \(url.path)")
    }
    return BlasterConfig(deviceId: blaster.id, host: blaster.ip ?? "<ip-del-emisor>", localKey: blaster.key)
}

do {
    let command = try parseCommand(Array(CommandLine.arguments.dropFirst()))
    let scripts = URL(fileURLWithPath: "scripts", isDirectory: true)
    let catalog = IRCodeCatalog(
        learnedCodes: try IRCodeCatalog.loadLearnedCodes(from: scripts.appendingPathComponent("learned_codes.json"))
    )
    let client = try TuyaClient(config: loadBlasterConfig(from: scripts.appendingPathComponent("devices.json")))

    let started = ContinuousClock.now
    try await client.sendIR(catalog.signal(for: command))
    // Dar tiempo a que el paquete salga antes de cerrar el proceso.
    try await Task.sleep(for: .milliseconds(150))
    print("OK \(command) en \(ContinuousClock.now - started)")
    await client.stop()
} catch {
    let message = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}
