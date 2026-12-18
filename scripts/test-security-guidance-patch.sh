#!/usr/bin/env bash
# Test claude-code/security-guidance.nix (design decision 12). For each prompt hook choice (keep, drop, 7 seconds), the
# patched plugin must differ from upstream in exactly the five files the patch writes, hold the new findings texts and
# none of the old ones as its own Python loads them, and run every hook under the Nix Python with the end-of-turn
# review off and SG_AGENTIC_CLI_PATH set. The "keep" copy must also find the SDK without installing anything, and stop
# its Stop hook at its own switch. Thirteen planted upstream changes must be refused at build time, and two wrong
# choices at evaluation time, each with the guard's whole message.
# The test set is scripts/test-security-guidance-patch.nix. Its spec lists the copies with their choices, the plants
# with their messages and the wrong choices; a spec of another size than 3, 13 and 2 is COULD NOT RUN. Each plant is
# built first: its builder fails when its change cannot be made, which is COULD NOT RUN, so that a refusal comes from
# the change. A build or an evaluation that fails without the guard's message is WRONG only while nix still evaluates
# the test set's upstream path, as it did at the start; otherwise the failure is nix's: COULD NOT RUN. The output of
# each check-security-guidance.sh run is shown, indented, under its ok or WRONG line. PASS needs every part seen to its
# end: 11 checks passed, 13 plants and 2 wrong choices refused (COULD NOT RUN otherwise). Builds run with -L, so that
# a build's log holds all its lines, the guard's message among them, whatever nix's log-lines setting.
# Usage: test-security-guidance-patch.sh (no argument). It builds small derivations and runs hooks: run it through
# heavy-job (--uses cpu).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-security-guidance-patch.sh (no argument)"
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
impl="$REPO_ROOT/claude-code/security-guidance.nix"
[ -f "$impl" ] || fail "$impl does not exist"
check_script="$REPO_ROOT/scripts/check-security-guidance.sh"
[ -x "$check_script" ] || could_not_run "no $check_script"
need_jq
make_workdir
set_expr="(import $REPO_ROOT/scripts/test-security-guidance-patch.nix { repo = \"$REPO_ROOT\"; })"
# The test set's sizes, and the checks they make (3 for each copy, 2 more for real-keep): the guards and messages
# below use them.
expected_real=3 expected_plants=13 expected_choices=2 expected_checks=11

# The spec, read once: each list as NAME, then CHOICE or MESSAGE, NUL-separated (a message holds quotes).
nix eval --impure --json --expr "$set_expr.spec" >"$WORK/spec.json" 2>"$WORK/eval.log" \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set's spec does not evaluate"; }
reals=() choices=() plants=() messages=() bad=() bad_messages=()
jq --raw-output0 '.real[] | .name, (.choice | tostring)' "$WORK/spec.json" >"$WORK/real0" \
  || could_not_run "cannot read the copies from the spec"
while IFS= read -r -d '' n && IFS= read -r -d '' c; do reals+=("$n"); choices+=("$c"); done <"$WORK/real0"
jq --raw-output0 '.plants[] | .name, .message' "$WORK/spec.json" >"$WORK/plants0" \
  || could_not_run "cannot read the plants from the spec"
while IFS= read -r -d '' n && IFS= read -r -d '' m; do plants+=("$n"); messages+=("$m"); done <"$WORK/plants0"
jq --raw-output0 '.badChoices[] | .name, .message' "$WORK/spec.json" >"$WORK/bad0" \
  || could_not_run "cannot read the wrong choices from the spec"
while IFS= read -r -d '' n && IFS= read -r -d '' m; do bad+=("$n"); bad_messages+=("$m"); done <"$WORK/bad0"
[ "${#reals[@]}" -eq "$expected_real" ] || could_not_run "the test set has ${#reals[@]} copies, not $expected_real"
[ "${#plants[@]}" -eq "$expected_plants" ] \
  || could_not_run "the test set has ${#plants[@]} planted changes, not $expected_plants"
[ "${#bad[@]}" -eq "$expected_choices" ] || could_not_run "the test set has ${#bad[@]} wrong choices, not $expected_choices"

# Everything that must build evaluates first: an evaluation error is COULD NOT RUN, never a build failure read as a
# verdict.
for a in "${reals[@]}" "${plants[@]/#/plant-}"; do
  nix eval --impure --raw --expr "$set_expr.$a.drvPath" >/dev/null 2>"$WORK/eval.log" \
    || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set does not evaluate ($a)"; }
done
upstream=$(nix eval --impure --raw --expr "$set_expr.upstream" 2>"$WORK/eval.log") \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "cannot evaluate the upstream path"; }
claude=$(nix eval --impure --raw --expr "$set_expr.claude" 2>"$WORK/eval.log") \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "cannot evaluate the claude path"; }
build() { nix build -L --impure --no-link --print-out-paths --expr "$set_expr.$1" >"$WORK/$1.out" 2>"$WORK/$1.log"; }
build hookPython || { tail -n 20 "$WORK/hookPython.log" | sed 's/^/    /' >&2; could_not_run "the hook Python does not build"; }
pyenv=$(cat "$WORK/hookPython.out")
echo "upstream: $upstream"
echo "hook Python: $pyenv"
echo "claude: $claude"

