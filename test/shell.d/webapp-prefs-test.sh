#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

home="$tmpdir/home"
data="$home/.local/share"
profiles="$data/firefoxpwa/profiles"
stubs="$tmpdir/stubs"
list="$tmpdir/profile-list"
mkdir -p "$home" "$stubs"

default_id=00000000000000000000000000
whatsapp_id=01KJND66ZHJ5VFPZEGTKWFHMTZ
maps_id=01KRV5DD6Y8PT9SSFRXQ6JKNJX

write_list() {
  : >"$list"
  for id in "$@"; do
    printf '========== Profile ==========\nDescription: * Nothing *\nID: %s\n\n' "$id" >>"$list"
  done
}

# `site install` puts the new app in a fresh profile, as the real one does for a
# site installed without --profile after the shared profile is taken.
cat >"$stubs/firefoxpwa" <<'FIREFOXPWA'
#!/bin/bash
case "$1 $2" in
"profile list") cat "$FFPWA_LIST" ;;
"site install")
  [[ -n ${FFPWA_INSTALL_FAILS:-} ]] && exit 1
  printf 'ID: 01NEWPROFILE00000000000000\n' >>"$FFPWA_LIST"
  ;;
esac
FIREFOXPWA
chmod +x "$stubs/firefoxpwa"

run() {
  HOME="$home" XDG_DATA_HOME="$data" OMARCHY_PATH="$ROOT" FFPWA_LIST="$list" \
    PATH="$stubs:$ROOT/bin:$PATH" "$@"
}

user_js() {
  printf '%s' "$profiles/$1/user.js"
}

# The PWA shell splits allowedDomains on commas without trimming, so a space
# after a comma makes the pattern after it never match.
template="$ROOT/default/firefox/firefoxpwa-user.js"
grep -q '^user_pref("firefoxpwa.openOutOfScopeInDefaultBrowser", true);$' "$template" ||
  fail "template turns on opening out-of-scope links in the default browser"
grep -q '^user_pref("dom.security.https_only_mode", true);$' "$template" ||
  fail "template turns on HTTPS-Only, which web apps do not inherit from firefox.cfg"
domains=$(sed -n 's/^user_pref("firefoxpwa.allowedDomains", "\(.*\)");$/\1/p' "$template")
[[ -n $domains ]] || fail "template lists the sign-in domains that stay in the app"
[[ $domains != *[[:space:]]* ]] || fail "allowed domains are comma-separated with no spaces" "$domains"
pass "template carries the link preference and a clean allow-list"

write_list "$default_id" "$whatsapp_id" "$maps_id"
run omarchy-webapp-prefs --quiet >"$tmpdir/out"
[[ ! -s $tmpdir/out ]] || fail "--quiet prints nothing" "$(cat "$tmpdir/out")"

for id in "$default_id" "$whatsapp_id" "$maps_id"; do
  [[ -f $(user_js "$id") ]] || fail "user.js is written for profile $id, launched or not"
  grep -q 'firefoxpwa.openOutOfScopeInDefaultBrowser", true' "$(user_js "$id")" ||
    fail "profile $id opens out-of-scope links in the default browser" "$(cat "$(user_js "$id")")"
  grep -q 'firefoxpwa.allowedDomains' "$(user_js "$id")" ||
    fail "profile $id keeps sign-in domains in the app"
done
pass "every profile gets the preferences, including ones that never launched"

before=$(stat -c %Y.%y "$(user_js "$whatsapp_id")")
sleep 0.05
out=$(run omarchy-webapp-prefs)
[[ $out == "Web app preferences: 0 profiles updated, 3 already current" ]] ||
  fail "a second run reports nothing to do" "$out"
[[ $(stat -c %Y.%y "$(user_js "$whatsapp_id")") == "$before" ]] ||
  fail "a current profile is not rewritten"
pass "applying twice is a no-op"

# The user's own lines survive, sit below the block so they win, and a stale
# block is replaced rather than stacked.
{
  printf '// >>> Omarchy preferences (managed by omarchy-webapp-prefs; put your own below this block)\n'
  printf 'user_pref("firefoxpwa.openOutOfScopeInDefaultBrowser", false);\n'
  printf '// <<< Omarchy preferences\n\n'
  printf 'user_pref("firefoxpwa.openOutOfScopeInDefaultBrowser", false);\n'
  printf 'user_pref("browser.zoom.siteSpecific", false);\n'
} >"$(user_js "$whatsapp_id")"
run omarchy-webapp-prefs --quiet
file=$(user_js "$whatsapp_id")
(( $(grep -c '>>> Omarchy preferences' "$file") == 1 )) || fail "a stale block is replaced, not duplicated" "$(cat "$file")"
grep -q 'openOutOfScopeInDefaultBrowser", true' "$file" || fail "the stale block was refreshed" "$(cat "$file")"
grep -qx 'user_pref("browser.zoom.siteSpecific", false);' "$file" || fail "the user's own lines are kept" "$(cat "$file")"
block_end=$(grep -n '<<< Omarchy preferences' "$file" | cut -d: -f1)
mine=$(grep -n 'openOutOfScopeInDefaultBrowser", false' "$file" | cut -d: -f1)
(( mine > block_end )) || fail "the user's override sits below the block, so it wins" "$(cat "$file")"
pass "a stale block is refreshed and the user's lines stay below it"

