import AirDeckProtocol
import AirDeckServerCore
import SwiftUI

struct MenuBarPopoverView: View {
    @ObservedObject var state: AppState
    @ObservedObject var updater: MacAppUpdater

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerSection

            updateBannerSection

            if !state.accessibilityGranted {
                accessibilityBanner
            }

            if let error = state.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            }

            if state.isRunning {
                connectionCard
            } else {
                pausedCard
            }

            if !state.connectedClients.isEmpty {
                connectedClientsSection
            }

            if !state.trustedDevices.isEmpty {
                trustedDevicesSection
            }

            Divider()

            footerSection
        }
        .padding(16)
        .frame(width: 304)
        .overlay(alignment: .bottom) {
            if let toast = state.copiedToast {
                Text(toast)
                    .font(.caption.weight(.medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.82), in: Capsule())
                    .padding(.bottom, 14)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeInOut(duration: 0.18), value: state.copiedToast)
    }

    private var headerSection: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text("AirDeck")
                        .font(.headline.weight(.semibold))
                }
                Text(statusSubtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Toggle(
                "",
                isOn: Binding(
                    get: { state.isRunning },
                    set: { state.setServerEnabled($0) }
                )
            )
            .toggleStyle(.switch)
            .labelsHidden()
            .controlSize(.small)
        }
    }

    private var accessibilityBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "hand.raised.fill")
                    .foregroundColor(.orange)
                Text("Accessibility Required")
                    .font(.caption.weight(.semibold))
            }
            Text("Grant Accessibility access so AirDeck can control your cursor and keyboard. After updating, remove and re-add AirDeck if needed.")
                .font(.caption2)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button("Grant Access") {
                    state.requestAccessibilityPermission()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("Open Settings") {
                    state.openAccessibilitySettings()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.orange.opacity(0.28), lineWidth: 1)
        )
    }

    private var connectionCard: some View {
        VStack(spacing: 12) {
            if let pairingURL = state.pairingURL,
               let qrImage = QRCodeGenerator.generate(from: pairingURL, dimension: 280) {
                Image(nsImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 152, height: 152)
                    .padding(10)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
                    .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.title2)
                        .foregroundColor(.secondary)
                    Text("Connect to Wi-Fi to pair")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Button("Retry") { state.refreshNetwork() }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
                .frame(height: 140)
            }

            VStack(spacing: 6) {
                Text("PAIRING PIN")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .tracking(1.2)

                HStack(spacing: 8) {
                    Text(state.formattedPIN)
                        .font(.system(size: 24, weight: .semibold, design: .monospaced))
                        .textSelection(.enabled)

                    Button {
                        state.copyPIN()
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.caption)
                    }
                    .buttonStyle(.borderless)
                    .help("Copy PIN")

                    Button {
                        state.regeneratePIN()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.caption)
                    }
                    .buttonStyle(.borderless)
                    .help("Generate new PIN")
                }
            }

            if let address = state.displayAddress {
                Button {
                    state.copyAddress()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "link")
                            .font(.caption2)
                        Text(address)
                            .font(.caption.monospaced())
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "doc.on.doc")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }

            Text("Scan with iPhone Camera or open AirDeck on iOS")
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))
    }

    private var pausedCard: some View {
        VStack(spacing: 6) {
            Image(systemName: "pause.circle")
                .font(.title2)
                .foregroundColor(.secondary)
            Text("AirDeck is paused")
                .font(.subheadline.weight(.medium))
            Text("Toggle the switch above to accept connections.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 14))
    }

    private var connectedClientsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CONNECTED")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.secondary)
                .tracking(1.0)

            ForEach(state.connectedClients) { client in
                HStack(spacing: 8) {
                    Image(systemName: "iphone")
                        .foregroundColor(.green)
                    Text(client.deviceName)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                    Spacer()
                    Button("Disconnect") {
                        state.disconnectClient(client.id)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.green.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
            }
        }
    }

    private var trustedDevicesSection: some View {
        DisclosureGroup(isExpanded: $state.showTrustedDevices) {
            VStack(spacing: 6) {
                ForEach(state.trustedDevices) { device in
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.shield")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(device.name)
                            .font(.caption)
                            .lineLimit(1)
                        Spacer()
                        Button {
                            state.revokeTrustedDevice(device.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption2)
                                .foregroundColor(.red)
                        }
                        .buttonStyle(.borderless)
                        .help("Remove trusted device")
                    }
                    .padding(.vertical, 3)
                }
            }
            .padding(.top, 4)
        } label: {
            Text("Trusted Devices (\(state.trustedDevices.count))")
                .font(.caption.weight(.medium))
                .foregroundColor(.secondary)
        }
    }

    @ViewBuilder
    private var updateBannerSection: some View {
        switch updater.state {
        case .idle:
            EmptyView()

        case .checking:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("Checking GitHub Releases…")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))

        case .upToDate:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.caption)
                Text("AirDeck is up to date (v\(MacAppUpdater.currentAppVersion))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.green.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))

        case let .available(update):
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundColor(.blue)
                    Text("AirDeck v\(update.latestVersion.description) Available")
                        .font(.caption.weight(.semibold))
                }
                HStack(spacing: 8) {
                    Button("Install & Relaunch") {
                        updater.installAvailableUpdate()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button("Release Notes") {
                        updater.openReleasePage()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.blue.opacity(0.11), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.blue.opacity(0.28), lineWidth: 1)
            )

        case let .downloading(progress, version):
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Downloading \(version)…")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Text("\(Int(progress * 100))%")
                        .font(.caption2.monospaced())
                        .foregroundColor(.secondary)
                }
                ProgressView(value: progress)
                    .controlSize(.small)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.blue.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))

        case let .installing(version):
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text("Verifying & installing \(version)…")
                    .font(.caption.weight(.medium))
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.blue.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))

        case let .error(message):
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.orange)
                    .font(.caption)
                Text(message)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private var footerSection: some View {
        VStack(spacing: 8) {
            HStack {
                Toggle(
                    "Launch at Login",
                    isOn: Binding(
                        get: { state.launchAtLogin },
                        set: { state.setLaunchAtLogin($0) }
                    )
                )
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .font(.caption)

                Spacer()

                Toggle(
                    "Auto-update",
                    isOn: Binding(
                        get: { updater.autoUpdateEnabled },
                        set: { updater.autoUpdateEnabled = $0 }
                    )
                )
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .font(.caption)
            }

            HStack {
                Button("Check for Updates") {
                    updater.checkForUpdates(userInitiated: true)
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .foregroundColor(.secondary)

                Spacer()

                Text("v\(MacAppUpdater.currentAppVersion)")
                    .font(.caption2.monospaced())
                    .foregroundColor(.secondary)

                Button("Quit") {
                    state.quit()
                }
                .buttonStyle(.borderless)
                .font(.caption.weight(.medium))
                .foregroundColor(.secondary)
            }
        }
    }

    private var statusColor: Color {
        if !state.isRunning { return .gray }
        if !state.accessibilityGranted { return .orange }
        return state.isConnected ? .green : .blue
    }

    private var statusSubtitle: String {
        if !state.isRunning { return "Paused" }
        if let first = state.connectedClients.first {
            let extra = state.connectedClients.count > 1 ? " +\(state.connectedClients.count - 1)" : ""
            return "Connected to \(first.deviceName)\(extra)"
        }
        return state.accessibilityGranted ? "Ready on \(state.serverName)" : "Accessibility permission needed"
    }
}
