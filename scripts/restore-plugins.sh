#!/usr/bin/env bash
# The uninstall's undo (spec, Undo): puts back, from the archive of the plugins folder taken just before the uninstall,
# what the uninstall of NAME@claude-plugins-official removed, and nothing else: their install records, their data
# folders, and their cache folders where Claude Code's cleanup deleted them.
# Usage: restore-plugins.sh ARCHIVE PLUGINS_DIR RECORDS_AFTER_UNINSTALL NAME|@FILE...
#   ARCHIVE is the archive of ~/.claude/plugins taken just before the uninstall (Task 16, step 3), its members under
#   plugins/; PLUGINS_DIR is the live ~/.claude/plugins; RECORDS_AFTER_UNINSTALL is the copy of installed_plugins.json
#   taken just after the uninstall (Task 16, step 4).
# What it puts back:
#   - the data folder data/NAME-claude-plugins-official of each name, when the archive holds it;
#   - each installPath of the names' records in the archive's installed_plugins.json, a cache folder;
#   - their records: installed_plugins.json becomes the archive's file.
# A folder that exists is kept as it is ("kept: PATH (exists)"), a leftover .orphaned_at in it included. A parent folder
# of one to put back that is missing too is made, with the archive's mode ("made: PATH"). Every other file under
# PLUGINS_DIR stays as it is.
# It changes nothing, and gives COULD NOT RUN, when one of these checks fails; they run in this order, and the first
# failure ends the run:
#   1. the live installed_plugins.json is not, byte for byte, RECORDS_AFTER_UNINSTALL: it changed after the uninstall,
#      and the spec sends that case to the user;
#   2. a name has no record in the archive's installed_plugins.json, or still has one in the live file (a partial
#      uninstall); this comes before check 3, which such a record fails too, so that the refusal names its cause;
#   3. the archive's installed_plugins.json without the names' records is not, parsed, RECORDS_AFTER_UNINSTALL;
#   4. an installPath to put back is not under PLUGINS_DIR/cache/ once resolved (realpath -m), or a folder to put back,
#      or a missing parent of one, is missing from the archive.
# Before them, the inputs must be there: the archive readable by tar, PLUGINS_DIR a folder, its installed_plugins.json a
# regular file, both records files one JSON object with a plugins object, and each record of the names an object with
# an installPath. The folders to put back are then taken out of the archive into the script's scratch folder, and each
# must be a folder there.
# Order of the changes: the missing parent folders, then each folder, copied next to its place under a temporary name
# and renamed into it; then the parent folders get the archive's modes; then installed_plugins.json, last: the
# archive's file is written in PLUGINS_DIR with the live file's mode, then renamed over it, after a last check that the
# live file is still RECORDS_AFTER_UNINSTALL. A stop before that leaves the records out, as after the uninstall.
# After the changes, each folder put back must be the archive's (each entry's path, type, mode and link target, and each
# file's sha256), and installed_plugins.json must equal the archive's file with the live file's mode; otherwise FAIL,
# which says not to run it again: a second run would take the folder for one that was there ("kept") and pass.
# It prints only paths, plugin ids, counts and its own messages, never a value of the records files, nor jq's messages.
# Output: "made: PATH", "put back: PATH", "kept: PATH (exists)", "records: R records of N plugins put back in
# installed_plugins.json", then PASS "put back D data folders, C cache folders and the records of N plugins; kept K
# folders as they were".
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

# The temporary holders of the folders being put back, and the new installed_plugins.json, while they are in
# PLUGINS_DIR and not renamed yet. They are removed on every exit, then common.sh's exit trap runs with the status the
# script exited with (in the else branch, $? is the status of the condition).
HOLDERS=()
NEWF=""
_remove_temporaries() {
  local h
  for h in "${HOLDERS[@]}"; do rm -rf -- "$h" 2>/dev/null || true; done
  if [ -n "$NEWF" ]; then rm -f -- "$NEWF" 2>/dev/null || true; fi
  return "$1"
}
trap 'if _remove_temporaries "$?"; then _on_exit; else _on_exit; fi' EXIT

