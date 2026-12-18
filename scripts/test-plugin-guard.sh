#!/usr/bin/env bash
# The test of plugin-guard, dothome's own plugin (claude-code/plugin-guard and claude-code/plugin-guard.nix), and of
# scripts/check-plugin-list.sh steady: both apply one rule, claude-code/plugin-guard/hooks/rows.jq (the user's decisions
# of 2026-12-16). With the test set of scripts/test-plugin-guard.nix:
# - homeConfigurations.fcaddet declares plugin-guard; it runs the claude that configuration installs, and it is given
#   the names of every plugin that configuration declares, its own included;
# - plugin-guard refuses an empty list of names: its evaluation stops (the assert of claude-code/plugin-guard.nix),
#   while the same evaluation with one name succeeds (the control, without which the check could hold whatever the
#   assert does: COULD NOT RUN when it fails);
# - plugin-guard, as declared and once per case with the case's stand-in for claude (and the case's time limit, names
#   or jq), builds through decision 8's check;
# - the hooks.json plugin-guard as declared was built with holds one hook, the SessionStart command
#   ${CLAUDE_PLUGIN_ROOT}/hooks/session-start (the file this test runs), with a timeout in whole seconds; and the time
#   limit of plugin-guard as declared, a whole number of seconds, at least 1 (timeout reads 0 as no limit at all), with
#   the 1 s that timeout waits before its KILL, ends before that timeout, so that the hook can still say it gave up
#   before Claude Code stops it;
# - the rule refuses the two forms of input no case's list reaches, two JSON values and a list that holds null (rows.jq's
#   head: anything but exactly one list of objects stops jq with an error, never an output), each with its own error,
#   run with the hook's own jq;
# - for each case, the hook, run by its path as Claude Code runs it, with only bash's folder on PATH and nothing else in
#   its environment, under the test's own time limit (hook_limit below): it holds the case's stand-in, ends with status
#   0, writes nothing on stderr, prints nothing when the list is clean and otherwise one line, {"systemMessage": TEXT},
#   TEXT being exactly the case's message; no output of the hook holds PLANTED-SECRET, which the cases put where a
#   warning must not take text from (an error, a path, a project, an MCP server, the stand-in's stderr);
# - check-plugin-list.sh steady, with the same stand-in as `claude` on PATH and the same names, for every case but slow
#   (steady has no time limit), blankNames and jqFails (their names and jq are the hook's alone): PASS for a clean list,
#   FAIL with exactly the case's lines (each after "WRONG: ") otherwise, COULD NOT RUN when the list cannot be read.
# A tool the test runs that fails while it reads, compares or quotes (jq, grep, cmp, head, ln), or while it starts a
# hook (timeout, env: status 125), is COULD NOT RUN, never a verdict; so are an index that does not evaluate, timeout
# missing from PATH, and a bash for the hooks that is not in the store. A failed build of plugin-guard and its cases is
# FAIL, with the tail of its log above it, unless nix then fails to evaluate the index too, which makes it COULD NOT
# RUN: a build that fails for a reason of the machine (a full disk, a download, the daemon) while nix still evaluates
# the index is FAIL, and the log's tail says why. Before the FAIL that counts the problems, the test checks again that
# nix evaluates the index, and that jq and the hook's own jq run; when one no longer does, the outcome is COULD NOT RUN.
# (The FAIL that fcaddet declares no plugin-guard rests on the index just evaluated and read.) What a WRONG line quotes
# (the hook's, steady's or the rule's output, hooks.json) is one JSON string in ASCII (jq -a), so that a line break, a
# control character or a format character in it is escaped, never printed raw.
# Usage: test-plugin-guard.sh (no argument). PASS names the cases; FAIL counts the problems and names each.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-plugin-guard.sh (no argument)"
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
command -v timeout >/dev/null 2>&1 || could_not_run "timeout is not on PATH"
need_jq
make_workdir
SET=$REPO_ROOT/scripts/test-plugin-guard.nix
IDX=$WORK/index.json
# The test set's size, one case per form of list it plants and per guard of the hook it reaches, and the number of its
# cases that run check-plugin-list.sh steady, all but slow, blankNames and jqFails: the guards below and the PASS line
# use them.
expected_cases=23 expected_steady=20
# The test's own limit on each run of a hook, in seconds (timeout's TERM, then its KILL 5 s later): far above the
# hook's own time limit and its 1 s, and above the 5 s after which slow's stand-in prints its list, which a hook whose
# own limit is broken waits for, so that such a hook is judged on what it prints, not stopped.
hook_limit=60

