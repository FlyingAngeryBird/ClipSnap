import Carbon.HIToolbox
import OSLog

@MainActor
final class HotKeyService: HotKeyServiceProtocol {
    private var registration: Registration?

    func register(
        historyShortcut: HotKeyShortcut,
        captureShortcut: HotKeyShortcut,
        handler: @escaping @MainActor (HotKeyAction) -> Void
    ) {
        if registration == nil { registration = Registration() }
        registration?.handler = handler
        registration?.bind(history: historyShortcut, capture: captureShortcut)
    }

    func unregisterAll() {
        registration = nil
    }

    private final class Registration {
        private struct Binding {
            let shortcut: HotKeyShortcut
            let reference: EventHotKeyRef
        }

        private static let logger = Logger(subsystem: "com.clipsnap.app", category: "hotkey")
        private static let signature: OSType = 0x43534E50 // CSNP
        private static let actions: [(UInt32, HotKeyAction)] = [(1, .toggleHistory), (2, .startCapture)]

        private var eventHandler: EventHandlerRef?
        private var bindings: [UInt32: Binding] = [:]
        var handler: (@MainActor (HotKeyAction) -> Void)?

        init?() {
            var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            let status = InstallEventHandler(
                GetApplicationEventTarget(), Self.handleEvent, 1, &eventType,
                Unmanaged.passUnretained(self).toOpaque(), &eventHandler
            )
            guard status == noErr else {
                Self.logger.error("Could not install hotkey event handler: \(status)")
                return nil
            }
        }

        deinit {
            removeBindings()
            if let eventHandler { RemoveEventHandler(eventHandler) }
        }

        func bind(history: HotKeyShortcut, capture: HotKeyShortcut) {
            let desired: [(UInt32, HotKeyShortcut)] = [(1, history), (2, capture)]
            guard desired.contains(where: { id, shortcut in
                guard let current = bindings[id]?.shortcut else { return true }
                return current.keyCode != shortcut.keyCode || current.modifiers != shortcut.modifiers
            }) else { return }

            let previous = bindings.mapValues(\.shortcut)
            removeBindings()
            for (id, shortcut) in desired {
                bind(id, to: shortcut)
            }
            // A shortcut can already be reserved by macOS or another application.
            for (id, _) in desired where bindings[id] == nil {
                if let shortcut = previous[id] { bind(id, to: shortcut) }
            }
        }

        private func bind(_ id: UInt32, to shortcut: HotKeyShortcut) {
            var reference: EventHotKeyRef?
            let status = RegisterEventHotKey(
                shortcut.keyCode, shortcut.modifiers, EventHotKeyID(signature: Self.signature, id: id),
                GetApplicationEventTarget(), 0, &reference
            )
            guard status == noErr, let reference else {
                Self.logger.error("Could not register shortcut \(shortcut.displayLabel, privacy: .public): \(status)")
                return
            }
            bindings[id] = Binding(shortcut: shortcut, reference: reference)
        }

        private func removeBindings() {
            for binding in bindings.values { UnregisterEventHotKey(binding.reference) }
            bindings.removeAll()
        }

        private static let handleEvent: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let status = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier
            )
            guard status == noErr, identifier.signature == Registration.signature,
                  let action = Registration.actions.first(where: { $0.0 == identifier.id })?.1
            else { return OSStatus(eventNotHandledErr) }

            let registration = Unmanaged<Registration>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated { registration.handler?(action) }
            return noErr
        }
    }
}
