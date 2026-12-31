echo "Drop the unused zsh plugins, and load env-bootstrap from the dev link"

zshrc="$HOME/.zshrc"
[[ -f $zshrc ]] || exit 0

python3 - "$zshrc" <<'PY'
import pathlib, sys, time
path = pathlib.Path(sys.argv[1])
text = path.read_text()
original = text

plugins_new = "plugins=(z git docker)"
# The packaged template, the same line after zsh-autosuggestions is lifted out
# of plugins (that leaves the double space), and the line from before that lift.
for plugins_old in (
    "plugins=(z git kubectl docker helm golang brew aws brew)",
    "plugins=(z  git kubectl docker helm golang brew aws brew)",
    "plugins=(z zsh-autosuggestions git kubectl docker helm golang brew aws brew)",
):
    if plugins_old in text:
        text = text.replace(plugins_old, plugins_new, 1)
        break

bootstrap_old = """[[ -r /usr/share/omarchy/default/bash/env-bootstrap ]] && source /usr/share/omarchy/default/bash/env-bootstrap
source "$OMARCHY_PATH/default/zsh/rc"
"""
bootstrap_new = """# env-bootstrap reads /etc/omarchy.conf, so a dev link's checkout wins over the
# packaged tree.
[[ -f /etc/omarchy.conf ]] && source /etc/omarchy.conf
: "${OMARCHY_PATH:=/usr/share/omarchy}"
[[ -r $OMARCHY_PATH/default/bash/env-bootstrap ]] && source "$OMARCHY_PATH/default/bash/env-bootstrap"
source "$OMARCHY_PATH/default/zsh/rc"
"""
if bootstrap_old in text:
    text = text.replace(bootstrap_old, bootstrap_new, 1)
elif "default/bash/env-bootstrap" not in text:
    # Older copies source the zsh rc directly, before OMARCHY_PATH is known.
    bare = 'source "$OMARCHY_PATH/default/zsh/rc"\n'
    if bare in text:
        text = text.replace(bare, bootstrap_new, 1)

if text == original:
    raise SystemExit(0)

backup = path.with_name(path.name + ".bak." + str(int(time.time())))
backup.write_bytes(path.read_bytes())
path.write_text(text)
PY