# nix_ok WHAT: WHAT says something of plugin-guard only while nix still evaluates the index, which evaluated at the
# start; when it no longer does (its store, its daemon), WHAT may be nix's doing: COULD NOT RUN.
nix_ok() {
  nix eval --impure --json --file "$SET" --argstr repo "$REPO_ROOT" index >/dev/null 2>"$WORK/nix_ok.log" || {
    tail -n 20 "$WORK/nix_ok.log" | sed 's/^/    /' >&2
    could_not_run "$1, and nix now fails on the index too, which evaluated at the start: that may be nix's doing, not plugin-guard's"
  }
}
# jq_ok: the same for jq, which reads every output the checks below compare, and for the hook's own jq ($hook_jq, set
# from the index before any check can find a problem), which the rule's checks run.
jq_ok() {
  local v
  v=$(jq -nr '"jq still runs"' 2>/dev/null) && [ "$v" = "jq still runs" ] \
    || could_not_run "the checks above found ${#problems[@]} problem(s), and jq no longer runs: they may be jq's doing, not plugin-guard's"
  v=$("$hook_jq" -nr '"jq still runs"' 2>/dev/null) && [ "$v" = "jq still runs" ] \
    || could_not_run "the checks above found ${#problems[@]} problem(s), and the hook's jq, $hook_jq, no longer runs: they may be its doing, not plugin-guard's"
}
# flag KEY: sets flag to the index's KEY, true or false; a jq that fails, or any other value (a missing key reads null),
# is COULD NOT RUN, never a verdict.
flag() {
  flag=$(jq -r --arg k "$1" '.[$k]' "$IDX") || could_not_run "cannot read $1 from the index"
  case $flag in true | false) ;; *) could_not_run "the index's $1 is '$flag', neither true nor false" ;; esac
}
# count FILE TEXT: sets n to the number of lines of FILE that hold TEXT, a fixed string. A grep that fails (status 2,
# FILE unreadable for example) is COULD NOT RUN, never a count.
count() {
  n=$(grep -cF -- "$2" "$1") && return 0
  [ $? -eq 1 ] || could_not_run "grep failed, looking for \"$2\" in $1"
}
# differ A B: true when the two files differ, false when they are the same; a cmp that fails (status 2) is COULD NOT
# RUN, never a difference.
differ() {
  local st=0
  cmp -s -- "$1" "$2" || st=$?
  [ "$st" -le 1 ] || could_not_run "cmp failed on $1 and $2"
  [ "$st" -eq 1 ]
}
# shown FILE BYTES: sets shown to the first BYTES bytes of FILE as one JSON string in ASCII (jq -aRs), so that a line
# break, a control character (C0 or C1) or a format character (U+202E) in what a WRONG line quotes is written as an
# escape, never printed raw.
shown() { shown=$(head -c "$2" -- "$1" | jq -aRs .) || could_not_run "cannot quote the start of $1"; }

# The index evaluates first: an evaluation error there is COULD NOT RUN, never a verdict.
nix eval --impure --json --file "$SET" --argstr repo "$REPO_ROOT" index >"$IDX" 2>"$WORK/eval.log" \
  || { tail -n 20 "$WORK/eval.log" | sed 's/^/    /' >&2; could_not_run "cannot evaluate the index of $SET"; }
flag hasGuard
[ "$flag" = true ] || fail "homeConfigurations.fcaddet declares no plugin plugin-guard"

