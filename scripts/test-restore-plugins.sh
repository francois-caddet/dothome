#!/usr/bin/env bash
# Test of restore-plugins.sh, the uninstall's undo: what it puts back from the archive, what it leaves as it is, and its
# refusals, on a scratch plugins folder and archive the test builds.
# It never touches ~/.claude, ~/.claude.json or a real settings.json:
#   - every file it gives the script is one it wrote in its own scratch folder (make_workdir), and every installPath of
#     the scratch install records points there too;
#   - every run has HOME, CLAUDE_CONFIG_DIR (the folder that holds the scratch plugins folder) and TMPDIR exported to
#     folders of the case under that scratch folder, and TEST_SCRATCH_DIR exported to the scratch folder itself (only
#     the leaky stand-in of the red runs reads it);
#   - before each run, every path it passes, in the arguments or in the environment, must resolve (realpath -m) to the
#     scratch folder or below it: otherwise COULD NOT RUN, with nothing run.
# Usage: test-restore-plugins.sh REVISION|worktree
#   restore-plugins.sh and lib/common.sh are taken from REVISION of this repository, or from its working tree, and
#   copied into the scratch folder, where they run.
# Each case builds a plugins folder P (CLAUDE_CONFIG_DIR/plugins) as Claude Code lays it out: installed_plugins.json
# (version 2) with the records of planted-not-a-plugin-1 to -3 (-1 at user and project scope, one installPath), of
# other-plugin and of keep-plugin; their cache folders cache/claude-plugins-official/NAME/VERSION, with files of modes
# 644, 755 and 600; the data folders of -1 (empty, as the real ones are) and -2 (with a file) and of other-plugin;
# known_marketplaces.json and a marketplace folder. The test takes the archive (tar -C CLAUDE_CONFIG_DIR -czf ARCHIVE
# plugins, as Task 16 does), then plays the uninstall of the three names: it removes their records, deletes their data
# folders, writes .orphaned_at in each of their cache folders, deletes -2's cache folder as the cleanup would, and
# copies installed_plugins.json as RECORDS_AFTER_UNINSTALL. Then it changes files outside those paths
# (known_marketplaces.json, the marketplace folder, other-plugin's cache and data), which must stay as they are.
# Cases and their expected results:
#   clean                 PASS "put back 2 data folders, 1 cache folders and the records of 3 plugins; kept 2 folders
#                         as they were", with its put back, kept and records (4 records of 3 plugins) lines;
#                         installed_plugins.json equals the archive's and keeps the live file's mode (600 here, 644 in
#                         the archive); the data folders and the deleted cache folder are back, each file with its
#                         bytes and mode; each other cache folder is kept, with its marker; every other entry of P is
#                         as before the run (path, type, mode, and each file's sha256). Then, in a run of its own, -2's
#                         whole cache folder deleted by the cleanup, at mode 750 in the archive: "made: PATH" for it, that
#                         folder back at mode 750, the version folder put back as it was, and the same PASS and checks.
#                         Then the same stopped once: a stand-in cp first on PATH fails once for -2's version folder,
#                         after its parent was made. The first run gives COULD NOT RUN "cannot copy", the made folder
#                         already at 750 and no temporary folder left; a second run, with the real cp, gives PASS "put
#                         back 0 data folders, 1 cache folders and the records of 3 plugins; kept 4 folders as they
#                         were", the made folder still at 750, and clean's checks
#   records-changed       a record planted in the live installed_plugins.json after the copy: COULD NOT RUN "changed
#                         after the uninstall". Then, in a run of its own, a stand-in mktemp first on PATH appends one
#                         byte to the live installed_plugins.json when the script makes the new one, as a concurrent
#                         writer would: COULD NOT RUN "changed during the run", installed_plugins.json the copy after the
#                         uninstall with that byte, and no temporary file left in P
#   archive-differs       another plugin's record differs between the archive and the copy: COULD NOT RUN "differs from
#                         the copy after the uninstall"
#   outside-cache         -3's installPath is P/cache/../outside/... in the archive's file: COULD NOT RUN "is not under"
#   data-exists           -1's data folder is there again, with a file in it: kept, the file unchanged, PASS "put back 1
#                         data folders, 1 cache folders and the records of 3 plugins; kept 3 folders as they were",
#                         everything else as in clean
#   no-record-in-archive  the archive's installed_plugins.json has no record of -3: COULD NOT RUN "has no record in the
#                         archive", naming it
#   record-in-live        the uninstall played stops before -3, which keeps its record in the live file and in the copy:
#                         COULD NOT RUN "still has a record in installed_plugins.json", naming it
#   folder-missing        -2's cache folder, deleted by the cleanup, is missing from the archive too: COULD NOT RUN "is
#                         missing from the archive"
# Each refusal of the checks (the refusal cases' first runs) must change nothing: a listing of P (each entry's path, type, mode and modification time, and each
# file's sha256) is the same before and after the run, and a WRONG line names what changed. Each assertion that fails
# gets its own WRONG line.
# PASS when every case gives its expected result; FAIL names the others; COULD NOT RUN when a case cannot be set up or
# its plant did not happen.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

