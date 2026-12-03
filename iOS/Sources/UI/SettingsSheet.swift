import SwiftUI

struct SettingsSheet: View {
    let serverName: String

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var client: AirDeckClient
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Trackpad") {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Pointer Speed")
                            Spacer()
                            Text(String(format: "%.1fx", settings.pointerSpeed))
                                .font(.caption.monospaced())
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $settings.pointerSpeed, in: 0.5...3.0, step: 0.1)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Scroll Speed")
                            Spacer()
                            Text(String(format: "%.1fx", settings.scrollSpeed))
                                .font(.caption.monospaced())
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $settings.scrollSpeed, in: 0.5...3.0, step: 0.1)
                    }

                    Toggle("Natural Scrolling", isOn: $settings.naturalScroll)
                    Toggle("Tap to Click", isOn: $settings.tapToClick)
                    Toggle("Haptic Feedback", isOn: $settings.hapticsEnabled)
                }

                Section("Connection") {
                    HStack {
                        Text("Connected Mac")
                        Spacer()
                        Text(serverName)
                            .foregroundColor(.secondary)
                    }

                    Button("Forget Pairing & Disconnect", role: .destructive) {
                        dismiss()
                        client.forgetCurrentMac()
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
