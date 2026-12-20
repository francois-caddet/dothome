#!/usr/bin/env bash
# Test the helper of the tests of git-checks.nix, scripts/lib/git-checks-test.sh: what it must refuse for those tests to
# mean something. Each trial is a small script of its own, run as a test would be; it is right when it ends with the
# status wanted, and prints the text wanted.
# - ended-in-...: an ok or a wrong in a subshell, a pipeline or a substitution, where it would be lost, is COULD NOT RUN;
# - named-twice: so is a name that is twice in CASES, which would count for two cases;
# - stopped: a test that is stopped while nix works says so where it was started, not in the log of nix;
# - environment: g gives git what GC_ENV holds and nothing else that it does not name;
# - value-..., list-...: no_value refuses a text that holds a value, a part of one, or a list of numbers in any form;
# - ear-...: by_ear wants each fingerprint whole, and takes an accent in it, nowhere else;
# - letters: made-up values spell none of the words that gitleaks takes for an example, but for one letter repeated.
# Usage: test-git-checks-helper.sh (no argument).
# The trials are texts for another bash:
# shellcheck disable=SC2016
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-helper.sh (no argument)"
make_workdir
{ mkdir "$WORK/scripts" && ln -s "$REPO_ROOT/scripts/lib" "$WORK/scripts/lib"; } \
  || could_not_run "cannot make the folder of the trials"
trials=0 problems=()

# try NAME STATUS TEXT SCRIPT
try() {
  local out=$WORK/out status=0 last
  trials=$((trials + 1))
  {
    echo 'source "$(dirname "$0")/lib/common.sh" || exit 9'
    echo 'source "$(dirname "$0")/lib/git-checks-test.sh" || exit 9'
    # The folder of the trial is not the repository.
    printf 'REPO_ROOT=%q\nmake_workdir\n' "$REPO_ROOT"
    echo "$4"
  } >"$WORK/scripts/trial.sh" || could_not_run "cannot write the trial $1"
  bash "$WORK/scripts/trial.sh" >"$out" 2>&1 || status=$?
  last=$(tail -n 1 "$out") || could_not_run "cannot read what the trial $1 prints"
  if [ "$status" = "$2" ] && grep -qF -- "$3" "$out"; then
    echo "ok: $1"
  elif [ "$status" != "$2" ] && [ "$status" != 0 ] && [ "$status" != 1 ]; then
    could_not_run "the trial $1 stopped with status $status: $last"
  else
    problems+=("$1")
    echo "WRONG: $1: status $status, not $2 with the text \"$3\"; its last line: $last"
  fi
}

misplaced="verdict in a subshell or a pipeline"
try ended-in-subshell 2 "$misplaced" 'CASES=(a b); (wrong a reason) || true; ok a; ok b; gc_end good'
try ended-in-pipeline 2 "$misplaced" \
  'CASES=(a b); echo x | while read -r _; do wrong a reason; done; ok a; ok b; gc_end good'
try ended-in-substitution 2 "$misplaced" 'CASES=(a b); text=$(wrong a reason) || true; ok a; ok b; gc_end good'
try ended-in-pipeline-ok 2 "$misplaced" 'CASES=(a b); echo x | ok a; ok b; gc_end good'
try ended-in-place 0 "PASS: good (2 cases)" 'CASES=(a b); ok a; ok b; gc_end good'
# Here env stands for git, which takes -C too, and printenv for its command.
try environment 0 "PASS: as wanted" 'export GIT_DIR=/outside; _gc_bash=/bash GC_HOME=/home GC_GIT=$(command -v env)
shown() { g "$WORK" "$(command -v printenv)" | LC_ALL=C sort; }
GC_ENV=(VAR_ONE="a b" VAR_TWO=); with=$(shown); GC_ENV=(); without=$(shown)
always=$(printf "%s\n" GIT_CONFIG_NOSYSTEM=1 HOME=/home PATH=/bash TMPDIR="$WORK/hooks-tmp")
if [ "$without" != "$always" ]; then fail "without GC_ENV"; fi
if [ "$with" != "$always"$'"'\nVAR_ONE=a b\nVAR_TWO='"' ]; then fail "with GC_ENV"; fi
pass "as wanted"'
try named-twice 2 "CASES names a case twice: a" 'CASES=(a b a); gc_setup; ok a; ok b; gc_end good'
# A nix that stops the trial.
try stopped 2 "stopped by SIGTERM before reaching a verdict" 'need_jq; mkdir "$WORK/bin"
printf "#!%s\nkill -s TERM \$PPID\n" "$BASH" >"$WORK/bin/nix"; chmod +x "$WORK/bin/nix"; PATH=$WORK/bin:$PATH
CASES=(a); gc_setup; ok a; gc_end good'

