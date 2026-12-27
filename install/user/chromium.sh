# Chrome is not in this fork's default packages. The native-host installers
# create ~/.config/google-chrome even when the browser is absent, so skip them
# until one is actually installed. A fresh install marks every migration as
# already applied, and /etc/skel gives an installed Chrome its flags.
if omarchy-pkg-missing google-chrome && omarchy-pkg-missing chromium; then
  return 0
fi

omarchy-install-chromium-copy-url
omarchy-install-chromium-ytdlp

# Its first profile starts on the system title bar, for Omarchy's titlebar when
# it floats. A lock left in the profile directory by the image build reads as a
# running browser, so the next login gets the retry.
omarchy-install-chromium-system-title-bar >/dev/null ||
  omarchy-provision-next-boot add omarchy-install-chromium-system-title-bar
