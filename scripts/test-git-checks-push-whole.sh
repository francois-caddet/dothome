#!/usr/bin/env bash
# Test that the check at push reads all that a push would publish, with the hooks that fcaddet declares (git-checks.nix,
# git-checks/): whatever the settings, the attributes and the size of the push are, and that it says COULD NOT RUN when a
# tool fails. What a push must do is in scripts/lib/git-checks-push-test.sh, and scripts/test-git-checks-push.sh is the test
# of where a secret is found and of what is said, and scripts/test-git-checks-push-changed.sh that of a secret that a commit
# changes in part. The three can run side by side.
# The cases broken and git-fails give the hook a tool that fails in one way. The case large is timed, with a limit far above
# what it takes: run nothing that keeps all processors or the disk busy beside this test, such as a build.
# Usage: test-git-checks-push-whole.sh (no argument).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
source "$(dirname "$0")/lib/git-checks-push-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-push-test.sh"
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-push-whole.sh (no argument)"
CASES=(
  attributes own-config settings old-setting merge-program large cut counted marked odd-commits odd-remote many-commits
  many-references
  broken git-fails stopped nothing-left
)
gc_setup
hook_setup

# Git reads no .gitattributes from an empty folder, unless attr.tree names where they are.
start attributes
for attribute in -diff binary "diff=none -text"; do
  pair "attributes-${attribute%%[ =]*}"
  echo "* $attribute" | put "$repo" .gitattributes
  token
  KNOWN=$TOKEN
  notes "$KNOWN" | put "$repo" known.txt
  past "$repo"
  publish main
  must "$repo" config attr.tree HEAD
  must "$repo" config diff.none.binary true
  token
  { notes "$KNOWN"; notes "$TOKEN"; } | put "$repo" known.txt
  with_token new.txt
  places=$(in_file "$COMMIT" known.txt 8)$NL$(in_file "$COMMIT" new.txt 3)
  refused "$attribute" "$places" "$repo" "${PUSH[@]}"
  must "$repo" config --unset attr.tree
  GC_ENV=(GIT_ATTR_SOURCE=HEAD)
  refused "$attribute, with GIT_ATTR_SOURCE" "$places" "$repo" "${PUSH[@]}"
  GC_ENV=()
done
if home_of systemFile; then
  GC_HOME=$VARIANT_HOME refused "-diff in /etc/gitattributes" "$places" "$repo" "${PUSH[@]}"
fi
finish

# The repository's own files about gitleaks change nothing, nor does the configuration in the environment.
start own-config
pair own-config
configuration='[allowlist]
paths = [".*"]'
for file in .gitleaks.toml gitleaks.toml; do put "$repo" "$file" "$configuration"; done
with_token notes.txt
refused "committed" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
GC_ENV=(GITLEAKS_CONFIG="$repo/.gitleaks.toml" GITLEAKS_CONFIG_TOML="$configuration")
refused "in the environment" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
GC_ENV=()
finish

# --- What must not change the check. Each setting or variable, alone, with a token on a later line of a known file, in a
# signed commit, and two in a commit without a parent, one of them in its message. The known file has a token that the
# remote has too, on a line that does not change, so to read more than what changes is not the answer either.
start settings
printf '#!%s\necho nothing\n' "$(gc_index .bash)/bash" >"$WORK/nothing"
# Signs with a word, and says two lines when git asks whether a signature is good.
cat >"$WORK/sign" <<END
#!$(gc_index .bash)/bash
case " \$* " in
  *" --verify "*) echo "gpg: Signature made today" >&2; echo "[GNUPG:] GOODSIG 0 Test Author" ;;
  *) while read -r _; do :; done; echo "[GNUPG:] SIG_CREATED " >&2
     printf '%s\n' "-----BEGIN PGP SIGNATURE-----" "" c2lnbmF0dXJl "-----END PGP SIGNATURE-----" ;;
esac
END
chmod +x "$WORK/nothing" "$WORK/sign"
pair settings
token
KNOWN=$TOKEN
{ ordinary 1 29; address "$KNOWN"; ordinary 31 40; } | put "$repo" folder/known.txt
past "$repo"
publish main
token
{ echo "Another first line."; ordinary 2 19; address "$TOKEN"; ordinary 21 29; address "$KNOWN"; ordinary 31 40; } \
  | put "$repo" folder/known.txt
must "$repo" -c gpg.program="$WORK/sign" commit -q --no-verify -S -m "docs: signed"
COMMIT=$(g "$repo" rev-parse HEAD)
if ! g "$repo" cat-file commit HEAD | gc_grep "^gpgsig "; then could_not_run "the commit has no signature"; fi
places=$(in_file "$COMMIT" folder/known.txt 20)
must "$repo" switch -q --orphan fresh
token
notes "$TOKEN" | put "$repo" notes.txt
token
record "docs: fresh$NL${NL}With $TOKEN."
places+=$NL$(in_file "$COMMIT" notes.txt 3)$NL$(in_message "$COMMIT" 3)
must "$repo" config gpg.program "$WORK/sign"
must "$repo" config diff.planted.command "$WORK/nothing"
must "$repo" config diff.planted.textconv "$WORK/nothing"
BOTH=(push -q origin main fresh)
refused "no setting" "$places" "$repo" "${BOTH[@]}"
for setting in color.ui=always color.diff=always format.pretty=oneline log.date=relative log.showRoot=false \
  log.abbrevCommit=true diff.interHunkContext=50 diff.context=9 log.showSignature=true core.bigFileThreshold=10 \
  diff.external="$WORK/nothing" diff.noprefix=true diff.mnemonicPrefix=true diff.srcPrefix=x/ diff.dstPrefix=x/ \
  diff.renames=false diff.algorithm=patience diff.relative=true diff.orderFile="$WORK/nothing" diff.wordRegex=. \
  core.quotePath=false core.abbrev=4 log.decorate=full log.follow=true log.diffMerges=off log.mailmap=false \
  diff.statGraphWidth=1 core.commentChar=+ i18n.logOutputEncoding=ISO-8859-1 color.diff.new=red; do
  must "$repo" config "${setting%%=*}" "${setting#*=}"
  refused "$setting" "$places" "$repo" "${BOTH[@]}"
  must "$repo" config --unset "${setting%%=*}"
  refused "git -c $setting" "$places" "$repo" -c "$setting" "${BOTH[@]}"