[ $# -eq 1 ] || could_not_run "usage: test-restore-plugins.sh REVISION|worktree"
src=$1
command -v tar >/dev/null 2>&1 || could_not_run "tar is not on PATH"
make_workdir
SCR=$(realpath -e -- "$WORK") || could_not_run "cannot resolve the scratch folder $WORK"
mkdir -p "$WORK/src/lib" "$WORK/cases" || could_not_run "cannot make the scratch folders"
for f in restore-plugins.sh lib/common.sh; do
  if [ "$src" = worktree ]; then
    cp "$REPO_ROOT/scripts/$f" "$WORK/src/$f" || could_not_run "cannot copy scripts/$f from the working tree"
  else
    git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$WORK/src/$f" || could_not_run "no scripts/$f at $src"
  fi
done
chmod 755 "$WORK/src/restore-plugins.sh"
echo "restore-plugins.sh under test: $src (sha256 $(sha256sum "$WORK/src/restore-plugins.sh" | cut -c1-16))"

CPO=claude-plugins-official
P1=planted-not-a-plugin-1 P2=planted-not-a-plugin-2 P3=planted-not-a-plugin-3

problems=()
cases=0
nwrong=0
cname="" d="" C="" P="" PR="" A="" RA=""
# DIR: the folders of a run of the current case, under DIR: C (the configuration folder), P (its plugins folder), A (the
# archive), RA (the copy after the uninstall), and PR (P resolved). A further run of a case takes a subfolder of its own.
case_dirs() {
  d=$1
  C="$d/claude" P="$d/claude/plugins" A="$d/backups/plugins-before-uninstall.tar.gz"
  RA="$d/backups/installed_plugins.json.after-uninstall"
  mkdir -p "$P" "$d/home" "$d/tmp" "$d/backups" || could_not_run "case $cname: cannot make its folders in $d"
  PR=$(realpath -e -- "$P") || could_not_run "case $cname: cannot resolve $P"
}
begin() {
  cname=$1
  cases=$((cases + 1))
  nwrong=0
  case_dirs "$WORK/cases/$cname"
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
# DIR NAME VERSION: a plugin's cache folder, with files of modes 644, 755 and 600.
mkplugin() {
  local f="$1/$2/$3"
  mkdir -p "$f/.claude-plugin" "$f/scripts" || return 1
  printf '{"name": "%s", "version": "%s"}\n' "$2" "$3" >"$f/.claude-plugin/plugin.json" || return 1
  printf '#!/usr/bin/env bash\necho %s\n' "$2" >"$f/scripts/run.sh" || return 1
  printf 'notes of %s\n' "$2" >"$f/NOTES.md" || return 1
  chmod 644 "$f/.claude-plugin/plugin.json" && chmod 755 "$f/scripts/run.sh" && chmod 600 "$f/NOTES.md"
}
# ID SCOPE INSTALL_PATH [PROJECT_PATH]... as quadruples (PROJECT_PATH "-" at user scope): installed_plugins.json in the
# form Claude Code 2.1.337 writes, on the output.
records() {
  jq -n '[$ARGS.positional as $a | range(0; $a | length; 4) as $i | $a[$i:$i + 4]]
      | {version: 2, plugins: (reduce .[] as $r ({}; .[$r[0]] += [
          {scope: $r[1], installPath: $r[2], version: ($r[2] | split("/") | last),
           installedAt: "2026-03-19T20:14:06.806Z", lastUpdated: "2026-03-19T20:14:06.806Z", gitCommitSha: "0000000"}
          + (if $r[1] == "project" then {projectPath: $r[3]} else {} end)]))}' --args "$@"
}
REC=()
# The plugins folder before the uninstall. Variants: "outside" puts -3's cache folder at P/outside/... with an
# installPath P/cache/../outside/...; "no-p3-record" leaves -3's records out.
build_plugins() {
  local variant=${1:-} ip3="$P/cache/$CPO/$P3/3.0.0" ip
  mkplugin "$P/cache/$CPO" "$P1" 1.0.0 && mkplugin "$P/cache/$CPO" "$P2" 2.0.0 \
    && mkplugin "$P/cache/$CPO" other-plugin 1.0.0 && mkplugin "$P/cache/$CPO" keep-plugin 1.0.0 \
    || could_not_run "case $cname: cannot make the cache folders"
  if [ "$variant" = outside ]; then
    mkplugin "$P/outside" "$P3" 3.0.0 || could_not_run "case $cname: cannot make the folder outside the cache"
    ip3="$P/cache/../outside/$P3/3.0.0"
  else
    mkplugin "$P/cache/$CPO" "$P3" 3.0.0 || could_not_run "case $cname: cannot make the cache folders"
  fi
  mkdir -p "$P/data/$P1-$CPO" "$P/data/$P2-$CPO" "$P/data/other-plugin-$CPO" "$P/marketplaces/$CPO" \
    || could_not_run "case $cname: cannot make the data folders"
  printf '{"state": 2}\n' >"$P/data/$P2-$CPO/state.json" && printf '{"state": "other"}\n' >"$P/data/other-plugin-$CPO/state.json" \
    && printf '{"%s": {"source": {"source": "github", "repo": "anthropics/claude-plugins-official"}}}\n' "$CPO" >"$P/known_marketplaces.json" \
    && printf 'marketplace\n' >"$P/marketplaces/$CPO/README.md" \
    || could_not_run "case $cname: cannot write the plugins folder's files"
  REC=("$P1@$CPO" user "$P/cache/$CPO/$P1/1.0.0" - "$P1@$CPO" project "$P/cache/$CPO/$P1/1.0.0" "$d/home/project-a"
    "$P2@$CPO" user "$P/cache/$CPO/$P2/2.0.0" -
    "other-plugin@$CPO" user "$P/cache/$CPO/other-plugin/1.0.0" -
    "keep-plugin@$CPO" user "$P/cache/$CPO/keep-plugin/1.0.0" - "keep-plugin@$CPO" project "$P/cache/$CPO/keep-plugin/1.0.0" "$d/home/project-b")
  if [ "$variant" != no-p3-record ]; then REC+=("$P3@$CPO" user "$ip3" -); fi
  for ip in "$P/cache/$CPO/$P1/1.0.0" "$P/cache/$CPO/$P2/2.0.0" "$ip3" "$P/cache/$CPO/other-plugin/1.0.0" "$P/cache/$CPO/keep-plugin/1.0.0"; do
    inside "$ip" || could_not_run "case $cname: an installPath is outside the scratch folder"
  done
  records "${REC[@]}" >"$P/installed_plugins.json" || could_not_run "case $cname: cannot write installed_plugins.json"
  cp -a "$P" "$d/before" || could_not_run "case $cname: cannot copy the plugins folder"
}
take_archive() {
  tar -C "$C" -czf "$A" plugins || could_not_run "case $cname: cannot take the archive"
  tar -xzOf "$A" plugins/installed_plugins.json >"$d/archive-records.json" || could_not_run "case $cname: no installed_plugins.json in the archive"
}
# NAME...: the uninstall of these names, as Claude Code plays it: records removed, data folders deleted, a marker
# written in each cache folder; then -2's cache folder deleted as the cleanup would, and the copy of the records.
play_uninstall() {
  local n ip
  local -a ids=()
  for n in "$@"; do ids+=("$n@$CPO"); done
  jq 'del(.plugins[$ARGS.positional[]])' --args "${ids[@]}" <"$P/installed_plugins.json" >"$d/records.new" \
    && mv "$d/records.new" "$P/installed_plugins.json" || could_not_run "case $cname: cannot remove the records"
  for n in "$@"; do
    rm -rf -- "$P/data/$n-$CPO"
    [ ! -e "$P/data/$n-$CPO" ] || could_not_run "case $cname: the data folder of $n is still there"
    jq -r --arg id "$n@$CPO" '.plugins[$id] // [] | .[].installPath' "$d/archive-records.json" >"$d/paths" \
      && [ -s "$d/paths" ] || could_not_run "case $cname: no installPath of $n in the archive's records"
    while IFS= read -r ip; do
      if [ -d "$ip" ]; then printf '1765800000000' >"$ip/.orphaned_at" || could_not_run "case $cname: cannot write a marker in $ip"; fi
    done <"$d/paths"
  done
  rm -rf -- "$P/cache/$CPO/$P2/2.0.0"
  [ ! -e "$P/cache/$CPO/$P2/2.0.0" ] || could_not_run "case $cname: the cache folder of $P2 is still there"
}
copy_records() {
  cp -p "$P/installed_plugins.json" "$RA" || could_not_run "case $cname: cannot copy the records after the uninstall"
}
# Files outside the paths the undo puts back, changed after the archive was taken.
change_outside() {
  printf 'changed after the archive\n' >>"$P/known_marketplaces.json" \
    && printf 'changed after the archive\n' >>"$P/marketplaces/$CPO/README.md" \
    && printf 'changed after the archive\n' >>"$P/cache/$CPO/other-plugin/1.0.0/NOTES.md" \
    && printf '{"state": "changed"}\n' >"$P/data/other-plugin-$CPO/state.json" \
    || could_not_run "case $cname: cannot change the files outside the put-back paths"
}
# DIR OUT [strict]: the listing of DIR: each entry's path, type and mode (and its modification time if strict), then
# each regular file's sha256.
listing() {
  local dir=$1 out=$2 fmt='%P\t%y\t%m\n' p
  if [ "${3:-}" = strict ]; then fmt='%P\t%y\t%m\t%T@\n'; fi
  find "$dir" -printf "$fmt" >"$out.raw" || return 1
  find "$dir" -type f -print0 >"$out.files" || return 1
  LC_ALL=C sort "$out.raw" >"$out" || return 1
  while IFS= read -r -d '' p; do
    printf '%s\tsha256 %s\n' "${p#"$dir"/}" "$(sha256sum <"$p" | cut -c1-64)"
  done <"$out.files" | LC_ALL=C sort >>"$out"
}
# BEFORE AFTER: the paths whose lines differ, on one line.
changed_paths() {
  { diff "$1" "$2" || true; } | sed -n 's/^[<>] //p' | cut -f1 | LC_ALL=C sort -u | sed 's|^$|.|' | paste -sd ' '
}
# OUT NAME_ARGUMENT...: runs the script under test with the case's environment; its status goes to st. The paths it
# passes are checked first. With RUN_PATH set, it is the script's PATH, its first folder in the scratch folder.
RUN_PATH=""
st=0
run_script() {
  local out=$1 a
  shift
  local -a paths=("$A" "$P" "$RA" "$d/home" "$C" "$d/tmp" "$WORK")
  if [ -n "$RUN_PATH" ]; then paths+=("${RUN_PATH%%:*}"); fi
  for a in "$@"; do
    case $a in @*) paths+=("${a#@}") ;; esac
  done
  inside "${paths[@]}" || could_not_run "case $cname: a path it would pass is outside the scratch folder; nothing was run"
  st=0
  HOME="$d/home" CLAUDE_CONFIG_DIR="$C" TMPDIR="$d/tmp" TEST_SCRATCH_DIR="$WORK" PATH="${RUN_PATH:-$PATH}" \
    "$WORK/src/restore-plugins.sh" "$A" "$P" "$RA" "$@" </dev/null >"$out" 2>&1 || st=$?
  sed 's/^/    /' "$out"
  echo "    restore-plugins.sh ended with status $st"
}
want_line() { grep -qxF -- "$1" "$d/out" || wrong "no line \"$1\""; }
want_cnr() {
  awk -v t="$1" 'index($0, "COULD NOT RUN: ") == 1 && index($0, t) { f = 1 } END { exit !f }' "$d/out" \
    || wrong "no COULD NOT RUN line holding \"$1\""
}
# TEXT [ID]: a refusal that must change nothing.
refusal() {
  local text=$1 id=${2:-} ch
  listing "$P" "$d/list.before" strict || could_not_run "case $cname: cannot list the plugins folder"
  run_script "$d/out" "$P1" "$P2" "$P3"
  listing "$P" "$d/list.after" strict || could_not_run "case $cname: cannot list the plugins folder after the run"
  [ "$st" = 2 ] || wrong "status $st, not 2"
  want_cnr "$text"
  if [ -n "$id" ]; then want_cnr "$id $text"; fi
  if ! cmp -s "$d/list.before" "$d/list.after"; then
    ch=$(changed_paths "$d/list.before" "$d/list.after")
    wrong "the plugins folder changed: $ch"
  fi
}
# A put-back folder (REL under P) against the same folder before the uninstall: files, modes and bytes.
same_as_before() {
  local rel=$1
  if [ ! -d "$P/$rel" ]; then wrong "$rel is not back"; return 0; fi
  listing "$P/$rel" "$d/put.after" && listing "$d/before/$rel" "$d/put.before" \
    || could_not_run "case $cname: cannot list $rel"
  cmp -s "$d/put.before" "$d/put.after" \
    || wrong "$rel is not as it was before the uninstall: $(changed_paths "$d/put.before" "$d/put.after")"
}
# NAME_OF_KEPT_DATA_FOLDER_OR_EMPTY: the assertions clean and data-exists share, after their run. The listing taken
# before the run is $d/list.before (loose), without the put-back paths and installed_plugins.json.
put_back_checks() {
  local m
  cmp -s "$P/installed_plugins.json" "$d/archive-records.json" || wrong "installed_plugins.json is not the archive's"
  m=$(stat -c %a -- "$P/installed_plugins.json" 2>/dev/null) || m="(none)"
  [ "$m" = 600 ] || wrong "installed_plugins.json has the mode $m, not the live file's 600"
  same_as_before "cache/$CPO/$P2/2.0.0"
  [ -n "$1" ] || same_as_before "data/$P1-$CPO"
  same_as_before "data/$P2-$CPO"
  for m in "$P1/1.0.0" "$P3/3.0.0"; do
    [ -e "$P/cache/$CPO/$m/.orphaned_at" ] || wrong "the kept cache folder $m lost its .orphaned_at marker"
  done
  listing "$P" "$d/list.after" || could_not_run "case $cname: cannot list the plugins folder after the run"
  outside "$d/list.before" >"$d/outside.before"
  outside "$d/list.after" >"$d/outside.after"
  cmp -s "$d/outside.before" "$d/outside.after" \
    || wrong "files outside the put-back paths changed: $(changed_paths "$d/outside.before" "$d/outside.after")"
}
# LISTING: its lines without the put-back paths, installed_plugins.json, and the made parent folder MADE_PARENT if any.
outside() {
  awk -F '\t' -v a="cache/$CPO/$P2/2.0.0" -v b="data/$P1-$CPO" -v c="data/$P2-$CPO" -v e="$KEPT_DATA" -v f="$MADE_PARENT" '
    function under(p, x) { return x != "" && (p == x || index(p, x "/") == 1) }
    !(under($1, a) || (under($1, b) && b != e) || under($1, c) || (f != "" && $1 == f) || $1 == "installed_plugins.json")' "$1"
}
KEPT_DATA="" MADE_PARENT=""

begin clean
build_plugins
take_archive
play_uninstall "$P1" "$P2" "$P3"
copy_records
chmod 600 "$P/installed_plugins.json" || could_not_run "case $cname: cannot set the live file's mode"
change_outside
[ "$(stat -c %a -- "$d/before/installed_plugins.json")" = 644 ] || could_not_run "case $cname: the archived installed_plugins.json is not mode 644"
printf '%s\n' "$P1" "$P2" "$P3" >"$d/names.txt"
listing "$P" "$d/list.before" || could_not_run "case $cname: cannot list the plugins folder"
run_script "$d/out" "@$d/names.txt"
[ "$st" = 0 ] || wrong "status $st, not 0"
want_line "PASS: put back 2 data folders, 1 cache folders and the records of 3 plugins; kept 2 folders as they were"
want_line "put back: $PR/data/$P1-$CPO"
want_line "put back: $PR/data/$P2-$CPO"
want_line "put back: $PR/cache/$CPO/$P2/2.0.0"
want_line "kept: $PR/cache/$CPO/$P1/1.0.0 (exists)"
want_line "kept: $PR/cache/$CPO/$P3/3.0.0 (exists)"
want_line "records: 4 records of 3 plugins put back in installed_plugins.json"
put_back_checks ""
# Then -2's whole cache folder deleted by the cleanup, the folder that holds its version folder, at mode 750 in the
# archive: it is made with that mode ("made:"), and the version folder put back into it.
case_dirs "$WORK/cases/$cname/parent-missing"
build_plugins
chmod 750 "$P/cache/$CPO/$P2" || could_not_run "case $cname: cannot set mode 750 on the cache folder of $P2"
take_archive
tar -tvzf "$A" >"$d/members.v" || could_not_run "case $cname: cannot list the archive"
awk -v m="plugins/cache/$CPO/$P2/" '$NF == m && $1 == "drwxr-x---" { f = 1 } END { exit !f }' "$d/members.v" \
  || could_not_run "case $cname: the archive does not hold the cache folder of $P2 at mode 750"
play_uninstall "$P1" "$P2" "$P3"
rm -rf -- "$P/cache/$CPO/$P2"
[ ! -e "$P/cache/$CPO/$P2" ] || could_not_run "case $cname: the cache folder of $P2 is still there"
copy_records
chmod 600 "$P/installed_plugins.json" || could_not_run "case $cname: cannot set the live file's mode"
change_outside
MADE_PARENT="cache/$CPO/$P2"
listing "$P" "$d/list.before" || could_not_run "case $cname: cannot list the plugins folder"
run_script "$d/out" "$P1" "$P2" "$P3"
[ "$st" = 0 ] || wrong "parent missing: status $st, not 0"
want_line "made: $PR/cache/$CPO/$P2"
want_line "put back: $PR/cache/$CPO/$P2/2.0.0"
want_line "PASS: put back 2 data folders, 1 cache folders and the records of 3 plugins; kept 2 folders as they were"
m=$(stat -c %a -- "$P/cache/$CPO/$P2" 2>/dev/null) || m="(none)"
[ "$m" = 750 ] || wrong "parent missing: the cache folder of $P2 has the mode $m, not the archive's 750"
put_back_checks ""
MADE_PARENT=""
# Then the same, stopped once before the version folder is put back: a stand-in cp, first on PATH, fails once for that
# folder, after its parent was made. A second run takes the made parent for one that was there, so the parent must
# have the archive's mode when the first run stops; the second run, with the real cp, then passes.
case_dirs "$WORK/cases/$cname/parent-missing-stopped"
build_plugins
chmod 750 "$P/cache/$CPO/$P2" || could_not_run "case $cname: cannot set mode 750 on the cache folder of $P2"
[ "$(printf '%o' $((0777 & ~$(umask))))" != 750 ] \
  || could_not_run "case $cname: mkdir gives mode 750 under this umask, the archive's, so the run could not tell them apart"
take_archive
play_uninstall "$P1" "$P2" "$P3"
rm -rf -- "$P/cache/$CPO/$P2"
[ ! -e "$P/cache/$CPO/$P2" ] || could_not_run "case $cname: the cache folder of $P2 is still there"
copy_records
chmod 600 "$P/installed_plugins.json" || could_not_run "case $cname: cannot set the live file's mode"
change_outside
real_cp=$(command -v cp) || could_not_run "case $cname: cp is not on PATH"
case $real_cp in /*) ;; *) could_not_run "case $cname: cp is not a program file ($real_cp)" ;; esac
mkdir -p "$d/bin" || could_not_run "case $cname: cannot make $d/bin"
{
  printf '#!/usr/bin/env bash\n'
  printf '# Stand-in cp of test-restore-plugins.sh: fails once when it copies the version folder of %s,\n' "$P2"
  printf '# and is the real cp otherwise.\n'
  printf 'real=%q\nmarker=%q\nwhich=%q\n' "$real_cp" "$d/cp-failed" "/plugins/cache/$CPO/$P2/2.0.0"
  cat <<'EOF'
for a in "$@"; do
  case $a in
    *"$which") if [ ! -e "$marker" ]; then : >"$marker" && exit 1; fi ;;
  esac
done
exec "$real" "$@"
EOF
} >"$d/bin/cp" || could_not_run "case $cname: cannot write the stand-in cp"
chmod 755 "$d/bin/cp" || could_not_run "case $cname: cannot make the stand-in cp executable"
MADE_PARENT="cache/$CPO/$P2"
listing "$P" "$d/list.before" || could_not_run "case $cname: cannot list the plugins folder"
RUN_PATH="$d/bin:$PATH"
run_script "$d/out" "$P1" "$P2" "$P3"
RUN_PATH=""
[ -e "$d/cp-failed" ] || could_not_run "case $cname: the stand-in cp did not fail"
[ "$st" = 2 ] || wrong "stopped once, first run: status $st, not 2"
want_cnr "cannot copy $PR/cache/$CPO/$P2/2.0.0 from the archive"
want_line "made: $PR/cache/$CPO/$P2"
m=$(stat -c %a -- "$P/cache/$CPO/$P2" 2>/dev/null) || m="(none)"
[ "$m" = 750 ] || wrong "stopped once, after the first run: the made folder has the mode $m, not the archive's 750"
find "$P" -name '.restore-plugins.*' >"$d/leftovers" || could_not_run "case $cname: cannot look for temporary folders"
[ ! -s "$d/leftovers" ] || wrong "stopped once: temporary folders left: $(paste -sd ' ' "$d/leftovers")"
run_script "$d/out" "$P1" "$P2" "$P3"
[ "$st" = 0 ] || wrong "stopped once, second run: status $st, not 0"
want_line "put back: $PR/cache/$CPO/$P2/2.0.0"
want_line "PASS: put back 0 data folders, 1 cache folders and the records of 3 plugins; kept 4 folders as they were"
m=$(stat -c %a -- "$P/cache/$CPO/$P2" 2>/dev/null) || m="(none)"
[ "$m" = 750 ] || wrong "stopped once, after the second run: the made folder has the mode $m, not the archive's 750"
put_back_checks ""
MADE_PARENT=""
end

begin records-changed
build_plugins
take_archive
play_uninstall "$P1" "$P2" "$P3"
copy_records
change_outside
jq '.plugins["planted-new@claude-plugins-official"] = [{scope: "user", installPath: "/nonexistent", version: "1"}]' \
  "$P/installed_plugins.json" >"$d/records.new" && mv "$d/records.new" "$P/installed_plugins.json" \
  || could_not_run "case $cname: cannot plant a record"
if cmp -s "$P/installed_plugins.json" "$RA"; then could_not_run "case $cname: the live file is still the copy"; fi
refusal "changed after the uninstall"
# Then installed_plugins.json changed by someone else during the run, after the checks and the folders: a stand-in
# mktemp, first on PATH, calls the real one and then, asked for the new installed_plugins.json, appends one byte to the
# live file, as a concurrent writer would. The last check before the rename must refuse.
case_dirs "$WORK/cases/$cname/during-the-run"
build_plugins
take_archive
play_uninstall "$P1" "$P2" "$P3"
copy_records
change_outside
real_mktemp=$(command -v mktemp) || could_not_run "case $cname: mktemp is not on PATH"
case $real_mktemp in /*) ;; *) could_not_run "case $cname: mktemp is not a program file ($real_mktemp)" ;; esac
mkdir -p "$d/bin" || could_not_run "case $cname: cannot make $d/bin"
{
  printf '#!/usr/bin/env bash\n'
  printf '# Stand-in mktemp of test-restore-plugins.sh: the real mktemp, then one byte appended to the live\n'
  printf '# installed_plugins.json when the template is the one of the new installed_plugins.json.\n'
  printf 'real=%q\nmarker=%q\n' "$real_mktemp" "$d/mktemp-appended"
  cat <<'EOF'
"$real" "$@" || exit
for a in "$@"; do
  case $a in
    */.installed_plugins.json.restore-plugins.*)
      printf 'x' >>"${a%/*}/installed_plugins.json" && : >"$marker" || exit 1 ;;
  esac
