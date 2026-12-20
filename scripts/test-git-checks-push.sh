#!/usr/bin/env bash
# Test that git refuses a secret at push, with the hooks that fcaddet declares (git-checks.nix, git-checks/), through
# real pushes from new repositories to new bare ones, and that git-checks history reads commits in the same way. Every
# value is made up here. The secrets are committed with --no-verify.
# - A refused push must give the remote nothing, name each secret once, by its commit, its file, its line, its rule and
#   its fingerprint, say what to do, be readable by ear and hold no part of a value.
# - An accepted push must reach the remote, and the hook must print nothing.
# - A check that could not run must print one reason, the one that the case names, and whose fault it is, and no more.
#   The cases broken and git-fails give the hook a tool that fails in one way.
# The case large is timed, with a limit far above what it takes: run nothing else that keeps all processors or the disk
# busy beside this test, a build or another test battery among them.
# Usage: test-git-checks-push.sh (no argument).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-push.sh (no argument)"
CASES=(
  clean no-verify cherry-pick merge merge-three message message-raw attributes exceptions skipped-names pem p12 own-config
  known refs settings large own-hooks
  counted names unread odd-commits odd-remote submodule many-commits many-references clones forms stdin
  broken git-fails history nothing-left
)
gc_setup
hook_setup

# --- What the cases use, beside what scripts/lib/git-checks-test.sh gives. The current repository is repo, its origin
# remote, and COMMIT the last commit that record made.
# pair NAME [OPTION...]: a new repository and a new bare one, its origin, with these options of git init.
pair() {
  repo=$(new_repo "$@")
  remote=$WORK/remotes/$1.git
  must "$WORK" init -q --bare -b main "${@:2}" "$remote"
  must "$repo" remote add origin "$remote"
}
# record [MESSAGE]: commits what is staged without the checks.
record() { past "$repo" "$@"; COMMIT=$(g "$repo" rev-parse HEAD); }
# with_token PATH: commits a text with a new token on its third line. start_with [BRANCH...]: a first commit, which the
# remote has, and these branches on it. The current branch stays main.
with_token() { token; notes "$TOKEN" | put "$repo" "$1"; record; }
start_with() {
  local branch
  put "$repo" README.md "A repository."
  past "$repo"
  for branch in "$@"; do must "$repo" branch "$branch"; done
  publish main "$@"
}
publish() { must "$repo" push -q --no-verify origin "$@"; }
# in_file COMMIT PATH LINE [RULE [PRINTED]]: how a finding is said, here with its fingerprint on the same line. LINE is
# 0 for a finding on the name alone. PRINTED: the path in the fingerprint, when it is another. in_message COMMIT LINE.
in_file() {
  local name line=", line $3"
  name=$(short "$1") || could_not_run "a commit has no short name"
  if [ "$3" = 0 ]; then line=""; fi
  echo "Commit $name, file $2$line, rule ${4:-github-pat}. Fingerprint: $1:${5:-$2}:${4:-github-pat}:$3"
}
in_message() {
  local name
  name=$(short "$1") || could_not_run "a commit has no short name"
  echo "Commit $name, its message, line $2, rule github-pat."
}
short() { plain "$repo" rev-parse --short=7 "$1"; }
# plain REPO ARGUMENT...: g without what GC_ENV holds for the push under test.
plain() { local GC_ENV=(); g "$@"; }
# unread COMMIT [FILE]: why a commit, or a file of it, that gitleaks does not read whole, cannot be checked, as a pattern
# for cannot_said.
unread() {
  local name
  name=$(short "$1") || could_not_run "a commit has no short name"
  if [ $# -gt 1 ]; then
    echo "Commit $name, file ${2//\\/\\\\}, gitleaks does not read it whole"
  else
    echo "Commit $name, gitleaks does not read all that it adds"
  fi
}

# refs REPO PATTERN: each reference and what it names.
refs() { plain "$1" for-each-ref --format='%(refname) %(objectname)' "$2"; }
# attempt REPO ARGUMENT...: that git command, a push to remote. Sets STATUS, RECEIVED (whether the references of the
# remote changed), and the file OUT to all that it prints, without git's own last line on a refused push.
attempt() {
  local after
  CHECKS=$((CHECKS + 1)) STATUS=0 RECEIVED=no
  BEFORE=$(refs "$remote" refs)
  TRACKED=$(refs "$repo" refs/remotes)
  g "$@" </dev/null >"$OUT" 2>&1 || STATUS=$?
  if [ "$STATUS" != 0 ]; then
    sed -i '${/^error: failed to push some refs to /d}' "$OUT" || could_not_run "sed cannot change what git printed"
  fi
  after=$(refs "$remote" refs)
  if [ "$BEFORE" != "$after" ]; then RECEIVED=yes; fi
}
# undo: takes back the push of attempt, which should have been refused, so that the next check says its own truth.
undo() {
  if [ "$RECEIVED" = no ]; then return 0; fi
  put_back "$remote" refs "$BEFORE"
  put_back "$repo" refs/remotes "$TRACKED"
}
put_back() {
  local list=$WORK/references
  { plain "$1" for-each-ref --format='delete %(refname)' "$2" >"$list" && plain "$1" update-ref --no-deref --stdin <"$list"; } \
    || could_not_run "git cannot delete the references of $1"
  { if [ -n "$3" ]; then sed 's/^/create /' <<<"$3"; fi; } >"$list"
  plain "$1" update-ref --stdin <"$list" || could_not_run "git cannot put back the references of $1"
}
# accepted WHAT REPO ARGUMENT...: the push changes the remote, and the hook prints nothing. nothing_new: the same, but
# the remote had it all.
accepted() { pushed yes "$@"; }
nothing_new() { pushed no "$@"; }
pushed() {
  local received=$1 what=$2
  shift 2
  attempt "$@"
  if [ "$STATUS" -ne 0 ]; then
    said
    bad "$what: the push does not go through (status $STATUS)"
  elif [ "$RECEIVED" != "$received" ]; then
    bad "$what: did the remote change: $RECEIVED, not $received"
  elif [ -s "$OUT" ]; then
    said
    bad "$what: something was printed"
  fi
}
# refused WHAT PLACES REPO ARGUMENT...: the push gives the remote nothing, for exactly the PLACES, one per line, in any
# order.
refused() {
  local what=$1 places=$2
  shift 2
  attempt "$@"
  if [ "$RECEIVED" = yes ]; then
    bad "$what: the push went through"
    undo
  else
    refusal "$what" "$places"
  fi
}
# refusal WHAT PLACES: STATUS and OUT are those of a refusal for exactly these PLACES.
refusal() {
  local what=$1 places count header found prints
  places=$(LC_ALL=C sort <<<"$2")
  count=$(wc -l <<<"$places")
  header="Push refused: $count possible secrets."
  if [ "$count" = 1 ]; then header="Push refused: 1 possible secret."; fi
  # A fingerprint is joined to the line before it, which must be a place.
  found=$(LC_ALL=C awk '
    /^Fingerprint: / { print place " " $0; place = ""; next }
    place != "" { print place }
    { place = /^Commit [0-9a-f]+, / ? $0 : "" }
    END { if (place != "") print place }' "$OUT" | LC_ALL=C sort) || could_not_run "awk cannot read what git printed"
  mapfile -t prints < <(sed -n 's/.* Fingerprint: //p' <<<"$places")
  if [ "$STATUS" -eq 0 ]; then
    bad "$what: it is accepted"
  elif ! gc_grep -xF -e "$header" "$OUT"; then
    said
    bad "$what: it does not say \"$header\""
  elif [ "$found" != "$places" ]; then
    said
    bad "$what: the places are not \"$places\""
  elif ! by_ear "$OUT" "${prints[@]}"; then
    bad "$what: not readable by ear: $GC_WHY"
  elif [ "${#VALUES[@]}" -gt 0 ] && ! no_value "$OUT" "${VALUES[@]}"; then
    bad "$what: $GC_WHY"
  else
    advised "$what" "$places"
  fi
}
# advised WHAT PLACES: what to do is said for each kind of place, and not for a kind that is not there.
advised() {
  local content="" message=""
  if gc_grep -E '^Commit [0-9a-f]+, file ' <<<"$2"; then content=yes; fi
  if gc_grep -E '^Commit [0-9a-f]+, its message, ' <<<"$2"; then message=yes; fi
  holds "$1" "$content" "ake a real secret out of the commit"
  holds "$1" "$content" ".gitleaksignore"
  holds "$1" "$message" "eword the message"
  holds "$1" yes "git commit --amend"
  holds "$1" yes "git rebase -i"
  holds "$1" yes "push again"
  holds "$1" "" "dothome-secrets"
  holds "$1" "" "--no-verify"
}
# cannot WHAT REASON REPO ARGUMENT...: the push is refused with COULD NOT RUN. REASON: see cannot_said.
cannot() {
  local what=$1 reason=$2
  shift 2
  attempt "$@"
  cannot_said "$what" "$reason"
  if [ "$RECEIVED" = yes ]; then bad "$what: the push went through"; fi
  undo
}
# by_hand REFERENCE...: the program of the hook, started in repo as git starts it to push these references to a remote
# that has none of them. Sets STATUS and OUT.
by_hand() {
  local reference commit
  for reference in "$@"; do
    commit=$(plain "$repo" rev-parse "$reference") || could_not_run "$reference names no commit"
    echo "$reference $commit $reference ${commit//?/0}"
  done >"$WORK/references"
  direct "$repo" secrets origin "$remote" <"$WORK/references"
}
PUSH=(push -q origin main)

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
Take a real secret out of the commit: with git commit --amend if it is the last commit, with git rebase -i if it is an \
older one. If it is not a secret, put its fingerprint on a line of the file .gitleaksignore, at the top of the \
repository, and commit that file. Then push again." ]; then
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

# conflicting PATH: main and other change the same line of that file of three lines, and the remote has both. The merge
# of other has then stopped at the conflict.
conflicting() {
  local status=0
  printf 'One\nTwo\nThree\n' | put "$repo" "$1"
  past "$repo"
  must "$repo" switch -q -c "other"
  printf 'One\nTwo, on other\nThree\n' | put "$repo" "$1"
  past "$repo" "${2:-docs: on other}"
  must "$repo" switch -q main
  printf 'One\nTwo, on main\nThree\n' | put "$repo" "$1"
  past "$repo"
  publish main other
  g "$repo" merge other >"$WORK/merge.log" 2>&1 || status=$?
  [ "$status" = 1 ] || could_not_run "the merge has no conflict (status $status)"
}
# typed VALUE: those three lines with both changes and VALUE, on the third line.
typed() { printf 'One\nTwo, on both\nThe packages are at https://packages.example/%s\nThree\n' "$1"; }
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

# three: main, one and two each have a file of their own, main.txt, one.txt and two.txt, which the remote has. Both are
# then merged into main at once, and not yet committed.
three() {
  local branch
  start_with one two
  for branch in one two main; do
    must "$repo" switch -q "$branch"
    if [ ! -e "$repo/$branch.txt" ]; then notes nothing | put "$repo" "$branch.txt"; past "$repo"; fi
  done
  publish main one two
  three_again
}
three_again() {
  must "$repo" merge -q --no-commit one two
  [ "$(wc -l <"$repo/.git/MERGE_HEAD")" = 2 ] || could_not_run "git does not merge three branches"
}
start merge-three
pair merge-three
three
with_token typed.txt
refused "in a new file" "$(in_file "$COMMIT" typed.txt 3)" "$repo" "${PUSH[@]}"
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

# Git reads no .gitattributes from an empty folder, unless attr.tree names where they are.
start attributes
for attribute in -diff binary "diff=none -text"; do
  pair "attributes-${attribute%%[ =]*}"
  echo "* $attribute" | put "$repo" .gitattributes
  notes nothing | put "$repo" known.txt
  past "$repo"
  publish main
  must "$repo" config attr.tree HEAD
  must "$repo" config diff.none.binary true
  token
  { notes nothing; notes "$TOKEN"; } | put "$repo" known.txt
  with_token new.txt
  places=$(in_file "$COMMIT" known.txt 8)$NL$(in_file "$COMMIT" new.txt 3)
  refused "$attribute" "$places" "$repo" "${PUSH[@]}"
  must "$repo" config --unset attr.tree
  GC_ENV=(GIT_ATTR_SOURCE=HEAD)
  refused "$attribute, with GIT_ATTR_SOURCE" "$places" "$repo" "${PUSH[@]}"
  GC_ENV=()
done
configuration=$(gc_index .broken.systemFile)
if [ -z "$configuration" ]; then
  bad "fcaddet has no git-checks to give another git"
  CHECKS=1
else
  system_home=$(new_home system-file "$configuration")
  GC_HOME=$system_home refused "-diff in /etc/gitattributes" "$places" "$repo" "${PUSH[@]}"
fi
finish

# excepted WHAT PLACES PRINT [REST]: the push is refused for PLACES and REST while the fingerprint PRINT is not whole and
# committed, then only for REST, or accepted without one.
excepted() {
  local what=$1 places=$2 print=$3 rest=${4:-}
  refused "$what" "$places${rest:+$NL$rest}" "$repo" "${PUSH[@]}"
  write "$repo" .gitleaksignore "$print"
  refused "$what, the exception is not tracked" "$places${rest:+$NL$rest}" "$repo" "${PUSH[@]}"
  must "$repo" add .gitleaksignore
  refused "$what, the exception is only staged" "$places${rest:+$NL$rest}" "$repo" "${PUSH[@]}"
  past "$repo"
  if [ -n "$rest" ]; then
    refused "$what, with the exception of one" "$rest" "$repo" "${PUSH[@]}"
  else
    accepted "$what, with its exception" "$repo" "${PUSH[@]}"
  fi
}
start exceptions
for format in sha1 sha256; do
  pair "exceptions-$format" --object-format="$format"
  with_token $'d\303\251p\303\264t/notes.txt'
  path=$'d\303\251p\303\264t/notes.txt:github-pat:3'
  place=$(in_file "$COMMIT" 'd\303\251p\303\264t/notes.txt' 3 github-pat $'d\303\251p\303\264t/notes.txt')
  printf '%s\n' "$path" "./$path" "${COMMIT:0:7}:$path" "${COMMIT:0:39}:$path" ":$path" "$COMMIT:$path:4" "x$COMMIT:$path" \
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
places=()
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
for name in "${names[@]}"; do places+=("$(in_file "$COMMIT" "$name" 3)"); done
places+=("$(in_file "$COMMIT" lock/package-lock.json 4 password-in-url)")
refused "files that gitleaks does not read by itself, and go.sum" "$(printf '%s\n' "${places[@]}")" "$repo" "${PUSH[@]}"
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

# container COMMIT PATH [PRINTED]: a finding on the name alone.
container() { in_file "$1" "$2" 0 pkcs12-file "${3:-$2}"; }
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
finish

start refs
pair refs
start_with
places=()
for branch in one two; do
  must "$repo" switch -q -c "$branch" main
  with_token "$branch.txt"
  places+=("$(in_file "$COMMIT" "$branch.txt" 3)")
done
must "$repo" switch -q main
refused "all branches" "${places[0]}$NL${places[1]}" "$repo" push -q --all origin
refused "one branch of two, by name" "${places[1]}" "$repo" push -q origin main two
must "$repo" tag light one
must "$repo" tag -a -m "docs: a tag" heavy two
must "$repo" tag -a -m "docs: a tag of a tag" heavier heavy
for tag in light heavy heavier; do
  place=${places[1]}
  if [ "$tag" = light ]; then place=${places[0]}; fi
  refused "the tag $tag" "$place" "$repo" push -q origin "$tag"
done
refused "a commit by its name" "${places[0]}" "$repo" push -q origin "$(g "$repo" rev-parse one):refs/heads/one"
# A tag may name a file: it has no commit to read.
must "$repo" tag file main:README.md
accepted "a tag of a file" "$repo" push -q origin file
accepted "a new branch on a commit that the remote has" "$repo" push -q origin main:refs/heads/third
nothing_new "nothing new" "$repo" "${PUSH[@]}"
accepted "a deletion" "$repo" push -q origin :third
must "$repo" push -q --no-verify origin main:refs/heads/third
refused "a deletion beside a token" "${places[0]}" "$repo" push -q origin :third one
must "$repo" worktree add -q "$WORK/repos/refs-linked" -b linked main
token
notes "$TOKEN" | put "$WORK/repos/refs-linked" linked.txt
past "$WORK/repos/refs-linked"
refused "from a linked worktree" "$(in_file "$(g "$repo" rev-parse linked)" linked.txt 3)" \
  "$WORK/repos/refs-linked" push -q origin linked
must "$WORK" clone -q --bare "$repo" "$WORK/repos/refs-bare.git"
refused "from a bare repository" "${places[0]}" "$WORK/repos/refs-bare.git" push -q "$remote" one
finish

# --- What must not change the check. Each setting or variable, alone, with a token on a later line of a known file, in a
# signed commit, and one in a commit without a parent.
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
ordinary() { for ((i = $1; i <= $2; i++)); do echo "Line $i, with nothing of interest in it."; done; }
ordinary 1 40 | put "$repo" folder/known.txt
past "$repo"
publish main
token
{ echo "Another first line."; ordinary 2 19; echo "At https://packages.example/$TOKEN"; ordinary 21 40; } | put "$repo" folder/known.txt
must "$repo" -c gpg.program="$WORK/sign" commit -q --no-verify -S -m "docs: signed"
COMMIT=$(g "$repo" rev-parse HEAD)
if ! g "$repo" cat-file commit HEAD | gc_grep "^gpgsig "; then could_not_run "the commit has no signature"; fi
places=$(in_file "$COMMIT" folder/known.txt 20)
must "$repo" switch -q --orphan fresh
with_token notes.txt
places+=$NL$(in_file "$COMMIT" notes.txt 3)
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
configuration=$(gc_index .broken.git)
if [ -z "$configuration" ]; then
  bad "fcaddet has no git-checks whose calls of git are counted"
  CHECKS=1
else
  counting_home=$(new_home settings-calls "$configuration")
  calls=""
  for setting in git-checks-test.marker=nothing log.date=relative format.pretty=oneline; do
    : >"$WORK/calls"
    GC_ENV=(GIT_CHECKS_TEST_FAIL=0 GIT_CHECKS_TEST_CALLS="$WORK/calls")
    must "$repo" config "${setting%%=*}" "${setting#*=}"
    GC_HOME=$counting_home refused "$setting, calls counted" "$places" "$repo" "${BOTH[@]}"
    must "$repo" config --unset "${setting%%=*}"
    GC_ENV=()
    count=$(wc -l <"$WORK/calls")
    if [ "$count" -lt 5 ]; then bad "$setting: the check made $count calls of git, which is not believable"; fi
    if [ "$count" != "${calls:=$count}" ]; then bad "$setting: the check makes $count calls of git, not $calls"; fi
  done
fi
for attribute in -diff diff=planted; do
  echo "* $attribute" >"$WORK/attributes"
  must "$repo" config core.attributesFile "$WORK/attributes"
  refused "$attribute in core.attributesFile" "$places" "$repo" "${BOTH[@]}"
  must "$repo" config --unset core.attributesFile
  cp "$WORK/attributes" "$repo/.git/info/attributes" || could_not_run "cannot write .git/info/attributes"
  refused "$attribute in .git/info/attributes" "$places" "$repo" "${BOTH[@]}"
  rm "$repo/.git/info/attributes"
done
for variable in GIT_DIFF_OPTS=-u9 GIT_EXTERNAL_DIFF="$WORK/nothing" GIT_LITERAL_PATHSPECS=1 \
  GIT_PAGER="$WORK/nothing" GIT_REDIRECT_STDERR="$WORK/nothing" PYTHONHOME=/nowhere; do
  GC_ENV=("$variable")
  refused "${variable%%=*}" "$places" "$repo" "${BOTH[@]}"
done
# At such a push, git prints its own traces, or its last line in French, and it puts itself first on the PATH of the hook.
# So the program is started without it.
mkdir "$WORK/another"
cp "$WORK/nothing" "$WORK/another/git" || could_not_run "cannot make another git"
for variable in GIT_TRACE=1 GIT_TRACE_SETUP=1 GIT_TRACE2=1 GIT_TRACE2_EVENT=1 LC_ALL=fr_FR.UTF-8 LC_ALL=POSIX \
  PATH="$WORK/another"; do
  GC_ENV=("$variable")
  by_hand refs/heads/main refs/heads/fresh
  refusal "$variable" "$places"
done
GC_ENV=(GIT_CONFIG_COUNT=3 GIT_CONFIG_KEY_0=core.bigFileThreshold GIT_CONFIG_VALUE_0=10 GIT_CONFIG_KEY_1=color.ui
  GIT_CONFIG_VALUE_1=always GIT_CONFIG_KEY_2=core.bigFileThreshold GIT_CONFIG_VALUE_2=10)
refused "GIT_CONFIG_COUNT" "$places" "$repo" "${BOTH[@]}"
GC_ENV=()
# git replace shows another commit, and the remote receives the real one.
must "$repo" replace "$COMMIT" "$(g "$repo" rev-parse origin/main)"
refused "a replaced commit" "$places" "$repo" "${BOTH[@]}"
must "$repo" replace -d "$COMMIT"
must "$repo" replace "$COMMIT:notes.txt" "$(g "$repo" rev-parse origin/main:folder/known.txt)"
refused "a replaced content" "$places" "$repo" "${BOTH[@]}"
finish

start large
pair large
random 20000000 | put "$repo" large.bin
record
before=$(now)
accepted "20 MB" "$repo" "${PUSH[@]}"
took=$(($(now) - before))
echo "    a push of a binary file of 20 MB takes $took ms"
if [ "$took" -gt 10000 ]; then bad "it takes $took ms, more than 10 seconds"; fi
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
places=()
for name in "${!shown[@]}"; do
  with_token "$name"
  places+=("$(in_file "$COMMIT" "${shown[$name]}" 3 github-pat "${printed[$name]:-$name}")")
done
random 900 | put "$repo" $'line\nbreak \377.p12'
record
places+=("$(container "$COMMIT" 'line\nbreak \377.p12' $'line\\nbreak \357\277\275.p12')")
all=$(printf '%s\n' "${places[@]}")
refused "a token in each" "$all" "$repo" "${PUSH[@]}"
found=$(sed -n 's/^Fingerprint: \([0-9a-f]*\):.*/\1/p' "$OUT")
if [ "$STATUS" != 0 ] && [ "$found" != "$(g "$repo" rev-list main)" ]; then bad "the commits are not in git's order"; fi
sed 's/.* Fingerprint: //' <<<"$all" | put "$repo" .gitleaksignore
past "$repo"
accepted "with the exceptions as they are printed" "$repo" "${PUSH[@]}"
finish

# gitleaks drops a file whose name ends in a backslash, and says nothing.
start unread
pair unread
start_with
for number in 1 2 3; do put "$repo" "$number.txt" "Number $number."; past "$repo"; done
token
notes "$TOKEN" | put "$repo" 'end\'
put "$repo" other.txt "Other."
record
DROPPED=$COMMIT
cannot "the newest commit" "$(unread "$DROPPED" 'end\\')" "$repo" "${PUSH[@]}"
for number in 4 5 6; do put "$repo" "$number.txt" "Number $number."; past "$repo"; done
cannot "one in the middle" "$(unread "$DROPPED" 'end\\')" "$repo" "${PUSH[@]}"
put "$repo" 'last\' "The last one."
record
cannot "a newer one beside it, which comes first" "$(unread "$COMMIT" 'last\\')" "$repo" "${PUSH[@]}"
pair unread-two
start_with
for name in 'one\' 'two\'; do notes nothing | put "$repo" "$name"; done
record
cannot "two such files in one commit" "$(unread "$COMMIT" 'one\\')" "$repo" "${PUSH[@]}"
pair unread-three
three
notes "$TOKEN" | put "$repo" 'end\'
record "Merge one and two"
cannot "in a merge of three" "$(unread "$COMMIT" 'end\\')" "$repo" "${PUSH[@]}"
pair unread-merge
conflicting 'end\'
typed nothing | put "$repo" 'end\'
record "Merge other"
cannot "in a merge with a conflict" "$(unread "$COMMIT" 'end\\')" "$repo" "${PUSH[@]}"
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
places=()
for date in "1297247749 +051800" "999999999999 +0000" "-5 +0000"; do
  token
  notes "$TOKEN" | put "$repo" "date-${#places[@]}.txt"
  tree=$(g "$repo" write-tree)
  parent=$(g "$repo" rev-parse HEAD)
  printf 'tree %s\nparent %s\nauthor T <t@example.org> %s\ncommitter T <t@example.org> %s\n\ndocs: x\n' \
    "$tree" "$parent" "$date" "$date" >"$WORK/commit"
  COMMIT=$(g "$repo" hash-object -t commit -w --literally --stdin <"$WORK/commit")
  must "$repo" update-ref refs/heads/main "$COMMIT"
  places+=("$(in_file "$COMMIT" "date-${#places[@]}.txt" 3)")
done
refused "odd dates" "$(printf '%s\n' "${places[@]}")" "$repo" "${PUSH[@]}"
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

# --- Many, and other kinds of repositories and pushes.
# The names of the commits are, in all, longer than one argument of a command may be, 131,072 bytes: gitleaks takes all
# the options of git log as one.
start many-commits
pair many-commits
start_with
[ "$(getconf PAGE_SIZE)" = 4096 ] || could_not_run "an argument may have another length on this machine"
COUNT=3300
[ $((COUNT * 41)) -gt 131072 ] || could_not_run "$COUNT names fit in one argument"
token
FIRST=$TOKEN
token
{
  for ((i = 1; i <= COUNT; i++)); do
    text="Line $i."
    message="docs: $i"
    if [ "$i" = 5 ]; then text="At https://packages.example/$FIRST"; fi
    if [ "$i" = $((COUNT - 5)) ]; then message="docs: $TOKEN"; fi
    printf 'commit refs/heads/main\nmark :%d\ncommitter Test Author <author@example.org> %d +0000\ndata %d\n%s\n' \
      "$i" "$((1700000000 + i))" "${#message}" "$message"
    if [ "$i" = 1 ]; then echo "from refs/heads/main^0"; fi
    printf 'M 100644 inline file-%d\ndata %d\n%s\n' "$((i % 50))" "${#text}" "$text"
  done
} >"$WORK/import"
g "$repo" fast-import --quiet --export-marks="$WORK/marks" <"$WORK/import" || could_not_run "git fast-import failed"
marked() { sed -n "s/^:$1 //p" "$WORK/marks"; }
places=$(in_file "$(marked 5)" file-5 1)$NL$(in_message "$(marked $((COUNT - 5)))" 1)
before=$(now)
refused "$COUNT commits" "$places" "$repo" "${PUSH[@]}"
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
for option in --ref-format=reftable; do
  pair "clones${option##*=}" "$option"
  with_token notes.txt
  refused "${option##*=}" "$(in_file "$COMMIT" notes.txt 3)" "$repo" "${PUSH[@]}"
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

# --- A tool that fails. What each stand-in of scripts/test-git-checks.nix makes the check say, of a clean commit with one
# file. In its place, COMMIT stands for "Commit" and the short name.
declare -A REASONS=(
  [missing]="gitleaks cannot be started"
  [errorStatus]="gitleaks failed, with status 1"
  [otherStatus]="gitleaks failed, with status 3"
  [errorLine]="gitleaks reports an error"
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
  [cutContent]="git stopped in the middle of a commit"
  [cutLog]="COMMIT, gitleaks does not read all that it adds"
)
start broken
pair broken
notes nothing | put "$repo" notes.txt
record
for variant in "${!REASONS[@]}"; do
  configuration=$(gc_index ".broken.$variant")
  if [ -z "$configuration" ]; then bad "$variant: fcaddet has no git-checks to break"; CHECKS=1; continue; fi
  variant_home=$(new_home "broken-$variant" "$configuration")
  name=$(short "$COMMIT")
  GC_HOME=$variant_home cannot "$variant" "${REASONS[$variant]/COMMIT/Commit $name}" "$repo" "${PUSH[@]}"
done
accepted "with the real tools" "$repo" "${PUSH[@]}"
finish

# Each call of git that the check makes, one after the other, ends with a status that says it failed, after its work.
# gitleaks makes two of them itself, as git -C, and says nothing of that status: the push then goes through, and rightly,
# as the number of bytes shows that all was read. The case broken has a git that stops before the end, cutLog.
start git-fails
configuration=$(gc_index .broken.git)
if [ -z "$configuration" ]; then
  bad "fcaddet has no git-checks to break"
  CHECKS=1
else
  git_home=$(new_home broken-git "$configuration")
  pair git-fails
  three
  with_token typed.txt
  put "$repo" .gitleaksignore "$COMMIT:typed.txt:github-pat:3"
  record
  for ((call = 1; call <= 40; call++)); do
    : >"$WORK/calls"
    GC_ENV=(GIT_CHECKS_TEST_FAIL="$call" GIT_CHECKS_TEST_CALLS="$WORK/calls")
    GC_HOME=$git_home attempt "$repo" "${PUSH[@]}"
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

# --- The command for a history: one line for each finding, with nothing taken out by .gitleaksignore.
# read_history WHAT LINES ARGUMENT...: it prints exactly these LINES, in any order.
read_history() {
  local what=$1 lines=$2 wanted=1 found
  shift 2
  if [ -z "$lines" ]; then wanted=0; fi
  direct "$repo" history "$@" </dev/null
  found=$(LC_ALL=C sort "$OUT")
  if [ "$STATUS" != "$wanted" ]; then said; bad "$what: status $STATUS, not $wanted"; fi
  if [ "$found" != "$(LC_ALL=C sort <<<"$lines")" ]; then said; bad "$what: the lines are not \"$lines\""; fi
  if ! no_value "$OUT" "${VALUES[@]}"; then bad "$what: $GC_WHY"; fi
}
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
    if [ "$STATUS" != 2 ]; then bad "$1: status $STATUS, not 2"; fi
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

# Every folder that the checks made is gone.
start nothing-left
CHECKS=1
left=$(find "$WORK/hooks-tmp" -mindepth 1 | wc -l)
if [ "$left" -gt 0 ]; then bad "the hook left $left files in its temporary folder"; fi
if [ -z "$PROGRAM" ]; then bad "fcaddet declares no hook"; fi
finish

gc_end "git refuses a secret at push, in the files and in the messages"
