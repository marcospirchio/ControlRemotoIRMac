import ControlCore

/// Textos e íconos de los comandos, para mostrar los pasos de una escena.
extension DeviceCommand {
    var title: String {
        switch self {
        case .tv(let key): "TV: \(key.title)"
        case .speaker(let key): "Parlante: \(key.title)"
        case .ac(let state): "Aire: \(state.summary)"
        case .acAction(.swing): "Aire: swing automático"
        case .acAction(.louverStep): "Aire: mover aletas"
        }
    }

    var symbol: String {
        switch self {
        case .tv: "tv"
        case .speaker: "hifispeaker"
        case .ac, .acAction: "air.conditioner.horizontal"
        }
    }
}

extension TVKey {
    var title: String {
        switch self {
        case .power: "encender / apagar"
        case .powerOn: "encender"
        case .powerOff: "apagar"
        case .volUp: "volumen +"
        case .volDown: "volumen −"
        case .mute: "silenciar"
        case .chUp: "canal +"
        case .chDown: "canal −"
        case .up: "arriba"
        case .down: "abajo"
        case .left: "izquierda"
        case .right: "derecha"
        case .ok: "OK"
        case .back: "volver"
        case .home: "inicio"
        case .menu: "menú"
        case .exit: "salir"
        case .source: "fuente"
        case .guide: "guía"
        case .channelList: "lista de canales"
        }
    }
}

extension SpeakerKey {
    var title: String {
        switch self {
        case .power: "encender / apagar"
        case .volUp: "volumen +"
        case .volDown: "volumen −"
        case .mute: "silenciar"
        case .bluetooth: "bluetooth"
        case .next: "siguiente"
        case .previous: "anterior"
        }
    }
}

extension ACState {
    /// "frío 24° · vent. auto" o "apagar".
    var summary: String {
        guard power else { return "apagar" }
        let fanText = mode.forcesAutoFan ? "" : " · vent. \(fan.label.lowercased())"
        return "\(mode.label.lowercased()) \(temperature)°\(fanText)"
    }
}

extension ACFan {
    var label: String {
        switch self {
        case .auto: "Auto"
        case .one: "1"
        case .two: "2"
        case .three: "3"
        }
    }
}