USAGE="usage: restore-plugins.sh ARCHIVE PLUGINS_DIR RECORDS_AFTER_UNINSTALL NAME|@FILE..."
NOTHING="nothing is put back"
[ $# -ge 4 ] || could_not_run "$USAGE"
archive=$1 pdir=$2 after=$3
shift 3
expand_names "$@"
CPO=claude-plugins-official
IDS=()
declare -A given=()
for n in "${NAMES[@]}"; do
  [[ $n =~ ^[A-Za-z0-9._-]+$ ]] || could_not_run "'$n' is not a plugin name (letters, digits, '.', '_' and '-'); $NOTHING"
  [ -z "${given[$n]:-}" ] || could_not_run "$n is given twice; $NOTHING"
  given[$n]=1
  IDS+=("$n@$CPO")
done
N=${#IDS[@]}
need_jq
for t in tar gzip; do
  command -v "$t" >/dev/null 2>&1 || could_not_run "$t is not on PATH; $NOTHING"
done
make_workdir

# The inputs.
if [ -L "$archive" ] || [ ! -f "$archive" ] || [ ! -r "$archive" ]; then
  could_not_run "the archive $archive is not a readable regular file; $NOTHING"
fi
PR=$(realpath -e -- "$pdir" 2>/dev/null) || could_not_run "the plugins folder $pdir does not exist; $NOTHING"
[ -d "$PR" ] || could_not_run "$pdir is not a folder; $NOTHING"
live="$PR/installed_plugins.json"
if [ -L "$live" ] || [ ! -f "$live" ] || [ ! -r "$live" ]; then
  could_not_run "$live is not a readable regular file; $NOTHING"
fi
if [ -L "$after" ] || [ ! -f "$after" ] || [ ! -r "$after" ]; then
  could_not_run "the copy after the uninstall $after is not a readable regular file; $NOTHING"
fi

# 1. The live records are the copy taken after the uninstall.
cmp -s -- "$live" "$after" || could_not_run "installed_plugins.json changed after the uninstall; $NOTHING: ask the user"

# The archive: its members, and its installed_plugins.json. tar's messages are paths and member names.
tar -tzf "$archive" >"$WORK/members" 2>"$WORK/tar.err" \
  || { sed 's/^/    /' "$WORK/tar.err" >&2; could_not_run "tar cannot list the archive $archive; $NOTHING"; }
grep -qxF 'plugins/installed_plugins.json' "$WORK/members" \
  || could_not_run "the archive has no plugins/installed_plugins.json; $NOTHING"
tar -xzOf "$archive" --no-wildcards -- plugins/installed_plugins.json >"$WORK/archive.json" 2>"$WORK/tar.err" \
  || { sed 's/^/    /' "$WORK/tar.err" >&2; could_not_run "tar cannot read plugins/installed_plugins.json from the archive; $NOTHING"; }
# FILE WHAT: FILE is one JSON object with a plugins object.
shape() {
  jq -e -s 'length == 1 and (.[0] | type == "object" and (.plugins | type == "object"))' <"$1" >/dev/null 2>&1 \
    || could_not_run "$2 cannot be read as one JSON object with a plugins object; $NOTHING"
}
shape "$WORK/archive.json" "the archive's installed_plugins.json"
shape "$live" "the live installed_plugins.json"

# 2. Each name has a record in the archive and none in the live file.
for id in "${IDS[@]}"; do
  jq -e --arg id "$id" '.plugins[$id] | type == "array" and length > 0' <"$WORK/archive.json" >/dev/null 2>&1 \
    || could_not_run "$id has no record in the archive's installed_plugins.json; $NOTHING"
  if jq -e --arg id "$id" '.plugins | has($id)' <"$live" >/dev/null 2>&1; then
    could_not_run "$id still has a record in installed_plugins.json: it was not uninstalled; $NOTHING"
  fi
done

# 3. The archive's records without the names' are the copy after the uninstall, parsed.
jq -S -c 'del(.plugins[$ARGS.positional[]])' --args "${IDS[@]}" <"$WORK/archive.json" >"$WORK/archive.rest" 2>/dev/null \
  || could_not_run "jq cannot read the archive's installed_plugins.json; $NOTHING"
jq -S -c . <"$after" >"$WORK/after.parsed" 2>/dev/null \
  || could_not_run "the copy after the uninstall cannot be read as JSON; $NOTHING"
cmp -s "$WORK/archive.rest" "$WORK/after.parsed" \
  || could_not_run "the archive's installed_plugins.json differs from the copy after the uninstall by more than the records of the $N plugins; $NOTHING"

# The installPaths of the names' records, each a string without a line break or a NUL.
jq -r '[.plugins[$ARGS.positional[]][]] | if all(type == "object" and (.installPath | type == "string")
    and (.installPath | test("[\n\u0000]") | not)) then .[].installPath else error("bad") end' \
  --args "${IDS[@]}" <"$WORK/archive.json" >"$WORK/paths" 2>/dev/null \
  || could_not_run "a record of the $N plugins in the archive has no installPath, or one with a line break; $NOTHING"
R=$(jq '[.plugins[$ARGS.positional[]] | length] | add' --args "${IDS[@]}" <"$WORK/archive.json" 2>/dev/null) \
  || could_not_run "jq cannot count the records of the $N plugins; $NOTHING"

# 4. The folders: every installPath under PLUGINS_DIR/cache/, then each folder to put back, and each missing parent of
# one, in the archive. KIND, REL (the path under PLUGINS_DIR) and the order of the folders; the missing parents, from
# the top.
declare -A seen=() kind=() isparent=()
FOLDERS=()
mapfile -t ips <"$WORK/paths"
for ip in "${ips[@]}"; do
  r=$(realpath -m -- "$ip") || could_not_run "cannot resolve the installPath $ip; $NOTHING"
  case $r in
    "$PR/cache/"?*) ;;
    *) could_not_run "$ip (resolved: $r) is not under $PR/cache/; $NOTHING" ;;
  esac
  if [ -z "${seen[$r]:-}" ]; then seen[$r]=1; kind[$r]=cache; FOLDERS+=("$r"); fi
