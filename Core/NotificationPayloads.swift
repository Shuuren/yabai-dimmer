import Foundation

public enum BridgeAction: String, Codable, Sendable {
    case status
    case reloadConfig = "reload-config"
    case enable
    case disable
    case toggle
    case pause
    case showSettings = "show-settings"
    case requestAccessibility = "request-accessibility"
    case increaseIntensity = "increase-intensity"
    case decreaseIntensity = "decrease-intensity"
    case signal
}

public struct YabaiBridgeMessage: Codable, Equatable, Sendable {
    public static let notificationName = Notification.Name("com.renshuuuu.yabaidimmer.bridge")
    public static let userInfoKey = "message"

    public var action: BridgeAction
    public var seconds: Int?
    public var event: YabaiHintEvent?
    public var windowID: Int?
    public var sentAt: Date

    public init(
        action: BridgeAction,
        seconds: Int? = nil,
        event: YabaiHintEvent? = nil,
        windowID: Int? = nil,
        sentAt: Date = Date()
    ) {
        self.action = action
        self.seconds = seconds
        self.event = event
        self.windowID = windowID
        self.sentAt = sentAt
    }

    public func encodedUserInfo() throws -> [AnyHashable: Any] {
        let data = try JSONEncoder().encode(self)
        guard let string = String(data: data, encoding: .utf8) else {
            throw YabaiBridgeError.sendFailure("Unable to encode JSON as UTF-8 string.")
        }
        return [Self.userInfoKey: string]
    }

    public static func decode(userInfo: [AnyHashable: Any]?) throws -> YabaiBridgeMessage {
        guard
            let payload = userInfo?[Self.userInfoKey] as? String,
            let data = payload.data(using: .utf8)
        else {
            throw YabaiBridgeError.malformedPayload
        }

        do {
            return try JSONDecoder().decode(Self.self, from: data)
        } catch {
            throw YabaiBridgeError.sendFailure(error.localizedDescription)
        }
    }
}
