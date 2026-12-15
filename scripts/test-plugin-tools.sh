#!/usr/bin/env bash
# Test of plugin-action.sh and check-plugin-list.sh, with a stand-in claude: the calls plugin-action.sh makes and where
# it stops, and the states check-plugin-list.sh reads from each form of `claude plugin list --json`.
# It never runs the real claude and never reads ~/.claude:
#   - a stand-in claude goes first on PATH, and `command -v claude` must give it before any case runs;
#   - every case runs with HOME and CLAUDE_CONFIG_DIR exported to folders of its own under this test's scratch folder
#     (the stand-in refuses to answer otherwise);
#   - the plugin names of the cases are names no marketplace holds (planted-not-a-plugin-N); real ids appear only in the
#     stand-in's lists, for the entries check-plugin-list.sh looks for by itself (serena, rust-analyzer-lsp, the builtin);
#   - each case checks the stand-in's log of calls, which also shows that the stand-in, not another claude, ran.
# Usage: test-plugin-tools.sh REVISION|worktree
#   plugin-action.sh, check-plugin-list.sh and lib/common.sh are taken from REVISION of this repository, or from its
#   working tree, and copied into the scratch folder, where they run.
# The stand-in claude writes each call to the case's log. For "plugin list --json" it prints the case's list, or fails
# with the case's status. For "plugin enable|uninstall ID ..." it exits 0, or 1 at the call the case names ("enable 2":
# the second enable call). Any other call exits 3. Its lists have the forms Claude Code 2.1.337 printed in scratch
# configurations on 2026-12-15 (the fields id, scope, enabled, installPath, projectPath at project scope, errors).
# Cases of plugin-action.sh, with three names; each checks the exact calls, --scope user included:
#   enable-one-enabled    the second entry enabled at user scope, the others disabled: PASS "enable: 3 entries,
#                         2 enabled, 1 already enabled"; one list call, then enable calls for the first and third only
#   enable-not-installed  the second entry not listed: COULD NOT RUN "not installed at user scope", naming it; one list
#                         call and no enable call
#   enable-project-only   the second entry listed at project scope only (enabled there): the same
#   enable-fails          the second enable call fails: FAIL "failed after 1 of 3"; no third enable call
#   list-fails            the list call fails: COULD NOT RUN "claude plugin list --json failed"; no enable call
#   uninstall             three calls "plugin uninstall NAME@claude-plugins-official --scope user", in the names' order:
#                         PASS "uninstall: 3 entries"
#   uninstall-fails       the second uninstall call fails: FAIL "failed after 1 of 3"; no third uninstall call
#   disable               COULD NOT RUN "unknown action disable"; no call
#   frobnicate            COULD NOT RUN "unknown action frobnicate"; no call. Task 9 runs this action on the real
#                         configuration, so the refusal must come before any call.
# Cases of check-plugin-list.sh, named FORM-as-MODE: five lists (forms), each read in the three modes, with the names
# planted-not-a-plugin-1 and -2, so that the marketplace entries are those two and serena; one list call each.
#   switch       after the switch: each NAME@skills-dir not loaded, taken by NAME@claude-plugins-official (the error
#                Claude Code prints); the three marketplace entries enabled at user scope
#   deletion     after the deletion of the entries: each NAME@skills-dir enabled; the marketplace entries disabled
#   uninstall    after the uninstall: each NAME@skills-dir enabled; none of the three marketplace entries listed
#   other-error  as deletion, but -1@skills-dir has an error of another form, and -2@skills-dir the not-loaded form for
#                another plugin's name: both "disabled, error: TEXT" (TEXT up to the first ". "), in every mode
#   leftovers    as uninstall, but -1@skills-dir is listed ENABLED with two errors, first the not-loaded form for its own
#                name, then another one: "enabled, error: TEXT" of the first (only a disabled copy is "not loaded");
#                and -2@claude-plugins-official is still listed, at project scope only: "absent" at user scope, but
#                "enabled" at any scope, so the mode after the uninstall, which checks any scope, sees it. It FAILs in
#                every mode.
#   Each form also lists rust-analyzer-lsp, enabled at user scope and in three projects, and
#   cc-plugin-you-should-know@builtin, enabled. switch, deletion and uninstall each PASS their own mode only; otherwise
#   a form FAILs. The ok and WRONG lines must be exactly the expected ones, one per entry checked (8), and the summary
#   line must count them.
# PASS when every case gives its expected result; FAIL names the others; COULD NOT RUN when a case cannot be set up.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

