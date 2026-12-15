#!/usr/bin/env bash
# Test the line-1 patch of the three plugin copies (design, decision 8 and fact 17). claude-code/ralph-loop.nix,
# claude-code/plugin-dev.nix and claude-code/huggingface-skills.nix each copy their upstream folder and rewrite line 1
# of their listed files from exactly #!/bin/bash to #!/usr/bin/env bash. Nothing else changes: no other byte, and no
# executable bit (huggingface-skills' file stays not executable). Each copy's derivation is named claude-plugin-NAME.
# Its guard (described in claude-code/line1-patch.nix) refuses each plant, and an empty list of files at evaluation,
# with the message this test checks.
# The test set is scripts/test-plugin-patch.nix: each copy patched from the locked upstream, eleven planted defects,
# and line1-patch.nix given an empty list (only evaluated, never built). Each plant is first checked to hold its
# defect (COULD NOT RUN if not), so that a refusal comes from that defect. A copy whose file does not exist is a WRONG
# line, and its builds are not run.
# Usage: test-plugin-patch.sh (no argument). PASS names the 3 copies and the 11 plants refused; FAIL gives one WRONG
# line per problem. It builds small derivations: run it through heavy-job (--uses cpu).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-plugin-patch.sh (no argument)"
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
need_jq
make_workdir
set_expr="(import $REPO_ROOT/scripts/test-plugin-patch.nix { repo = \"$REPO_ROOT\"; })"
copies=(ralph-loop plugin-dev huggingface-skills)

# The test's data, read once from the test set: each copy's upstream folder and listed files, and the plants.
nix eval --impure --json --expr "$set_expr.spec" >"$WORK/spec.json" 2>"$WORK/eval.log" \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set's spec does not evaluate"; }
declare -A upstream nlisted plant_copy plant_file plant_line1
for c in "${copies[@]}"; do
  upstream[$c]=$(jq -er --arg c "$c" '.upstream[$c]' "$WORK/spec.json") || could_not_run "no upstream folder for $c in the spec"
  [ -d "${upstream[$c]}" ] || could_not_run "no upstream folder at ${upstream[$c]} ($c)"
  jq -er --arg c "$c" '.listed[$c][]' "$WORK/spec.json" >"$WORK/listed-$c" || could_not_run "no listed file for $c in the spec"
  nlisted[$c]=$(wc -l <"$WORK/listed-$c")
done
# The design's fact 17: 2, 10 and 1 files.
[ "${nlisted[ralph-loop]}/${nlisted[plugin-dev]}/${nlisted[huggingface-skills]}" = 2/10/1 ] \
  || could_not_run "the spec lists ${nlisted[ralph-loop]}/${nlisted[plugin-dev]}/${nlisted[huggingface-skills]} files, not 2/10/1"
# Each plant: its name, copy, file and planted line 1 ("" when the file is removed), NUL-separated: a line 1 may end
# with a carriage return.
jq --raw-output0 '.plants | to_entries[] | .key, .value.copy, .value.file, (.value.line1 // "")' "$WORK/spec.json" \
  >"$WORK/plants" || could_not_run "cannot read the plants from the spec"
plants=()
while IFS= read -r -d '' n && IFS= read -r -d '' c && IFS= read -r -d '' f && IFS= read -r -d '' l; do
  plants+=("$n"); plant_copy[$n]=$c; plant_file[$n]=$f; plant_line1[$n]=$l
done <"$WORK/plants"
[ "${#plants[@]}" -eq 11 ] || could_not_run "the spec has ${#plants[@]} plants, not 11"

problems=0
declare -A present
for c in "${copies[@]}"; do
  impl="$REPO_ROOT/claude-code/$c.nix"
  if [ -f "$impl" ]; then
    present[$c]=1
  else
    echo "WRONG: $impl does not exist; the builds of $c are not run"
    problems=$((problems + 1))
  fi
done

# Everything of a present copy evaluates first: an evaluation error is COULD NOT RUN, never a build failure read as a
# verdict.
for c in "${copies[@]}"; do
  [ -n "${present[$c]+set}" ] || continue
  nix eval --impure --raw --expr "$set_expr.real.$c.drvPath" >/dev/null 2>"$WORK/eval.log" \
    || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set does not evaluate (real.$c)"; }
done
for n in "${plants[@]}"; do
  [ -n "${present[${plant_copy[$n]}]+set}" ] || continue
  nix eval --impure --raw --expr "$set_expr.patched.$n.drvPath" >/dev/null 2>"$WORK/eval.log" \
    || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set does not evaluate (patched.$n)"; }
done

# An empty list of files: line1-patch.nix refuses it at evaluation, with its guard's message. Only the name is read,
# so nothing is built, even when the list is accepted.
empty_ok=0
m="planted-empty: the list of files to patch is empty; line1-patch.nix patches at least one file"
if nix eval --impure --raw --expr "$set_expr.empty.name" >"$WORK/empty.out" 2>"$WORK/empty.log"; then
  echo "WRONG: line1-patch.nix accepts an empty list of files (it evaluates to $(cat "$WORK/empty.out"))"
  problems=$((problems + 1))
elif grep -qF -- "error: $m" "$WORK/empty.log"; then
  echo "ok: an empty list of files is refused at evaluation: $m"
  empty_ok=1
