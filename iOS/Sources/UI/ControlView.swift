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

            VStack(spacing: 6) {
                Text("1 FINGER MOVE & TAP")
                Text("2 FINGERS SCROLL & RIGHT CLICK")
            }
            .font(.system(size: 11, weight: .medium))
            .tracking(0.8)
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
                onScroll: { dx, dy in client.sendScroll(dx: dx, dy: dy) },
                onClick: { btn, count in client.sendMouseClick(button: btn, count: count) },
                onMouseDown: { btn in client.sendMouseDown(button: btn) },
                onMouseUp: { btn in client.sendMouseUp(button: btn) },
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
            mouseActionButton("Left") {
                if dragLocked {
                    dragLocked = false
                    client.sendMouseUp(button: .left)
                }
                client.sendMouseClick(button: .left)
            }

            Button {
                dragLocked.toggle()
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

            mouseActionButton("Right") {
                client.sendMouseClick(button: .right)
            }
        }
    }

    private func mouseActionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            if settings.hapticsEnabled {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            action()
        } label: {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(surfaceColor, in: RoundedRectangle(cornerRadius: 14))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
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
