#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

home="$tmpdir/home"
mkdir -p "$home/.local/share/applications"
stubs="$tmpdir/stubs"
list="$tmpdir/profile-list"
mkdir -p "$stubs"
: >"$list"

# firefoxpwa's site id is assigned at install, so the test supplies one instead
# of registering example.com in the real profile.
cat >"$stubs/firefoxpwa" <<'FIREFOXPWA'
#!/bin/bash
case "$1 $2" in
"profile list") cat "$FFPWA_LIST" ;;
"site install")
  name=""
  prev=""
  for arg in "$@"; do
    [[ $prev == "--name" ]] && name=$arg
    prev=$arg
  done
  printf -- '- %s: https://example.com/ (01EXAMPLEAPP0000000000000A)\n' "$name" >>"$FFPWA_LIST"
  printf 'ID: 01EXAMPLEPROFILE000000000A\n' >>"$FFPWA_LIST"
  ;;
esac
FIREFOXPWA
cat >"$stubs/omarchy-webapp-manifest" <<'MANIFEST'
#!/bin/bash
printf '%s\n' "https://example.com/manifest.json"
MANIFEST
cat >"$stubs/omarchy-cmd-default-browser" <<'BROWSER'
#!/bin/bash
printf '%s\n' "firefox.desktop"
BROWSER
chmod +x "$stubs/firefoxpwa" "$stubs/omarchy-webapp-manifest" "$stubs/omarchy-cmd-default-browser"

install_webapp() {
  HOME="$home" FFPWA_LIST="$list" OMARCHY_PATH="$ROOT" PATH="$stubs:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-webapp-install" "$@"
}

desktop_for() {
  printf '%s' "$home/.local/share/applications/$1.desktop"
}

if install_webapp "Example" "https://example.com" "webapp" >"$tmpdir/out" 2>"$tmpdir/err"; then
  :
else
  fail "webapp install accepts an https URL" "$(cat "$tmpdir/err")"
fi

desktop=$(desktop_for Example)
[[ -f $desktop ]] || fail "webapp install writes a desktop file"
grep -Fxq 'Name=Example' "$desktop" || fail "webapp install writes the app name"
grep -Fxq 'Exec=omarchy-launch-webapp "https://example.com" "Example"' "$desktop" ||
  fail "webapp install launches the https URL" "$(cat "$desktop")"
pass "webapp install writes an https desktop entry"

grep -Fxq 'StartupWMClass=FFPWA-01EXAMPLEAPP0000000000000A' "$desktop" ||
  fail "webapp install names the firefoxpwa window" "$(cat "$desktop")"
pass "webapp install names the firefoxpwa window, so titlebars can show the app's name"

classes="$tmpdir/classes"
cat >"$classes" <<'LIST'
- WhatsApp: https://web.whatsapp.com/ (01WHATSAPP000000000000000A)
- Google Maps: https://maps.google.com/ (01GOOGLEMAPS0000000000000A)
- Discord: https://discord.com/channels/@me (01DISCORDAPP0000000000000A)
LIST
window_class() {
  FFPWA_LIST="$classes" OMARCHY_PATH="$ROOT" PATH="$stubs:$ROOT/bin:$PATH" \
    "$ROOT/bin/omarchy-webapp-window-class" "$@"
}
for case in \
  "https://web.whatsapp.com/|FFPWA-01WHATSAPP000000000000000A" \
  "https://maps.google.com|FFPWA-01GOOGLEMAPS0000000000000A" \
  "https://discord.com/channels/@me|FFPWA-01DISCORDAPP0000000000000A"; do
  [[ $(window_class "${case%%|*}") == "${case#*|}" ]] ||
    fail "the window class of ${case%%|*} is ${case#*|}" "$(window_class "${case%%|*}")"
done
[[ -z $(window_class "https://example.com:8443/a/b?x=1#y") ]] ||
  fail "an unregistered Firefox app has no window class" "$(window_class "https://example.com:8443/a/b?x=1#y")"
pass "web app window classes follow the firefoxpwa site id"

