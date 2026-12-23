# AirDeck

Minimalist mouse & keyboard remote control for **macOS** from **iOS** over local Wi-Fi.

🌐 **Website:** https://yujiseto.github.io/AirDeck/ · 📦 **Latest Release:** https://github.com/YujiSeto/AirDeck/releases/latest

AirDeck pairs your iPhone or iPad with your Mac in seconds — using automatic Bonjour discovery, a QR code, or a 6-digit PIN — and remembers trusted devices for instant 1-tap reconnects.

---

## Highlights

- **Minimalist by design** — Lives quietly in the macOS menu bar (`LSUIElement`) and gives you a full-screen dark trackpad + keyboard on iOS.
- **Simple, secure connection** — Auto-discovers Macs on Wi-Fi via Bonjour (`_airdeck._tcp`), supports QR code scan & 6-digit PIN pairing, stores per-device hashed tokens, and lets you revoke trusted devices anytime.
- **Two ways to use on iOS**:
  1. **Native iOS App (`AirDeck-iOS-unsigned.ipa`)** — SwiftUI + multi-touch UIKit trackpad + Bonjour auto-discovery + Keychain pairing + Haptics.
  2. **Instant iOS Web App (PWA)** — Built right into the macOS server. Scan the Mac's QR code with your iPhone Camera, tap **Share → Add to Home Screen**, and start controlling immediately with zero sideloading.
- **Smooth low-latency input** — `TCP_NODELAY` WebSocket transport, sub-pixel cursor tracking, multi-display support, natural pixel scrolling, Unicode typing, sticky modifiers (`⌘ ⌃ ⌥ ⇧`), and macOS media/shortcut controls.
- **Automatic GitHub Releases updates** — The macOS menu bar app checks GitHub Releases automatically, verifies SHA-256 checksums, swaps `AirDeck.app` atomically, and relaunches; the iOS app notifies on new releases and automatically syncs the AltStore / SideStore feed on every release.

---

## Quick Start

### 1. Install on macOS (Server)

1. Download **`AirDeck-macOS.dmg`** (or **`AirDeck-macOS.zip`**) from the [Latest GitHub Release](https://github.com/YujiSeto/AirDeck/releases/latest).
2. Drag **AirDeck.app** to **Applications** and open it.
   > **Note (unsigned app):** On first launch, if macOS shows an unidentified developer notice, right-click `AirDeck.app` → **Open** (or allow it in **System Settings → Privacy & Security**).
3. Click the **AirDeck** icon in the menu bar and click **Grant Access** to enable **Accessibility** permission (**System Settings → Privacy & Security → Accessibility → AirDeck**).

### 2. Connect from iOS (Client)

Choose whichever option you prefer:

#### Option A — Instant Install via Built-in iOS Web App (No Sideloading)
1. Click the **AirDeck** icon in your Mac's menu bar.
2. Point your **iPhone Camera** at the QR code and open the link in Safari — it pairs automatically!
3. Tap **Share → Add to Home Screen** to install AirDeck as a full-screen app on iOS.

#### Option B — Native iOS App (`.ipa` Sideload or Xcode)
1. Download **`AirDeck-iOS-unsigned.ipa`** from the [GitHub Release](https://github.com/YujiSeto/AirDeck/releases/latest) and install it with **AltStore**, **SideStore**, or **Sideloadly** (or add the AltStore/SideStore source URL `https://yujiseto.github.io/AirDeck/apps.json`) — or open the `iOS/` project in Xcode (after running `xcodegen generate`) and deploy directly to your iPhone.
2. Open **AirDeck** on your iPhone — your Mac appears automatically under **Nearby Macs** (or tap **Scan Mac QR Code**).
3. Enter the 6-digit PIN shown on your Mac once. Future connections are 1-tap!

---

## Gestures & Controls

| Gesture / Control | Action |
|---|---|
| **1-finger drag** | Move mouse cursor |
| **1-finger tap** | Left click |
| **1-finger double tap** | Double click |
| **1-finger tap, then drag** | Click & drag |
| **2-finger tap** | Right click |
| **2-finger drag** | Smooth MacBook scrolling with elastic momentum |
| **2-finger pinch** | Zoom in / out (`⌘ +` / `⌘ -`) |
| **3-finger swipe** | Mission Control (`↑`), App Exposé (`↓`), Switch Spaces (`←` / `→`) |
| **3-finger tap** | Middle click (open link in new tab) |
| **Left / Right / Drag buttons** | Hold `Left` while moving to drag, or toggle `Drag` lock |
| **Keyboard (`⌨`)** | Real-time typing + sticky `⌘ ⌃ ⌥ ⇧`, `Esc`, `Tab`, Arrows, `⌫`, `↵` |
| **Shortcuts (`⌘`)** | Volume, Mute, Play/Pause, Next/Prev, Spotlight, App Switch, Copy/Paste/Undo |

---

## Architecture

```text
AirDeck/
├── Packages/AirDeckProtocol/   # Shared Swift package (wire protocol, pairing, HTTP, RFC 6455 WebSocket)
├── macOS/                      # Native macOS menu bar server (SwiftUI + Network.framework + CoreGraphics + embedded PWA)
├── iOS/                        # Native iOS SwiftUI client (Bonjour + NWProtocolWebSocket + UIKit trackpad + QR scanner)
├── scripts/                    # Icon generator & macOS/iOS release build scripts
└── .github/workflows/          # CI tests & automated universal DMG + unsigned IPA GitHub Releases
```

---

## Building from Source

### Requirements
- **macOS server**: macOS 13+, Swift 5.10+ (Xcode or Command Line Tools)
- **iOS app**: Xcode 15/16+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

### Commands
```bash
# Run protocol & server tests
swift test --package-path Packages/AirDeckProtocol
swift test --package-path macOS

# Build macOS AirDeck.app, DMG, and ZIP into ./dist
./scripts/build_macos.sh

# Build native iOS unsigned IPA into ./dist (requires Xcode + XcodeGen)
./scripts/build_ios.sh
```

---

## Support

If you find AirDeck useful, you can support ongoing development:

- ☕ **Buy Me a Coffee**: https://buymeacoffee.com/yujiseto
- 💖 **GitHub Sponsors**: https://github.com/sponsors/YujiSeto

---

## License

MIT License — see [LICENSE](LICENSE).
