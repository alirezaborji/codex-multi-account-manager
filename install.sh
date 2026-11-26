#!/usr/bin/env bash
# Codex + ChatGPT Linux account manager. Run as your regular user, never sudo.
set -Eeuo pipefail
umask 077
VERSION="0.1.0"
usage() {
  cat <<EOF
Codex Multi-Account Manager $VERSION
Usage: bash install.sh [--help | --version]

Run without arguments to open the interactive account manager.
CODEX_MANAGER_ROOT overrides the manager data directory (absolute path required).
EOF
}
case "${1:-}" in
  --help|-h) usage; exit 0 ;;
  --version|-V) printf '%s\n' "$VERSION"; exit 0 ;;
  '') ;;
  *) printf 'Unknown argument: %s\n' "$1" >&2; usage >&2; exit 2 ;;
esac
[[ "$#" -eq 0 ]] || { echo 'Unexpected arguments.' >&2; exit 2; }
[[ "$(uname -s)" == Linux && $EUID -ne 0 ]] || { echo 'Run as a non-root Linux user.' >&2; exit 1; }
ROOT="${CODEX_MANAGER_ROOT:-$HOME/.local/share/codex-multi-account}"
DB="$ROOT/accounts.tsv"
BIN="$HOME/.local/bin"
DESKTOP="$HOME/.local/share/applications"
for path in "$HOME" "$ROOT"; do
  [[ "$path" == /* && "$path" != *$'\t'* && "$path" != *$'\n'* ]] || {
    echo 'Home and manager paths must be absolute and contain no tabs or newlines.' >&2
    exit 1
  }
done
mkdir -p "$ROOT" "$BIN" "$DESKTOP"
chmod 700 "$ROOT"

msg() { printf '\n== %s ==\n' "$*"; }
err() { printf 'Error: %s\n' "$*" >&2; }
ask() { local answer; read -r -p "$1 [y/N]: " answer || return 1; [[ "$answer" =~ ^([yY]|[yY][eE][sS])$ ]]; }
input() { REPLY=''; read -r -p "$1" REPLY || exit 0; }
confirm_phrase() { local answer; read -r -p "Type '$1' to confirm: " answer || return 1; [[ "$answer" == "$1" ]]; }
valid_name() { [[ "$1" =~ ^[a-z][a-z0-9_-]{0,30}$ ]]; }
exists() { [[ -f "$DB" ]] && awk -F '\t' -v n="$1" '$1==n {found=1} END{exit !found}' "$DB"; }
get_entry() { awk -F '\t' -v n="$1" '$1==n {print; exit}' "$DB"; }
list_accounts() {
  [[ -s "$DB" ]] || { echo 'No managed accounts.'; return; }
  printf '%-18s %-5s %-5s %s\n' NAME CLI GUI CODEX_HOME
  while IFS=$'\t' read -r name cli gui home profile; do
    printf '%-18s %-5s %-5s %s\n' "$name" "$cli" "$gui" "$home"
  done < "$DB"
}
# Find only executable paths, never our generated wrappers.
find_exec() {
  local n="$1" v p
  v="$(type -P "$n" 2>/dev/null || true)"
  for p in "$v" "/usr/bin/$n" "/usr/local/bin/$n" "/opt/chatgpt/$n"; do
    [[ -n "$p" && -f "$p" && -x "$p" ]] || continue
    case "$p" in "$BIN/codex-"*|"$BIN/chatgpt-"*) continue;; esac
    printf '%s\n' "$p"; return 0
  done
  return 1
}
manual_exec() {
  local path
  while :; do
    input "Full executable path (or 'cancel'): " >&2; path="${REPLY/#\~/$HOME}"
    [[ "$path" == cancel ]] && return 1
    if [[ -f "$path" && -x "$path" ]]; then printf '%s\n' "$path"; return; fi
    err 'Path must point to an executable file.'
  done
}
resolve_cli() {
  local p; p="$(find_exec codex || true)"
  if [[ -z "$p" ]]; then
    msg 'Codex CLI not found' >&2
    if ask 'Install using npm install -g @openai/codex (requires npm)?' >&2; then
      if command -v npm >/dev/null; then npm install -g @openai/codex >&2 || true; else err 'npm unavailable'; fi
      p="$(find_exec codex || true)"
    fi
  fi
  if [[ -z "$p" ]]; then
    echo 'Supply an existing Codex executable path.' >&2
    p="$(manual_exec)" || return 1
  fi
  printf '%s\n' "$p"
}
resolve_gui() {
  local p; p="$(find_exec chatgpt || true)"
  if [[ -z "$p" ]]; then
    msg 'ChatGPT desktop not found' >&2
    if ask 'Install ChatGPT via apt (requires configured compatible repository)?' >&2; then
      sudo apt-get update >&2 && sudo apt-get install -y chatgpt >&2 || err 'APT installation failed'
      p="$(find_exec chatgpt || true)"
    fi
  fi
  if [[ -z "$p" ]] && ask 'Install from a local official .deb package?' >&2; then
    local deb; input 'Path to .deb: ' >&2; deb="${REPLY/#\~/$HOME}"
    if [[ -f "$deb" && "$deb" == *.deb ]]; then
      sudo apt-get install -y "$deb" >&2 || err 'DEB installation failed'
      p="$(find_exec chatgpt || true)"
    else err 'Invalid .deb path'; fi
  fi
  if [[ -z "$p" ]]; then
    echo 'Official Linux installation instructions: https://learn.chatgpt.com/docs/linux/linux-app' >&2
    p="$(manual_exec)" || return 1
  fi
  printf '%s\n' "$p"
}
# Atomic replacement for manager-owned files; do not overwrite unrelated files.
managed_write() {
  local dst="$1" marker="$2" tmp
  if [[ -e "$dst" ]] && ! grep -Fq "$marker" "$dst" 2>/dev/null; then
    err "Unmanaged file already exists: $dst"; cat >/dev/null; return 1
  fi
  tmp="$(mktemp "$ROOT/.writing.XXXXXXXX")"
  cat > "$tmp"
  if [[ "$dst" == *.desktop ]]; then chmod 644 "$tmp"; else chmod 700 "$tmp"; fi
  mv -f "$tmp" "$dst"
}
write_launchers() {
  local name="$1" cli="$2" gui="$3" home="$4" profile="$5" cp='' gp=''
  if [[ "$cli" == 1 ]]; then
    cp="$(resolve_cli)" || return 1
    mkdir -p "$home"; chmod 700 "$home"
    managed_write "$BIN/codex-$name" '# codex-multi-account managed' <<EOF
#!/usr/bin/env bash
# codex-multi-account managed
export CODEX_HOME=$(printf '%q' "$home")
exec $(printf '%q' "$cp") "\$@"
EOF
  fi
  if [[ "$gui" == 1 ]]; then
    gp="$(resolve_gui)" || return 1
    mkdir -p "$home" "$profile"; chmod 700 "$home" "$profile"
    managed_write "$BIN/chatgpt-$name" '# codex-multi-account managed' <<EOF
#!/usr/bin/env bash
# codex-multi-account managed
export CODEX_HOME=$(printf '%q' "$home")
export CODEX_ELECTRON_USER_DATA_PATH=$(printf '%q' "$profile")
exec $(printf '%q' "$gp") --user-data-dir=$(printf '%q' "$profile") "\$@"
EOF
    managed_write "$DESKTOP/chatgpt-account-$name.desktop" '# codex-multi-account managed' <<EOF
[Desktop Entry]
# codex-multi-account managed
Version=1.0
Type=Application
Name=ChatGPT ($name)
Exec=$BIN/chatgpt-$name
Icon=chatgpt
Terminal=false
Categories=Development;Utility;
EOF
  fi
}
register_account() { printf '%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" >> "$DB"; chmod 600 "$DB"; }
create_account() {
  local name="$1" cli="$2" gui="$3" home="$4" profile="$5"
  valid_name "$name" || { err 'Name: lowercase letters, numbers, - and _, starting with a letter (max 31).'; return 1; }
  exists "$name" && { err "Account '$name' already managed"; return 1; }
  [[ "$cli" == 1 || "$gui" == 1 ]] || { err 'Choose CLI and/or GUI'; return 1; }
  write_launchers "$name" "$cli" "$gui" "$home" "$profile" || return 1
  register_account "$name" "$cli" "$gui" "$home" "$profile"
  echo "Created $name: CLI=$cli GUI=$gui"
}
choose_modes() {
  local mode
  while :; do
    input 'Enable 1) CLI  2) GUI  3) Both? [1-3]: '; mode="$REPLY"
    case "$mode" in 1) CHOSEN_CLI=1; CHOSEN_GUI=0; return;; 2) CHOSEN_CLI=0; CHOSEN_GUI=1; return;; 3) CHOSEN_CLI=1; CHOSEN_GUI=1; return;; esac
  done
}
add_accounts() {
  local count i name home profile
  choose_modes
  while :; do
    input 'How many accounts (1-20)? '; count="$REPLY"
    [[ "$count" =~ ^([1-9]|1[0-9]|20)$ ]] && break
    err 'Enter a number from 1 to 20.'
  done
  for ((i=1;i<=count;i++)); do
    while :; do
      input "Account $i name (e.g. work, personal, a2): "; name="$REPLY"
      valid_name "$name" && ! exists "$name" && break
      err 'Invalid or duplicate name.'
    done
    # Preserve legacy account directory for the explicit 'primary' profile only.
    if [[ "$name" == primary ]]; then home="$HOME/.codex"; else home="$ROOT/homes/$name"; fi
    profile="$ROOT/gui/$name"
    create_account "$name" "$CHOSEN_CLI" "$CHOSEN_GUI" "$home" "$profile" || err "Could not complete account $name"
  done
}
copy_tree() {
  local source="$1" destination="$2"
  [[ -d "$source" ]] || return 0
  [[ ! -e "$destination" ]] || { err "Destination already exists: $destination"; return 1; }
  mkdir -p "$(dirname "$destination")"
  cp -a -- "$source" "$destination"
  chmod 700 "$destination"
}
clone_account() {
  local src dst cli gui home profile src_home src_profile copy_auth=0
  list_accounts; input 'Source account name: '; src="$REPLY"
  exists "$src" || { err 'Source account not found'; return; }
  IFS=$'\t' read -r _ cli gui src_home src_profile <<< "$(get_entry "$src")"
  input 'New account name: '; dst="$REPLY"
  valid_name "$dst" && ! exists "$dst" || { err 'New name invalid or already exists'; return; }
  home="$ROOT/homes/$dst"; profile="$ROOT/gui/$dst"
  if [[ -e "$home" || -e "$profile" ]]; then err 'Destination data already exists; refusing to overwrite'; return; fi
  msg 'Duplication options'
  echo 'Configuration, sessions, and other local files can be copied.'
  echo 'A full clone may copy authentication secrets; separate accounts should normally sign in independently.'
  if ask 'FULL clone including cached credentials, tokens and session history?'; then
    copy_auth=1
    confirm_phrase "CLONE $src" || { echo 'Cancelled'; return; }
  else
    echo 'Configuration-only clone: copies config.toml, instructions and skills, not credentials or sessions.'
  fi
  if (( copy_auth )); then
    copy_tree "$src_home" "$home" || return
    if [[ "$gui" == 1 ]]; then copy_tree "$src_profile" "$profile" || return; fi
  else
    mkdir -p "$home"; chmod 700 "$home"
    local item
    for item in config.toml AGENTS.md instructions.md skills; do
      [[ -e "$src_home/$item" ]] && cp -a -- "$src_home/$item" "$home/" || :
    done
    if [[ "$gui" == 1 ]]; then mkdir -p "$profile"; chmod 700 "$profile"; fi
  fi
  create_account "$dst" "$cli" "$gui" "$home" "$profile" || { err 'Clone data exists but launcher failed; inspect manually'; return; }
  if (( copy_auth )); then
    echo 'Full local duplication complete. This DOES NOT create a new OpenAI account.'
    echo 'A cloned login may be invalidated by the app or tied to the original identity.'
  else echo "Use codex-$dst login (if CLI enabled), and sign into the GUI separately."; fi
}
remove_owned_file() {
  local f="$1" marker='# codex-multi-account managed'
  if [[ -f "$f" ]]; then
    if grep -Fq "$marker" "$f"; then rm -f -- "$f"; else err "Refusing to delete unmanaged file: $f"; fi
  fi
}
remove_account() {
  local name="$1" cli gui home profile temp keep_data=0
  exists "$name" || { err "Unknown account: $name"; return 1; }
  IFS=$'\t' read -r _ cli gui home profile <<< "$(get_entry "$name")"
  echo "Account: $name | home=$home | GUI data=$profile"
  echo 'WARNING: active app processes must be closed before deletion.'
  if ! confirm_phrase "DELETE $name"; then echo 'Cancelled'; return; fi
  if ! ask 'Permanently erase its MANAGED profile data too (instead of keeping data)?'; then keep_data=1; fi
  remove_owned_file "$BIN/codex-$name"
  remove_owned_file "$BIN/chatgpt-$name"
  remove_owned_file "$DESKTOP/chatgpt-account-$name.desktop"
  if (( ! keep_data )); then
    if [[ "$home" == "$ROOT/homes/$name" ]]; then
      rm -rf -- "$home"
    elif [[ "$home" == "$HOME/.codex" ]]; then
      echo 'Primary home ~/.codex is pre-existing, and is NOT removed automatically.'
      if confirm_phrase 'ERASE PRIMARY CODEX DATA'; then rm -rf -- "$home"; fi
    else err 'Unexpected home path; not deleting'; fi
    if [[ "$profile" == "$ROOT/gui/$name" ]]; then rm -rf -- "$profile"; else err 'Unexpected GUI path; not deleting'; fi
  fi
  temp="$(mktemp "$ROOT/accounts.XXXXXXXX")"
  awk -F '\t' -v n="$name" '$1!=n' "$DB" > "$temp"
  chmod 600 "$temp"; mv -f "$temp" "$DB"
  echo "Removed managed account '$name'."
}
delete_one() { local name; list_accounts; input 'Exact account name to delete: '; name="$REPLY"; remove_account "$name"; }
delete_all() {
  [[ -s "$DB" ]] || { echo 'No accounts to remove.'; return; }
  list_accounts
  echo 'Each account still requires its own confirmation.'
  confirm_phrase 'DELETE ALL MANAGED ACCOUNTS' || return
  local names=() name
  mapfile -t names < <(cut -f1 "$DB")
  for name in "${names[@]}"; do remove_account "$name"; done
}
uninstall_system() {
  msg 'System-wide uninstall (ChatGPT GUI and optionally Codex CLI)'
  echo 'This operation may affect all users of this computer.'
  echo 'Your managed profiles are NOT automatically removed. Use Delete all managed accounts first.'
  if command -v dpkg-query >/dev/null && dpkg-query -W -f='${Status}' chatgpt 2>/dev/null | grep -q 'install ok installed'; then
    if ask 'Purge the installed chatgpt Debian package using APT?'; then
      if confirm_phrase 'PURGE SYSTEM CHATGPT'; then sudo apt-get purge chatgpt; fi
    fi
  else echo 'No dpkg-installed chatgpt package detected.'; fi
  if command -v npm >/dev/null; then
    if ask 'Also uninstall global @openai/codex CLI installed via npm?'; then
      confirm_phrase 'REMOVE GLOBAL CODEX CLI' && npm uninstall -g @openai/codex || true
    fi
  fi
  echo 'Custom binary installs are not deleted automatically.'
  echo 'APT source lists, signing keys, and caches are intentionally left untouched to avoid deleting shared system configuration.'
  echo 'Other users, and unrelated ChatGPT data, are not modified.'
}
status() {
  msg 'Managed accounts'; list_accounts
  echo; echo 'Detected executables:'
  printf 'codex: %s\n' "$(find_exec codex || echo 'not found')"
  printf 'chatgpt: %s\n' "$(find_exec chatgpt || echo 'not found')"
  echo 'NOTE: Multi-instance GUI profiles are experimental; single-instance locking can prevent simultaneous logins.'
  echo "Manager state: $DB"
}
main() {
  while :; do
    printf '\n====== Codex / ChatGPT Account Manager ======\n'
    printf '1) Create account(s)\n2) Duplicate / clone an account\n3) Delete one account by name\n4) Delete ALL managed accounts\n5) Uninstall system-wide ChatGPT / CLI\n6) Show accounts and installation status\n0) Exit\n'
    input 'Choose: '
    case "$REPLY" in
      1) add_accounts;; 2) clone_account;; 3) delete_one;; 4) delete_all;;
      5) uninstall_system;; 6) status;; 0) break;; *) err 'Invalid selection';;
    esac
  done
}
main "$@"
