echo "Keep HTTPS-Only as a preference, so the captive portal profile can turn it off"

# Policies and firefox.cfg are installed under /usr/lib/firefox. The dev link
# does not shadow that tree, so the running browser keeps the old policy until
# this reinstalls them. Web apps read firefoxpwa-user.js, not firefox.cfg.
omarchy-install-browser firefox
omarchy-webapp-prefs --quiet