[ $# -eq 1 ] || could_not_run "usage: test-plugin-tools.sh REVISION|worktree"
src=$1
make_workdir
mkdir -p "$WORK/src/lib" "$WORK/bin" "$WORK/lists" "$WORK/cases" || could_not_run "cannot make the scratch folders"
for f in plugin-action.sh check-plugin-list.sh lib/common.sh; do
  if [ "$src" = worktree ]; then
    cp "$REPO_ROOT/scripts/$f" "$WORK/src/$f" || could_not_run "cannot copy scripts/$f from the working tree"
  else
    git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$WORK/src/$f" || could_not_run "no scripts/$f at $src"
  fi
done
chmod 755 "$WORK/src/plugin-action.sh" "$WORK/src/check-plugin-list.sh"
for f in plugin-action.sh check-plugin-list.sh; do
  echo "$f under test: $src (sha256 $(sha256sum "$WORK/src/$f" | cut -c1-16))"
done

cat >"$WORK/bin/claude" <<'EOF'
#!/usr/bin/env bash
# Stand-in claude of test-plugin-tools.sh (see there).
set -uo pipefail
printf 'claude %s\n' "$*" >>"$TPT_LOG"
if [ "${HOME:-}" != "$TPT_HOME" ] || [ "${CLAUDE_CONFIG_DIR:-}" != "$TPT_CONFIG" ]; then
  echo "stand-in claude: HOME or CLAUDE_CONFIG_DIR is not the case's own folder; not answering" >&2
  exit 3
fi
if [ "$*" = "plugin list --json" ]; then
  if [ "$TPT_LIST_STATUS" != 0 ]; then
    echo "stand-in claude: plugin list fails, as the case says" >&2
    exit "$TPT_LIST_STATUS"
  fi
  cat "$TPT_LIST"
  exit 0
fi
if [ $# -ge 3 ] && [ "$1" = plugin ] && { [ "$2" = enable ] || [ "$2" = uninstall ]; }; then
  k=$(grep -c "^claude plugin $2 " "$TPT_LOG")
  if [ "$TPT_FAIL" = "$2 $k" ]; then
    echo "stand-in claude: plugin $2 $3 fails, as the case says" >&2
    exit 1
  fi
  echo "stand-in claude: plugin $2 $3 done"
  exit 0
fi
echo "stand-in claude: unexpected arguments: $*" >&2
exit 3
EOF
chmod 755 "$WORK/bin/claude"
PATH="$WORK/bin:$PATH"
export PATH
hash -r
on_path=$(command -v claude) || on_path=""
[ "$on_path" = "$WORK/bin/claude" ] \
  || could_not_run "command -v claude gives '$on_path', not the stand-in $WORK/bin/claude; no case was run"
echo "claude on PATH: the stand-in, $on_path"

P1=planted-not-a-plugin-1 P2=planted-not-a-plugin-2 P3=planted-not-a-plugin-3 P9=planted-not-a-plugin-9
CPO=claude-plugins-official
H=/home/stand-in  # only text in the lists; nothing reads it
# NAME SCOPE ENABLED [PROJECT_PATH]: the entry NAME@claude-plugins-official, as Claude Code 2.1.337 lists it.
mp() {
  jq -n --arg n "$1" --arg scope "$2" --argjson on "$3" --arg proj "${4:-}" --arg h "$H" '
    {id: "\($n)@claude-plugins-official", version: "1.0.0", scope: $scope, enabled: $on,
     installPath: "\($h)/.claude/plugins/cache/claude-plugins-official/\($n)/1.0.0",
     installedAt: "2026-03-19T20:14:06.806Z", lastUpdated: "2026-03-19T20:14:06.806Z"}
    + (if $proj == "" then {} else {projectPath: $proj} end) + {projectEnabled: false}'
}
# NAME: a loaded copy NAME@skills-dir.
sd_loaded() {
  jq -n --arg n "$1" --arg h "$H" \
    '{id: "\($n)@skills-dir", version: "unknown", scope: "user", enabled: true, installPath: "\($h)/.claude/skills/\($n)"}'
}
# NAME ERROR: a copy NAME@skills-dir that is not loaded, with that error.
sd_error() {
  jq -n --arg n "$1" --arg e "$2" \
    '{id: "\($n)@skills-dir", version: "unknown", scope: "user", enabled: false, installPath: "", errors: [$e],
      errorDetails: [{type: "generic-error"}]}'
}
# NAME ERROR...: a copy NAME@skills-dir listed as enabled, yet with these errors.
sd_enabled_errors() {
  local n=$1
  shift
  jq -n --arg n "$n" --arg h "$H" \
    '{id: "\($n)@skills-dir", version: "unknown", scope: "user", enabled: true, installPath: "\($h)/.claude/skills/\($n)",
      errors: $ARGS.positional, errorDetails: [$ARGS.positional[] | {type: "generic-error"}]}' --args "$@"
}
# NAME TAKER: the error of the copy NAME@skills-dir hidden by the installed plugin TAKER, in Claude Code 2.1.337's words.
taken() {
  printf 'Not loaded — the name "%s" is already taken by an installed plugin (%s), which takes precedence. Give the plugin at ~/.claude/skills/%s a different "name" (in plugin.json or SKILL.md frontmatter) to load this copy.' "$1" "$2" "$1"
}
# The entries check-plugin-list.sh looks for by itself, the same in every list.
fixed() {
  mp rust-analyzer-lsp project true /home/stand-in/project-a
  mp rust-analyzer-lsp user true
  mp rust-analyzer-lsp project true /home/stand-in/project-b
  mp rust-analyzer-lsp project true /home/stand-in/project-c
  jq -n '{id: "cc-plugin-you-should-know@builtin", version: "unknown", scope: "user", enabled: true,
          displayName: "You should know", summary: "Tips", category: "interface", defaultEnabled: true}'
}
# FILE COUNT: the entries on the input, as one JSON list in FILE, which must hold COUNT entries. Fed by a process
# substitution, never a pipeline, so that its verdict is given in the script's own shell.
to_list() {
  jq -s . >"$1" || could_not_run "cannot write the list $1"
  [ "$(jq length "$1")" = "$2" ] || could_not_run "the list $1 does not hold $2 entries"
}
TEXT1="The plugin manifest at ~/.claude/skills/$P1/.claude-plugin/plugin.json is not valid JSON"
ERR1="$TEXT1. Fix it, or remove the folder, to load this copy."
ERR2=$(taken "$P9" "$P9@$CPO")
TEXT2="Not loaded — the name \"$P9\" is already taken by an installed plugin ($P9@$CPO), which takes precedence"
[ "${ERR2#"$TEXT2. "}" != "$ERR2" ] || could_not_run "the planted error does not start with \"$TEXT2. \""
ERR_OWN=$(taken "$P1" "$P1@$CPO")
TEXT_OWN="Not loaded — the name \"$P1\" is already taken by an installed plugin ($P1@$CPO), which takes precedence"
[ "${ERR_OWN#"$TEXT_OWN. "}" != "$ERR_OWN" ] || could_not_run "the planted error does not start with \"$TEXT_OWN. \""

