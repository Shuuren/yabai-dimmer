import Carbon.HIToolbox
import Foundation

@MainActor
public final class HotKeyService {
    public enum Action: Int, CaseIterable, Sendable {
        case toggle = 1
        case increaseIntensity = 2
        case decreaseIntensity = 3
    }

    public var onAction: ((Action) -> Void)?

    private static var sharedHandler: HotKeyService?
    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [Action: EventHotKeyRef] = [:]

    public init() {}

    public func configure(enabled: Bool, shortcuts: AppConfig.Shortcuts) {
        if eventHandlerRef == nil {
            installHandler()
        }

        unregisterAll()
        guard enabled else { return }

        register(action: .toggle, descriptor: shortcuts.toggle)
        register(action: .increaseIntensity, descriptor: shortcuts.increaseIntensity)
        register(action: .decreaseIntensity, descriptor: shortcuts.decreaseIntensity)
    }

    public func unregisterAll() {
        for ref in hotKeyRefs.values {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
    }

    private func installHandler() {
        HotKeyService.sharedHandler = self
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ in
                guard let service = HotKeyService.sharedHandler else { return noErr }
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard status == noErr, let action = Action(rawValue: Int(hotKeyID.id)) else {
                    return noErr
                }
                service.onAction?(action)
                return noErr
            },
            1,
            &eventType,
            nil,
            &eventHandlerRef
        )
    }

    private func register(action: Action, descriptor: ShortcutDescriptor?) {
        guard let descriptor else { return }
        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x5944424D), id: UInt32(action.rawValue))
        let status = RegisterEventHotKey(
            descriptor.keyCode,
            descriptor.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )

        guard status == noErr, let ref else {
            return
        }
        hotKeyRefs[action] = ref
    }
}
