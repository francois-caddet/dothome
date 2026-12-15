#!/usr/bin/env bash
# Test of check-repo-settings.sh: the settings files it reads from its three sources, the entries it finds, its
# positive control, and its refusals, on a scratch home folder the test builds.
# It never touches ~/.claude, ~/.claude.json or a real settings file:
#   - every file it gives the script is one it wrote in its own scratch folder (make_workdir);
#   - every run has HOME (the scratch home), CLAUDE_CONFIG_DIR (its .claude) and TMPDIR exported to folders of the case
#     under that scratch folder, and TEST_SCRATCH_DIR exported to the scratch folder itself (only the leaky stand-in of
#     the red runs reads it);
#   - before each run, every path it passes, in the arguments or in the environment, must resolve (realpath -m) to the
#     scratch folder or below it: otherwise COULD NOT RUN, with nothing run.
# Usage: test-check-repo-settings.sh REVISION|worktree
#   check-repo-settings.sh and lib/common.sh are taken from REVISION of this repository, or from its working tree, and
#   copied into the scratch folder, where they run.
# The scratch home H of each case (--depth 6 unless the case says otherwise; depths count as find -maxdepth does, the
# file included):
#   H/.claude.json             projects: H/work/ctl-a, H/work/listed-a and H/gone/repo (which does not exist), and a
#                              planted account value
#   H/.claude/plugins/installed_plugins.json  project-scope records of the control id planted-control@... for
#                              H/work/ctl-a and H/work/deep/er/ctl-b, one of other-plugin@... for H/work/rec-a, and
#                              user-scope records
#   H/work/{ctl-a,listed-a,rec-a,search-a}/.claude/  settings.json and settings.local.json, depth 4; search-a is listed
#                              by neither source
#   H/work/deep/er/ctl-b/.claude/  the same, depth 6
#   H/.hidden/repo/.claude/settings.json  under a hidden top-level folder
#   The two control repositories' settings.json hold the control key; no file holds an entry for the names
#   (planted-not-a-plugin-1 to -3, which no marketplace holds) unless the case plants one.
# Cases and their expected results:
#   clean            PASS "10 settings files read (4 from FILE, 6 from the install records, 10 found by the search;
#                    1 listed paths skipped); no entry for the 3 plugins; the control seen in 2 repositories", with
#                    "skipped: H/gone/repo (does not exist)", both control lines, and the read lines of four files
#                    naming their sources
#   hit-claude-json  a true entry in a repository listed only by .claude.json, beyond --depth: FAIL "1 entries for the 3
#                    plugins in 1 settings files", naming it in a FOUND line
#   hit-records      the same, in a repository listed only by a project-scope record
#   hit-search       an entry in a repository listed by neither, within --depth: the same
#   hit-false-local  a false entry in a .claude/settings.local.json: the same
#   hidden           an entry only under H/.hidden: PASS, the same line as clean, no FOUND line
#   not-json         a settings file that is not JSON, holding a planted value: COULD NOT RUN naming the file; the value
#                    is not in the output
#   unreadable       a settings file with mode 000: COULD NOT RUN naming it. Then, that file readable again, a
#                    repository listed only by .claude.json, outside H so that the search cannot see it, whose .claude
#                    folder has mode 000 and holds an entry for a name: COULD NOT RUN naming its two settings files,
#                    each with a line "cannot read: PATH (claude.json): a folder on the way cannot be searched", no
#                    skipped line for them, and the repository unchanged after the run. Then a listed repository
#                    whose PARENT folder has mode 000, holding an entry: the same two lines, and no skipped line for
#                    the project path or its files. Then a listed repository, outside H, whose settings.json is a
#                    symbolic link to nothing: a link counts as existing, so "cannot read: PATH (claude.json): it
#                    cannot be opened for reading" and COULD NOT RUN naming it, no skipped line for it, and "skipped:
#                    ... settings.local.json (does not exist)" beside it. Then a folder under H that its owner can
#                    enter but not list (mode 0300), holding a repository that neither source lists, with an entry:
#                    COULD NOT RUN "the home search could not read every folder", no FOUND line
#   shallow          --depth 5, so the control repository H/work/deep/er/ctl-b is beyond it: COULD NOT RUN "the home
#                    search did not reach", naming its settings.json
#   no-control       --control names an id with a user-scope record only: COULD NOT RUN "no project-scope record of ID"
#   home-listed      .claude.json lists "H/." and a project-scope record of other-plugin has "H/." as its projectPath;
#                    H/.claude/settings.json holds a true entry for a name and a planted value, H/.claude/
#                    settings.local.json another key only: PASS "11 settings files read (5 ..., 7 ..., 10 ...; 2 listed
#                    paths skipped) ...", exactly one "skipped: H/.claude/settings.json (the user-scope settings file)"
#                    line, "read: H/.claude/settings.local.json (claude.json, records)", no FOUND line, and the planted
#                    value not in the output
# In every case the planted account value of .claude.json is not in the output, and the scratch home is unchanged after
# the run: a listing of each entry's path, type, mode, size and modification time, and the sha256 of each file the test
# can read (not the mode-000 file), taken before and after (around the chmod for unreadable's mode-0300 run, which that
# listing cannot read either). Each assertion that fails gets its own WRONG line.
# PASS when every case gives its expected result; FAIL names the others; COULD NOT RUN when a case cannot be set up or
# its plant did not happen.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