done
EOF
} >"$d/bin/mktemp" || could_not_run "case $cname: cannot write the stand-in mktemp"
chmod 755 "$d/bin/mktemp" || could_not_run "case $cname: cannot make the stand-in mktemp executable"
{ cat "$RA" && printf 'x'; } >"$d/expected-live" || could_not_run "case $cname: cannot write the expected live file"
RUN_PATH="$d/bin:$PATH"
run_script "$d/out" "$P1" "$P2" "$P3"
RUN_PATH=""
[ -e "$d/mktemp-appended" ] || could_not_run "case $cname: the stand-in mktemp did not append its byte"
[ "$st" = 2 ] || wrong "during the run: status $st, not 2"
want_cnr "installed_plugins.json changed during the run"
cmp -s "$P/installed_plugins.json" "$d/expected-live" \
  || wrong "during the run: installed_plugins.json is not the copy after the uninstall with the concurrent byte"
find "$P" \( -name '.installed_plugins.json.restore-plugins.*' -o -name '.restore-plugins.*' \) >"$d/leftovers" \
  || could_not_run "case $cname: cannot look for temporary files"
[ ! -s "$d/leftovers" ] || wrong "during the run: temporary files left: $(paste -sd ' ' "$d/leftovers")"
end

begin archive-differs
build_plugins
take_archive
play_uninstall "$P1" "$P2" "$P3"
jq '.plugins["other-plugin@claude-plugins-official"][0].version = "1.0.1"' "$P/installed_plugins.json" >"$d/records.new" \
  && mv "$d/records.new" "$P/installed_plugins.json" || could_not_run "case $cname: cannot change other-plugin's record"