done
# With one of these two, gitleaks would name no commit. The check would still find which one it is, by reading the
# commits again by halves: the same answer, but in many more calls of git when the push is large.
if home_of git; then
  calls=""
  for setting in git-checks-test.marker=nothing log.date=relative format.pretty=oneline; do
    : >"$WORK/calls"
    GC_ENV=(CHECKS_TEST_FAIL=0 CHECKS_TEST_CALLS="$WORK/calls")
    must "$repo" config "${setting%%=*}" "${setting#*=}"
    GC_HOME=$VARIANT_HOME refused "$setting, calls counted" "$places" "$repo" "${BOTH[@]}"
    must "$repo" config --unset "${setting%%=*}"
    GC_ENV=()
    count=$(wc -l <"$WORK/calls")
    if [ "$count" -lt 5 ]; then bad "$setting: the check made $count calls of git, which is not believable"; fi
    if [ "$count" != "${calls:=$count}" ]; then bad "$setting: the check makes $count calls of git, not $calls"; fi
  done
fi
must "$repo" worktree add -q "$WORK/repos/settings-linked" -b linked main
for attribute in -diff diff=planted; do
  echo "* $attribute" >"$WORK/attributes"
  must "$repo" config core.attributesFile "$WORK/attributes"
  refused "$attribute in core.attributesFile" "$places" "$repo" "${BOTH[@]}"
  must "$repo" config --unset core.attributesFile
  cp "$WORK/attributes" "$repo/.git/info/attributes" || could_not_run "cannot write .git/info/attributes"
  refused "$attribute in .git/info/attributes" "$places" "$repo" "${BOTH[@]}"
  refused "the same, from a linked worktree" "$places" "$WORK/repos/settings-linked" "${BOTH[@]}"
  rm "$repo/.git/info/attributes"
done
for variable in GIT_DIFF_OPTS=-u9 GIT_EXTERNAL_DIFF="$WORK/nothing" GIT_LITERAL_PATHSPECS=1 \
  GIT_PAGER="$WORK/nothing" GIT_REDIRECT_STDERR="$WORK/nothing" PYTHONHOME=/nowhere; do
  GC_ENV=("$variable")
  refused "${variable%%=*}" "$places" "$repo" "${BOTH[@]}"
done
# At such a push, git prints its own traces, or its last line in French, and it puts itself first on the PATH of the hook.
# So the program is started without it. A locale that is not installed makes bash warn at its start, as does the git that
# gitleaks runs, a script of bash, when it is started under it.
mkdir "$WORK/another"
cp "$WORK/nothing" "$WORK/another/git" || could_not_run "cannot make another git"
missing=LC_ALL=xx_XX.UTF-8
wrapper=$(dirname "$PROGRAM")/../libexec/gitleaks/git
[ -x "$wrapper" ] || could_not_run "the program has no git for gitleaks at $wrapper"
env -i "$missing" "$wrapper" --version >/dev/null 2>"$WORK/locale" || could_not_run "the git for gitleaks fails under $missing"
gc_grep -F -e "setlocale: LC_ALL: cannot change locale" "$WORK/locale" \
  || could_not_run "the git for gitleaks gives no warning under $missing"
for variable in GIT_TRACE=1 GIT_TRACE_SETUP=1 GIT_TRACE2=1 GIT_TRACE2_EVENT=1 LC_ALL=fr_FR.UTF-8 LC_ALL=POSIX "$missing" \
  PATH="$WORK/another"; do
  GC_ENV=("$variable")
  by_hand refs/heads/main refs/heads/fresh
  refusal "$variable" "$places"
done
# More of them than the check gives git itself, which takes their place from the first on.
GC_ENV=(GIT_CONFIG_COUNT=20)
for i in {0..19}; do GC_ENV+=("GIT_CONFIG_KEY_$i=core.bigFileThreshold" "GIT_CONFIG_VALUE_$i=10"); done
refused "GIT_CONFIG_COUNT" "$places" "$repo" "${BOTH[@]}"
GC_ENV=()
# git replace shows another commit, and the remote receives the real one.
must "$repo" replace "$COMMIT" "$(g "$repo" rev-parse origin/main)"
refused "a replaced commit" "$places" "$repo" "${BOTH[@]}"
must "$repo" replace -d "$COMMIT"
must "$repo" replace "$COMMIT:notes.txt" "$(g "$repo" rev-parse origin/main:folder/known.txt)"
refused "a replaced content" "$places" "$repo" "${BOTH[@]}"
finish

# To show a merge, git merges again. merge.default names the program that does it: the check starts none of the user's.
start merge-program
printf '#!%s\necho started >%q\nexit 1\n' "$(gc_index .bash)/bash" "$WORK/merge-program-ran" >"$WORK/merge-program"
chmod +x "$WORK/merge-program"
pair merge-program
conflicting notes.txt
token
typed "$TOKEN" | put "$repo" notes.txt
record "Merge other"
must "$repo" config merge.default planted
for program in merge-program not-there; do
  must "$repo" config merge.planted.driver "$WORK/$program %A"
  refused "$program" "$(in_file "$COMMIT" notes.txt 3 github-pat b/notes.txt)" "$repo" "${PUSH[@]}"
done
if [ -e "$WORK/merge-program-ran" ]; then bad "the check starts the program that merge.default names"; fi
typed nothing | put "$repo" notes.txt
must "$repo" commit -q --amend --no-verify -m "Merge other"
accepted "a program that is not there, without a token" "$repo" "${PUSH[@]}"
finish

