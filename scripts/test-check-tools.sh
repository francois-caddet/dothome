#!/usr/bin/env bash
# Test of run-check.sh and lib/common.sh. It changes nothing in this repository: each case runs on copies of the two
# files, in its own scratch folder.
# Usage: test-check-tools.sh REVISION|worktree
#   run-check.sh and lib/common.sh are taken from REVISION of this repository, or from its working tree; the source-line
#   case reads the scripts of scripts/ at the same place.
# Cases of run-check.sh and their expected results:
#   pass, unexpected-status, usage, log-folder-missing: the status mapped as before; a call without -- and a command, or a
#                 log it cannot write, is COULD NOT RUN, and the check is not run
#   text-missing  --expect 2 with the text of the intended path, which a crash before it never printed: NOT AS EXPECTED
#   text-found    the same, the intended path reached: as expected
#   status-differs  the text printed, another status: NOT AS EXPECTED
#   no-text, empty-status, word-status: --expect without --expect-text, or with no number, is a usage error
#   no-final-newline  output without a final newline: the outcome still starts a line, on the screen and in the log
#   log-unwritable  the log made read-only by the check: the check's status and outcome on the screen, then COULD NOT
#                 RUN, whatever that status
#   leftover-child  the check leaves a process holding its output: run-check returns without waiting for it
#   run-check-signal  TERM to run-check and the check while it runs: the outcome line says so, COULD NOT RUN
#   run-check-term-alone  TERM to run-check alone: it waits for the check, prints its output, and its outcome names
#                 SIGTERM, COULD NOT RUN
#   run-check-killed  run-check killed by SIGKILL, which it cannot trap, while the check runs: the log's header names
#                 the file that holds the check's output so far, and the file stays
#   Every case but run-check-killed also checks that the output file its log's header names is gone: run-check
#   removes it when it ends. log-folder-missing, whose log is never written, gives run-check a TMPDIR of its own, which
#   must be empty afterwards.
# Cases of common.sh:
#   verdicts, stop-before-verdict, names, source-missing: pass, fail and could_not_run end in 0, 1 and 2; a stop before
#                 a verdict is COULD NOT RUN, and the scratch folder is removed even when a folder in it cannot be
#                 searched; expand_names reads names and @FILEs; the source line below stops a script whose common.sh
#                 is missing
#   signal-hup, signal-int, signal-term  the signal ends the script in COULD NOT RUN, naming it
#   subshell-verdict, pipeline-verdict  a verdict there is COULD NOT RUN, and the script does not go on
#   cond-pass, cond-fail, cond-cnr  pass, fail or could_not_run given inside a condition (if v=$(...)), where set -e
#                 does not see the subshell's status: COULD NOT RUN, which says so, and the script does not go on
#   late-verdict  a verdict given in a background job while the exit trap removes the scratch folder: the folder is
#                 still removed, and the script ends in COULD NOT RUN, which says so
#   usr1-ignored  a script started with SIGUSR1 ignored, which bash cannot trap then: COULD NOT RUN, naming it
#   trap-first    an exit right after common.sh's "set -euo pipefail" (planted in a copy), in a script that loads it
#                 with the source line below, is COULD NOT RUN
#   folder-unknown, root-unknown  common.sh cannot find the script's folder, or the root of the repository: COULD NOT
#                 RUN, naming it (the source line keeps set -e from acting in common.sh, so its cds are checked by hand)
#   source-lint   every script of scripts/ that sources lib/common.sh does it with the source line below
#   empty-names, empty-names-file  expand_names with no name at all is COULD NOT RUN
# PASS when every case gives its expected result; FAIL names the others. COULD NOT RUN when a case cannot be set up,
# for a signal case whose signal is ignored in this shell (started with nohup, or as a background job of a
# non-interactive shell), and for the cond cases and late-verdict when SIGUSR1 is: the script under test could not
# trap it.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

# shellcheck disable=SC2016
SOURCE_LINE='source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }'

