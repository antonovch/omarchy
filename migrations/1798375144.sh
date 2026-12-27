echo "Install the root-owned wired-sharing command the sudoers rule names"

omarchy-refresh-setup-network
omarchy-refresh-config omarchy/hooks/post-update.d/refresh-setup-network
