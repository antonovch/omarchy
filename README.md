# Omarchy

Omarchy is a beautiful, fun & agentic Linux distribution by DHH.

Read more at [omarchy.org](https://omarchy.org).

## The Omarchy Manual

The manual lives in [`manual/`](manual/), which is its authoritative source.

- [Welcome to Omarchy!](manual/01-welcome-to-omarchy.md)

**The Basics**

- [Getting Started](manual/02-getting-started.md)
- [Coming From Mac or Windows](manual/03-coming-from-mac-or-windows.md)
- [Navigation](manual/04-navigation.md)
- [The top bar](manual/05-the-top-bar.md)
- [Themes](manual/06-themes.md)
- [Hotkeys](manual/07-hotkeys.md)
- [Unified Clipboard & History](manual/08-unified-clipboard-history.md)
- [Reminders](manual/09-reminders.md)
- [Notices](manual/10-notices.md)
- [Text Extraction & Dictation](manual/11-text-extraction-dictation.md)
- [Screenshots & Recording](manual/12-screenshots-recording.md)
- [Toggles, idle & screensaver](manual/13-toggles-idle-screensaver.md)
- [Omarchy CLI](manual/14-omarchy-cli.md)

**The Applications**

- [Terminal](manual/15-terminal.md)
- [Neovim](manual/16-neovim.md)
- [AI](manual/17-ai.md)
- [Development Tools](manual/18-development-tools.md)
- [Shell Tools](manual/19-shell-tools.md)
- [Shell Functions](manual/20-shell-functions.md)
- [TUIs](manual/21-tuis.md)
- [GUIs](manual/22-guis.md)
- [Browsers](manual/23-browsers.md)
- [Commercial apps/services](manual/24-commercial-apps-services.md)
- [Web Apps](manual/25-web-apps.md)
- [Gaming](manual/26-gaming.md)
- [Filling out PDFs](manual/27-filling-out-pdfs.md)
- [Windows VM](manual/28-windows-vm.md)
- [Other Packages](manual/29-other-packages.md)

**Configuration**

- [Updates](manual/30-updates.md)
- [Dotfiles](manual/31-dotfiles.md)
- [Shell plugins](manual/32-shell-plugins.md)
- [Monitors](manual/33-monitors.md)
- [Keyboard, Mouse, Trackpad](manual/34-keyboard-mouse-trackpad.md)
- [Networking](manual/35-networking.md)
- [System sleep](manual/36-system-sleep.md)
- [Hardware authentication](manual/37-hardware-authentication.md)
- [Fonts](manual/38-fonts.md)
- [Backgrounds](manual/39-backgrounds.md)
- [Prompt](manual/40-prompt.md)
- [Branding](manual/41-branding.md)
- [Common tweaks](manual/42-common-tweaks.md)
- [Making your own theme](manual/43-making-your-own-theme.md)

**The Rest**

- [Mac support](manual/44-mac-support.md)
- [Troubleshooting](manual/45-troubleshooting.md)
- [FAQ](manual/46-faq.md)
- [System snapshots](manual/47-system-snapshots.md)
- [Security](manual/48-security.md)
- [Omarchy on...](manual/49-omarchy-on.md)
- [Dual Boot Install](manual/50-dual-boot-install.md)
- [Unattended Installs](manual/51-unattended-installs.md)

## Running this fork

Personal overlay on stock Omarchy. Packages come from upstream; `omarchy-dev-link` points `$OMARCHY_PATH` at this checkout instead of `/usr/share/omarchy`.

Branch: `quattro-v4.5.0` (the only one; upstream releases are merged into it).

### Fresh install

1. Install stock Omarchy from the ISO and reboot.
2. Clone and link, then reboot:

   ```bash
   git clone -b quattro-v4.5.0 git@github.com:antonovch/omarchy ~/Projects/omarchy
   omarchy-dev-link ~/Projects/omarchy
   ```

3. Re-run the install leaves from the checkout (`sudo` drops `OMARCHY_PATH`, so pass it):

   ```bash
   sudo OMARCHY_PATH="$HOME/Projects/omarchy" omarchy-apply-hardware --install-user "$USER"
   omarchy-provision-user --force
   ```

4. Copy the fork's configs into `~/.config` (`hypr/workspaces.lua` is required by `hypr/hyprland.lua`):

   ```bash
   for f in hypr/bindings.lua hypr/hyprland.lua hypr/input.lua hypr/looknfeel.lua \
            hypr/workspaces.lua keepmenu/config.ini btop/btop.conf \
            udiskie/config.yml Code/User/keybindings.json \
            omarchy/extensions/omarchy-menu.jsonc \
            omarchy/hooks/post-update.d/refresh-setup-network; do
     omarchy-refresh-config "$f"
   done
   ```

   List what differs: `git diff --name-only v4.6.0 -- config/` (last merged tag).

5. Branding (screensaver and About only; the boot splash and greetd login screen are not brandable in 4.6):

   ```bash
   omarchy-branding-screensaver reset
   omarchy-branding-about reset
   ```

6. Per machine: restore `~/.config/hypr/monitors.lua`; set `database_1` in `~/.config/keepmenu/config.ini`.

Pre-4.0 machine: run upstream's `bin/omarchy-upgrade-to-quattro` instead of step 1 (back up `~/.config/hypr/monitors.lua`; it replaces `hypr/*.lua`), then continue from step 2.

### Firefox

Firefox and its web apps take their colors from the current theme's `colors.toml`, so any theme works. [`default/firefox/theme-switcher/`](default/firefox/theme-switcher/README.md) covers how, and how to get a changed extension signed.

### Removed packages

`migrations/1798369401.sh` removes the stock packages this fork has no use for: Chrome, Chromium, LibreOffice, Superwhisper, `omarchy-local-ai`, `pi-coding-agent`, `playwright-cli`, and the Chinese, Japanese and Korean input engines. They are also absent from `install/omarchy-base.packages`, so a new install and `omarchy reinstall pkgs` leave them out. The migration runs once per machine, so anything installed again stays. Chrome and Chromium are under Install > Browser, LibreOffice is under Install, Superwhisper is under Setup > Defaults > Dictation, `omarchy setup input` brings an input engine back, and Install > Package has the rest.

### Wired sharing

Setup > Network > Wired runs `omarchy-setup-network`. Its sudoers rule names `/usr/bin/omarchy-setup-network` and nothing in the checkout: that directory is writable by the user, so a passwordless rule must not run a script from it. `omarchy-refresh-setup-network` copies the script and the sudoers drop-in into place, owned by root. A migration does that once, and `config/omarchy/hooks/post-update.d/refresh-setup-network` does it again after each update.

Shared mode forwards the cable out the interface `ip route get 1.1.1.1` names. Split-tunnel Tailscale still leaves via the real uplink. A full tunnel or exit node would make that lookup `tailscale0` and put the cable onto the tailnet, so tunnel, Docker and libvirt interfaces are skipped and the forward rule stays closed.

### KeePass PIN

`Super + Shift + /` opens keepmenu, which locks 15 minutes after its last use (`pw_cache_period_min` in `~/.config/keepmenu/config.ini`). To unlock it again with a PIN instead of the master password, add an entry titled `keepmenu PIN` to the vault, with the PIN as its password. Six digits or more.

The first unlock after a login always takes the master password, and so does the one after three wrong PINs. A PIN changed in the vault counts from the unlock after the next one. `omarchy launch keepmenu --lock` locks it now. How it is kept, and what it does not protect against, is at the top of `bin/omarchy-pinentry`.

### Boot splash scale

4.6's boot splash draws the drive-unlock prompt at scale 2 on a Retina panel, with no setting for it. `omarchy.splash.scale=N` pins it (`default/splash/session`; the startup cover follows). The initramfs copies `session` from `/usr/share/omarchy/default/splash/`, which the dev link cannot shadow and every `omarchy-settings` upgrade overwrites, so a post-update hook puts the checkout's copy back while the pin is set.

```bash
omarchy-refresh-config omarchy/hooks/post-update.d/restore-splash-scale
sudo omarchy-boot-cmdline set splash-scale omarchy.splash.scale=1
bash ~/.config/omarchy/hooks/post-update.d/restore-splash-scale   # installs session, rebuilds the boot images
```

To go back to upstream's behaviour: `sudo omarchy-boot-cmdline unset splash-scale`, `sudo pacman -S omarchy-settings` (puts the package's `session` back) and `sudo omarchy-update-boot-splash`.

