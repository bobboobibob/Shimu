import Carbon.HIToolbox
import CoreGraphics

/// Ends standby when Esc is pressed three times in a row.
///
/// Uses a listen-only event tap, so Esc still reaches the frontmost app and AI agents can keep using it.
/// The tap exists only during standby; Shimu never watches the keyboard otherwise.
@MainActor
final class LiveStandbyExitShortcutMonitor: StandbyExitShortcutMonitoring {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var detector = RepeatedKeyPressDetector(keyCode: Int64(kVK_Escape))
    private var onTrigger: (@MainActor () -> Void)?

    isolated deinit {
        stop()
    }

    var isAuthorized: Bool {
        CGPreflightListenEventAccess()
    }

    func requestAuthorization() {
        _ = CGRequestListenEventAccess()
    }

    func start(onTrigger: @escaping @MainActor () -> Void) -> Bool {
        stop()
        guard let eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: CGEventMask(1 << CGEventType.keyDown.rawValue),
            callback: standbyExitShortcutTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            return false
        }

        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        // The main run loop delivers the callback on the main thread, which `handle` relies on.
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)
        self.eventTap = eventTap
        self.runLoopSource = runLoopSource
        self.onTrigger = onTrigger
        detector.reset()
        return true
    }

    func stop() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            CFMachPortInvalidate(eventTap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        onTrigger = nil
        detector.reset()
    }

    fileprivate func handle(type: CGEventType, keyCode: Int64, isAutorepeat: Bool, timestamp: UInt64) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // macOS turns a tap off when it is slow or on some secure input changes; turn it back on.
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
        case .keyDown:
            if detector.registerKeyDown(keyCode: keyCode, isAutorepeat: isAutorepeat, timestamp: timestamp) {
                onTrigger?()
            }
        default:
            break
        }
    }
}

private nonisolated func standbyExitShortcutTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
    let isAutorepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
    let timestamp = event.timestamp
    // `stop()` invalidates the tap before the monitor goes away, so the unretained reference is valid here.
    let monitor = Unmanaged<LiveStandbyExitShortcutMonitor>.fromOpaque(userInfo).takeUnretainedValue()
    MainActor.assumeIsolated {
        monitor.handle(type: type, keyCode: keyCode, isAutorepeat: isAutorepeat, timestamp: timestamp)
    }
    return Unmanaged.passUnretained(event)
}
