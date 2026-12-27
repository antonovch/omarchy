# Omarchy theme for Firefox

Colors Firefox, and every Firefox web app, from the current Omarchy theme. It works for any theme with a `colors.toml`; nothing comes from the add-on store.

- `default/themed/firefox.json.tpl` turns a theme's palette into the object [`theme.update()`](https://developer.mozilla.org/en-US/docs/Mozilla/Add-ons/WebExtensions/API/theme/update) takes. To change which color goes where, edit this, or copy it to `~/.config/omarchy/themed/` to change it for yourself only. No new extension is needed.
- `firefox_theme_host.py` is the native messaging host. Firefox starts one per running profile. It sends the rendered theme when it starts, then again on every `omarchy theme set`.
- `background.js` and `manifest.json` are the extension. It applies what the host sends.
- `remote-theme-switcher@local.xpi` is the extension as signed by Mozilla, which is the only form release Firefox installs.

`omarchy-install-browser firefox` registers the host and points the `ExtensionSettings` policy at the signed file. Firefox installs it at startup, and updates it when the version is higher than the installed one.

## Changing the extension

Only a change to `background.js` or `manifest.json` needs this. The host runs from this directory.

1. Raise `version` in `manifest.json`.
2. Package it: `zip -j /tmp/omarchy-theme.zip background.js manifest.json`
3. Upload it at [addons.mozilla.org](https://addons.mozilla.org/developers/) as a new version of the existing add-on, for self-distribution ("On your own").
4. Save the signed file over `remote-theme-switcher@local.xpi` and commit it.
5. Restart Firefox.

To try it before signing, open `about:debugging`, choose This Firefox, then Load Temporary Add-on, and pick `manifest.json`.

## When the colors don't change

- `jq . ~/.local/state/omarchy/current/theme/firefox.json` shows what was rendered.
- `pgrep -af firefox_theme_host` shows one host per running Firefox profile.
- Host errors land in the Browser Console (Ctrl+Shift+J).