### Workspaces

Global workspace numbering instead of 4.5's per-monitor blocks (`config/hypr/workspaces.lua`). Set `global_workspaces = false` there for upstream behaviour.

### Updating

`omarchy update` pulls this checkout (`git pull --ff-only`) first, then keyring, packages, migrations, hooks, AUR. Push from one machine; the other picks it up on its next update.

Never reset, rebase or force-push the branch: the `--ff-only` pull fails and aborts the whole update.

### Merging an upstream release

Final `vX.Y.Z` tags only, never `-rcN` or release branches. Merge promptly: under the dev link, migrations, `bin/` and `shell/` come from this checkout, so a lagging branch runs old code against new packages. Check that the stable repo carries the release's packages first.

Upstream tags sit on separate release branches, so merge with the last merged tag as base:

```bash
git fetch upstream --tags
git worktree add -b merge-vX.Y.Z ../omarchy-merge HEAD && cd ../omarchy-merge
git merge --no-commit --no-ff -s ours vX.Y.Z
git read-tree -u --reset "$(git merge-tree --write-tree --merge-base=vPREV HEAD vX.Y.Z | head -1)"
# resolve conflict markers, git add -A, git commit
```

Conflicts: the fork wins in `config/hypr/*.lua`; elsewhere take upstream's and re-apply the fork's change; drop fork changes that no longer apply and say why in the merge commit.

Verify, then fast-forward the live checkout from the worktree:

```bash
git diff --stat vX.Y.Z HEAD   # only fork changes
./test/cli && ./test/shell    # recheck failures on a clean vX.Y.Z worktree
```

## License

Omarchy is released under the [MIT License](https://opensource.org/licenses/MIT).
