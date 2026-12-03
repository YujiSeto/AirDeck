import AirDeckProtocol
import SwiftUI
import UIKit

struct MediaShortcutsSheet: View {
    let onSendKey: (String, [KeyModifier]) -> Void
    @Environment(\.dismiss) private var dismiss

    private struct ShortcutItem: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let icon: String
        let code: String
        let mods: [KeyModifier]
    }

    private let items: [ShortcutItem] = [
        ShortcutItem(title: "Vol −", subtitle: "Audio", icon: "speaker.wave.1", code: SpecialKey.volumeDown.rawValue, mods: []),
        ShortcutItem(title: "Mute", subtitle: "Audio", icon: "speaker.slash", code: SpecialKey.mute.rawValue, mods: []),
        ShortcutItem(title: "Vol +", subtitle: "Audio", icon: "speaker.wave.3", code: SpecialKey.volumeUp.rawValue, mods: []),
        ShortcutItem(title: "Previous", subtitle: "Media", icon: "backward.fill", code: SpecialKey.prevTrack.rawValue, mods: []),
        ShortcutItem(title: "Play / Pause", subtitle: "Media", icon: "playpause.fill", code: SpecialKey.playPause.rawValue, mods: []),
        ShortcutItem(title: "Next", subtitle: "Media", icon: "forward.fill", code: SpecialKey.nextTrack.rawValue, mods: []),
        ShortcutItem(title: "Spotlight", subtitle: "⌘ Space", icon: "magnifyingglass", code: SpecialKey.space.rawValue, mods: [.cmd]),
        ShortcutItem(title: "Switch App", subtitle: "⌘ Tab", icon: "rectangle.stack", code: SpecialKey.tab.rawValue, mods: [.cmd]),
        ShortcutItem(title: "Close", subtitle: "⌘ W", icon: "xmark.square", code: "w", mods: [.cmd]),
        ShortcutItem(title: "Copy", subtitle: "⌘ C", icon: "doc.on.doc", code: "c", mods: [.cmd]),
        ShortcutItem(title: "Paste", subtitle: "⌘ V", icon: "doc.on.clipboard", code: "v", mods: [.cmd]),
        ShortcutItem(title: "Undo", subtitle: "⌘ Z", icon: "arrow.uturn.backward", code: "z", mods: [.cmd])
    ]

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        NavigationStack {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(items) { item in
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        onSendKey(item.code, item.mods)
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: item.icon)
                                .font(.system(size: 18, weight: .medium))
                                .foregroundColor(.white)
                            Text(item.title)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            Text(item.subtitle)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
            .navigationTitle("Media & Shortcuts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
