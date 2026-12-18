#!/usr/bin/env bash
# The checks of security-guidance as dothome builds it (spec step 2, items 3 and 5; design decision 12). None of them
# calls a model. Hook runs get a scratch HOME and state folder. The sdk-noop and stop-gate runs are kept off the network
# with unshare -cn: a network namespace of their own, whose loopback is down, entered as the user's own uid (-c), so
# that the hook has no more rights than the user; with -r it would be root there, able to write into any folder of the
# user's, even one of mode 555.
#   check-security-guidance.sh changed UPSTREAM PLUGIN
#     PLUGIN differs from UPSTREAM in exactly the five files the patch writes (hooks/hooks.json, hooks/llm.py,
#     hooks/review_api.py, hooks/security_reminder_hook.py, hooks/sg-python.sh); no file is added or removed.
#   check-security-guidance.sh texts PLUGIN [UPSTREAM CHOICE]
#     The findings texts as PLUGIN's own Python loads them (scripts/lib/sg-texts.py, run through PLUGIN's
#     hooks/sg-python.sh): the new text of decision 12 everywhere, none of the old ones. With UPSTREAM and CHOICE,
#     hooks/hooks.json must also be UPSTREAM's with only those texts changed and the prompt hook CHOICE (keep, drop, or
#     a whole number of seconds above 0, as Task 8 records it: digits 0 to 9, no leading 0; else COULD NOT RUN).
#   check-security-guidance.sh hooks PLUGIN PYTHON_ENV CLAUDE
#     Every hook command of PLUGIN's hooks/hooks.json, run as Claude Code runs it, reaches PYTHON_ENV's python3 with
#     ENABLE_STOP_REVIEW=0, SG_AGENTIC_CLI_PATH=CLAUDE, no PYTHONPATH and no .pth run from NIX_PYTHONPATH, and
#     claude_agent_sdk imports there, although PATH starts with planted python3.13 ... python3 and python, PYTHONPATH
#     holds a planted claude_agent_sdk, and NIX_PYTHONPATH a folder whose .pth leaves a mark (nixpkgs' Pythons add each
#     NIX_PYTHONPATH folder as a site folder, so its .pth files run). The commands run PLUGIN's launcher on a probe that
#     stands in for each hook script. Positive controls: PYTHON_ENV's python3 itself, with that PYTHONPATH, must fail
#     with the planted error, and with that NIX_PYTHONPATH must show the mark; otherwise COULD NOT RUN.
#   check-security-guidance.sh sdk-noop PLUGIN
#     hooks/ensure_agent_sdk.py, run through PLUGIN's launcher with a scratch data folder and no network, reports
#     outcome 0 (NOOP_SYSTEM: the SDK imports, nothing to install) and leaves no agent-sdk-* entry in its scratch folder
#     (the data folder, HOME and the hook's working folder).
#   check-security-guidance.sh stop-gate PLUGIN
#     PLUGIN's Stop hook, in a scratch repository, reports skip reason 50: the end-of-turn review is off by its own
#     switch, and the hook starts no SDK install. The dummy key gets the hook past the no-credentials exit (skip reason
#     3), which comes before the switch; the absent network and the closed API port are for safety only. Upstream's
#     hook goes on past the switch. With a key, the hook also calls the SDK bootstrap before its switch (plan, fact 10):
#     where claude_agent_sdk does not import, that writes .sdk_bootstrap_spawned in the state folder and starts
#     ensure_agent_sdk.py, which would build a virtualenv. So the run gets a stand-in claude_agent_sdk (an empty package
#     on PYTHONPATH), which the patched launcher unsets with every PYTHON* variable, and FAIL when that file, or an
#     agent-sdk-* entry, appears anywhere in the run's scratch folder (the state folder, HOME, the working folder).
#   check-security-guidance.sh installs ROOT...
#     No agent-sdk-* entry anywhere under the ROOTs (searched recursively; a ROOT that is a symbolic link is followed,
#     the links below it are not). A ROOT that does not exist is reported; when none exists, nothing was searched:
#     COULD NOT RUN.
#   check-security-guidance.sh first-session DIR ROOT...
#     The first session after the switch ran both install paths, and spawned no install. DIR holds start (touched just
#     before the session), debug.txt (claude --debug-file) and sg-log.txt (SECURITY_GUIDANCE_DEBUG_LOG). PASS when
#     the hook results of debug.txt (lib/hook-metrics.py) hold the end of the SessionStart hook ensure_agent_sdk.py
#     (a SessionStart result whose metrics hold sdk_bootstrap) with outcome 0 (NOOP_SYSTEM), sg-log.txt shows the
#     PostToolUse hook run for a Write, and no .sdk_bootstrap_spawned under the ROOTs is newer than start. The
#     PostToolUse hook touches that file before it starts an install when a review is known to run
#     (security_reminder_hook.py at 03ee161f, lines 3865 to 3878); when that is not known, it counts the ask in the
#     session's state instead and touches no file, a start this check does not see. Without the evidence of either
#     hook: COULD NOT RUN, which also names the entries whose metrics cannot be read (hidden, cut or dropped by the
#     log, or in a debug.1.txt left by a rotation), if any. A ROOT that does not exist is reported; when none exists,
#     no .sdk_bootstrap_spawned can be looked for: COULD NOT RUN.
#   check-security-guidance.sh configured FLAKE_ATTR CHOICE
#     FLAKE_ATTR (a programs.claude-code.plugins.security-guidance) evaluates to the derivation of
#     claude-code/security-guidance.nix, with its prompt hook set to CHOICE. Its name is not enough to tell: phase 1's
#     check around the upstream folder is named the same. The patched derivation is the one whose passthru has
#     hookPython, claude and promptHook; a value without one of them is a FAIL. Nothing is built.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