# accepted NAME CHECK PRINT, and refused NAME REASON CHECK PRINT: what CHECK says of the text that PRINT prints.
# V is a made-up value of 20 characters, and L a list of 16 numbers. N is a file name with two accents, and M the same
# as macOS writes it.
made_up='V=$(fake_text 20) L=$(fake_numbers 16 | paste -sd " ")
N=$'"'d\\303\\251p\\303\\264t.txt'"' M=$'"'de\\314\\201po\\314\\202t.txt'"'
'
check() { echo "$made_up{ $2; } >\"\$WORK/text\"; if $1; then pass accepted; else fail \"\$GC_WHY\"; fi"; }
accepted() { try "$1" 0 "PASS: accepted" "$(check "$2" "$3")"; }
refused() { try "$1" 1 "FAIL: $2" "$(check "$3" "$4")"; }

shown="it holds a value that must not be shown, or a part of it"
refused value-whole "$shown" 'no_value "$WORK/text" "$V"' 'echo "It is $V."'
refused value-start "$shown" 'no_value "$WORK/text" "$V"' 'echo "It is ${V:0:8}..."'
refused value-middle "$shown" 'no_value "$WORK/text" "$V"' 'echo "It is ${V:5:8}."'
refused value-end "$shown" 'no_value "$WORK/text" "$V"' 'echo "It is ${V:12}."'
refused value-cut "$shown" 'no_value "$WORK/text" "${V:0:12}"' 'printf "It is %s\n  %s.\n" "${V:0:6}" "${V:6:6}"'
refused value-second "$shown" 'no_value "$WORK/text" "$L" "$V"' 'echo "It is $V."'
accepted value-seven 'no_value "$WORK/text" "$V"' 'echo "It is ${V:0:7}."'
accepted value-absent 'no_value "$WORK/text" "$V" "$L"' 'echo "A token is at line 3."'
refused list-spaces "$shown" 'no_value "$WORK/text" "$L"' 'echo "[ $L ]"'
refused list-commas "$shown" 'no_value "$WORK/text" "$L"' 'echo "[${L// /, }]"'
refused list-lines "$shown" 'no_value "$WORK/text" "$L"' 'tr " " "\n" <<<"$L"'
refused list-given-with-commas "$shown" 'no_value "$WORK/text" "${L// /, }"' 'echo "[ $L ]"'
refused list-part "$shown" 'no_value "$WORK/text" "$L"' 'set -- $L; echo "${*:4:9}"'

absent="no line ends with the fingerprint, whole"
accepted ear-whole 'by_ear "$WORK/text" "$N:rule:1"' 'printf "Refused.\nFingerprint: %s:rule:1\n" "$N"'
refused ear-other-line "$absent" 'by_ear "$WORK/text" "$N:rule:1"' 'echo "Fingerprint: $N:rule:12"'
refused ear-not-whole "$absent" 'by_ear "$WORK/text" "pot.txt:rule:1"' 'echo "Fingerprint: depot.txt:rule:1"'
accepted ear-start-alike 'by_ear "$WORK/text" "$N:rule:1" "$N:rule:12"' 'printf "Fingerprint: $N:rule:%s\n" 1 12'
accepted ear-given-twice 'by_ear "$WORK/text" "$N:rule:1" "$N:rule:1"' 'echo "Fingerprint: $N:rule:1"'
accepted ear-shown-twice 'by_ear "$WORK/text" "$N:rule:1"' 'printf "$N:rule:%s\n" 1 1'
accepted ear-macos 'by_ear "$WORK/text" "$M:rule:1"' 'echo "Fingerprint: $M:rule:1"'
accepted ear-not-utf-8 'by_ear "$WORK/text" "$(printf "x\357\277\275:rule:1")"' 'printf "Fingerprint: x\357\277\275:rule:1\n"'
refused ear-accent-elsewhere "it holds a control character or a character outside ASCII" \
  'by_ear "$WORK/text" "$N:rule:1"' 'printf "%s\nFingerprint: %s:rule:1\n" "$N" "$N"'

# In the built configuration, each of these words is alone on its line, between quotes. There are more than 1,400: if
# fewer than 1,000 are found, they are written another way.
try letters 0 "PASS: spelled: none" "$(
  cat <<'END'
rules=$(gc_nix build --no-link --print-out-paths rules) || could_not_run "gitleaks' configuration does not build"
sed -nE '/^ *stopwords = \[/,/^ *\]/ s/^ *"(.*)",?$/\1/p' "$rules" >"$WORK/words"
[ "$(wc -l <"$WORK/words")" -gt 1000 ] || could_not_run "the words are not where they are looked for"
spelled=$(awk -v letters="^[$_gc_alphabet]+$" '$0 ~ letters && $0 !~ "^" substr($0, 1, 1) "+$"' "$WORK/words" | sort -u)
if [ -z "$spelled" ]; then pass "spelled: none"; else fail "spelled:" $spelled; fi
END
)"

if [ "${#problems[@]}" -gt 0 ]; then fail "${#problems[@]} of $trials trials: ${problems[*]}"; fi
pass "the helper of the tests of git-checks.nix refuses what it must ($trials trials)"
