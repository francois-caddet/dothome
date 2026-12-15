#!/usr/bin/env bash
# Test claude-code/ralph-loop.nix: it rewrites line 1 of ralph-loop's two scripts to #!/usr/bin/env bash, changes
# nothing else, and refuses to build when a script is missing or its line 1 is not exactly #!/bin/bash.
# The test set is scripts/test-ralph-loop-patch.nix: the locked upstream patched (`real`), and five planted defects.
# Each plant is first checked to hold its defect (COULD NOT RUN if not), so that a refusal comes from that defect.
# It builds small derivations: run it through heavy-job (--uses cpu).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-ralph-loop-patch.sh (no argument)"
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
impl="$REPO_ROOT/claude-code/ralph-loop.nix"
[ -f "$impl" ] || fail "$impl does not exist"
make_workdir
set_expr="(import $REPO_ROOT/scripts/test-ralph-loop-patch.nix { repo = \"$REPO_ROOT\"; })"

# The planted defects, each the attribute plants.NAME of the test set (plant-NAME once patched): the script it changes,
# that script's line 1 once planted (empty: the script is removed), and the message the patch must refuse it with.
plants=(stop-hook-env setup-sh stop-hook-crlf setup-missing stop-hook-missing)
declare -A script line1 message
script[stop-hook-env]=hooks/stop-hook.sh
line1[stop-hook-env]='#!/usr/bin/env bash'
message[stop-hook-env]="ralph-loop: line 1 of hooks/stop-hook.sh is not exactly #!/bin/bash"
script[setup-sh]=scripts/setup-ralph-loop.sh
line1[setup-sh]='#!/bin/sh'
message[setup-sh]="ralph-loop: line 1 of scripts/setup-ralph-loop.sh is not exactly #!/bin/bash"
script[stop-hook-crlf]=hooks/stop-hook.sh
line1[stop-hook-crlf]=$'#!/bin/bash\r'
message[stop-hook-crlf]="ralph-loop: line 1 of hooks/stop-hook.sh is not exactly #!/bin/bash"
script[setup-missing]=scripts/setup-ralph-loop.sh
line1[setup-missing]=''
message[setup-missing]="ralph-loop: scripts/setup-ralph-loop.sh is missing"
script[stop-hook-missing]=hooks/stop-hook.sh
line1[stop-hook-missing]=''
message[stop-hook-missing]="ralph-loop: hooks/stop-hook.sh is missing"

# Everything evaluates first: an evaluation error is COULD NOT RUN, never a build failure read as a verdict.
for a in real "${plants[@]/#/plant-}"; do
  nix eval --impure --raw --expr "$set_expr.$a.drvPath" >/dev/null 2>"$WORK/eval.log" \
    || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set does not evaluate ($a)"; }
done
upstream=$(nix eval --impure --raw --expr "$set_expr.upstream" 2>"$WORK/eval.log") \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "cannot evaluate the upstream path"; }
[ -d "$upstream" ] || could_not_run "no upstream folder at $upstream"

# build ATTRIBUTE: its output path in $WORK/ATTRIBUTE.out, nix's messages in $WORK/ATTRIBUTE.log.
build() { nix build --impure --no-link --print-out-paths --expr "$set_expr.$1" >"$WORK/$1.out" 2>"$WORK/$1.log"; }

# planted NAME: plants.NAME builds and holds its defect. A plant without it is COULD NOT RUN: the test set is wrong.
planted() {
  local name=$1 f=${script[$1]} want=${line1[$1]} p first s
  if ! build "plants.$name"; then
    tail -n 20 "$WORK/plants.$name.log" | sed 's/^/    /' >&2
    could_not_run "the plant $name does not build"
  fi
  p=$(cat "$WORK/plants.$name.out")
  [ -d "$p" ] || could_not_run "the plant $name built no folder (got: $p)"
  if [ -z "$want" ]; then
    if [ -e "$p/$f" ] || [ -L "$p/$f" ]; then could_not_run "the plant $name still has $f"; fi
    echo "planted: $name, without $f"
    return 0
  fi
  [ -f "$p/$f" ] || could_not_run "the plant $name has no $f"
  first=$(head -n 1 "$p/$f")
  [ "$first" = "$want" ] || could_not_run "the plant $name: line 1 of $f is $(printf '%q' "$first"), not $(printf '%q' "$want")"
  tail -n +2 "$p/$f" >"$WORK/plant-tail" || could_not_run "tail could not read $p/$f"
  tail -n +2 "$upstream/$f" >"$WORK/upstream-tail" || could_not_run "tail could not read $upstream/$f"
  s=0
  cmp -s -- "$WORK/plant-tail" "$WORK/upstream-tail" || s=$?
  case $s in
    0) ;;
    1) could_not_run "the plant $name: after line 1, $f differs from upstream" ;;
    *) could_not_run "cmp could not compare the plant $name's $f with upstream (status $s)" ;;
  esac
  echo "planted: $name, line 1 of $f is $(printf '%q' "$want")"
}
for n in "${plants[@]}"; do planted "$n"; done

problems=0
if build real; then
  status=0
  "$REPO_ROOT/scripts/compare-plugins.sh" tree "$(cat "$WORK/real.out")" "$upstream" \
    --patched hooks/stop-hook.sh "$upstream/hooks/stop-hook.sh" \
    --patched scripts/setup-ralph-loop.sh "$upstream/scripts/setup-ralph-loop.sh" >"$WORK/compare.out" 2>&1 || status=$?
  sed 's/^/    /' "$WORK/compare.out"
  case $status in
    0) echo "ok: real builds, and differs from upstream only by line 1 of the two scripts" ;;
    1) echo "WRONG: real differs from upstream beyond line 1 of the two scripts"; problems=$((problems + 1)) ;;
    *) could_not_run "compare-plugins.sh could not compare real with upstream" ;;
  esac
else
  echo "WRONG: real does not build; last lines:"
  tail -n 20 "$WORK/real.log" | sed 's/^/    /'
  problems=$((problems + 1))
fi

# refused NAME: plant-NAME fails to build, with the guard's own message for that defect.
refused() {
  local a="plant-$1" m=${message[$1]}
  if build "$a"; then
    echo "WRONG: $a built; the patch did not refuse it"
    problems=$((problems + 1))
  elif grep -qF -- "$m" "$WORK/$a.log"; then
    echo "ok: $a refused: $m"
  else
    echo "WRONG: $a failed without the guard's message ($m); last lines:"
    tail -n 20 "$WORK/$a.log" | sed 's/^/    /'
    problems=$((problems + 1))
  fi
}
for n in "${plants[@]}"; do refused "$n"; done

if [ "$problems" -eq 0 ]; then
  pass "the ralph-loop patch rewrites exactly line 1 and refuses the ${#plants[@]} planted defects"
fi
fail "$problems problem(s) with the ralph-loop patch"