copy_records
change_outside
[ "$(jq -r '.plugins["other-plugin@claude-plugins-official"][0].version' "$d/archive-records.json")" = 1.0.0 ] \
  || could_not_run "case $cname: the archive's record of other-plugin is not 1.0.0"
refusal "differs from the copy after the uninstall"
end

begin outside-cache
build_plugins outside
take_archive
play_uninstall "$P1" "$P2" "$P3"
copy_records
change_outside
[ "$(jq -r --arg id "$P3@$CPO" '.plugins[$id][0].installPath' "$d/archive-records.json")" = "$P/cache/../outside/$P3/3.0.0" ] \
  || could_not_run "case $cname: the archive's installPath of $P3 is not the planted one"
refusal "is not under"
end

begin data-exists
build_plugins
take_archive
play_uninstall "$P1" "$P2" "$P3"
copy_records
chmod 600 "$P/installed_plugins.json" || could_not_run "case $cname: cannot set the live file's mode"
change_outside
mkdir "$P/data/$P1-$CPO" && printf 'written after the uninstall\n' >"$P/data/$P1-$CPO/note.txt" \
  || could_not_run "case $cname: cannot plant the data folder"
cp "$P/data/$P1-$CPO/note.txt" "$d/note.copy" || could_not_run "case $cname: cannot copy the planted file"
KEPT_DATA="data/$P1-$CPO"
listing "$P" "$d/list.before" || could_not_run "case $cname: cannot list the plugins folder"
run_script "$d/out" "$P1" "$P2" "$P3"
[ "$st" = 0 ] || wrong "status $st, not 0"
want_line "PASS: put back 1 data folders, 1 cache folders and the records of 3 plugins; kept 3 folders as they were"
want_line "kept: $PR/data/$P1-$CPO (exists)"
want_line "put back: $PR/data/$P2-$CPO"
want_line "put back: $PR/cache/$CPO/$P2/2.0.0"
want_line "records: 4 records of 3 plugins put back in installed_plugins.json"
cmp -s "$P/data/$P1-$CPO/note.txt" "$d/note.copy" || wrong "the file in the kept data folder $P1-$CPO changed: data/$P1-$CPO/note.txt"
put_back_checks "$P1-$CPO"
KEPT_DATA=""
end

