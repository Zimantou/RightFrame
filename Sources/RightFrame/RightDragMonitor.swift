import AppKit
import CoreGraphics
import RightFrameCore

protocol RightDragMonitorDelegate: AnyObject {
    func monitor(_ monitor: RightDragMonitor, didBeginAt point: CGPoint)
    func monitor(_ monitor: RightDragMonitor, didDragTo point: CGPoint)
    func monitor(_ monitor: RightDragMonitor, didEndAt point: CGPoint)
    /// Return true when the Escape key was consumed (a frame was cleared).
    func monitorDidRequestClear(_ monitor: RightDragMonitor) -> Bool
    /// Return true when a mouse-down outside the frame should dismiss it (and be swallowed).
    func monitor(_ monitor: RightDragMonitor, shouldDismissOnClickAt point: CGPoint) -> Bool
}

/// Installs a session-level event tap that turns "hold right mouse button and drag"
/// into a rectangle gesture. Plain right clicks are replayed unchanged.
final class RightDragMonitor {
    weak var delegate: RightDragMonitorDelegate?

    private enum State {
        case idle
        case pressed(start: CGPoint, flags: CGEventFlags)
        case drawing(start: CGPoint)
    }

    private static let syntheticTag: Int64 = 0x524652414D45 // "RFRAME"
    private static let dragThreshold: CGFloat = 6

    private var state: State = .idle
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    /// Safety net: ignore intercepted right-button events briefly after replaying a click,
    /// in case the synthetic event's user-data tag is not preserved.
    private var ignoreEventsUntil: CFAbsoluteTime = 0

    var isRunning: Bool { tap != nil }

    func start() -> Bool {
        guard tap == nil else { return true }
        guard AXIsProcessTrusted() else { return false }

        let mask: CGEventMask =
            (1 << CGEventType.rightMouseDown.rawValue) |
            (1 << CGEventType.rightMouseDragged.rawValue) |
            (1 << CGEventType.rightMouseUp.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.keyDown.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: Self.tapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            return false
        }

        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.runLoopSource = source
        if let source {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    func stop() {
        state = .idle
        ignoreEventsUntil = 0
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
    }

    private static let tapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else {
            return Unmanaged.passUnretained(event)
        }
        let monitor = Unmanaged<RightDragMonitor>.fromOpaque(userInfo).takeUnretainedValue()
        return monitor.handle(type: type, event: event)
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            state = .idle
            ignoreEventsUntil = 0
            return Unmanaged.passUnretained(event)
        }

        // Never process our own replayed click.
        if event.getIntegerValueField(.eventSourceUserData) == Self.syntheticTag {
            return Unmanaged.passUnretained(event)
        }
        if CFAbsoluteTimeGetCurrent() < ignoreEventsUntil {
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .rightMouseDown:
            state = .pressed(start: event.location, flags: event.flags)
            return nil

        case .rightMouseDragged:
            let point = event.location
            switch state {
            case .pressed(let start, _):
                if FrameGeometry.distance(start, point) >= Self.dragThreshold {
                    state = .drawing(start: start)
                    delegate?.monitor(self, didBeginAt: start)
                    delegate?.monitor(self, didDragTo: point)
                }
                return nil
            case .drawing:
                delegate?.monitor(self, didDragTo: point)
                return nil
            case .idle:
                return Unmanaged.passUnretained(event)
            }

        case .rightMouseUp:
            let point = event.location
            switch state {
            case .drawing:
                state = .idle
                delegate?.monitor(self, didEndAt: point)
                return nil
            case .pressed(_, let flags):
                state = .idle
                replayRightClick(at: point, flags: flags)
                return nil
            case .idle:
                return Unmanaged.passUnretained(event)
            }

        case .leftMouseDown:
            if delegate?.monitor(self, shouldDismissOnClickAt: event.location) == true {
                return nil
            }
            return Unmanaged.passUnretained(event)

        case .keyDown:
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            if keyCode == 53, delegate?.monitorDidRequestClear(self) == true {
                return nil
            }
            return Unmanaged.passUnretained(event)

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    /// Replays the right click that we swallowed, so context menus still work.
    private func replayRightClick(at point: CGPoint, flags: CGEventFlags) {
        ignoreEventsUntil = CFAbsoluteTimeGetCurrent() + 0.4
        let source = CGEventSource(stateID: .hidSystemState)

        DispatchQueue.main.async {
            let down = CGEvent(
                mouseEventSource: source,
                mouseType: .rightMouseDown,
                mouseCursorPosition: point,
                mouseButton: .right
            )
            down?.flags = flags
            down?.setIntegerValueField(.mouseEventClickState, value: 1)
            down?.setIntegerValueField(.eventSourceUserData, value: Self.syntheticTag)
            down?.post(tap: .cghidEventTap)

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                let up = CGEvent(
                    mouseEventSource: source,
                    mouseType: .rightMouseUp,
                    mouseCursorPosition: point,
                    mouseButton: .right
                )
                up?.flags = flags
                up?.setIntegerValueField(.mouseEventClickState, value: 1)
                up?.setIntegerValueField(.eventSourceUserData, value: Self.syntheticTag)
                up?.post(tap: .cghidEventTap)
            }
        }
    }
}
