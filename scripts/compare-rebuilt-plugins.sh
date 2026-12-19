#!/usr/bin/env bash
# Compare the plugin folders of a new build with the same plugins' folders in an old one, file by file: content and
# executable bit, links followed, and Claude Code's runtime files (.in_use, __pycache__) ignored. A rebuild on a new
# nixpkgs gives the programs a plugin names (its interpreters, claude) new store paths, so a file may differ only in
# the store paths it holds: such a file is accepted and listed, with the store names that changed.
#   compare-rebuilt-plugins.sh OLD_ROOT NEW_ROOT NAME|@FILE...
#     Each NAME: OLD_ROOT/NAME against NEW_ROOT/NAME (for example ~/.claude/skills against the home-files/.claude/skills
#     of a built home-manager generation). The NAMEs must be exactly the entries of both roots (a root may be a link).
#     Both sides are compared alike: files, folders (an empty one too) and broken links.
# A store path is /nix/store/, a 32-character hash in Nix's base-32 alphabet, a dash and its name, made only of the
# characters Nix allows in a store name (letters, digits, + - . _ ? =). A file "differs only in store paths" when the
# two copies are equal once every store path is replaced by one placeholder: so anything after the name (bin/bash to
# bin/sh, a | or a $ after it, any other byte) is still a content difference.
# Output: one line per file that differs only in store paths, and one line per difference. The store paths of such a
# file are paired in their order in the file: the line says "same names, new hashes" when every pair has the same name,
# and otherwise names each pair whose names differ ("bash-5.3 -> bash-5.4"; two swapped paths give two pairs).
# PASS "N plugins, F files: I identical, S differ only in store paths".
# Exit 0 PASS, 1 FAIL, 2 COULD NOT RUN (lib/common.sh).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

STORE_RE='/nix/store/[0-9abcdfghijklmnpqrsvwxyz]{32}-[A-Za-z0-9+._?=-]*'

# As in compare-plugins.sh, and list_dirs beside them (the folder itself, an empty %P, left out).
list_dirs() {
  find -L "$1" \( -name .in_use -o -name __pycache__ \) -prune -o -type d -printf '%P\n' | sed '/^$/d' | LC_ALL=C sort
}
list_files() {
  find -L "$1" \( -name .in_use -o -name __pycache__ \) -prune -o -type f -printf '%P\n' | LC_ALL=C sort
}
list_broken_links() {
  find -L "$1" \( -name .in_use -o -name __pycache__ \) -prune -o -type l -printf '%P\n' | LC_ALL=C sort
}
exec_bit() { if [ -x "$1" ]; then echo yes; else echo no; fi; }
same_bytes() {
  local s=0
  cmp -s -- "$1" "$2" || s=$?
  case $s in 0 | 1) return "$s" ;; *) could_not_run "cmp could not compare $1 with $2 (status $s)" ;; esac
}
# masked FILE OUT: FILE with every store path replaced by /nix/store/STORE. A file that already holds that text cannot
# be compared this way (the text and a store path would look alike), so OUT must hold exactly one placeholder per store
# path of FILE: otherwise COULD NOT RUN.
masked() {
  local s=0 paths places
  LC_ALL=C sed -E "s#${STORE_RE}#/nix/store/STORE#g" -- "$1" >"$2" || could_not_run "sed could not read $1"
  # grep exits 1 when it finds nothing: a count of 0, not a failure.
  LC_ALL=C grep -aoE -- "$STORE_RE" "$1" >"$2.paths" || s=$?
  case $s in 0 | 1) ;; *) could_not_run "grep could not read $1 (status $s)" ;; esac
  s=0
  LC_ALL=C grep -aoF -- /nix/store/STORE "$2" >"$2.places" || s=$?
  case $s in 0 | 1) ;; *) could_not_run "grep could not read $2 (status $s)" ;; esac
  paths=$(wc -l <"$2.paths") && places=$(wc -l <"$2.places") || could_not_run "cannot count the store paths of $1"
  [ "$paths" -eq "$places" ] \
    || could_not_run "$1 holds the text /nix/store/STORE itself ($places placeholders for $paths store paths): it cannot be compared store paths aside"
}
# store_names FILE OUT: the names of the store paths FILE holds, without their hashes, in their order in FILE, one per
# path (a name held twice is listed twice).
store_names() {
  local s=0
  LC_ALL=C grep -aoE -- "$STORE_RE" "$1" >"$2.raw" || s=$?
  case $s in 0 | 1) ;; *) could_not_run "grep could not read $1 (status $s)" ;; esac
  LC_ALL=C sed -E 's#^/nix/store/[0-9a-z]{32}-##' "$2.raw" >"$2" || could_not_run "cannot list the store names of $1"
}