# A begin marker that never closes is not ours to delete.
printf '// >>> Omarchy preferences (managed by omarchy-webapp-prefs; put your own below this block)\nuser_pref("keep.me", 1);\n' >"$(user_js "$maps_id")"
run omarchy-webapp-prefs --quiet
grep -qx 'user_pref("keep.me", 1);' "$(user_js "$maps_id")" || fail "an unterminated block does not swallow the lines after it" "$(cat "$(user_js "$maps_id")")"
run omarchy-webapp-prefs --quiet
grep -qx 'user_pref("keep.me", 1);' "$(user_js "$maps_id")" || fail "an unterminated block stays safe on the next run"
pass "an unterminated block keeps the user's text"

# Without firefoxpwa there are no profiles to touch.
empty_home="$tmpdir/empty"
mkdir -p "$empty_home" "$tmpdir/nopwa-bin"
for tool in bash awk sed cat mkdir mv; do
  ln -sf "$(command -v "$tool")" "$tmpdir/nopwa-bin/$tool"
done
for tool in omarchy-cmd-missing omarchy-cmd-present omarchy-webapp-prefs; do
  ln -sf "$ROOT/bin/$tool" "$tmpdir/nopwa-bin/$tool"
done
HOME="$empty_home" XDG_DATA_HOME="$empty_home/data" OMARCHY_PATH="$ROOT" PATH="$tmpdir/nopwa-bin" \
  omarchy-webapp-prefs >"$tmpdir/out" 2>&1 || fail "no firefoxpwa is not an error" "$(cat "$tmpdir/out")"
[[ ! -e $empty_home/data ]] || fail "no firefoxpwa leaves no profile directories behind"
pass "does nothing when firefoxpwa is not installed"

# A site registered later gets its preferences before it first launches.
write_list "$default_id"
rm -rf "$profiles"
cat >"$stubs/omarchy-webapp-manifest" <<'MANIFEST'
#!/bin/bash
echo "https://example.com/manifest.json"
MANIFEST
chmod +x "$stubs/omarchy-webapp-manifest"
run omarchy-webapp-register "Example" "https://example.com" >"$tmpdir/out"
grep -q 'Registered web app: Example' "$tmpdir/out" || fail "register still reports the new app" "$(cat "$tmpdir/out")"
[[ -f $(user_js 01NEWPROFILE00000000000000) ]] ||
  fail "registering an app writes preferences into its new profile" "$(ls -R "$profiles" 2>&1)"
[[ -f $(user_js "$default_id") ]] || fail "registering an app also covers the existing profiles"
pass "register applies the preferences to the new app's profile"

# Sync covers apps that were not installed by Omarchy at all. Registering fails
# here, so register's own call cannot be what writes the files.
export FFPWA_INSTALL_FAILS=1
write_list "$default_id" "$whatsapp_id"
rm -rf "$profiles"
cat >"$stubs/xdg-settings" <<'XDG'
#!/bin/bash
echo firefox.desktop
XDG
chmod +x "$stubs/xdg-settings"
run omarchy-webapp-sync --quiet >/dev/null
for id in "$default_id" "$whatsapp_id"; do
  [[ -f $(user_js "$id") ]] || fail "sync applies the preferences to profile $id"
done
unset FFPWA_INSTALL_FAILS
pass "sync applies the preferences to every profile"

# The migration brings existing installs along.
write_list "$default_id" "$whatsapp_id"
rm -rf "$profiles"
migration=$(grep -l 'omarchy-webapp-prefs' "$ROOT"/migrations/*.sh | head -1)
[[ -n $migration ]] || fail "a migration applies the web app preferences to existing installs"
(( $(stat -c %a "$migration") == 644 )) || fail "the migration is mode 0644"
run bash -euo pipefail "$migration" >/dev/null
for id in "$default_id" "$whatsapp_id"; do
  [[ -f $(user_js "$id") ]] || fail "the migration writes preferences into profile $id"
done
pass "the migration applies the preferences to existing profiles"
