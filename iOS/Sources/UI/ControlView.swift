import AirDeckProtocol
import SwiftUI
import UIKit

struct ControlView: View {
    let serverName: String

    @EnvironmentObject private var client: AirDeckClient
    @EnvironmentObject private var settings: SettingsStore

    @State private var keyboardOpen = false
    @State private var dragLocked = false
    @State private var tapDragging = false
    @State private var showShortcuts = false
    @State private var showSettings = false

    private var surfaceColor: Color { Color(red: 0.075, green: 0.075, blue: 0.09) }

    var body: some View {
        VStack(spacing: 10) {
            topBar

            if !client.accessibilityGranted {
                accessibilityWarning
            }

            trackpadArea

            if keyboardOpen {
                KeyboardBarView(
                    isActive: $keyboardOpen,
                    onText: { client.sendText($0) },
                    onKey: { code, mods in client.sendKey(code: code, modifiers: mods) }
                )
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            mouseButtonsBar
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .animation(.easeInOut(duration: 0.18), value: keyboardOpen)
        .sheet(isPresented: $showShortcuts) {
            MediaShortcutsSheet { code, mods in
                client.sendKey(code: code, modifiers: mods)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet(serverName: serverName)
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color.green)
                    .frame(width: 8, height: 8)
                    .shadow(color: .green.opacity(0.6), radius: 4)

                Text(serverName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)

                if let ms = client.latencyMs {
                    Text("\(ms)ms")
                        .font(.caption2.monospaced())
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            toolbarButton(systemName: "keyboard", active: keyboardOpen) {
                keyboardOpen.toggle()
            }

            toolbarButton(systemName: "command", active: false) {
                showShortcuts = true
            }

            toolbarButton(systemName: "slider.horizontal.3", active: false) {
                showSettings = true
            }

            toolbarButton(systemName: "xmark", active: false) {
                if dragLocked {
                    dragLocked = false
                    client.sendMouseUp(button: .left)
                }
                client.disconnect()
            }
        }
    }

    private func toolbarButton(systemName: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(active ? .black : .white)
                .frame(width: 36, height: 34)
                .background(
                    active ? Color.white : surfaceColor,
                    in: RoundedRectangle(cornerRadius: 10)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
        }
    }

    private var accessibilityWarning: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)
                .font(.caption)
            Text("Enable Accessibility for AirDeck in macOS System Settings.")
                .font(.caption)
                .foregroundColor(.orange)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.orange.opacity(0.35), lineWidth: 1)
        )
    }

    private var trackpadArea: some View {
        let isDragging = dragLocked || tapDragging

        return ZStack {
            RoundedRectangle(cornerRadius: 22)
                .fill(surfaceColor)

            TrackpadDotGrid()
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .allowsHitTesting(false)

            VStack(spacing: 5) {
                Text("1 FINGER MOVE, TAP & DOUBLE-TAP")
                Text("2 FINGERS SCROLL, PINCH & RIGHT CLICK")
                Text("3 FINGERS MISSION CONTROL & SPACES")
            }
            .font(.system(size: 10.5, weight: .medium))
            .tracking(0.7)
            .foregroundColor(Color.white.opacity(0.16))
            .allowsHitTesting(false)

            TrackpadSurfaceView(
                pointerSpeed: settings.pointerSpeed,
                scrollSpeed: settings.scrollSpeed,
                naturalScroll: settings.naturalScroll,
                tapToClick: settings.tapToClick,
                hapticsEnabled: settings.hapticsEnabled,
                dragLocked: dragLocked,
                onMove: { dx, dy in client.sendMouseMove(dx: dx, dy: dy) },
                onScroll: { dx, dy, phase in client.sendScroll(dx: dx, dy: dy, phase: phase) },
                onClick: { btn, count in client.sendMouseClick(button: btn, count: count) },
                onMouseDown: { btn in client.sendMouseDown(button: btn) },
                onMouseUp: { btn in client.sendMouseUp(button: btn) },
                onKey: { code, mods in client.sendKey(code: code, modifiers: mods) },
                onTapDragChanged: { tapDragging = $0 }
            )
            .clipShape(RoundedRectangle(cornerRadius: 22))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .stroke(isDragging ? Color.green.opacity(0.6) : Color.white.opacity(0.08), lineWidth: isDragging ? 1.5 : 1)
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var mouseButtonsBar: some View {
        HStack(spacing: 8) {
            HoldableMouseButton(
                title: "Left",
                surfaceColor: surfaceColor,
                hapticsEnabled: settings.hapticsEnabled,
                onDown: {
                    if dragLocked {
                        dragLocked = false
                        client.sendMouseUp(button: .left)
                    }
                    client.sendMouseDown(button: .left)
                },
                onUp: {
                    client.sendMouseUp(button: .left)
                }
            )

            Button {
                dragLocked.toggle()
                if settings.hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
                if dragLocked {
                    client.sendMouseDown(button: .left)
                } else {
                    client.sendMouseUp(button: .left)
                }
            } label: {
                Text(dragLocked ? "Dragging" : "Drag")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(dragLocked ? .green : .secondary)
                    .padding(.horizontal, 18)
                    .frame(height: 50)
                    .background(
                        dragLocked ? Color.green.opacity(0.15) : surfaceColor,
                        in: RoundedRectangle(cornerRadius: 14)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(dragLocked ? Color.green.opacity(0.55) : Color.white.opacity(0.08), lineWidth: 1)
                    )
            }

            HoldableMouseButton(
                title: "Right",
                surfaceColor: surfaceColor,
                hapticsEnabled: settings.hapticsEnabled,
                onDown: { client.sendMouseDown(button: .right) },
                onUp: { client.sendMouseUp(button: .right) }
            )
        }
    }
}

private struct HoldableMouseButton: View {
    let title: String
    let surfaceColor: Color
    let hapticsEnabled: Bool
    let onDown: () -> Void
    let onUp: () -> Void

    @State private var isPressed = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(isPressed ? Color.white.opacity(0.16) : surfaceColor)
            RoundedRectangle(cornerRadius: 14)
                .stroke(isPressed ? Color.white.opacity(0.28) : Color.white.opacity(0.08), lineWidth: 1)
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundColor(.white)
                .allowsHitTesting(false)
            HoldableTouchSurface(
                onPressChanged: { pressed in
                    guard pressed != isPressed else { return }
                    isPressed = pressed
                    if pressed {
                        if hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        onDown()
                    } else {
                        onUp()
                    }
                }
            )
        }
        .frame(maxWidth: .infinity)
        .frame(height: 50)
    }
}