[ $# -ge 2 ] || could_not_run "usage: compare-rebuilt-plugins.sh OLD_ROOT NEW_ROOT NAME|@FILE..."
old_root=$1 new_root=$2
shift 2
[ -d "$old_root" ] || could_not_run "no folder at $old_root"
[ -d "$new_root" ] || could_not_run "no folder at $new_root"
expand_names "$@"
make_workdir
printf '%s\n' "${NAMES[@]}" | LC_ALL=C sort >"$WORK/given"
LC_ALL=C uniq -d "$WORK/given" >"$WORK/given-twice"
[ ! -s "$WORK/given-twice" ] || could_not_run "$(head -n 1 "$WORK/given-twice") is given twice"

problems=0 total=0 identical=0 store_only=0
for side in old new; do
  root=$old_root
  [ "$side" = old ] || root=$new_root
  # -H: a root given as a link is listed through it (without it, find lists nothing under a link).
  find -H "$root" -mindepth 1 -maxdepth 1 -printf '%f\n' | LC_ALL=C sort >"$WORK/entries-$side" || could_not_run "cannot list $root"
  LC_ALL=C comm -13 "$WORK/given" "$WORK/entries-$side" >"$WORK/unnamed" || could_not_run "comm failed on the $side root"
  while IFS= read -r e; do echo "in the $side root, not named: $e"; problems=$((problems + 1)); done <"$WORK/unnamed"
done

for n in "${NAMES[@]}"; do
  o=$old_root/$n w=$new_root/$n
  if [ ! -d "$o" ]; then echo "$n: no folder in the old root"; problems=$((problems + 1)); continue; fi
  if [ ! -d "$w" ]; then echo "$n: no folder in the new root"; problems=$((problems + 1)); continue; fi
  list_files "$o" >"$WORK/old" || could_not_run "cannot list the files of $o"
  list_files "$w" >"$WORK/new" || could_not_run "cannot list the files of $w"
  [ -s "$WORK/old" ] || could_not_run "no file under $o"
  [ -s "$WORK/new" ] || could_not_run "no file under $w"
  list_broken_links "$o" >"$WORK/broken-old" || could_not_run "cannot list the links of $o"
  list_broken_links "$w" >"$WORK/broken-new" || could_not_run "cannot list the links of $w"
  list_dirs "$o" >"$WORK/dirs-old" || could_not_run "cannot list the folders of $o"
  list_dirs "$w" >"$WORK/dirs-new" || could_not_run "cannot list the folders of $w"
  LC_ALL=C comm -23 "$WORK/old" "$WORK/new" >"$WORK/only-old" || could_not_run "comm failed on $n"
  LC_ALL=C comm -13 "$WORK/old" "$WORK/new" >"$WORK/only-new" || could_not_run "comm failed on $n"
  LC_ALL=C comm -23 "$WORK/dirs-old" "$WORK/dirs-new" >"$WORK/dirs-only-old" || could_not_run "comm failed on $n"
  LC_ALL=C comm -13 "$WORK/dirs-old" "$WORK/dirs-new" >"$WORK/dirs-only-new" || could_not_run "comm failed on $n"
  while IFS= read -r p; do echo "$n: only in old: $p"; problems=$((problems + 1)); done <"$WORK/only-old"
  while IFS= read -r p; do echo "$n: only in new: $p"; problems=$((problems + 1)); done <"$WORK/only-new"
  while IFS= read -r p; do echo "$n: folder only in old: $p"; problems=$((problems + 1)); done <"$WORK/dirs-only-old"
  while IFS= read -r p; do echo "$n: folder only in new: $p"; problems=$((problems + 1)); done <"$WORK/dirs-only-new"
  while IFS= read -r p; do echo "$n: broken link in old: $p"; problems=$((problems + 1)); done <"$WORK/broken-old"
  while IFS= read -r p; do echo "$n: broken link in new: $p"; problems=$((problems + 1)); done <"$WORK/broken-new"
  LC_ALL=C comm -12 "$WORK/old" "$WORK/new" >"$WORK/both" || could_not_run "comm failed on $n"
  while IFS= read -r p; do
    total=$((total + 1))
    if [ "$(exec_bit "$o/$p")" != "$(exec_bit "$w/$p")" ]; then
      echo "$n: executable bit differs: $p (old $(exec_bit "$o/$p"), new $(exec_bit "$w/$p"))"
      problems=$((problems + 1))
    fi
    if same_bytes "$o/$p" "$w/$p"; then identical=$((identical + 1)); continue; fi
    masked "$o/$p" "$WORK/masked-old"
    masked "$w/$p" "$WORK/masked-new"
    if ! same_bytes "$WORK/masked-old" "$WORK/masked-new"; then
      echo "$n: content differs: $p"; problems=$((problems + 1)); continue
    fi
    store_only=$((store_only + 1))
    store_names "$o/$p" "$WORK/names-old"
    store_names "$w/$p" "$WORK/names-new"
    # masked checked one placeholder per store path in each copy, and the masked copies are equal: so both copies hold
    # the same number of store paths, and paste pairs them one to one.
    if same_bytes "$WORK/names-old" "$WORK/names-new"; then
      echo "$n: $p differs only in store paths (same names, new hashes)"
    else
      LC_ALL=C paste -d '\t' "$WORK/names-old" "$WORK/names-new" >"$WORK/pairs" || could_not_run "paste failed on $n: $p"
      changed=$(LC_ALL=C awk -F '\t' '$1 != $2 && !seen[$0]++ { printf "%s%s -> %s", (n++ ? ", " : ""), $1, $2 }' "$WORK/pairs") \
        || could_not_run "awk failed on $n: $p"
      echo "$n: $p differs only in store paths ($changed)"
    fi
  done <"$WORK/both"
done

# No file in common is COULD NOT RUN only when nothing differs either: differences found are a FAIL.
[ "$total" -gt 0 ] || [ "$problems" -gt 0 ] || could_not_run "no file compared"
if [ "$problems" -eq 0 ]; then
  pass "${#NAMES[@]} plugins, $total files: $identical identical, $store_only differ only in store paths"
fi
fail "$problems difference(s) among ${#NAMES[@]} plugins ($total files compared)"
