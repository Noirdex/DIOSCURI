/* ============================================================
   DIOSCURI brand override — runtime text/logo swap.
   Loaded via <script src="brand.js" defer> in index.html & login.html.

   Philosophy: never edit the framework files. This script overrides
   text nodes, document.title, favicon and the sidebar logo at
   runtime, and re-applies on every SPA re-render via a
   MutationObserver. Everything upstream keeps working; only the
   user-visible brand strings change.

   Edit BRAND_CONFIG below to retune. To replace the logo, swap
   BRAND_CONFIG.logoSvg with your own <svg> string (or an <img src>).
   ============================================================ */

(function () {
  "use strict";

  const BRAND_CONFIG = {
    // Visible app name.
    name: "DIOSCURI",

    // document.title templates — {0} replaced with the contextual suffix
    // (e.g. "Chat", "— Login", or a session title). Falls back gracefully.
    titleTemplate: "DIOSCURI {0}",
    titleLogin: "DIOSCURI — Login",

    // Browser tab favicon — inline SVG data URI. Red DC monogram on
    // transparent bg. Replace this string to use your own icon.
    faviconSvg:
      "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'%3E%3Crect width='32' height='32' rx='7' fill='%230a0a0a'/%3E%3Ctext x='16' y='21' font-family='system-ui,sans-serif' font-size='13' font-weight='700' text-anchor='middle' fill='%23ff3b30'%3EDC%3C/text%3E%3C/svg%3E",

    // PWA / mobile-chrome theme color (must match brand.css --bg).
    themeColor: "#0a0a0a",

    // Sidebar / welcome inline SVG used as the wordmark's glyph when
    // we replace the upstream "boat" SVG. Inline so it inherits
    // `currentColor` like the original. Swap freely.
    logoSvg:
      '<svg viewBox="0 0 32 32" aria-hidden="true" focusable="false">' +
      '<path d="M9 4L9 22L3 22Z" fill="currentColor"/>' +
      '<path d="M23 4L23 22L29 22Z" fill="currentColor" opacity="0.6"/>' +
      '<path d="M16 6L16 22L9 22L23 22Z" fill="currentColor" opacity="0.35"/>' +
      '<path d="M2 25Q8 21 16 25Q24 29 30 25" stroke="currentColor" stroke-width="2.5" fill="none" stroke-linecap="round"/>' +
      '</svg>',

    // Chat message input placeholder.
    messagePlaceholder: "Message DIOSCURI...",

    // Accessibility / settings "Brand name" label.
    settingsLabel: "DIOSCURI",
  };

  // --- Internal helpers -------------------------------------------------

  function setMeta(name, content) {
    let el = document.querySelector('meta[name="' + name + '"]');
    if (!el) {
      el = document.createElement("meta");
      el.setAttribute("name", name);
      document.head.appendChild(el);
    }
    if (el.getAttribute("content") !== content) el.setAttribute("content", content);
  }

  function setFavicon(href) {
    let link = document.querySelector('link[rel="icon"]');
    if (!link) {
      link = document.createElement("link");
      link.setAttribute("rel", "icon");
      document.head.appendChild(link);
    }
    link.setAttribute("type", "image/svg+xml");
    if (link.getAttribute("href") !== href) link.setAttribute("href", href);
  }

  function setTitle() {
    const orig = document.title || "";
    // If the title still contains "Odysseus", rewrite it deterministically.
    if (/Odysseus/i.test(orig)) {
      const suffix = orig.replace(/^Odysseus\s*[\—\-:]\s*/i, "").replace(/^Odysseus\s*/i, "").trim();
      document.title = suffix ? BRAND_CONFIG.titleTemplate.replace("{0}", suffix) : BRAND_CONFIG.name;
    } else if (!orig) {
      document.title = BRAND_CONFIG.name;
    }
  }

  // Replace any direct text children equal to "Odysseus" inside `el`.
  function renameTextEl(el, newText) {
    if (!el) return;
    // Walk its descendant text nodes for a bare "Odysseus" hit, but never
    // recurse into <script>/<style>/<textarea>/<input> where text is data.
    const walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT, {
      acceptNode(node) {
        const p = node.parentElement;
        if (!p) return NodeFilter.FILTER_REJECT;
        const tag = p.tagName;
        if (tag === "SCRIPT" || tag === "STYLE" || tag === "TEXTAREA" || tag === "INPUT")
          return NodeFilter.FILTER_REJECT;
        if (/^\s*Odysseus\s*$/i.test(node.nodeValue)) return NodeFilter.FILTER_ACCEPT;
        return NodeFilter.FILTER_SKIP;
      },
    });
    let n;
    while ((n = walker.nextNode())) {
      n.nodeValue = n.nodeValue.replace(/Odysseus/i, newText);
    }
  }

  function swapLogoSvg(container) {
    if (!container) return;
    // Find the first <svg> marked as the upstream boat logo and swap it.
    const svgs = container.querySelectorAll("svg.welcome-boat, svg.logo-boat, svg[viewBox][class*='logo']");
    svgs.forEach((svg) => {
      const wrap = document.createElement("span");
      wrap.style.display = "inline-flex";
      wrap.style.alignItems = "center";
      wrap.dataset.dioscuriLogo = "1";
      wrap.innerHTML = BRAND_CONFIG.logoSvg;
      svg.replaceWith(wrap);
      const inner = wrap.firstChild;
      if (inner) {
        // Re-use upstream CSS classes so sizing/opacity match the original.
        inner.classList.add(...Array.from(svg.classList));
      }
    });
  }

  function applyBranding(root) {
    const scope = root || document;

    // document.title + meta + favicon every pass (cheap idempotent set).
    setTitle();
    setFavicon(BRAND_CONFIG.faviconSvg);
    setMeta("theme-color", BRAND_CONFIG.themeColor);
    setMeta("apple-mobile-web-app-title", BRAND_CONFIG.name);
    // application-name — used by Chrome PWA install prompt.
    setMeta("application-name", BRAND_CONFIG.name);

    // Sidebar brand title.
    scope.querySelectorAll(".sidebar-brand-title").forEach((el) => {
      renameTextEl(el, BRAND_CONFIG.name);
    });

    // Welcome screen brand name container (SVG + wordmark handled below).
    scope.querySelectorAll(".welcome-name").forEach((el) => {
      renameTextEl(el, BRAND_CONFIG.name);
    });

    // Login page wordmark span (.logo-boat + <span>Odysseus</span>).
    scope.querySelectorAll(".login-logo, .logo-boat").forEach((el) => {
      renameTextEl(el.parentElement || el, BRAND_CONFIG.name);
    });

    // Chat message input placeholder.
    const msg = scope.querySelector("#message");
    if (msg && msg.placeholder && /Odysseus/i.test(msg.placeholder)) {
      msg.placeholder = BRAND_CONFIG.messagePlaceholder;
    }

    // Settings accessibility "Brand name" label.
    scope.querySelectorAll(".vis-label").forEach((el) => {
      renameTextEl(el, BRAND_CONFIG.settingsLabel);
    });

    // SVG logo swaps (boat -> DC monogram). Idempotent because we tag
    // the wrapper with data-dioscuri-logo and skip already-swapped ones.
    if (!scope.querySelector("[data-dioscuri-logo]") ) {
      swapLogoSvg(scope === document ? document.body : scope);
    }
  }

  // --- Bootstrap --------------------------------------------------------

  function start() {
    applyBranding(document);
    // Observe DOM mutations so SPA re-renders don't drop our overrides.
    const target = document.body || document.documentElement;
    if (!target || !window.MutationObserver) return;
    let scheduled = false;
    const mo = new MutationObserver(() => {
      if (scheduled) return;
      scheduled = true;
      requestAnimationFrame(() => {
        scheduled = false;
        applyBranding(document);
      });
    });
    mo.observe(target, { childList: true, subtree: true, characterData: true });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", start, { once: true });
  } else {
    start();
  }
})();