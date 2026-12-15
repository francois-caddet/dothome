#!/usr/bin/env bash
# Deletes the keys NAME@claude-plugins-official from the enabledPlugins object of a settings file (spec decision 9),
# only when the file is as last announced and every key is there, and keeps every other byte of it.
# Usage: delete-plugin-entries.sh SETTINGS_FILE EXPECTED_SHA NAME|@FILE...
#   EXPECTED_SHA is the first 16 hex digits of the file's sha256, as the notices record holds them (Task 15, step 1).
# It never prints a value of the file, nor a tool's message that could quote one (jq's errors can): only key names,
# sha256 prefixes, counts and its own messages.
# How: the file is read once, into a private copy, and everything after works on that copy. The new text is the copy
# without the lines that hold the keys (each must be a line of its own, '"ID": true' or '"ID": false', with or without
# a comma), and with the trailing comma removed from the line that becomes the last of enabledPlugins; the bytes of
# every other line, and a missing final line break, stay as they are.
# It refuses with COULD NOT RUN, leaving SETTINGS_FILE as it was (bytes, mode, inode), when, in this order:
#   1. SETTINGS_FILE is not a regular file, a symbolic link included;
#   2. its sha256 is not EXPECTED_SHA: a change nobody announced;
#   3. it is not one JSON object with an enabledPlugins object;
#   4. a key is missing (the script stops unless each key is there);
#   5. the new text would differ from the old one by more than the keys. Compared line by line (diff), the new file may
#      only lack the lines that hold the keys, each once, and one line that becomes the last of its object may only lose
#      its trailing comma; parsed, it must equal the old file without the keys, every other key and value in the same
#      order (jq -c);
#   6. the file changed after it was read: its sha256 is taken again just before the replacement.
# The new file is written in SETTINGS_FILE's folder with the old file's mode, then renamed over SETTINGS_FILE, so that a
# reader sees the old file or the new one, never a part of one. After the rename the file must have the new sha256 and
# the old mode; otherwise FAIL.
# Output on success: "deleted: ID" for each key, then PASS "N entries deleted from enabledPlugins: settings.json OLD ->
# NEW", 16 hex digits each.
# Test only: DELETE_PLUGIN_ENTRIES_TEST_HOOK=COMMAND makes the script run COMMAND with bash -c once it has prepared the
# new file, just before the sha256 check of refusal 6, and print "TEST ONLY: DELETE_PLUGIN_ENTRIES_TEST_HOOK runs
# before the last sha256 check" as its first line. Unset or empty, it changes nothing. A real run never sets it (Task
# 15, step 3 runs the script under env -u DELETE_PLUGIN_ENTRIES_TEST_HOOK).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
if [ -n "${DELETE_PLUGIN_ENTRIES_TEST_HOOK:-}" ]; then
  echo "TEST ONLY: DELETE_PLUGIN_ENTRIES_TEST_HOOK runs before the last sha256 check"
fi

# The new file, while it is in SETTINGS_FILE's folder and not renamed yet. It is removed on every exit, then common.sh's
# exit trap runs with the status the script exited with (in the else branch, $? is the status of the condition).
NEWF=""
_remove_new_file() {
  if [ -n "$NEWF" ]; then rm -f -- "$NEWF" 2>/dev/null || true; fi
  return "$1"
}
trap 'if _remove_new_file "$?"; then _on_exit; else _on_exit; fi' EXIT

