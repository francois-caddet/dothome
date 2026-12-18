#!/usr/bin/env bash
# Test decision 8's check (design, decision 8; step 1, item 2): claude-code/check-plugin-programs.sh, run in each
# plugin's build by claude-code/check-plugin-programs.nix. The test set is scripts/test-plugin-programs.nix, which
# builds through the same files as the module.
# - The plugins as the module declares them each build; the build's log holds the check's PASS line; the output
#   equals the tree it checks (compare-plugins.sh tree); the derivation is named claude-plugin-NAME. huggingface-skills
#   is the control of two readings: its .mcp.json (one server, a url, under mcpServers) is read and counted, and its
#   .github/workflows/, which must hold a file (COULD NOT RUN otherwise), is not a case.
#   superpowers is the control of a command hook's shell and powershell keys (the check's rule 6): its command hook
#   with "shell": "bash" and a powershell key, which must be there (COULD NOT RUN otherwise), passes.
# - Each plant fails its build, and the build's log names it with the right kind of line. A finding line is
#   a line of the build's log that starts with "HOST: ", the plant's plugin name; the log is read with nix log, which
#   prints the builder's lines without the prefix that nix build -L puts before them. A finding line is a not-handled
#   line when it holds "not a defect of the plugin", and a break line otherwise. The check's last line starts with
#   FAIL:, so it is never a finding line. A plant expecting no break must have no break line, and one expecting no case
#   not handled no not-handled line; the check must reach its FAIL: verdict, never COULD NOT RUN.
# - A checked derivation keeps the passthru of the derivation it checks (phase 2 reads security-guidance's).
# Each plant's builder checks that the plant holds what it plants: a plant that does not build is COULD NOT RUN.
# Usage: test-plugin-programs.sh (no argument). PASS names the plugins passed and the plants refused; FAIL gives
# one WRONG line per plugin or plant with a problem. It builds small derivations: run it through heavy-job (--uses cpu).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-plugin-programs.sh (no argument)"
for f in check-plugin-programs.sh check-plugin-programs.nix; do
  [ -f "$REPO_ROOT/claude-code/$f" ] || fail "$REPO_ROOT/claude-code/$f does not exist"
done
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
need_jq
make_workdir
set_expr="(import $REPO_ROOT/scripts/test-plugin-programs.nix { repo = \"$REPO_ROOT\"; })"
IDX=$WORK/index.json
# The test set's sizes: the plugins that dothome declares, and the plants. The guards and messages below use them.
expected_plugins=15 expected_plants=65

# Everything evaluates first, in one evaluation: an evaluation error is COULD NOT RUN, never a build failure read as a
# verdict.
nix eval --impure --json --expr "$set_expr.index" >"$IDX" 2>"$WORK/eval.log" \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set does not evaluate"; }
jq -r '.plugins | keys[]' "$IDX" >"$WORK/plugins" || could_not_run "cannot read the plugins from the index"
jq -r '.plants | keys[]' "$IDX" >"$WORK/plants" || could_not_run "cannot read the plants from the index"
mapfile -t plugins <"$WORK/plugins"
mapfile -t plants <"$WORK/plants"
[ "${#plugins[@]}" -eq "$expected_plugins" ] || could_not_run "the test set has ${#plugins[@]} plugins, not $expected_plugins"
[ "${#plants[@]}" -eq "$expected_plants" ] || could_not_run "the test set has ${#plants[@]} plants, not $expected_plants"
# fields KIND NAME FIELD...: the strings of the index for NAME, in the variables named FIELD.
fields() {
  local k=$1 n=$2 f
  shift 2
  jq --raw-output0 --arg k "$k" --arg n "$n" '.[$k][$n][$ARGS.positional[]] | strings' "$IDX" --args "$@" \
    >"$WORK/fields" || could_not_run "cannot read $* for $k $n from the index"
  for f in "$@"; do
    IFS= read -r -d '' "$f" || could_not_run "no $f for $k $n in the index"
  done <"$WORK/fields"
}

