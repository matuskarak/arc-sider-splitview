const SIDER_ID = 'difoiogjjojoaoomphldepapgpbgkhkb';
const SIDER_PANEL_URL = `chrome-extension://${SIDER_ID}/sidepanel.html`;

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

    // Trigger the Split View app via content script iframe
    // App handles everything: Split View + opening Sider via Arc AppleScript
    if (currentTab?.id) {
      chrome.tabs.sendMessage(currentTab.id, { action: 'launch-splitview' });
    }

  } catch (err) {
    console.error('[sider-launcher] Error:', err.message);
  }
}
