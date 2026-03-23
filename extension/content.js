(function() {
  if (location.protocol === 'chrome-extension:' || location.protocol === 'chrome:' ||
      location.href.startsWith('arc://')) return;

  // Note: Split View is now triggered via Native Messaging in background.js
  // No more URL scheme iframe = no more permission dialog!

  // ─── Shared state ───
  let lastTrigger = 0;

  console.log('[sider-launcher] Content script loaded on:', location.href);

  // ─── Keyboard shortcut detector ───
  // Watches for the user-configured Sider shortcut (stored in chrome.storage).
  // When pressed, triggers Split View alongside Sider's own sidebar.
  let savedShortcut = null;

  // Load shortcut from storage
  chrome.storage.sync.get('siderShortcut', (result) => {
    if (result.siderShortcut) {
      savedShortcut = result.siderShortcut;
      console.log('[sider-launcher] Shortcut loaded:', formatShortcut(savedShortcut));
    } else {
      console.log('[sider-launcher] No shortcut configured (open extension popup to set one)');
    }
  });

  // Listen for storage changes (user updates shortcut in popup)
  chrome.storage.onChanged.addListener((changes) => {
    if (changes.siderShortcut) {
      savedShortcut = changes.siderShortcut.newValue || null;
      console.log('[sider-launcher] Shortcut updated:',
        savedShortcut ? formatShortcut(savedShortcut) : 'cleared');
    }
  });

  function formatShortcut(sc) {
    const parts = [];
    if (sc.ctrlKey) parts.push('Ctrl');
    if (sc.metaKey) parts.push('Cmd');
    if (sc.altKey) parts.push('Alt');
    if (sc.shiftKey) parts.push('Shift');
    if (sc.key && !['Control', 'Meta', 'Alt', 'Shift'].includes(sc.key)) {
      parts.push(sc.key.length === 1 ? sc.key.toUpperCase() : sc.key);
    }
    return parts.join('+');
  }

  function shortcutMatches(e, sc) {
    return e.code === sc.code &&
           e.ctrlKey === sc.ctrlKey &&
           e.metaKey === sc.metaKey &&
           e.altKey === sc.altKey &&
           e.shiftKey === sc.shiftKey;
  }

  // Safe message sender — handles invalidated extension context
  function safeSendMessage(msg) {
    try {
      chrome.runtime.sendMessage(msg, (response) => {
        if (chrome.runtime.lastError) {
          console.warn('[sider-launcher] Message failed:', chrome.runtime.lastError.message);
        }
      });
      return true;
    } catch (err) {
      console.warn('[sider-launcher] Extension context lost:', err.message);
      return false;
    }
  }

  // Listen for the configured shortcut
  document.addEventListener('keydown', (e) => {
    if (!savedShortcut) return;

    // Only check non-modifier keys
    if (['Control', 'Meta', 'Alt', 'Shift'].includes(e.key)) return;

    if (shortcutMatches(e, savedShortcut)) {
      const now = Date.now();
      if (now - lastTrigger < 2000) {
        console.log('[sider-launcher] Shortcut pressed but debounced');
        return;
      }
      lastTrigger = now;
      console.log('[sider-launcher] Sider shortcut detected — triggering Split View');
      // Don't preventDefault — let Sider also handle the shortcut
      safeSendMessage({ action: 'open-sider' });
    }
  }, true);

  // ─── State tracking for Sider interaction guard ───
  // When Sider shows a popup/menu/player (Quick Action, TTS, etc.),
  // we mark it "active" and block all clicks until user clicks elsewhere.
  let siderActive = false;
  let siderActiveTimer = null;

  function setSiderActive() {
    siderActive = true;
    clearTimeout(siderActiveTimer);
    // Auto-reset after 30s of no interaction
    siderActiveTimer = setTimeout(() => { siderActive = false; }, 30000);
  }

  // Intercept clicks — only trigger Split View for FAB clicks
  document.addEventListener('click', (e) => {
    // Click outside Sider — reset active state
    if (e.target.tagName !== 'CHATGPT-SIDEBAR') {
      if (siderActive) {
        siderActive = false;
        clearTimeout(siderActiveTimer);
        console.log('[sider-launcher] Click outside Sider - reset active state');
      }
      return;
    }

    // Click on <chatgpt-sidebar> (shadow DOM retargets all internal clicks here)
    const now = Date.now();
    const hasSelection = window.getSelection().toString().trim().length > 0;

    // If Sider is active (popup/player/menu open), block and extend timer
    if (siderActive) {
      setSiderActive(); // extend timer
      console.log('[sider-launcher] Sider active (popup/player open) - ignoring click');
      return; // don't stopPropagation — let Sider handle its own UI
    }

    // Text selected on page → user is using a Sider feature (Quick Action, TTS, etc.)
    // Activate the guard to block subsequent clicks (TTS player controls, etc.)
    if (hasSelection) {
      setSiderActive();
      console.log('[sider-launcher] Text selected - Sider feature detected, ignoring');
      return;
    }

    // Debounce to prevent multiple triggers
    if (now - lastTrigger < 2000) {
      console.log('[sider-launcher] Debounced - ignoring click');
      e.stopPropagation();
      e.stopImmediatePropagation();
      e.preventDefault();
      return;
    }

    // All filters passed — this is a FAB click
    lastTrigger = now;
    console.log('[sider-launcher] Sider FAB clicked - triggering Split View');
    e.stopPropagation();
    e.stopImmediatePropagation();
    e.preventDefault();
    safeSendMessage({ action: 'open-sider' });
  }, true);
})();