USAGE="usage: delete-plugin-entries.sh SETTINGS_FILE EXPECTED_SHA NAME|@FILE..."
[ $# -ge 3 ] || could_not_run "$USAGE"
f=$1 want=$2
shift 2
[[ $want =~ ^[0-9a-f]{16}$ ]] || could_not_run "EXPECTED_SHA must be 16 lowercase hex digits, got '$want'; nothing is changed"
expand_names "$@"
IDS=()
declare -A given=()
for n in "${NAMES[@]}"; do
  [[ $n =~ ^[A-Za-z0-9._-]+$ ]] || could_not_run "'$n' is not a plugin name (letters, digits, '.', '_' and '-'); nothing is changed"
  [ -z "${given[$n]:-}" ] || could_not_run "$n is given twice; nothing is changed"
  given[$n]=1
  IDS+=("$n@claude-plugins-official")
done
N=${#IDS[@]}
need_jq
command -v diff >/dev/null 2>&1 || could_not_run "diff is not on PATH; nothing is changed"

# 1. A regular file, not a symbolic link.
if [ -L "$f" ] || [ ! -f "$f" ]; then could_not_run "$f is not a regular file; nothing is changed"; fi

# 2. Its sha256, of the private copy everything below reads.
make_workdir
cat -- "$f" >"$WORK/old" 2>/dev/null || could_not_run "cannot read $f; nothing is changed"
mode=$(stat -c %a -- "$f") || could_not_run "cannot read the mode of $f; nothing is changed"
old=$(sha256sum <"$WORK/old" | cut -c1-16)
[ ${#old} -eq 16 ] || could_not_run "cannot compute the sha256 of $f; nothing is changed"
[ "$old" = "$want" ] || could_not_run "settings.json is $old, expected $want: a change nobody announced; nothing is changed"

# 3. One JSON object with an enabledPlugins object. jq's messages are never shown: they can quote the file.
jq -e -s 'length == 1 and (.[0] | type == "object") and (.[0].enabledPlugins | type == "object")' \
  <"$WORK/old" >/dev/null 2>&1 \
  || could_not_run "settings.json cannot be read as JSON with an enabledPlugins object; nothing is changed"

# 4. Every key is there.
jq -r '.enabledPlugins as $e | $ARGS.positional[] | select(. as $k | $e | has($k) | not)' --args "${IDS[@]}" \
  <"$WORK/old" >"$WORK/missing" 2>/dev/null \
  || could_not_run "jq could not read the keys of enabledPlugins; nothing is changed"
mapfile -t missing <"$WORK/missing"
if [ "${#missing[@]}" -gt 0 ]; then
  list=$(printf '%s, ' "${missing[@]}")
  could_not_run "${#missing[@]} of $N keys are not in enabledPlugins: ${list%, }; nothing is changed"
fi

# The lines of the keys: each id once, on a line that holds only '"ID": true|false' and a comma; awk exits 3 otherwise.
# The comma: a deleted line whose next kept line closes an object makes the kept line before it lose its trailing comma.
idlist=$(printf '%s\n' "${IDS[@]}")
KEYOF='function keyof(s,   t, k, p, rest) {
  t = s
  sub(/^[ \t]+/, "", t)
  if (substr(t, 1, 1) != "\"") return ""
  k = substr(t, 2)
  p = index(k, "\"")
  if (p == 0) return ""
  rest = substr(k, p + 1)
  k = substr(k, 1, p - 1)
  if (rest ~ /^[ \t]*:[ \t]*(true|false)[ \t]*,?[ \t]*$/) return k
  return ""
}
BEGIN { n = split(ids, a, "\n"); for (i = 1; i <= n; i++) if (a[i] != "") want[a[i]] = 1 }'
st=0
LC_ALL=C awk -v ids="$idlist" "$KEYOF"'
{ line[NR] = $0; k = keyof($0); if (k != "" && (k in want)) { del[NR] = 1; seen[k]++ } }
END {
  for (k in want) if (seen[k] != 1) exit 3
  for (i = 1; i <= NR; i++) {
    if (!(i in del)) continue
    j = i + 1
    while (j <= NR && (j in del)) j++
    if (j <= NR && line[j] ~ /^[ \t]*\}/) {
      p = i - 1
      while (p >= 1 && (p in del)) p--
      if (p >= 1 && line[p] ~ /,$/) nocomma[p] = 1
    }
  }
  for (i = 1; i <= NR; i++) {
    if (i in del) continue
    s = line[i]
    if (i in nocomma) s = substr(s, 1, length(s) - 1)
    print s
  }
}' <"$WORK/old" >"$WORK/new" 2>/dev/null || st=$?
MORE="the new file would differ from settings.json by more than the $N keys; nothing is changed"
case $st in
  0) ;;
  3) could_not_run "$MORE" ;;
  *) could_not_run "awk could not prepare the new file (status $st); nothing is changed" ;;
esac
# awk ends every line with a line break; the old file's last line may have none.
if [ -n "$(tail -c 1 "$WORK/old")" ]; then
  truncate -s -1 "$WORK/new" || could_not_run "cannot remove the final line break of the new file; nothing is changed"
fi

