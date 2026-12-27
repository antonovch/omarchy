-- Captive portal sign-in: a small floating window, like macOS's, that
-- omarchy-network-captive-portal closes once the internet is reachable.
-- The class is the MOZ_APP_REMOTINGNAME the portal launches Firefox with.
local captive_portal = "^omarchy-captive-portal$"
o.window(captive_portal, { float = true, center = true, size = { 900, 760 } })
