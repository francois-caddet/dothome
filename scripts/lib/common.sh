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
_misplaced=""
# The part file write_new is writing (see write_new), removed on exit, so that a stop never leaves it behind.
_partial=""

_on_exit() {
  local status=$?
  # From here a USR1 (see below) only marks the cause: its own trap would end this one before the scratch folder is
  # removed.
  trap '_misplaced=1' USR1
  if [ -n "$_partial" ]; then rm -f -- "$_partial" 2>/dev/null || true; fi
  if [ -n "$WORK" ] && [ -d "$WORK" ]; then
    # u+rwX, not only u+w: a folder left without search permission is entered too, so it can be removed.
    chmod -R u+rwX "$WORK" 2>/dev/null || true
    rm -rf -- "$WORK" || true
  fi
  if [ -n "$_misplaced" ]; then
    echo "COULD NOT RUN: $(basename "$0") stopped: a verdict was given in a subshell or a pipeline" >&2
    exit 2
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
# A verdict given in a subshell or a pipeline sends USR1 to the script's own shell (see _verdict_here), which then stops
# in COULD NOT RUN. The subshell's own exit cannot stop it where its status is not checked: in a condition
# (if v=$(...), ... || true), after local, or in an argument.
trap '_misplaced=1; exit 2' USR1
set -euo pipefail

# A verdict counts only in the script's own shell. In a subshell or a pipeline its exit would end that part alone and
# the script would go on, so there it is COULD NOT RUN, which names the verdict it would have given, and USR1 stops the
# script's own shell (see its trap above).
_verdict_here() {
  if [ "$BASHPID" != "$$" ]; then
    echo "COULD NOT RUN: verdict in a subshell or a pipeline, which cannot end $(basename "$0"): $*" >&2
    kill -s USR1 "$$" 2>/dev/null || true
    exit 2
  fi
}
pass() { _verdict_here "PASS: $*"; _verdict=pass; echo "PASS: $*"; exit 0; }
fail() { _verdict_here "FAIL: $*"; _verdict=fail; echo "FAIL: $*"; exit 1; }
could_not_run() { _verdict_here "COULD NOT RUN: $*"; _verdict=could-not-run; echo "COULD NOT RUN: $*" >&2; exit 2; }
# bash cannot trap a signal that was ignored when it started. Without the USR1 trap, a verdict given in a subshell could
# not stop the script, so the script does not run.
case $(trap -p USR1) in
  *_misplaced=1*) ;;
  *) could_not_run "SIGUSR1 is ignored in this shell, so a verdict given in a subshell could not stop $(basename "$0")" ;;
esac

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

# read_map FILE ARRAY fills the associative array ARRAY, which the caller declares (local -A NAME=()), from a map file:
# one "NAME FOLDER" line per plugin, as upstream.sh trees writes it. Every FOLDER must exist.
# ARRAY cannot be named into, file, n, p or rest: the nameref would then name a local of read_map, not the caller's.
read_map() {
  local file=$1 n p rest
  local -n into=$2
  [ -r "$file" ] || could_not_run "cannot read the map $file"
  while IFS=' ' read -r n p rest || [ -n "$n" ]; do
    if [ -z "$n" ]; then continue; fi
    { [ -n "$p" ] && [ -z "$rest" ]; } || could_not_run "$file: a line is not \"NAME FOLDER\": $n $p $rest"
    [ -z "${into[$n]+set}" ] || could_not_run "$file names $n twice"
    [ -d "$p" ] || could_not_run "$file: no folder at $p (garbage-collected since the map was written?)"
    into[$n]=$p
  done <"$file"
  [ "${#into[@]}" -gt 0 ] || could_not_run "$file names no plugin"
}

# need_new_output OUT: OUT, a record, must not exist, not even as a symbolic link (-e follows a link, so it misses one
# that points nowhere: -L sees it), and its folder must exist and be writable. Checked before any long or network
# work; write_new then writes OUT.
need_new_output() {
  local dir
  dir=$(dirname -- "$1")
  { [ ! -e "$1" ] && [ ! -L "$1" ]; } || could_not_run "$1 exists already"
  { [ -d "$dir" ] && [ -w "$dir" ]; } || could_not_run "cannot write $1: no writable folder $dir"
}

# write_new FILE OUT copies FILE to the record OUT, never over a file, and never leaves OUT half-written. The copy goes
# to the part file OUT.part.PID (PID: this script's), created only if no such file exists (set -C). A hard link then
# names it OUT, and names a complete file at once. The link is made with ln -T, so OUT is always the link's own name:
# it fails if anything exists at OUT, even a folder or a link to one that appeared during the run (without -T, ln
# would put the link inside that folder and succeed), so nothing is ever written over or into what is there. The part
# file's own name is then removed. A failed copy or link removes the part file, and so does the exit trap after any
# stop it sees (an error, HUP, INT, TERM): a stop before the link leaves no OUT, and a rerun is not refused. A window
# remains: a stop after the link (while the part file's name is removed, or before the caller's verdict) leaves the
# complete OUT and ends in COULD NOT RUN; a rerun then says "exists already", so remove OUT before a rerun. Callers
# keep it short: write_new is their last step before pass, and nothing reads OUT after it. Only a kill no trap sees
# (SIGKILL) can leave a part file behind: it is never OUT, its name ends in ".part.PID", and a rerun, which has another
# PID, is not blocked by it.
write_new() {
  local part="$2.part.$$"
  make_workdir
  _partial=$part
  if ! (set -C; : >"$part") 2>"$WORK/err"; then
    # A file of that name, if there is one, is not this run's: the exit trap must leave it.
    _partial=""
    sed 's/^/    /' "$WORK/err" >&2
    could_not_run "cannot create the part file $part"
  fi
  if ! cat -- "$1" >"$part" 2>"$WORK/err"; then
    sed 's/^/    /' "$WORK/err" >&2
    rm -f -- "$part" || true
    [ ! -e "$part" ] || could_not_run "cannot write $2, nor remove its part file $part, which does not block a rerun"
    _partial=""
    could_not_run "cannot write $2; the partial file is removed"
  fi
  if ! ln -T -- "$part" "$2" 2>"$WORK/err"; then
    sed 's/^/    /' "$WORK/err" >&2
    rm -f -- "$part" || true
    could_not_run "cannot create $2"
  fi
  if ! rm -f -- "$part" 2>"$WORK/err"; then
    sed 's/^/    /' "$WORK/err" >&2
    could_not_run "$2 is written, but its part file $part cannot be removed"
  fi
  _partial=""
}