chrome_bin="$tmpdir/chrome-bin"
mkdir -p "$chrome_bin"
cat >"$chrome_bin/omarchy-cmd-default-browser" <<'BROWSER'
#!/bin/bash
printf '%s\n' "chromium.desktop"
BROWSER
cat >"$chrome_bin/firefoxpwa" <<'FIREFOXPWA'
#!/bin/bash
exit 0
FIREFOXPWA
chmod +x "$chrome_bin/omarchy-cmd-default-browser" "$chrome_bin/firefoxpwa"
[[ $(PATH="$chrome_bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-webapp-window-class" "https://Example.com:8443/a/b?x=1#y") == "chrome-example.com__a_b-Default" ]] ||
  fail "Chromium window classes still follow the host and path" \
    "$(PATH="$chrome_bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-webapp-window-class" "https://Example.com:8443/a/b?x=1#y")"
pass "Chromium window classes still follow the host and path"

if install_webapp "Plain" "example.org/app" "webapp" >"$tmpdir/out" 2>"$tmpdir/err"; then
  :
else
  fail "webapp install prefixes a schemeless URL with https" "$(cat "$tmpdir/err")"
fi
grep -Fxq 'Exec=omarchy-launch-webapp "https://example.org/app" "Plain"' "$(desktop_for Plain)" ||
  fail "webapp install stores the prefixed https URL" "$(cat "$(desktop_for Plain)")"
pass "webapp install prefixes a schemeless URL with https"

if install_webapp "Local" "https://localhost:47990" "webapp" "omarchy-launch-webapp https://localhost:47990 --ignore-certificate-errors" >"$tmpdir/out" 2>"$tmpdir/err"; then
  :
else
  fail "webapp install keeps a custom https exec" "$(cat "$tmpdir/err")"
fi
grep -Fxq 'Exec=omarchy-launch-webapp https://localhost:47990 --ignore-certificate-errors' "$(desktop_for Local)" ||
  fail "webapp install writes the custom exec" "$(cat "$(desktop_for Local)")"
! grep -q '^StartupWMClass=chrome-' "$(desktop_for Local)" ||
  fail "a custom exec does not keep a Chromium window class" "$(cat "$(desktop_for Local)")"
pass "webapp install keeps a custom https exec"

# Refresh copies the shipped launcher, which has no site id, over the user file.
# The class is written back from firefoxpwa, including over a chrome-* class an
# older launcher still has.
cp "$ROOT/applications/WhatsApp.desktop" "$(desktop_for WhatsApp)"
printf '\nStartupWMClass=chrome-web.whatsapp.com__-Default\n' >>"$(desktop_for WhatsApp)"
FFPWA_LIST="$classes" HOME="$home" OMARCHY_PATH="$ROOT" PATH="$stubs:$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-webapp-classes"
grep -Fxq 'StartupWMClass=FFPWA-01WHATSAPP000000000000000A' "$(desktop_for WhatsApp)" ||
  fail "webapp classes replace a Chromium class with the firefoxpwa site id" "$(cat "$(desktop_for WhatsApp)")"
! grep -q 'chrome-' "$(desktop_for WhatsApp)" ||
  fail "webapp classes leave no Chromium class behind" "$(cat "$(desktop_for WhatsApp)")"
pass "webapp classes name an existing launcher after its firefoxpwa site"

for url in "javascript:alert(1)" "file:///etc/passwd" "data:text/html,hi" "ftp://example.com" "ext://x"; do
  if install_webapp "Bad" "$url" "webapp" >"$tmpdir/out" 2>"$tmpdir/err"; then
    fail "webapp install refuses '$url'"
  fi
  grep -Fq 'must be http or https' "$tmpdir/err" ||
    fail "webapp install names the scheme refusal for '$url'" "$(cat "$tmpdir/err")"
  [[ ! -e $(desktop_for Bad) ]] || fail "webapp install does not write a desktop file for '$url'"
done
pass "webapp install refuses non-http(s) URLs"

