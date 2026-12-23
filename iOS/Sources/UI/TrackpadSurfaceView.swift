import AirDeckProtocol
import SwiftUI
import UIKit

struct TrackpadSurfaceView: UIViewRepresentable {
    let pointerSpeed: Double
    let scrollSpeed: Double
    let naturalScroll: Bool
    let tapToClick: Bool
    let hapticsEnabled: Bool
    let dragLocked: Bool

    let onMove: (Double, Double) -> Void
    let onScroll: (Double, Double, AirDeckScrollPhase?) -> Void
    let onClick: (MouseButton, Int) -> Void
    let onMouseDown: (MouseButton) -> Void
    let onMouseUp: (MouseButton) -> Void
    let onKey: (String, [KeyModifier]) -> Void
    let onTapDragChanged: (Bool) -> Void

    func makeUIView(context: Context) -> TrackpadUIView {
        let view = TrackpadUIView()
        updateCallbacks(view)
        return view
    }

    func updateUIView(_ uiView: TrackpadUIView, context: Context) {
        updateCallbacks(uiView)
    }

    private func updateCallbacks(_ view: TrackpadUIView) {
        view.pointerSpeed = pointerSpeed
        view.scrollSpeed = scrollSpeed
        view.naturalScroll = naturalScroll
        view.tapToClick = tapToClick
        view.hapticsEnabled = hapticsEnabled
        view.dragLocked = dragLocked
        view.onMove = onMove
        view.onScroll = onScroll
        view.onClick = onClick
        view.onMouseDown = onMouseDown
        view.onMouseUp = onMouseUp
        view.onKey = onKey
        view.onTapDragChanged = onTapDragChanged
    }
}

final class TrackpadUIView: UIView {
    private enum GestureState {
        case idle
        case oneFingerPending
        case pointing
        case tapDragPending
        case tapDragging
        case twoFingerPending
        case scrolling
        case pinching
        case threeFingerPending
        case gestureConsumed
    }

    var pointerSpeed: Double = 1.4
    var scrollSpeed: Double = 1.3
    var naturalScroll: Bool = true
    var tapToClick: Bool = true
    var hapticsEnabled: Bool = true
    var dragLocked: Bool = false

    var onMove: ((Double, Double) -> Void)?
    var onScroll: ((Double, Double, AirDeckScrollPhase?) -> Void)?
    var onClick: ((MouseButton, Int) -> Void)?
    var onMouseDown: ((MouseButton) -> Void)?
    var onMouseUp: ((MouseButton) -> Void)?
    var onKey: ((String, [KeyModifier]) -> Void)?
    var onTapDragChanged: ((Bool) -> Void)?

    // Per-touch identity tracking (eliminates centroid jumps when fingers land/lift!)
    private var touchLocations: [UITouch: CGPoint] = [:]
    private var state: GestureState = .idle
    private var gestureStartTime: TimeInterval = 0
    private var lastEventTime: TimeInterval = 0

    // Displacement accumulators from gesture start
    private var accumX: CGFloat = 0
    private var accumY: CGFloat = 0
    private var travelDist: CGFloat = 0
    private var oneFingerStartPoint: CGPoint = .zero

    // Double-tap & tap-and-drag state
    private var lastSingleTapTime: TimeInterval = 0
    private var lastSingleTapPoint: CGPoint = .zero

    // Two-finger pinch tracking
    private var initialPinchSpan: CGFloat = 0
    private var lastPinchTriggerSpan: CGFloat = 0

