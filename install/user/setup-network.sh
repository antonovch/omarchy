# The sudoers rule names /usr/bin/omarchy-setup-network. The dev link does not
# shadow /usr/bin or /etc, so install the root-owned copy and the hook that
# refreshes it after an update.
omarchy-refresh-setup-network || echo "Warning: wired sharing was not installed to /usr/bin."
omarchy-refresh-config omarchy/hooks/post-update.d/refresh-setup-network