BASE_PATH="/etc/profiles/per-user/$(id -un)/bin:/run/current-system/sw/bin"
problems=0
ok() { echo "ok: $*"; }
bad() { echo "WRONG: $*"; problems=$((problems + 1)); }
# show PREFIX: the lines of stdin, each after PREFIX, every control character written "?", a UTF-8 C1 control (c2 80
# to c2 9f) too, so that what a hook, a plugin or a tool prints never reaches the screen or a log raw. one TEXT: TEXT
# the same way on one line, a new line in it written "?" too (a file name).
show() { LC_ALL=C sed -e 's/[[:cntrl:]]/?/g' -e 's/\xc2[\x80-\x9f]/?/g' -e "s/^/$1/"; }
one() { printf '%s' "$1" | LC_ALL=C tr '[:cntrl:]' '?' | LC_ALL=C sed -e 's/\xc2[\x80-\x9f]/?/g'; }
# read_choice CHOICE: sets CHOICE_JSON to the prompt hook CHOICE as JSON ("keep", "drop" or the number of seconds), or
# ends in COULD NOT RUN. The digits are listed, not given as a range: in a UTF-8 locale, with globasciiranges off, a
# range goes by collation and takes other digits too (the superscript two); and Python's int() reads the Arabic-Indic
# ones.
read_choice() {
  case $1 in
    keep|drop) CHOICE_JSON="\"$1\"" ;;
    ''|0*|*[!0123456789]*) could_not_run "CHOICE is keep, drop or a whole number of seconds above 0 (digits 0 to 9, no leading 0), not '$(one "$1")'" ;;
    *) CHOICE_JSON=$1 ;;
  esac
}

cmd_changed() {
  [ $# -eq 2 ] || could_not_run "usage: check-security-guidance.sh changed UPSTREAM PLUGIN"
  local up=$1 pl=$2 st=0 line f
  local -a want=(hooks/hooks.json hooks/llm.py hooks/review_api.py hooks/security_reminder_hook.py hooks/sg-python.sh)
  local -A seen=()
  [ -d "$up/hooks" ] || could_not_run "no folder $up/hooks"
  [ -d "$pl/hooks" ] || could_not_run "no folder $pl/hooks"
  make_workdir
  diff -rq -- "$up" "$pl" >"$WORK/diff" 2>"$WORK/diff.err" || st=$?
  [ "$st" -le 1 ] || { show "    " <"$WORK/diff.err" >&2; could_not_run "diff could not compare $up and $pl (status $st)"; }
  while IFS= read -r line; do
    case $line in
      "Files $up/"*" and $pl/"*" differ")
        f=${line#"Files $up/"}
        f=${f%% and *}
        seen[$f]=1 ;;
      *) bad "$line" ;;
    esac
  done <"$WORK/diff"
  for f in "${want[@]}"; do
    if [ -n "${seen[$f]:-}" ]; then
      ok "$f differs from upstream, as the patch writes it"
      unset "seen[$f]"
    else
      bad "$f is the same as upstream: the patch did not change it"
    fi
  done
  for f in "${!seen[@]}"; do bad "$f differs from upstream, and the patch does not write it"; done
  if [ "$problems" -eq 0 ]; then pass "$pl differs from $up in exactly the ${#want[@]} files the patch writes"; fi
  fail "$problems difference(s) between $up and $pl are not the patch's"
}

