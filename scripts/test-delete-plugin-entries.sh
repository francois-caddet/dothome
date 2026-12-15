#!/usr/bin/env bash
# Test of delete-plugin-entries.sh: it deletes the keys NAME@claude-plugins-official from a settings file's
# enabledPlugins, and refuses, changing nothing, in each case where it must.
# It never touches ~/.claude, ~/.claude.json or a real settings.json:
#   - every file it gives the script is one it wrote in its own scratch folder (make_workdir);
#   - every run has HOME, CLAUDE_CONFIG_DIR and TMPDIR exported to folders of the case under that scratch folder, and
#     TEST_SCRATCH_DIR exported to the scratch folder itself (only the leaky stand-in of the red runs reads it);
#   - before each run, every path it passes, in the arguments or in the environment, must resolve (realpath -m) to the
#     scratch folder or below it: otherwise COULD NOT RUN, with nothing run.
# Usage: test-delete-plugin-entries.sh REVISION|worktree
#   delete-plugin-entries.sh and lib/common.sh are taken from REVISION of this repository, or from its working tree, and
#   copied into the scratch folder, where they run.
# Each case writes a settings.json with 2-space indentation, as Claude Code writes it, holding a planted value (in env),
# the three keys to delete and two other keys in enabledPlugins: one before the three, one between them, the last key
# being one of the three. The names are planted-not-a-plugin-1 to -3, which no marketplace holds.
# Cases and their expected results:
#   clean              PASS "3 entries deleted from enabledPlugins: settings.json OLD -> NEW"; the file is, byte for
#                      byte, the old one without the three key lines and with one trailing comma removed (an expected
#                      file written by hand); parsed, the old one without the three keys, in the same order; a
#                      "deleted: ID" line for each; replaced by a rename (a new inode) with its mode kept: run twice,
#                      with mode 600 and with mode 640
#   missing-key        one key absent: COULD NOT RUN "1 of 3 keys are not in enabledPlugins: ID"
#   wrong-sha          an EXPECTED_SHA that is not the file's: COULD NOT RUN "a change nobody announced"
#   changed-meanwhile  DELETE_PLUGIN_ENTRIES_TEST_HOOK appends a line to the file after the script has read it: COULD
#                      NOT RUN "changed while the new file was prepared"; the file holds that line and nothing else
#                      changed; the output's first line is the TEST ONLY line, and the hook ran
#   not-json           a file that is not JSON, holding the planted value, and a JSON file whose enabledPlugins is a
#                      string holding the planted value (on which a jq error could quote it): COULD NOT RUN "cannot be
#                      read as JSON with an enabledPlugins object", for each
#   symlink            SETTINGS_FILE is a symbolic link to a valid file, then to a file that is not JSON: COULD NOT
#                      RUN "not a regular file" each time; it is still that link, and neither the link nor its target
#                      changed. Only the first regular-file check (refusal 1) can refuse the second run with that
#                      text: the JSON check (refusal 3) comes before the last one
#   format             values a JSON writer could write differently (1.0, a JSON unicode escape, {} and []) and no
#                      final line break: the same as clean, with mode 600. The planted texts hold the escape (a
#                      backslash, then u00e9) and only ASCII bytes, so that a script that rewrites the file with jq,
#                      which writes the letter itself, fails this case
# Every refusal must leave the file's bytes, mode and inode as they were. In every case the planted value must not be in
# the output, the folder of the file must hold no new file, and, but in changed-meanwhile, the output holds no TEST
# ONLY line. Each assertion that fails gets its own WRONG line.
# PASS when every case gives its expected result; FAIL names the others; COULD NOT RUN when a case cannot be set up or
# its plant did not happen.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

