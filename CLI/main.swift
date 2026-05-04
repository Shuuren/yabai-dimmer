import Foundation
import YabaiDimmerCore

do {
    let arguments = Array(CommandLine.arguments.dropFirst())
    guard let command = arguments.first else {
        throw YabaiBridgeError.unsupportedCommand("missing command")
    }

    switch command {
    case "status":
        try printStatus()
    case "reload-config":
        try post(message: YabaiBridgeMessage(action: .reloadConfig))
    case "enable":
        try post(message: YabaiBridgeMessage(action: .enable))
    case "disable":
        try post(message: YabaiBridgeMessage(action: .disable))
    case "toggle":
        try post(message: YabaiBridgeMessage(action: .toggle))
    case "pause":
        let seconds = parsePauseSeconds(arguments: Array(arguments.dropFirst()))
        try post(message: YabaiBridgeMessage(action: .pause, seconds: seconds))
    case "show-settings":
        try post(message: YabaiBridgeMessage(action: .showSettings))
    case "request-accessibility":
        try post(message: YabaiBridgeMessage(action: .requestAccessibility))
    case "increase-intensity":
        try post(message: YabaiBridgeMessage(action: .increaseIntensity))
    case "decrease-intensity":
        try post(message: YabaiBridgeMessage(action: .decreaseIntensity))
    case "signal":
        let payload = try parseSignal(arguments: Array(arguments.dropFirst()))
        try post(message: payload)
    default:
        throw YabaiBridgeError.unsupportedCommand(command)
    }
} catch {
    FileHandle.standardError.write(Data("error: \(error.localizedDescription)\n".utf8))
    exit(1)
}

private func printStatus() throws {
    let data = try Data(contentsOf: FileLocations.diagnosticsFile)
    let string = String(decoding: data, as: UTF8.self)
    print(string)
}

private func parsePauseSeconds(arguments: [String]) -> Int {
    guard
        let secondsIndex = arguments.firstIndex(of: "--seconds"),
        arguments.indices.contains(secondsIndex + 1),
        let parsed = Int(arguments[secondsIndex + 1])
    else {
        return 300
    }

    return parsed
}

private func parseSignal(arguments: [String]) throws -> YabaiBridgeMessage {
    guard let first = arguments.first, let event = YabaiHintEvent(rawValue: first) else {
        throw YabaiBridgeError.unsupportedCommand("signal")
    }

    var windowID: Int?
    if let index = arguments.firstIndex(of: "--window-id"),
       arguments.indices.contains(index + 1) {
        windowID = Int(arguments[index + 1])
    }

    return YabaiBridgeMessage(action: .signal, event: event, windowID: windowID)
}

private func post(message: YabaiBridgeMessage) throws {
    let userInfo = try message.encodedUserInfo()
    DistributedNotificationCenter.default().postNotificationName(
        YabaiBridgeMessage.notificationName,
        object: nil,
        userInfo: userInfo,
        deliverImmediately: true
    )
}