cmd_texts() {
  [ $# -eq 1 ] || [ $# -eq 3 ] || could_not_run "usage: check-security-guidance.sh texts PLUGIN [UPSTREAM CHOICE]"
  local pl=$1 st=0 last
  shift
  if [ $# -eq 2 ]; then read_choice "$2"; fi
  [ -r "$pl/hooks/sg-python.sh" ] || could_not_run "no $pl/hooks/sg-python.sh"
  make_workdir
  mkdir "$WORK/home" "$WORK/state"
  env -i PATH="$BASE_PATH" HOME="$WORK/home" SECURITY_WARNINGS_STATE_DIR="$WORK/state" \
    SECURITY_GUIDANCE_DEBUG_LOG="$WORK/log.txt" CLAUDE_PLUGIN_ROOT="$pl" \
    bash "$pl/hooks/sg-python.sh" "$REPO_ROOT/scripts/lib/sg-texts.py" "$pl" "$@" \
    </dev/null >"$WORK/out" 2>"$WORK/err" || st=$?
  show "" <"$WORK/out"
  show "    stderr: " <"$WORK/err"
  last=$(tail -n 1 "$WORK/out")
  case "$st:$last" in
    "0:sg-texts: verdict PASS") pass "the findings texts of $pl are the new ones, as its own Python loads them" ;;
    "1:sg-texts: verdict FAIL") fail "the findings texts of $pl are not all the new ones" ;;
    *) could_not_run "sg-texts.py did not reach a verdict (status $st)" ;;
  esac
}