[ $# -eq 1 ] || could_not_run "usage: test-check-repo-settings.sh REVISION|worktree"
src=$1
make_workdir
SCR=$(realpath -e -- "$WORK") || could_not_run "cannot resolve the scratch folder $WORK"
mkdir -p "$WORK/src/lib" "$WORK/cases" || could_not_run "cannot make the scratch folders"
for f in check-repo-settings.sh lib/common.sh; do
  if [ "$src" = worktree ]; then
    cp "$REPO_ROOT/scripts/$f" "$WORK/src/$f" || could_not_run "cannot copy scripts/$f from the working tree"
  else
    git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$WORK/src/$f" || could_not_run "no scripts/$f at $src"
  fi
done
chmod 755 "$WORK/src/check-repo-settings.sh"
echo "check-repo-settings.sh under test: $src (sha256 $(sha256sum "$WORK/src/check-repo-settings.sh" | cut -c1-16))"

CPO=claude-plugins-official
P1=planted-not-a-plugin-1 P2=planted-not-a-plugin-2 P3=planted-not-a-plugin-3
CTL="planted-control@$CPO"
OTHER="other-plugin@$CPO"
ACCOUNT=planted-account-9b-r31@invalid.example
NOTJSON=planted-value-9b-not-json
HOMEPLANT=planted-value-9b-home-settings

problems=()
cases=0
nwrong=0
cname="" d="" H="" HR=""
begin() {
  cname=$1
  cases=$((cases + 1))
  nwrong=0
  d="$WORK/cases/$cname"
  H="$d/home"
  mkdir -p "$H/.claude/plugins" "$d/tmp" || could_not_run "case $cname: cannot make its folders"
  HR=$(realpath -m -- "$H")
  echo "case $cname:"
}
wrong() {
  echo "WRONG: case $cname: $*"
  nwrong=$((nwrong + 1))
}
end() {
  if [ "$nwrong" -eq 0 ]; then echo "case $cname: as expected"; else problems+=("$cname"); fi
}
# PATH...: each must resolve (realpath -m) to the scratch folder or below it.
inside() {
  local p r
  for p in "$@"; do
    r=$(realpath -m -- "$p") || return 1
    case $r in
      "$SCR" | "$SCR"/*) ;;
      *) echo "    $p resolves to $r, outside the scratch folder $SCR"; return 1 ;;
    esac
  done
}
# FILE TEXT: writes TEXT and a line break to FILE, making its folder.
put() {
  mkdir -p "$(dirname -- "$1")" && printf '%s\n' "$2" >"$1" || could_not_run "case $cname: cannot write $1"
}
# PROJECT_PATH...: H/.claude.json, with these projects and the planted account value.
claude_json() {
  jq -n --arg acct "$ACCOUNT" '{numStartups: 3, oauthAccount: {emailAddress: $acct, displayName: $acct},
      projects: (reduce $ARGS.positional[] as $p ({}; .[$p] = {allowedTools: [], hasTrustDialogAccepted: true}))}' \
    --args "$@" >"$H/.claude.json" || could_not_run "case $cname: cannot write $H/.claude.json"
}
# ID SCOPE PROJECT_PATH, one triple per record (PROJECT_PATH "-" at user scope): H/.claude/plugins/installed_plugins.json
# in the form Claude Code 2.1.337 writes.
installed() {
  jq -n --arg h "$H" '[$ARGS.positional as $a | range(0; $a | length; 3) as $i | $a[$i:$i + 3]]
      | {version: 2, plugins: (reduce .[] as $r ({}; .[$r[0]] += [
          {scope: $r[1], installPath: "\($h)/.claude/plugins/cache/\($r[0])/1.0.0", version: "1.0.0",
           installedAt: "2026-03-19T20:14:06.806Z", lastUpdated: "2026-03-19T20:14:06.806Z", gitCommitSha: "0000000"}
          + (if $r[1] == "project" then {projectPath: $r[2]} else {} end)]))}' \
    --args "$@" >"$H/.claude/plugins/installed_plugins.json" \
    || could_not_run "case $cname: cannot write the install records"
}
BASE_RECORDS=()
base_home() {
  put "$H/work/ctl-a/.claude/settings.json" "{\"enabledPlugins\": {\"$CTL\": true}}"
  put "$H/work/ctl-a/.claude/settings.local.json" '{"permissions": {"allow": ["Bash(ls)"]}}'
  put "$H/work/deep/er/ctl-b/.claude/settings.json" "{\"enabledPlugins\": {\"$CTL\": true, \"other-thing@another-marketplace\": false}}"
  put "$H/work/deep/er/ctl-b/.claude/settings.local.json" '{"enabledPlugins": {}}'
  put "$H/work/listed-a/.claude/settings.json" '{"model": "opus"}'
  put "$H/work/listed-a/.claude/settings.local.json" "{\"enabledPlugins\": {\"$OTHER\": true}}"
  put "$H/work/rec-a/.claude/settings.json" "{\"enabledPlugins\": {\"$OTHER\": true}}"
  put "$H/work/rec-a/.claude/settings.local.json" '{}'
  put "$H/work/search-a/.claude/settings.json" '{"enabledPlugins": {"another-plugin@another-marketplace": true}}'
  put "$H/work/search-a/.claude/settings.local.json" '{"permissions": {}}'
  put "$H/.hidden/repo/.claude/settings.json" '{"enabledPlugins": {}}'
  BASE_RECORDS=("$CTL" user - "$CTL" project "$H/work/ctl-a" "$CTL" project "$H/work/deep/er/ctl-b"
    "$OTHER" project "$H/work/rec-a" "$P1@$CPO" user -)
  BASE_PROJECTS=("$H/work/ctl-a" "$H/work/listed-a" "$H/gone/repo")
}
# The settings files a search of H reaches at DEPTH, outside its hidden top-level folders.
reached() {
  (cd "$H" && find . -mindepth 1 -maxdepth "$1" -path './.*' -prune -o -type f -print) | sed 's|^\./||'
}
# DIR OUT: the listing of DIR: each entry's path, type, mode, size and modification time, then the sha256 of each
# regular file the test can read.
listing() {
  local dir=$1 out=$2 p
  find "$dir" -printf '%P\t%y\t%m\t%s\t%T@\n' >"$out.raw" || return 1
  find "$dir" -type f -print0 >"$out.files" || return 1
  LC_ALL=C sort "$out.raw" >"$out" || return 1
  while IFS= read -r -d '' p; do
    if [ -r "$p" ]; then printf '%s\t%s\n' "${p#"$dir"/}" "$(sha256sum <"$p" | cut -c1-64)"; fi
  done <"$out.files" | LC_ALL=C sort >>"$out"
}
# The scratch home's listings $d/list.before and $d/list.after: the same, or a WRONG line naming what changed.
home_unchanged() {
  local changed
  if ! cmp -s "$d/list.before" "$d/list.after"; then
    changed=$({ diff "$d/list.before" "$d/list.after" || true; } | sed -n 's/^[<>] //p' | cut -f1 | LC_ALL=C sort -u | sed 's|^$|.|' | paste -sd ' ')
    wrong "the scratch home changed during the run: $changed"
  fi
}
# OUT DEPTH CONTROL NAME_ARGUMENT...: runs the script under test on H with the case's environment; its status goes to
# st. The paths it passes are checked first; the scratch home must be unchanged after the run, and the planted account
# value must not be in the output. With OWN_LISTING set, the caller lists H and calls home_unchanged itself.
OWN_LISTING=""
st=0
run_script() {
  local out=$1 depth=$2 ctl=$3 a changed
  shift 3
  local -a paths=("$H" "$H/.claude.json" "$H/.claude/plugins/installed_plugins.json" "$H/.claude" "$d/tmp" "$WORK")
  for a in "$@"; do
    case $a in @*) paths+=("${a#@}") ;; esac
  done
  inside "${paths[@]}" || could_not_run "case $cname: a path it would pass is outside the scratch folder; nothing was run"
  if [ -z "$OWN_LISTING" ]; then
    listing "$H" "$d/list.before" || could_not_run "case $cname: cannot list the scratch home"
  fi
  st=0
  HOME="$H" CLAUDE_CONFIG_DIR="$H/.claude" TMPDIR="$d/tmp" TEST_SCRATCH_DIR="$WORK" \
    "$WORK/src/check-repo-settings.sh" --home "$H" --claude-json "$H/.claude.json" \
    --installed "$H/.claude/plugins/installed_plugins.json" --depth "$depth" --control "$ctl" "$@" \
    </dev/null >"$out" 2>&1 || st=$?
  sed 's/^/    /' "$out"
  echo "    check-repo-settings.sh ended with status $st"
  if [ -z "$OWN_LISTING" ]; then
    listing "$H" "$d/list.after" || could_not_run "case $cname: cannot list the scratch home after the run"
    home_unchanged
  fi
  if grep -qF -- "$ACCOUNT" "$out"; then wrong "the planted account value is in the output"; fi
}
want_status() { [ "$st" = "$1" ] || wrong "status $st, not $1"; }
want_line() { grep -qxF -- "$1" "$d/out" || wrong "no line \"$1\""; }
# TEXT: a COULD NOT RUN line holding TEXT.
want_cnr() {
  awk -v t="$1" 'index($0, "COULD NOT RUN: ") == 1 && index($0, t) { f = 1 } END { exit !f }' "$d/out" \
    || wrong "no COULD NOT RUN line holding \"$1\""
}
no_found() { if grep -q '^FOUND: ' "$d/out"; then wrong "a FOUND line"; fi; }
# PATH ID: the plant is an entry FAIL must name.
want_found() {
  want_status 1
  want_line "FAIL: 1 entries for the 3 plugins in 1 settings files"
  want_line "FOUND: $1: $2"
  [ "$(grep -c '^FOUND: ' "$d/out")" = 1 ] || wrong "not exactly one FOUND line"
}
clean_pass() {
  echo "PASS: 10 settings files read (4 from $H/.claude.json, 6 from the install records, 10 found by the search; 1 listed paths skipped); no entry for the 3 plugins; the control seen in 2 repositories"
}

begin clean
base_home
claude_json "${BASE_PROJECTS[@]}"
installed "${BASE_RECORDS[@]}"
reached 6 >"$d/reached"
[ "$(grep -c '/\.claude/settings' "$d/reached")" = 10 ] || could_not_run "case $cname: the search at depth 6 does not reach 10 settings files"
[ ! -e "$H/gone/repo" ] || could_not_run "case $cname: $H/gone/repo exists"
printf '%s\n' "$P1" "$P2" "$P3" >"$d/names.txt"
run_script "$d/out" 6 "$CTL" "@$d/names.txt"
want_status 0
want_line "$(clean_pass)"
want_line "skipped: $HR/gone/repo (does not exist)"
want_line "control: $HR/work/ctl-a/.claude/settings.json: $CTL seen by the home search"
want_line "control: $HR/work/deep/er/ctl-b/.claude/settings.json: $CTL seen by the home search"
want_line "read: $HR/work/ctl-a/.claude/settings.json (claude.json, records, search)"
want_line "read: $HR/work/deep/er/ctl-b/.claude/settings.json (records, search)"
want_line "read: $HR/work/listed-a/.claude/settings.local.json (claude.json, search)"
want_line "read: $HR/work/search-a/.claude/settings.json (search)"
no_found
end

begin hit-claude-json
base_home
far="$H/work/deep/er/far/hcj"
put "$far/.claude/settings.json" "{\"enabledPlugins\": {\"$P1@$CPO\": true}}"
claude_json "${BASE_PROJECTS[@]}" "$far"
installed "${BASE_RECORDS[@]}"
reached 6 >"$d/reached"
if grep -q 'far/hcj' "$d/reached"; then could_not_run "case $cname: the search at depth 6 reaches $far"; fi
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
want_found "$HR/work/deep/er/far/hcj/.claude/settings.json" "$P1@$CPO"
want_line "read: $HR/work/deep/er/far/hcj/.claude/settings.json (claude.json)"
end

begin hit-records
base_home
far="$H/work/deep/er/far/hrec"
put "$far/.claude/settings.json" "{\"enabledPlugins\": {\"$P2@$CPO\": true}}"
claude_json "${BASE_PROJECTS[@]}"
installed "${BASE_RECORDS[@]}" "$OTHER" project "$far"
reached 6 >"$d/reached"
if grep -q 'far/hrec' "$d/reached"; then could_not_run "case $cname: the search at depth 6 reaches $far"; fi
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
want_found "$HR/work/deep/er/far/hrec/.claude/settings.json" "$P2@$CPO"
want_line "read: $HR/work/deep/er/far/hrec/.claude/settings.json (records)"
end

begin hit-search
base_home
put "$H/work/hs/.claude/settings.json" "{\"enabledPlugins\": {\"$P3@$CPO\": true}}"
claude_json "${BASE_PROJECTS[@]}"
installed "${BASE_RECORDS[@]}"
reached 6 >"$d/reached"
grep -qx 'work/hs/.claude/settings.json' "$d/reached" || could_not_run "case $cname: the search at depth 6 does not reach work/hs"
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
want_found "$HR/work/hs/.claude/settings.json" "$P3@$CPO"
want_line "read: $HR/work/hs/.claude/settings.json (search)"
end

begin hit-false-local
base_home
put "$H/work/hfl/.claude/settings.local.json" "{\"enabledPlugins\": {\"$P1@$CPO\": false}}"
claude_json "${BASE_PROJECTS[@]}"
installed "${BASE_RECORDS[@]}"
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
want_found "$HR/work/hfl/.claude/settings.local.json" "$P1@$CPO"
end

begin hidden
base_home
put "$H/.hidden/repo/.claude/settings.json" "{\"enabledPlugins\": {\"$P2@$CPO\": true}}"
claude_json "${BASE_PROJECTS[@]}"
installed "${BASE_RECORDS[@]}"
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
want_status 0
want_line "$(clean_pass)"
no_found
end

begin not-json
base_home
bad="$H/work/search-a/.claude/settings.json"
put "$bad" "{\"env\": {\"PLANT\": \"$NOTJSON\"}, \"enabledPlugins\": {"
if jq -e . "$bad" >/dev/null 2>&1; then could_not_run "case $cname: the planted file is JSON"; fi
claude_json "${BASE_PROJECTS[@]}"
installed "${BASE_RECORDS[@]}"
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
want_status 2
want_cnr "$HR/work/search-a/.claude/settings.json"
if grep -qF -- "$NOTJSON" "$d/out"; then wrong "the planted value of the file that is not JSON is in the output"; fi
end

begin unreadable
base_home
bad="$H/work/search-a/.claude/settings.local.json"
chmod 000 "$bad" || could_not_run "case $cname: cannot set mode 000"
if cat "$bad" >/dev/null 2>&1; then could_not_run "case $cname: the mode-000 file can still be read"; fi
claude_json "${BASE_PROJECTS[@]}"
installed "${BASE_RECORDS[@]}"
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
want_status 2
want_cnr "$HR/work/search-a/.claude/settings.local.json"
# Then a repository behind a folder that cannot be searched: whether its settings files exist cannot be seen, so they
# cannot be read, and "does not exist" would hide the entry planted in one.
chmod 644 "$bad" || could_not_run "case $cname: cannot make $bad readable again"
nl="$d/elsewhere/nolook"
inside "$nl" || could_not_run "case $cname: $nl is outside the scratch folder"
put "$nl/.claude/settings.json" "{\"enabledPlugins\": {\"$P1@$CPO\": true}}"
put "$nl/.claude/settings.local.json" '{}'
claude_json "${BASE_PROJECTS[@]}" "$nl"
NLR=$(realpath -m -- "$nl")
listing "$d/elsewhere" "$d/elsewhere.before" || could_not_run "case $cname: cannot list $d/elsewhere"
chmod 000 "$nl/.claude" || could_not_run "case $cname: cannot set mode 000 on $nl/.claude"
if [ -e "$nl/.claude/settings.json" ] || [ ! -d "$nl/.claude" ]; then
  could_not_run "case $cname: $nl/.claude can still be searched, or is gone"
fi
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
chmod 755 "$nl/.claude" || could_not_run "case $cname: cannot make $nl/.claude searchable again"
[ "$st" = 2 ] || wrong "the folder that cannot be searched: status $st, not 2"
for n in settings.json settings.local.json; do
  want_line "cannot read: $NLR/.claude/$n (claude.json): a folder on the way cannot be searched"
  want_cnr "$NLR/.claude/$n"
  if grep -qF -- "skipped: $NLR/.claude/$n" "$d/out"; then wrong "a skipped line for $NLR/.claude/$n"; fi
done
listing "$d/elsewhere" "$d/elsewhere.after" || could_not_run "case $cname: cannot list $d/elsewhere after the run"
cmp -s "$d/elsewhere.before" "$d/elsewhere.after" || wrong "the repository outside H changed during the run"
# Then a repository whose parent folder cannot be searched: the project path itself cannot be seen, and "does not
# exist" for it would hide its two files.
lp="$d/elsewhere/locked/proj"
inside "$lp" || could_not_run "case $cname: $lp is outside the scratch folder"
put "$lp/.claude/settings.json" "{\"enabledPlugins\": {\"$P2@$CPO\": true}}"
put "$lp/.claude/settings.local.json" '{}'
claude_json "${BASE_PROJECTS[@]}" "$lp"
LPR=$(realpath -m -- "$lp")
listing "$d/elsewhere" "$d/elsewhere.before" || could_not_run "case $cname: cannot list $d/elsewhere"
chmod 000 "$d/elsewhere/locked" || could_not_run "case $cname: cannot set mode 000 on $d/elsewhere/locked"
if [ -e "$lp" ] || [ ! -d "$d/elsewhere/locked" ]; then
  could_not_run "case $cname: $d/elsewhere/locked can still be searched, or is gone"
fi
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
chmod 755 "$d/elsewhere/locked" || could_not_run "case $cname: cannot make $d/elsewhere/locked searchable again"
[ "$st" = 2 ] || wrong "the parent folder that cannot be searched: status $st, not 2"
for n in settings.json settings.local.json; do
  want_line "cannot read: $LPR/.claude/$n (claude.json): a folder on the way cannot be searched"
  want_cnr "$LPR/.claude/$n"
done
if grep -qF -- "skipped: $LPR" "$d/out"; then wrong "a skipped line for $LPR or one of its files"; fi
listing "$d/elsewhere" "$d/elsewhere.after" || could_not_run "case $cname: cannot list $d/elsewhere after the run"
cmp -s "$d/elsewhere.before" "$d/elsewhere.after" || wrong "the repositories outside H changed during the run"
# Then a listed repository whose settings.json is a symbolic link to nothing: a link counts as existing, so the file is
# read, and cannot be.
dl="$d/elsewhere/dangling"
inside "$dl" || could_not_run "case $cname: $dl is outside the scratch folder"
mkdir -p "$dl/.claude" && ln -s "$dl/.claude/no-such-file.json" "$dl/.claude/settings.json" \
  || could_not_run "case $cname: cannot make the link to nothing"
if [ -e "$dl/.claude/settings.json" ] || [ ! -L "$dl/.claude/settings.json" ] || [ -e "$dl/.claude/settings.local.json" ]; then
  could_not_run "case $cname: $dl/.claude/settings.json is not a link to nothing, or settings.local.json exists"
fi
claude_json "${BASE_PROJECTS[@]}" "$dl"
DLR=$(realpath -m -- "$dl")
listing "$d/elsewhere" "$d/elsewhere.before" || could_not_run "case $cname: cannot list $d/elsewhere"
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
[ "$st" = 2 ] || wrong "the link to nothing: status $st, not 2"
want_line "cannot read: $DLR/.claude/settings.json (claude.json): it cannot be opened for reading"
want_cnr "$DLR/.claude/settings.json"
if grep -qF -- "skipped: $DLR/.claude/settings.json" "$d/out"; then wrong "a skipped line for $DLR/.claude/settings.json"; fi
want_line "skipped: $DLR/.claude/settings.local.json (does not exist)"
listing "$d/elsewhere" "$d/elsewhere.after" || could_not_run "case $cname: cannot list $d/elsewhere after the run"
cmp -s "$d/elsewhere.before" "$d/elsewhere.after" || wrong "the repositories outside H changed during the run"
# Then a folder under H that its owner can enter but not list (mode 0300), holding a repository that neither source
# lists, with an entry: the home search cannot read that folder, which must stop the run rather than hide the entry.
# The test's listing of H cannot read it either, so H is listed before the chmod and after the mode is restored.
nls="$H/work/nolist"
put "$nls/repo/.claude/settings.json" "{\"enabledPlugins\": {\"$P3@$CPO\": true}}"
claude_json "${BASE_PROJECTS[@]}"
reached 6 >"$d/reached"
grep -qx 'work/nolist/repo/.claude/settings.json' "$d/reached" || could_not_run "case $cname: the search at depth 6 does not reach $nls/repo"
listing "$H" "$d/list.before" || could_not_run "case $cname: cannot list the scratch home"
chmod 0300 "$nls" || could_not_run "case $cname: cannot set mode 0300 on $nls"
if ls -- "$nls" >/dev/null 2>&1 || [ ! -f "$nls/repo/.claude/settings.json" ]; then
  could_not_run "case $cname: $nls can still be listed, or cannot be entered"
fi
OWN_LISTING=1
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
OWN_LISTING=""
chmod 755 "$nls" || could_not_run "case $cname: cannot make $nls readable again"
listing "$H" "$d/list.after" || could_not_run "case $cname: cannot list the scratch home after the run"
home_unchanged
[ "$st" = 2 ] || wrong "the folder that cannot be listed: status $st, not 2"
want_cnr "the home search could not read every folder under $HR"
no_found
end

begin shallow
base_home
claude_json "${BASE_PROJECTS[@]}"
installed "${BASE_RECORDS[@]}"
reached 5 >"$d/reached"
if grep -q 'ctl-b' "$d/reached"; then could_not_run "case $cname: the search at depth 5 reaches ctl-b"; fi
grep -qx 'work/ctl-a/.claude/settings.json' "$d/reached" || could_not_run "case $cname: the search at depth 5 does not reach ctl-a"
run_script "$d/out" 5 "$CTL" "$P1" "$P2" "$P3"
want_status 2
want_cnr "the home search did not reach"
want_cnr "$HR/work/deep/er/ctl-b/.claude/settings.json"
end

begin no-control
base_home
claude_json "${BASE_PROJECTS[@]}"
installed "${BASE_RECORDS[@]}" "planted-no-record@$CPO" user -
run_script "$d/out" 6 "planted-no-record@$CPO" "$P1" "$P2" "$P3"
want_status 2
want_cnr "no project-scope record of planted-no-record@$CPO"
end

begin home-listed
base_home
put "$H/.claude/settings.json" "{\"env\": {\"PLANT\": \"$HOMEPLANT\"}, \"enabledPlugins\": {\"$P2@$CPO\": true}}"
put "$H/.claude/settings.local.json" "{\"enabledPlugins\": {\"other-thing@$CPO\": true}}"
claude_json "${BASE_PROJECTS[@]}" "$H/."
installed "${BASE_RECORDS[@]}" "$OTHER" project "$H/."
[ "$(jq -r --arg p "$H/." '.projects | has($p)' "$H/.claude.json")" = true ] || could_not_run "case $cname: .claude.json does not list $H/."
run_script "$d/out" 6 "$CTL" "$P1" "$P2" "$P3"
want_status 0
want_line "PASS: 11 settings files read (5 from $H/.claude.json, 7 from the install records, 10 found by the search; 2 listed paths skipped); no entry for the 3 plugins; the control seen in 2 repositories"
[ "$(grep -cxF -- "skipped: $HR/.claude/settings.json (the user-scope settings file)" "$d/out")" = 1 ] \
  || wrong "not exactly one line \"skipped: $HR/.claude/settings.json (the user-scope settings file)\""
want_line "read: $HR/.claude/settings.local.json (claude.json, records)"
no_found
if grep -qF -- "$HOMEPLANT" "$d/out"; then wrong "the planted value of the home's settings.json is in the output"; fi
end

if [ "${#problems[@]}" -eq 0 ]; then pass "$cases cases as expected for check-repo-settings.sh at $src"; fi
fail "${#problems[@]} of $cases cases not as expected for check-repo-settings.sh at $src: ${problems[*]}"
