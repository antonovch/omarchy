# Firefox is the default browser here (see omarchy-provision-user), so set it up
# unconditionally rather than leaving it to Setup > Browser. omarchy-install-browser
# is idempotent: it applies policies to both the system install and the firefoxpwa
# runtime, registers the theme host, and enables Wayland.
omarchy-install-browser firefox

# Thunderbird backs the mailto handler that omarchy-provision-user registers.
omarchy-pkg-add thunderbird || echo "Warning: thunderbird unavailable; the mailto handler will not resolve."

# Firefox has no --app, so the shipped web apps only get their own windows once
# each site is registered with firefoxpwa. Idempotent, so reruns are cheap.
omarchy-webapp-sync
