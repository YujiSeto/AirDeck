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
    func scroll(dx: Double, dy: Double)
    func typeText(_ string: String)
    func pressKey(code: String, modifiers: [KeyModifier])
}

public final class CGEventInputInjector: InputDispatching, @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.airdeck.input", qos: .userInteractive)
    private var heldButtons: Set<MouseButton> = []
    private var moveResidualX: Double = 0
    private var moveResidualY: Double = 0
    private var scrollResidualX: Double = 0
    private var scrollResidualY: Double = 0

    public init() {}

    public func moveMouse(dx: Double, dy: Double) {
        guard dx.isFinite, dy.isFinite else { return }
        queue.async { [self] in
            moveResidualX += dx
            moveResidualY += dy

            let stepX = moveResidualX.rounded(.towardZero)
            let stepY = moveResidualY.rounded(.towardZero)
            guard stepX != 0 || stepY != 0 else { return }

            moveResidualX -= stepX
            moveResidualY -= stepY

            let current = currentCursorLocation()
            let proposed = CGPoint(x: current.x + stepX, y: current.y + stepY)
            let clamped = clampToActiveDisplays(proposed)

            let eventType: CGEventType
            let mouseButton: CGMouseButton
            if heldButtons.contains(.left) {
                eventType = .leftMouseDragged
                mouseButton = .left
            } else if heldButtons.contains(.right) {
                eventType = .rightMouseDragged
                mouseButton = .right
            } else if heldButtons.contains(.middle) {
                eventType = .otherMouseDragged
                mouseButton = .center
            } else {
                eventType = .mouseMoved
                mouseButton = .left
            }

            guard let event = CGEvent(
                mouseEventSource: nil,
                mouseType: eventType,
                mouseCursorPosition: clamped,
                mouseButton: mouseButton
            ) else { return }

            event.setIntegerValueField(.mouseEventDeltaX, value: Int64(stepX))
            event.setIntegerValueField(.mouseEventDeltaY, value: Int64(stepY))
            event.post(tap: .cghidEventTap)
        }
    }

    public func clickMouse(button: MouseButton, count: Int) {
        let clampedCount = max(1, min(count, 3))
        queue.async { [self] in
            let loc = currentCursorLocation()
            let (downType, upType, cgButton) = cgMouseTypes(for: button)

            for clickState in 1...clampedCount {
                if let down = CGEvent(
                    mouseEventSource: nil,
                    mouseType: downType,
                    mouseCursorPosition: loc,
                    mouseButton: cgButton
                ) {
                    down.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
                    down.post(tap: .cghidEventTap)
                }

                if let up = CGEvent(
                    mouseEventSource: nil,
                    mouseType: upType,
                    mouseCursorPosition: loc,
                    mouseButton: cgButton
                ) {
                    up.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
                    up.post(tap: .cghidEventTap)
                }
            }
        }
    }

    public func mouseDown(button: MouseButton) {
        queue.async { [self] in
            guard !heldButtons.contains(button) else { return }
            heldButtons.insert(button)
            let loc = currentCursorLocation()
            let (downType, _, cgButton) = cgMouseTypes(for: button)
            if let event = CGEvent(
                mouseEventSource: nil,
                mouseType: downType,
                mouseCursorPosition: loc,
                mouseButton: cgButton
            ) {
                event.setIntegerValueField(.mouseEventClickState, value: 1)
                event.post(tap: .cghidEventTap)
            }
        }
    }

    public func mouseUp(button: MouseButton) {
        queue.async { [self] in
            heldButtons.remove(button)
            let loc = currentCursorLocation()
            let (_, upType, cgButton) = cgMouseTypes(for: button)
            if let event = CGEvent(
                mouseEventSource: nil,
                mouseType: upType,
                mouseCursorPosition: loc,
                mouseButton: cgButton
            ) {
                event.setIntegerValueField(.mouseEventClickState, value: 1)
                event.post(tap: .cghidEventTap)
            }
        }
    }

    public func releaseAllButtons() {
        queue.async { [self] in
            let buttons = heldButtons
            heldButtons.removeAll()
            moveResidualX = 0
            moveResidualY = 0
            scrollResidualX = 0
            scrollResidualY = 0

            guard !buttons.isEmpty else { return }
            let loc = currentCursorLocation()
            for button in buttons {
                let (_, upType, cgButton) = cgMouseTypes(for: button)
                CGEvent(
                    mouseEventSource: nil,
                    mouseType: upType,
                    mouseCursorPosition: loc,
                    mouseButton: cgButton
                )?.post(tap: .cghidEventTap)
            }
        }
    }

    public func scroll(dx: Double, dy: Double) {
        guard dx.isFinite, dy.isFinite else { return }
        queue.async { [self] in
            scrollResidualX += dx
            scrollResidualY += dy

            let stepX = Int32(clamping: Int(scrollResidualX.rounded(.towardZero)))
            let stepY = Int32(clamping: Int(scrollResidualY.rounded(.towardZero)))
            guard stepX != 0 || stepY != 0 else { return }

            scrollResidualX -= Double(stepX)
            scrollResidualY -= Double(stepY)

            if let event = CGEvent(
                scrollWheelEvent2Source: nil,
                units: .pixel,
                wheelCount: 2,
                wheel1: stepY,
                wheel2: stepX,
                wheel3: 0
            ) {
                event.post(tap: .cghidEventTap)
            }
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
                    if let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true),
                       let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false) {
                        slice.withUnsafeMutableBufferPointer { ptr in
                            guard let base = ptr.baseAddress else { return }
                            keyDown.keyboardSetUnicodeString(stringLength: count, unicodeString: base)
                            keyUp.keyboardSetUnicodeString(stringLength: count, unicodeString: base)
                        }
                        keyDown.post(tap: .cghidEventTap)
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
                // Fallback: if single printable character without modifiers, type via Unicode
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

    private func postVirtualKey(_ keyCode: CGKeyCode, flags: CGEventFlags) {
        if let down = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) {
            down.flags = flags
            down.post(tap: .cghidEventTap)
        }
        if let up = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) {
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
        send(keyDown: false)
    }

    private func cgMouseTypes(for button: MouseButton) -> (CGEventType, CGEventType, CGMouseButton) {
        switch button {
        case .left: return (.leftMouseDown, .leftMouseUp, .left)
        case .right: return (.rightMouseDown, .rightMouseUp, .right)
        case .middle: return (.otherMouseDown, .otherMouseUp, .center)
        }
    }

    private func currentCursorLocation() -> CGPoint {
        CGEvent(source: nil)?.location ?? .zero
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

        // Clamp to the nearest point across all displays
        var bestPoint = point
        var bestDistSq = Double.greatestFiniteMagnitude
        for rect in bounds {
            let cx = min(max(point.x, rect.minX), max(rect.minX, rect.maxX - 1))
            let cy = min(max(point.y, rect.minY), max(rect.minY, rect.maxY - 1))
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
