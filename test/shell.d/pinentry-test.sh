#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

pinentry="$ROOT/bin/omarchy-pinentry"
tmpdir=$(mktemp -d)
mock_bin="$tmpdir/bin"
answers="$tmpdir/answers"
prompts="$tmpdir/prompts"
vault="$tmpdir/vault.kdbx"
mkdir -p "$mock_bin" "$tmpdir/run"

kept_key() { keyctl search @u user "omarchy-pinentry:$(realpath "$vault")" 2>/dev/null; }

cleanup() {
  if [[ -f $vault ]] && kept_key >/dev/null; then
    keyctl unlink "$(kept_key)" @u >/dev/null
  fi
  rm -rf "$tmpdir"
}
trap cleanup EXIT

# Stands in for the dialog: logs what it was asked to show, then answers down the
# socket with the next line of $answers. With no line left, it was dismissed.
cat >"$mock_bin/omarchy-shell" <<'PY'
#!/usr/bin/python3
import json, os, socket, sys

request = json.loads(sys.argv[3])
with open(os.environ["PROMPTS"], "a") as log:
  log.write(f"{request['kind']}|{request['message']}\n")
with open(os.environ["ANSWERS"]) as file:
  answer, _, rest = file.read().partition("\n")
with open(os.environ["ANSWERS"], "w") as file:
  file.write(rest)
with socket.socket(socket.AF_UNIX) as reply:
  reply.connect(request["socket"])
  if answer:
    reply.sendall(answer.encode() + b"\n")
PY
chmod +x "$mock_bin/omarchy-shell"
export ANSWERS="$answers" PROMPTS="$prompts" XDG_RUNTIME_DIR="$tmpdir/run" PATH="$mock_bin:$PATH"

# Each call is a keepmenu of its own: the prompt's parent is a new process.
prompt() {
  : >"$prompts"
  printf '%s\n' "$@" >"$answers"
  output=$(bash -c '"$1" <<<$'"'SETDESC Enter Password\nGETPIN'"'; :' _ "$pinentry" 2>/dev/null)
}

prompt "correct horse"
[[ $output == $'OK Pleased to meet you\nOK\nD correct horse\nOK' ]] ||
  fail "pinentry answers GETPIN with the typed password" "output: $output"
[[ $(<"$prompts") == "password|Enter Password" ]] ||
  fail "pinentry shows the caller's description" "$(<"$prompts")"
pass "pinentry asks for a password and hands it back"

OMARCHY_PINENTRY_LABEL="KeePass database: ~/Sync/passes.kdbx" prompt "hunter2"
[[ $(<"$prompts") == "password|KeePass database: ~/Sync/passes.kdbx" ]] ||
  fail "the label replaces a vague description" "$(<"$prompts")"
pass "the label replaces a vague description"

prompt ""
[[ $output == *"ERR 83886179"* && $output != *"D "* ]] ||
  fail "a dismissed dialog is reported as cancelled, never as a password" "output: $output"
printf '#!/bin/bash\nexit 1\n' >"$tmpdir/omarchy-shell"
chmod +x "$tmpdir/omarchy-shell"
PATH="$tmpdir:$PATH" prompt "hunter2"
[[ $output == *"ERR 83886179"* && $output != *"D "* ]] ||
  fail "a shell that is not running is reported as cancelled" "output: $output"
pass "a prompt nobody answers is reported as cancelled"

if ! command -v keyctl >/dev/null || ! /usr/bin/python3 -I -c 'import pykeepass, argon2, Cryptodome' 2>/dev/null; then
  skip "the PIN needs keepmenu's pykeepass and keyctl"
  exit 0
fi

export OMARCHY_PINENTRY_VAULT="$vault" OMARCHY_PINENTRY_LABEL="vault"

