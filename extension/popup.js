// Popup script for recording Sider keyboard shortcut

const display = document.getElementById('shortcutDisplay');
const recordBtn = document.getElementById('recordBtn');
const clearBtn = document.getElementById('clearBtn');
const statusEl = document.getElementById('status');

let recording = false;

// Format shortcut object into readable string
function formatShortcut(sc) {
  if (!sc) return null;
  const parts = [];
  if (sc.ctrlKey) parts.push('Ctrl');
  if (sc.metaKey) parts.push('Cmd');
  if (sc.altKey) parts.push('Alt');
  if (sc.shiftKey) parts.push('Shift');
  if (sc.key && !['Control', 'Meta', 'Alt', 'Shift'].includes(sc.key)) {
    // Display-friendly key name
    let keyName = sc.key;
    if (keyName === ' ') keyName = 'Space';
    if (keyName.length === 1) keyName = keyName.toUpperCase();
    parts.push(keyName);
  }
  return parts.join(' + ');
}

// Load saved shortcut
function loadShortcut() {
  chrome.storage.sync.get('siderShortcut', (result) => {
    if (result.siderShortcut) {
      const text = formatShortcut(result.siderShortcut);
      display.innerHTML = `<span>${text}</span>`;
    } else {
      display.innerHTML = '<span class="not-set">Click to record shortcut...</span>';
    }
  });
}

// Start recording
function startRecording() {
  recording = true;
  display.classList.add('recording');
  display.innerHTML = '<span class="hint">Press your Sider shortcut now...</span>';
  recordBtn.textContent = 'Cancel';
  statusEl.className = 'status';
}

// Stop recording
function stopRecording() {
  recording = false;
  display.classList.remove('recording');
  recordBtn.textContent = 'Record';
  loadShortcut();
}

// Save shortcut
function saveShortcut(e) {
  // Ignore if only modifier keys pressed
  if (['Control', 'Meta', 'Alt', 'Shift'].includes(e.key)) return;

  // Require at least one modifier
  if (!e.ctrlKey && !e.metaKey && !e.altKey) return;

  const shortcut = {
    key: e.key,
    code: e.code,
    ctrlKey: e.ctrlKey,
    metaKey: e.metaKey,
    altKey: e.altKey,
    shiftKey: e.shiftKey
  };

  chrome.storage.sync.set({ siderShortcut: shortcut }, () => {
    stopRecording();

    const text = formatShortcut(shortcut);
    display.innerHTML = `<span>${text}</span>`;

    statusEl.className = 'status success';
    statusEl.textContent = `Shortcut saved: ${text}`;
    setTimeout(() => { statusEl.className = 'status'; }, 3000);
  });
}

// Event listeners
recordBtn.addEventListener('click', () => {
  if (recording) {
    stopRecording();
  } else {
    startRecording();
  }
});

display.addEventListener('click', () => {
  if (!recording) startRecording();
});

clearBtn.addEventListener('click', () => {
  chrome.storage.sync.remove('siderShortcut', () => {
    stopRecording();
    display.innerHTML = '<span class="not-set">Click to record shortcut...</span>';
    statusEl.className = 'status info';
    statusEl.textContent = 'Shortcut cleared';
    setTimeout(() => { statusEl.className = 'status'; }, 3000);
  });
});

// Capture keydown when recording
document.addEventListener('keydown', (e) => {
  if (!recording) return;
  e.preventDefault();
  e.stopPropagation();
  saveShortcut(e);
}, true);

// Load on open
loadShortcut();