start large
pair large-text
token
FIRST=$TOKEN
token
{ address "$FIRST"; ordinary 2 60000; address "$TOKEN"; } | put "$repo" large.txt
[ "$(wc -c <"$repo/large.txt")" -gt 2000000 ] || could_not_run "the text is smaller than it should be"
record
refused "a text of more than 2 MB" "$(in_file "$COMMIT" large.txt 1)$NL$(in_file "$COMMIT" large.txt 60001)" "$repo" "${PUSH[@]}"
publish main
token
address "$TOKEN" >>"$repo/large.txt"
must "$repo" add large.txt
record
refused "one more line of it" "$(in_file "$COMMIT" large.txt 60002)" "$repo" "${PUSH[@]}"
pair large
random 20000000 | put "$repo" large.bin
record
before=$(now)
accepted "20 MB" "$repo" "${PUSH[@]}"
took=$(($(now) - before))
echo "    a push of a binary file of 20 MB takes $took ms"
if [ "$took" -gt 10000 ]; then bad "it takes $took ms, more than 10 seconds"; fi
finish

# In a folder, gitleaks reads a text in pieces of about 125,000 bytes when it has no empty line, and does not see a key that
# lies across two of them. In what a commit adds, it sees every key.
start cut
pair cut
{ ordinary 1 2500; for number in {1..60}; do pem "PRIVATE KEY"; done; } | put "$repo" keys.txt
record
mkdir "$WORK/cut" || could_not_run "cannot make a folder"
VALUES+=("$(sed -n 2502p "$repo/keys.txt")" "$(sed -n 2919p "$repo/keys.txt")")
cp "$repo/keys.txt" "$WORK/cut" || could_not_run "cannot copy a file"
status=0
"$GC_GITLEAKS" dir "$WORK/cut" --config "$GC_RULES" --exit-code 42 --redact=100 --report-format json --report-path "$WORK/cut.json" \
  >"$WORK/cut.log" 2>&1 || status=$?
[ "$status" = 42 ] || could_not_run "gitleaks ends with status $status"
count=$(jq length "$WORK/cut.json") || could_not_run "jq cannot read the report of gitleaks"
[ "$count" -lt 60 ] || could_not_run "gitleaks sees the $count keys in a folder, so none lies across two pieces"
# the_keys: sets PLACES to theirs, in the last commit.
the_keys() {
  local number
  PLACES=""
  for number in {0..59}; do PLACES+=${PLACES:+$NL}$(in_file "$COMMIT" keys.txt $((2501 + 7 * number)) private-key); done
}
the_keys
refused "60 keys" "$PLACES" "$repo" "${PUSH[@]}"
# In a merge of three, one of them has the lines before such a key. Against that one, gitleaks gives the key another column.
first=$(jq '[range(2501; 2921; 7)] - [.[].StartLine] | .[0]' "$WORK/cut.json") || could_not_run "jq cannot read the report of gitleaks"
pair cut-three
start_with one two
for branch in one two main; do
  must "$repo" switch -q "$branch"
  if [ "$branch" = one ]; then head -n $((first - 1)) "$WORK/cut/keys.txt" | put "$repo" keys.txt; fi
  put "$repo" "$branch.txt" "Of $branch."
  past "$repo"
done
publish main one two
three_again
put "$repo" keys.txt <"$WORK/cut/keys.txt"
record "Merge one and two"
the_keys
PLACES=$(sed -n "$(((first - 2501) / 7 + 1)),\$p" <<<"$PLACES")
refused "the keys from line $first on, in a merge of three" "$PLACES" "$repo" "${PUSH[@]}"
finish

# --- Whether all is read. The check compares how much gitleaks reads with how much git says the commits add. Each of
# these kinds of change is a commit, and only the last one has a token: no kind may make the two differ.
start counted
pair counted
text() { must "$repo" add -A; past "$repo" "docs: $1"; }
printf 'a\nb\nc\n' | put "$repo" a.txt
printf 'echo\n' | put "$repo" x.sh
text "the first"
printf 'a\nb\nc' | write "$repo" a.txt
text "the last line break taken out"
printf 'a\nb\nc\nd' | write "$repo" a.txt
text "a line after it"
printf 'a\nb\nc\nd\n' | write "$repo" a.txt
text "a last line break added"
printf 'one line' | write "$repo" n.txt
text "a file without a line break"
printf 'a\r\nb\r\n' | write "$repo" crlf.txt
printf 'a\rb\rc' | write "$repo" cr.txt
printf '\r\r\n\r' | write "$repo" cr-and-crlf.txt
text "carriage returns"
write "$repo" empty </dev/null
printf '\n' | write "$repo" one-break
printf '\n\n\n' | write "$repo" breaks
text "nothing, and nothing but line breaks"
chmod +x "$repo/x.sh"
text "a change of mode alone"
random 5000 | write "$repo" b.bin
{ head -c 9000 /dev/zero | tr '\0' x; printf '\0y\n\0\0\n'; } | write "$repo" late-nul
printf 'text\n' | iconv -t UTF-16 | write "$repo" utf-16 || could_not_run "iconv failed"
printf '\351\377\n' | write "$repo" latin-1
text "binary files, and one that git takes for a text"
must "$repo" mv a.txt moved.txt
text "a file moved"
must "$repo" mv moved.txt again.txt
printf 'a\nb\nc\nD\n' | write "$repo" again.txt
text "a file moved and changed"
printf 'example.org/x v1.0.0 h1:abc=\n' | write "$repo" go.sum
text "go.sum, which the rules leave out"
cat >"$repo/marks.txt" <<'END'
++ b/x
-- a/x
+++ c
--- d
@@ -1 +1 @@
diff --git a/x b/x
commit 0123456789012345678901234567890123456789
Author: Nobody <nobody@example.org>
\ No newline at end of file
> x
< y
5	0	z
END
text "lines that look like those of a patch"
printf -- '-- a/x\n\\ No newline at end of file' | write "$repo" marks.txt
text "such lines deleted, and one left without a line break"
write "$repo" "a space" "x"
write "$repo" 'a"quote' "y"
printf 'z' | write "$repo" $'odd\377'
printf 'x' | write "$repo" $'tab\t'
text "odd names"
ln -s a/b/c "$repo/link"
text "a link"
rm "$repo/link"
printf 'a/b/c' | write "$repo" link
text "a link becomes a file with its text"
must "$repo" rm -q crlf.txt
text "a file deleted"
# Without context, as gitleaks asks for it, git may show the same change with other lines: here it takes another one of the
# empty lines for the old one.
many() { for ((i = 1; i <= 200; i++)); do echo "Line $i."; if [ $((i % 10)) = 0 ]; then echo; fi; done; }
{ printf '\n\n'; many; } | write "$repo" many.txt
text "a file with many empty lines"
{ printf 'new %s\n' 0 1 2 3; echo; printf 'new %s\n' 5 6 7; many; } | write "$repo" many.txt
text "a change that git shows in two ways"
for context in 0 3; do
  must "$repo" show --format= "-U$context" --output="$WORK/context-$context" HEAD
  grep '^+' "$WORK/context-$context" | wc -l >"$WORK/lines-$context"
