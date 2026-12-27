echo "Remove the preinstalled packages this fork doesn't use"

# Once per machine, so anything installed again later stays. Browser profiles and
# documents are left alone.
omarchy-remove-browser chrome
omarchy-remove-browser chromium

if omarchy-pkg-present superwhisper-bin; then
  omarchy-remove-dictation-superwhisper
fi

omarchy-pkg-drop \
  libreoffice-fresh \
  omarchy-local-ai \
  pi-coding-agent \
  playwright-cli \
  fcitx5-chewing \
  fcitx5-chinese-addons \
  fcitx5-hangul \
  fcitx5-mozc \
  fcitx5-table-extra
