#!/usr/bin/env bash
# Run a linked patched script of a plugin by its path, the way a plugin's command or skill runs it: with the ARGs, its
# input from /dev/null, in a new empty folder. It must run (no "bad interpreter", no status 126 or 127), print TEXT,
# write nothing in its folder, and, with --status N, exit with status N.
# Positive control first: UNPATCHED_UPSTREAM, copied into the scratch folder with mode 755 and run the same way in an
# empty folder of its own, must fail with "bad interpreter"; otherwise this check cannot tell, and says COULD NOT RUN.
# Usage: test-plugin-script.sh [--status N] SCRIPT UNPATCHED_UPSTREAM TEXT [ARG]...
#   SCRIPT must be an absolute path: it is run from the new folder, so a relative one would name another file.
#   TEXT is matched as a fixed string in the script's output (stdout and stderr).
# Both runs export LC_ALL=C in the shell that starts the program, since "bad interpreter" is the message of that
# shell, translated in other locales; an LC_ALL=C prefix on the command would set it for the program only.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
usage="usage: test-plugin-script.sh [--status N] SCRIPT UNPATCHED_UPSTREAM TEXT [ARG]..."
want=""
if [ "${1:-}" = --status ]; then
  [ $# -ge 2 ] || could_not_run "$usage"
  case $2 in '' | *[!0-9]*) could_not_run "--status needs a status number, got '$2'" ;; esac
  want=$2
  shift 2
fi
[ $# -ge 3 ] || could_not_run "$usage"
script=$1 upstream=$2 text=$3
shift 3
case $script in /*) ;; *) could_not_run "SCRIPT must be an absolute path, got: $script" ;; esac
[ -n "$text" ] || could_not_run "TEXT is empty"
[ -r "$upstream" ] || could_not_run "cannot read $upstream"
make_workdir
mkdir "$WORK/control-cwd" "$WORK/cwd"
cp "$upstream" "$WORK/control.sh"
chmod 755 "$WORK/control.sh"
cstatus=0
(cd "$WORK/control-cwd" && export LC_ALL=C && "$WORK/control.sh" "$@" </dev/null >"$WORK/control.out" 2>&1) || cstatus=$?
if ! grep -q 'bad interpreter' "$WORK/control.out" || [ "$cstatus" -eq 0 ]; then
  sed 's/^/    /' "$WORK/control.out"
  could_not_run "control: the unpatched script did not fail with bad interpreter (status $cstatus)"
fi
echo "control: the unpatched script fails as expected (status $cstatus): $(head -n 1 "$WORK/control.out")"
[ -e "$script" ] || fail "no script at $script"
status=0
(cd "$WORK/cwd" && export LC_ALL=C && "$script" "$@" </dev/null >"$WORK/script.out" 2>&1) || status=$?
sed 's/^/    /' "$WORK/script.out"
problems=0
if grep -q 'bad interpreter' "$WORK/script.out"; then
  echo "$script: bad interpreter"
  problems=$((problems + 1))
fi
case $status in
  126 | 127)
    echo "$script exited with status $status (126 or 127: it did not run)"
    problems=$((problems + 1))
    ;;
esac
if [ -n "$want" ] && [ "$status" != "$want" ]; then
  echo "$script exited with status $status, expected $want"
  problems=$((problems + 1))
fi
if ! grep -qF -- "$text" "$WORK/script.out"; then
  echo "$script: its output lacks: $text"
  problems=$((problems + 1))
fi
find "$WORK/cwd" -mindepth 1 -maxdepth 1 -printf '%P\n' | LC_ALL=C sort >"$WORK/written"
if [ -s "$WORK/written" ]; then
  echo "$script wrote in its folder: $(paste -sd ' ' "$WORK/written")"
  problems=$((problems + 1))
fi
if [ "$problems" -eq 0 ]; then pass "$script ran by its path: status $status, its text found, nothing written"; fi
fail "$problems problem(s): $script did not run as a patched script should"