problems=()
wrong() { echo "WRONG: $*"; problems+=("$*"); }
jq -r '.cases | keys[]' "$IDX" >"$WORK/cases" || could_not_run "cannot read the cases from the index"
mapfile -t cases <"$WORK/cases"
[ "${#cases[@]}" -eq "$expected_cases" ] || could_not_run "the test set has ${#cases[@]} cases, not $expected_cases"
jq -r '.names[]' "$IDX" >"$WORK/names" || could_not_run "cannot read plugin-guard's names from the index"
mapfile -t names <"$WORK/names"
claude=$(jq -r '.claude' "$IDX") && bash_folder=$(jq -r '.bashFolder' "$IDX") && guard_out=$(jq -r '.guardOut' "$IDX") \
  && hook_jq=$(jq -r '.hookJq' "$IDX") || could_not_run "cannot read the index"
flag claudeIsInstalled
[ "$flag" = true ] || wrong "plugin-guard runs $claude, not the claude of fcaddet's programs.claude-code.finalPackage"
flag namesAreDeclared
[ "$flag" = true ] || wrong "plugin-guard's names (${names[*]}) are not the plugins fcaddet declares"
flag oneNameEvaluates
[ "$flag" = true ] \
  || could_not_run "plugin-guard with one name, x, does not evaluate: the test cannot tell whether it refuses no names"
flag refusesNoNames
[ "$flag" = true ] || wrong "plugin-guard evaluates with no names: claude-code/plugin-guard.nix does not refuse an empty list"

# plugin-guard as declared and every case, in one build: each through decision 8's check; with them the bash the hooks
# run with. The links under $WORK (built, built-1, ...) keep what it built in the store while the test runs.
attrs=(guard bash)
for c in "${cases[@]}"; do attrs+=("cases.$c"); done
if ! nix build --out-link "$WORK/built" --impure --file "$SET" --argstr repo "$REPO_ROOT" "${attrs[@]}" 2>"$WORK/build.log"; then
  tail -n 30 "$WORK/build.log" | sed 's/^/    /'
  nix_ok "the build of plugin-guard and its cases failed"
  fail "plugin-guard, as declared or in a case, does not build through decision 8's check (above)"
fi
count "$guard_out/hooks/session-start" "$claude"
[ "$n" -eq 1 ] || wrong "the hook of plugin-guard as declared does not name $claude exactly once"
if [ ! -r "$guard_out/hooks/declared-plugins" ] || differ "$WORK/names" "$guard_out/hooks/declared-plugins"; then
  wrong "the hook's declared-plugins is not the names of the index"
fi
# plugin-guard's time limit is its own value, so a limit that is not a whole number of seconds, at least 1, is a WRONG,
# as a hooks.json timeout that is not whole. A limit of 0 is no limit at all, for timeout reads a duration of 0 as none
# (the hook would wait until Claude Code stops it, without its warning); a negative one is an option timeout does not
# know (status 125, every hook's warning then says so). jq decides, whatever the literal (8.0 is whole): "ok L", L being
# the limit as jq writes a whole number (as T below), or "wrong V", V being the index's value as JSON. No shell test
# reads the limit or the timeout.
limit_check=$(jq -r '.limit | if type == "number" and . == floor and . >= 1 then "ok \(floor)" else "wrong \(tojson)" end' "$IDX") \
  || could_not_run "cannot read plugin-guard's time limit from the index"
limit=null
case $limit_check in
  "ok "*) limit=${limit_check#ok } ;;
  *) wrong "plugin-guard's time limit (${limit_check#wrong }) is not a whole number of seconds, at least 1" ;;
