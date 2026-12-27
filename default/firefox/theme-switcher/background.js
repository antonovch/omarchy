// Applies whatever theme the native host sends: once at startup, then on every
// Omarchy theme switch. All colors come from the theme's palette, through
// default/themed/firefox.json.tpl, so there is nothing to pick or map here.

const FIRST_RETRY = 5000;
const LAST_RETRY = 300000;
let retry = FIRST_RETRY;

async function applyTheme(theme) {
  retry = FIRST_RETRY;
  if (!theme.colors) return;

  await browser.theme.update(theme);
  await browser.storage.local.set({ theme });
}

function connect() {
  const port = browser.runtime.connectNative("com.local.theme_switcher");

  port.onMessage.addListener(applyTheme);
  // Back off, so a missing host does not mean a process started every few seconds.
  port.onDisconnect.addListener(() => {
    setTimeout(connect, retry);
    retry = Math.min(retry * 2, LAST_RETRY);
  });
}

// Firefox forgets an extension's theme when it quits. Repaint the last one right
// away rather than show the default until the host has started.
browser.storage.local
  .get("theme")
  .then(({ theme }) => theme && browser.theme.update(theme))
  .finally(connect);
