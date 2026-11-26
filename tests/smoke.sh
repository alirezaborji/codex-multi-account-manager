#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash -n install.sh
expected=$(cat VERSION)
[[ "$expected" =~ ^0\.[0-9]+\.[0-9]+$ ]]
[[ "$(bash install.sh --version)" == "$expected" ]]
bash install.sh --help | grep -q 'Usage:'
if bash install.sh --invalid >/dev/null 2>&1; then
  echo 'Unknown argument was accepted' >&2; exit 1
fi
sandbox=$(mktemp -d)
trap 'rm -rf -- "$sandbox"' EXIT
HOME="$sandbox" bash install.sh --help >/dev/null
[[ ! -e "$sandbox/.local" ]]
if (( EUID != 0 )); then
  HOME="$sandbox" bash install.sh </dev/null
  [[ -d "$sandbox/.local/share/codex-multi-account" ]]
  mkdir -p "$sandbox/mock-bin"
  printf '#!/usr/bin/env bash\nprintf "mock:%%s:%%s\\n" "$CODEX_HOME" "$*"\n' > "$sandbox/mock-bin/codex"
  chmod +x "$sandbox/mock-bin/codex"
  printf '1\n1\n1\nwork\n0\n' | HOME="$sandbox" PATH="$sandbox/mock-bin:$PATH" bash install.sh
  [[ -x "$sandbox/.local/bin/codex-work" ]]
  [[ "$("$sandbox/.local/bin/codex-work" hello)" == "mock:$sandbox/.local/share/codex-multi-account/homes/work:hello" ]]
  printf '3\nwork\nDELETE work\nn\n0\n' | HOME="$sandbox" bash install.sh
  [[ ! -e "$sandbox/.local/bin/codex-work" ]]
  [[ ! -s "$sandbox/.local/share/codex-multi-account/accounts.tsv" ]]
  [[ -d "$sandbox/.local/share/codex-multi-account/homes/work" ]]
fi
printf 'Smoke checks passed (%s).\n' "$expected"
