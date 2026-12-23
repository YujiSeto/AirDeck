# Changelog

All notable changes to AirDeck will be documented in this file.

## [1.2.0] - 2026-12-23

### Fixed & Improved
- **Reliable Clicks Everywhere on macOS (Dock, Menu Bar, Desktop Icons, & Inside Apps)**:
  - Upgraded `CGEventInputInjector` to use a persistent `.hidSystemState` `CGEventSource` with zero suppression interval, monotonically incrementing `mouseEventNumber`, explicit button numbers & pressure, realistic 16ms click dwell timing, and hover pre-sync before clicks so Dock icons, Menu Bar items, Finder/Desktop icons, and app controls register every single click.
  - Replaced stale per-frame cursor reads with high-precision virtual cursor tracking (re-synced automatically with hardware mouse/trackpad movement) and edge-push delta forwarding so auto-hidden Dock & Menu Bar reveal smoothly.
  - Fixed a bug where double-tapping to open icons/folders/items was intercepted by tap-and-drag; double-click and triple-click are now tracked natively on the macOS server (`clickState` 1 → 2 → 3) while tap-and-drag only engages once the finger actually moves.
- **MacBook-Grade Trackpad & Multi-Touch Precision (Native iOS App & Built-in PWA)**:
  - Replaced naive per-frame scaling with a frame-rate-independent MacBook velocity S-curve (`TrackpadMath`), providing steady precision at low speed and fast multi-monitor flicks at high speed on both 60Hz and 120Hz displays.
  - Rewrote multi-touch handling with per-finger identity tracking and a full gesture state machine, eliminating cursor drift during taps and centroid jumps when landing/lifting 2 or 3 fingers asynchronously.
  - Added native macOS continuous scroll phases (`began` / `changed` / `ended`) with smooth MacBook inertial momentum (`momentumBegan` / `momentumChanged` / `momentumEnded`) and cross-axis scroll stabilization.
  - Added MacBook multi-touch gestures: 2-finger pinch-to-zoom (`⌘+`/`⌘−`), 3-finger swipe up/down (Mission Control / App Exposé), 3-finger swipe left/right (Switch Spaces), and 3-finger tap (Middle Click).
  - Upgraded bottom Left & Right buttons to support true press-and-hold simultaneous with trackpad dragging.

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