begin no-record-in-archive
build_plugins no-p3-record
take_archive
play_uninstall "$P1" "$P2"
copy_records
change_outside
if jq -e --arg id "$P3@$CPO" '.plugins | has($id)' "$d/archive-records.json" >/dev/null; then
  could_not_run "case $cname: the archive holds a record of $P3"
fi
refusal "has no record in the archive" "$P3@$CPO"
end

begin record-in-live
build_plugins
take_archive
play_uninstall "$P1" "$P2"
copy_records
change_outside
jq -e --arg id "$P3@$CPO" '.plugins | has($id)' "$RA" >/dev/null || could_not_run "case $cname: the copy has no record of $P3"
refusal "still has a record in installed_plugins.json" "$P3@$CPO"
end

begin folder-missing
build_plugins
rm -rf -- "$P/cache/$CPO/$P2/2.0.0"
take_archive
tar -tzf "$A" >"$d/members" || could_not_run "case $cname: cannot list the archive"
if grep -q "^plugins/cache/$CPO/$P2/2.0.0" "$d/members"; then could_not_run "case $cname: the archive holds $P2's cache folder"; fi
play_uninstall "$P1" "$P2" "$P3"
copy_records
change_outside
refusal "is missing from the archive"
end

if [ "${#problems[@]}" -eq 0 ]; then pass "$cases cases as expected for restore-plugins.sh at $src"; fi
fail "${#problems[@]} of $cases cases not as expected for restore-plugins.sh at $src: ${problems[*]}"
