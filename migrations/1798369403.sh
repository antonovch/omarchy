echo "Lock keepmenu after 15 minutes, now that a PIN from the vault can unlock it"

config="$HOME/.config/keepmenu/config.ini"

# Only the value this fork shipped, a year; one you chose yourself stays.
if [[ -f $config ]]; then
  sed -i --follow-symlinks 's/^pw_cache_period_min = 525600$/pw_cache_period_min = 15/' "$config"
fi
