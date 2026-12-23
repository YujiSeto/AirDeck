import AirDeckProtocol
import AppKit
import CoreGraphics
import Foundation

public protocol InputDispatching: Sendable {
    func moveMouse(dx: Double, dy: Double)
    func clickMouse(button: MouseButton, count: Int)
    func mouseDown(button: MouseButton)
    func mouseUp(button: MouseButton)
    func releaseAllButtons()
    func scroll(dx: Double, dy: Double, phase: AirDeckScrollPhase?)
    func typeText(_ string: String)
    func pressKey(code: String, modifiers: [KeyModifier])
}

public extension InputDispatching {
    func scroll(dx: Double, dy: Double) {
        scroll(dx: dx, dy: dy, phase: nil)
    }
}

public final class CGEventInputInjector: InputDispatching, @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.airdeck.input", qos: .userInteractive)
    private let eventSource: CGEventSource?

    // Cursor state (high-precision virtual cursor synced with hardware cursor)
    private var virtualCursor: CGPoint?
    private var lastSyntheticMoveAt: TimeInterval = 0

    // Held mouse buttons & drag correlation
    private var heldButtons: Set<MouseButton> = []
    private var activeButtonEventNumbers: [MouseButton: Int64] = [:]
    private var activeButtonClickStates: [MouseButton: Int] = [:]
    private var nextEventNumber: Int64 = 1

    // Native macOS multi-click state
    private var lastClickAt: TimeInterval = 0
    private var lastClickLocation: CGPoint = .zero
    private var lastClickButton: MouseButton?
    private var lastClickCount: Int = 0

    // Sub-pixel scroll & delta residual accumulators
    private var deltaResidualX: Double = 0
    private var deltaResidualY: Double = 0
    private var scrollResidualX: Double = 0
    private var scrollResidualY: Double = 0

    public init() {
        let source = CGEventSource(stateID: .hidSystemState)
        source?.localEventsSuppressionInterval = 0.0
        self.eventSource = source
    }

    public func moveMouse(dx: Double, dy: Double) {
        guard dx.isFinite, dy.isFinite else { return }
        guard dx != 0 || dy != 0 else { return }

        queue.async { [self] in
            let current = resolvedCursorLocationLocked()
            let proposed = CGPoint(x: current.x + dx, y: current.y + dy)
            let clamped = clampToActiveDisplays(proposed)
            virtualCursor = clamped
            lastSyntheticMoveAt = ProcessInfo.processInfo.systemUptime

            let eventType: CGEventType
            let mouseButton: CGMouseButton
            let heldButton: MouseButton?
            if heldButtons.contains(.left) {
                eventType = .leftMouseDragged
                mouseButton = .left
                heldButton = .left
            } else if heldButtons.contains(.right) {
                eventType = .rightMouseDragged
                mouseButton = .right
                heldButton = .right
            } else if heldButtons.contains(.middle) {
                eventType = .otherMouseDragged
                mouseButton = .center
                heldButton = .middle
            } else {
                eventType = .mouseMoved
                mouseButton = .left
                heldButton = nil
            }

            guard let event = CGEvent(
                mouseEventSource: eventSource,
                mouseType: eventType,
                mouseCursorPosition: clamped,
                mouseButton: mouseButton
            ) else { return }

            // Transmit accurate pixel deltas (and edge push delta for auto-hidden Dock / Menu Bar reveal)
            deltaResidualX += dx
            deltaResidualY += dy
            let intDx = Int64(deltaResidualX.rounded(.towardZero))
            let intDy = Int64(deltaResidualY.rounded(.towardZero))
            deltaResidualX -= Double(intDx)
            deltaResidualY -= Double(intDy)
            let edgePushX: Int64 = (proposed.x != clamped.x && intDx == 0) ? (dx > 0 ? 1 : -1) : intDx
            let edgePushY: Int64 = (proposed.y != clamped.y && intDy == 0) ? (dy > 0 ? 1 : -1) : intDy
            event.setIntegerValueField(.mouseEventDeltaX, value: edgePushX)
            event.setIntegerValueField(.mouseEventDeltaY, value: edgePushY)

            if let heldButton {
                event.setIntegerValueField(.mouseEventButtonNumber, value: buttonNumber(for: heldButton))
                event.setDoubleValueField(.mouseEventPressure, value: 1.0)
                if let eventNum = activeButtonEventNumbers[heldButton] {
                    event.setIntegerValueField(.mouseEventNumber, value: eventNum)
                }
            }

            event.post(tap: .cghidEventTap)
        }
    }

    public func clickMouse(button: MouseButton, count: Int) {
        let requestedCount = max(1, min(count, 3))
        queue.async { [self] in
            if heldButtons.remove(button) != nil {
                activeButtonEventNumbers.removeValue(forKey: button)
            }
            let loc = resolvedCursorLocationLocked()
            ensureHoverSyncedBeforeClickLocked(at: loc)

            let (downType, upType, cgButton) = cgMouseTypes(for: button)
            let btnNum = buttonNumber(for: button)
            let now = ProcessInfo.processInfo.systemUptime
            let doubleClickWindow = max(0.35, min(NSEvent.doubleClickInterval, 0.65))

            if requestedCount == 1 {
                // Track sequential taps natively just like macOS HID driver (single -> double -> triple click)
                let dist = hypot(loc.x - lastClickLocation.x, loc.y - lastClickLocation.y)
                let clickState: Int
                if lastClickButton == button && (now - lastClickAt) <= doubleClickWindow && dist <= 6.0 {
                    clickState = (lastClickCount % 3) + 1
                } else {
                    clickState = 1
                }
                lastClickAt = now
                lastClickLocation = loc
                lastClickButton = button
                lastClickCount = clickState

                postSingleClickPulseLocked(
                    downType: downType,
                    upType: upType,
                    cgButton: cgButton,
                    buttonNumber: btnNum,
                    clickState: clickState,
                    at: loc
                )
            } else {
                // Explicit multi-click request (e.g. count == 2): emit full 1...requestedCount sequence
                lastClickAt = now
                lastClickLocation = loc
                lastClickButton = button
                lastClickCount = requestedCount

                for clickState in 1...requestedCount {
                    postSingleClickPulseLocked(
                        downType: downType,
                        upType: upType,
                        cgButton: cgButton,
                        buttonNumber: btnNum,
                        clickState: clickState,
                        at: loc
                    )
                    if clickState < requestedCount {
                        usleep(22_000) // 22ms between clicks in explicit multi-click sequence
                    }
                }
            }
        }
    }

    public func mouseDown(button: MouseButton) {
        queue.async { [self] in
            guard !heldButtons.contains(button) else { return }
            heldButtons.insert(button)
            let loc = resolvedCursorLocationLocked()
            ensureHoverSyncedBeforeClickLocked(at: loc)

            let now = ProcessInfo.processInfo.systemUptime
            let doubleClickWindow = max(0.35, min(NSEvent.doubleClickInterval, 0.65))
            let dist = hypot(loc.x - lastClickLocation.x, loc.y - lastClickLocation.y)
            let clickState: Int
            if lastClickButton == button && (now - lastClickAt) <= doubleClickWindow && dist <= 6.0 {
                clickState = (lastClickCount % 3) + 1
            } else {
                clickState = 1
            }
            lastClickAt = now
            lastClickLocation = loc
            lastClickButton = button
            lastClickCount = clickState

            let eventNum = allocateEventNumberLocked()
            activeButtonEventNumbers[button] = eventNum
            activeButtonClickStates[button] = clickState

            let (downType, _, cgButton) = cgMouseTypes(for: button)
            if let event = CGEvent(
                mouseEventSource: eventSource,
                mouseType: downType,
                mouseCursorPosition: loc,
                mouseButton: cgButton
            ) {
                event.setIntegerValueField(.mouseEventButtonNumber, value: buttonNumber(for: button))
                event.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
                event.setIntegerValueField(.mouseEventNumber, value: eventNum)
                event.setDoubleValueField(.mouseEventPressure, value: 1.0)
                event.post(tap: .cghidEventTap)
            }
        }
    }

    public func mouseUp(button: MouseButton) {
        queue.async { [self] in
            let wasHeld = heldButtons.remove(button) != nil
            let eventNum = activeButtonEventNumbers.removeValue(forKey: button) ?? allocateEventNumberLocked()
            let clickState = activeButtonClickStates.removeValue(forKey: button) ?? 1
            guard wasHeld else { return }

            let loc = resolvedCursorLocationLocked()
            let (_, upType, cgButton) = cgMouseTypes(for: button)
            if let event = CGEvent(
                mouseEventSource: eventSource,
                mouseType: upType,
                mouseCursorPosition: loc,
                mouseButton: cgButton
            ) {
                event.setIntegerValueField(.mouseEventButtonNumber, value: buttonNumber(for: button))
                event.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
                event.setIntegerValueField(.mouseEventNumber, value: eventNum)
                event.setDoubleValueField(.mouseEventPressure, value: 0.0)
                event.post(tap: .cghidEventTap)
            }
        }
    }

    public func releaseAllButtons() {
        queue.async { [self] in
            let buttons = heldButtons
            heldButtons.removeAll()
            scrollResidualX = 0
            scrollResidualY = 0
            virtualCursor = nil

            guard !buttons.isEmpty else { return }
            let loc = systemCursorLocation()
            for button in buttons {
                let eventNum = activeButtonEventNumbers.removeValue(forKey: button) ?? allocateEventNumberLocked()
                let (_, upType, cgButton) = cgMouseTypes(for: button)
                if let event = CGEvent(
                    mouseEventSource: eventSource,
                    mouseType: upType,
                    mouseCursorPosition: loc,
                    mouseButton: cgButton
                ) {
                    event.setIntegerValueField(.mouseEventButtonNumber, value: buttonNumber(for: button))
                    event.setIntegerValueField(.mouseEventClickState, value: 1)
                    event.setIntegerValueField(.mouseEventNumber, value: eventNum)
                    event.setDoubleValueField(.mouseEventPressure, value: 0.0)
                    event.post(tap: .cghidEventTap)
                }
            }
            activeButtonEventNumbers.removeAll()
        }
    }

    public func scroll(dx: Double, dy: Double, phase: AirDeckScrollPhase?) {
        guard dx.isFinite, dy.isFinite else { return }
        queue.async { [self] in
            let isBoundaryPhase: Bool
            switch phase {
            case .began, .ended, .momentumBegan, .momentumEnded:
                isBoundaryPhase = true
            case .changed, .momentumChanged, nil:
                isBoundaryPhase = false
            }

            if phase == .began || phase == .ended || phase == .momentumEnded {
                scrollResidualX = 0
                scrollResidualY = 0
            }

            scrollResidualX += dx
            scrollResidualY += dy

            let stepX = Int32(clamping: Int(scrollResidualX.rounded(.towardZero)))
            let stepY = Int32(clamping: Int(scrollResidualY.rounded(.towardZero)))

            if !isBoundaryPhase && stepX == 0 && stepY == 0 {
                return
            }

            scrollResidualX -= Double(stepX)
            scrollResidualY -= Double(stepY)

            guard let event = CGEvent(
                scrollWheelEvent2Source: eventSource,
                units: .pixel,
                wheelCount: 2,
                wheel1: stepY,
                wheel2: stepX,
                wheel3: 0
            ) else { return }

            event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: Int64(stepY))
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: Int64(stepX))
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: Double(stepY))
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: Double(stepX))

            // Map native macOS Magic Trackpad scroll & momentum phases
            if let phase {
                switch phase {
                case .began:
                    event.setIntegerValueField(.scrollWheelEventScrollPhase, value: 1) // kCGScrollPhaseBegan
                    event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 0)
                case .changed:
                    event.setIntegerValueField(.scrollWheelEventScrollPhase, value: 2) // kCGScrollPhaseChanged
                    event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 0)
                case .ended:
                    event.setIntegerValueField(.scrollWheelEventScrollPhase, value: 4) // kCGScrollPhaseEnded
                    event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 0)
                case .momentumBegan:
                    event.setIntegerValueField(.scrollWheelEventScrollPhase, value: 0)
                    event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 1) // kCGMomentumScrollPhaseBegin
                case .momentumChanged:
                    event.setIntegerValueField(.scrollWheelEventScrollPhase, value: 0)
                    event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 2) // kCGMomentumScrollPhaseContinue
                case .momentumEnded:
                    event.setIntegerValueField(.scrollWheelEventScrollPhase, value: 0)
                    event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 3) // kCGMomentumScrollPhaseEnd
                }
            }

            event.post(tap: .cghidEventTap)
        }
    }

    public func typeText(_ string: String) {
        guard !string.isEmpty else { return }
        queue.async { [self] in
            var unicodeBuffer: [UniChar] = []

            func flushUnicodeBuffer() {
                guard !unicodeBuffer.isEmpty else { return }
                let maxChunk = 16
                var offset = 0
                while offset < unicodeBuffer.count {
                    let end = min(offset + maxChunk, unicodeBuffer.count)
                    var slice = Array(unicodeBuffer[offset..<end])
                    let count = slice.count
                    if let keyDown = CGEvent(keyboardEventSource: eventSource, virtualKey: 0, keyDown: true),
                       let keyUp = CGEvent(keyboardEventSource: eventSource, virtualKey: 0, keyDown: false) {
                        slice.withUnsafeMutableBufferPointer { ptr in
                            guard let base = ptr.baseAddress else { return }
                            keyDown.keyboardSetUnicodeString(stringLength: count, unicodeString: base)
                            keyUp.keyboardSetUnicodeString(stringLength: count, unicodeString: base)
                        }
                        keyDown.post(tap: .cghidEventTap)
                        usleep(4_000)
                        keyUp.post(tap: .cghidEventTap)
                    }
                    offset = end
                }
                unicodeBuffer.removeAll(keepingCapacity: true)
            }

            for ch in string {
                switch ch {
                case "\n", "\r":
                    flushUnicodeBuffer()
                    postVirtualKey(0x24, flags: []) // Return
                case "\t":
                    flushUnicodeBuffer()
                    postVirtualKey(0x30, flags: []) // Tab
                case "\u{08}", "\u{7F}":
                    flushUnicodeBuffer()
                    postVirtualKey(0x33, flags: []) // Backspace
                default:
                    unicodeBuffer.append(contentsOf: ch.utf16)
                }
            }
            flushUnicodeBuffer()
        }
    }

    public func pressKey(code: String, modifiers: [KeyModifier]) {
        queue.async { [self] in
            guard let mapped = KeyCodeMap.map(code) else {
                if code.count == 1 && modifiers.isEmpty {
                    typeText(code)
                }
                return
            }

            switch mapped {
            case let .virtualKey(keyCode):
                let flags = KeyCodeMap.flags(for: modifiers)
                postVirtualKey(keyCode, flags: flags)
            case let .mediaKey(nxKeyType):
                postMediaKey(nxKeyType)
            }
        }
    }

    // MARK: - Helpers

    private func allocateEventNumberLocked() -> Int64 {
        let num = nextEventNumber
        nextEventNumber += 1
        return num
    }

    private func ensureHoverSyncedBeforeClickLocked(at loc: CGPoint) {
        let sysLoc = systemCursorLocation()
        if hypot(sysLoc.x - loc.x, sysLoc.y - loc.y) > 1.0 {
            if let move = CGEvent(
                mouseEventSource: eventSource,
                mouseType: .mouseMoved,
                mouseCursorPosition: loc,
                mouseButton: .left
            ) {
                move.post(tap: .cghidEventTap)
                usleep(4_000)
            }
        }
    }

    private func postSingleClickPulseLocked(
        downType: CGEventType,
        upType: CGEventType,
        cgButton: CGMouseButton,
        buttonNumber: Int64,
        clickState: Int,
        at loc: CGPoint
    ) {
        let eventNum = allocateEventNumberLocked()

        if let down = CGEvent(
            mouseEventSource: eventSource,
            mouseType: downType,
            mouseCursorPosition: loc,
            mouseButton: cgButton
        ) {
            down.setIntegerValueField(.mouseEventButtonNumber, value: buttonNumber)
            down.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
            down.setIntegerValueField(.mouseEventNumber, value: eventNum)
            down.setDoubleValueField(.mouseEventPressure, value: 1.0)
            down.post(tap: .cghidEventTap)
        }

        // Realistic 16ms dwell time so Dock, Menu Bar, Desktop icons, and AppKit/Electron UI reliably register clicks
        usleep(16_000)

        if let up = CGEvent(
            mouseEventSource: eventSource,
            mouseType: upType,
            mouseCursorPosition: loc,
            mouseButton: cgButton
        ) {
            up.setIntegerValueField(.mouseEventButtonNumber, value: buttonNumber)
            up.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
            up.setIntegerValueField(.mouseEventNumber, value: eventNum)
            up.setDoubleValueField(.mouseEventPressure, value: 0.0)
            up.post(tap: .cghidEventTap)
        }
    }

    private func postVirtualKey(_ keyCode: CGKeyCode, flags: CGEventFlags) {
        if let down = CGEvent(keyboardEventSource: eventSource, virtualKey: keyCode, keyDown: true) {
            down.flags = flags
            down.post(tap: .cghidEventTap)
        }
        usleep(8_000)
        if let up = CGEvent(keyboardEventSource: eventSource, virtualKey: keyCode, keyDown: false) {
            up.flags = flags
            up.post(tap: .cghidEventTap)
        }
    }

    private func postMediaKey(_ keyType: Int32) {
        func send(keyDown: Bool) {
            let state: Int = keyDown ? 0xA : 0xB
            let flags = NSEvent.ModifierFlags(rawValue: UInt(state << 8))
            let data1 = (Int(keyType) << 16) | (state << 8)
            let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: flags,
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            )
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
        send(keyDown: true)
        usleep(10_000)
        send(keyDown: false)
    }

    private func cgMouseTypes(for button: MouseButton) -> (CGEventType, CGEventType, CGMouseButton) {
        switch button {
        case .left: return (.leftMouseDown, .leftMouseUp, .left)
        case .right: return (.rightMouseDown, .rightMouseUp, .right)
        case .middle: return (.otherMouseDown, .otherMouseUp, .center)
        }
    }

    private func buttonNumber(for button: MouseButton) -> Int64 {
        switch button {
        case .left: return 0
        case .right: return 1
        case .middle: return 2
        }
    }

    private func systemCursorLocation() -> CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }

    private func resolvedCursorLocationLocked() -> CGPoint {
        let sys = systemCursorLocation()
        let now = ProcessInfo.processInfo.systemUptime
        guard let virtual = virtualCursor else {
            virtualCursor = sys
            return sys
        }
        // If user moved the physical MacBook trackpad or paused AirDeck briefly, re-sync from WindowServer
        if (now - lastSyntheticMoveAt) > 0.25 || hypot(sys.x - virtual.x, sys.y - virtual.y) > 8.0 {
            virtualCursor = sys
            return sys
        }
        return virtual
    }

    private func clampToActiveDisplays(_ point: CGPoint) -> CGPoint {
        var displayCount: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &displayCount) == .success, displayCount > 0 else {
            return point
        }

        var displays = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        guard CGGetActiveDisplayList(displayCount, &displays, &displayCount) == .success else {
            return point
        }

        let bounds = displays.prefix(Int(displayCount)).map { CGDisplayBounds($0) }
        for rect in bounds where rect.contains(point) {
            return point
        }

        var bestPoint = point
        var bestDistSq = Double.greatestFiniteMagnitude
        for rect in bounds {
            let maxX = max(rect.minX, rect.maxX - 0.5)
            let maxY = max(rect.minY, rect.maxY - 0.5)
            let cx = min(max(point.x, rect.minX), maxX)
            let cy = min(max(point.y, rect.minY), maxY)
            let dx = point.x - cx
            let dy = point.y - cy
            let distSq = dx * dx + dy * dy
            if distSq < bestDistSq {
                bestDistSq = distSq
                bestPoint = CGPoint(x: cx, y: cy)
            }
        }
        return bestPoint
    }
}
