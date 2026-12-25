import Carbon.HIToolbox

/// Registers a single system-wide hotkey via Carbon and invokes `onHotKey` /
/// `onHotKeyReleased` on the main thread when it is pressed / released.
/// Default: Control+Shift+Space (same default shortcut Skydive uses).
final class HotKeyManager {
    /// Called on the main thread each time the registered hotkey is pressed.
    var onHotKey: (@MainActor () -> Void)?
    /// Called on the main thread each time the registered hotkey is released
    /// (for push-to-talk: hold to listen, release to stop).
    var onHotKeyReleased: (@MainActor () -> Void)?

    private let keyCode: UInt32
    private let modifiers: UInt32
    private let hotKeyID: EventHotKeyID
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private(set) var isRegistered = false

    /// Four-character code 'STAR' used as the signature of our EventHotKeyID.
    private static let signature: OSType = 0x53544152

    init(
        keyCode: UInt32 = UInt32(kVK_Space), // 49 (Space)
        modifiers: UInt32 = UInt32(controlKey | shiftKey), // Control+Shift+Space
        onHotKey: (@MainActor () -> Void)? = nil,
        onHotKeyReleased: (@MainActor () -> Void)? = nil
    ) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.onHotKey = onHotKey
        self.onHotKeyReleased = onHotKeyReleased
        self.hotKeyID = EventHotKeyID(signature: Self.signature, id: 1)
        register()
    }

    deinit {
        unregister()
    }

    /// Installs the Carbon event handler and registers the hotkey.
    /// Prints the failing OSStatus and returns false if either step fails.
    @discardableResult
    func register() -> Bool {
        guard !isRegistered else { return true }

        var eventTypes = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
        ]
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            hotKeyEventHandler,
            eventTypes.count,
            &eventTypes,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
        guard installStatus == noErr else {
            eventHandlerRef = nil
            print("HotKeyManager: InstallEventHandler failed (OSStatus \(installStatus))")
            return false
        }

        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        guard registerStatus == noErr else {
            hotKeyRef = nil
            if let eventHandlerRef {
                _ = RemoveEventHandler(eventHandlerRef)
                self.eventHandlerRef = nil
            }
            print("HotKeyManager: RegisterEventHotKey failed (OSStatus \(registerStatus))")
            return false
        }

        isRegistered = true
        return true
    }

    /// Unregisters the hotkey and removes the Carbon event handler.
    func unregister() {
        if let hotKeyRef {
            _ = UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandlerRef {
            _ = RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
        isRegistered = false
    }

    @MainActor
    fileprivate func handleHotKey(signature: OSType, id: UInt32, released: Bool) -> Bool {
        guard signature == Self.signature, id == hotKeyID.id else { return false }
        if released {
            onHotKeyReleased?()
        } else {
            onHotKey?()
        }
        return true
    }
}

/// C callback for the Carbon event handler. Carbon passes no closure context,
/// so the manager is forwarded through `userData`. Application event handlers
/// run on the main thread.
private func hotKeyEventHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event,
          let userData else {
        return OSStatus(eventNotHandledErr)
    }

    var pressedID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        UInt32(kEventParamDirectObject),
        UInt32(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &pressedID
    )
    guard status == noErr else { return status }

    let released = GetEventKind(event) == UInt32(kEventHotKeyReleased)
    let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
    let handled = MainActor.assumeIsolated {
        manager.handleHotKey(signature: pressedID.signature, id: pressedID.id, released: released)
    }
    return handled ? noErr : OSStatus(eventNotHandledErr)
}
