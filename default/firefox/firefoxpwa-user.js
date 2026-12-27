// Omarchy preferences for firefoxpwa web app profiles. omarchy-webapp-prefs copies
// these into each profile's user.js, which Firefox reads at every start.

// A link that leaves the app (one someone sent you, a "Learn more" page) opens in
// the default browser instead of inside the web app's own window.
user_pref("firefoxpwa.openOutOfScopeInDefaultBrowser", true);

// Sign-in pages stay in the app. A web app's profile is separate from the
// browser's, so a login finished in the browser never reaches the app.
// Comma-separated host patterns; no spaces.
user_pref("firefoxpwa.allowedDomains", "accounts.google.com,accounts.youtube.com,workspace.google.com,calendar.google.com,login.microsoftonline.com,login.live.com,appleid.apple.com");

// Don't ask to save passwords, as in the browser (default/firefox/firefox.cfg).
user_pref("signon.storeSignons", false);

// HTTPS-Only, as in the browser. Web apps do not read firefox.cfg, and the
// browser keeps this as a default rather than a policy so the captive portal
// profile can turn it off.
user_pref("dom.security.https_only_mode", true);
user_pref("dom.security.https_only_mode_ever_enabled", true);
