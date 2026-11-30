import AppKit
import Carbon

/// 全局热键（Carbon RegisterEventHotKey，不依赖 Accessibility）
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var onFire: (() -> Void)?

    private let signature: OSType = 0x44434B50 // 'DCKP'
    private let hotKeyID: UInt32 = 1

    private init() {}

    /// Option + Space
    func registerOptionSpace(handler: @escaping () -> Void) {
        unregister()
        onFire = handler

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { (_, event, userData) -> OSStatus in
                guard let userData else { return noErr }
                let center = Unmanaged<HotKeyCenter>.fromOpaque(userData).takeUnretainedValue()
                var hk = EventHotKeyID()
                GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hk
                )
                if hk.signature == center.signature, hk.id == center.hotKeyID {
                    DispatchQueue.main.async { center.onFire?() }
                }
                return noErr
            },
            1,
            &eventType,
            userData,
            &handlerRef
        )

        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(kVK_Space),
            UInt32(optionKey),
            EventHotKeyID(signature: signature, id: hotKeyID),
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr {
            hotKeyRef = ref
        } else {
            NSLog("DesktopCockpit: RegisterEventHotKey failed \(status)")
        }
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
        onFire = nil
    }
}
