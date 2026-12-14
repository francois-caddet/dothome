#!/usr/bin/env bash
# Run one check, append a header, its whole output and its outcome to a log, and keep its status.
# Usage: run-check.sh LOG LABEL [--expect STATUS --expect-text TEXT] -- COMMAND [ARGUMENT]...
#   Without --expect it exits with the command's status: 0 PASS, 1 FAIL, 2 COULD NOT RUN (any other status: 2).
#   --expect N is for a red run before a change, or a control. It needs --expect-text TEXT: a fixed string that only
#   the intended path prints, such as the reason in its message. run-check then exits 0 when the status is N and the
#   output holds TEXT, else 1 with NOT AS EXPECTED, which names what differed.
#   The command's output (stdout and stderr) goes to a file, printed and added to the log when the command ends, so a
#   process the command leaves running cannot hold run-check by keeping that output open. The log's header names that
#   file, which stays if run-check is killed by a signal it cannot trap (SIGKILL, the OOM killer).
#   The outcome is printed before anything goes to the log after the header. A log that cannot be written, and HUP,
#   INT or TERM, end in COULD NOT RUN (exit 2).
set -uo pipefail
usage() {
  echo "COULD NOT RUN: usage: run-check.sh LOG LABEL [--expect STATUS --expect-text TEXT] -- COMMAND [ARGUMENT]...${1:+ ($1)}" >&2
  exit 2
}
[ $# -ge 4 ] || usage
log=$1 label=$2
shift 2
expect="" text=""
if [ "$1" = --expect ]; then
  expect=$2
  case $expect in '' | *[!0-9]*) usage "--expect needs a status number, got '$expect'" ;; esac
  [ "${3:-}" = --expect-text ] || usage "--expect needs --expect-text"
  text=${4:-}
  [ -n "$text" ] || usage "--expect-text needs a text"
  shift 4
fi
[ "${1:-}" = -- ] || usage
shift
[ $# -ge 1 ] || usage

signal=""
trap 'signal=HUP' HUP
trap 'signal=INT' INT
trap 'signal=TERM' TERM
out=$(mktemp) || { echo "COULD NOT RUN: cannot make a temporary file for the output" >&2; exit 2; }
# The exit trap removes the output file; a signal that cannot be trapped skips it, so the file stays.
trap 'rm -f -- "$out"' EXIT
cannot_log() { echo "COULD NOT RUN: cannot write to $log$1" >&2; exit 2; }
# Lines for the log, each starting on a line of its own whatever the log ended with.
to_log() {
  if [ -s "$log" ] && [ -n "$(tail -c 1 "$log")" ]; then printf '\n' >>"$log" || return 1; fi
  printf '%s\n' "$@" >>"$log"
}
header=("---" "$(date -Is) $label" "command:$(printf ' %q' "$@")" "output: $out")
if [ -n "$expect" ]; then header+=("expected status: $expect" "expected text: $text"); fi
to_log "${header[@]}" || cannot_log " (the check was not run)"
"$@" >"$out" 2>&1
status=$?
case $status in
  0) word=PASS ;;
  1) word=FAIL ;;
  2) word="COULD NOT RUN" ;;
  *) word="COULD NOT RUN (unexpected status)" ;;
esac
if [ -n "$signal" ]; then
  line="outcome: status $status, COULD NOT RUN (run-check got SIG$signal)" code=2
elif [ -z "$expect" ]; then
  line="outcome: status $status, $word" code=2
  case $status in 0 | 1 | 2) code=$status ;; esac
elif [ "$status" = "$expect" ] && grep -qF -- "$text" "$out"; then
  line="outcome: status $status, $word, as expected" code=0
else
  why=""
  [ "$status" = "$expect" ] || why="expected status $expect"
  grep -qF -- "$text" "$out" || why="${why:+$why; }the output does not hold the expected text: $text"
  line="outcome: status $status, $word, NOT AS EXPECTED ($why)" code=1
fi
# The output, a line break if its last line has none, then the outcome: on the screen first, then in the log in one
# write, so a log that cannot take them still leaves the outcome on the screen.
nl=""
if [ -s "$out" ] && [ -n "$(tail -c 1 "$out")" ]; then nl=$'\n'; fi
cat "$out"
printf '%s%s\n' "$nl" "$line"
{ cat "$out" && printf '%s%s\n' "$nl" "$line"; } >>"$log" || cannot_log " (the output and the outcome above are not in it)"
exit "$code"
