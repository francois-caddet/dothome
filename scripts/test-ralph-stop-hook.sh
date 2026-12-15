#!/usr/bin/env bash
# Run ralph-loop's Stop hook the way Claude Code does (by its path), with no input and in an empty folder (no
# .claude/ralph-loop.local.md, so no live loop is touched). It must exit 0 and never say "bad interpreter".
# Positive control first: the unpatched upstream script, run the same way, must fail with "bad interpreter";
# otherwise this check cannot tell, and says COULD NOT RUN.
# Usage: test-ralph-stop-hook.sh HOOK UNPATCHED_UPSTREAM_HOOK
#   HOOK must be an absolute path: it is run from the empty folder, so a relative one would name another file.
# Both runs export LC_ALL=C in the shell that starts the program, since "bad interpreter" is the message of that
# shell, translated in other locales; an LC_ALL=C prefix on the command would set it for the program only.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 2 ] || could_not_run "usage: test-ralph-stop-hook.sh HOOK UNPATCHED_UPSTREAM_HOOK"
hook=$1 upstream=$2
case $hook in /*) ;; *) could_not_run "HOOK must be an absolute path, got: $hook" ;; esac
[ -r "$upstream" ] || could_not_run "cannot read $upstream"
make_workdir
mkdir "$WORK/cwd"
cp "$upstream" "$WORK/control.sh"
chmod 755 "$WORK/control.sh"
cstatus=0
(cd "$WORK/cwd" && export LC_ALL=C && "$WORK/control.sh" </dev/null >"$WORK/control.out" 2>&1) || cstatus=$?
if ! grep -q 'bad interpreter' "$WORK/control.out" || [ "$cstatus" -eq 0 ]; then
  sed 's/^/    /' "$WORK/control.out"
  could_not_run "control: the unpatched hook did not fail with bad interpreter (status $cstatus)"
fi
echo "control: the unpatched hook fails as expected (status $cstatus): $(head -n 1 "$WORK/control.out")"
[ -e "$hook" ] || fail "no hook at $hook"
[ ! -e "$WORK/cwd/.claude/ralph-loop.local.md" ] || could_not_run "the test folder has a loop state file"
status=0
(cd "$WORK/cwd" && export LC_ALL=C && "$hook" </dev/null >"$WORK/hook.out" 2>&1) || status=$?
sed 's/^/    /' "$WORK/hook.out"
if grep -q 'bad interpreter' "$WORK/hook.out"; then fail "$hook: bad interpreter"; fi
[ "$status" -eq 0 ] || fail "$hook exited with status $status"
pass "$hook ran by its path and exited 0"