L=$WORK/lists
to_list "$L/one-enabled.json" 8 < <(mp "$P1" user false; mp "$P2" user true; mp "$P3" user false; fixed)
to_list "$L/not-installed.json" 7 < <(mp "$P1" user false; mp "$P3" user false; fixed)
to_list "$L/project-only.json" 8 < <(mp "$P1" user false; mp "$P2" project true /home/stand-in/project-a; mp "$P3" user false; fixed)
to_list "$L/all-disabled.json" 8 < <(mp "$P1" user false; mp "$P2" user false; mp "$P3" user false; fixed)
to_list "$L/switch.json" 10 < <(mp "$P1" user true; mp "$P2" user true; mp serena user true
  sd_error "$P1" "$(taken "$P1" "$P1@$CPO")"; sd_error "$P2" "$(taken "$P2" "$P2@$CPO")"; fixed)
to_list "$L/deletion.json" 10 < <(mp "$P1" user false; mp "$P2" user false; mp serena user false; sd_loaded "$P1"; sd_loaded "$P2"; fixed)
to_list "$L/uninstall.json" 7 < <(sd_loaded "$P1"; sd_loaded "$P2"; fixed)
to_list "$L/other-error.json" 10 < <(mp "$P1" user false; mp "$P2" user false; mp serena user false
  sd_error "$P1" "$ERR1"; sd_error "$P2" "$ERR2"; fixed)
to_list "$L/leftovers.json" 8 < <(sd_enabled_errors "$P1" "$ERR_OWN" "$ERR1"; sd_loaded "$P2"
  mp "$P2" project true /home/stand-in/project-a; fixed)