private struct HoldableTouchSurface: UIViewRepresentable {
    let onPressChanged: (Bool) -> Void

    func makeUIView(context: Context) -> HoldableTouchUIView {
        let v = HoldableTouchUIView()
        v.onPressChanged = onPressChanged
        return v
    }

    func updateUIView(_ uiView: HoldableTouchUIView, context: Context) {
        uiView.onPressChanged = onPressChanged
    }
}

private final class HoldableTouchUIView: UIView {
    var onPressChanged: ((Bool) -> Void)?
    private var activeTouches: Set<UITouch> = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isExclusiveTouch = false
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let wasEmpty = activeTouches.isEmpty
        activeTouches.formUnion(touches)
        if wasEmpty && !activeTouches.isEmpty {
            onPressChanged?(true)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouches.subtract(touches)
        if activeTouches.isEmpty {
            onPressChanged?(false)
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouches.subtract(touches)
        if activeTouches.isEmpty {
            onPressChanged?(false)
        }
    }
}

private struct TrackpadDotGrid: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 24
            let dotRadius: CGFloat = 0.8
            var y: CGFloat = spacing
            while y < size.height {
                var x: CGFloat = spacing
                while x < size.width {
                    let rect = CGRect(x: x - dotRadius, y: y - dotRadius, width: dotRadius * 2, height: dotRadius * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(0.06)))
                    x += spacing
                }
                y += spacing
            }
        }
    }
}
