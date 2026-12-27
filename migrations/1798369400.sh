echo "Color Firefox and its web apps from the Omarchy theme instead of store themes"

omarchy-install-browser firefox
omarchy-webapp-prefs --quiet

# Renders firefox.json into the current theme, which was built before there was one.
omarchy-theme-refresh

# What the old theme switcher kept outside the checkout.
rm -f ~/.local/bin/firefox_theme_host.py ~/.config/firefox-theme-switcher/state.json
rmdir ~/.config/firefox-theme-switcher 2>/dev/null || true

# Never read there: firefoxpwa points the runtime at a config file of its own.
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/firefoxpwa/runtime/firefox.cfg"