[ $# -eq 1 ] || could_not_run "usage: test-check-tools.sh REVISION|worktree"
src=$1
make_workdir
T=$WORK/tools
mkdir -p "$T/lib"
for f in run-check.sh lib/common.sh; do
  if [ "$src" = worktree ]; then
    cp "$REPO_ROOT/scripts/$f" "$T/$f" || could_not_run "cannot copy scripts/$f from the working tree"
  else
    git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$T/$f" || could_not_run "no scripts/$f at $src"
  fi
done
chmod 755 "$T/run-check.sh"
RC=$T/run-check.sh
CM=$T/lib/common.sh
echo "under test, at $src: run-check.sh (sha256 $(sha256sum "$RC" | cut -c1-16)), lib/common.sh (sha256 $(sha256sum "$CM" | cut -c1-16))"

problems=()
cases=0
d=""
st=0
wrong=""
begin() {  # NAME: a new case folder $d
  d=$WORK/case-$1
  mkdir -p "$d"
  st=0
  wrong=""
  cases=$((cases + 1))
  echo "case $1:"
}
show() { sed 's/^/    /' "$d/out"; }
want() {  # STATUS TEXT: the case's status, and a text its output must hold
  [ "$st" = "$1" ] || wrong+="; status $st, not $1"
  grep -qF -- "$2" "$d/out" || wrong+="; no \"$2\""
}
output_files() { awk 'prev ~ /^command:/ && /^output: / { print substr($0, 9) } { prev = $0 }' "$d/log"; }
end() {  # NAME: the case's verdict; every output file the case's log names must be gone, except run-check-killed's
  local f files=""
  if [ "$1" != run-check-killed ] && [ -f "$d/log" ]; then files=$(output_files); fi
  while IFS= read -r f; do
    if [ -n "$f" ] && [ -e "$f" ]; then
      wrong+="; run-check left its output file $f"
      case ${f##*/} in tmp.??????????) rm -f -- "$f" ;; esac
    fi
  done <<<"$files"
  if [ -z "$wrong" ]; then
    echo "case $1: as expected"
  else
    echo "WRONG: case $1: ${wrong#; }"
    problems+=("$1")
  fi
}
rc() {  # RUN-CHECK ARGUMENT AFTER THE LABEL...: run-check with the log $d/log
  "$RC" "$d/log" "a test case" "$@" >"$d/out" 2>&1 </dev/null || st=$?
  show
}
script() {  # BODY: $d/x.sh, a script that sources the common.sh under test, then runs BODY
  printf '#!/usr/bin/env bash\nsource "%s" || exit 3\n%s\n' "$CM" "$1" >"$d/x.sh"
  chmod 755 "$d/x.sh"
}
run_script() { "$d/x.sh" "$@" >"$d/out" 2>&1 </dev/null || st=$?; show; }
ignored() {  # SIGNAL: true when SIGNAL is ignored in this shell, so in all it starts: bash cannot trap such a signal
  local n k v mask=""
  n=$(kill -l "$1") || could_not_run "no signal named $1"
  while read -r k v; do
    if [ "$k" = SigIgn: ]; then mask=$v; fi
  done </proc/self/status
  [[ $mask =~ ^[0-9a-f]{16}$ ]] || could_not_run "cannot read SigIgn in /proc/self/status (got '$mask')"
  (( (0x$mask >> (n - 1)) & 1 ))
}
start_rc() {  # BODY: run-check, in a process group of its own, runs bash -c BODY with $1 the case folder; sets pid when
              # the check has made $d/ready
  local i
  set -m
  "$RC" "$d/log" "a test case" -- bash -c "$1" _ "$d" >"$d/out" 2>&1 </dev/null &
  pid=$!
  set +m
  for i in $(seq 50); do
    if [ -e "$d/ready" ]; then return 0; fi
    sleep 0.1
  done
  kill -s KILL -- "-$pid" 2>/dev/null || true
  could_not_run "case ${d##*/case-}: the check did not start within 5 s"
}
signal_case() {  # NAME SIGNAL [RUN-CHECK]: a script (or run-check running it) stopped by SIGNAL sent to its process group
  local name=$1 sig=$2 how=${3:-} pid i ready=no
  begin "$name"
  if ignored "$sig"; then
    could_not_run "case $name: SIG$sig is ignored in this shell (started with nohup, or as a background job?), so the script under test cannot trap it"
  fi
  script 'echo "started"; sleep 30; pass "not stopped"'
  set -m
  if [ "$how" = run-check ]; then
    "$RC" "$d/log" "a test case" -- "$d/x.sh" >"$d/out" 2>&1 </dev/null &
  else
    "$d/x.sh" >"$d/out" 2>&1 </dev/null &
  fi
  pid=$!
  set +m
  for i in $(seq 50); do
    if pgrep -g "$pid" -x sleep >/dev/null; then ready=yes; break; fi
    sleep 0.1
  done
  if [ "$ready" = no ]; then
    kill -s KILL -- "-$pid" 2>/dev/null || true
    could_not_run "case $name: the script did not reach its sleep within 5 s"
  fi
  kill -s "$sig" -- "-$pid" 2>/dev/null || could_not_run "case $name: cannot send SIG$sig to process group $pid"
  { wait "$pid"; } 2>/dev/null || st=$?
  show
}

begin pass
rc -- bash -c 'echo "PASS: fine"'
want 0 "outcome: status 0, PASS"
end pass

begin unexpected-status
rc -- bash -c 'exit 7'
want 2 "outcome: status 7, COULD NOT RUN (unexpected status)"
end unexpected-status

begin usage
"$RC" "$d/log" "a test case" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "COULD NOT RUN: usage: run-check.sh LOG LABEL"
[ ! -e "$d/log" ] || wrong+="; the log was written"
end usage

begin log-folder-missing
mkdir "$d/tmp"
TMPDIR="$d/tmp" "$RC" "$d/missing/log" "a test case" -- touch "$d/ran" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "cannot write to $d/missing/log (the check was not run)"
[ ! -e "$d/ran" ] || wrong+="; the check ran without a log"
# No log, so no header names the output file: run-check had a TMPDIR of its own, which must be empty now.
[ -z "$(ls -A "$d/tmp")" ] || wrong+="; run-check left a file in its TMPDIR $d/tmp: $(ls -A "$d/tmp")"
end log-folder-missing

begin text-missing
rc --expect 2 --expect-text "cannot read the names file /nonexistent" -- bash -c 'set -u; source "$1"; echo "$undefined_var"; expand_names @/nonexistent' _ "$CM"
want 1 "NOT AS EXPECTED (the output does not hold the expected text: cannot read the names file /nonexistent)"
end text-missing

begin text-found
rc --expect 2 --expect-text "cannot read the names file /nonexistent" -- bash -c 'set -u; source "$1"; expand_names @/nonexistent' _ "$CM"
want 0 "outcome: status 2, COULD NOT RUN, as expected"
end text-found

begin status-differs
rc --expect 1 --expect-text "FAIL: planted" -- bash -c 'echo "FAIL: planted"; exit 2'
want 1 "NOT AS EXPECTED (expected status 1)"
end status-differs

begin no-text
rc --expect 1 -- false
want 2 "(--expect needs --expect-text)"
end no-text

begin empty-status
rc --expect "" -- false
want 2 "(--expect needs a status number, got '')"
end empty-status

begin word-status
rc --expect 1x -- false
want 2 "(--expect needs a status number, got '1x')"
end word-status

begin no-final-newline
rc -- printf 'last words'
want 0 "outcome: status 0, PASS"
grep -qx 'last words' "$d/out" || wrong+="; on the screen, the outcome does not start its own line"
grep -qx 'last words' "$d/log" || wrong+="; in the log, the outcome does not start its own line"
end no-final-newline

begin log-unwritable
rc -- bash -c 'chmod 444 "$1"; echo "PASS: checked"' _ "$d/log"
want 2 "cannot write to $d/log (the output and the outcome above are not in it)"
grep -qxF "outcome: status 0, PASS" "$d/out" || wrong+="; the screen has no line \"outcome: status 0, PASS\""
chmod 644 "$d/log"
end log-unwritable

begin leftover-child
t0=$(date +%s%N)
rc -- bash -c 'sleep 6 & echo "$!" >"$1"; echo "PASS: started"' _ "$d/leftover.pid"
ms=$((($(date +%s%N) - t0) / 1000000))
left=$(cat "$d/leftover.pid" 2>/dev/null) || could_not_run "case leftover-child: the check did not start its leftover process"
kill "$left" 2>/dev/null || true
echo "    run-check returned after $ms ms"
want 0 "outcome: status 0, PASS"
[ "$ms" -lt 3000 ] || wrong+="; run-check waited $ms ms for the process left behind"
end leftover-child

signal_case run-check-signal TERM run-check
want 2 "COULD NOT RUN (run-check got SIGTERM)"
grep -qF "COULD NOT RUN (run-check got SIGTERM)" "$d/log" 2>/dev/null || wrong+="; the log has no outcome naming SIGTERM"
end run-check-signal

begin run-check-term-alone
if ignored TERM; then could_not_run "case run-check-term-alone: SIGTERM is ignored in this shell, so run-check cannot trap it"; fi
# The check waits 10 s at most for the release, so it ends by itself if this test stops before making it.
start_rc 'touch "$1/ready"; for i in $(seq 100); do if [ -e "$1/release" ]; then echo "PASS: released"; exit 0; fi; sleep 0.1; done; echo "FAIL: not released within 10 s"; exit 1'
kill -s TERM "$pid" || { kill -s KILL -- "-$pid" 2>/dev/null || true; could_not_run "case run-check-term-alone: cannot send SIGTERM to run-check ($pid)"; }
touch "$d/release"
{ wait "$pid"; } 2>/dev/null || st=$?
show
want 2 "outcome: status 0, COULD NOT RUN (run-check got SIGTERM)"
grep -qxF "PASS: released" "$d/out" || wrong+="; the check's output, written after the TERM, is not on the screen"
grep -qF "outcome: status 0, COULD NOT RUN (run-check got SIGTERM)" "$d/log" 2>/dev/null || wrong+="; the log has no outcome naming SIGTERM"
end run-check-term-alone

begin run-check-killed
start_rc 'echo "written before the kill"; touch "$1/ready"; sleep 30'
kill -s KILL "$pid" || { kill -s KILL -- "-$pid" 2>/dev/null || true; could_not_run "case run-check-killed: cannot send SIGKILL to run-check ($pid)"; }
{ wait "$pid"; } 2>/dev/null || st=$?
kill -s KILL -- "-$pid" 2>/dev/null || true
show
[ "$st" = 137 ] || wrong+="; status $st, not 137"
kept=$(output_files)
if [ -z "$kept" ]; then
  wrong+="; the log's header names no output file"
elif grep -qxF "written before the kill" "$kept" 2>/dev/null; then
  echo "    the log's header names $kept, which holds the check's output"
else
  wrong+="; $kept, named by the log's header, does not hold the check's output"
fi
case ${kept##*/} in tmp.??????????) rm -f -- "$kept" ;; esac
end run-check-killed

begin verdicts
for v in "pass ok:0" "fail wrong:1" "could_not_run missing:2"; do
  script "${v%:*}"
  st=0
  run_script
  [ "$st" = "${v##*:}" ] || wrong+="; ${v%:*} gave status $st, not ${v##*:}"
done
end verdicts

begin stop-before-verdict
script 'make_workdir; mkdir -p "$WORK/locked/inner"; touch "$WORK/locked/inner/f"; chmod 600 "$WORK/locked"; echo "$WORK" >"$1"; false; pass "not reached"'
run_script "$d/work"
want 2 "COULD NOT RUN: x.sh stopped before reaching a verdict (status 1)"
scratch=$(cat "$d/work" 2>/dev/null) || true
if [ -z "$scratch" ]; then
  wrong+="; the script did not say where its scratch folder was"
elif [ -e "$scratch" ]; then
  wrong+="; its scratch folder $scratch, which holds a folder without search permission, is still there"
  case ${scratch##*/} in tmp.??????????) { chmod -R u+rwX "$scratch" && rm -rf -- "$scratch"; } || true ;; esac
fi
end stop-before-verdict

begin names
printf 'b\n\nc' >"$d/two"
script 'expand_names a "@$1"; pass "names: ${NAMES[*]}"'
run_script "$d/two"
want 0 "PASS: names: a b c"
end names

begin source-missing
mkdir -p "$d/s"
printf '#!/usr/bin/env bash\n%s\npass "loaded"\n' "$SOURCE_LINE" >"$d/s/x.sh"
chmod 755 "$d/s/x.sh"
"$d/s/x.sh" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "COULD NOT RUN: cannot load $d/s/lib/common.sh"
end source-missing

for sig in HUP INT TERM; do
  signal_case "signal-${sig,,}" "$sig"
  want 2 "COULD NOT RUN: x.sh stopped by SIG$sig before reaching a verdict"
  end "signal-${sig,,}"
done

begin subshell-verdict
script '( pass "inside a subshell" ); fail "the script went on after a verdict in a subshell"'
run_script
want 2 "COULD NOT RUN: verdict in a subshell or a pipeline, which cannot end x.sh: PASS: inside a subshell"
! grep -qF "went on" "$d/out" || wrong+="; the script went on"
end subshell-verdict

begin pipeline-verdict
script 'pass "inside a pipeline" | cat; fail "the script went on after a verdict in a pipeline"'
run_script
want 2 "COULD NOT RUN: verdict in a subshell or a pipeline, which cannot end x.sh: PASS: inside a pipeline"
! grep -qF "went on" "$d/out" || wrong+="; the script went on"
end pipeline-verdict

cond_case() {  # NAME VERDICT WORD: VERDICT given inside a condition, where set -e does not see its subshell's status
  begin "$1"
  if ignored USR1; then could_not_run "case $1: SIGUSR1 is ignored in this shell, so the script under test cannot trap it"; fi
  script "if v=\$($2 \"inside a condition\"); then echo \"went on: then\"; else echo \"went on: else\"; fi; fail \"the script went on after a verdict in a condition\""
  run_script
  want 2 "COULD NOT RUN: x.sh stopped: a verdict was given in a subshell or a pipeline"
  grep -qF "which cannot end x.sh: $3: inside a condition" "$d/out" || wrong+="; no refusal naming $3"
  ! grep -qF "went on" "$d/out" || wrong+="; the script went on"
  end "$1"
}
cond_case cond-pass pass PASS
cond_case cond-fail fail FAIL
cond_case cond-cnr could_not_run "COULD NOT RUN"

begin late-verdict
if ignored USR1; then could_not_run "case late-verdict: SIGUSR1 is ignored in this shell, so the script under test cannot trap it"; fi
# In x.sh a function chmod stands in for the chmod that the exit trap runs before it removes the scratch folder: it lets
# the background job give its verdict while the exit trap runs, and waits for that job.
script 'make_workdir; echo "$WORK" >"$1"
( for i in $(seq 100); do if [ -e "$WORK/cleaning" ]; then pass "late, in the background"; fi; sleep 0.05; done; echo "the exit trap did not start within 5 s" ) &
bg=$!
chmod() { : >"$WORK/cleaning"; wait "$bg"; command chmod "$@"; }
pass "the main verdict"'
run_script "$d/work"
want 2 "COULD NOT RUN: x.sh stopped: a verdict was given in a subshell or a pipeline"
grep -qF "which cannot end x.sh: PASS: late, in the background" "$d/out" || wrong+="; no refusal of the late verdict"
scratch=$(cat "$d/work" 2>/dev/null) || true
if [ -z "$scratch" ]; then
  wrong+="; the script did not say where its scratch folder was"
elif [ -e "$scratch" ]; then
  wrong+="; its scratch folder $scratch is still there"
  case ${scratch##*/} in tmp.??????????) rm -rf -- "$scratch" ;; esac
fi
end late-verdict

begin usr1-ignored
script 'pass "loaded"'
bash -c 'trap "" USR1; exec "$1"' _ "$d/x.sh" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "COULD NOT RUN: SIGUSR1 is ignored in this shell, so a verdict given in a subshell could not stop x.sh"
end usr1-ignored

begin trap-first
mkdir -p "$d/lib"
sed 's/^set -euo pipefail$/&\nexit 1 # planted/' "$CM" >"$d/lib/common.sh"
[ "$(grep -c '^exit 1 # planted$' "$d/lib/common.sh")" = 1 ] || could_not_run "case trap-first: the exit was not planted"
printf '#!/usr/bin/env bash\n%s\npass "loaded"\n' "$SOURCE_LINE" >"$d/x.sh"
chmod 755 "$d/x.sh"
"$d/x.sh" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "COULD NOT RUN: x.sh stopped before reaching a verdict (status 1)"
end trap-first

begin folder-unknown
bash -c 'source "$1" || exit 3; pass "loaded"' "$d/missing/x.sh" "$CM" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "COULD NOT RUN: cannot find the folder of $d/missing/x.sh"
end folder-unknown

begin root-unknown
mkdir -p "$d/top/a/lib"
cp "$CM" "$d/top/a/lib/common.sh"
printf '#!/usr/bin/env bash\n%s\npass "loaded"\n' "$SOURCE_LINE" >"$d/top/a/x.sh"
chmod 755 "$d/top/a/x.sh"
# The root, two folders above lib/, made unsearchable: the script, started from its own folder, still loads common.sh.
(cd "$d/top/a" && chmod 600 "$d/top" && ./x.sh) >"$d/out" 2>&1 </dev/null || st=$?
chmod 755 "$d/top"
show
want 2 "COULD NOT RUN: cannot find the root of the repository from ./lib/common.sh"
end root-unknown

begin source-lint
if [ "$src" = worktree ]; then
  find "$REPO_ROOT/scripts" -maxdepth 1 -type f -name '*.sh' -printf '%f\n' | sort >"$d/list"
else
  git -C "$REPO_ROOT" ls-tree --name-only "${src}:scripts/" | grep '\.sh$' >"$d/list" || true
fi
n=0
while IFS= read -r f; do
  if [ "$src" = worktree ]; then cp "$REPO_ROOT/scripts/$f" "$d/f"; else git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$d/f"; fi
  grep -q '^source .*lib/common\.sh' "$d/f" || continue
  n=$((n + 1))
  if grep '^source .*lib/common\.sh' "$d/f" | grep -qvxF -- "$SOURCE_LINE"; then
    echo "    $f: $(grep -m1 '^source .*lib/common\.sh' "$d/f")"
    wrong+="; $f sources lib/common.sh without the checked line"
  else
    echo "    $f: checked"
  fi
done <"$d/list"
[ "$n" -gt 0 ] || could_not_run "case source-lint: no script of scripts/ at $src sources lib/common.sh"
end source-lint

begin empty-names
script 'expand_names; pass "expand_names gave ${#NAMES[@]} names"'
run_script
want 2 "COULD NOT RUN: no name given"
end empty-names

begin empty-names-file
printf '\n\n' >"$d/empty"
script 'expand_names "@$1"; pass "expand_names gave ${#NAMES[@]} names"'
run_script "$d/empty"
want 2 "COULD NOT RUN: no name given"
end empty-names-file

if [ "${#problems[@]}" -eq 0 ]; then pass "$cases cases as expected for run-check.sh and common.sh at $src"; fi
fail "${#problems[@]} of $cases cases not as expected for run-check.sh and common.sh at $src: ${problems[*]}"
