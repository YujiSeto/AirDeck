import AirDeckProtocol
import SwiftUI

struct ConnectView: View {
    @EnvironmentObject private var client: AirDeckClient
    @EnvironmentObject private var browser: BonjourBrowser
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var updater: UpdateManager
    @Environment(\.openURL) private var openURL

    @State private var showQRScanner = false
    @State private var showManualIP = false
    @State private var manualAddress = ""
    @State private var pinInput = ""
    @FocusState private var pinFocused: Bool

    private var surfaceColor: Color { Color(red: 0.075, green: 0.075, blue: 0.09) }
    private var borderColor: Color { Color.white.opacity(0.08) }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    if let update = updater.availableUpdate {
                        updateAvailableBanner(update)
                    }

                    if browser.localNetworkDenied {
                        localNetworkWarning
                    }

                    if let error = client.lastError {
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(.red)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                    }

                    nearbyMacsSection

                    if !offlineSavedMacs.isEmpty {
                        savedMacsSection
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }

            bottomActions
        }
        .sheet(isPresented: $showQRScanner) {
            QRScannerView { scanned in
                showQRScanner = false
                if let target = PairingHelper.parsePairingURL(scanned) {
                    client.connect(target: target)
                }
            }
        }
        .sheet(isPresented: $showManualIP) {
            manualConnectSheet
        }
        .sheet(isPresented: pinSheetBinding) {
            pinEntrySheet
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("AirDeck")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text("Minimalist Mac Mouse & Keyboard")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            Spacer()
            if browser.isSearching {
                ProgressView()
                    .tint(.secondary)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    private func updateAvailableBanner(_ update: AvailableUpdate) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundColor(.blue)
                Text("AirDeck v\(update.latestVersion.description) Available")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                Spacer()
            }

            HStack(spacing: 8) {
                Button {
                    openURL(update.release.iOSIpaAsset?.browserDownloadURL ?? update.release.htmlURL)
                } label: {
                    Text("Download IPA")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 9))
                }

                Button {
                    openURL(update.release.htmlURL)
                } label: {
                    Text("Release Notes")
                        .font(.caption.weight(.medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 9))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.blue.opacity(0.14), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.blue.opacity(0.32), lineWidth: 1))
    }

    private var localNetworkWarning: some View {
        HStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark")
                .foregroundColor(.orange)
            Text("Enable Local Network permission for AirDeck in iOS Settings to discover nearby Macs automatically.")
                .font(.caption)
                .foregroundColor(.orange)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
    }

    private var nearbyMacsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("NEARBY MACS")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
                    .tracking(1.2)
                Spacer()
                Button("Refresh") {
                    browser.start()
                }
                .font(.caption.weight(.medium))
                .foregroundColor(.secondary)
            }

            if browser.discoveredMacs.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "laptopcomputer.and.iphone")
                        .font(.system(size: 32, weight: .light))
                        .foregroundColor(.secondary)
                    Text("Looking for Macs on Wi-Fi…")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.white.opacity(0.85))
                    Text("Open AirDeck on your Mac or scan its QR code below.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 32)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity)
                .background(surfaceColor, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(borderColor, lineWidth: 1))
            } else {
                VStack(spacing: 8) {
                    ForEach(browser.discoveredMacs) { mac in
                        macRow(mac: mac)
                    }
                }
            }
        }
    }

    private func macRow(mac: DiscoveredMac) -> some View {
        let paired = mac.serverId.map { TokenKeychain.hasToken(for: $0) } ?? false
        let isConnectingThis: Bool = {
            if case let .connecting(name) = client.state {
                return name == mac.name
            }
            return false
        }()

        return Button {
            client.connect(to: mac)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.white.opacity(0.06))
                        .frame(width: 42, height: 42)
                    Image(systemName: "laptopcomputer")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(mac.name)
                        .font(.body.weight(.semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(paired ? "Paired · Tap to connect" : "Tap to pair with PIN")
                        .font(.caption)
                        .foregroundColor(paired ? .green : .secondary)
                }

                Spacer()

                if isConnectingThis {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.secondary)
                }
            }
            .padding(14)
            .background(surfaceColor, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(borderColor, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var offlineSavedMacs: [SavedMac] {
        let nearbyIds = Set(browser.discoveredMacs.compactMap(\.serverId))
        return settings.savedMacs.filter { !nearbyIds.contains($0.id) && $0.lastHost != nil }
    }

    private var savedMacsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("RECENT MACS")
                .font(.caption2.weight(.semibold))
                .foregroundColor(.secondary)
                .tracking(1.2)

            VStack(spacing: 8) {
                ForEach(offlineSavedMacs) { saved in
                    Button {
                        client.connect(to: saved)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "clock.arrow.circlepath")
                                .foregroundColor(.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(saved.name)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundColor(.white)
                                if let host = saved.lastHost {
                                    Text("\(host):\(saved.lastPort)")
                                        .font(.caption2.monospaced())
                                        .foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(14)
                        .background(surfaceColor, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(borderColor, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var bottomActions: some View {
        VStack(spacing: 10) {
            Button {
                showQRScanner = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.body.weight(.semibold))
                    Text("Scan Mac QR Code")
                        .font(.body.weight(.semibold))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 15))
            }

            Button {
                showManualIP = true
            } label: {
                Text("Connect by IP Address")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 16)
    }

    private var manualConnectSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Enter the IP address shown in AirDeck on your Mac.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                TextField("192.168.1.42:5050", text: $manualAddress)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.body.monospaced())
                    .padding(14)
                    .background(surfaceColor, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderColor, lineWidth: 1))

                Button {
                    if let target = PairingHelper.parsePairingURL(manualAddress) {
                        showManualIP = false
                        client.connect(target: target)
                    }
                } label: {
                    Text("Connect")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
                }
                .disabled(PairingHelper.parsePairingURL(manualAddress) == nil)

                Spacer()
            }
            .padding(20)
            .navigationTitle("Manual Connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showManualIP = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var pinSheetBinding: Binding<Bool> {
        Binding(
            get: {
                if case .needsPIN = client.state { return true }
                return false
            },
            set: { isPresented in
                if !isPresented {
                    pinInput = ""
                    if case .needsPIN = client.state {
                        client.disconnect()
                    }
                }
            }
        )
    }

    private var pinEntrySheet: some View {
        let info: (name: String, error: String?) = {
            if case let .needsPIN(_, serverName, err) = client.state {
                return (serverName, err)
            }
            return ("Mac", nil)
        }()

        return NavigationStack {
            VStack(spacing: 18) {
                VStack(spacing: 6) {
                    Text("Pair with \(info.name)")
                        .font(.title3.weight(.semibold))
                    Text("Enter the 6-digit PIN shown in AirDeck on your Mac.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                TextField("000000", text: $pinInput)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 32, weight: .semibold, design: .monospaced))
                    .padding(16)
                    .background(surfaceColor, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))
                    .focused($pinFocused)
                    .onChange(of: pinInput) { newValue in
                        let digits = String(newValue.filter(\.isNumber).prefix(6))
                        if digits != newValue {
                            pinInput = digits
                        }
                        if digits.count == 6 {
                            client.submitPIN(digits)
                        }
                    }

                if let error = info.error {
                    Text(error)
                        .font(.footnote)
                        .foregroundColor(.red)
                }

                Button {
                    client.submitPIN(pinInput)
                } label: {
                    Text("Pair")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
                }
                .disabled(pinInput.count != 6)

                Spacer()
            }
            .padding(24)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        pinInput = ""
                        client.disconnect()
                    }
                }
            }
            .onAppear {
                pinInput = ""
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    pinFocused = true
                }
            }
        }
        .presentationDetents([.medium])
    }
}