    // MacBook scroll inertia (CADisplayLink)
    private var scrollVelX: Double = 0
    private var scrollVelY: Double = 0
    private var momentumLink: CADisplayLink?
    private var lastMomentumTime: TimeInterval = 0
    private var momentumStarted = false

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
    private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isExclusiveTouch = false
        backgroundColor = .clear
        lightHaptic.prepare()
        mediumHaptic.prepare()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        momentumLink?.invalidate()
    }

    // MARK: - Touch Lifecycle

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let now = CACurrentMediaTime()
        cancelScrollMomentum()

        let previousCount = touchLocations.count
        for touch in touches {
            touchLocations[touch] = touch.location(in: self)
        }
        let count = touchLocations.count

        if previousCount == 0 && count == 1, let firstPoint = touchLocations.values.first {
            gestureStartTime = now
            lastEventTime = now
            accumX = 0
            accumY = 0
            travelDist = 0
            oneFingerStartPoint = firstPoint

            let sinceLastTap = now - lastSingleTapTime
            let distFromLastTap = hypot(firstPoint.x - lastSingleTapPoint.x, firstPoint.y - lastSingleTapPoint.y)
            if tapToClick && !dragLocked && sinceLastTap < 0.28 && distFromLastTap < 34 {
                // Might be a double-click (quick lift) OR tap-and-drag (move > threshold)
                state = .tapDragPending
            } else {
                state = .oneFingerPending
            }
            return
        }

        // Transitioning into 2-finger gesture (even if finger 1 landed 15-50ms earlier!)
        if count == 2 {
            if state == .tapDragging {
                endTapDrag()
            }
            if state == .idle || state == .oneFingerPending || state == .tapDragPending ||
                (state == .pointing && (now - gestureStartTime) < 0.12) {
                state = .twoFingerPending
                gestureStartTime = now
                lastEventTime = now
                accumX = 0
                accumY = 0
                travelDist = 0
                scrollVelX = 0
                scrollVelY = 0
                initialPinchSpan = twoFingerSpan()
                lastPinchTriggerSpan = initialPinchSpan
            } else if state == .pointing {
                // Finger 2 landed mid-pointer move -> switch seamlessly to scrolling without cursor jump
                state = .twoFingerPending
                gestureStartTime = now
                lastEventTime = now
                accumX = 0
                accumY = 0
                travelDist = 0
                scrollVelX = 0
                scrollVelY = 0
                initialPinchSpan = twoFingerSpan()
                lastPinchTriggerSpan = initialPinchSpan
            }
            return
        }

        // Transitioning into 3-finger MacBook gesture
        if count >= 3 {
            if state == .tapDragging {
                endTapDrag()
            } else if state == .scrolling {
                onScroll?(0, 0, .ended)
            }
            state = .threeFingerPending
            gestureStartTime = now
            lastEventTime = now
            accumX = 0
            accumY = 0
            travelDist = 0
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !touchLocations.isEmpty else { return }
        let now = CACurrentMediaTime()
        let dt = max(0.004, min(now - lastEventTime, 0.05))
        lastEventTime = now

        // Compute average delta strictly across fingers that existed in previous frame (ZERO centroid jumps!)
        var sumDx: CGFloat = 0
        var sumDy: CGFloat = 0
        var movedCount = 0

        for touch in touchLocations.keys {
            let newLoc = touch.location(in: self)
            if let oldLoc = touchLocations[touch] {
                sumDx += newLoc.x - oldLoc.x
                sumDy += newLoc.y - oldLoc.y
                movedCount += 1
            }
            touchLocations[touch] = newLoc
        }

        guard movedCount > 0 else { return }
        let avgDx = sumDx / CGFloat(movedCount)
        let avgDy = sumDy / CGFloat(movedCount)
        let stepDist = hypot(avgDx, avgDy)

        accumX += avgDx
        accumY += avgDy
        travelDist += stepDist

        switch state {
        case .idle, .gestureConsumed:
            break

        case .oneFingerPending:
            // Stabilize initial finger landing so taps never drift the cursor off small icons
            let netDisp = hypot(accumX, accumY)
            if netDisp > 4.5 || (travelDist > 6.0 && (now - gestureStartTime) > 0.035) {
                state = .pointing
                emitPointerMove(dx: Double(accumX), dy: Double(accumY), dt: max(dt, 0.016))
            }

        case .pointing:
            if stepDist > 0.05 {
                emitPointerMove(dx: Double(avgDx), dy: Double(avgDy), dt: dt)
            }

        case .tapDragPending:
            // Only engage tap-and-drag if user actually moves finger; quick lift stays a crisp Double Click!
            let netDisp = hypot(accumX, accumY)
            if netDisp > 5.0 {
                state = .tapDragging
                onMouseDown?(.left)
                onTapDragChanged?(true)
                triggerHaptic(medium: false)
                emitPointerMove(dx: Double(accumX), dy: Double(accumY), dt: max(dt, 0.016))
            }

        case .tapDragging:
            if stepDist > 0.05 {
                emitPointerMove(dx: Double(avgDx), dy: Double(avgDy), dt: dt)
            }

        case .twoFingerPending:
            guard touchLocations.count == 2 else { return }
            let currentSpan = twoFingerSpan()
            let spanDelta = currentSpan - initialPinchSpan
            let netPan = hypot(accumX, accumY)

            // Pinch-to-zoom detection (fingers spreading/pinching while centroid stays steady)
            if abs(spanDelta) > 22 && abs(spanDelta) > netPan * 1.45 {
                state = .pinching
                lastPinchTriggerSpan = initialPinchSpan
                handlePinch(currentSpan: currentSpan)
                return
            }

            if netPan > 5.5 {
                state = .scrolling
                onScroll?(0, 0, .began)
                emitScroll(dx: Double(accumX), dy: Double(accumY), dt: max(dt, 0.016))
            }

        case .scrolling:
            guard touchLocations.count >= 2 else { return }
            if stepDist > 0.05 {
                emitScroll(dx: Double(avgDx), dy: Double(avgDy), dt: dt)
            }

        case .pinching:
            guard touchLocations.count == 2 else { return }
            handlePinch(currentSpan: twoFingerSpan())

        case .threeFingerPending:
            guard touchLocations.count >= 3 else { return }
            let absX = abs(accumX)
            let absY = abs(accumY)
            if max(absX, absY) > 42 {
                if absY > absX {
                    if accumY < 0 {
                        // 3-finger swipe UP -> Mission Control (Ctrl+Up)
                        onKey?(SpecialKey.up.rawValue, [.ctrl])
                    } else {
                        // 3-finger swipe DOWN -> App Exposé (Ctrl+Down)
                        onKey?(SpecialKey.down.rawValue, [.ctrl])
                    }
                } else {
                    // 3-finger swipe LEFT/RIGHT -> Switch Desktop Space
                    let goRight = naturalScroll ? (accumX < 0) : (accumX > 0)
                    onKey?(goRight ? SpecialKey.right.rawValue : SpecialKey.left.rawValue, [.ctrl])
                }
                triggerHaptic(medium: true)
                state = .gestureConsumed
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouchFinish(touches, cancelled: false)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouchFinish(touches, cancelled: true)
    }

    private func handleTouchFinish(_ touches: Set<UITouch>, cancelled: Bool) {
        let now = CACurrentMediaTime()
        for touch in touches {
            touchLocations.removeValue(forKey: touch)
        }

        let remaining = touchLocations.count

        if cancelled {
            if state == .tapDragging {
                endTapDrag()
            } else if state == .scrolling {
                onScroll?(0, 0, .ended)
            }
            if remaining == 0 {
                state = .idle
            } else {
                state = .gestureConsumed
            }
            return
        }

        // If fingers were lifted from an active multi-finger gesture while 1+ fingers remain,
        // mark gestureConsumed so lifting fingers asynchronously NEVER jerks the cursor!
        if remaining > 0 {
            switch state {
            case .scrolling:
                onScroll?(0, 0, .ended)
                startScrollMomentumIfNeeded()
                state = .gestureConsumed
            case .pinching:
                state = .gestureConsumed
            case .tapDragging:
                endTapDrag()
                state = .gestureConsumed
            default:
                break
            }
            return
        }

        // All fingers have now lifted!
        let elapsed = now - gestureStartTime
        let netDisp = hypot(accumX, accumY)

        switch state {
        case .oneFingerPending:
            if tapToClick && elapsed < 0.25 && netDisp < 9.0 {
                onClick?(.left, 1)
                triggerHaptic(medium: false)
                lastSingleTapTime = now
                lastSingleTapPoint = oneFingerStartPoint
            }

        case .tapDragPending:
            // Quick 2nd tap without dragging -> fires clean second click (server auto-promotes to Double Click!)
            if tapToClick && elapsed < 0.25 && netDisp < 9.0 {
                onClick?(.left, 1)
                triggerHaptic(medium: false)
                lastSingleTapTime = now
                lastSingleTapPoint = oneFingerStartPoint
            }

        case .tapDragging:
            endTapDrag()
            lastSingleTapTime = 0

        case .twoFingerPending:
            if elapsed < 0.28 && netDisp < 14.0 {
                onClick?(.right, 1)
                triggerHaptic(medium: false)
            }

        case .scrolling:
            onScroll?(0, 0, .ended)
            startScrollMomentumIfNeeded()

        case .threeFingerPending:
            if elapsed < 0.28 && netDisp < 16.0 {
                onClick?(.middle, 1)
                triggerHaptic(medium: false)
            }

        case .pointing, .pinching, .gestureConsumed, .idle:
            break
        }

        state = .idle
    }

    // MARK: - Pointer, Scroll & Momentum Helpers

    private func emitPointerMove(dx: Double, dy: Double, dt: Double) {
        let delta = TrackpadMath.pointerDelta(dx: dx, dy: dy, dt: dt, sensitivity: pointerSpeed)
        guard abs(delta.dx) > 0.001 || abs(delta.dy) > 0.001 else { return }
        onMove?(delta.dx, delta.dy)
    }

    private func emitScroll(dx: Double, dy: Double, dt: Double) {
        let delta = TrackpadMath.scrollDelta(dx: dx, dy: dy, scrollSpeed: scrollSpeed, naturalScroll: naturalScroll)
        guard abs(delta.dx) > 0.001 || abs(delta.dy) > 0.001 else { return }

        // Smooth velocity estimate for MacBook inertial coasting
        let instVx = delta.dx / dt
        let instVy = delta.dy / dt
        scrollVelX = scrollVelX * 0.45 + instVx * 0.55
        scrollVelY = scrollVelY * 0.45 + instVy * 0.55

        onScroll?(delta.dx, delta.dy, .changed)
    }

    private func startScrollMomentumIfNeeded() {
        let speed = hypot(scrollVelX, scrollVelY)
        guard speed > 140 else {
            scrollVelX = 0
            scrollVelY = 0
            return
        }

        // Cap peak inertia velocity for smooth control
        let maxVel = 3600.0
        if speed > maxVel {
            let ratio = maxVel / speed
            scrollVelX *= ratio
            scrollVelY *= ratio
        }

        momentumStarted = false
        lastMomentumTime = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(handleMomentumTick(_:)))
        link.add(to: .main, forMode: .common)
        momentumLink = link
    }

    @objc private func handleMomentumTick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        let dt = max(0.004, min(now - lastMomentumTime, 0.033))
        lastMomentumTime = now

        // Authentic MacBook trackpad friction decay
        let friction = pow(0.925, dt * 60.0)
        scrollVelX *= friction
        scrollVelY *= friction

        if hypot(scrollVelX, scrollVelY) < 18.0 {
            if momentumStarted {
                onScroll?(0, 0, .momentumEnded)
            }
            stopMomentumLink()
            return
        }

        let stepX = scrollVelX * dt
        let stepY = scrollVelY * dt
        let phase: AirDeckScrollPhase = momentumStarted ? .momentumChanged : .momentumBegan
        momentumStarted = true
        onScroll?(stepX, stepY, phase)
    }

    private func cancelScrollMomentum() {
        guard momentumLink != nil else { return }
        if momentumStarted {
            onScroll?(0, 0, .momentumEnded)
        }
        stopMomentumLink()
    }

    private func stopMomentumLink() {
        momentumLink?.invalidate()
        momentumLink = nil
        momentumStarted = false
        scrollVelX = 0
        scrollVelY = 0
    }

    private func twoFingerSpan() -> CGFloat {
        let pts = Array(touchLocations.values)
        guard pts.count >= 2 else { return 0 }
        return hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y)
    }

    private func handlePinch(currentSpan: CGFloat) {
        let delta = currentSpan - lastPinchTriggerSpan
        let step: CGFloat = 28
        if delta > step {
            lastPinchTriggerSpan = currentSpan
            onKey?("=", [.cmd]) // Cmd + (Zoom In)
            triggerHaptic(medium: false)
        } else if delta < -step {
            lastPinchTriggerSpan = currentSpan
            onKey?("-", [.cmd]) // Cmd - (Zoom Out)
            triggerHaptic(medium: false)
        }
    }

    private func endTapDrag() {
        onMouseUp?(.left)
        onTapDragChanged?(false)
    }

    private func triggerHaptic(medium: Bool) {
        guard hapticsEnabled else { return }
        if medium {
            mediumHaptic.impactOccurred()
        } else {
            lightHaptic.impactOccurred()
        }
    }
}
