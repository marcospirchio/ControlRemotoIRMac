public enum TVKey: String, Codable, CaseIterable, Sendable {
    case power, powerOn, powerOff
    case volUp, volDown, mute
    case chUp, chDown
    case up, down, left, right, ok
    case back, home, menu, exit, source
    case guide, channelList
}

public enum SpeakerKey: String, Codable, CaseIterable, Sendable {
    case power, volUp, volDown, mute, bluetooth, next, previous
}

/// Todo comando que la app puede enviar. Se persiste en escenas y programaciones.
public enum DeviceCommand: Codable, Equatable, Sendable {
    case tv(TVKey)
    case speaker(SpeakerKey)
    case ac(ACState)
    case acAction(ACAction)
}