done
DATA=()
for n in "${NAMES[@]}"; do
  r="$PR/data/$n-$CPO"
  if grep -qxF "plugins/data/$n-$CPO/" "$WORK/members"; then kind[$r]=data; DATA+=("$r"); fi
done
FOLDERS=("${DATA[@]}" "${FOLDERS[@]}")
PUT=() KEPT=() PARENTS=()
for r in "${FOLDERS[@]}"; do
  if [ -e "$r" ] || [ -L "$r" ]; then KEPT+=("$r"); continue; fi
  rel=${r#"$PR"/}
  grep -qxF "plugins/$rel/" "$WORK/members" || could_not_run "$r is missing from the archive; $NOTHING"
  PUT+=("$r")
  # Its parents under PLUGINS_DIR, from the top: each a folder, or missing and in the archive.
  IFS=/ read -r -a parts <<<"${rel%/*}"
  p=$PR
  for part in "${parts[@]}"; do
    p="$p/$part"
    if [ -e "$p" ] || [ -L "$p" ]; then
      if [ -L "$p" ] || [ ! -d "$p" ]; then could_not_run "$p, a parent of $r, is not a folder; $NOTHING"; fi
    elif [ -z "${isparent[$p]:-}" ]; then
      grep -qxF "plugins/${p#"$PR"/}/" "$WORK/members" || could_not_run "$p, a parent of $r, is missing from the archive; $NOTHING"
      isparent[$p]=1
      PARENTS+=("$p")
    fi
  done
done
for r in "${PUT[@]}"; do
  [ -z "${isparent[$r]:-}" ] || could_not_run "$r is inside another folder to put back; $NOTHING"
done

# The folders to put back, and the missing parents' own entries, out of the archive into the scratch folder.
X="$WORK/x"
mkdir "$X" || could_not_run "cannot make a folder in the scratch folder; $NOTHING"
if [ "${#PARENTS[@]}" -gt 0 ]; then
  members=()
  for p in "${PARENTS[@]}"; do members+=("plugins/${p#"$PR"/}"); done
  tar -xpzf "$archive" -C "$X" --no-wildcards --no-recursion -- "${members[@]}" 2>"$WORK/tar.err" \
    || { sed 's/^/    /' "$WORK/tar.err" >&2; could_not_run "tar cannot take the parent folders out of the archive; $NOTHING"; }
fi
if [ "${#PUT[@]}" -gt 0 ]; then
  members=()
  for r in "${PUT[@]}"; do members+=("plugins/${r#"$PR"/}"); done
  tar -xpzf "$archive" -C "$X" --no-wildcards -- "${members[@]}" 2>"$WORK/tar.err" \
    || { sed 's/^/    /' "$WORK/tar.err" >&2; could_not_run "tar cannot take the folders out of the archive; $NOTHING"; }
fi
for r in "${PARENTS[@]}" "${PUT[@]}"; do
  s="$X/plugins/${r#"$PR"/}"
  if [ -L "$s" ] || [ ! -d "$s" ]; then could_not_run "$r is not a folder in the archive; $NOTHING"; fi
done
# DIR OUT: each entry's path, type, mode and link target, then each regular file's sha256. Not the sizes: a folder's
# size depends on the file system, and the scratch folder may be on another one.
tree_listing() {
  local dir=$1 out=$2 f
  find "$dir" -printf '%P\t%y\t%m\t%l\n' >"$out.raw" && find "$dir" -type f -print0 >"$out.files" || return 1
  LC_ALL=C sort "$out.raw" >"$out" || return 1
  while IFS= read -r -d '' f; do
    printf '%s\tsha256 %s\n' "${f#"$dir"/}" "$(sha256sum <"$f" | cut -c1-64)" || return 1
  done <"$out.files" | LC_ALL=C sort >>"$out"
}
mode=$(stat -c %a -- "$live") || could_not_run "cannot read the mode of $live; $NOTHING"

# The changes. The missing parents first, then each folder, copied into a holder in its parent folder and renamed into
# its place.
for p in "${PARENTS[@]}"; do
  mkdir -- "$p" || could_not_run "cannot make the parent folder $p; the folders listed above are back, the records are not"
  echo "made: $p"
done
for r in "${PUT[@]}"; do
  s="$X/plugins/${r#"$PR"/}"
  h=$(mktemp -d -- "$(dirname -- "$r")/.restore-plugins.XXXXXX") \
    || could_not_run "cannot make a folder next to $r; the folders listed above are back, the records are not"
  HOLDERS+=("$h")
  cp -a -- "$s" "$h/f" || could_not_run "cannot copy $r from the archive; the folders listed above are back, the records are not"
  if [ -e "$r" ] || [ -L "$r" ]; then
    could_not_run "$r appeared during the run; the folders listed above are back, this one and the records are not"
  fi
  mv -T -- "$h/f" "$r" || could_not_run "cannot rename the copy of $r into its place; the folders listed above are back, the records are not"
  rmdir -- "$h" || could_not_run "cannot remove the empty folder $h; the folders listed above and $r are back, the records are not"
  HOLDERS=("${HOLDERS[@]:0:${#HOLDERS[@]}-1}")
  echo "put back: $r"
done
# The parents' modes, from the deepest, once their folders are in.
for ((i = ${#PARENTS[@]} - 1; i >= 0; i--)); do
  p=${PARENTS[$i]}
  chmod --reference="$X/plugins/${p#"$PR"/}" -- "$p" \
    || could_not_run "cannot give $p the archive's mode; the folders listed above are back, the records are not"
done
for r in "${KEPT[@]}"; do echo "kept: $r (exists)"; done

# Each folder put back is the archive's, and each parent has the archive's mode.
for r in "${PUT[@]}"; do
  tree_listing "$r" "$WORK/got" && tree_listing "$X/plugins/${r#"$PR"/}" "$WORK/want" \
    || could_not_run "cannot list $r to check it; the folders listed above are back, the records are not"
  cmp -s "$WORK/want" "$WORK/got" \
    || fail "$r is not the archive's folder after the put-back; the records are not put back: do not run it again; ask the user"
done
for p in "${PARENTS[@]}"; do
  [ "$(stat -c %a -- "$p")" = "$(stat -c %a -- "$X/plugins/${p#"$PR"/}")" ] \
    || fail "$p does not have the archive's mode after the put-back; the records are not put back: do not run it again; ask the user"
done

# The records, last: the archive's installed_plugins.json, in PLUGINS_DIR with the live file's mode, renamed over it.
NEWF=$(mktemp -- "$PR/.installed_plugins.json.restore-plugins.XXXXXX") \
  || could_not_run "cannot make the new installed_plugins.json in $PR; the folders listed above are back, the records are not"
cat "$WORK/archive.json" >"$NEWF" && chmod "$mode" "$NEWF" && cmp -s "$WORK/archive.json" "$NEWF" \
  || could_not_run "cannot write the new installed_plugins.json in $PR; the folders listed above are back, the records are not"
if [ -L "$live" ] || [ ! -f "$live" ] || ! cmp -s -- "$live" "$after"; then
  could_not_run "installed_plugins.json changed during the run; the folders listed above are back, the records are not: ask the user"
fi
mv -fT -- "$NEWF" "$live" || could_not_run "the rename of the new installed_plugins.json failed; the folders listed above are back, the records are not"
NEWF=""
gmode=$(stat -c %a -- "$live") || gmode=""
if [ -L "$live" ] || ! cmp -s "$WORK/archive.json" "$live" || [ "$gmode" != "$mode" ]; then
  fail "installed_plugins.json is not the archive's file with the mode $mode after the rename (mode ${gmode:-none}): do not run it again; ask the user"
fi
echo "records: $R records of $N plugins put back in installed_plugins.json"
D=0 C=0
for r in "${PUT[@]}"; do
  if [ "${kind[$r]}" = data ]; then D=$((D + 1)); else C=$((C + 1)); fi
done
pass "put back $D data folders, $C cache folders and the records of $N plugins; kept ${#KEPT[@]} folders as they were"
