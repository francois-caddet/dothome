#!/usr/bin/env bash
# Test claude-code.nix's assertions (the user's decisions of 2026-12-16): nothing through programs.claude-code that
# Claude Code would load or run, other than the plugins of claude-code/plugins.nix through decision 8's check. The test
# set is scripts/test-claude-code-assertions.nix, which evaluates the home configurations through claude-code.nix
# itself.
# - The home configurations build as declared (their activation packages), fcaddet and f_caddet, so no assertion
#   refuses what dothome declares. The NixOS system, outside this repository, is built by the plan's build checks.
# - Each plant, fcaddet with one module added, fails at evaluation with home-manager's "Failed assertions:" list holding
#   exactly one message: its assertion's, which starts with the plant's `starts` and holds each of its `holds`.
#   Nothing else fails: a plant that fails another assertion too, or fails without that list (a type error, for
#   example), is WRONG.
# The plants are small: each changes a few small derivations of fcaddet. When an assertion is missing, its plant builds
# (the plan's TEMPORARY mutations rely on this).
# Usage: test-claude-code-assertions.sh (no argument). PASS names the plants refused; FAIL counts the problems and
# repeats their WRONG lines, joined with "; ". It builds home-manager configurations: run it through heavy-job
# (--uses cpu).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-claude-code-assertions.sh (no argument)"
[ -f "$REPO_ROOT/claude-code.nix" ] || could_not_run "$REPO_ROOT/claude-code.nix does not exist"
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
need_jq
make_workdir
set_expr="(import $REPO_ROOT/scripts/test-claude-code-assertions.nix { repo = \"$REPO_ROOT\"; })"
IDX=$WORK/index.json
# The test set's sizes: the home configurations flake.nix declares, and one plant per assertion, two for the plugins
# assertion (its attribute set and list forms). The guards and the messages below use them.
expected_configurations="f_caddet fcaddet" expected_plants=17

# The index evaluates first: an evaluation error there is COULD NOT RUN, never a verdict.
nix eval --impure --json --expr "$set_expr.index" >"$IDX" 2>"$WORK/eval.log" \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set does not evaluate"; }
jq -r '.configurations[]' "$IDX" >"$WORK/configurations" || could_not_run "cannot read the configurations from the index"
mapfile -t configurations <"$WORK/configurations"
[ "${configurations[*]}" = "$expected_configurations" ] \
  || could_not_run "the home configurations are '${configurations[*]}', not '$expected_configurations'"
jq -r '.plants | keys[]' "$IDX" >"$WORK/plants" || could_not_run "cannot read the plants from the index"
mapfile -t plants <"$WORK/plants"
[ "${#plants[@]}" -eq "$expected_plants" ] || could_not_run "the test set has ${#plants[@]} plants, not $expected_plants"

problems=()
wrong() { echo "WRONG: $*"; problems+=("$*"); }
# failed LOG OUT: the messages of the last "Failed assertions:" list in LOG, one per line in OUT, without their "- ".
# nix prints the thrown text indented, one line per assertion.
failed() {
  awk '{ t = $0; sub(/^[ \t]+/, "", t) }
    t == "Failed assertions:" { n = 0; inb = 1; next }
    inb && substr(t, 1, 2) == "- " { m[++n] = substr(t, 3); next }
    { inb = 0 }
    END { for (i = 1; i <= n; i++) print m[i] }' "$1" >"$2" || could_not_run "awk could not read $1"
}

# The configurations as declared.
for c in "${configurations[@]}"; do
  if nix build --no-link --print-out-paths --impure --expr "$set_expr.configurations.$c.activationPackage" >"$WORK/$c.out" 2>"$WORK/$c.log"; then
    echo "ok: $c builds as declared: $(cat "$WORK/$c.out")"
  else
    failed "$WORK/$c.log" "$WORK/$c.failed"
    if [ -s "$WORK/$c.failed" ]; then sed 's/^/    - /' "$WORK/$c.failed"; else tail -n 20 "$WORK/$c.log" | sed 's/^/    /'; fi
    wrong "$c does not build as declared"
  fi
done

refused=()
for p in "${plants[@]}"; do
  starts=$(jq -r --arg p "$p" '.plants[$p].starts' "$IDX") || could_not_run "cannot read starts for $p from the index"
  jq -r --arg p "$p" '.plants[$p].holds[]' "$IDX" >"$WORK/holds" || could_not_run "cannot read holds for $p from the index"
  mapfile -t holds <"$WORK/holds"
  if nix build --no-link --print-out-paths --impure --expr "$set_expr.plants.$p.activationPackage" >"$WORK/$p.out" 2>"$WORK/$p.log"; then
    echo "    built: $(cat "$WORK/$p.out")"
    wrong "plants.$p builds: no assertion refused it"
    continue
  fi
  failed "$WORK/$p.log" "$WORK/$p.failed"
  n=$(wc -l <"$WORK/$p.failed")
  sed 's/^/    - /' "$WORK/$p.failed"
  if [ "$n" -eq 0 ]; then
    tail -n 20 "$WORK/$p.log" | sed 's/^/    /'
    wrong "plants.$p fails, but not with a failed assertion"
    continue
  fi
  if [ "$n" -ne 1 ]; then wrong "plants.$p fails $n assertions, not one"; continue; fi
  msg=$(cat "$WORK/$p.failed")
  issues=()
  case $msg in "$starts"*) ;; *) issues+=("its message does not start with \"$starts\"") ;; esac
  for h in "${holds[@]}"; do
    case $msg in *"$h"*) ;; *) issues+=("its message does not hold \"$h\"") ;; esac
  done
  if [ "${#issues[@]}" -eq 0 ]; then
    echo "ok: plants.$p refused by its assertion alone"
    refused+=("$p")
  else
    for i in "${issues[@]}"; do wrong "plants.$p: $i"; done
  fi
done

if [ "${#problems[@]}" -eq 0 ]; then
  [ "${#refused[@]}" -eq "$expected_plants" ] \
    || could_not_run "no problem found, yet ${#refused[@]} of $expected_plants plants were checked"
  pass "fcaddet and f_caddet build as declared, and the $expected_plants plants are each refused by their own assertion alone (${refused[*]})"
fi
all=""
for i in "${problems[@]}"; do all+="${all:+; }$i"; done
fail "${#problems[@]} problem(s) with claude-code.nix's assertions: $all"