done
if cmp -s "$WORK/lines-0" "$WORK/lines-3"; then could_not_run "git shows this change in one way only"; fi
past_empty() { must "$repo" commit -q --no-verify --allow-empty -m "docs: nothing"; }
past_empty
must "$repo" update-index --add --cacheinfo "160000,$(g "$repo" rev-parse HEAD),submodule"
past "$repo" "docs: a submodule"
with_token notes.txt
refused "all kinds of change" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
# With this file, git shows a binary file as a text.
echo "*.none -diff" >"$repo/.git/info/attributes"
refused "the same, with .git/info/attributes" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
notes nothing | put "$repo" notes.txt
must "$repo" commit -q --amend --no-verify -m "docs: clean"
by_hand refs/heads/main
if [ "$STATUS" != 0 ] || [ -s "$OUT" ]; then said; bad "without the token, with .git/info/attributes: status $STATUS"; fi
rm "$repo/.git/info/attributes"
accepted "without the token" "$repo" "${PUSH[@]}"
finish

# gitleaks skips a text with the mark of another kind of file at its place, and a folder named go.sum, until the check moves
# the reason, as at commit: in a file and in a message. In what git log shows, gitleaks drops a file whose name, or the name
# that it is moved from, ends in a backslash, and says nothing: that one is read whole only. Each with a secret, among others,
# and without one.
start marked
declare -A KINDS=(
  [tar.txt]=${MARKS[tar]} [dicm.txt]=${MARKS[dicm]} [iso.txt]=${MARKS[iso]}
  [two.txt]="$((127 - 1)) DICM 256 ustar" [three.txt]="$((127 - 1)) DICM 256 ustar $((32768 - 2)) CD001"
)
pair marked-messages
start_with
for name in "${!KINDS[@]}"; do
  token
  # shellcheck disable=SC2086
  must "$repo" commit -q --allow-empty --no-verify -m "$(marked ${KINDS[$name]}; notes "$TOKEN")"
  COMMIT=$(plain "$repo" rev-parse HEAD)
  refused "a message like $name" "$(in_message "$COMMIT" 6)" "$repo" "${PUSH[@]}"
  # shellcheck disable=SC2086
  must "$repo" commit -q --amend --allow-empty --no-verify -m "$(marked ${KINDS[$name]}; notes nothing)"
done
accepted "messages without a secret" "$repo" "${PUSH[@]}"
pair marked
start_with
# shellcheck disable=SC2086 # the places and the marks are words
for name in "${!KINDS[@]}"; do token; { marked ${KINDS[$name]}; notes "$TOKEN"; } | put "$repo" "$name"; done
for name in a.txt go.sum/notes.txt z.txt; do token; notes "$TOKEN" | put "$repo" "$name"; done
record
each=()
for name in "${!KINDS[@]}"; do each+=("$(in_file "$COMMIT" "$name" 6)"); done
for name in a.txt go.sum/notes.txt z.txt; do each+=("$(in_file "$COMMIT" "$name" 3)"); done
refused "texts with marks and a folder go.sum, among others" "$(printf '%s\n' "${each[@]}")" "$repo" "${PUSH[@]}"
# shellcheck disable=SC2086
for name in "${!KINDS[@]}"; do { marked ${KINDS[$name]}; notes nothing; } | put "$repo" "$name"; done
for name in a.txt go.sum/notes.txt z.txt; do notes nothing | put "$repo" "$name"; done
must "$repo" commit -q --amend --no-verify -m "docs: marked"
token
notes "$TOKEN" | put "$repo" 'end\'
token
printf 'Notes.\n\nAt %s.' "$TOKEN" | put "$repo" 'short\'
ordinary 1 20 | put "$repo" 'from\'
record
each=("$(in_file "$COMMIT" 'end\\' 3 github-pat 'end\')" "$(in_file "$COMMIT" 'short\\' 3 github-pat 'short\')")
refused "names that end in a backslash, one without a line break at its end" "$(printf '%s\n' "${each[@]}")" \
  "$repo" "${PUSH[@]}"