cmd_hooks() {
  [ $# -eq 3 ] || could_not_run "usage: check-security-guidance.sh hooks PLUGIN PYTHON_ENV CLAUDE"
  local pl=$1 pyenv=$2 claude=$3 real_py want_prefix want cmd p st=0 i=0
  [ -r "$pl/hooks/hooks.json" ] || could_not_run "no $pl/hooks/hooks.json"
  [ -r "$pl/hooks/sg-python.sh" ] || could_not_run "no $pl/hooks/sg-python.sh"
  [ -x "$pyenv/bin/python3" ] || could_not_run "no $pyenv/bin/python3"
  real_py=$(PATH="$BASE_PATH" command -v python3) || could_not_run "no python3 on $BASE_PATH to plant in front of"
  need_jq
  make_workdir
  mkdir -p "$WORK/plant-bin" "$WORK/plant-py/claude_agent_sdk" "$WORK/plant-nix" "$WORK/home" "$WORK/state" \
    "$WORK/probe/hooks"
  # Planted interpreters, first on PATH: each marks that it ran, then runs the base PATH's python3.
  for p in python3.13 python3.12 python3.11 python3.10 python3 python; do
    printf '#!/usr/bin/env bash\nexport SG_PROBE_PLANTED=%s\nexec %q "$@"\n' "$p" "$real_py" >"$WORK/plant-bin/$p"
    chmod 755 "$WORK/plant-bin/$p"
  done
  echo 'raise RuntimeError("planted claude_agent_sdk from PYTHONPATH")' >"$WORK/plant-py/claude_agent_sdk/__init__.py"
  # Positive control: without the launcher, the planted module wins in PYTHON_ENV's python3.
  env -i PATH="$BASE_PATH" PYTHONPATH="$WORK/plant-py" "$pyenv/bin/python3" -c 'import claude_agent_sdk' \
    >"$WORK/control.out" 2>&1 || st=$?
  if [ "$st" -eq 0 ] || ! grep -q -F 'planted claude_agent_sdk from PYTHONPATH' "$WORK/control.out"; then
    show "    " <"$WORK/control.out"
    could_not_run "control: $pyenv/bin/python3 with the planted PYTHONPATH did not fail with the planted error, so this check cannot see a PYTHONPATH that wins"
  fi
  echo "control: $pyenv/bin/python3 with the planted PYTHONPATH fails with the planted error"
  # The same for NIX_PYTHONPATH: its folder's .pth, run, leaves its mark in the environment of the Python that ran it.
  echo 'import os; os.environ["SG_PROBE_NIX_PTH"] = "ran"' >"$WORK/plant-nix/sg-probe.pth"
  st=0
  env -i PATH="$BASE_PATH" NIX_PYTHONPATH="$WORK/plant-nix" "$pyenv/bin/python3" \
    -c 'import os; print("nixpth=" + os.environ.get("SG_PROBE_NIX_PTH", "<not run>"))' \
    >"$WORK/control-nix.out" 2>&1 || st=$?
  if [ "$st" -ne 0 ] || ! grep -q -x -F 'nixpth=ran' "$WORK/control-nix.out"; then
    show "    " <"$WORK/control-nix.out"
    could_not_run "control: $pyenv/bin/python3 with the planted NIX_PYTHONPATH did not run the planted .pth, so this check cannot see a NIX_PYTHONPATH that wins"
  fi
  echo "control: $pyenv/bin/python3 with the planted NIX_PYTHONPATH runs the planted .pth"
  want_prefix=$(env -i PATH="$BASE_PATH" "$pyenv/bin/python3" -c 'import sys; print(sys.prefix)') \
    || could_not_run "cannot run $pyenv/bin/python3"
  if env -i PATH="$BASE_PATH" "$pyenv/bin/python3" -c 'import claude_agent_sdk' >"$WORK/sdk.out" 2>&1; then
    ok "claude_agent_sdk imports in $pyenv/bin/python3"
  else
    show "    " <"$WORK/sdk.out"
    bad "claude_agent_sdk does not import in $pyenv/bin/python3"
  fi
  cp -- "$pl/hooks/sg-python.sh" "$WORK/probe/hooks/sg-python.sh"
  cmp -s -- "$pl/hooks/sg-python.sh" "$WORK/probe/hooks/sg-python.sh" || could_not_run "the copy of the launcher differs from $pl/hooks/sg-python.sh"
  cat >"$WORK/probe.py" <<'EOF'
import importlib.metadata
import os
import sys
print("prefix=" + sys.prefix)
print("planted=" + os.environ.get("SG_PROBE_PLANTED", ""))
print("stop=" + os.environ.get("ENABLE_STOP_REVIEW", "<unset>"))
print("cli=" + os.environ.get("SG_AGENTIC_CLI_PATH", "<unset>"))
print("pythonpath=" + os.environ.get("PYTHONPATH", "<unset>"))
print("nixpth=" + os.environ.get("SG_PROBE_NIX_PTH", "<not run>"))
try:
    import claude_agent_sdk
    print("sdk=" + importlib.metadata.version("claude-agent-sdk"))
except Exception as e:
    print("sdk=error: %s: %s" % (type(e).__name__, e))
EOF
  jq -r '.hooks[][] | .hooks[] | .command' "$pl/hooks/hooks.json" >"$WORK/commands" \
    || could_not_run "cannot read the hook commands of $pl/hooks/hooks.json"
  grep -o -E '/hooks/[A-Za-z0-9_]+\.py' "$WORK/commands" | LC_ALL=C sort -u >"$WORK/scripts" || true
  [ -s "$WORK/scripts" ] || could_not_run "no hooks/<script>.py in the hook commands of $pl"
  while IFS= read -r p; do cp -- "$WORK/probe.py" "$WORK/probe$p"; done <"$WORK/scripts"
  want=$(printf 'prefix=%s\nplanted=\nstop=0\ncli=%s\npythonpath=<unset>\nnixpth=<not run>' "$want_prefix" "$claude")
  while IFS= read -r cmd; do
    i=$((i + 1))
    st=0
    env -i PATH="$WORK/plant-bin:$BASE_PATH" HOME="$WORK/home" SECURITY_WARNINGS_STATE_DIR="$WORK/state" \
      PYTHONPATH="$WORK/plant-py" NIX_PYTHONPATH="$WORK/plant-nix" CLAUDE_PLUGIN_ROOT="$WORK/probe" bash -c "$cmd" \
      </dev/null >"$WORK/out-$i" 2>"$WORK/err-$i" || st=$?
    if [ "$st" -eq 0 ] && [ "$(head -n 6 "$WORK/out-$i")" = "$want" ] && grep -q '^sdk=[0-9]' "$WORK/out-$i"; then
      ok "hook $i: $want_prefix/bin/python3, stop review off, claude $claude, $(grep '^sdk=' "$WORK/out-$i")"
    else
      bad "hook $i (status $st): $(one "$cmd")"
      show "    out: " <"$WORK/out-$i"
      show "    err: " <"$WORK/err-$i"
    fi
  done <"$WORK/commands"
  if [ "$problems" -eq 0 ]; then pass "all $i hook command(s) of $pl reach $pyenv/bin/python3 with the stop review off, and claude_agent_sdk imports"; fi
  fail "$problems problem(s) among the $i hook command(s) of $pl"
}

cmd_sdk_noop() {
  [ $# -eq 1 ] || could_not_run "usage: check-security-guidance.sh sdk-noop PLUGIN"
  local pl=$1 st=0 outcome n_left
  [ -r "$pl/hooks/ensure_agent_sdk.py" ] || could_not_run "no $pl/hooks/ensure_agent_sdk.py"
  command -v unshare >/dev/null 2>&1 || could_not_run "no unshare, so the run cannot be kept off the network"
  need_jq
  make_workdir
  mkdir "$WORK/home" "$WORK/data" "$WORK/cwd"
  unshare -cn env -i PATH="$BASE_PATH" HOME="$WORK/home" CLAUDE_PLUGIN_DATA="$WORK/data" CLAUDE_PLUGIN_ROOT="$pl" \
    SECURITY_GUIDANCE_DEBUG_LOG="$WORK/log.txt" \
    bash -c 'cd "$1" && exec bash "$2/hooks/sg-python.sh" "$2/hooks/ensure_agent_sdk.py"' sdk-noop "$WORK/cwd" "$pl" \
    </dev/null >"$WORK/out" 2>"$WORK/err" || st=$?
  echo "status $st; stdout:"
  show "    " <"$WORK/out"
  show "    stderr: " <"$WORK/err"
  # Each line of stdout that is a JSON object with a metrics object; the other lines are left out.
  outcome=$(jq -R -r 'fromjson? | select(type == "object" and (.metrics | type) == "object") | .metrics.sdk_bootstrap' \
    "$WORK/out" | tail -n 1) || could_not_run "jq could not read the output of ensure_agent_sdk.py"
  # One x per entry, so that a name holding a new line counts once.
  n_left=$(find "$WORK" -name 'agent-sdk-*' -printf x | wc -c) || could_not_run "find could not read all of the scratch folder $WORK"
  echo "entries left in the data folder, HOME and the working folder:"
  find "$WORK/data" "$WORK/home" "$WORK/cwd" -mindepth 1 | sed "s|^$WORK/||" | show "    "
  case $outcome in ''|null) could_not_run "ensure_agent_sdk.py reported no outcome (status $st)" ;; esac
  if [ "$outcome" = 0 ] && [ "$n_left" -eq 0 ]; then
    pass "ensure_agent_sdk.py reports 0 (NOOP_SYSTEM: the SDK imports) and installs nothing"
  fi
  if [ "$outcome" = 0 ]; then fail "ensure_agent_sdk.py reports 0 (NOOP_SYSTEM), and $n_left agent-sdk-* entr(ies) left"; fi
  # The outcome codes of ensure_agent_sdk.py at 03ee161f (lines 81 to 113; there is no 4).
  fail "ensure_agent_sdk.py reports outcome $(one "$outcome"), 0 expected (1 NOOP_VENV, 2 BUILT, 3 BUILD_FAILED, 5 SKIP_SENTINEL, 6 HOOK_PY_INCOMPATIBLE, 7 BUILT_TARGET, 8 NOOP_TARGET, 9 SKIP_COOLDOWN, 10 SKIP_REVIEWS_OFF, 11 SKIP_NO_CREDENTIALS); $n_left agent-sdk-* entr(ies) left"
}

cmd_stop_gate() {
  [ $# -eq 1 ] || could_not_run "usage: check-security-guidance.sh stop-gate PLUGIN"
  local pl=$1 st=0 cmd reason e written="" n_written=0
  command -v unshare >/dev/null 2>&1 || could_not_run "no unshare, so the run cannot be kept off the network"
  need_jq
  cmd=$(jq -er '.hooks.Stop[0].hooks[0].command' "$pl/hooks/hooks.json") \
    || could_not_run "no Stop hook command in $pl/hooks/hooks.json"
  make_workdir
  mkdir "$WORK/home" "$WORK/state" "$WORK/repo" "$WORK/standin" "$WORK/standin/claude_agent_sdk"
  # The stand-in claude_agent_sdk (see the head of this script): upstream's hook finds it and starts no install.
  : >"$WORK/standin/claude_agent_sdk/__init__.py"
  # The scratch repository is made with no git configuration of the user's or the system's (a hooks path, a
  # template, signing): only the hook under test runs.
  GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$WORK/repo" init --quiet
  GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$WORK/repo" -c user.name=p2 -c user.email=p2@example.invalid \
    commit --quiet --allow-empty -m start
  jq -n --arg cwd "$WORK/repo" '{hook_event_name: "Stop", session_id: "p2-stop-gate", stop_hook_active: false, cwd: $cwd}' \
    >"$WORK/input.json"
  unshare -cn env -i PATH="$BASE_PATH" HOME="$WORK/home" SECURITY_WARNINGS_STATE_DIR="$WORK/state" \
    SECURITY_GUIDANCE_DEBUG_LOG="$WORK/log.txt" ANTHROPIC_API_KEY=sk-ant-p2-dummy ANTHROPIC_BASE_URL=http://127.0.0.1:9 \
    SG_AGENTIC_CLI_PATH=/nonexistent/claude CLAUDE_PLUGIN_ROOT="$pl" PYTHONPATH="$WORK/standin" \
    bash -c 'cd "$1" && exec bash -c "$2"' stop-gate "$WORK/repo" "$cmd" \
    <"$WORK/input.json" >"$WORK/out" 2>"$WORK/err" || st=$?
  echo "status $st; stdout:"
  show "    " <"$WORK/out"
  show "    stderr: " <"$WORK/err"
  echo "the plugin's log lines about the Stop hook:"
  { grep -F 'Stop hook' "$WORK/log.txt" 2>/dev/null || true; } | show "    "
  # As in sdk-noop: each line of stdout that is a JSON object with a metrics object.
  reason=$(jq -R -r 'fromjson? | select(type == "object" and (.metrics | type) == "object") | .metrics.skip_reason // "none"' \
    "$WORK/out" | tail -n 1) || could_not_run "jq could not read the output of the Stop hook"
  [ -n "$reason" ] || could_not_run "the Stop hook reported no metrics (status $st)"
  # An install started anywhere in the scratch folder: the marker, or an agent-sdk-* entry (as sdk-noop counts them).
  find "$WORK" \( -name .sdk_bootstrap_spawned -o -name 'agent-sdk-*' \) -print0 2>"$WORK/find.err" \
    | LC_ALL=C sort -z >"$WORK/spawned" \
    || { show "    " <"$WORK/find.err" >&2; could_not_run "find could not read all of the scratch folder $WORK"; }
  while IFS= read -r -d '' e; do written="${written:+$written, }$e"; n_written=$((n_written + 1)); done <"$WORK/spawned"
  if [ "$n_written" -gt 0 ]; then
    fail "the Stop hook started an SDK install ($(one "$written") $([ "$n_written" -eq 1 ] && echo was || echo were) written; skip reason $(one "$reason"))"
  fi
  if [ "$reason" = 50 ]; then pass "the Stop hook skips the review at its own switch (skip reason 50), and starts no SDK install"; fi
  fail "the Stop hook's skip reason is $(one "$reason"), not 50: the end-of-turn review is not off by its own switch"
}

cmd_installs() {
  [ $# -ge 1 ] || could_not_run "usage: check-security-guidance.sh installs ROOT..."
  local root st e found=0 searched=0
  make_workdir
  for root in "$@"; do
    if [ ! -e "$root" ]; then
      echo "absent: $root"
      continue
    fi
    st=0
    find -H "$root" -name 'agent-sdk-*' -print0 >"$WORK/found" 2>"$WORK/find.err" || st=$?
    [ "$st" -eq 0 ] || { show "    " <"$WORK/find.err" >&2; could_not_run "find could not read all of $root (status $st)"; }
    while IFS= read -r -d '' e; do
      echo "found: $(du -sh -- "$e" | cut -f1) $(one "$e")"
      found=$((found + 1))
    done <"$WORK/found"
    echo "searched: $root"
    searched=$((searched + 1))
  done
  [ "$searched" -gt 0 ] || could_not_run "none of the ROOTs exists, so nothing was searched: $*"
  # A build marker that a running process holds open is a build in progress, not a leftover.
  { find /proc -mindepth 3 -maxdepth 3 -path '/proc/[0-9]*/fd/*' -lname '*/agent-sdk-venv.building' 2>/dev/null || true; } \
    | sed 's/^/held open by a running process: /'
  if [ "$found" -eq 0 ]; then pass "no agent-sdk-* entry under $*"; fi
  fail "$found agent-sdk-* entr(ies) under $*"
}

cmd_first_session() {
  [ $# -ge 2 ] || could_not_run "usage: check-security-guidance.sh first-session DIR ROOT..."
  local dir=$1 f root outcome ms n_write unseen st=0
  local -a roots=()
  shift
  for f in start debug.txt sg-log.txt; do
    [ -r "$dir/$f" ] || could_not_run "no $dir/$f"
  done
  need_jq
  make_workdir
  "$REPO_ROOT/scripts/lib/hook-metrics.py" "$dir/debug.txt" >"$WORK/metrics" \
    || could_not_run "cannot read the hook metrics of $dir/debug.txt"
  echo "hook result rows: $(wc -l <"$WORK/metrics")"
  unseen=$(awk '$1 != "hook" { printf "%s%s at line %s", s, $1, $2; s = ", " }' "$WORK/metrics")
  if [ -e "$dir/debug.1.txt" ]; then unseen="${unseen:+$unseen, }debug.1.txt (the older part of the log after a rotation, not read)"; fi
  if [ -n "$unseen" ]; then echo "entries whose metrics cannot be read: $unseen"; fi
  echo "async hooks registered:"
  { grep -F 'Hooks: Registering async hook' "$dir/debug.txt" || true; } | sed 's/^.*Hooks: //' | show "    "
  # Only the rows of SessionStart hook results are read (the event is the fourth field, the metrics come after the
  # sixth), so "no hook result" below means no SessionStart one: an sdk_bootstrap in another event's row does not count.
  awk '$1 == "hook" && $4 == "SessionStart"' "$WORK/metrics" | sed -n -E 's/^hook ([^ ]+ ){5}//p' \
    | jq -r 'select(has("sdk_bootstrap")) | "\(.sdk_bootstrap) \(.sdk_bootstrap_ms // "?")"' >"$WORK/ends" \
    || could_not_run "could not read the hook result rows of $dir/debug.txt"
  [ -s "$WORK/ends" ] \
    || could_not_run "no hook result with sdk_bootstrap in its metrics in $dir/debug.txt: the end of the SessionStart hook ensure_agent_sdk.py was not seen${unseen:+; entries whose metrics cannot be read: $unseen}"
  while read -r outcome ms; do
    if [ "$outcome" = 0 ]; then
      ok "SessionStart: ensure_agent_sdk.py ended with outcome 0 (NOOP_SYSTEM: the SDK imports, nothing to install), in $(one "$ms") ms"
    else
      bad "SessionStart: ensure_agent_sdk.py ended with outcome $(one "$outcome"), 0 expected"
    fi
  done <"$WORK/ends"
  # grep -c: status 1 is no line found (n_write 0), 2 is a file it could not read.
  st=0
  n_write=$(grep -c -F 'Processing: hook_event=PostToolUse, tool=Write' "$dir/sg-log.txt") || st=$?
  [ "$st" -le 1 ] || could_not_run "grep could not read $dir/sg-log.txt (status $st)"
  echo "the plugin's hook runs in sg-log.txt:"
  { grep -o -E 'Processing: hook_event=[A-Za-z]+, tool=[A-Za-z]*' "$dir/sg-log.txt" || true; } | LC_ALL=C sort | uniq -c | sed 's/^/    /'
  [ "$n_write" -gt 0 ] \
    || could_not_run "no PostToolUse run for a Write in $dir/sg-log.txt: the PostToolUse path was not seen"
  ok "PostToolUse: the hook ran for $n_write Write(s), up to its SDK check"
  for root in "$@"; do
    if [ -e "$root" ]; then roots+=("$root"); else echo "absent: $root"; fi
  done
  [ "${#roots[@]}" -gt 0 ] || could_not_run "none of the ROOTs exists, so no .sdk_bootstrap_spawned could be looked for: $*"
  st=0
  find -H "${roots[@]}" -name .sdk_bootstrap_spawned -newer "$dir/start" >"$WORK/spawned" 2>"$WORK/find.err" || st=$?
  [ "$st" -eq 0 ] || { show "    " <"$WORK/find.err" >&2; could_not_run "find could not read all of ${roots[*]} (status $st)"; }
  if [ -s "$WORK/spawned" ]; then
    bad "the PostToolUse path spawned an install: $(one "$(paste -sd ' ' "$WORK/spawned")")"
  else
    ok "no .sdk_bootstrap_spawned newer than $dir/start under $*"
  fi
  if [ "$problems" -eq 0 ]; then
    pass "the first session ran both install paths, the SessionStart one to its end, and installed or spawned nothing"
  fi
  fail "$problems problem(s) in the first session's install paths"
}

cmd_configured() {
  [ $# -eq 2 ] || could_not_run "usage: check-security-guidance.sh configured FLAKE_ATTR CHOICE"
  local attr=$1 out missing got want
  read_choice "$2"
  want=$CHOICE_JSON
  make_workdir
  out=$(nix eval --raw "$attr" --apply toString 2>"$WORK/err") \
    || { show "    " <"$WORK/err" >&2; could_not_run "cannot evaluate $attr"; }
  case $out in
    /nix/store/*-claude-plugin-security-guidance) ok "$attr is $out" ;;
    *) fail "$attr is $out, not the derivation of claude-code/security-guidance.nix" ;;
  esac
  # The name alone does not tell: phase 1's check around the upstream folder has it too. The passthru does.
  missing=$(nix eval --raw "$attr" --apply 'd: builtins.concatStringsSep " " (builtins.filter (n: !(builtins.hasAttr n d)) [ "hookPython" "claude" "promptHook" ])' 2>"$WORK/err") \
    || { show "    " <"$WORK/err" >&2; could_not_run "cannot evaluate the passthru of $attr"; }
  [ -z "$missing" ] || fail "$attr ($out) has no $missing in its passthru: not the derivation of claude-code/security-guidance.nix"
  ok "$attr has hookPython, claude and promptHook in its passthru"
  got=$(nix eval --json "$attr.promptHook" 2>"$WORK/err") \
    || { show "    " <"$WORK/err" >&2; could_not_run "cannot evaluate $attr.promptHook"; }
  if [ "$got" = "$want" ]; then pass "$attr is the patched derivation, with the prompt hook $got"; fi
  fail "$attr has the prompt hook $got, not $want"
}

[ $# -ge 1 ] || could_not_run "usage: check-security-guidance.sh changed|texts|hooks|sdk-noop|stop-gate|installs|first-session|configured ... (see the head of this script)"
sub=$1
shift
case $sub in
  changed) cmd_changed "$@" ;;
  texts) cmd_texts "$@" ;;
  hooks) cmd_hooks "$@" ;;
  sdk-noop) cmd_sdk_noop "$@" ;;
  stop-gate) cmd_stop_gate "$@" ;;
  installs) cmd_installs "$@" ;;
  first-session) cmd_first_session "$@" ;;
  configured) cmd_configured "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