# Raw whitespace is not valid URL data, and before Exec argument quoting it
# split browser flags or additional URLs into separate arguments.
for url in \
  " javascript:alert(1)" \
  " file:///etc/passwd" \
  "https://example.com data:text/html,hi" \
  "https://example.com/ --user-agent=INJECTION_PROOF_MARKER_12345"; do
  if install_webapp "Sneak" "$url" "webapp" >"$tmpdir/out" 2>"$tmpdir/err"; then
    fail "webapp install refuses whitespace in '$url'" "$(cat "$(desktop_for Sneak)")"
  fi
  grep -Fq 'must not contain whitespace' "$tmpdir/err" ||
    fail "webapp install names the whitespace refusal for '$url'" "$(cat "$tmpdir/err")"
  [[ ! -e $(desktop_for Sneak) ]] || fail "webapp install writes no desktop file for '$url'"
done
pass "webapp install refuses a URL carrying whitespace"

# Schemes are case-insensitive, and HTTPS://example.com installed before the
# scheme test existed.
if install_webapp "Upper" "HTTPS://example.com" "webapp" >"$tmpdir/out" 2>"$tmpdir/err"; then
  :
else
  fail "webapp install accepts an uppercase scheme" "$(cat "$tmpdir/err")"
fi
grep -Fxq 'Exec=omarchy-launch-webapp "HTTPS://example.com" "Upper"' "$(desktop_for Upper)" ||
  fail "webapp install keeps the uppercase scheme" "$(cat "$(desktop_for Upper)")"
pass "webapp install accepts an uppercase http scheme"

# The interactive prompt fetches the site's icon, so a refused URL must be
# refused before anything dereferences it.
stubs="$tmpdir/stubs"
mkdir -p "$stubs"

cat >"$stubs/gum" <<'GUM'
#!/bin/bash
count=$(cat "$GUM_COUNT" 2>/dev/null || echo 0)
count=$((count + 1))
printf '%s\n' "$count" >"$GUM_COUNT"
sed -n "${count}p" "$GUM_ANSWERS"
GUM

cat >"$stubs/curl" <<'CURL'
#!/bin/bash
printf '%s\n' "$*" >>"$CURL_LOG"
exit 1
CURL

chmod +x "$stubs/gum" "$stubs/curl"

printf 'Evil\nfile:///etc/passwd\n' >"$tmpdir/answers"
: >"$tmpdir/gum-count"
: >"$tmpdir/curl-log"

if GUM_ANSWERS="$tmpdir/answers" GUM_COUNT="$tmpdir/gum-count" CURL_LOG="$tmpdir/curl-log" \
  PATH="$stubs:$PATH" HOME="$home" "$ROOT/bin/omarchy-webapp-install" \
  >"$tmpdir/out" 2>"$tmpdir/err"; then
  fail "interactive webapp install refuses a file: URL" "$(cat "$tmpdir/out")"
fi
grep -Fq 'must be http or https' "$tmpdir/err" ||
  fail "interactive webapp install names the scheme refusal" "$(cat "$tmpdir/err")"
[[ ! -s $tmpdir/curl-log ]] ||
  fail "interactive webapp install refuses before fetching the URL" "$(cat "$tmpdir/curl-log")"
[[ ! -e $(desktop_for Evil) ]] || fail "interactive webapp install writes no desktop file"
pass "interactive webapp install refuses a bad URL before fetching it"

check_help() {
  local cmd=$1 flag=$2
  shift 2
  OMARCHY_PATH="$ROOT" PATH="$ROOT/bin:$PATH" HOME="$home" "$ROOT/bin/omarchy-$cmd" "$flag" "$@" </dev/null >"$tmpdir/out" 2>&1 ||
    fail "omarchy-$cmd $flag exits 0" "$(cat "$tmpdir/out")"
  grep -Fxq 'Usage:' "$tmpdir/out" && grep -Fxq "  omarchy-$cmd" "$tmpdir/out" ||
    fail "omarchy-$cmd $flag prints its own usage" "$(cat "$tmpdir/out")"
}

for flag in -h --help; do
  for cmd in webapp-install webapp-remove webapp-remove-all tui-install tui-remove tui-remove-all; do
    check_help "$cmd" "$flag"
  done
  check_help webapp-install "$flag" https://example.com webapp
  check_help tui-install "$flag" bash tile webapp
  [[ ! -e $(desktop_for "$flag") ]] || fail "$flag does not create a launcher"
done
pass "webapp and tui install/remove commands print usage for -h and --help"