problems=0
wrong() { echo "WRONG: $*"; problems=$((problems + 1)); }
# joined: the array ISSUES, joined with "; ".
joined() { local out="" i; for i in "${issues[@]}"; do out+="${out:+; }$i"; done; printf '%s' "$out"; }

passthru=$(jq -r '.passthru' "$IDX") || could_not_run "cannot read the passthru probe from the index"
if [ "$passthru" = kept ]; then
  echo "ok: a checked derivation keeps the passthru of the derivation it checks"
else
  wrong "a checked derivation does not keep the passthru of the derivation it checks (got: $passthru)"
fi

# The plants, built together. Each builder checks that its plant holds what it plants.
if ! nix build -L --impure --no-link --expr "builtins.attrValues $set_expr.plants" >"$WORK/plants.log" 2>&1; then
  tail -n 30 "$WORK/plants.log" | sed 's/^/    /' >&2
  could_not_run "a plant does not build, or does not hold what it plants"
fi
echo "planted: the ${#plants[@]} plants, each holding what it plants"

# The checked derivations, the plugins' and the plants', built together with --keep-going: the plants' must fail, so
# the status is read for each, from whether its output path is valid, and its log from nix log.
nix build -L --impure --no-link --keep-going \
  --expr "builtins.attrValues $set_expr.plugins ++ builtins.attrValues $set_expr.checked" >"$WORK/build.log" 2>&1 || true
# built PATH: 0 when PATH is a valid store path, a build that succeeded; 1 when it is not. A failed build can leave its
# output folder on disk, not valid (measured 2026-12-15), so a folder that exists is not a build that succeeded.
built() {
  local invalid
  invalid=$(nix-store --check-validity --print-invalid "$1" 2>"$WORK/validity.err") || {
    sed 's/^/    /' "$WORK/validity.err" >&2
    could_not_run "cannot tell whether $1 is a valid store path"
  }
  [ -z "$invalid" ]
}
# buildlog DRV FILE: the builder's log of DRV in FILE. None is COULD NOT RUN: the build did not run.
buildlog() {
  nix log "$1" >"$2" 2>"$WORK/nix-log.err" || {
    sed 's/^/    /' "$WORK/nix-log.err" >&2
    tail -n 30 "$WORK/build.log" | sed 's/^/    /' >&2
    could_not_run "no build log for $1; the build did not run"
  }
}
# findings HOST LOG: the finding lines of LOG and the check's verdict, indented, at most 40.
findings() { awk -v p="$1: " '(index($0, p) == 1 || /^(FAIL|PASS|COULD NOT RUN):/) && ++n <= 40 { print "    " $0 }' "$2"; }

passed=()
for n in "${plugins[@]}"; do
  issues=()
  fields plugins "$n" name drvPath output source
  [ "$name" = "claude-plugin-$n" ] || issues+=("it is named $name, not claude-plugin-$n")
  if ! built "$output"; then
    issues+=("it does not build")
    if nix log "$drvPath" >"$WORK/log-$n" 2>/dev/null; then findings "$n" "$WORK/log-$n"; fi
  else
    buildlog "$drvPath" "$WORK/log-$n"
    pass_line=$(awk -v p="PASS: $n: decision 8 holds: " 'index($0, p) == 1' "$WORK/log-$n")
    if [ -z "$pass_line" ]; then
      issues+=("its build's log has no line starting \"PASS: $n: decision 8 holds: \"")
    else
      echo "    $pass_line"
    fi
    if [ "$n" = huggingface-skills ]; then
      [ -n "$(find "$output/.github/workflows" -type f -print -quit 2>/dev/null)" ] \
        || could_not_run "huggingface-skills' .github/workflows/ holds no file: it no longer tests that a workflows/ folder elsewhere than the root is not a case"
      case $pass_line in
        *" 1 MCP server(s) (0 with a command),"*) ;;
        *) issues+=("its PASS line does not count its one MCP server, a url (\" 1 MCP server(s) (0 with a command),\")") ;;
      esac
    fi
    if [ "$n" = superpowers ]; then
      # The case of rule 6 and of the powershell key that passes: without it, nothing tests that case.
      sp_keys='[.hooks[]?[]?.hooks[]? | select(type == "object" and .type == "command" and .shell == "bash" and has("powershell"))] | length > 0'
      jq -e "$sp_keys" "$output/hooks/hooks.json" >/dev/null 2>&1 \
        || could_not_run "superpowers' hooks/hooks.json has no command hook with \"shell\": \"bash\" and a powershell key: it no longer tests the case of these keys that passes"
      echo "    control: superpowers has a command hook with \"shell\": \"bash\" and a powershell key"
    fi
    status=0
    "$REPO_ROOT/scripts/compare-plugins.sh" tree "$output" "$source" >"$WORK/compare-$n" 2>&1 || status=$?
    case $status in
      0) ;;
      1) sed 's/^/    /' "$WORK/compare-$n"; issues+=("its output differs from the tree it checks, $source") ;;
      *) sed 's/^/    /' "$WORK/compare-$n" >&2; could_not_run "compare-plugins.sh could not compare plugins.$n with $source" ;;
    esac
  fi
  if [ "${#issues[@]}" -eq 0 ]; then
    echo "ok: plugins.$n passes decision 8's check, and its output is the tree it checked"
    passed+=("$n")
  else
    wrong "plugins.$n: $(joined)"
  fi
