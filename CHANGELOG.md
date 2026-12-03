# Changelog

All notable changes to AirDeck will be documented in this file.

## [1.1.0] - 2026-12-03

### Added
- **GitHub Releases Auto-Updater**:
  - Shared `SemanticVersion`, `GitHubUpdateChecker`, and `ChecksumParser` in `AirDeckProtocol` with unit tests.
  - **macOS self-updater** (`MacAppUpdater`): periodic background checks against `YujiSeto/AirDeck` GitHub Releases, live download progress, SHA-256 verification, code-signature check, atomic `.app` replacement with rollback safety, and automatic relaunch (only auto-installs when idle; never interrupts active remote sessions). Includes **Auto-update** toggle and manual **Check for Updates** button in the menu bar popover.
  - **iOS update awareness** (`UpdateManager`): checks GitHub Releases on launch and from Settings, surfacing an in-app update banner and direct `.ipa` download link.
  - **Automated AltStore / SideStore feed sync**: `.github/workflows/release.yml` automatically updates `docs/apps.json` with the new version, byte size, and SHA-256 on every tagged release.
- **Website & Sponsorship**:
  - Added **Buy Me a Coffee** (`buymeacoffee.com/yujiseto`) and **GitHub Sponsors** (`github.com/sponsors/YujiSeto`) support cards & links on the GitHub Pages site and `.github/FUNDING.yml`.

## [1.0.0] - 2026-12-03

### Added
- **macOS Menu Bar Server (`AirDeck.app`)**
  - Minimalist menu bar popover with QR code, 6-digit pairing PIN, local URL copy, active client controls, trusted device management, and Launch at Login.
  - Low-latency CoreGraphics input engine with sub-pixel pointer accumulation, multi-display cursor clamping, continuous pixel scrolling, full Unicode typing, keyboard modifiers, and media/system keys.
  - Guided Accessibility permission prompt and automatic status detection.
  - Automatic Bonjour discovery (`_airdeck._tcp`) and persistent SHA-256 hashed trusted device tokens with PIN lockout protection.
  - Built-in minimalist iOS Web App (PWA) served directly from the Mac for instant zero-sideload installation via Safari ("Add to Home Screen").
- **Native iOS Client (`AirDeck`)**
  - Minimalist dark SwiftUI app for iPhone and iPad (iOS 16+).
  - Automatic Bonjour Mac discovery, native camera QR code scanner, manual IP entry, and Keychain-backed 1-tap reconnect.
  - High-responsiveness multi-touch UIKit trackpad surface (1-finger move/tap/double-tap/tap-and-drag, 2-finger scroll & right-click, drag lock, haptic feedback).
  - Real-time `UIKeyInput` keyboard bridge with sticky modifiers (`⌘ ⌃ ⌥ ⇧`), navigation keys, and Media & Shortcuts drawer.
- **Shared Swift Package (`AirDeckProtocol`)**
  - Compact JSON wire protocol, pairing URL/PIN utilities, HTTP/1.1 parser, and RFC 6455 WebSocket codec with unit tests.