esac
# hooks.json is read once, and jq alone decides, comparing numbers whatever their literal (9.0, 1e1). "not one hook"
# when the file is not exactly one SessionStart command hook that runs the file this test runs, with a timeout in whole
# seconds; otherwise "no limit" when the time limit is refused (its WRONG is above), "ends before T" when the time
# limit, with timeout's 1 s before its KILL, ends before the timeout, and "too short T" when it does not, T being the
# timeout as jq writes a whole number: its digits (10), except for some of magnitude 1e16 or more, which jq writes with
# an exponent (1e+16, -1e+20).
timeout_check=$(jq -r --argjson limit "$limit" '(try .hooks.SessionStart[0].hooks[0].timeout catch null) as $t
  | if (. == {hooks: {SessionStart: [{hooks: [{type: "command", command: "${CLAUDE_PLUGIN_ROOT}/hooks/session-start", timeout: $t}]}]}}
      and ($t | type) == "number" and $t == ($t | floor)) | not then "not one hook"
    elif $limit == null then "no limit"
    elif $limit + 1 < $t then "ends before \($t | floor)"
    else "too short \($t | floor)" end' "$guard_out/hooks/hooks.json") \
  || could_not_run "cannot read the hooks.json of plugin-guard as declared"
case $timeout_check in
  "not one hook")
    shown "$guard_out/hooks/hooks.json" 600
    wrong "the hooks.json of plugin-guard as declared is not one SessionStart command hook that runs \${CLAUDE_PLUGIN_ROOT}/hooks/session-start with a timeout in whole seconds: $shown" ;;
  "ends before "* | "no limit") ;;
  *) wrong "plugin-guard's time limit, $limit s, and timeout's 1 s before its KILL do not end before hooks.json's timeout, ${timeout_check#too short } s" ;;
esac

# The two forms of input no case's list reaches (the cases empty, notJson and notList give no value, what is not JSON,
# and an object): two JSON values, and a list that holds null, which jq would otherwise read as a row with no id. The
# rule plugin-guard as declared was built with, applied as the hook and steady apply it (jq -n, the names as
# arguments), with the hook's own jq, must end with jq's status for an error, 5, print nothing, and give its own error.
# The index names the hook's jq; the hook must name it too, or these checks would run with another jq.
count "$guard_out/hooks/session-start" "$hook_jq"
[ "$n" -ge 1 ] \
  || could_not_run "the hook of plugin-guard as declared does not run $hook_jq, the jq the index names: the rule's checks would not run with the hook's own jq"
rule_refuses() { # WHAT INPUT ERROR
  local st=0 out
  printf '%s\n' "$2" | "$hook_jq" -nr -f "$guard_out/hooks/rows.jq" --args "${names[@]}" >"$WORK/rule.out" 2>"$WORK/rule.err" || st=$?
  count "$WORK/rule.err" "$3"
  if [ "$st" -eq 5 ] && [ ! -s "$WORK/rule.out" ] && [ "$n" -ge 1 ]; then
    echo "ok: the rule refuses $1"
  else
    shown "$WORK/rule.out" 300
    out=$shown
    shown "$WORK/rule.err" 300
    wrong "the rule does not refuse $1 with its own error, \"$3\": status $st, stdout $out, stderr $shown"
  fi
}
rule_refuses "two JSON values" '[] []' "2 JSON values, not one list"
rule_refuses "a list that holds null" '[null]' "not a list of rows"

