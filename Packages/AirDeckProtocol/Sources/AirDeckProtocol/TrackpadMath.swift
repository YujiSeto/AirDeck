import Foundation

public enum TrackpadMath {
    /// MacBook-style velocity-based pointer acceleration curve.
    /// Frame-rate independent (works identically on 60Hz and 120Hz displays).
    public static func pointerDelta(
        dx: Double,
        dy: Double,
        dt: Double,
        sensitivity: Double
    ) -> (dx: Double, dy: Double) {
        guard dx.isFinite, dy.isFinite, sensitivity.isFinite else { return (0, 0) }
        let dist = hypot(dx, dy)
        guard dist > 0 else { return (0, 0) }

        let clampedDt = min(max(dt, 0.004), 0.05)
        let velocity = dist / clampedDt
        let excess = max(0.0, velocity - 35.0)
        let cappedExcess = min(excess, 1200.0)
        let curve = min(3.6, 0.56 + 0.0032 * excess + 0.0000006 * cappedExcess * cappedExcess)
        let factor = curve * max(0.2, sensitivity)
        return (dx * factor, dy * factor)
    }

    /// Applies subtle axis-bias when scrolling predominantly vertically or horizontally,
    /// matching macOS Magic Trackpad scroll feel while still allowing diagonal panning.
    public static func scrollDelta(
        dx: Double,
        dy: Double,
        scrollSpeed: Double,
        naturalScroll: Bool
    ) -> (dx: Double, dy: Double) {
        guard dx.isFinite, dy.isFinite, scrollSpeed.isFinite else { return (0, 0) }
        var sx = dx
        var sy = dy
        let absX = abs(sx)
        let absY = abs(sy)

        // Dampen minor cross-axis wobble when scrolling mostly along one axis
        if absY > absX * 2.4 && absX < 3.0 {
            sx = 0
        } else if absX > absY * 2.4 && absY < 3.0 {
            sy = 0
        }

        let dir = naturalScroll ? 1.0 : -1.0
        let scale = max(0.2, scrollSpeed) * 2.1 * dir
        return (sx * scale, sy * scale)
    }
}
