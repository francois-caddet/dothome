#!/usr/bin/env bash
# Test that git refuses a secret at push, with the hooks that fcaddet declares (git-checks.nix, git-checks/): where it is
# found, what is said of it, and which commits are read, for all kinds of commits, repositories and pushes; and that
# git-checks history reads commits in the same way. What a push must do is in scripts/lib/git-checks-push-test.sh, and
# scripts/test-git-checks-push-changed.sh is the test of a secret that a commit changes in part. A third one,
# scripts/test-git-checks-push-whole.sh, is the test that all is read. The three can run side by side.
# Usage: test-git-checks-push.sh (no argument).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
source "$(dirname "$0")/lib/git-checks-push-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-push-test.sh"
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-push.sh (no argument)"
CASES=(
  clean no-verify cherry-pick merge merge-three moved became-text message message-raw advice exceptions skipped-names
  pem p12 names names-by-hand known refs own-hooks submodule clones forms stdin history nothing-left
)
gc_setup
hook_setup

# --- One secret, or none.
start clean
pair clean
put "$repo" README.md "A clean repository."
record
accepted "the first push" "$repo" "${PUSH[@]}"
put "$repo" README.md "A clean repository, changed."
record
accepted "one more commit" "$repo" "${PUSH[@]}"
finish

# All that a refusal prints is compared once.
start no-verify
pair no-verify
with_token notes.txt
FIRST=$COMMIT
place=$(in_file "$FIRST" notes.txt 3)
refused "the first push" "$place" "$repo" "${PUSH[@]}"
if [ "$STATUS" != 0 ] && [ "$(<"$OUT")" != "Push refused: 1 possible secret.
Commit $(short "$FIRST"), file notes.txt, line 3, rule github-pat.
Fingerprint: $FIRST:notes.txt:github-pat:3
Take a real secret out of the commit: on the branch that holds it, with git commit --amend if it is the last commit, with \
git rebase -i --rebase-merges --root if it is an older one. If it is not a secret, put its fingerprint on a line of the \
file .gitleaksignore, at the top of the repository, and commit that file. Then push again." ]; then
  said
  bad "the text is another one"
fi
notes nothing | put "$repo" notes.txt
record
refused "a later commit took it out" "$place" "$repo" "${PUSH[@]}"
# Two more: one in a new file, one on a later line of the same file than a third. The newest commit comes first, and the
# lines of a file in the order of their numbers.
{ notes nothing; notes nothing; } | put "$repo" notes.txt
record
token
OLD=$TOKEN
token
{ notes "$OLD"; notes "$TOKEN"; } | put "$repo" notes.txt
with_token folder/more.txt
refused "four tokens" "$(in_file "$COMMIT" folder/more.txt 3)$NL$(in_file "$COMMIT" notes.txt 3)$NL$(in_file "$COMMIT" notes.txt 8)$NL$place" \
  "$repo" "${PUSH[@]}"
found=$(sed -n 's/^Commit [0-9a-f]*, file \(.*\), rule .*/\1/p' "$OUT")
wanted="folder/more.txt, line 3${NL}notes.txt, line 3${NL}notes.txt, line 8${NL}notes.txt, line 3"
if [ "$STATUS" != 0 ] && [ "$found" != "$wanted" ]; then said; bad "four tokens: not in order"; fi
finish

# Without a conflict, a cherry-pick runs no hook of the commit.
start cherry-pick
pair cherry-pick
start_with other
must "$repo" switch -q other
with_token notes.txt
PICKED=$COMMIT
must "$repo" switch -q main
put "$repo" README.md "Changed on main."
record
must "$repo" cherry-pick other
COMMIT=$(g "$repo" rev-parse HEAD)
[ "$COMMIT" != "$PICKED" ] || could_not_run "the cherry-pick makes no new commit"
refused "a token" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
finish

start merge
for path in notes.txt folder/notes.txt b/notes.txt; do
  pair "merge-conflict-${path%%[/.]*}"
  conflicting "$path"
  token
  typed "$TOKEN" | put "$repo" "$path"
  record "Merge other"
  refused "typed while resolving a conflict, $path" "$(in_file "$COMMIT" "$path" 3 github-pat "b/$path")" "$repo" "${PUSH[@]}"
done
pair merge-clean
start_with other
must "$repo" switch -q other
with_token theirs.txt
THEIRS=$COMMIT
must "$repo" switch -q main
with_token ours.txt
OURS=$COMMIT
must "$repo" merge -q --no-commit other
with_token typed.txt
known=$(in_file "$THEIRS" theirs.txt 3)$NL$(in_file "$OURS" ours.txt 3)
refused "added to a clean merge, each side with a token of its own" "$known$NL$(in_file "$COMMIT" typed.txt 3)" "$repo" "${PUSH[@]}"
must "$repo" reset -q --hard HEAD~1
must "$repo" merge -q --no-commit other
token
notes "$TOKEN" >>"$repo/theirs.txt"
must "$repo" add theirs.txt
record "Merge other"
refused "added to a file of a clean merge" "$known$NL$(in_file "$COMMIT" theirs.txt 8)" "$repo" "${PUSH[@]}"
must "$repo" reset -q --hard HEAD~1
must "$repo" merge -q --no-commit other
record "Merge other"
refused "nothing added to a clean merge" "$known" "$repo" "${PUSH[@]}"
finish

start merge-three
pair merge-three
three
with_token typed.txt
refused "in a new file" "$(in_file "$COMMIT" typed.txt 3)" "$repo" "${PUSH[@]}"
must "$repo" reset -q --hard HEAD~1
three_again
token
ln -s "$(address "$TOKEN")" "$repo/link" || could_not_run "ln failed"
must "$repo" add link
record "Merge one and two"
refused "in a link" "$(in_file "$COMMIT" link 1)" "$repo" "${PUSH[@]}"
for file in one.txt main.txt; do
  must "$repo" reset -q --hard HEAD~1
  three_again
  token
  echo "At https://packages.example/$TOKEN" >>"$repo/$file"
  must "$repo" add "$file"
  record "Merge one and two"
  refused "at the end of $file, which one of the three has" "$(in_file "$COMMIT" "$file" 6)" "$repo" "${PUSH[@]}"
done
must "$repo" reset -q --hard HEAD~1
three_again
record "Merge one and two"
accepted "without a token" "$repo" "${PUSH[@]}"
# git stash -u makes such a merge: of the last commit, of the index, and of the files that git does not know.
pair stash
notes nothing | put "$repo" notes.txt
past "$repo"
publish main
token
echo "At https://packages.example/$TOKEN" >>"$repo/notes.txt"
token
notes "$TOKEN" | write "$repo" unknown.txt
must "$repo" stash push -q -u
must "$repo" branch saved refs/stash
COMMIT=$(g "$repo" rev-parse saved)
UNKNOWN=$(g "$repo" rev-parse saved^3) || could_not_run "the stash has no third parent"
refused "a saved stash" "$(in_file "$COMMIT" notes.txt 6)$NL$(in_file "$UNKNOWN" unknown.txt 3)" "$repo" push -q origin saved
# The merge shows a token of one branch against the two others: it is not the merge's. The second value is found twice on
# its line, as it stands and as base64, which must not count as once more.
for kind in token base64; do
  pair "merge-three-known-$kind"
  start_with one two
  must "$repo" switch -q one
  if [ "$kind" = token ]; then
    with_token one.txt
    print=$COMMIT:one.txt:github-pat:3
  else
    value=$(fake_text 24)
    encoded=$(printf '%s' "$value" | base64 -w 0) || could_not_run "base64 failed"
    VALUES+=("$value" "$encoded")
    put "$repo" one.txt "database: postgres://app:$encoded@db.example/app"
    record
    print=$COMMIT:one.txt:password-in-url:1
  fi
  for branch in two main; do
    must "$repo" switch -q "$branch"
    put "$repo" "$branch.txt" "Of $branch."
    past "$repo"
  done
  put "$repo" .gitleaksignore "$print"
  past "$repo"
  three_again
  record "Merge one and two"
  accepted "a $kind of one branch, with its exception" "$repo" "${PUSH[@]}"
done
pair merge-four-known
start_with one two three
for branch in one two three main; do
  must "$repo" switch -q "$branch"
  token
  notes "$TOKEN" | put "$repo" "$branch.txt"
  past "$repo"
done
publish main one two three
three_again one two three
record "Merge one, two and three"
accepted "a merge of four, each with a token that the remote has" "$repo" "${PUSH[@]}"
finish

start moved
pair moved
ordinary 1 40 | put "$repo" before.txt
ln -s before.txt "$repo/link.txt" || could_not_run "ln failed"
must "$repo" add link.txt
past "$repo"
publish main
must "$repo" mv before.txt after.txt
rm "$repo/link.txt"
for file in after.txt link.txt; do
  token
  { ordinary 1 40; address "$TOKEN"; } | put "$repo" "$file"
done
record
g "$repo" show --format= --name-status HEAD >"$WORK/kinds" || could_not_run "git cannot show the commit"
[ "$(cut -c 1 "$WORK/kinds" | paste -sd ' ')" = "R T" ] || could_not_run "git does not see a moved file and a link that became a file"
refused "a file moved and changed, and one that was a link" \
  "$(in_file "$COMMIT" after.txt 41)$NL$(in_file "$COMMIT" link.txt 41)" "$repo" "${PUSH[@]}"
finish

# Git shows no line of a text when the content before it was binary, or when it takes the text for a binary file that moved.
# The check then reads the whole text.
start became-text
pair became-text
notes nothing | utf_16 | put "$repo" settings.ini
# The old name of the moved file looks like that of a commit.
OLD=0123456789012345678901234567890123456789
{ random 10; ordinary 1 100; } | put "$repo" "$OLD"
{ random 10; ordinary 201 300; } | put "$repo" deleted.bin
random 900 | put "$repo" picture.bin
random 900 | put "$repo" module
past "$repo"
publish main
must "$repo" update-index --cacheinfo "160000,$(g "$repo" rev-parse HEAD),module"
must "$repo" mv "$OLD" moved.txt
token
{ ordinary 1 100; address "$TOKEN"; } | put "$repo" moved.txt
must "$repo" rm -q deleted.bin
token
{ address "$TOKEN"; ordinary 201 300; } | put "$repo" $'a new\nfile.txt'
token
{ random 900; notes "$TOKEN"; } | put "$repo" picture.bin
token
ALLOWED=$TOKEN
token
{ notes "$TOKEN"; address "$ALLOWED # gitleaks:allow"; } | put "$repo" settings.ini
record
unshown 5
excepted "a file that was in UTF-16" "$(in_file "$COMMIT" settings.ini 3)" "$COMMIT:settings.ini:github-pat:3" \
  "$(in_file "$COMMIT" moved.txt 101)$NL$(in_file "$COMMIT" 'a new\nfile.txt' 1)"
pair became-text-merge
conflicting settings.ini "docs: on other" utf_16
token
typed "$TOKEN" | put "$repo" settings.ini
record "Merge other"
unshown 1 --remerge-diff
refused "in a merge" "$(in_file "$COMMIT" settings.ini 3)" "$repo" "${PUSH[@]}"
# The other branch has it as a text already, with a token that the remote has. The merge takes that text, and git shows no line
# of it: it is named again.
pair became-text-known
notes nothing | utf_16 | put "$repo" settings.ini
start_with other
must "$repo" switch -q other
token
notes "$TOKEN" | put "$repo" settings.ini
past "$repo"
must "$repo" switch -q main
notes changed | utf_16 | put "$repo" settings.ini
past "$repo"
publish main other
status=0
g "$repo" merge other >"$WORK/merge.log" 2>&1 || status=$?
[ "$status" = 1 ] || could_not_run "the merge has no conflict (status $status)"
must "$repo" checkout -q --theirs settings.ini
must "$repo" add settings.ini
record "Merge other"
unshown 1 --remerge-diff
refused "a known token, in a merge that git does not show" "$(in_file "$COMMIT" settings.ini 3)" "$repo" "${PUSH[@]}"
# In a merge of three, git shows the file against main, which has none, and no line of it against the two others, which have
# it in UTF-16. The token is there as it stands, and then only as base64.
for kind in token base64; do
  pair "became-text-three-$kind"
  start_with one two
  for branch in one two main; do
    must "$repo" switch -q "$branch"
    if [ "$branch" != main ]; then notes nothing | utf_16 | put "$repo" settings.ini; fi
    put "$repo" "$branch.txt" "Of $branch."
    past "$repo"
  done
  publish main one two
  three_again
  token
  text=$(notes "$TOKEN")
  if [ "$kind" = base64 ]; then
    # gitleaks does not decode a value after a slash, as in an address.
    value=$(address "$TOKEN" | base64 -w 0) || could_not_run "base64 failed"
    VALUES+=("$value")
    text="Notes.$NL${NL}value: $value"
  fi
  put "$repo" settings.ini "$text"
  record "Merge one and two"
  unshown 2 --diff-merges=separate
  refused "in a merge of three, $kind" "$(in_file "$COMMIT" settings.ini 3)" "$repo" "${PUSH[@]}"
done
# The branch two has it as a text already, with a token that the remote has: that one is not the merge's.
pair became-text-three-known
notes nothing | utf_16 | put "$repo" settings.ini
start_with one two
for branch in one two main; do
  must "$repo" switch -q "$branch"
  if [ "$branch" = two ]; then token; notes "$TOKEN" | put "$repo" settings.ini; fi
  put "$repo" "$branch.txt" "Of $branch."
  past "$repo"
done
publish main one two
three_again
token
address "$TOKEN" >>"$repo/settings.ini"
must "$repo" add settings.ini
record "Merge one and two"
unshown 2 --diff-merges=separate
refused "beside a token that one of three has" "$(in_file "$COMMIT" settings.ini 6)" "$repo" "${PUSH[@]}"
must "$repo" reset -q --hard HEAD~1
three_again
echo "One more line." >>"$repo/settings.ini"
must "$repo" add settings.ini
record "Merge one and two"
accepted "a token that one of three has, and a new line" "$repo" push -q origin main:refs/heads/changed
must "$repo" reset -q --hard HEAD~1
three_again
record "Merge one and two"
unshown 2 --diff-merges=separate
accepted "a text that one of three has" "$repo" "${PUSH[@]}"
# With .git/info/attributes, git shows the lines of binary files too, and so which ones are new here.
pair became-text-attributes
token
{ printf '\0\n'; notes "$TOKEN"; } | put "$repo" settings.ini
past "$repo"
publish main
{ echo "First."; notes "$TOKEN"; } | put "$repo" settings.ini
record
unshown 1
refused "a line that the binary file had" "$(in_file "$COMMIT" settings.ini 4)" "$repo" "${PUSH[@]}"
echo "*.none -diff" >"$repo/.git/info/attributes"
accepted "the same, with .git/info/attributes" "$repo" "${PUSH[@]}"
finish

start message
pair message
start_with
token
put "$repo" notes.txt "Notes."
record "docs: a subject$NL${NL}The packages are at https://packages.example/$TOKEN for now."
FIRST=$COMMIT
refused "one" "$(in_message "$FIRST" 3)" "$repo" "${PUSH[@]}"
for print in "$FIRST:message:github-pat:3" "$FIRST::github-pat:3" "$FIRST:scan/0/message:github-pat:3"; do echo "$print"; done \
  | put "$repo" .gitleaksignore
record
refused "with an exception, which it cannot have" "$(in_message "$FIRST" 3)" "$repo" "${PUSH[@]}"
with_token message
refused "beside a file named message" "$(in_message "$FIRST" 3)$NL$(in_file "$COMMIT" message 3)" "$repo" "${PUSH[@]}"
must "$repo" reset -q --hard "$FIRST"
must "$repo" commit -q --amend --no-verify -m "docs: a subject$NL${NL}At $TOKEN # gitleaks:allow"
COMMIT=$(g "$repo" rev-parse HEAD)
refused "with the comment that a file may have" "$(in_message "$COMMIT" 3)" "$repo" "${PUSH[@]}"
must "$repo" commit -q --amend --no-verify -m "docs: a subject"
accepted "reworded" "$repo" "${PUSH[@]}"
pair message-merge
start_with other
must "$repo" switch -q other
put "$repo" theirs.txt "Theirs."
past "$repo"
must "$repo" switch -q main
token
must "$repo" merge -q --no-ff --no-verify -m "Merge other$NL${NL}With $TOKEN." other
COMMIT=$(g "$repo" rev-parse HEAD)
refused "of a merge" "$(in_message "$COMMIT" 3)" "$repo" "${PUSH[@]}"
pair message-merge-three
three
token
record "Merge one and two$NL$NL${NL}With $TOKEN."
refused "of a merge of three" "$(in_message "$COMMIT" 3)" "$repo" "${PUSH[@]}"
finish

# raw HEADER FORMAT [VALUE]: a commit on the last one of repo, with its content, that header, and the message that printf
# makes, byte for byte. The branch main goes to it. Sets COMMIT.
raw() {
  local parent tree
  parent=$(g "$repo" rev-parse HEAD)
  tree=$(g "$repo" rev-parse 'HEAD^{tree}')
  {
    printf 'tree %s\nparent %s\n' "$tree" "$parent"
    printf '%s Test Author <author@example.org> 1700000000 +0100\n' author committer
    # shellcheck disable=SC2059 # the message is a printf format
    { printf '%s' "$1"; printf "$2" "${@:3}"; }
  } >"$WORK/commit"
  COMMIT=$(g "$repo" hash-object -t commit -w --literally --stdin <"$WORK/commit") || could_not_run "cannot write a commit by hand"
  must "$repo" update-ref refs/heads/main "$COMMIT"
}
# What a message holds that git log leaves out or shows otherwise. The lines are those of the message, not of the commit.
start message-raw
pair message-raw
start_with
token
raw "" '\ndocs: a subject\n\nBefore\0 and after.\nAt %s.\n' "$TOKEN"
refused "after a NUL byte" "$(in_message "$COMMIT" 4)" "$repo" "${PUSH[@]}"
must "$repo" update-ref refs/heads/main origin/main
signature="gpgsig -----BEGIN SSH SIGNATURE-----$NL c2lnbmF0dXJl$NL $NL -----END SSH SIGNATURE-----$NL"
raw "$signature" '\ndocs: a subject\n\nAt %s.\n' "$TOKEN"
refused "after a signature" "$(in_message "$COMMIT" 3)" "$repo" "${PUSH[@]}"
must "$repo" update-ref refs/heads/main origin/main
raw "encoding ISO-8859-1$NL" '\n\n\nMZ\nAt %s' "$TOKEN"
refused "after empty lines, and no line break at the end" "$(in_message "$COMMIT" 4)" "$repo" "${PUSH[@]}"
must "$repo" update-ref refs/heads/main origin/main
raw "" ""
accepted "a commit with nothing after its header" "$repo" "${PUSH[@]}"
raw "" '\n'
accepted "an empty message" "$repo" "${PUSH[@]}"
finish

# What the refusal says is done here to the letter. An editor takes the tokens out of each text it is given, and has git
# stop at the refused commits of a rebase, and at no other.
start advice
sed_path=$(command -v sed) || could_not_run "sed is not on PATH"
printf '#!%s\nexec %q -i -f %q "$@"\n' "$(gc_index .bash)/bash" "$sed_path" "$WORK/edits" >"$WORK/editor"
chmod +x "$WORK/editor"
# rebase_step ARGUMENT...: this git command, which may stop in the middle of a rebase.
rebase_step() { g "$repo" "$@" </dev/null >"$WORK/rebase.log" 2>&1 || [ -d "$repo/.git/rebase-merge" ]; }
# follow WHAT KIND COMMAND [BRANCH]: for a commit of that KIND, "the last commit" or "an older one", the last refusal names
# this COMMAND. Once the command that it names has done its work, on BRANCH, or else on main, the push of that branch goes
# through.
follow() {
  local command words steps=0
  command=$(sed -n "s/.* with \(git [^,]*\) if it is $2.*/\1/p" "$OUT") || could_not_run "sed cannot read what git printed"
  if [ "$command" != "$3" ]; then bad "$1: for $2 it names \"$command\", not \"$3\""; fi
  read -ra words <<<"${command:-$3}"
  { echo 's/ghp_[0-9A-Za-z]*/nothing/'; sed -n 's|^Commit \([0-9a-f]*\), .*|s/^pick \1/edit \1/|p' "$OUT"; } >"$WORK/edits"
  GC_ENV=(EDITOR="$WORK/editor")
  if [ "$2" = "the last commit" ]; then
    "$WORK/editor" "$repo"/*.txt
    must "$repo" add -A
    must "$repo" "${words[@]:1}"
  else
    if ! rebase_step "${words[@]:1}"; then bad "$1: git cannot do \"$command\""; fi
    while [ -d "$repo/.git/rebase-merge" ]; do
      [ $((steps += 1)) -le 9 ] || could_not_run "the rebase does not end"
      "$WORK/editor" "$repo"/*.txt
      must "$repo" add -A
      # Git makes this file at a commit to edit, not at a conflict.
      if [ -e "$repo/.git/rebase-merge/amend" ]; then must "$repo" commit -q --amend; fi
      rebase_step rebase --continue || could_not_run "the rebase cannot go on"
    done
  fi
  GC_ENV=()
  accepted "$1, after $command" "$repo" push -q origin "${4:-main}"
}
pair advice
with_token one.txt
FIRST=$COMMIT
put "$repo" two.txt "Two."
record
refused "a first push" "$(in_file "$FIRST" one.txt 3)" "$repo" "${PUSH[@]}"
follow "a first push" "an older one" "git rebase -i --rebase-merges --root"
with_token last.txt
refused "the last commit" "$(in_file "$COMMIT" last.txt 3)" "$repo" "${PUSH[@]}"
follow "the last commit" "the last commit" "git commit --amend"
put "$repo" clean.txt "Clean."
record
with_token three.txt
OLDEST=$COMMIT
token
put "$repo" four.txt "Four."
record "docs: four$NL${NL}With $TOKEN."
NEWEST=$COMMIT
put "$repo" five.txt "Five."
record
refused "two older commits" "$(in_file "$OLDEST" three.txt 3)$NL$(in_message "$NEWEST" 3)" "$repo" "${PUSH[@]}"
follow "two older commits" "an older one" "git rebase -i --rebase-merges $(short "$OLDEST")^"
# The oldest is the one that the others come from, whatever their dates say.
dated() { GC_ENV=(GIT_COMMITTER_DATE="2026-06-$1T12:00:00Z"); "${@:2}"; GC_ENV=(); }
dated 10 with_token parent.txt
OLDEST=$COMMIT
must "$repo" switch -q -c side
dated 01 with_token child.txt
NEWEST=$COMMIT
must "$repo" switch -q main
put "$repo" beside.txt "Beside."
dated 20 record
dated 21 must "$repo" merge -q --no-edit side
refused "a commit with a later date than one that comes from it" \
  "$(in_file "$OLDEST" parent.txt 3)$NL$(in_file "$NEWEST" child.txt 3)" "$repo" "${PUSH[@]}"
follow "dates that go back" "an older one" "git rebase -i --rebase-merges $(short "$OLDEST")^"
# A pull has merged what somebody else published. Those commits stay as they are, or the remote would reject the push.
pair advice-pull
start_with theirs
with_token mine.txt
OLDEST=$COMMIT
must "$repo" switch -q theirs
for name in one two; do put "$repo" "$name.txt" "Of somebody else."; past "$repo"; done
publish theirs:main
must "$repo" switch -q main
must "$repo" pull -q --no-rebase --no-edit origin main
refused "below the merge of a pull" "$(in_file "$OLDEST" mine.txt 3)" "$repo" "${PUSH[@]}"
follow "below the merge of a pull" "an older one" "git rebase -i --rebase-merges $(short "$OLDEST")^"
if [ "$(g "$repo" rev-list --merges --count main)" != 1 ]; then bad "the rebase takes out the merge of the pull"; fi
# The branch that is pushed is not always the current one.
pair advice-branch
start_with
must "$repo" switch -q -c feature
with_token six.txt
OLDEST=$COMMIT
put "$repo" seven.txt "Seven."
record
must "$repo" switch -q main
refused "on another branch" "$(in_file "$OLDEST" six.txt 3)" "$repo" push -q origin feature
must "$repo" switch -q feature
follow "on another branch" "an older one" "git rebase -i --rebase-merges $(short "$OLDEST")^" feature
# With --rebase-merges, git offers no line for the merge itself, and would change nothing. Without it, the conflict comes
# back, to be resolved without the secret.
pair advice-merge
conflicting notes.txt
token
typed "$TOKEN" | put "$repo" notes.txt
record "Merge other"
OLDEST=$COMMIT
put "$repo" after.txt "After."
record
refused "a merge" "$(in_file "$OLDEST" notes.txt 3 github-pat b/notes.txt)" "$repo" "${PUSH[@]}"
follow "a merge" "an older one" "git rebase -i $(short "$OLDEST")^"
finish

start exceptions
for format in sha1 sha256; do
  pair "exceptions-$format" --object-format="$format"
  with_token $'d\303\251p\303\264t/notes.txt'
  path=$'d\303\251p\303\264t/notes.txt:github-pat:3'
  place=$(in_file "$COMMIT" 'd\303\251p\303\264t/notes.txt' 3 github-pat $'d\303\251p\303\264t/notes.txt')
  printf '%s\n' "$path" "./$path" "${COMMIT:0:7}:$path" "${COMMIT:0:39}:$path" ":$path" "$COMMIT:$path:4" "x$COMMIT:$path" \
    "$COMMIT" "$COMMIT:${path%3}" \
    | put "$repo" .gitleaksignore
  FIRST=$COMMIT
  record
  refused "$format, entries without the whole name of the commit" "$place" "$repo" "${PUSH[@]}"
  must "$repo" reset -q --hard "$FIRST"
  excepted "$format" "$place" "$FIRST:$path"
done
pair exceptions-comment
token
put "$repo" notes.txt "At https://packages.example/$TOKEN # gitleaks:allow"
record
accepted "the comment on its line" "$repo" "${PUSH[@]}"
pair exceptions-one-file
token
FIRST=$TOKEN
token
{ notes "$FIRST"; notes "$TOKEN"; } | put "$repo" "notes #1.txt"
record
excepted "one of two in a file" "$(in_file "$COMMIT" "notes #1.txt" 3)" "$COMMIT:notes #1.txt:github-pat:3" \
  "$(in_file "$COMMIT" "notes #1.txt" 8)"
pair exceptions-one-of-two
with_token one.txt
place=$(in_file "$COMMIT" one.txt 3)
FIRST=$COMMIT
with_token two.txt
excepted "one of two" "$place" "# The first.$NL${NL}  $FIRST:one.txt:github-pat:3 "$'\r' "$(in_file "$COMMIT" two.txt 3)"
# The fingerprint of the first commit does not count for the same text in another.
must "$repo" revert --no-commit "$FIRST"
past "$repo"
notes "$TOKEN" | put "$repo" one.txt
SECOND=$COMMIT
record
refused "the same file, put back" "$(in_file "$SECOND" two.txt 3)$NL$(in_file "$COMMIT" one.txt 3)" "$repo" "${PUSH[@]}"
pair exceptions-conflict
conflicting notes.txt
token
typed "$TOKEN" | put "$repo" notes.txt
record "Merge other"
excepted "a conflict" "$(in_file "$COMMIT" notes.txt 3 github-pat b/notes.txt)" "$COMMIT:b/notes.txt:github-pat:3"
pair exceptions-three
three
with_token typed.txt
excepted "a merge of three" "$(in_file "$COMMIT" typed.txt 3)" "$COMMIT:typed.txt:github-pat:3"
finish

# --- What is read, and by which rules.
start skipped-names
pair skipped-names
names=(app.broker.yaml assets/logo.svg go.sum.txt node_modules/example/index.js package-lock.json yarn.lock)
for mark in 7z br bz2 gz lz lz4 mz rar s2 sz tar xz zip zst zz; do names+=("notes.$mark" "NOTES.${mark^^}.txt" "d.$mark/notes.txt"); done
each=()
for name in "${names[@]}"; do token; notes "$TOKEN" | put "$repo" "$name"; done
for mark in MZ %PDF- %!PS '{\rtf' '!<arch>' BZh PK; do
  token
  name=start-${#names[@]}.txt
  names+=("$name")
  { printf '%s' "$mark"; notes "$TOKEN"; } | put "$repo" "$name"
done
value=$(fake_text 20)
VALUES+=("$value")
put "$repo" lock/package-lock.json <<END
{
  "packages": {
    "node_modules/example": {
      "resolved": "https://app:$value@packages.example/example-1.0.0.tgz"
    }
  }
}
END
sum() { head -c "$1" /dev/urandom | base64 -w 0; }
for path in go.sum module/go.sum; do
  printf 'github.com/example/%s v1.0.0 h1:%s\n' keyed "$(sum 32)" tokens "$(sum 32)" | put "$repo" "$path"
done
record
for name in "${names[@]}"; do each+=("$(in_file "$COMMIT" "$name" 3)"); done
each+=("$(in_file "$COMMIT" lock/package-lock.json 4 password-in-url)")
refused "files that gitleaks does not read by itself, and go.sum" "$(printf '%s\n' "${each[@]}")" "$repo" "${PUSH[@]}"
pair go-sum
printf 'github.com/example/%s v1.0.0 h1:%s\n' keyed "$(sum 32)" tokens "$(sum 32)" | put "$repo" go.sum
record
accepted "the checksums of go.sum" "$repo" "${PUSH[@]}"
finish

start pem
pair pem
pem CERTIFICATE | put "$repo" server.pem
record
accepted "a certificate" "$repo" "${PUSH[@]}"
key=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$key")" "$(sed -n 6p <<<"$key")")
{ pem CERTIFICATE; echo "$key"; } | put "$repo" server.pem
record
refused "a private key after it" "$(in_file "$COMMIT" server.pem 8 private-key)" "$repo" "${PUSH[@]}"
finish

start p12
pair p12
start_with
random 900 | put "$repo" certs/client.p12
random 900 | put "$repo" $'certs/cl\303\251.PFX'
put "$repo" text.p12 "Not a certificate."
record
FIRST=$COMMIT
places=$(container "$FIRST" certs/client.p12)$NL$(container "$FIRST" 'certs/cl\303\251.PFX' $'certs/cl\303\251.PFX')
places+=$NL$(container "$FIRST" text.p12)
refused "two binary files and a text" "$places" "$repo" "${PUSH[@]}"
sed 's/.* Fingerprint: //' <<<"$places" | put "$repo" .gitleaksignore
past "$repo"
accepted "with their exceptions" "$repo" "${PUSH[@]}"
must "$repo" rm -q certs/client.p12
past "$repo"
accepted "one deleted" "$repo" "${PUSH[@]}"
random 900 | put "$repo" certificate.bin
past "$repo"
must "$repo" mv certificate.bin moved.p12
random 900 | put "$repo" text.p12
record
refused "one moved, and one changed" "$(container "$COMMIT" moved.p12)$NL$(container "$COMMIT" text.p12)" "$repo" "${PUSH[@]}"
pair p12-merge
start_with other
must "$repo" switch -q other
random 900 | put "$repo" theirs.p12
record
THEIRS=$COMMIT
must "$repo" switch -q main
put "$repo" ours.txt "Ours."
past "$repo"
must "$repo" merge -q --no-commit other
random 900 | put "$repo" typed.p12
record "Merge other"
refused "added to a merge" "$(container "$THEIRS" theirs.p12)$NL$(container "$COMMIT" typed.p12)" "$repo" "${PUSH[@]}"
pair p12-conflict
random 900 | put "$repo" client.p12
conflicting notes.txt
typed nothing | put "$repo" notes.txt
random 900 | put "$repo" client.p12
record "Merge other"
refused "changed in a merge with a conflict elsewhere" "$(container "$COMMIT" client.p12)" "$repo" "${PUSH[@]}"
pair p12-conflict-text
conflicting client.p12
typed nothing | put "$repo" client.p12
record "Merge other"
refused "a text with a conflict" "$(container "$COMMIT" client.p12)" "$repo" "${PUSH[@]}"
pair p12-three
three
random 900 | put "$repo" typed.p12
record "Merge one and two"
refused "added to a merge of three" "$(container "$COMMIT" typed.p12)" "$repo" "${PUSH[@]}"
pair p12-three-known
start_with one two
must "$repo" switch -q one
random 900 | put "$repo" one.p12
record
for branch in two main; do
  must "$repo" switch -q "$branch"
  put "$repo" "$branch.txt" "Of $branch."
  past "$repo"
done
three_again
record "Merge one and two"
refused "one that a branch of a merge of three has" "$(container "$(g "$repo" rev-parse one)" one.p12)" "$repo" "${PUSH[@]}"
finish

# For each name, how the sentence says it and, when it is another, the fingerprint. The second holds the letters of the
# name, and the exception is the one that is printed.
start names
declare -A shown=(
  ['a space.txt']='a space.txt'
  ['a b/a b.txt']='a b/a b.txt'
  [' first.txt']=' first.txt'
  ['a"quote.txt']='a"quote.txt'
  ['back\slash.txt']='back\\slash.txt'
  ['folder\/notes.txt']='folder\\/notes.txt'
  ['-option.txt']='-option.txt'
  ['b/notes.txt']='b/notes.txt'
  [$'d\303\251p\303\264t/\303\251t\303\251.txt']='d\303\251p\303\264t/\303\251t\303\251.txt'
  [$'line\nbreak.txt']='line\nbreak.txt'
  [$'tab\tand \e[31mred.txt']='tab\tand \033[31mred.txt'
  [$'not-utf-8-\377.txt']='not-utf-8-\377.txt'
  [$'mark-\342\200\256.txt']='mark-\342\200\256.txt'
)
declare -A printed=(
  [$'line\nbreak.txt']='line\nbreak.txt'
  [$'tab\tand \e[31mred.txt']='tab\tand \x1b[31mred.txt'
  [$'not-utf-8-\377.txt']=$'not-utf-8-\357\277\275.txt'
  [$'mark-\342\200\256.txt']='mark-\u202e.txt'
)
pair names
each=()
for name in "${!shown[@]}"; do
  with_token "$name"
  each+=("$(in_file "$COMMIT" "${shown[$name]}" 3 github-pat "${printed[$name]:-$name}")")
done
random 900 | put "$repo" $'line\nbreak \377.p12'
record
each+=("$(container "$COMMIT" 'line\nbreak \377.p12' $'line\\nbreak \357\277\275.p12')")
all=$(printf '%s\n' "${each[@]}")
refused "a token in each" "$all" "$repo" "${PUSH[@]}"
found=$(sed -n 's/^Fingerprint: \([0-9a-f]*\):.*/\1/p' "$OUT")
if [ "$STATUS" != 0 ] && [ "$found" != "$(g "$repo" rev-list main)" ]; then bad "the commits are not in git's order"; fi
sed 's/.* Fingerprint: //' <<<"$all" | put "$repo" .gitleaksignore
past "$repo"
accepted "with the exceptions as they are printed" "$repo" "${PUSH[@]}"
finish

# Paths that git refuses to add. A commit made by hand may hold them, and git fetches it and pushes it. The check writes each
# text to a folder of its own, to have gitleaks read it: none of these paths may lead out of that folder.
start names-by-hand
pair names-by-hand
start_with
# commit_with PARENT PATH: sets COMMIT to a commit whose only file has this PATH, as it stands, and the content of $WORK/text.
commit_with() {
  local blob tree
  blob=$(g "$repo" hash-object -w "$WORK/text") || could_not_run "git cannot store a text"
  # shellcheck disable=SC2059 # the name of the content, as bytes
  { printf '100644 %s\0' "$2"; printf "$(sed 's/../\\x&/g' <<<"$blob")"; } >"$WORK/tree"
  tree=$(g "$repo" hash-object -t tree -w --literally "$WORK/tree") || could_not_run "git cannot store a folder"
  COMMIT=$(g "$repo" commit-tree -p "$1" -m "docs: by hand" "$tree") || could_not_run "git cannot make a commit by hand"
}
mkdir "$WORK/outside" || could_not_run "cannot make a folder"
# The temporary folder is below $WORK/hooks-tmp, and a text is two folders below it. The way to the known file goes through a
# folder that is not there: when all of them are, the check only fails to make them.
paths=()
for outside in "$WORK/outside" ../../../../outside; do paths+=("$outside/new/.././planted-known" "$outside/new/planted-new"); done
paths+=(./notes.txt folder/. folder/.. folder/)
for path in "${paths[@]}"; do
  for before in nothing binary; do
    echo "The user's own text." >"$WORK/outside/planted-known"
    parent=main
    if [ "$before" = binary ]; then
      random 900 >"$WORK/text"
      commit_with main "$path"
      parent=$COMMIT
    fi
    token
    notes "$TOKEN" >"$WORK/text"
    commit_with "$parent" "$path"
    what="$path, $before before"
    place=$(in_file "$COMMIT" "$path" 3 github-pat "${path#/}")
    read_history "$what" "${place##* }" "$parent..$COMMIT"
    refused "$what" "$place" "$repo" push -q origin "$COMMIT:refs/heads/by-hand"
    if [ "$(<"$WORK/outside/planted-known")" != "The user's own text." ]; then bad "$what: the check writes over a file"; fi
    if [ "$(find "$WORK" -name 'planted-*' -o -path "$WORK/outside/*")" != "$WORK/outside/planted-known" ]; then
      bad "$what: the check writes outside its folder"
      rm -rf "$WORK/outside/new"
    fi
  done
done
for path in //notes.txt folder//notes.txt; do
  commit_with main "$path"
  cannot "$path" "Commit $(short "$COMMIT"), gitleaks does not read all that it adds" \
    "$repo" push -q origin "$COMMIT:refs/heads/by-hand"
done
finish

# --- Which commits are read.
start known
pair known
with_token notes.txt
publish main
put "$repo" README.md "Clean."
past "$repo"
accepted "a token that the remote has" "$repo" "${PUSH[@]}"
must "$WORK" init -q --bare -b main "$WORK/remotes/known-second.git"
remote=$WORK/remotes/known-second.git
must "$repo" remote add second "$remote"
accepted "a token that another remote has" "$repo" push -q second main
must "$repo" switch -q -c other
with_token other.txt
refused "a new one" "$(in_file "$COMMIT" other.txt 3)" "$repo" push -q second other
must "$repo" push -q --no-verify second other
remote=$WORK/remotes/known.git
accepted "a token that only the second remote has, to the first" "$repo" push -q origin other
finish

start refs
pair refs
start_with
each=()
for branch in one two; do
  must "$repo" switch -q -c "$branch" main
  with_token "$branch.txt"
  each+=("$(in_file "$COMMIT" "$branch.txt" 3)")
done
must "$repo" switch -q main
refused "all branches" "${each[0]}$NL${each[1]}" "$repo" push -q --all origin
refused "one branch of two, by name" "${each[1]}" "$repo" push -q origin main two
must "$repo" tag light one
must "$repo" tag -a -m "docs: a tag" heavy two
must "$repo" tag -a -m "docs: a tag of a tag" heavier heavy
for tag in light heavy heavier; do
  place=${each[1]}
  if [ "$tag" = light ]; then place=${each[0]}; fi
  refused "the tag $tag" "$place" "$repo" push -q origin "$tag"
done
refused "a commit by its name" "${each[0]}" "$repo" push -q origin "$(g "$repo" rev-parse one):refs/heads/one"
# A tag may name a file: it has no commit to read.
must "$repo" tag file main:README.md
accepted "a tag of a file" "$repo" push -q origin file
accepted "a new branch on a commit that the remote has" "$repo" push -q origin main:refs/heads/third
nothing_new "nothing new" "$repo" "${PUSH[@]}"
accepted "a deletion" "$repo" push -q origin :third
must "$repo" push -q --no-verify origin main:refs/heads/third
refused "a deletion beside a token" "${each[0]}" "$repo" push -q origin :third one
must "$repo" worktree add -q "$WORK/repos/refs-linked" -b linked main
token
notes "$TOKEN" | put "$WORK/repos/refs-linked" linked.txt
past "$WORK/repos/refs-linked"
refused "from a linked worktree" "$(in_file "$(g "$repo" rev-parse linked)" linked.txt 3)" \
  "$WORK/repos/refs-linked" push -q origin linked
for kind in heads tags; do
  name=refs/$kind/$(g "$repo" rev-parse one)
  must "$repo" update-ref "$name" main
  refused "beside $name, which is another commit" "${each[0]}" "$repo" push -q origin one
  must "$repo" update-ref -d "$name"
done
must "$WORK" clone -q --bare "$repo" "$WORK/repos/refs-bare.git"
refused "from a bare repository" "${each[0]}" "$WORK/repos/refs-bare.git" push -q "$remote" one
finish

# The repository's own hook receives the list that git gives, also when the push is refused.
start own-hooks
for where in .git/hooks own-hooks; do
  pair "with-${where##*/}"
  mkdir -p "$repo/$where"
  printf '#!%s\nwhile read -r line; do echo "$line"; done >%q\n' "$(gc_index .bash)/bash" "$WORK/received" >"$repo/$where/pre-push"
  chmod +x "$repo/$where/pre-push"
  if [ "$where" = own-hooks ]; then must "$repo" config core.hooksPath own-hooks; fi
  with_token notes.txt
  for wanted in refused accepted; do
    rm -f "$WORK/received"
    if [ "$wanted" = refused ]; then
      refused "$where" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
    else
      notes nothing | put "$repo" notes.txt
      must "$repo" commit -q --amend --no-verify -m "docs: clean"
      COMMIT=$(g "$repo" rev-parse HEAD)
      accepted "$where" "$repo" "${PUSH[@]}"
    fi
    line="refs/heads/main $COMMIT refs/heads/main ${COMMIT//?/0}"
    if [ ! -e "$WORK/received" ]; then
      bad "$where, $wanted: the repository's own hook did not run"
    elif [ "$(<"$WORK/received")" != "$line" ]; then
      bad "$where, $wanted: the repository's own hook did not receive the list of commits"
    fi
  done
done
finish

# The content of a submodule is in its own repository, which has its own push.
start submodule
inner=$(new_repo submodule-inner)
token
notes "$TOKEN" | put "$inner" inner.txt
past "$inner"
for setting in short log diff; do
  pair "submodule-$setting"
  must "$repo" config diff.submodule "$setting"
  must "$repo" -c protocol.file.allow=always submodule add -q "$inner" lib
  past "$repo"
  accepted "diff.submodule=$setting" "$repo" "${PUSH[@]}"
  must "$repo" rm -q -f lib
  with_token notes.txt
  refused "diff.submodule=$setting, a token beside its end" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
done
finish

start clones
pair clones-source
start_with
with_token notes.txt
publish main
must "$remote" config uploadpack.allowFilter true
for kind in shallow partial; do
  option=--depth=1
  if [ "$kind" = partial ]; then option=--filter=blob:none; fi
  repo=$WORK/repos/clones-$kind
  must "$WORK" clone -q "$option" "file://$remote" "$repo"
  must "$repo" switch -q -c "from-$kind"
  with_token "$kind.txt"
  refused "$kind, a new token" "$(in_file "$COMMIT" "$kind.txt" 3)" "$repo" push -q origin "from-$kind"
  notes nothing | put "$repo" "$kind.txt"
  must "$repo" commit -q --amend --no-verify -m "docs: clean"
  accepted "$kind, clean" "$repo" push -q origin "from-$kind"
done
for option in --ref-format=reftable --object-format=sha256; do
  pair "clones-${option##*=}" "$option"
  with_token notes.txt
  refused "${option##*=}" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
  publish main main:refs/heads/gone
  accepted "${option##*=}, a deletion" "$repo" push -q origin :gone
done
finish

start forms
pair forms
with_token notes.txt
place=$(in_file "$COMMIT" notes.txt 3)
refused "by its address" "$place" "$repo" push -q "$remote" main
refused "by its address, as a file" "$place" "$repo" push -q "file://$remote" main
refused "to another name" "$place" "$repo" push -q origin HEAD:refs/for/main
write "$repo" "$COMMIT" "A file."
refused "beside a file named as the commit" "$place" "$repo" "${PUSH[@]}"
mkdir "$repo/folder"
refused "from a subfolder" "$place" "$repo/folder" "${PUSH[@]}"
GC_ENV=(GIT_DIR=.git GIT_WORK_TREE=.)
refused "with GIT_DIR, from the top" "$place" "$repo" "${PUSH[@]}"
GC_ENV=(GIT_DIR=../.git)
refused "with GIT_DIR, from a subfolder" "$place" "$repo/folder" "${PUSH[@]}"
GC_ENV=()
refused "only tried" "$place" "$repo" push -q --dry-run origin main
refused "with --atomic and options for the remote" "$place" "$repo" push -q --atomic --force-with-lease origin main
# HEAD names a branch that has no commit: there are no exceptions to read.
must "$repo" symbolic-ref HEAD refs/heads/unborn
refused "HEAD has no commit" "$place" "$repo" "${PUSH[@]}"
must "$repo" symbolic-ref HEAD refs/heads/main
notes nothing | put "$repo" notes.txt
must "$repo" commit -q --amend --no-verify -m "docs: first"
accepted "HEAD is clean again" "$repo" "${PUSH[@]}"
put "$repo" README.md "A second commit."
record
accepted "a second commit" "$repo" "${PUSH[@]}"
token
notes "$TOKEN" | put "$repo" notes.txt
must "$repo" commit -q --amend --no-verify -m "docs: second"
COMMIT=$(g "$repo" rev-parse HEAD)
refused "forced, over a commit that the remote has" "$(in_file "$COMMIT" notes.txt 3)" "$repo" push -q -f origin main
notes nothing | put "$repo" notes.txt
must "$repo" commit -q --amend --no-verify -m "docs: second"
accepted "forced, clean" "$repo" push -q -f origin main
# A remote-tracking branch whose commit is not here.
mkdir -p "$repo/.git/refs/remotes/origin"
echo "${COMMIT//?/1}" >"$repo/.git/refs/remotes/origin/broken"
put "$repo" README.md "A third commit."
record
if [ -n "$PROGRAM" ]; then
  by_hand refs/heads/main
  cannot_said "a remote-tracking branch is broken" "git rev-list failed, with status 128"
fi
finish

# What git says on the standard input of the hook. Git gives an empty list when the remote has everything.
start stdin
if [ -z "$PROGRAM" ]; then
  bad "fcaddet declares no hook"
  CHECKS=1
else
  pair stdin
  with_token notes.txt
  by_hand refs/heads/main
  refusal "a list of one" "$(in_file "$COMMIT" notes.txt 3)"
  direct "$repo" secrets origin "$remote" </dev/null
  if [ "$STATUS" != 0 ] || [ -s "$OUT" ]; then said; bad "an empty list: status $STATUS"; fi
  direct "$repo" secrets origin "$remote" <&-
  cannot_said "no standard input" "git gives no list of what is pushed"
  zero=${COMMIT//?/0}
  for line in "refs/heads/main" "refs/heads/main $COMMIT refs/heads/main" "refs/heads/main ${COMMIT:0:39} refs/heads/main $zero" \
    "refs/heads/main main refs/heads/main $zero" "refs/heads/main --all refs/heads/main $zero" "" \
    "refs/heads/main $COMMIT refs/heads/main ${zero}0" "refs/heads/main ${COMMIT}00 refs/heads/main $zero"; do
    printf '%s\n' "$line" >"$WORK/list"
    direct "$repo" secrets origin "$remote" <"$WORK/list"
    cannot_said "the line \"$line\"" "git lists what is pushed in a form that the check does not know"
  done
  printf 'refs/heads/main %s refs/heads/main %s\n(delete) %s refs/heads/gone %s' "$COMMIT" "$zero" "$zero" "$COMMIT" >"$WORK/list"
  direct "$repo" secrets origin "$remote" <"$WORK/list"
  refusal "a deletion after it, and no last line break" "$(in_file "$COMMIT" notes.txt 3)"
  printf 'HEAD~0 and a space %s refs/heads/main %s\n' "$COMMIT" "$zero" >"$WORK/list"
  direct "$repo" secrets origin "$remote" <"$WORK/list"
  refusal "a name with spaces, as git push 'HEAD@{1 day ago}:main' gives" "$(in_file "$COMMIT" notes.txt 3)"
fi
finish

# --- The command for a history: one line for each finding, with nothing taken out by .gitleaksignore.
start history
if [ -z "$PROGRAM" ]; then
  bad "fcaddet declares no hook"
  CHECKS=1
else
  pair history
  start_with
  with_token $'d\303\251p\303\264t.txt'
  FIRST=$COMMIT
  lines=$FIRST:$'d\303\251p\303\264t.txt':github-pat:3
  publish main
  put "$repo" .gitleaksignore "$lines"
  past "$repo"
  token
  must "$repo" switch -q -c other
  random 900 | put "$repo" client.p12
  record "docs: x$NL${NL}At $TOKEN."
  lines+=$NL$COMMIT:message:github-pat:3$NL$COMMIT:client.p12:pkcs12-file:0
  must "$repo" switch -q main
  read_history "every branch" "$lines" --all
  read_history "one branch" "$FIRST:"$'d\303\251p\303\264t.txt'":github-pat:3" main
  read_history "a part of one" "" "$FIRST..main"
  read_history "by author and date" "$lines" --all --since=2026-01-01 '--author=[Tt]est'
  must "$repo" commit -q --allow-empty --no-verify -m "docs: nothing"
  read_history "an empty commit" "" HEAD~1..HEAD
  # cannot_history WHAT REASON ARGUMENT...
  cannot_history() {
    direct "$repo" history "${@:3}" </dev/null
    cannot_said "$1" "$2"
  }
  cannot_history "no revision" "git-checks history was not told which commits to read"
  cannot_history "an argument with a space" "git-checks history takes no argument with a space" --all "--since=1 day ago"
  cannot_history "a revision that is not there" "git rev-list failed, with status 128" nowhere
  for option in --all=x --timestamp --objects --boundary; do
    reason="git lists the commits in a form that the check does not know"
    if [ "$option" = --all=x ]; then reason="git rev-list failed, with status 129"; fi
    cannot_history "the option $option" "$reason" "$option" other ^main
  done
  reason="no commit fits what git-checks history was given"
  cannot_history "nobody's commits" "$reason" --all --author=Nobody
  cannot_history "an option that shows nothing" "$reason" --all --quiet
  # A file with the name of a branch does not stand in the way.
  write "$repo" main "A file."
  read_history "beside a file named as the branch" "$FIRST:"$'d\303\251p\303\264t.txt'":github-pat:3" main
  cannot_history "an option that shows less" "git lists the commits in a form that the check does not know" --all --abbrev-commit
  unborn=$(new_repo history-unborn)
  repo=$unborn cannot_history "a repository without a commit" "$reason" --all
  direct "$WORK" history --all </dev/null
  cannot_said "outside a repository" "git rev-list failed, with status 128"
fi
finish

nothing_left
gc_end "git refuses a secret at push, in the files and in the messages"