[ $# -eq 1 ] || could_not_run "usage: test-delete-plugin-entries.sh REVISION|worktree"
src=$1
unset DELETE_PLUGIN_ENTRIES_TEST_HOOK
make_workdir
SCR=$(realpath -e -- "$WORK") || could_not_run "cannot resolve the scratch folder $WORK"
mkdir -p "$WORK/src/lib" "$WORK/cases" || could_not_run "cannot make the scratch folders"
for f in delete-plugin-entries.sh lib/common.sh; do
  if [ "$src" = worktree ]; then
    cp "$REPO_ROOT/scripts/$f" "$WORK/src/$f" || could_not_run "cannot copy scripts/$f from the working tree"
  else
    git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$WORK/src/$f" || could_not_run "no scripts/$f at $src"
  fi
done
chmod 755 "$WORK/src/delete-plugin-entries.sh"
echo "delete-plugin-entries.sh under test: $src (sha256 $(sha256sum "$WORK/src/delete-plugin-entries.sh" | cut -c1-16))"

CPO=claude-plugins-official
P1=planted-not-a-plugin-1 P2=planted-not-a-plugin-2 P3=planted-not-a-plugin-3
IDS=("$P1@$CPO" "$P2@$CPO" "$P3@$CPO")
PLANT=planted-value-9b-delete-r31
TEST_ONLY="TEST ONLY: DELETE_PLUGIN_ENTRIES_TEST_HOOK runs before the last sha256 check"

# The settings file of the cases, as Claude Code writes it, and the file expected after the deletion (by hand).
settings() {
  cat <<EOF
{
  "env": {
    "PLANT": "$PLANT"
  },
  "permissions": {
    "allow": [
      "Bash(git status)"
    ]
  },
  "enabledPlugins": {
    "other-plugin-a@$CPO": true,
    "$P1@$CPO": true,
    "other-plugin-b@another-marketplace": false,
    "$P2@$CPO": false,
    "$P3@$CPO": true
  },
  "model": "opus"
}
EOF
}
settings_after() {
  cat <<EOF
{
  "env": {
    "PLANT": "$PLANT"
  },
  "permissions": {
    "allow": [
      "Bash(git status)"
    ]
  },
  "enabledPlugins": {
    "other-plugin-a@$CPO": true,
    "other-plugin-b@another-marketplace": false
  },
  "model": "opus"
}
EOF
}
# The format case: values a JSON writer could write differently, and no final line break (the command substitution
# drops it; printf adds none). The accented letter is the JSON unicode escape of e with an acute accent, a backslash
# then u00e9. The backslash is BS, made by printf, so that no tool that writes this file can turn the escape into the
# letter itself (one did, in 166a3ec).
BS=$(printf '\134')
settings_format() {
  local t
  t=$(cat <<EOF
{
  "env": {
    "PLANT": "$PLANT"
  },
  "version": 1.0,
  "name": "Caf${BS}u00e9",
  "emptyObject": {},
  "emptyArray": [],
  "enabledPlugins": {
    "other-plugin-a@$CPO": true,
    "$P1@$CPO": true,
    "other-plugin-b@another-marketplace": false,
    "$P2@$CPO": false,
    "$P3@$CPO": true
  },
  "model": "opus"
}
EOF
)
  printf '%s' "$t"
}
settings_format_after() {
  local t
  t=$(cat <<EOF
{
  "env": {
    "PLANT": "$PLANT"
  },
  "version": 1.0,
  "name": "Caf${BS}u00e9",
  "emptyObject": {},
  "emptyArray": [],
  "enabledPlugins": {
    "other-plugin-a@$CPO": true,
    "other-plugin-b@another-marketplace": false
  },
  "model": "opus"
}
EOF
)
  printf '%s' "$t"
}
sha16() { sha256sum <"$1" | cut -c1-16; }

problems=()
cases=0
nwrong=0
cname=""
d=""
begin() {
  cname=$1
  cases=$((cases + 1))
  nwrong=0
  d="$WORK/cases/$cname"
  mkdir -p "$d/home" "$d/config" "$d/tmp" || could_not_run "case $cname: cannot make its folders"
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
# OUT HOOK FILE ARGUMENT...: runs the script under test as "delete-plugin-entries.sh FILE ARGUMENT..." with the case's
# environment, and DELETE_PLUGIN_ENTRIES_TEST_HOOK=HOOK when HOOK is not empty. Its status goes to st. The paths it
# passes are checked first.
st=0
run_script() {
  local out=$1 hook=$2 a
  shift 2
  local -a paths=("$1" "$d/home" "$d/config" "$d/tmp" "$WORK")
  for a in "${@:2}"; do
    case $a in @*) paths+=("${a#@}") ;; esac
  done
  inside "${paths[@]}" || could_not_run "case $cname: a path it would pass is outside the scratch folder; nothing was run"
  st=0
  if [ -n "$hook" ]; then
    HOME="$d/home" CLAUDE_CONFIG_DIR="$d/config" TMPDIR="$d/tmp" TEST_SCRATCH_DIR="$WORK" \
      DELETE_PLUGIN_ENTRIES_TEST_HOOK="$hook" "$WORK/src/delete-plugin-entries.sh" "$@" </dev/null >"$out" 2>&1 || st=$?
  else
    HOME="$d/home" CLAUDE_CONFIG_DIR="$d/config" TMPDIR="$d/tmp" TEST_SCRATCH_DIR="$WORK" \
      "$WORK/src/delete-plugin-entries.sh" "$@" </dev/null >"$out" 2>&1 || st=$?
  fi
  sed 's/^/    /' "$out"
  echo "    delete-plugin-entries.sh ended with status $st"
}
# LABEL OUT: the assertions every run shares: the planted value not in the output, no TEST ONLY line, and the case's
# config folder holding the same names as before the run (listed in $d/names.before).
common_checks() {
  local label=$1 out=$2
  if grep -qF -- "$PLANT" "$out"; then wrong "${label}the planted value is in the output"; fi
  if grep -qF -- "TEST ONLY" "$out"; then wrong "${label}the output holds a TEST ONLY line"; fi
  folder_same "$label"
}
folder_same() {
  ls -A "$d/config" >"$d/names.after" 2>&1 || true
  if ! cmp -s "$d/names.before" "$d/names.after"; then
    wrong "${1}the folder of the file holds other names after the run: [$(paste -sd ' ' "$d/names.after")], before: [$(paste -sd ' ' "$d/names.before")]"
  fi
}
# LABEL WANT OUT TEXT: status WANT and a COULD NOT RUN line holding TEXT.
refused() {
  local label=$1 want=$2 out=$3 text=$4
  [ "$st" = "$want" ] || wrong "${label}status $st, not $want"
  awk -v t="$text" 'index($0, "COULD NOT RUN: ") == 1 && index($0, t) { f = 1 } END { exit !f }' "$out" \
    || wrong "${label}no COULD NOT RUN line holding \"$text\""
}
# LABEL FILE COPY MODE INODE: FILE's bytes are COPY's, and its mode and inode are MODE and INODE.
same_file() {
  local label=$1 f=$2 copy=$3 mode=$4 ino=$5 m i
  cmp -s "$f" "$copy" || wrong "${label}the file's bytes changed"
  m=$(stat -c %a -- "$f" 2>/dev/null) || m="(none)"
  [ "$m" = "$mode" ] || wrong "${label}the file's mode is $m, not $mode as before"
  i=$(stat -c %i -- "$f" 2>/dev/null) || i="(none)"
  [ "$i" = "$ino" ] || wrong "${label}the file's inode changed ($ino -> $i)"
}
# FILE TEXT_FUNCTION MODE: writes the file and records its copy, mode and inode, and the folder's names.
plant_file() {
  local f=$1
  "$2" >"$f" || could_not_run "case $cname: cannot write $f"
  chmod "$3" "$f" || could_not_run "case $cname: cannot set the mode of $f"
  cp "$f" "$d/copy" || could_not_run "case $cname: cannot copy $f"
  ls -A "$d/config" >"$d/names.before" || could_not_run "case $cname: cannot list $d/config"
}
# LABEL MODE TEXT_FUNCTION EXPECTED_FUNCTION NAME_ARGUMENT...: one run of a deletion that must pass.
deletion_run() {
  local label=$1 mode=$2 text=$3 expected=$4 f old new ino0 ino m a b id
  shift 4
  f="$d/config/settings.json"
  rm -f -- "$f"
  plant_file "$f" "$text" "$mode"
  "$expected" >"$d/expected" || could_not_run "case $cname: cannot write the expected file"
  old=$(sha16 "$f") new=$(sha16 "$d/expected") ino0=$(stat -c %i -- "$f")
  [ "$old" != "$new" ] || could_not_run "case $cname: the expected file is the planted one"
  jq -e . "$f" >/dev/null 2>&1 || could_not_run "case $cname: the planted file is not JSON"
  run_script "$d/out" "" "$f" "$old" "$@"
  [ "$st" = 0 ] || wrong "${label}status $st, not 0"
  grep -qxF -- "PASS: 3 entries deleted from enabledPlugins: settings.json $old -> $new" "$d/out" \
    || wrong "${label}no line \"PASS: 3 entries deleted from enabledPlugins: settings.json $old -> $new\""
  for id in "${IDS[@]}"; do
    grep -qxF -- "deleted: $id" "$d/out" || wrong "${label}no line \"deleted: $id\""
  done
  cmp -s "$f" "$d/expected" || wrong "${label}the file is not, byte for byte, the old one without the three key lines and one trailing comma"
  a=$(jq -c 'del(.enabledPlugins[$ARGS.positional[]])' --args "${IDS[@]}" <"$d/copy" 2>/dev/null) || a="(the old file does not parse)"
  b=$(jq -c . <"$f" 2>/dev/null) || b="(the new file does not parse)"
  [ "$a" = "$b" ] || wrong "${label}parsed, the file is not the old one without the three keys in the same order"
  m=$(stat -c %a -- "$f" 2>/dev/null) || m="(none)"
  [ "$m" = "$mode" ] || wrong "${label}the file's mode is $m, not $mode as before"
  ino=$(stat -c %i -- "$f" 2>/dev/null) || ino="(none)"
  [ "$ino" != "$ino0" ] || wrong "${label}the file was not replaced by a rename (its inode is the old one)"
  [ ! -L "$f" ] || wrong "${label}the file is a symbolic link"
  common_checks "$label" "$d/out"
}
# LABEL WANT TEXT NAME_ARGUMENT... after a plant: a refusal that must change nothing. The file is $d/config/settings.json
# and its copy $d/copy; the sha passed is $sha.
refusal_run() {
  local label=$1 want=$2 text=$3 f mode ino
  shift 3
  f="$d/config/settings.json"
  mode=$(stat -c %a -- "$f") ino=$(stat -c %i -- "$f")
  run_script "$d/out" "" "$f" "$sha" "$@"
  refused "$label" "$want" "$d/out" "$text"
  same_file "$label" "$f" "$d/copy" "$mode" "$ino"
  common_checks "$label" "$d/out"
}

begin clean
printf '%s\n' "$P1" "$P2" "$P3" >"$d/names.txt"
deletion_run "mode 600 run: " 600 settings settings_after "@$d/names.txt"
deletion_run "mode 640 run: " 640 settings settings_after "$P1" "$P2" "$P3"
end

begin missing-key
f="$d/config/settings.json"
plant_file "$f" settings 600
grep -vF "\"$P2@$CPO\"" "$d/copy" >"$f" || could_not_run "case $cname: cannot remove the key of $P2"
cp "$f" "$d/copy" || could_not_run "case $cname: cannot copy $f"
[ "$(jq -c '[.enabledPlugins | keys[]] | length' "$f" 2>/dev/null)" = 4 ] \
  || could_not_run "case $cname: the planted file does not hold the 4 other keys"
if jq -e --arg k "$P2@$CPO" '.enabledPlugins | has($k)' "$f" >/dev/null 2>&1; then
  could_not_run "case $cname: the key of $P2 is still there"
fi
ls -A "$d/config" >"$d/names.before"
sha=$(sha16 "$f")
refusal_run "" 2 "1 of 3 keys are not in enabledPlugins: $P2@$CPO" "$P1" "$P2" "$P3"
end

begin wrong-sha
f="$d/config/settings.json"
plant_file "$f" settings 600
sha=$(printf 'not the planted file' | sha256sum | cut -c1-16)
[ "$sha" != "$(sha16 "$f")" ] || could_not_run "case $cname: the wrong sha is the file's"
refusal_run "" 2 "a change nobody announced" "$P1" "$P2" "$P3"
end

begin changed-meanwhile
f="$d/config/settings.json"
plant_file "$f" settings 600
sha=$(sha16 "$f")
{ cat "$d/copy" && echo "changed-by-the-test-hook"; } >"$d/expected-after-hook" || could_not_run "case $cname: cannot write the expected file"
hook="printf '%s\\n' changed-by-the-test-hook >>$(printf '%q' "$f") && : >$(printf '%q' "$d/hook-ran")"
inside "$d/hook-ran" || could_not_run "case $cname: the hook's marker is outside the scratch folder; nothing was run"
mode=$(stat -c %a -- "$f") ino=$(stat -c %i -- "$f")
run_script "$d/out" "$hook" "$f" "$sha" "$P1" "$P2" "$P3"
refused "" 2 "$d/out" "changed while the new file was prepared"
[ -e "$d/hook-ran" ] || wrong "the test hook did not run"
same_file "" "$f" "$d/expected-after-hook" "$mode" "$ino"
[ "$(head -n 1 "$d/out")" = "$TEST_ONLY" ] || wrong "the output's first line is not \"$TEST_ONLY\""
if grep -qF -- "$PLANT" "$d/out"; then wrong "the planted value is in the output"; fi
folder_same ""
end

begin not-json
f="$d/config/settings.json"
not_json() { settings | sed -n "1,14p"; }
plant_file "$f" not_json 600
grep -qF -- "$PLANT" "$f" || could_not_run "case $cname: the planted value is not in the file"
if jq -e . "$f" >/dev/null 2>&1; then could_not_run "case $cname: the planted file is JSON"; fi
sha=$(sha16 "$f")
refusal_run "not JSON: " 2 "cannot be read as JSON with an enabledPlugins object" "$P1" "$P2" "$P3"
rm -f -- "$f"
string_plugins() { printf '{\n  "env": {},\n  "enabledPlugins": "%s"\n}\n' "$PLANT"; }
plant_file "$f" string_plugins 600
[ "$(jq -r '.enabledPlugins | type' "$f" 2>/dev/null)" = string ] || could_not_run "case $cname: enabledPlugins is not a string"
sha=$(sha16 "$f")
refusal_run "enabledPlugins a string: " 2 "cannot be read as JSON with an enabledPlugins object" "$P1" "$P2" "$P3"
end

begin symlink
f="$d/config/settings.json"
t="$d/config/target-settings.json"
plant_file "$t" settings 600
ln -s "$t" "$f" || could_not_run "case $cname: cannot make the link"
[ -L "$f" ] && [ "$(readlink -- "$f")" = "$t" ] || could_not_run "case $cname: $f is not a link to $t"
ls -A "$d/config" >"$d/names.before"
sha=$(sha16 "$t")
tmode=$(stat -c %a -- "$t") tino=$(stat -c %i -- "$t") lino=$(stat -c %i -- "$f")
run_script "$d/out" "" "$f" "$sha" "$P1" "$P2" "$P3"
refused "" 2 "$d/out" "not a regular file"
if [ ! -L "$f" ] || [ "$(readlink -- "$f")" != "$t" ]; then
  wrong "SETTINGS_FILE is no longer the symbolic link to $t"
elif [ "$(stat -c %i -- "$f")" != "$lino" ]; then
  wrong "SETTINGS_FILE is a new symbolic link"
fi
same_file "the link's target: " "$t" "$d/copy" "$tmode" "$tino"
common_checks "" "$d/out"
# Again, the link pointed at a file that is not JSON, holding the planted value (not_json, of the not-json case).
t="$d/config/target-not-json"
plant_file "$t" not_json 600
grep -qF -- "$PLANT" "$t" || could_not_run "case $cname: the planted value is not in $t"
if jq -e . "$t" >/dev/null 2>&1; then could_not_run "case $cname: $t is JSON"; fi
ln -sfn "$t" "$f" || could_not_run "case $cname: cannot point the link at $t"
[ -L "$f" ] && [ "$(readlink -- "$f")" = "$t" ] || could_not_run "case $cname: $f is not a link to $t"
ls -A "$d/config" >"$d/names.before"
sha=$(sha16 "$t")
tmode=$(stat -c %a -- "$t") tino=$(stat -c %i -- "$t") lino=$(stat -c %i -- "$f")
run_script "$d/out" "" "$f" "$sha" "$P1" "$P2" "$P3"
refused "target not JSON: " 2 "$d/out" "not a regular file"
if [ ! -L "$f" ] || [ "$(readlink -- "$f")" != "$t" ]; then
  wrong "target not JSON: SETTINGS_FILE is no longer the symbolic link to $t"
elif [ "$(stat -c %i -- "$f")" != "$lino" ]; then
  wrong "target not JSON: SETTINGS_FILE is a new symbolic link"
fi
same_file "target not JSON: the link's target: " "$t" "$d/copy" "$tmode" "$tino"
common_checks "target not JSON: " "$d/out"
end

begin format
# The plant: each text holds the escape once, and only ASCII bytes.
for fn in settings_format settings_format_after; do
  "$fn" >"$d/$fn.text" || could_not_run "case $cname: cannot write the text of $fn"
  [ "$(grep -cF -- "\"name\": \"Caf${BS}u00e9\"," "$d/$fn.text")" = 1 ] \
    || could_not_run "case $cname: the text of $fn does not hold the JSON unicode escape once"
  [ "$(LC_ALL=C tr -d '\000-\177' <"$d/$fn.text" | wc -c)" = 0 ] \
    || could_not_run "case $cname: the text of $fn holds a byte outside ASCII"
done
deletion_run "" 600 settings_format settings_format_after "$P1" "$P2" "$P3"
end

if [ "${#problems[@]}" -eq 0 ]; then pass "$cases cases as expected for delete-plugin-entries.sh at $src"; fi
fail "${#problems[@]} of $cases cases not as expected for delete-plugin-entries.sh at $src: ${problems[*]}"