# nix_ok WHAT: WHAT, a build or an evaluation that failed without the guard's message, is WRONG only while nix still
# evaluates the test set's upstream path, as it did at the start. When it no longer does, nix itself fails (its store,
# its daemon), and the failure says nothing of the patch: COULD NOT RUN.
nix_ok() {
  nix eval --impure --raw --expr "$set_expr.upstream" >/dev/null 2>"$WORK/nix_ok.log" || {
    sed 's/^/    /' "$WORK/nix_ok.log" >&2
    could_not_run "$1, and nix now fails on the evaluation of the test set's upstream path, which passed at the start: the failure is nix's, not the patch's"
  }
}
# has_message LOG MESSAGE: 0 when LOG holds MESSAGE, 1 when it does not; grep failing to read LOG is COULD NOT RUN.
has_message() {
  local st=0
  grep -qF -- "$2" "$1" || st=$?
  [ "$st" -le 1 ] || could_not_run "grep could not read $1 (status $st)"
  return "$st"
}

problems=0
checks_ok=0
check() {  # WHAT, then the arguments of check-security-guidance.sh; its output follows, indented
  local what=$1 st=0
  shift
  "$check_script" "$@" >"$WORK/check.out" 2>&1 || st=$?
  case $st in
    0) echo "ok: $what"; checks_ok=$((checks_ok + 1)) ;;
    1) echo "WRONG: $what"; problems=$((problems + 1)) ;;
    *) sed 's/^/    /' "$WORK/check.out" >&2; could_not_run "$what: the check could not run (status $st)" ;;
  esac
  sed 's/^/    /' "$WORK/check.out"
}
for i in "${!reals[@]}"; do
  a=${reals[$i]} choice=${choices[$i]}
  if ! build "$a"; then
    nix_ok "the build of $a failed"
    echo "WRONG: $a does not build; last lines:"
    tail -n 20 "$WORK/$a.log" | sed 's/^/    /'
    problems=$((problems + 1))
    continue
  fi
  out=$(cat "$WORK/$a.out")
  check "$a: only the five patched files differ from upstream" changed "$upstream" "$out"
  check "$a: the new findings texts, and hooks.json as upstream's with the prompt hook $choice" texts "$out" "$upstream" "$choice"
  check "$a: every hook runs under the hook Python, with the stop review off" hooks "$out" "$pyenv" "$claude"
  if [ "$a" = real-keep ]; then
    check "$a: ensure_agent_sdk.py finds the SDK and installs nothing" sdk-noop "$out"
    check "$a: the Stop hook stops at its own switch" stop-gate "$out"
  fi
done

# The plants first: a plant that does not build is the test set's problem, not the patch's.
for n in "${plants[@]}"; do
  if ! build "plants.$n"; then
    tail -n 20 "$WORK/plants.$n.log" | sed 's/^/    /' >&2
    could_not_run "the plant $n does not build: its change cannot be made in upstream (last lines above)"
  fi
  echo "planted: $n"
done
refused_ok=0
refused() {  # ATTRIBUTE GUARD_MESSAGE: the build must fail with that message
  if build "$1"; then
    echo "WRONG: $1 built; the patch did not refuse it"
    problems=$((problems + 1))
  elif has_message "$WORK/$1.log" "$2"; then
    echo "ok: $1 refused: $2"
    refused_ok=$((refused_ok + 1))
  else
    nix_ok "the build of $1 failed without the guard's message"
    echo "WRONG: $1 failed without the guard's message ($2); last lines:"
    tail -n 20 "$WORK/$1.log" | sed 's/^/    /'
    problems=$((problems + 1))
  fi
}
eval_ok=0
refused_eval() {  # ATTRIBUTE GUARD_MESSAGE: the evaluation must fail with that message
  if nix eval --impure --raw --expr "$set_expr.$1.drvPath" >/dev/null 2>"$WORK/$1.log"; then
    echo "WRONG: $1 evaluates; the choice was not refused"
    problems=$((problems + 1))
  elif has_message "$WORK/$1.log" "$2"; then
    echo "ok: $1 refused: $2"
    eval_ok=$((eval_ok + 1))
  else
    nix_ok "the evaluation of $1 failed without the guard's message"
    echo "WRONG: $1 failed without the guard's message ($2); last lines:"
    tail -n 20 "$WORK/$1.log" | sed 's/^/    /'
    problems=$((problems + 1))
  fi
}
for i in "${!plants[@]}"; do refused "plant-${plants[$i]}" "${messages[$i]}"; done
for i in "${!bad[@]}"; do refused_eval "bad-choice-${bad[$i]}" "${bad_messages[$i]}"; done

if [ "$problems" -eq 0 ]; then
  [ "$checks_ok" -eq "$expected_checks" ] && [ "$refused_ok" -eq "$expected_plants" ] && [ "$eval_ok" -eq "$expected_choices" ] \
    || could_not_run "no problem found, yet only $checks_ok of $expected_checks checks passed, $refused_ok of $expected_plants planted changes and $eval_ok of $expected_choices wrong choices were refused"
  pass "the security-guidance patch: $expected_real choices built and checked, $expected_plants planted changes and $expected_choices wrong choices refused"
fi
fail "$problems problem(s) with the security-guidance patch"
