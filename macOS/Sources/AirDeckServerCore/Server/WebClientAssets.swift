import Foundation

public enum WebClientAssets {
    public static let iconSVG: String = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
      <defs>
        <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0%" stop-color="#1A1A20"/>
          <stop offset="100%" stop-color="#09090B"/>
        </linearGradient>
      </defs>
      <rect width="512" height="512" rx="112" fill="url(#bg)"/>
      <rect x="88" y="104" width="336" height="240" rx="44" fill="none" stroke="#F5F5F7" stroke-width="22"/>
      <line x1="168" y1="398" x2="344" y2="398" stroke="#F5F5F7" stroke-width="22" stroke-linecap="round"/>
      <circle cx="256" cy="224" r="24" fill="#F5F5F7"/>
      <path d="M214 182 A60 60 0 0 1 298 182" fill="none" stroke="#30D158" stroke-width="16" stroke-linecap="round"/>
    </svg>
    """

    public static let manifestJSON: String = """
    {
      "name": "AirDeck",
      "short_name": "AirDeck",
      "description": "Minimalist Mac mouse & keyboard controller",
      "start_url": "/",
      "display": "standalone",
      "background_color": "#09090B",
      "theme_color": "#09090B",
      "orientation": "portrait",
      "icons": [
        {
          "src": "/icon.svg",
          "sizes": "any",
          "type": "image/svg+xml",
          "purpose": "any maskable"
        }
      ]
    }
    """

    public static let indexHTML: String = #"""
    <!doctype html>
    <html lang="en">
    <head>
      <meta charset="utf-8" />
      <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover" />
      <meta name="apple-mobile-web-app-capable" content="yes" />
      <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent" />
      <meta name="apple-mobile-web-app-title" content="AirDeck" />
      <meta name="theme-color" content="#09090B" />
      <link rel="manifest" href="/manifest.webmanifest" />
      <link rel="icon" href="/icon.svg" type="image/svg+xml" />
      <link rel="apple-touch-icon" href="/icon.svg" />
      <title>AirDeck</title>
      <style>
        :root {
          --bg: #09090B;
          --surface: #121216;
          --surface-2: #1A1A20;
          --surface-3: #24242D;
          --border: rgba(255, 255, 255, 0.08);
          --text: #F5F5F7;
          --muted: #8E8E93;
          --accent: #FFFFFF;
          --green: #30D158;
          --amber: #FF9F0A;
          --red: #FF453A;
        }
        * {
          box-sizing: border-box;
          -webkit-tap-highlight-color: transparent;
          -webkit-user-select: none;
          user-select: none;
        }
        html, body {
          margin: 0;
          padding: 0;
          width: 100%;
          height: 100%;
          background: var(--bg);
          color: var(--text);
          font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "SF Pro Display", sans-serif;
          overflow: hidden;
          overscroll-behavior: none;
          position: fixed;
          inset: 0;
        }
        #app {
          display: flex;
          flex-direction: column;
          width: 100%;
          height: 100dvh;
          padding-top: env(safe-area-inset-top);
          padding-bottom: env(safe-area-inset-bottom);
        }
        .topbar {
          display: flex;
          align-items: center;
          justify-content: space-between;
          padding: 10px 14px;
          gap: 8px;
          flex-shrink: 0;
        }
        .brand {
          display: flex;
          align-items: center;
          gap: 8px;
          min-width: 0;
        }
        .dot {
          width: 8px;
          height: 8px;
          border-radius: 50%;
          background: var(--muted);
          flex-shrink: 0;
          transition: background 0.2s;
        }
        .dot.connected { background: var(--green); box-shadow: 0 0 8px rgba(48,209,88,0.6); }
        .dot.connecting { background: var(--amber); }
        .dot.error { background: var(--red); }
        .server-name {
          font-size: 14px;
          font-weight: 600;
          letter-spacing: -0.01em;
          white-space: nowrap;
          overflow: hidden;
          text-overflow: ellipsis;
        }
        .actions {
          display: flex;
          align-items: center;
          gap: 6px;
        }
        .icon-btn {
          appearance: none;
          border: 1px solid var(--border);
          background: var(--surface);
          color: var(--text);
          height: 34px;
          min-width: 34px;
          padding: 0 10px;
          border-radius: 10px;
          font-size: 14px;
          font-weight: 500;
          display: inline-flex;
          align-items: center;
          justify-content: center;
          cursor: pointer;
          transition: background 0.15s, border-color 0.15s, transform 0.1s;
        }
        .icon-btn:active { transform: scale(0.95); }
        .icon-btn.active {
          background: var(--accent);
          color: #09090B;
          border-color: var(--accent);
        }
        .banner {
          margin: 0 14px 8px;
          padding: 9px 12px;
          border-radius: 12px;
          font-size: 12px;
          line-height: 1.35;
          display: none;
          align-items: center;
          justify-content: space-between;
          gap: 10px;
          flex-shrink: 0;
        }
        .banner.show { display: flex; }
        .banner.warn {
          background: rgba(255, 159, 10, 0.14);
          border: 1px solid rgba(255, 159, 10, 0.35);
          color: #FFD180;
        }
        .banner.tip {
          background: var(--surface);
          border: 1px solid var(--border);
          color: var(--muted);
        }
        .banner button {
          background: none;
          border: none;
          color: inherit;
          font-size: 15px;
          padding: 0 4px;
          cursor: pointer;
        }
        #control-view {
          display: flex;
          flex-direction: column;
          flex: 1;
          min-height: 0;
          padding: 0 14px 12px;
          gap: 10px;
        }
        #trackpad {
          flex: 1;
          min-height: 120px;
          background: var(--surface);
          background-image: radial-gradient(rgba(255,255,255,0.06) 1px, transparent 1px);
          background-size: 24px 24px;
          border: 1px solid var(--border);
          border-radius: 22px;
          position: relative;
          touch-action: none;
          overflow: hidden;
          display: flex;
          align-items: center;
          justify-content: center;
        }
        #trackpad.dragging {
          border-color: rgba(48, 209, 88, 0.55);
          box-shadow: inset 0 0 0 1px rgba(48, 209, 88, 0.25);
        }
        .pad-hint {
          color: rgba(255,255,255,0.18);
          font-size: 12px;
          letter-spacing: 0.04em;
          text-transform: uppercase;
          pointer-events: none;
          text-align: center;
          line-height: 1.7;
        }
        .mouse-bar {
          display: grid;
          grid-template-columns: 1fr auto 1fr;
          gap: 8px;
          flex-shrink: 0;
        }
        .mouse-btn {
          appearance: none;
          border: 1px solid var(--border);
          background: var(--surface);
          color: var(--text);
          height: 50px;
          border-radius: 14px;
          font-size: 13px;
          font-weight: 500;
          letter-spacing: -0.01em;
          cursor: pointer;
          transition: background 0.1s, transform 0.08s;
        }
        .mouse-btn:active, .mouse-btn.pressed { background: var(--surface-3); border-color: rgba(255,255,255,0.24); transform: scale(0.98); }
        .mouse-btn.drag-btn { padding: 0 18px; color: var(--muted); }
        .mouse-btn.drag-btn.active {
          background: rgba(48, 209, 88, 0.16);
          border-color: rgba(48, 209, 88, 0.6);
          color: var(--green);
        }
        #kb-dock {
          display: none;
          flex-direction: column;
          gap: 8px;
          flex-shrink: 0;
        }
        #kb-dock.open { display: flex; }
        .kb-strip {
          display: flex;
          gap: 6px;
          overflow-x: auto;
          padding-bottom: 2px;
          scrollbar-width: none;
        }
        .kb-strip::-webkit-scrollbar { display: none; }
        .key-pill {
          appearance: none;
          border: 1px solid var(--border);
          background: var(--surface-2);
          color: var(--text);
          height: 36px;
          min-width: 40px;
          padding: 0 11px;
          border-radius: 10px;
          font-size: 13px;
          font-weight: 500;
          flex-shrink: 0;
          cursor: pointer;
        }
        .key-pill.active {
          background: var(--accent);
          color: #09090B;
          border-color: var(--accent);
        }
        .kb-input-row {
          display: flex;
          gap: 8px;
        }
        #kb-input {
          flex: 1;
          background: var(--surface);
          border: 1px solid var(--border);
          border-radius: 12px;
          color: var(--text);
          padding: 10px 12px;
          font-size: 16px;
          outline: none;
          -webkit-user-select: text;
          user-select: text;
        }
        #kb-input:focus { border-color: rgba(255,255,255,0.28); }
        #pair-view {
          display: none;
          flex: 1;
          flex-direction: column;
          align-items: center;
          justify-content: center;
          padding: 24px;
          text-align: center;
        }
        #pair-view.show { display: flex; }
        .pair-card {
          width: 100%;
          max-width: 320px;
          background: var(--surface);
          border: 1px solid var(--border);
          border-radius: 22px;
          padding: 24px 20px;
        }
        .pair-card h2 {
          margin: 0 0 6px;
          font-size: 20px;
          font-weight: 600;
          letter-spacing: -0.02em;
        }
        .pair-card p {
          margin: 0 0 18px;
          font-size: 13px;
          color: var(--muted);
        }
        #pin-input {
          width: 100%;
          background: var(--surface-2);
          border: 1px solid var(--border);
          border-radius: 14px;
          color: var(--text);
          font-size: 28px;
          font-weight: 600;
          letter-spacing: 0.25em;
          text-align: center;
          padding: 14px 12px;
          outline: none;
          -webkit-user-select: text;
          user-select: text;
        }
        #pin-input:focus { border-color: rgba(255,255,255,0.35); }
        #pin-error {
          min-height: 18px;
          margin: 10px 0 12px;
          font-size: 12px;
          color: var(--red);
        }
        .primary-btn {
          width: 100%;
          appearance: none;
          border: none;
          background: var(--accent);
          color: #09090B;
          font-size: 15px;
          font-weight: 600;
          height: 46px;
          border-radius: 13px;
          cursor: pointer;
        }
        .sheet-backdrop {
          position: fixed;
          inset: 0;
          background: rgba(0,0,0,0.62);
          display: none;
          align-items: flex-end;
          justify-content: center;
          z-index: 40;
          padding: 12px;
          padding-bottom: calc(12px + env(safe-area-inset-bottom));
        }
        .sheet-backdrop.open { display: flex; }
        .sheet {
          width: 100%;
          max-width: 440px;
          background: var(--surface);
          border: 1px solid var(--border);
          border-radius: 22px;
          padding: 18px;
          display: flex;
          flex-direction: column;
          gap: 14px;
        }
        .sheet-header {
          display: flex;
          align-items: center;
          justify-content: space-between;
        }
        .sheet-title { font-size: 15px; font-weight: 600; }
        .shortcut-grid {
          display: grid;
          grid-template-columns: repeat(3, 1fr);
          gap: 8px;
        }
        .shortcut-btn {
          appearance: none;
          border: 1px solid var(--border);
          background: var(--surface-2);
          color: var(--text);
          border-radius: 12px;
          padding: 12px 8px;
          font-size: 12px;
          font-weight: 500;
          display: flex;
          flex-direction: column;
          align-items: center;
          gap: 4px;
          cursor: pointer;
        }
        .shortcut-btn:active { background: var(--surface-3); }
        .shortcut-btn span.sub { font-size: 10px; color: var(--muted); }
        .setting-row {
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 12px;
          font-size: 14px;
        }
        .setting-row input[type="range"] { width: 150px; accent-color: #FFFFFF; }
        .danger-btn {
          appearance: none;
          border: 1px solid rgba(255,69,58,0.35);
          background: rgba(255,69,58,0.12);
          color: var(--red);
          height: 42px;
          border-radius: 12px;
          font-size: 14px;
          font-weight: 500;
          cursor: pointer;
        }
      </style>
    </head>
    <body>
      <div id="app">
        <div class="topbar">
          <div class="brand">
            <div id="status-dot" class="dot connecting"></div>
            <div id="server-name" class="server-name">AirDeck</div>
          </div>
          <div class="actions">
            <button id="btn-kb" class="icon-btn" title="Keyboard">⌨</button>
            <button id="btn-shortcuts" class="icon-btn" title="Shortcuts & Media">⌘</button>
            <button id="btn-settings" class="icon-btn" title="Settings">⚙</button>
          </div>
        </div>

        <div id="accessibility-banner" class="banner warn">
          <span>Enable <strong>Accessibility</strong> for AirDeck in macOS System Settings to move the cursor and type.</span>
        </div>

        <div id="pwa-tip" class="banner tip">
          <span>Tip: Tap Share → <strong>Add to Home Screen</strong> for full-screen AirDeck.</span>
          <button id="dismiss-tip" aria-label="Dismiss">×</button>
        </div>

        <div id="pair-view">
          <div class="pair-card">
            <h2>Pair with Mac</h2>
            <p id="pair-subtitle">Enter the 6-digit PIN shown in AirDeck on your Mac.</p>
            <input id="pin-input" type="tel" inputmode="numeric" maxlength="6" autocomplete="one-time-code" placeholder="000000" />
            <div id="pin-error"></div>
            <button id="btn-pair" class="primary-btn">Connect</button>
          </div>
        </div>

        <div id="control-view">
          <div id="trackpad">
            <div class="pad-hint">1 Finger Move, Tap &amp; Double-Tap<br/>2 Fingers Scroll, Pinch &amp; Right Click<br/>3 Fingers Mission Control &amp; Spaces</div>
          </div>

          <div id="kb-dock">
            <div class="kb-strip">
              <button class="key-pill mod-key" data-mod="cmd">⌘</button>
              <button class="key-pill mod-key" data-mod="ctrl">⌃</button>
              <button class="key-pill mod-key" data-mod="opt">⌥</button>
              <button class="key-pill mod-key" data-mod="shift">⇧</button>
              <button class="key-pill spec-key" data-key="escape">Esc</button>
              <button class="key-pill spec-key" data-key="tab">Tab</button>
              <button class="key-pill spec-key" data-key="left">←</button>
              <button class="key-pill spec-key" data-key="up">↑</button>
              <button class="key-pill spec-key" data-key="down">↓</button>
              <button class="key-pill spec-key" data-key="right">→</button>
              <button class="key-pill spec-key" data-key="backspace">⌫</button>
              <button class="key-pill spec-key" data-key="return">↵</button>
            </div>
            <div class="kb-input-row">
              <input id="kb-input" type="text" autocomplete="off" autocorrect="off" autocapitalize="off" spellcheck="false" placeholder="Type on Mac…" />
              <button id="btn-kb-done" class="icon-btn">Done</button>
            </div>
          </div>

          <div class="mouse-bar">
            <button id="btn-left" class="mouse-btn">Left</button>
            <button id="btn-drag" class="mouse-btn drag-btn">Drag</button>
            <button id="btn-right" class="mouse-btn">Right</button>
          </div>
        </div>
      </div>

      <!-- Shortcuts & Media Sheet -->
      <div id="sheet-shortcuts" class="sheet-backdrop">
        <div class="sheet">
          <div class="sheet-header">
            <span class="sheet-title">Media &amp; Shortcuts</span>
            <button class="icon-btn close-sheet">Done</button>
          </div>
          <div class="shortcut-grid">
            <button class="shortcut-btn" data-key="volumeDown">Vol −<span class="sub">Audio</span></button>
            <button class="shortcut-btn" data-key="mute">Mute<span class="sub">Audio</span></button>
            <button class="shortcut-btn" data-key="volumeUp">Vol +<span class="sub">Audio</span></button>
            <button class="shortcut-btn" data-key="prevTrack">Prev<span class="sub">Media</span></button>
            <button class="shortcut-btn" data-key="playPause">Play / Pause<span class="sub">Media</span></button>
            <button class="shortcut-btn" data-key="nextTrack">Next<span class="sub">Media</span></button>
            <button class="shortcut-btn" data-key="space" data-mods="cmd">Spotlight<span class="sub">⌘ Space</span></button>
            <button class="shortcut-btn" data-key="tab" data-mods="cmd">Switch App<span class="sub">⌘ Tab</span></button>
            <button class="shortcut-btn" data-key="w" data-mods="cmd">Close<span class="sub">⌘ W</span></button>
            <button class="shortcut-btn" data-key="c" data-mods="cmd">Copy<span class="sub">⌘ C</span></button>
            <button class="shortcut-btn" data-key="v" data-mods="cmd">Paste<span class="sub">⌘ V</span></button>
            <button class="shortcut-btn" data-key="z" data-mods="cmd">Undo<span class="sub">⌘ Z</span></button>
          </div>
        </div>
      </div>

      <!-- Settings Sheet -->
      <div id="sheet-settings" class="sheet-backdrop">
        <div class="sheet">
          <div class="sheet-header">
            <span class="sheet-title">Trackpad Settings</span>
            <button class="icon-btn close-sheet">Done</button>
          </div>
          <div class="setting-row">
            <label for="opt-speed">Pointer Speed</label>
            <input id="opt-speed" type="range" min="0.5" max="3.0" step="0.1" />
          </div>
          <div class="setting-row">
            <label for="opt-scroll">Scroll Speed</label>
            <input id="opt-scroll" type="range" min="0.5" max="3.0" step="0.1" />
          </div>
          <div class="setting-row">
            <label for="opt-natural">Natural Scrolling</label>
            <input id="opt-natural" type="checkbox" />
          </div>
          <div class="setting-row">
            <label for="opt-tap">Tap to Click</label>
            <input id="opt-tap" type="checkbox" />
          </div>
          <button id="btn-forget" class="danger-btn">Forget Pairing</button>
        </div>
      </div>

      <script>
      (() => {
        const SENTINEL = "\u200B";
        const STORAGE = {
          deviceId: "airdeck.deviceId",
          tokenPrefix: "airdeck.token.",
          settings: "airdeck.settings",
          tipDismissed: "airdeck.tipDismissed"
        };

        const defaultSettings = { speed: 1.4, scrollSpeed: 1.3, naturalScroll: true, tapToClick: true };
        let settings = { ...defaultSettings };
        try {
          const saved = JSON.parse(localStorage.getItem(STORAGE.settings) || "{}");
          settings = { ...defaultSettings, ...saved };
        } catch {}

        function saveSettings() {
          localStorage.setItem(STORAGE.settings, JSON.stringify(settings));
        }

        function getDeviceId() {
          let id = localStorage.getItem(STORAGE.deviceId);
          if (!id) {
            id = (crypto.randomUUID ? crypto.randomUUID() : ("web-" + Math.random().toString(36).slice(2) + Date.now().toString(36)));
            localStorage.setItem(STORAGE.deviceId, id);
          }
          return id;
        }

        function getDeviceName() {
          const ua = navigator.userAgent;
          if (/iPhone/.test(ua)) return "iPhone (Web)";
          if (/iPad/.test(ua)) return "iPad (Web)";
          return "Web Client";
        }

        const tokenKey = STORAGE.tokenPrefix + location.host;
        let authToken = localStorage.getItem(tokenKey);

        // Read optional #pin=... from QR scan and clear URL bar
        let initialPin = null;
        if (location.hash && location.hash.length > 1) {
          const params = new URLSearchParams(location.hash.slice(1));
          const p = (params.get("pin") || "").replace(/\D/g, "");
          if (p.length === 6) initialPin = p;
          history.replaceState(null, "", location.pathname);
        }

        // DOM references
        const dotEl = document.getElementById("status-dot");
        const serverNameEl = document.getElementById("server-name");
        const accBannerEl = document.getElementById("accessibility-banner");
        const pwaTipEl = document.getElementById("pwa-tip");
        const pairViewEl = document.getElementById("pair-view");
        const pairSubEl = document.getElementById("pair-subtitle");
        const controlViewEl = document.getElementById("control-view");
        const pinInputEl = document.getElementById("pin-input");
        const pinErrorEl = document.getElementById("pin-error");
        const trackpadEl = document.getElementById("trackpad");
        const kbDockEl = document.getElementById("kb-dock");
        const kbInputEl = document.getElementById("kb-input");
        const btnKb = document.getElementById("btn-kb");
        const btnDrag = document.getElementById("btn-drag");

        // PWA install tip (only in non-standalone Safari)
        const isStandalone = window.navigator.standalone === true || window.matchMedia("(display-mode: standalone)").matches;
        if (!isStandalone && !localStorage.getItem(STORAGE.tipDismissed)) {
          pwaTipEl.classList.add("show");
        }
        document.getElementById("dismiss-tip").addEventListener("click", () => {
          pwaTipEl.classList.remove("show");
          localStorage.setItem(STORAGE.tipDismissed, "1");
        });

        let ws = null;
        let authenticated = false;
        let reconnectTimer = null;
        let pingTimer = null;
        let dragLocked = false;
        const activeMods = new Set();

        function setStatus(state, label) {
          dotEl.className = "dot " + state;
          if (label) serverNameEl.textContent = label;
        }

        function showPairView(show) {
          pairViewEl.classList.toggle("show", show);
          controlViewEl.style.display = show ? "none" : "flex";
        }

        function sendMsg(obj) {
          if (ws && ws.readyState === WebSocket.OPEN) {
            ws.send(JSON.stringify(obj));
          }
        }

        function connect() {
          clearTimeout(reconnectTimer);
          if (ws) {
            try { ws.close(); } catch {}
          }
          authenticated = false;
          setStatus("connecting", "Connecting…");

          const proto = location.protocol === "https:" ? "wss:" : "ws:";
          ws = new WebSocket(`${proto}//${location.host}/ws`);

          ws.onopen = () => {
            if (initialPin) {
              const pinToSend = initialPin;
              initialPin = null;
              sendMsg({ t: "pair", deviceId: getDeviceId(), deviceName: getDeviceName(), pin: pinToSend });
            } else {
              sendMsg({ t: "hello", deviceId: getDeviceId(), deviceName: getDeviceName(), token: authToken || undefined });
            }
          };

          ws.onmessage = (ev) => {
            let msg;
            try { msg = JSON.parse(ev.data); } catch { return; }

            switch (msg.t) {
              case "authRequired":
                authenticated = false;
                setStatus("connecting", msg.serverName || "AirDeck");
                pairSubEl.textContent = `Enter the 6-digit PIN shown on ${msg.serverName || "your Mac"}.`;
                pinErrorEl.textContent = "";
                showPairView(true);
                setTimeout(() => pinInputEl.focus(), 100);
                break;

              case "authError":
                authenticated = false;
                pinErrorEl.textContent = msg.reason || "Invalid PIN";
                pinInputEl.value = "";
                showPairView(true);
                break;

              case "authOk":
                authenticated = true;
                if (msg.token) {
                  authToken = msg.token;
                  localStorage.setItem(tokenKey, authToken);
                }
                setStatus("connected", msg.serverName || "Mac");
                accBannerEl.classList.toggle("show", msg.accessibilityGranted === false);
                showPairView(false);
                startPing();
                break;

              case "status":
                if (msg.serverName) serverNameEl.textContent = msg.serverName;
                accBannerEl.classList.toggle("show", msg.accessibilityGranted === false);
                break;

              case "pong":
                break;
            }
          };

          ws.onclose = () => {
            authenticated = false;
            stopPing();
            setDragLocked(false);
            setStatus("error", "Reconnecting…");
            reconnectTimer = setTimeout(connect, 1500);
          };

          ws.onerror = () => {
            try { ws.close(); } catch {}
          };
        }

        function startPing() {
          stopPing();
          pingTimer = setInterval(() => {
            if (authenticated) sendMsg({ t: "ping", ts: Date.now() / 1000 });
          }, 10000);
        }

        function stopPing() {
          clearInterval(pingTimer);
        }

        // Pairing PIN submit
        function submitPin() {
          const pin = pinInputEl.value.replace(/\D/g, "");
          if (pin.length !== 6) {
            pinErrorEl.textContent = "Enter all 6 digits.";
            return;
          }
          pinErrorEl.textContent = "";
          sendMsg({ t: "pair", deviceId: getDeviceId(), deviceName: getDeviceName(), pin });
        }

        document.getElementById("btn-pair").addEventListener("click", submitPin);
        pinInputEl.addEventListener("input", () => {
          pinInputEl.value = pinInputEl.value.replace(/\D/g, "").slice(0, 6);
          if (pinInputEl.value.length === 6) submitPin();
        });

        // Drag lock toggle
        function setDragLocked(locked) {
          if (dragLocked === locked) return;
          dragLocked = locked;
          btnDrag.classList.toggle("active", locked);
          trackpadEl.classList.toggle("dragging", locked);
          if (authenticated) {
            sendMsg({ t: locked ? "md" : "mu", b: "left" });
          }
        }

        btnDrag.addEventListener("click", () => setDragLocked(!dragLocked));

        // Holdable Left & Right mouse buttons (supports thumb-hold + index-finger drag on trackpad!)
        function wireHoldableMouseButton(el, buttonName) {
          let held = false;
          const down = (e) => {
            e.preventDefault();
            if (held) return;
            held = true;
            el.classList.add("pressed");
            if (buttonName === "left" && dragLocked) setDragLocked(false);
            sendMsg({ t: "md", b: buttonName });
          };
          const up = (e) => {
            if (e) e.preventDefault();
            if (!held) return;
            held = false;
            el.classList.remove("pressed");
            sendMsg({ t: "mu", b: buttonName });
          };
          el.addEventListener("touchstart", down, { passive: false });
          el.addEventListener("touchend", up, { passive: false });
          el.addEventListener("touchcancel", up, { passive: false });
          el.addEventListener("mousedown", down);
          window.addEventListener("mouseup", () => { if (held) up(); });
        }

        wireHoldableMouseButton(document.getElementById("btn-left"), "left");
        wireHoldableMouseButton(document.getElementById("btn-right"), "right");

        // MacBook-Grade Multi-Touch Trackpad Engine
        // Per-touch identity tracking using e.targetTouches (allows simultaneous thumb hold on Left button!)
        const touchMap = new Map(); // identifier -> { x, y }
        let state = "idle"; // idle | oneFingerPending | pointing | tapDragPending | tapDragging | twoFingerPending | scrolling | pinching | threeFingerPending | gestureConsumed
        let gestureStartTime = 0;
        let lastEventTime = 0;
        let accumX = 0, accumY = 0, travelDist = 0;
        let oneFingerStartX = 0, oneFingerStartY = 0;
        let lastSingleTapTime = 0, lastSingleTapX = 0, lastSingleTapY = 0;
        let initialPinchSpan = 0, lastPinchTriggerSpan = 0;

        // Smooth scroll inertia
        let scrollVelX = 0, scrollVelY = 0;
        let momentumRaf = null, lastMomentumTime = 0, momentumStarted = false;

        function cancelMomentum() {
          if (momentumRaf !== null) {
            cancelAnimationFrame(momentumRaf);
            momentumRaf = null;
            if (momentumStarted) sendMsg({ t: "sc", dx: 0, dy: 0, p: "momentumEnded" });
          }
          momentumStarted = false;
          scrollVelX = 0;
          scrollVelY = 0;
        }

        function startMomentumIfNeeded() {
          const speed = Math.hypot(scrollVelX, scrollVelY);
          if (speed <= 140) {
            scrollVelX = 0;
            scrollVelY = 0;
            return;
          }
          const maxVel = 3600;
          if (speed > maxVel) {
            const ratio = maxVel / speed;
            scrollVelX *= ratio;
            scrollVelY *= ratio;
          }
          momentumStarted = false;
          lastMomentumTime = performance.now();
          const tick = (now) => {
            const dt = Math.max(0.004, Math.min((now - lastMomentumTime) / 1000, 0.033));
            lastMomentumTime = now;
            const friction = Math.pow(0.925, dt * 60);
            scrollVelX *= friction;
            scrollVelY *= friction;
            if (Math.hypot(scrollVelX, scrollVelY) < 18) {
              if (momentumStarted) sendMsg({ t: "sc", dx: 0, dy: 0, p: "momentumEnded" });
              momentumRaf = null;
              momentumStarted = false;
              scrollVelX = 0;
              scrollVelY = 0;
              return;
            }
            const phase = momentumStarted ? "momentumChanged" : "momentumBegan";
            momentumStarted = true;
            sendMsg({ t: "sc", dx: +(scrollVelX * dt).toFixed(2), dy: +(scrollVelY * dt).toFixed(2), p: phase });
            momentumRaf = requestAnimationFrame(tick);
          };
          momentumRaf = requestAnimationFrame(tick);
        }

        function pointerDelta(dx, dy, dtSec) {
          const dist = Math.hypot(dx, dy);
          if (dist <= 0) return { dx: 0, dy: 0 };
          const dt = Math.max(0.004, Math.min(dtSec, 0.05));
          const velocity = dist / dt;
          const excess = Math.max(0, velocity - 35);
          const capped = Math.min(excess, 1200);
          const curve = Math.min(3.6, 0.56 + 0.0032 * excess + 0.0000006 * capped * capped);
          const factor = curve * Math.max(0.2, settings.speed);
          return { dx: dx * factor, dy: dy * factor };
        }

        function scrollDelta(dx, dy) {
          let sx = dx, sy = dy;
          const ax = Math.abs(sx), ay = Math.abs(sy);
          if (ay > ax * 2.4 && ax < 3.0) sx = 0;
          else if (ax > ay * 2.4 && ay < 3.0) sy = 0;
          const dir = settings.naturalScroll ? 1 : -1;
          const scale = Math.max(0.2, settings.scrollSpeed) * 2.1 * dir;
          return { dx: sx * scale, dy: sy * scale };
        }

        function twoFingerSpan() {
          const pts = Array.from(touchMap.values());
          if (pts.length < 2) return 0;
          return Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y);
        }

        function handlePinch(currentSpan) {
          const delta = currentSpan - lastPinchTriggerSpan;
          const step = 28;
          if (delta > step) {
            lastPinchTriggerSpan = currentSpan;
            sendMsg({ t: "k", code: "=", m: ["cmd"] });
          } else if (delta < -step) {
            lastPinchTriggerSpan = currentSpan;
            sendMsg({ t: "k", code: "-", m: ["cmd"] });
          }
        }

        function emitPointer(dx, dy, dtSec) {
          const d = pointerDelta(dx, dy, dtSec);
          if (Math.abs(d.dx) > 0.01 || Math.abs(d.dy) > 0.01) {
            sendMsg({ t: "mm", dx: +d.dx.toFixed(2), dy: +d.dy.toFixed(2) });
          }
        }

        function emitScroll(dx, dy, dtSec) {
          const d = scrollDelta(dx, dy);
          if (Math.abs(d.dx) > 0.01 || Math.abs(d.dy) > 0.01) {
            scrollVelX = scrollVelX * 0.45 + (d.dx / dtSec) * 0.55;
            scrollVelY = scrollVelY * 0.45 + (d.dy / dtSec) * 0.55;
            sendMsg({ t: "sc", dx: +d.dx.toFixed(2), dy: +d.dy.toFixed(2), p: "changed" });
          }
        }

        function endTapDrag() {
          sendMsg({ t: "mu", b: "left" });
          if (!dragLocked) trackpadEl.classList.remove("dragging");
        }

        trackpadEl.addEventListener("touchstart", (e) => {
          e.preventDefault();
          const now = performance.now();
          cancelMomentum();

          const prevCount = touchMap.size;
          for (let i = 0; i < e.changedTouches.length; i++) {
            const t = e.changedTouches[i];
            touchMap.set(t.identifier, { x: t.clientX, y: t.clientY });
          }
          const count = touchMap.size;

          if (prevCount === 0 && count === 1) {
            const first = touchMap.values().next().value;
            gestureStartTime = now;
            lastEventTime = now;
            accumX = 0;
            accumY = 0;
            travelDist = 0;
            oneFingerStartX = first.x;
            oneFingerStartY = first.y;

            const sinceTap = now - lastSingleTapTime;
            const distFromTap = Math.hypot(first.x - lastSingleTapX, first.y - lastSingleTapY);
            if (settings.tapToClick && !dragLocked && sinceTap < 280 && distFromTap < 34) {
              state = "tapDragPending";
            } else {
              state = "oneFingerPending";
            }
            return;
          }

          if (count === 2) {
            if (state === "tapDragging") endTapDrag();
            state = "twoFingerPending";
            gestureStartTime = now;
            lastEventTime = now;
            accumX = 0;
            accumY = 0;
            travelDist = 0;
            scrollVelX = 0;
            scrollVelY = 0;
            initialPinchSpan = twoFingerSpan();
            lastPinchTriggerSpan = initialPinchSpan;
            return;
          }

          if (count >= 3) {
            if (state === "tapDragging") endTapDrag();
            else if (state === "scrolling") sendMsg({ t: "sc", dx: 0, dy: 0, p: "ended" });
            state = "threeFingerPending";
            gestureStartTime = now;
            lastEventTime = now;
            accumX = 0;
            accumY = 0;
            travelDist = 0;
          }
        }, { passive: false });

        trackpadEl.addEventListener("touchmove", (e) => {
          e.preventDefault();
          if (touchMap.size === 0) return;
          const now = performance.now();
          const dtSec = Math.max(0.004, Math.min((now - lastEventTime) / 1000, 0.05));
          lastEventTime = now;

          let sumDx = 0, sumDy = 0, movedCount = 0;
          for (let i = 0; i < e.targetTouches.length; i++) {
            const t = e.targetTouches[i];
            const prev = touchMap.get(t.identifier);
            if (prev) {
              sumDx += t.clientX - prev.x;
              sumDy += t.clientY - prev.y;
              movedCount++;
            }
            touchMap.set(t.identifier, { x: t.clientX, y: t.clientY });
          }

          if (movedCount === 0) return;
          const avgDx = sumDx / movedCount;
          const avgDy = sumDy / movedCount;
          const stepDist = Math.hypot(avgDx, avgDy);
          accumX += avgDx;
          accumY += avgDy;
          travelDist += stepDist;

          if (state === "oneFingerPending") {
            const netDisp = Math.hypot(accumX, accumY);
            if (netDisp > 4.5 || (travelDist > 6.0 && (now - gestureStartTime) > 35)) {
              state = "pointing";
              emitPointer(accumX, accumY, Math.max(dtSec, 0.016));
            }
          } else if (state === "pointing") {
            if (stepDist > 0.05) emitPointer(avgDx, avgDy, dtSec);
          } else if (state === "tapDragPending") {
            if (Math.hypot(accumX, accumY) > 5.0) {
              state = "tapDragging";
              sendMsg({ t: "md", b: "left" });
              trackpadEl.classList.add("dragging");
              emitPointer(accumX, accumY, Math.max(dtSec, 0.016));
            }
          } else if (state === "tapDragging") {
            if (stepDist > 0.05) emitPointer(avgDx, avgDy, dtSec);
          } else if (state === "twoFingerPending" && touchMap.size === 2) {
            const currentSpan = twoFingerSpan();
            const spanDelta = currentSpan - initialPinchSpan;
            const netPan = Math.hypot(accumX, accumY);
            if (Math.abs(spanDelta) > 22 && Math.abs(spanDelta) > netPan * 1.45) {
              state = "pinching";
              lastPinchTriggerSpan = initialPinchSpan;
              handlePinch(currentSpan);
              return;
            }
            if (netPan > 5.5) {
              state = "scrolling";
              sendMsg({ t: "sc", dx: 0, dy: 0, p: "began" });
              emitScroll(accumX, accumY, Math.max(dtSec, 0.016));
            }
          } else if (state === "scrolling" && touchMap.size >= 2) {
            if (stepDist > 0.05) emitScroll(avgDx, avgDy, dtSec);
          } else if (state === "pinching" && touchMap.size === 2) {
            handlePinch(twoFingerSpan());
          } else if (state === "threeFingerPending" && touchMap.size >= 3) {
            const ax = Math.abs(accumX), ay = Math.abs(accumY);
            if (Math.max(ax, ay) > 42) {
              if (ay > ax) {
                sendMsg({ t: "k", code: accumY < 0 ? "up" : "down", m: ["ctrl"] });
              } else {
                const goRight = settings.naturalScroll ? (accumX < 0) : (accumX > 0);
                sendMsg({ t: "k", code: goRight ? "right" : "left", m: ["ctrl"] });
              }
              state = "gestureConsumed";
            }
          }
        }, { passive: false });

        function endTouch(e, cancelled) {
          e.preventDefault();
          const now = performance.now();

          for (let i = 0; i < e.changedTouches.length; i++) {
            touchMap.delete(e.changedTouches[i].identifier);
          }

          const remaining = touchMap.size;

          if (cancelled) {
            if (state === "tapDragging") endTapDrag();
            else if (state === "scrolling") sendMsg({ t: "sc", dx: 0, dy: 0, p: "ended" });
            state = remaining === 0 ? "idle" : "gestureConsumed";
            return;
          }

          if (remaining > 0) {
            if (state === "scrolling") {
              sendMsg({ t: "sc", dx: 0, dy: 0, p: "ended" });
              startMomentumIfNeeded();
              state = "gestureConsumed";
            } else if (state === "pinching") {
              state = "gestureConsumed";
            } else if (state === "tapDragging") {
              endTapDrag();
              state = "gestureConsumed";
            }
            return;
          }

          const elapsed = now - gestureStartTime;
          const netDisp = Math.hypot(accumX, accumY);

          if (state === "oneFingerPending" || state === "tapDragPending") {
            if (settings.tapToClick && elapsed < 250 && netDisp < 9.0) {
              sendMsg({ t: "mc", b: "left" });
              lastSingleTapTime = now;
              lastSingleTapX = oneFingerStartX;
              lastSingleTapY = oneFingerStartY;
            }
          } else if (state === "tapDragging") {
            endTapDrag();
            lastSingleTapTime = 0;
          } else if (state === "twoFingerPending") {
            if (elapsed < 280 && netDisp < 14.0) {
              sendMsg({ t: "mc", b: "right" });
            }
          } else if (state === "scrolling") {
            sendMsg({ t: "sc", dx: 0, dy: 0, p: "ended" });
            startMomentumIfNeeded();
          } else if (state === "threeFingerPending") {
            if (elapsed < 280 && netDisp < 16.0) {
              sendMsg({ t: "mc", b: "middle" });
            }
          }

          state = "idle";
        }

        trackpadEl.addEventListener("touchend", (e) => endTouch(e, false), { passive: false });
        trackpadEl.addEventListener("touchcancel", (e) => endTouch(e, true), { passive: false });

        // Keyboard Dock
        function resetKbInput() {
          kbInputEl.value = SENTINEL;
        }

        function setKeyboardOpen(open) {
          kbDockEl.classList.toggle("open", open);
          btnKb.classList.toggle("active", open);
          if (open) {
            resetKbInput();
            kbInputEl.focus();
          } else {
            kbInputEl.blur();
            clearModifiers();
          }
        }

        btnKb.addEventListener("click", () => setKeyboardOpen(!kbDockEl.classList.contains("open")));
        document.getElementById("btn-kb-done").addEventListener("click", () => setKeyboardOpen(false));

        function clearModifiers() {
          activeMods.clear();
          document.querySelectorAll(".mod-key").forEach((b) => b.classList.remove("active"));
        }

        document.querySelectorAll(".mod-key").forEach((btn) => {
          btn.addEventListener("click", () => {
            const mod = btn.dataset.mod;
            if (activeMods.has(mod)) {
              activeMods.delete(mod);
              btn.classList.remove("active");
            } else {
              activeMods.add(mod);
              btn.classList.add("active");
            }
            kbInputEl.focus();
          });
        });

        document.querySelectorAll(".spec-key").forEach((btn) => {
          btn.addEventListener("click", () => {
            sendMsg({ t: "k", code: btn.dataset.key, m: Array.from(activeMods) });
            clearModifiers();
            kbInputEl.focus();
          });
        });

        kbInputEl.addEventListener("input", () => {
          const val = kbInputEl.value;
          if (val === "") {
            sendMsg({ t: "k", code: "backspace", m: Array.from(activeMods) });
            clearModifiers();
            resetKbInput();
            return;
          }
          const text = val.replaceAll(SENTINEL, "");
          if (text.length > 0) {
            if (activeMods.size > 0 && text.length === 1) {
              sendMsg({ t: "k", code: text.toLowerCase(), m: Array.from(activeMods) });
              clearModifiers();
            } else {
              sendMsg({ t: "tx", s: text });
            }
          }
          resetKbInput();
        });

        kbInputEl.addEventListener("keydown", (e) => {
          if (e.key === "Enter") {
            e.preventDefault();
            sendMsg({ t: "k", code: "return", m: Array.from(activeMods) });
            clearModifiers();
          } else if (e.key === "Backspace" && kbInputEl.value === SENTINEL) {
            e.preventDefault();
            sendMsg({ t: "k", code: "backspace", m: Array.from(activeMods) });
            clearModifiers();
          }
        });

        // Sheets
        const sheetShortcuts = document.getElementById("sheet-shortcuts");
        const sheetSettings = document.getElementById("sheet-settings");

        document.getElementById("btn-shortcuts").addEventListener("click", () => sheetShortcuts.classList.add("open"));
        document.getElementById("btn-settings").addEventListener("click", () => {
          document.getElementById("opt-speed").value = settings.speed;
          document.getElementById("opt-scroll").value = settings.scrollSpeed;
          document.getElementById("opt-natural").checked = settings.naturalScroll;
          document.getElementById("opt-tap").checked = settings.tapToClick;
          sheetSettings.classList.add("open");
        });

        document.querySelectorAll(".close-sheet").forEach((b) => {
          b.addEventListener("click", () => {
            sheetShortcuts.classList.remove("open");
            sheetSettings.classList.remove("open");
          });
        });

        [sheetShortcuts, sheetSettings].forEach((backdrop) => {
          backdrop.addEventListener("click", (e) => {
            if (e.target === backdrop) backdrop.classList.remove("open");
          });
        });

        document.querySelectorAll(".shortcut-btn").forEach((btn) => {
          btn.addEventListener("click", () => {
            const mods = btn.dataset.mods ? btn.dataset.mods.split(",") : [];
            sendMsg({ t: "k", code: btn.dataset.key, m: mods });
          });
        });

        document.getElementById("opt-speed").addEventListener("input", (e) => {
          settings.speed = parseFloat(e.target.value);
          saveSettings();
        });
        document.getElementById("opt-scroll").addEventListener("input", (e) => {
          settings.scrollSpeed = parseFloat(e.target.value);
          saveSettings();
        });
        document.getElementById("opt-natural").addEventListener("change", (e) => {
          settings.naturalScroll = e.target.checked;
          saveSettings();
        });
        document.getElementById("opt-tap").addEventListener("change", (e) => {
          settings.tapToClick = e.target.checked;
          saveSettings();
        });
        document.getElementById("btn-forget").addEventListener("click", () => {
          localStorage.removeItem(tokenKey);
          authToken = null;
          sheetSettings.classList.remove("open");
          connect();
        });

        // Reconnect cleanly when waking from background
        document.addEventListener("visibilitychange", () => {
          if (document.visibilityState === "visible" && (!ws || ws.readyState !== WebSocket.OPEN)) {
            connect();
          }
        });

        // Adapt height when iOS software keyboard opens
        if (window.visualViewport) {
          const appEl = document.getElementById("app");
          window.visualViewport.addEventListener("resize", () => {
            appEl.style.height = `${window.visualViewport.height}px`;
          });
        }

        connect();
      })();
      </script>
    </body>
    </html>
    """#
}
