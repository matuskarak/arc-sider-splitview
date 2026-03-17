(function() {
  if (location.protocol === 'chrome-extension:' || location.protocol === 'chrome:' ||
      location.href.startsWith('arc://')) return;

  // Listen for split view trigger from background
  chrome.runtime.onMessage.addListener((msg) => {
    if (msg.action === 'launch-splitview') {
      console.log('[sider-launcher] Triggering split view via iframe...');
      const iframe = document.createElement('iframe');
      iframe.style.display = 'none';
      iframe.src = 'arcsplitview://trigger';
      document.body.appendChild(iframe);
      setTimeout(() => iframe.remove(), 2000);
    }
  });

  // Debounce to prevent multiple triggers
  let lastTrigger = 0;

  // Intercept clicks on Sider's custom element (Shadow DOM)
  document.addEventListener('click', (e) => {
    if (e.target.tagName === 'CHATGPT-SIDEBAR') {
      const now = Date.now();
      if (now - lastTrigger < 5000) {
        console.log('[sider-launcher] Debounced - ignoring click');
        e.stopPropagation();
        e.stopImmediatePropagation();
        e.preventDefault();
        return;
      }
      lastTrigger = now;
      console.log('[sider-launcher] Sider button clicked - triggering Split View');
      e.stopPropagation();
      e.stopImmediatePropagation();
      e.preventDefault();
      chrome.runtime.sendMessage({ action: 'open-sider' });
    }
  }, true);
})();