# The bash the hooks run with: the build above fetched it; without it every hook would end with 127, which is not the
# hooks' doing.
[ -x "$bash_folder/bash" ] || could_not_run "the bash the hooks run with, $bash_folder/bash, is not there"
checked=() steady_ran=()
for c in "${cases[@]}"; do
  jq -r --arg c "$c" '.cases[$c] | .out, .claude, .steady, (.message == null)' "$IDX" >"$WORK/case" \
    && jq -r --arg c "$c" '.cases[$c].lines[]' "$IDX" >"$WORK/$c.lines" \
    || could_not_run "cannot read the case $c from the index"
  { read -r out && read -r stand_in && read -r steady && read -r silent; } <"$WORK/case" \
    || could_not_run "the index's case $c is short"
  hook=$out/hooks/session-start
  # The case's stand-in must have reached the hook, or the hook would run the configuration's claude.
  count "$hook" "$stand_in"
  ns=$n
  count "$hook" "$claude"
  if [ "$ns" -ne 1 ] || [ "$n" -ne 0 ]; then
    wrong "$c: the hook does not run the case's stand-in alone; not run"
    continue
  fi
  issues=()
  if timeout -k 5 "$hook_limit" env -i PATH="$bash_folder" "$hook" >"$WORK/$c.out" 2>"$WORK/$c.err" </dev/null; then
    st=0
  else
    st=$?
  fi
  case $st in
    0) ;;
    124 | 137) issues+=("the hook ended with status $st, which timeout gives when the hook runs past the test's limit of $hook_limit s") ;;
    125) could_not_run "timeout or env could not run the hook of case $c (status 125)" ;;
    *) issues+=("the hook ended with status $st") ;;
  esac
  if [ -s "$WORK/$c.err" ]; then
    shown "$WORK/$c.err" 300
    issues+=("the hook wrote on stderr: $shown")
  fi
  count "$WORK/$c.out" PLANTED-SECRET
  ns=$n
  count "$WORK/$c.err" PLANTED-SECRET
  [ $((ns + n)) -eq 0 ] || issues+=("the hook's output holds PLANTED-SECRET")
  if [ "$silent" = true ]; then
    if [ -s "$WORK/$c.out" ]; then
      shown "$WORK/$c.out" 300
      issues+=("the hook printed on a clean list: $shown")
    fi
  else
    same=$(jq -n --arg c "$c" --slurpfile idx "$IDX" --rawfile got "$WORK/$c.out" \
      '($got | try ([splits("\n")] | map(select(. != "")) | map(fromjson)) catch null) as $v
       | $v == [{systemMessage: $idx[0].cases[$c].message}] and ($got | endswith("\n")) and ($got | split("\n") | length) == 2') \
      || could_not_run "jq could not compare the output of case $c"
    if [ "$same" != true ]; then
      shown "$WORK/$c.out" 600
      issues+=("the hook's output is not one line, {\"systemMessage\": the case's message}: $shown")
    fi
  fi
  # check-plugin-list.sh steady, with the stand-in as claude: the link must lead to it, or steady would run the next
  # claude on PATH.
  case $steady in
    pass) want=0 ;;
    fail) want=1 ;;
    could-not-run) want=2 ;;
    null) ;;
    *) could_not_run "the index's case $c has '$steady' for steady, none of pass, fail, could-not-run and null" ;;
  esac
  if [ "$steady" != null ]; then
    { mkdir -p "$WORK/bin-$c" && ln -s "$stand_in" "$WORK/bin-$c/claude" && [ -x "$WORK/bin-$c/claude" ]; } \
      || could_not_run "cannot put the stand-in of case $c on PATH as claude"
    steady_ran+=("$c")
    if PATH="$WORK/bin-$c:$PATH" "$REPO_ROOT/scripts/check-plugin-list.sh" steady "$WORK/names" >"$WORK/$c.steady" 2>&1; then
      sst=0
    else
      sst=$?
    fi
    if [ "$sst" -ne "$want" ]; then
      tail -n 3 "$WORK/$c.steady" >"$WORK/$c.tail"
      shown "$WORK/$c.tail" 600
      issues+=("check-plugin-list.sh steady ended with status $sst, not $want: $shown")
    fi
    sed -n 's/^WRONG: //p' "$WORK/$c.steady" >"$WORK/$c.wrong"
    if differ "$WORK/$c.wrong" "$WORK/$c.lines"; then
      shown "$WORK/$c.wrong" 600
      issues+=("check-plugin-list.sh steady's WRONG lines are not the case's lines: $shown")
    fi
  fi
  if [ "${#issues[@]}" -eq 0 ]; then
    echo "ok: $c"
    checked+=("$c")
  else
    for i in "${issues[@]}"; do wrong "$c: $i"; done
  fi
done

if [ "${#problems[@]}" -eq 0 ]; then
  [ "${#checked[@]}" -eq "$expected_cases" ] || could_not_run "no problem found, yet ${#checked[@]} of $expected_cases cases were checked"
  [ "${#steady_ran[@]}" -eq "$expected_steady" ] \
    || could_not_run "no problem found, yet check-plugin-list.sh steady ran for ${#steady_ran[@]} of the $expected_cases cases, not $expected_steady"
  pass "plugin-guard is declared as it must be, builds through decision 8's check, and its hook and check-plugin-list.sh steady give what each of the $expected_cases cases must give (${checked[*]})"
fi
nix_ok "the checks above found ${#problems[@]} problem(s)"
jq_ok
all=""
for p in "${problems[@]}"; do all="${all:+$all; }$p"; done
fail "${#problems[@]} problem(s) with plugin-guard: $all"
