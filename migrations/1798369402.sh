echo "Take zsh-autosuggestions from its package, and stop every shell starting an ssh-agent"

omarchy-pkg-add zsh-autosuggestions

zshrc="$HOME/.zshrc"
clone="$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions"
packaged=/usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh

[[ -f $zshrc ]] || exit 0
cp -L "$zshrc" "$zshrc.bak.$(date +%s)"

# Only the exact lines this fork used to ship; anything edited since is left alone.
sed -i --follow-symlinks \
  -e '/^eval "\$(ssh-agent -s)" > \/dev\/null$/d' \
  -e '/^ssh-add ~\/\.ssh\/id_rsa > \/dev\/null 2>&1$/d' \
  "$zshrc"

if ! grep -qF "$packaged" "$zshrc" && grep -qx 'source $ZSH/oh-my-zsh.sh' "$zshrc"; then
  sed -i --follow-symlinks \
    -e '/^plugins=(/s/ zsh-autosuggestions\b//' \
    -e "/^source \\\$ZSH\/oh-my-zsh.sh\$/a\\\\n[[ -r $packaged ]] \\&\\& source $packaged" \
    "$zshrc"
fi

# The clone goes once nothing loads it, if it holds no changes.
if ! grep -q '^plugins=(.*zsh-autosuggestions' "$zshrc" && [[ -d $clone/.git && -z $(git -C "$clone" status --porcelain) ]]; then
  rm -rf "$clone"
fi