[ "$(jq -r --arg id "$P1@skills-dir" '[.[] | select(.id == $id) | .errors | length] | join(",")' "$L/leftovers.json")" = 2 ] \
  || could_not_run "the list leftovers does not hold one $P1@skills-dir with two errors"
printf '%s\n' "$P1" "$P2" >"$L/names.txt"

problems=()
cases=0
# NAME SCRIPT LIST LIST_STATUS FAIL WANT_STATUS WANT_TEXT LINES [CALL]... -- ARGUMENT...
#   Runs SCRIPT with the ARGUMENTs against the stand-in; the case is as expected when the status is WANT_STATUS, the
#   output holds WANT_TEXT, the stand-in's log holds exactly the CALLs ("claude CALL" each, in order), and, unless
#   LINES is "-", the output's ok and WRONG lines are exactly those of the file LINES.
run_case() {
  local name=$1 script=$2 list=$3 lst=$4 failat=$5 want=$6 text=$7 lines=$8
  shift 8
  local d="$WORK/cases/$name" st=0 wrong=""
  cases=$((cases + 1))
  mkdir -p "$d/home" "$d/config" || could_not_run "case $name: cannot make its folders"
  : >"$d/calls.want"
  while [ $# -gt 0 ] && [ "$1" != -- ]; do printf 'claude %s\n' "$1" >>"$d/calls.want"; shift; done
  [ "${1:-}" = -- ] || could_not_run "case $name: its definition has no --"
  shift
  : >"$d/calls"
  HOME="$d/home" CLAUDE_CONFIG_DIR="$d/config" TPT_HOME="$d/home" TPT_CONFIG="$d/config" TPT_LOG="$d/calls" \
    TPT_LIST="$list" TPT_LIST_STATUS="$lst" TPT_FAIL="$failat" "$WORK/src/$script" "$@" </dev/null >"$d/out" 2>&1 || st=$?
  echo "case $name: $script $*"
  sed 's/^/    /' "$d/out"
  echo "    $script ended with status $st"
  [ "$st" = "$want" ] || wrong+="; status $st, not $want"
  grep -qF -- "$text" "$d/out" || wrong+="; no \"$text\""
  if ! cmp -s "$d/calls" "$d/calls.want"; then
    wrong+="; the calls were [$(paste -sd '|' "$d/calls")], expected [$(paste -sd '|' "$d/calls.want")]"
  fi
  if [ "$lines" != - ]; then
    grep -E '^(ok|WRONG): ' "$d/out" | LC_ALL=C sort >"$d/lines" || true
    LC_ALL=C sort "$lines" >"$d/lines.want"
    if ! cmp -s "$d/lines" "$d/lines.want"; then
      diff -u --label expected --label got "$d/lines.want" "$d/lines" | sed 's/^/    /' || true
      wrong+="; its ok and WRONG lines are not the expected ones (diff above)"
    fi
  fi
  if [ -z "$wrong" ]; then
    echo "case $name: as expected"
  else
    echo "WRONG: case $name: ${wrong#; }"
    problems+=("$name")
  fi
}

# plugin-action.sh
U="--scope user"
run_case enable-one-enabled plugin-action.sh "$L/one-enabled.json" 0 "" 0 \
  "PASS: enable: 3 entries, 2 enabled, 1 already enabled" - \
  "plugin list --json" "plugin enable $P1@$CPO $U" "plugin enable $P3@$CPO $U" -- enable "$P1" "$P2" "$P3"
run_case enable-not-installed plugin-action.sh "$L/not-installed.json" 0 "" 2 "not installed at user scope: $P2@$CPO" - \
  "plugin list --json" -- enable "$P1" "$P2" "$P3"
run_case enable-project-only plugin-action.sh "$L/project-only.json" 0 "" 2 "not installed at user scope: $P2@$CPO" - \
  "plugin list --json" -- enable "$P1" "$P2" "$P3"
run_case enable-fails plugin-action.sh "$L/all-disabled.json" 0 "enable 2" 1 "failed after 1 of 3" - \
  "plugin list --json" "plugin enable $P1@$CPO $U" "plugin enable $P2@$CPO $U" -- enable "$P1" "$P2" "$P3"
run_case list-fails plugin-action.sh "$L/all-disabled.json" 1 "" 2 "COULD NOT RUN: claude plugin list --json failed" - \
  "plugin list --json" -- enable "$P1" "$P2" "$P3"
run_case uninstall plugin-action.sh "$L/all-disabled.json" 0 "" 0 "PASS: uninstall: 3 entries" - \
  "plugin uninstall $P1@$CPO $U" "plugin uninstall $P2@$CPO $U" "plugin uninstall $P3@$CPO $U" -- uninstall "$P1" "$P2" "$P3"
run_case uninstall-fails plugin-action.sh "$L/all-disabled.json" 0 "uninstall 2" 1 "failed after 1 of 3" - \
  "plugin uninstall $P1@$CPO $U" "plugin uninstall $P2@$CPO $U" -- uninstall "$P1" "$P2" "$P3"
run_case disable plugin-action.sh "$L/all-disabled.json" 0 "" 2 "COULD NOT RUN: unknown action disable" - \
  -- disable "$P1" "$P2" "$P3"
run_case frobnicate plugin-action.sh "$L/all-disabled.json" 0 "" 2 "COULD NOT RUN: unknown action frobnicate" - \
  -- frobnicate "$P1"

# check-plugin-list.sh: what each form gives for each entry it checks, and what each mode expects of it.
declare -A ID=([sd1]="$P1@skills-dir" [sd2]="$P2@skills-dir" [mp1]="$P1@$CPO" [mp2]="$P2@$CPO" [serena]="serena@$CPO")
got_state() {  # FORM KEY SCOPE: SCOPE is user, or any for an entry checked at any scope
  case $1:$2:$3 in
    switch:sd1:*) echo "not loaded, taken by $P1@$CPO" ;;
    switch:sd2:*) echo "not loaded, taken by $P2@$CPO" ;;
    switch:*) echo enabled ;;
    deletion:sd* | uninstall:sd* | leftovers:sd2:*) echo enabled ;;
    deletion:*) echo disabled ;;
    uninstall:*) echo absent ;;
    other-error:sd1:*) echo "disabled, error: $TEXT1" ;;
    other-error:sd2:*) echo "disabled, error: $TEXT2" ;;
    other-error:*) echo disabled ;;
    leftovers:sd1:*) echo "enabled, error: $TEXT_OWN" ;;
    leftovers:mp2:any) echo enabled ;;
    leftovers:*) echo absent ;;
  esac
}
want_state() {  # MODE KEY
  case $1:$2 in
    after-switch:sd1) echo "not loaded, taken by $P1@$CPO" ;;
    after-switch:sd2) echo "not loaded, taken by $P2@$CPO" ;;
    after-switch:*) echo enabled ;;
    *:sd*) echo enabled ;;
    after-deletion:*) echo disabled ;;
    after-uninstall:*) echo absent ;;
  esac
}
for form in switch deletion uninstall other-error leftovers; do
  for mode in after-switch after-deletion after-uninstall; do
    lines="$WORK/lists/lines-$form-as-$mode"
    {
      echo "ok: rust-analyzer-lsp@$CPO (user): enabled"
      echo "ok: rust-analyzer-lsp@$CPO (project): enabled,enabled,enabled"
      echo "ok: cc-plugin-you-should-know@builtin: enabled"
      for k in sd1 sd2 mp1 mp2 serena; do
        # A copy is checked at any scope. A marketplace entry is checked at user scope, except after the uninstall, where
        # it must be absent at any scope.
        scope=any label=${ID[$k]}
        case $k in sd*) ;; *) if [ "$mode" != after-uninstall ]; then scope=user label="$label (user)"; fi ;; esac
        g=$(got_state "$form" "$k" "$scope") w=$(want_state "$mode" "$k")
        if [ "$g" = "$w" ]; then echo "ok: $label: $g"; else echo "WRONG: $label: $g, expected $w"; fi
      done
    } >"$lines"
    nwrong=$(grep -c '^WRONG: ' "$lines" || true)
    if [ "$nwrong" -eq 0 ]; then st=0 text="PASS: 8 entries match $mode"; else st=1 text="FAIL: $nwrong of 8 entries do not match $mode"; fi
    run_case "$form-as-$mode" check-plugin-list.sh "$L/$form.json" 0 "" "$st" "$text" "$lines" \
      "plugin list --json" -- "$mode" "$L/names.txt"
  done
done

if [ "${#problems[@]}" -eq 0 ]; then pass "$cases cases as expected for plugin-action.sh and check-plugin-list.sh at $src"; fi
fail "${#problems[@]} of $cases cases not as expected for plugin-action.sh and check-plugin-list.sh at $src: ${problems[*]}"
