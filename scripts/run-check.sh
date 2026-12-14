#!/usr/bin/env bash
# Run one check, append a header, its whole output and its outcome to a log, and keep its status.
# Usage: run-check.sh LOG LABEL [--expect STATUS] -- COMMAND [ARGUMENT]...
#   Without --expect it exits with the command's status: 0 PASS, 1 FAIL, 2 COULD NOT RUN (any other status: 2).
#   With --expect N (a red run before a change, or a control) it exits 0 when the command's status is N, else 1.
set -uo pipefail
usage() { echo "COULD NOT RUN: usage: run-check.sh LOG LABEL [--expect STATUS] -- COMMAND [ARGUMENT]..." >&2; exit 2; }
[ $# -ge 4 ] || usage
log=$1 label=$2
shift 2
expect=""
if [ "$1" = --expect ]; then
  [ $# -ge 4 ] || usage
  expect=$2
  shift 2
fi
[ "$1" = -- ] || usage
shift
[ $# -ge 1 ] || usage
{
  echo '---'
  echo "$(date -Is) $label"
  printf 'command:'
  printf ' %q' "$@"
  echo
  if [ -n "$expect" ]; then echo "expected status: $expect"; fi
} >>"$log" || { echo "COULD NOT RUN: cannot write to $log" >&2; exit 2; }
"$@" 2>&1 | tee -a "$log"
status=${PIPESTATUS[0]}
case $status in
  0) word=PASS ;;
  1) word=FAIL ;;
  2) word="COULD NOT RUN" ;;
  *) word="COULD NOT RUN (unexpected status)" ;;
esac
if [ -z "$expect" ]; then
  echo "outcome: status $status, $word" | tee -a "$log"
  case $status in 0 | 1 | 2) exit "$status" ;; *) exit 2 ;; esac
fi
if [ "$status" = "$expect" ]; then
  echo "outcome: status $status, $word, as expected" | tee -a "$log"
  exit 0
fi
echo "outcome: status $status, $word, NOT AS EXPECTED (expected $expect)" | tee -a "$log"
exit 1
