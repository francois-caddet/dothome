# shellcheck shell=bash
# Sourced by the scripts of scripts/. Each one ends in exactly one of three outcomes, never silently:
#   exit 0  PASS           the checked state is the expected one
#   exit 1  FAIL           the checked state is wrong or absent
#   exit 2  COULD NOT RUN  a tool or an input is missing, the usage is wrong, or the script stopped before a verdict
set -euo pipefail

SCRIPT_PATH="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK=""
_verdict=""

_on_exit() {
  local status=$?
  if [ -n "$WORK" ] && [ -d "$WORK" ]; then
    chmod -R u+w "$WORK" 2>/dev/null || true
    rm -rf -- "$WORK" || true
  fi
  if [ -z "$_verdict" ]; then
    echo "COULD NOT RUN: $(basename "$0") stopped before reaching a verdict (status $status)" >&2
    exit 2
  fi
}
trap _on_exit EXIT

pass() { _verdict=pass; echo "PASS: $*"; exit 0; }
fail() { _verdict=fail; echo "FAIL: $*"; exit 1; }
could_not_run() { _verdict=could-not-run; echo "COULD NOT RUN: $*" >&2; exit 2; }

# A private scratch folder, removed on exit.
make_workdir() { if [ -z "$WORK" ]; then WORK="$(mktemp -d)"; fi; }

# Names from the arguments; an argument "@FILE" stands for the names in FILE, one per line. Sets NAMES.
expand_names() {
  NAMES=()
  local a line
  for a in "$@"; do
    if [ "${a#@}" != "$a" ]; then
      [ -r "${a#@}" ] || could_not_run "cannot read the names file ${a#@}"
      while IFS= read -r line || [ -n "$line" ]; do
        if [ -n "$line" ]; then NAMES+=("$line"); fi
      done <"${a#@}"
    else
      NAMES+=("$a")
    fi
  done
}

# jq from the nixpkgs this flake locks, when jq is not on PATH: nix shell gives its path, and its folder goes first on
# PATH. Failing to get it is COULD NOT RUN, never FAIL, so a red run (--expect 1) cannot pass because a tool is missing.
need_jq() {
  if command -v jq >/dev/null 2>&1; then return 0; fi
  make_workdir
  local jq_bin
  jq_bin=$(nix shell --inputs-from "$REPO_ROOT" nixpkgs#jq -c sh -c 'command -v jq' 2>"$WORK/need_jq.err") \
    || { sed 's/^/    /' "$WORK/need_jq.err" >&2; could_not_run "cannot get jq with nix shell --inputs-from $REPO_ROOT nixpkgs#jq"; }
  [ -x "$jq_bin" ] || could_not_run "nix shell gave no usable jq (got: $jq_bin)"
  PATH="$(dirname "$jq_bin"):$PATH"
  export PATH
  command -v jq >/dev/null 2>&1 || could_not_run "jq is still not on PATH after adding $(dirname "$jq_bin")"
}
