# shellcheck shell=bash
# Sourced by the scripts of scripts/, each with this line, so that a missing or unreadable file stops it too:
#   source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
# Each script ends in exactly one of three outcomes, never silently:
#   exit 0  PASS           the checked state is the expected one
#   exit 1  FAIL           the checked state is wrong or absent
#   exit 2  COULD NOT RUN  a tool or an input is missing, the usage is wrong, or the script stopped before a verdict
# The traps come first, so that a stop anywhere after them ends in COULD NOT RUN: an exit, a signal or an unset
# variable, in this file too. A command that fails in this file does not stop the script, though: the source line
# above is on the left of ||, and bash ignores set -e in all that runs there, this whole file included. So each command
# of this file that can fail is checked by hand.
WORK=""
_verdict=""
_signal=""

_on_exit() {
  local status=$?
  if [ -n "$WORK" ] && [ -d "$WORK" ]; then
    # u+rwX, not only u+w: a folder left without search permission is entered too, so it can be removed.
    chmod -R u+rwX "$WORK" 2>/dev/null || true
    rm -rf -- "$WORK" || true
  fi
  if [ -n "$_signal" ]; then
    echo "COULD NOT RUN: $(basename "$0") stopped by SIG$_signal before reaching a verdict" >&2
    exit 2
  fi
  if [ -z "$_verdict" ]; then
    echo "COULD NOT RUN: $(basename "$0") stopped before reaching a verdict (status $status)" >&2
    exit 2
  fi
}
# HUP, INT and TERM end the script in COULD NOT RUN, through the exit trap, which names the signal.
_on_signal() { _signal=$1; exit 2; }
trap _on_exit EXIT
trap '_on_signal HUP' HUP
trap '_on_signal INT' INT
trap '_on_signal TERM' TERM
set -euo pipefail

# A verdict counts only in the script's own shell. In a subshell or a pipeline its exit would end that part alone and
# the script would go on, so there it is COULD NOT RUN, which names the verdict it would have given.
_verdict_here() {
  if [ "$BASHPID" != "$$" ]; then
    echo "COULD NOT RUN: verdict in a subshell or a pipeline, which cannot end $(basename "$0"): $*" >&2
    exit 2
  fi
}
pass() { _verdict_here "PASS: $*"; _verdict=pass; echo "PASS: $*"; exit 0; }
fail() { _verdict_here "FAIL: $*"; _verdict=fail; echo "FAIL: $*"; exit 1; }
could_not_run() { _verdict_here "COULD NOT RUN: $*"; _verdict=could-not-run; echo "COULD NOT RUN: $*" >&2; exit 2; }

# The script's path, and the root of this repository, two folders above this file's. Their cds are checked by hand
# (see the top of this file).
SCRIPT_PATH=$(cd "$(dirname "$0")" && pwd) || could_not_run "cannot find the folder of $0"
SCRIPT_PATH="$SCRIPT_PATH/$(basename "$0")"
REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd) \
  || could_not_run "cannot find the root of the repository from ${BASH_SOURCE[0]}"

# A private scratch folder, removed on exit.
make_workdir() { if [ -z "$WORK" ]; then WORK="$(mktemp -d)"; fi; }

# Names from the arguments; an argument "@FILE" stands for the names in FILE, one per line. Sets NAMES, which is never
# empty: no name at all is COULD NOT RUN.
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
  [ "${#NAMES[@]}" -gt 0 ] || could_not_run "no name given: the arguments, and the files they name with @, hold none"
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
