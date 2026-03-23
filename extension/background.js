const SIDER_ID = 'difoiogjjojoaoomphldepapgpbgkhkb';
const SIDER_PANEL_URL = `chrome-extension://${SIDER_ID}/sidepanel.html`;
const NATIVE_HOST = 'com.arcsider.splitview';

chrome.runtime.onMessage.addListener((msg, sender, sendResponse) => {
  if (msg.action === 'open-sider') {
    console.log('[sider-launcher] Received open-sider message');
    openSiderAndSplit(sender.tab);
    sendResponse({ ok: true });
  }
  return true;
});

async function openSiderAndSplit(currentTab) {
  try {
    // Toggle off if already open
    const existing = await chrome.tabs.query({ url: SIDER_PANEL_URL + '*' });
    if (existing.length > 0) {
      console.log('[sider-launcher] Sider already open, closing');
      await chrome.tabs.remove(existing[0].id);
      return;
    }

    // Trigger Split View + Sider navigation via Native Messaging
    console.log('[sider-launcher] Triggering native Split View...');

    // Use sendNativeMessage (one-shot) instead of connectNative (persistent port)
    // This avoids the "Native host has exited" error
    chrome.runtime.sendNativeMessage(NATIVE_HOST, { action: 'trigger-splitview' }, (response) => {
      // Consume runtime.lastError to prevent "Unchecked" warning
      if (chrome.runtime.lastError) {
        // Native host exiting is normal, not an error
        void chrome.runtime.lastError;
      }
      if (response) {
        console.log('[sider-launcher] Native host response:', JSON.stringify(response));
      }
      console.log('[sider-launcher] Native host finished');
    });

  } catch (err) {
    console.error('[sider-launcher] Error:', err.message);
  }
}