notes nothing | put "$repo" 'end\'
printf 'Notes.' | put "$repo" 'short\'
must "$repo" commit -q --amend --no-verify -m "docs: ends in a backslash"
must "$repo" mv 'from\' moved.txt
token
address "$TOKEN" >>"$repo/moved.txt"
must "$repo" add moved.txt
record
plain "$repo" diff --name-status HEAD~1 HEAD >"$WORK/moved" || could_not_run "git cannot list a move"
gc_grep -E '^R' "$WORK/moved" || could_not_run "git does not take the file for a moved one"
refused "a file moved from such a name" "$(in_file "$COMMIT" moved.txt 21)" "$repo" "${PUSH[@]}"
ordinary 1 21 | put "$repo" moved.txt
must "$repo" commit -q --amend --no-verify -m "docs: moved"
accepted "the same without a secret" "$repo" "${PUSH[@]}"
# A key wholly new below a first line of a key alone, with gitleaks:allow between them, in such a name: the rule
# private-key takes the key from its own first line, where the comment is not, so the whole reading alone finds it.
pair marked-lone
start_with
alone=$(printf -- '-----BEGIN PRIVATE KEY-----\n%s\n# gitleaks:allow\n%s' "$(ordinary 1 1)" "$(ordinary 2 2)")
[[ ${alone#*$NL} != *-----* ]] || could_not_run "the lines below a first line alone have five dashes"
printf 'Notes.\n%s\n' "$alone" | put "$repo" 'lone\'
past "$repo"
publish main
key=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$key")")
printf 'Notes.\n%s\n%s\n' "$alone" "$key" | put "$repo" 'lone\'
record
refused "a key below a first line alone and a gitleaks:allow, in such a name" \
  "$(in_file "$COMMIT" 'lone\\' 6 private-key 'lone\')" "$repo" "${PUSH[@]}"
# When such a file adds no byte and comes first in its commit, gitleaks gives the next files of that commit the name of the
# commit before it in what git log shows, here the newer one.
pair marked-first
start_with
: >"$repo/a\\" || could_not_run "cannot write a file"
must "$repo" add 'a\'
with_token b.txt
OLDER=$COMMIT
put "$repo" c.txt "Newer."
record
refused "an empty one first, a secret after it" "$(in_file "$OLDER" b.txt 3)" "$repo" "${PUSH[@]}"
pair marked-first-deleted
put "$repo" 'a\' "Gone soon."
start_with
must "$repo" rm -q 'a\'
with_token b.txt
OLDER=$COMMIT
put "$repo" c.txt "Newer."
record
refused "one deleted first, a secret after it" "$(in_file "$OLDER" b.txt 3)" "$repo" "${PUSH[@]}"
# Where the old reading named the file, as it could not be read: in the middle of a push, beside a newer one, two in one
# commit, in a merge of three and in a merge with a conflict.
pair unread
start_with
for number in 1 2 3; do put "$repo" "$number.txt" "Number $number."; past "$repo"; done
with_token 'end\'
DROPPED=$COMMIT
for number in 4 5 6; do put "$repo" "$number.txt" "Number $number."; past "$repo"; done
put "$repo" 'last\' "The last one."
put "$repo" 'next\' "The next one."
record
refused "in the middle, and two newer ones in one commit" "$(in_file "$DROPPED" 'end\\' 3 github-pat 'end\')" \
  "$repo" "${PUSH[@]}"
pair unread-three
three
token
notes "$TOKEN" | put "$repo" 'end\'
record "Merge one and two"
refused "in a merge of three" "$(in_file "$COMMIT" 'end\\' 3 github-pat 'end\')" "$repo" "${PUSH[@]}"
pair unread-merge
conflicting 'end\'
token
typed "$TOKEN" | put "$repo" 'end\'
record "Merge other"
refused "in a merge with a conflict" "$(in_file "$COMMIT" 'end\\' 3 github-pat 'end\')" "$repo" "${PUSH[@]}"
typed nothing | put "$repo" 'end\'
must "$repo" commit -q --amend --no-verify -m "Merge other"
accepted "the same without a secret" "$repo" "${PUSH[@]}"
# A link has no text that the check reads whole: one that gitleaks drops is not read at all. A file deleted beside it, which
# gitleaks leaves out too, is not named.
pair unread-link
put "$repo" 'a\' "Gone soon."
start_with
must "$repo" rm -q 'a\'
ln -s "notes-$(fake_text 8)" "$repo/link\\" || could_not_run "cannot make a link"
must "$repo" add 'link\'
record
cannot "a link whose name ends in a backslash" "$(unread "$COMMIT" 'link\\')" "$repo" "${PUSH[@]}"
# A text that gitleaks does not read whole, with any number of empty lines in front, as the stand-in unreadable makes one.
if home_of unreadable; then
  pair unreadable
  start_with
  { echo unreadable; notes nothing; } | put "$repo" notes.txt
  record
  GC_HOME=$VARIANT_HOME cannot "a text never read whole" "$(unread "$COMMIT" notes.txt)" "$repo" "${PUSH[@]}"
  notes nothing | put "$repo" notes.txt
  must "$repo" commit -q --amend --no-verify -m "docs: x$NL${NL}unreadable"
  COMMIT=$(plain "$repo" rev-parse HEAD)
  GC_HOME=$VARIANT_HOME cannot "a message never read whole" "Commit $(short "$COMMIT"), its message, gitleaks does not read it whole" \
    "$repo" "${PUSH[@]}"
fi
finish

# gitleaks reads these commits whole, and does not know which commit it is in: in a merge, after the word "commit" in the
# path or the subject that git names in its line about a conflict; and where it does not know the date.
start odd-commits
pair odd-conflict
conflicting scripts/test-commit.sh
typed nothing | put "$repo" scripts/test-commit.sh
record "Merge other"
accepted "a conflict in a file named after a commit" "$repo" "${PUSH[@]}"
must "$repo" switch -q -c again other~1
pair odd-conflict-token
conflicting scripts/test-commit.sh
token
typed "$TOKEN" | put "$repo" scripts/test-commit.sh
token
notes "$TOKEN" | put "$repo" zz.txt
record "Merge other"
refused "the same, with a token in it and one after it" \
  "$(in_file "$COMMIT" scripts/test-commit.sh 3 github-pat b/scripts/test-commit.sh)$NL$(in_file "$COMMIT" zz.txt 3)" \
  "$repo" "${PUSH[@]}"
pair odd-conflict-subject
conflicting notes.txt "fix: the commit hooks"
must "$repo" merge --abort
must "$repo" rm -q notes.txt
past "$repo"
publish main
status=0
g "$repo" merge other >"$WORK/merge.log" 2>&1 || status=$?
[ "$status" = 1 ] || could_not_run "the merge has no conflict (status $status)"
must "$repo" rm -q notes.txt
with_token zz.txt
refused "a file deleted on one side, changed on the other by a commit that says commit" "$(in_file "$COMMIT" zz.txt 3)" \
  "$repo" "${PUSH[@]}"
pair odd-dates
start_with
each=()
for date in "1297247749 +051800" "999999999999 +0000" "-5 +0000"; do
  token
  notes "$TOKEN" | put "$repo" "date-${#each[@]}.txt"
  tree=$(g "$repo" write-tree)
  parent=$(g "$repo" rev-parse HEAD)
  printf 'tree %s\nparent %s\nauthor T <t@example.org> %s\ncommitter T <t@example.org> %s\n\ndocs: x\n' \
    "$tree" "$parent" "$date" "$date" >"$WORK/commit"
  COMMIT=$(g "$repo" hash-object -t commit -w --literally --stdin <"$WORK/commit")
  must "$repo" update-ref refs/heads/main "$COMMIT"
  each+=("$(in_file "$COMMIT" "date-${#each[@]}.txt" 3)")
done
refused "odd dates" "$(printf '%s\n' "${each[@]}")" "$repo" "${PUSH[@]}"
finish

# gitleaks looks at the address of origin, to make links, and logs an error for one that it cannot read.
start odd-remote
pair odd-remote
for address in me@example.org:a/b.git https://example.org/%zz 'host:a b'; do
  must "$repo" remote set-url origin "$address"
  put "$repo" README.md "With $address."
  record
  accepted "$address" "$repo" push -q "$remote" main
  must "$repo" update-ref refs/remotes/origin/main "$COMMIT"
done
with_token notes.txt
refused "with a token" "$(in_file "$COMMIT" notes.txt 3)" "$repo" push -q "$remote" main
finish

# --- Many, and other kinds of repositories and pushes.
# The names of the commits are, in all, longer than one argument of a command may be, 131,072 bytes: gitleaks takes all
# the options of git log as one.
start many-commits
pair many-commits
pem "PRIVATE KEY" | put "$repo" key.txt
start_with
[ "$(getconf PAGE_SIZE)" = 4096 ] || could_not_run "an argument may have another length on this machine"
COUNT=3300
[ $((COUNT * 41)) -gt 131072 ] || could_not_run "$COUNT names fit in one argument"
# The commits with a token, by their number: in their file, and in their message, there after a long first line. The middle
# one has a date that gitleaks cannot read, so it does not name the commit.
# Another one, which is read with it, puts another key between the first and the last line of a known one.
IN_FILE=(1 1500 "$COUNT") IN_MESSAGE=(7 "$((COUNT - 5))") IN_PART=1400
KEY=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$KEY")" "$(sed -n 6p <<<"$KEY")")
declare -A tokens=()
for i in "${IN_FILE[@]}" "${IN_MESSAGE[@]}"; do token; tokens[$i]=$TOKEN; done
{
  for ((i = 1; i <= COUNT; i++)); do
    text="Line $i."
    message="docs: $i"
    zone=+0000
    if [ "$i" = 1500 ]; then zone=+051800; fi
    case " ${IN_FILE[*]} " in *" $i "*) text="At https://packages.example/${tokens[$i]}" ;; esac
    case " ${IN_MESSAGE[*]} " in *" $i "*) printf -v message 'docs: %01000d\n\nAt %s.' "$i" "${tokens[$i]}" ;; esac
    printf 'commit refs/heads/main\nmark :%d\ncommitter Test Author <author@example.org> %d %s\ndata %d\n%s\n' \
      "$i" "$((1700000000 + i))" "$zone" "${#message}" "$message"
    if [ "$i" = 1 ]; then echo "from refs/heads/main^0"; fi
    printf 'M 100644 inline file-%d\ndata %d\n%s\n' "$((i % 50))" "${#text}" "$text"
    if [ "$i" = "$IN_PART" ]; then printf 'M 100644 inline key.txt\ndata %d\n%s\n\n' "$((${#KEY} + 1))" "$KEY"; fi
  done
} >"$WORK/import"
g "$repo" fast-import --quiet --date-format=raw-permissive --export-marks="$WORK/marks" <"$WORK/import" || could_not_run "git fast-import failed"
marked() { sed -n "s/^:$1 //p" "$WORK/marks"; }
each=()
for i in "${IN_FILE[@]}"; do each+=("$(in_file "$(marked "$i")" "file-$((i % 50))" 1)"); done
for i in "${IN_MESSAGE[@]}"; do each+=("$(in_message "$(marked "$i")" 3)"); done
each+=("$(in_file "$(marked "$IN_PART")" key.txt 1 private-key)")
before=$(now)
refused "$COUNT commits" "$(printf '%s\n' "${each[@]}")" "$repo" "${PUSH[@]}"
echo "    the check of $COUNT commits takes $(($(now) - before)) ms"
finish

start many-references
pair many-references
start_with
with_token notes.txt
must "$repo" update-ref refs/heads/with-token "$COMMIT"
must "$repo" reset -q --hard HEAD~1
for ((i = 1; i <= 400; i++)); do echo "create refs/heads/branch-$i HEAD"; done >"$WORK/references"
g "$repo" update-ref --stdin <"$WORK/references" || could_not_run "git cannot make 400 branches"
refused "400 branches, one with a token" "$(in_file "$COMMIT" notes.txt 3)" "$repo" push -q --all origin
must "$repo" branch -q -D with-token
accepted "400 branches" "$repo" push -q --all origin
finish

# --- A tool that fails. What each stand-in of scripts/test-git-checks.nix makes the check say, of a clean commit that changes
# one file. In its place, COMMIT stands for "Commit" and the short name. ELSEWHERE: why a stand-in is not in this table.
declare -A REASONS=(
  [missing]="gitleaks cannot be started"
  [errorStatus]="gitleaks failed, with status 1"
  [otherStatus]="gitleaks failed, with status 3"
  [errorLine]="gitleaks reports an error"
  [ownLine]="gitleaks reports an error"
  [fatalLine]="gitleaks reports an error"
  [noReport]="gitleaks gives no report that can be read"
  [cutReport]="gitleaks gives no report that can be read"
  [emptyReport]="gitleaks' status and its report do not say the same"
  [silentFinding]="gitleaks' status and its report do not say the same"
  [noCount]="gitleaks does not say how much it read"
  [sawNothing]="COMMIT, gitleaks does not read all that it adds"
  [skippedFile]="COMMIT, gitleaks does not read all that it adds"
  [hiddenLines]="git does not show all the lines that the commits add"
  [emptyLog]="COMMIT, gitleaks does not read all that it adds"
  [otherNames]="git lists the commits in a form that the check does not know"
  [otherFiles]="git lists the files of the commits in a form that the check does not know"
  [noNames]="COMMIT, file notes.txt, git does not show what changes in it"
  [cutContent]="git stopped in the middle of a file of a commit"
  [cutLog]="COMMIT, gitleaks does not read all that it adds"
  [gitleaksKilled]="gitleaks was killed"
  [gitKilled]="git rev-list was killed"
  [gitUsage]="git rev-list failed, with status 129"
)
declare -A ELSEWHERE=(
  [git]="the case git-fails"
  [systemFile]="the case attributes"
  [skippedTogether]="needs two commits, below"
  [unreadable]="the case marked, and the case unread of scripts/test-git-checks-commit.sh"
  [largeFolder]="the case large of scripts/test-git-checks-push-changed.sh"
  [nameRule]="its finding has the form of those of a folder, for the test of a commit"
  [emptyPatch]="spoils git diff, which a push does not use"
  [doublePatch]="spoils git diff, which a push does not use"
  [oddMode]="spoils git diff-index, which a push does not use"
  [gitStuck]="for the words of COULD NOT RUN at commit, in scripts/test-git-checks-commit.sh"
)
for variant in noPython noNixfmt noCommitted noConvco nixfmtStatus nixfmtText nixfmtKilled committedStatus committedRefuses \
  committedReason convcoStatus convcoKilled convcoRefuses convcoReason; do
  ELSEWHERE[$variant]="for the checks that a repository asks for, in scripts/test-git-checks-asked.sh"
done
start broken
variants=$(gc_index '(.broken // {}) | keys[]') || could_not_run "the stand-ins have no names"
if [ "$variants" != "$(printf '%s\n' "${!REASONS[@]}" "${!ELSEWHERE[@]}" | LC_ALL=C sort)" ]; then
  bad "the stand-ins of scripts/test-git-checks.nix are not those of REASONS and ELSEWHERE"
fi
pair broken
put "$repo" notes.txt "Notes."
past "$repo"
publish main
# hiddenLines hides one of these lines.
{ ordinary 1 12; echo hidden; } | put "$repo" notes.txt
record
for variant in "${!REASONS[@]}"; do
  if ! home_of "$variant"; then continue; fi
  name=$(short "$COMMIT")
  GC_HOME=$VARIANT_HOME cannot "$variant" "${REASONS[$variant]/COMMIT/Commit $name}" "$repo" "${PUSH[@]}"
done
accepted "with the real tools" "$repo" "${PUSH[@]}"
pair broken-two
for name in one two; do put "$repo" "$name.txt" "Clean."; record; done
if home_of skippedTogether; then
  GC_HOME=$VARIANT_HOME cannot "skippedTogether, two messages" "gitleaks read 1 bytes of the [0-9][0-9] it was given" "$repo" "${PUSH[@]}"
fi
VARIANT_HOME=$WORK/homes/$CASE-otherFiles
if [ -d "$VARIANT_HOME" ]; then
  GC_HOME=$VARIANT_HOME cannot "otherFiles, two commits" "${REASONS[otherFiles]}" "$repo" "${PUSH[@]}"
fi
finish

# Each call of git that the check makes, one after the other, ends with a status that says it failed, after its work.
# gitleaks makes two of them itself, as git -C, and says nothing of that status: the push then goes through, and rightly,
# as the number of bytes shows that all was read. The case broken has a git that stops before the end, cutLog.
# An old setting in the user's own configuration, or in the repository's, makes git print a warning at each command.
# gitleaks takes each line that git prints there for an error, and stops reading where it is. The check goes on as without
# the setting, with a secret and without; an error of git still stops it. A warning of two lines, of which the second does
# not start with "warning:", still stops it too, and the check says what to run to see it.
start old-setting
WARNING="warning: core.fsyncObjectFiles is deprecated; use core.fsync instead"
# warned WHAT REPO ARGUMENT...: the push goes through, and nothing is printed but git's own warning, also by the remote.
warned() {
  local what=$1
  shift
  attempt "$@"
  sed -E 's/^remote: //; s/ +$//' "$OUT" >"$WORK/warned" || could_not_run "sed cannot read what is printed"
  if [ "$STATUS" -ne 0 ]; then
    said
    bad "$what: the push does not go through (status $STATUS)"
  elif [ "$RECEIVED" != yes ]; then
    bad "$what: the remote did not change"
  elif gc_grep -v -x -F -e "$WARNING" "$WORK/warned"; then
    said
    bad "$what: something else than git's warning was printed"
  fi
}
old_home=$(new_home old-setting "$GC_CONFIG")
printf '[core]\n\tfsyncObjectFiles = true\n' >>"$old_home/.gitconfig" || could_not_run "cannot write the old setting"
pair old-setting
start_with
GC_HOME=$old_home g "$repo" log -1 >/dev/null 2>"$WORK/warning" || could_not_run "git log fails with the old setting"
gc_grep -xF -e "$WARNING" "$WORK/warning" || could_not_run "git gives no warning for the old setting"
with_token notes.txt
GC_HOME=$old_home refused "in the user's configuration, a secret" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
notes nothing | put "$repo" notes.txt
must "$repo" commit -q --amend --no-verify -m "docs: notes"
GC_HOME=$old_home warned "in the user's configuration, no secret" "$repo" "${PUSH[@]}"
pair old-setting-repository
start_with
must "$repo" config core.fsyncObjectFiles true
with_token notes.txt
refused "in the repository's configuration, a secret" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
notes nothing | put "$repo" notes.txt
must "$repo" commit -q --amend --no-verify -m "docs: notes"
warned "in the repository's configuration, no secret" "$repo" "${PUSH[@]}"
# The same under a French setting of LC_ALL, LC_MESSAGES or LANGUAGE, where git warns in French: the git that gitleaks runs
# speaks English, so its warning is left out too. The check runs by hand, as git push speaks French as well. A name and a
# text with bytes that are not ASCII are read as without the setting: the token is named at its line.
for setting in LC_ALL=fr_FR.UTF-8 LC_MESSAGES=fr_FR.UTF-8 "LANG=en_US.UTF-8 LANGUAGE=fr"; do
  read -ra GC_ENV <<<"$setting"
  what="under $setting"
  pair "old-setting-${GC_ENV[-1]%%=*}"
  start_with
  GC_HOME=$old_home g "$repo" log -1 >/dev/null 2>"$WORK/warning" || could_not_run "git log fails with the old setting, $what"
  french=$(<"$WORK/warning")
  [[ $french == avertissement* && $french != *$NL* ]] || could_not_run "git gives no warning of one line in French, $what"
  token
  printf 'Notes, d\303\251j\303\240 vues.\n\nLe jeton : %s.\n' "$TOKEN" | put "$repo" $'d\303\251p\303\264t.txt'
  record
  GC_HOME=$old_home by_hand refs/heads/main
  refusal "$what, a secret" "$(in_file "$COMMIT" 'd\303\251p\303\264t.txt' 3 github-pat $'d\303\251p\303\264t.txt')"
  printf 'Notes, d\303\251j\303\240 vues.\n' | put "$repo" $'d\303\251p\303\264t.txt'
  must "$repo" commit -q --amend --no-verify -m "docs: notes"
  GC_HOME=$old_home by_hand refs/heads/main
  if [ "$STATUS" -ne 0 ]; then
    said
    bad "$what, no secret: the check refuses (status $STATUS)"
  elif gc_grep -v -x -F -e "$french" "$OUT"; then
    said
    bad "$what, no secret: something else than git's warning was printed"
  fi
done
GC_ENV=()
pair old-setting-two-lines
two_home=$(new_home two-lines "$GC_CONFIG")
printf '[diff]\n\tdirstat = nothing-known\n' >>"$two_home/.gitconfig" || could_not_run "cannot write the setting"
start_with
notes nothing | put "$repo" notes.txt
record
GC_HOME=$two_home g "$repo" log -1 >/dev/null 2>"$WORK/warning" || could_not_run "git log fails with that setting"
[ "$(head -c 8 "$WORK/warning")" = "warning:" ] && gc_grep -v -e '^warning: ' "$WORK/warning" \
  || could_not_run "git gives no warning of two lines for that setting"
GC_HOME=$two_home by_hand refs/heads/main
cannot_said "a warning of two lines" "git gives a warning, which \`git log -1\` shows, and gitleaks takes it for an error"
# The same in French: the git log -1 that the check compares with speaks English too.
for setting in LC_ALL=fr_FR.UTF-8 LC_MESSAGES=fr_FR.UTF-8 "LANG=en_US.UTF-8 LANGUAGE=fr"; do
  read -ra GC_ENV <<<"$setting"
  GC_HOME=$two_home g "$repo" log -1 >/dev/null 2>"$WORK/warning" || could_not_run "git log fails with that setting, under $setting"
  [[ $(<"$WORK/warning") == avertissement*$NL* ]] || could_not_run "git gives no warning of two lines in French, under $setting"
  GC_HOME=$two_home by_hand refs/heads/main
  cannot_said "a warning of two lines, under $setting" \
    "git gives a warning, which \`git log -1\` shows, and gitleaks takes it for an error"
done
GC_ENV=()
pair old-setting-damaged
notes nothing | put "$repo" notes.txt
record
name=$(g "$repo" rev-parse HEAD:notes.txt)
object=$repo/.git/objects/${name:0:2}/${name:2}
chmod u+w "$object" && echo damaged >"$object" || could_not_run "cannot damage the content"
GC_HOME=$old_home by_hand refs/heads/main
cannot_said "a content that is damaged" "gitleaks reports an error"
finish

start git-fails
if home_of git; then
  pair git-fails
  three
  put "$repo" README.md "A repository, changed."
  with_token typed.txt
  put "$repo" .gitleaksignore "$COMMIT:typed.txt:github-pat:3"
  record
  for ((call = 1; call <= 40; call++)); do
    : >"$WORK/calls"
    GC_ENV=(CHECKS_TEST_FAIL="$call" CHECKS_TEST_CALLS="$WORK/calls")
    GC_HOME=$VARIANT_HOME attempt "$repo" "${PUSH[@]}"
    GC_ENV=()
    if [ "$(wc -l <"$WORK/calls")" -lt "$call" ]; then break; fi
    name=$(sed -n "${call}p" "$WORK/calls")
    if [ "$name" = -C ]; then
      if [ "$STATUS" != 0 ] || [ "$RECEIVED" = no ]; then said; bad "call $call, which gitleaks makes: the push is refused"; fi
    else
      cannot_said "call $call of git" "git $name failed, with status 128"
    fi
    undo
  done
  echo "    the hook made $((call - 1)) calls of git"
  if [ "$call" -lt 8 ] || [ "$call" -gt 40 ]; then bad "the hook made $((call - 1)) calls of git, which is not believable"; fi
  if [ "$STATUS" != 0 ] || [ "$RECEIVED" = no ]; then said; bad "with no failed call, the push does not go through"; fi
  # Contents that are gone or damaged.
  for damage in gone damaged; do
    pair "git-fails-$damage"
    notes nothing | put "$repo" notes.txt
    record
    name=$(g "$repo" rev-parse HEAD:notes.txt)
    object=$repo/.git/objects/${name:0:2}/${name:2}
    chmod u+w "$object" || could_not_run "the content is not where it should be"
    if [ "$damage" = gone ]; then rm "$object"; else echo damaged >"$object"; fi
    by_hand refs/heads/main
    cannot_said "a content that is $damage" "gitleaks reports an error"
  done
fi
finish

# --- The temporary folder is gone, also when the check is stopped while it removes it.
start stopped
if [ -z "$PROGRAM" ]; then
  bad "fcaddet declares no hook"
else
  pair stopped
  many_files "$repo"
  must "$repo" add .
  record
  stopped_while_removing "many changed files" "$repo" history HEAD
fi
finish

nothing_left
gc_end "the check at push reads all that is pushed, or says that it could not"