done

# The reading of one plant's log, by the rule above: one problem per output line.
# shellcheck disable=SC2016
read_plant='
  $idx[0].plants[$p] as $s
  | ($log | split("\n")) as $lines
  | ($s.host + ": ") as $pre
  | [$lines[] | select(startswith($pre))] as $f
  | [$f[] | select(contains("not a defect of the plugin"))] as $nh
  | [$f[] | select(contains("not a defect of the plugin") | not)] as $br
  | def names($set; $e): any($set[]; startswith($pre + $e.where) and (. as $l | all($e.needles[]; . as $x | $l | contains($x))));
    ($s.breaks[] | select(names($br; .) | not) | "no break line starts with \"\($pre + .where)\" and holds \(.needles | tojson)"),
    ($s.notHandled[] | select(names($nh; .) | not) | "no not-handled line starts with \"\($pre + .where)\" and holds \(.needles | tojson)"),
    (if ($s.breaks | length) == 0 and ($br | length) > 0 then "a break line: \($br[0])" else empty end),
    (if ($s.notHandled | length) == 0 and ($nh | length) > 0 then "a not-handled line: \($nh[0])" else empty end),
    (if any($lines[]; startswith("FAIL: ")) then empty else "no FAIL: line from the check" end),
    (if any($lines[]; startswith("COULD NOT RUN")) then "the check could not run" else empty end)
'
refused=()
for p in "${plants[@]}"; do
  issues=()
  fields plants "$p" host name drvPath output
  [ "$name" = "claude-plugin-$host" ] || issues+=("it is named $name, not claude-plugin-$host")
  if built "$output"; then
    issues+=("it built; the check did not refuse it")
  else
    buildlog "$drvPath" "$WORK/log-$p"
    findings "$host" "$WORK/log-$p"
    jq -rn --rawfile log "$WORK/log-$p" --arg p "$p" --slurpfile idx "$IDX" "$read_plant" >"$WORK/issues-$p" \
      || could_not_run "jq could not read the log of checked.$p"
    while IFS= read -r i; do issues+=("$i"); done <"$WORK/issues-$p"
  fi
  if [ "${#issues[@]}" -eq 0 ]; then
    echo "ok: checked.$p (on $host) refused, named with its kind of line"
    refused+=("$p")
  else
    wrong "checked.$p (on $host): $(joined)"
  fi
done

if [ "$problems" -eq 0 ]; then
  [ "${#passed[@]}" -eq "$expected_plugins" ] && [ "${#refused[@]}" -eq "$expected_plants" ] \
    || could_not_run "no problem found, yet ${#passed[@]} of $expected_plugins plugins and ${#refused[@]} of $expected_plants plants were checked"
  pass "the $expected_plugins plugins pass decision 8's check (${passed[*]}), and the $expected_plants plants are refused, each named with its kind of line (${refused[*]})"
fi
fail "$problems problem(s) with decision 8's check"
