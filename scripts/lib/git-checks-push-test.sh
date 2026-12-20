# shellcheck shell=bash
# shellcheck disable=SC2034 # the variables set here are read by the scripts that source this file
# What the three tests of the check at push share, scripts/test-git-checks-push.sh, scripts/test-git-checks-push-changed.sh
# and scripts/test-git-checks-push-whole.sh.
# Sourced after common.sh and git-checks-test.sh, with this line:
#   source "$(dirname "$0")/lib/git-checks-push-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-push-test.sh"
# Each makes real pushes from new repositories to new bare ones. Every value is made up there. The secrets are committed
# with --no-verify.
# - A refused push must give the remote nothing, name each secret once, by its commit, its file, its line, its rule and
#   its fingerprint, say what to do, be readable by ear and hold no part of a value.
# - An accepted push must reach the remote, and the hook must print nothing.
# - A check that could not run must print one reason, the one that the case names, and how to go on, and no more.

# What the cases use, beside what scripts/lib/git-checks-test.sh gives. The current repository is repo, its origin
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
  CHECKS=$((CHECKS + 1)) STATUS=0 DIRECT=no EVENT=push AGAIN="" RECEIVED=no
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
  elif [ "$DIRECT" = yes ] && [ "$STATUS" != 1 ]; then
    said
    bad "$what: the program ends with status $STATUS, not 1"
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
  holds "$1" yes "on the branch that holds it, with git commit --amend if"
  holds "$1" yes "git rebase -i"
  holds "$1" yes "push again"
  holds "$1" "" "dothome-secrets"
  holds "$1" "" "--no-verify"
}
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
PUSH=(push -q origin main)
# home_of VARIANT: sets VARIANT_HOME to a HOME whose hook has that stand-in of scripts/test-git-checks.nix. Returns 1, and
# the case is wrong, when fcaddet has no hook to give it to.
home_of() {
  local configuration
  configuration=$(gc_index ".broken.$1")
  if [ -z "$configuration" ]; then
    CHECKS=$((CHECKS + 1))
    bad "fcaddet has no git-checks for the stand-in $1"
    return 1
  fi
  VARIANT_HOME=$(new_home "$CASE-$1" "$configuration")
}

# --- Contents and histories.
# conflicting PATH [SUBJECT [FILTER]]: main and other change the same line of that file of three lines, and the remote has
# both. The merge of other has then stopped at the conflict. SUBJECT: that of the commit on other. FILTER: a command that
# the lines go through.
conflicting() {
  local status=0 filter=${3:-cat}
  printf 'One\nTwo\nThree\n' | "$filter" | put "$repo" "$1"
  past "$repo"
  must "$repo" switch -q -c "other"
  printf 'One\nTwo, on other\nThree\n' | "$filter" | put "$repo" "$1"
  past "$repo" "${2:-docs: on other}"
  must "$repo" switch -q main
  printf 'One\nTwo, on main\nThree\n' | "$filter" | put "$repo" "$1"
  past "$repo"
  publish main other
  g "$repo" merge other >"$WORK/merge.log" 2>&1 || status=$?
  [ "$status" = 1 ] || could_not_run "the merge has no conflict (status $status)"
}
# typed VALUE: those three lines with both changes and VALUE, on the third line.
typed() { printf 'One\nTwo, on both\nThe packages are at https://packages.example/%s\nThree\n' "$1"; }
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
# three_again [BRANCH...]: the same merge of one and two, or of these branches.
three_again() {
  if [ $# = 0 ]; then set -- one two; fi
  must "$repo" merge -q --no-commit "$@"
  [ "$(wc -l <"$repo/.git/MERGE_HEAD")" = $# ] || could_not_run "git does not merge $# branches at once"
}
# container COMMIT PATH [PRINTED]: a finding on the name alone.
container() { in_file "$1" "$2" 0 pkcs12-file "${3:-$2}"; }
# ordinary FIRST LAST: lines with these numbers.
ordinary() { seq -f 'Line %.0f, with nothing of interest in it.' "$1" "$2"; }
utf_16() { iconv -t UTF-16; }
# address VALUE: one line with it.
address() { echo "At https://packages.example/$1"; }
# unshown COUNT [OPTION...]: of so many files of the last commit, git says only that they differ, because the content before
# or after it is binary. OPTION: how to show a merge.
unshown() {
  local count
  g "$repo" show --format= --numstat "${@:2}" HEAD >"$WORK/numstat" || could_not_run "git cannot show the commit"
  count=$(awk '$1 == "-"' "$WORK/numstat" | wc -l)
  [ "$count" = "$1" ] || could_not_run "git does not show the lines of $count files, not of $1"
}
# nothing_left: the last case of each test. Every folder that the checks made is gone.
nothing_left() {
  local left
  start nothing-left
  CHECKS=1
  left=$(find "$WORK/hooks-tmp" -mindepth 1 | wc -l)
  if [ "$left" -gt 0 ]; then bad "the hook left $left files in its temporary folder"; fi
  if [ -z "$PROGRAM" ]; then bad "fcaddet declares no hook"; fi
  finish
}