else
  echo "WRONG: an empty list of files fails to evaluate without the guard's message ($m); last lines:"
  tail -n 20 "$WORK/empty.log" | sed 's/^/    /'
  problems=$((problems + 1))
fi

# build ATTRIBUTE: its output path in $WORK/ATTRIBUTE.out, nix's messages, the builder's whole log among them (-L),
# in $WORK/ATTRIBUTE.log.
build() { nix build -L --impure --no-link --print-out-paths --expr "$set_expr.$1" >"$WORK/$1.out" 2>"$WORK/$1.log"; }

# planted NAME: plants.NAME builds and holds its defect. A plant without it is COULD NOT RUN: the test set is wrong.
planted() {
  local name=$1 f=${plant_file[$1]} want=${plant_line1[$1]} up=${upstream[${plant_copy[$1]}]} p first s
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
  tail -n +2 "$up/$f" >"$WORK/upstream-tail" || could_not_run "tail could not read $up/$f"
  s=0
  cmp -s -- "$WORK/plant-tail" "$WORK/upstream-tail" || s=$?
  case $s in
    0) ;;
    1) could_not_run "the plant $name: after line 1, $f differs from upstream" ;;
    *) could_not_run "cmp could not compare the plant $name's $f with upstream (status $s)" ;;
  esac
  echo "planted: $name, line 1 of $f is $(printf '%q' "$want")"
}
for n in "${plants[@]}"; do
  if [ -n "${present[${plant_copy[$n]}]+set}" ]; then planted "$n"; fi
done

# real COPY: the copy builds, is named claude-plugin-COPY, and differs from upstream only by line 1 of its listed
# files, each executable bit as upstream's.
copies_ok=0
real() {
  local c=$1 name status f
  local -a args=()
  name=$(nix eval --impure --raw --expr "$set_expr.real.$c.name" 2>"$WORK/eval.log") \
    || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "cannot evaluate the name of real.$c"; }
  if [ "$name" != "claude-plugin-$c" ]; then
    echo "WRONG: real.$c is named $name, not claude-plugin-$c"
    problems=$((problems + 1))
  fi
  if ! build "real.$c"; then
    echo "WRONG: real.$c does not build; last lines:"
    tail -n 20 "$WORK/real.$c.log" | sed 's/^/    /'
    problems=$((problems + 1))
    return 0
  fi
  while IFS= read -r f; do args+=(--patched "$f" "${upstream[$c]}/$f"); done <"$WORK/listed-$c"
  status=0
  "$REPO_ROOT/scripts/compare-plugins.sh" tree "$(cat "$WORK/real.$c.out")" "${upstream[$c]}" "${args[@]}" \
    >"$WORK/compare-$c.out" 2>&1 || status=$?
  sed 's/^/    /' "$WORK/compare-$c.out"
  case $status in
    0)
      echo "ok: real.$c builds, and differs from upstream only by line 1 of its ${nlisted[$c]} listed file(s)"
      if [ "$name" = "claude-plugin-$c" ]; then copies_ok=$((copies_ok + 1)); fi
      ;;
    1) echo "WRONG: real.$c differs from upstream beyond line 1 of its ${nlisted[$c]} listed file(s)"; problems=$((problems + 1)) ;;
    *) could_not_run "compare-plugins.sh could not compare real.$c with upstream" ;;
  esac
}
for c in "${copies[@]}"; do
  if [ -n "${present[$c]+set}" ]; then real "$c"; fi
done

# refused NAME: patched.NAME fails to build, with the guard's own message for that defect.
refused_ok=0
refused=()
refused() {
  local n=$1 a="patched.$1" c=${plant_copy[$1]} f=${plant_file[$1]} m
  if [ -z "${plant_line1[$n]}" ]; then
    m="$c: $f is missing from $(cat "$WORK/plants.$n.out")"
  else
    m="$c: line 1 of $f is not exactly #!/bin/bash (it is: $(printf '%q' "${plant_line1[$n]}"))"
  fi
  if build "$a"; then
    echo "WRONG: $a built; the patch did not refuse it"
    problems=$((problems + 1))
  elif grep -qF -- "$m" "$WORK/$a.log"; then
    echo "ok: $a refused: $m"
    refused_ok=$((refused_ok + 1))
    refused+=("$n")
  else
    echo "WRONG: $a failed without the guard's message ($m); last lines:"
    tail -n 20 "$WORK/$a.log" | sed 's/^/    /'
    problems=$((problems + 1))
  fi
}
for n in "${plants[@]}"; do
  if [ -n "${present[${plant_copy[$n]}]+set}" ]; then refused "$n"; fi
done

if [ "$problems" -eq 0 ]; then
  [ "$copies_ok" -eq 3 ] && [ "$refused_ok" -eq 11 ] && [ "$empty_ok" -eq 1 ] \
    || could_not_run "no problem found, yet $copies_ok of 3 copies, $refused_ok of 11 plants and $empty_ok of 1 empty list were checked"
  pass "the 3 copies (${copies[*]}) are patched at exactly line 1 of their 13 listed files, and the 11 planted defects are refused (${refused[*]})"
fi
fail "$problems problem(s) with the line-1 patch of the three copies"
