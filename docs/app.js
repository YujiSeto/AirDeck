(() => {
  const REPO = "YujiSeto/AirDeck";
  const FALLBACK_VERSION = "v1.0.0";
  const BASE_DL = `https://github.com/${REPO}/releases/download/${FALLBACK_VERSION}`;

  const elVersionBadge = document.getElementById("version-badge");
  const elMacDmgBtns = document.querySelectorAll("[data-dl='dmg']");
  const elMacZipBtns = document.querySelectorAll("[data-dl='zip']");
  const elIosIpaBtns = document.querySelectorAll("[data-dl='ipa']");
  const elChecksumLinks = document.querySelectorAll("[data-dl='sums']");
  const elReleaseLinks = document.querySelectorAll("[data-dl='release']");

  function applyReleaseLinks(tag, assets) {
    if (elVersionBadge) {
      elVersionBadge.textContent = `${tag} · macOS 13+ & iOS 16+ · Open Source`;
    }
    const byName = {};
    for (const a of assets || []) {
      byName[a.name] = a.browser_download_url;
    }

    const dmg = byName["AirDeck-macOS.dmg"] || `${BASE_DL}/AirDeck-macOS.dmg`;
    const zip = byName["AirDeck-macOS.zip"] || `${BASE_DL}/AirDeck-macOS.zip`;
    const ipa = byName["AirDeck-iOS-unsigned.ipa"] || `${BASE_DL}/AirDeck-iOS-unsigned.ipa`;
    const sums = byName["SHA256SUMS.txt"] || `${BASE_DL}/SHA256SUMS.txt`;
    const rel = `https://github.com/${REPO}/releases/tag/${tag}`;

    elMacDmgBtns.forEach((el) => (el.href = dmg));
    elMacZipBtns.forEach((el) => (el.href = zip));
    elIosIpaBtns.forEach((el) => (el.href = ipa));
    elChecksumLinks.forEach((el) => (el.href = sums));
    elReleaseLinks.forEach((el) => (el.href = rel));
  }

  fetch(`https://api.github.com/repos/${REPO}/releases/latest`)
    .then((r) => (r.ok ? r.json() : null))
    .then((data) => {
      if (data && data.tag_name) {
        applyReleaseLinks(data.tag_name, data.assets);
      }
    })
    .catch(() => {});

  // iOS install option tabs
  const tabs = document.querySelectorAll(".ios-tab");
  const panels = document.querySelectorAll(".ios-panel");
  tabs.forEach((tab) => {
    tab.addEventListener("click", () => {
      const target = tab.dataset.tab;
      tabs.forEach((t) => t.classList.toggle("active", t === tab));
      panels.forEach((p) => p.classList.toggle("active", p.id === `panel-${target}`));
    });
  });

  // Copy buttons
  document.querySelectorAll("[data-copy]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const text = btn.dataset.copy;
      try {
        await navigator.clipboard.writeText(text);
        const orig = btn.textContent;
        btn.textContent = "Copied";
        setTimeout(() => (btn.textContent = orig), 1500);
      } catch {}
    });
  });

  // Interactive Hero Trackpad -> Live Mac Cursor Demo
  const pad = document.getElementById("demo-pad");
  const desktop = document.getElementById("demo-desktop");
  const cursor = document.getElementById("demo-cursor");
  const ripple = document.getElementById("demo-ripple");
  const noteText = document.getElementById("demo-note-text");
  const btnLeft = document.getElementById("demo-left");
  const btnRight = document.getElementById("demo-right");
  const btnType = document.getElementById("demo-type");

  if (pad && desktop && cursor) {
    let cx = 110;
    let cy = 120;
    let dragging = false;
    let lastX = 0;
    let lastY = 0;
    const phrases = [
      "Connected via local Wi-Fi (2ms)",
      "Hello from iPhone -> MacBook Pro",
      "Cmd+Space -> Spotlight ready",
      "Smooth 120Hz trackpad control"
    ];
    let phraseIdx = 0;

    function updateCursor() {
      const rect = desktop.getBoundingClientRect();
      cx = Math.max(8, Math.min(rect.width - 24, cx));
      cy = Math.max(8, Math.min(rect.height - 24, cy));
      cursor.style.transform = `translate(${cx}px, ${cy}px)`;
    }

    function showClick(label) {
      if (!ripple) return;
      ripple.style.left = `${cx - 4}px`;
      ripple.style.top = `${cy - 4}px`;
      ripple.classList.remove("pop");
      void ripple.offsetWidth;
      ripple.classList.add("pop");
      if (noteText && label) {
        noteText.textContent = label;
      }
    }

    updateCursor();

    pad.addEventListener("pointerdown", (e) => {
      dragging = true;
      lastX = e.clientX;
      lastY = e.clientY;
      pad.classList.add("active");
      pad.setPointerCapture(e.pointerId);
    });

    pad.addEventListener("pointermove", (e) => {
      if (!dragging) return;
      const dx = (e.clientX - lastX) * 1.65;
      const dy = (e.clientY - lastY) * 1.65;
      lastX = e.clientX;
      lastY = e.clientY;
      cx += dx;
      cy += dy;
      updateCursor();
    });

    function endDrag() {
      dragging = false;
      pad.classList.remove("active");
    }

    pad.addEventListener("pointerup", endDrag);
    pad.addEventListener("pointercancel", endDrag);

    pad.addEventListener("click", () => showClick("Left Click · dispatched to macOS"));
    if (btnLeft) btnLeft.addEventListener("click", () => showClick("Left Click · dispatched to macOS"));
    if (btnRight) btnRight.addEventListener("click", () => showClick("Right Click · secondary menu"));
    if (btnType) {
      btnType.addEventListener("click", () => {
        phraseIdx = (phraseIdx + 1) % phrases.length;
        if (noteText) noteText.textContent = phrases[phraseIdx];
      });
    }
  }
})();
