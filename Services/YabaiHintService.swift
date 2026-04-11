import Foundation

@MainActor
public final class YabaiHintService {
    public var onMessage: ((YabaiBridgeMessage) -> Void)?

    private let log: AppLogger
    private var observer: NSObjectProtocol?

    public init(logRouter: LogRouter = .shared) {
        self.log = AppLogger.make(category: "yabai", router: logRouter)
    }

    public func start() {
        observer = DistributedNotificationCenter.default().addObserver(
            forName: YabaiBridgeMessage.notificationName,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }
            do {
                let message = try YabaiBridgeMessage.decode(userInfo: notification.userInfo)
                Task { @MainActor [weak self] in
                    self?.onMessage?(message)
                }
            } catch {
                self.log.warning("Dropped malformed bridge payload", metadata: ["error": error.localizedDescription])
            }
        }
    }
}