edit_vault() {
  /usr/bin/python3 -I - "$vault" "$@" <<'PY'
import os, sys
from pykeepass import PyKeePass, create_database

vault, action, password, *value = sys.argv[1:]
db = PyKeePass(vault, password=password) if os.path.exists(vault) else create_database(vault, password=password)
entry = db.find_entries(title="keepmenu PIN", first=True)
# The weakest key derivation there is, or opening the vault is most of this test.
db.kdbx.header.value.dynamic_header.kdf_parameters.data.dict["I"].value = 1
db.kdbx.header.value.dynamic_header.kdf_parameters.data.dict["M"].value = 65536
if action == "pin" and entry:
  entry.password = value[0]
elif action == "pin":
  db.add_entry(db.root_group, "keepmenu PIN", "", value[0])
elif action == "trash":
  db.trash_entry(entry)
elif action == "password":
  db.password = value[0]
db.save()
PY
}

# The password is kept by a process left running behind the prompt.
wait_kept() {
  for _ in {1..100}; do
    [[ $1 == yes ]] && kept_key >/dev/null && return
    [[ $1 == no ]] && ! kept_key >/dev/null && return
    sleep 0.1
  done
  fail "$2"
}
settled() { while pgrep -f -- "$pinentry --remember" >/dev/null; do sleep 0.1; done; }

edit_vault create "correct horse"
prompt "correct horse"
settled
! kept_key >/dev/null || fail "a vault without a PIN keeps nothing"
pass "a vault without a PIN keeps nothing"

edit_vault pin "correct horse" 482913
prompt "not the password"
settled
! kept_key >/dev/null || fail "a password that does not open the vault is not kept"
prompt "correct horse"
wait_kept yes "the master password is kept once it opens a vault with a PIN"
! keyctl pipe "$(kept_key)" | grep -aqE 'correct horse|482913' ||
  fail "neither the master password nor the PIN is kept readable"
prompt 482913
[[ $output == *$'\nD correct horse\n'* && $(<"$prompts") == "pin|vault" ]] ||
  fail "the PIN gives the master password back" "$(<"$prompts")"
settled
pass "the PIN gives the master password back"

# Tries carry over between prompts, so dismissing one doesn't start them again.
prompt 000000 111111
[[ $output == *"ERR 83886179"* && $(tail -n1 "$prompts") == "pin|Wrong PIN, 1 try left" ]] ||
  fail "a wrong PIN says how many tries are left" "$(<"$prompts")"
prompt 222222 "correct horse"
[[ $(<"$prompts") == $'pin|vault\npassword|Too many wrong PINs, use the master password' && $output == *$'\nD correct horse\n'* ]] ||
  fail "the third wrong PIN asks for the master password" "$(<"$prompts")"
wait_kept yes "the master password turns the PIN back on"
pass "three wrong PINs bring the master password back"

# keepmenu asks again for another database it opens or creates. The PIN would
# answer that with this vault's password.
settled
: >"$prompts"
printf '482913\nanother password\n' >"$answers"
output=$(bash -c '"$1" <<<GETPIN; while pgrep -f -- "$1 --remember" >/dev/null; do sleep 0.1; done; (bash -c "\"\$1\" <<<GETPIN; :" _ "$1"); :' _ "$pinentry")
[[ $(<"$prompts") == $'pin|vault\npassword|vault' && $output == *$'\nD another password\n'* ]] ||
  fail "a keepmenu that has the vault open is asked for a password, not the PIN" "$(<"$prompts")"
settled
kept_key >/dev/null || fail "another database's password leaves the kept one alone"
pass "the PIN only answers for its own vault"

# The vault changed on another machine: the kept password no longer opens it.
edit_vault password "correct horse" "new master"
prompt 482913
wait_kept no "a master password the vault no longer accepts is dropped"
prompt "new master"
wait_kept yes "the new master password is kept"
edit_vault trash "new master"
prompt 482913
wait_kept no "deleting the PIN from the vault drops the kept password"
pass "the kept password follows the vault"
