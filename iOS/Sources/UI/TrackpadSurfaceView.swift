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
    let onScroll: (Double, Double) -> Void
    let onClick: (MouseButton, Int) -> Void
    let onMouseDown: (MouseButton) -> Void
    let onMouseUp: (MouseButton) -> Void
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
        view.onTapDragChanged = onTapDragChanged
    }
}

final class TrackpadUIView: UIView {
    var pointerSpeed: Double = 1.4
    var scrollSpeed: Double = 1.3
    var naturalScroll: Bool = true
    var tapToClick: Bool = true
    var hapticsEnabled: Bool = true
    var dragLocked: Bool = false

    var onMove: ((Double, Double) -> Void)?
    var onScroll: ((Double, Double) -> Void)?
    var onClick: ((MouseButton, Int) -> Void)?
    var onMouseDown: ((MouseButton) -> Void)?
    var onMouseUp: ((MouseButton) -> Void)?
    var onTapDragChanged: ((Bool) -> Void)?

    private var activeTouches: Set<UITouch> = []
    private var maxFingers: Int = 0
    private var startTime: TimeInterval = 0
    private var moved: Bool = false
    private var totalDistance: CGFloat = 0
    private var lastCentroid: CGPoint = .zero

    private var lastTapTime: TimeInterval = 0
    private var lastTapPoint: CGPoint = .zero
    private var isTapDragging: Bool = false

    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        lightHaptic.prepare()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let wasEmpty = activeTouches.isEmpty
        activeTouches.formUnion(touches)
        let c = centroid(of: activeTouches)
        let now = CACurrentMediaTime()

        if wasEmpty && activeTouches.count == 1 {
            maxFingers = 1
            startTime = now
            moved = false
            totalDistance = 0
            lastCentroid = c

            let sinceTap = now - lastTapTime
            let dist = hypot(c.x - lastTapPoint.x, c.y - lastTapPoint.y)
            if tapToClick && !dragLocked && sinceTap < 0.26 && dist < 30 {
                isTapDragging = true
                onMouseDown?(.left)
                onTapDragChanged?(true)
                triggerHaptic()
            }
        } else {
            maxFingers = max(maxFingers, activeTouches.count)
            lastCentroid = c
            if isTapDragging {
                endTapDrag()
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !activeTouches.isEmpty else { return }
        let c = centroid(of: activeTouches)
        let rawDx = c.x - lastCentroid.x
        let rawDy = c.y - lastCentroid.y
        lastCentroid = c

        let dist = hypot(rawDx, rawDy)
        totalDistance += dist
        if totalDistance > 6.5 {
            moved = true
        }

        if activeTouches.count == 1 && maxFingers == 1 {
            let accel = pointerSpeed * (0.85 + min(Double(dist), 36.0) * 0.032)
            onMove?(Double(rawDx) * accel, Double(rawDy) * accel)
        } else if activeTouches.count >= 2 {
            let dir: Double = naturalScroll ? 1.0 : -1.0
            let mult = scrollSpeed * 2.2 * dir
            onScroll?(Double(rawDx) * mult, Double(rawDy) * mult)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if isTapDragging {
            endTapDrag()
        }
        activeTouches.subtract(touches)
        if activeTouches.isEmpty {
            maxFingers = 0
        }
    }

    private func finish(_ touches: Set<UITouch>) {
        let now = CACurrentMediaTime()
        activeTouches.subtract(touches)

        if !activeTouches.isEmpty {
            lastCentroid = centroid(of: activeTouches)
            return
        }

        if isTapDragging {
            endTapDrag()
        } else if !moved && (now - startTime) < 0.25 {
            if maxFingers == 1 && tapToClick {
                let isDouble = (now - lastTapTime) < 0.30 &&
                    hypot(lastCentroid.x - lastTapPoint.x, lastCentroid.y - lastTapPoint.y) < 28
                onClick?(.left, isDouble ? 2 : 1)
                triggerHaptic()
                lastTapTime = isDouble ? 0 : now
                lastTapPoint = lastCentroid
            } else if maxFingers == 2 {
                onClick?(.right, 1)
                triggerHaptic()
            }
        }

        maxFingers = 0
    }

    private func endTapDrag() {
        isTapDragging = false
        onMouseUp?(.left)
        onTapDragChanged?(false)
    }

    private func triggerHaptic() {
        if hapticsEnabled {
            lightHaptic.impactOccurred()
        }
    }

    private func centroid(of touches: Set<UITouch>) -> CGPoint {
        guard !touches.isEmpty else { return .zero }
        var sumX: CGFloat = 0
        var sumY: CGFloat = 0
        for t in touches {
            let loc = t.location(in: self)
            sumX += loc.x
            sumY += loc.y
        }
        let count = CGFloat(touches.count)
        return CGPoint(x: sumX / count, y: sumY / count)
    }
}