# 5. The new text against the old one, line by line, then parsed.
st=0
diff --old-line-format='<%L' --new-line-format='>%L' --unchanged-line-format='=%L' "$WORK/old" "$WORK/new" \
  >"$WORK/diff" 2>/dev/null || st=$?
[ "$st" -le 1 ] || could_not_run "diff could not compare the old and the new file; nothing is changed"
# Each group of changed lines may hold lines of the keys, removed, and at most one other change: a line that loses its
# trailing comma, followed by an unchanged line that closes an object. Each key's line is removed once; one comma at
# most. A line without its final line break runs into the next line of the listing; only the last line can, and it is
# then the listing's last.
st=0
LC_ALL=C awk -v ids="$idlist" "$KEYOF"'
function flush() {
  if (no == 0 && nn == 0) return
  if (no == 1 && nn == 1 && olds == news ",") { commas++; close_next = 1 }
  else if (no != 0 || nn != 0) bad = 1
  no = 0; nn = 0
}
{ c = substr($0, 1, 1); s = substr($0, 2) }
c == "<" { k = keyof(s); if (k != "" && (k in want)) { seen[k]++ } else { no++; olds = s }; next }
c == ">" { nn++; news = s; next }
c == "=" {
  flush()
  if (close_next && s !~ /^[ \t]*\}/) bad = 1
  close_next = 0
  next
}
{ bad = 1 }
END {
  flush()
  if (close_next) bad = 1
  if (commas > 1) bad = 1
  for (k in want) if (seen[k] != 1) bad = 1
  exit (bad ? 1 : 0)
}' <"$WORK/diff" 2>/dev/null || st=$?
[ "$st" -eq 0 ] || could_not_run "$MORE"
jq -c 'del(.enabledPlugins[$ARGS.positional[]])' --args "${IDS[@]}" <"$WORK/old" >"$WORK/old.parsed" 2>/dev/null \
  || could_not_run "$MORE"
jq -c . <"$WORK/new" >"$WORK/new.parsed" 2>/dev/null || could_not_run "$MORE"
cmp -s "$WORK/old.parsed" "$WORK/new.parsed" || could_not_run "$MORE"

# The new file, in SETTINGS_FILE's folder, with the old file's mode.
dir=$(dirname -- "$f")
NEWF=$(mktemp -- "$dir/.$(basename -- "$f").delete-plugin-entries.XXXXXX") \
  || could_not_run "cannot make the new file in $dir; nothing is changed"
cat "$WORK/new" >"$NEWF" || could_not_run "cannot write the new file in $dir; nothing is changed"
chmod "$mode" "$NEWF" || could_not_run "cannot give the new file the mode $mode; nothing is changed"
cmp -s "$WORK/new" "$NEWF" || could_not_run "the new file in $dir is not the prepared text; nothing is changed"
new=$(sha256sum <"$NEWF" | cut -c1-16)
[ ${#new} -eq 16 ] || could_not_run "cannot compute the sha256 of the new file; nothing is changed"

if [ -n "${DELETE_PLUGIN_ENTRIES_TEST_HOOK:-}" ]; then
  bash -c "$DELETE_PLUGIN_ENTRIES_TEST_HOOK" || could_not_run "the test hook failed; nothing is changed"
fi

# 6. The file as it was read, just before the replacement.
if [ -L "$f" ] || [ ! -f "$f" ]; then could_not_run "$f is not a regular file; nothing is changed"; fi
now=$(sha256sum <"$f" | cut -c1-16) || now=""
[ "$now" = "$old" ] \
  || could_not_run "settings.json changed while the new file was prepared (${now:-no sha256} now, $want read); nothing is changed"

mv -fT -- "$NEWF" "$f" || could_not_run "the rename of the new file over $f failed; nothing is changed"
NEWF=""
got=$(sha256sum <"$f" | cut -c1-16) || got=""
gmode=$(stat -c %a -- "$f") || gmode=""
if [ -L "$f" ] || [ "$got" != "$new" ] || [ "$gmode" != "$mode" ]; then
  fail "the file at $f is not the new file after the rename (sha256 ${got:-none}, expected $new; mode ${gmode:-none}, expected $mode)"
fi
for id in "${IDS[@]}"; do echo "deleted: $id"; done
pass "$N entries deleted from enabledPlugins: settings.json $old -> $new"
