#!/usr/bin/env bash
# Test what scripts/replay-git-checks.sh says of the repositories below a folder: PASS, FAIL or COULD NOT RUN, and the lines
# before it, all of them, on folders made here. Whether it reads all, and changes nothing, is in the trial that it makes by
# itself each time.
# - nothing: a repository without a secret, beside one without a commit of the user, is PASS. A remote and a linked
#   worktree have the name of a bare repository;
# - token: a secret is FAIL, with its place and not its value;
# - variables: the same, with a variable of git that sends it to read its objects in an empty folder, under the bash of a
#   development shell of nixpkgs, which has no compgen;
# - known: a false alarm that the script names is PASS, and one more at the same place is FAIL;
# - damaged: a repository that cannot be read is named, and is COULD NOT RUN; a secret beside it is FAIL all the same;
# - nobody, none: without a commit of the user, or without a repository, it is COULD NOT RUN.
# Usage: test-git-checks-replay.sh (no argument).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-replay.sh (no argument)"
CASES=(nothing token variables known damaged nobody none)
gc_setup
hook_setup
REPLAY=$REPO_ROOT/scripts/replay-git-checks.sh

# repository NAME [AUTHOR]: a new one, $WORK/repos/NAME, with one commit of that author, or else of the user. Sets repo.
repository() {
  GC_ENV=(GIT_AUTHOR_NAME="${2:-Francois Caddet}")
  mkdir -p "$(dirname "$WORK/repos/$1")" || could_not_run "cannot make the folder of a repository"
  repo=$(new_repo "$1")
  put "$repo" first.txt "First."
  past "$repo"
}
# commit: what is staged in repo, as one more commit. Sets COMMIT.
commit() { past "$repo"; COMMIT=$(g "$repo" rev-parse HEAD); }
# number_list: a key as a list of numbers. Its value goes to ALL, as every other one.
ALL=()
number_list() {
  local numbers
  numbers=$(fake_numbers 16 | paste -sd ,) || could_not_run "paste failed"
  ALL+=("$numbers")
  LIST="const KEY: [u8; 16] = [$numbers];"
}

repository nothing/one
repository nothing/two Somebody
must "$repo" clone -q --bare . "$WORK/repos/nothing/three.git"
# Git keeps folders of these names for them, each with a HEAD: one for the worktree, and two for a remote, its log included.
for name in one three.git; do
  must "$WORK/repos/nothing/$name" remote add far.git "$WORK/repos/nothing/two"
  must "$WORK/repos/nothing/$name" -c core.logAllRefUpdates=true fetch -q far.git
  must "$WORK/repos/nothing/$name" -c core.logAllRefUpdates=true remote set-head far.git main
done
must "$WORK/repos/nothing/one" worktree add -q "$WORK/repos/nothing/linked.git" -b linked
count=$(find "$WORK/repos/nothing" -path '*/far.git/HEAD' -o -path '*/linked.git/HEAD' | wc -l)
[ "$count" = 5 ] || could_not_run "git keeps $count such folders with a HEAD, not 5"
# No repository, but for its name.
{ mkdir "$WORK/repos/nothing/notes.git" && echo "Notes." >"$WORK/repos/nothing/notes.git/notes.txt"; } \
  || could_not_run "cannot make a folder"

repository token/one
token
ALL+=("$TOKEN")
notes "$TOKEN" | put "$repo" notes.txt
commit
IN_TOKEN=$COMMIT

repository variables/one
token
ALL+=("$TOKEN")
notes "$TOKEN" | put "$repo" notes.txt
commit
IN_VARIABLES=$COMMIT
# With GIT_OBJECT_DIRECTORY, git reads the objects in that folder, here an empty one.
mkdir "$WORK/no-objects" || could_not_run "cannot make an empty folder"
[ -n "$("$GC_GIT" -C "$repo" rev-list --all)" ] \
  && ! GIT_OBJECT_DIRECTORY=$WORK/no-objects "$GC_GIT" -C "$repo" rev-list --all >/dev/null 2>&1 \
  || could_not_run "GIT_OBJECT_DIRECTORY does not change what git reads"
mkdir "$WORK/plain" && ln -s "$(gc_index .bashNonInteractive)/bash" "$WORK/plain/bash" \
  || could_not_run "cannot make a folder with the bash of a development shell"
! "$WORK/plain/bash" -c 'type compgen' >/dev/null 2>&1 || could_not_run "the bash of a development shell has compgen"

# The first false alarm that the script knows of a rule that a made-up text can break: how many, the repository, the file.
known=$(sed -n '/^KNOWN="/,/"$/ { s/^KNOWN="//; s/"$//; p }' "$REPLAY") || could_not_run "sed cannot read $REPLAY"
read -r COUNT NAME FILE _ < <(awk '$4 == "key-as-number-list"' <<<"$known") \
  || could_not_run "no false alarm of the rule key-as-number-list is known any more"
declare -A IN_KNOWN=()
for root in known known-and-more; do
  repository "$root/$NAME"
  text=""
  for ((i = 1; i <= COUNT; i++)); do number_list; text+=$LIST$NL; done
  if [ "$root" = known-and-more ]; then number_list; text+=$LIST$NL; fi
  printf '%s' "$text" | put "$repo" "$FILE"
  commit
  IN_KNOWN[$root]=$COMMIT
done

# In two, every object is gone, and in three one content. four and five are bare: of what git looks for, one has nothing but
# HEAD left, and the other all but HEAD, so git itself sees no repository there. six.git is what is left of a submodule of
# one that was taken out, and has nothing but HEAD either. So has seven.git, of a linked worktree that is gone.
for root in damaged damaged-and-token; do
  for name in one two three; do repository "$root/$name"; done
  content=$(g "$repo" rev-parse HEAD:first.txt)
  rm -f "$repo/.git/objects/${content:0:2}/${content:2}"
  rm -rf "$WORK/repos/$root/two/.git/objects"/??
  for name in four five; do must "$repo" clone -q --bare "$WORK/repos/$root/one" "$WORK/repos/$root/$name.git"; done
  six=$WORK/repos/$root/one/.git/modules/six.git
  mkdir -p "${six%/*}" || could_not_run "cannot make the folder of the submodules"
  must "$repo" clone -q --bare "$WORK/repos/$root/one" "$six"
  seven=$WORK/repos/$root/one/.git/worktrees/linked/modules/seven.git
  must "$WORK/repos/$root/one" worktree add -q "$WORK/repos/$root/linked" -b linked
  mkdir "${seven%/*}" || could_not_run "cannot make the folder of the submodules"
  must "$repo" clone -q --bare "$WORK/repos/$root/one" "$seven"
  rm -r "$WORK/repos/$root/four.git/"{refs,objects} "$WORK/repos/$root/five.git/HEAD" "$six/"{refs,objects} \
    "$seven/"{refs,objects} "$WORK/repos/$root/linked" || could_not_run "cannot damage a repository"
done
repo=$WORK/repos/damaged-and-token/one
token
ALL+=("$TOKEN")
notes "$TOKEN" | put "$repo" notes.txt
commit
IN_DAMAGED=$COMMIT

repository nobody/one Somebody
mkdir "$WORK/repos/none" || could_not_run "cannot make an empty folder"

# Each folder is read by a script of its own, all at once.
declare -A readers=()
for root in nothing token known known-and-more damaged damaged-and-token nobody none; do
  "$REPLAY" "$WORK/repos/$root" >"$WORK/$root.out" 2>&1 &
  readers[$root]=$!
done
GIT_OBJECT_DIRECTORY=$WORK/no-objects PATH=$WORK/plain:$PATH "$REPLAY" "$WORK/repos/variables" >"$WORK/variables.out" 2>&1 &
readers[variables]=$!
# says ROOT STATUS LINE...: what the script ends with, and prints, for that folder. The lines may come in any order. The
# seconds that it counts are a 0 here.
says() {
  local root=$1 wanted=$2
  shift 2
  CHECKS=$((CHECKS + 1)) STATUS=0
  wait "${readers[$root]}" || STATUS=$?
  sed -E "s/ in [0-9]+ seconds\.$/ in 0 seconds./" "$WORK/$root.out" >"$OUT" || could_not_run "sed cannot read what is printed"
  if ! no_value "$OUT" "${ALL[@]}"; then
    bad "$root: $GC_WHY"
  elif [ "$STATUS" != "$wanted" ]; then
    said
    bad "$root: status $STATUS, not $wanted"
  elif [ "$(LC_ALL=C sort "$OUT")" != "$(printf '%s\n' "$@" | LC_ALL=C sort)" ]; then
    said
    bad "$root: the lines are not those that are wanted"
  fi
}
# read_line ROOT COMMITS READ ALL, and others COUNT: the two lines that come first.
read_line() { echo "$2 commits read, in $3 of the $4 repositories below $(realpath "$WORK/repos/$1"), in 0 seconds."; }
others() { echo "Repositories without a commit of the user since 1 January 2026: $1."; }

start nothing
says nothing 0 "$(read_line nothing 1 1 3)" "$(others 2)" "PASS: nothing is found beyond the false alarms known, 0 of them"
finish

start token
says token 1 "$(read_line token 2 1 1)" "$(others 0)" "New: one, $IN_TOKEN:notes.txt:github-pat:3" \
  "FAIL: possible secrets beyond the false alarms known, named above: 1"
finish

start variables
says variables 1 "$(read_line variables 2 1 1)" "$(others 0)" "New: one, $IN_VARIABLES:notes.txt:github-pat:3" \
  "FAIL: possible secrets beyond the false alarms known, named above: 1"
finish

start known
lines=()
for ((i = 1; i <= COUNT; i++)); do lines+=("Known: $NAME, ${IN_KNOWN[known]}:$FILE:key-as-number-list:$i"); done
says known 0 "$(read_line known 2 1 1)" "$(others 0)" "${lines[@]}" \
  "PASS: nothing is found beyond the false alarms known, $COUNT of them"
says known-and-more 1 "$(read_line known-and-more 2 1 1)" "$(others 0)" \
  "${lines[@]//${IN_KNOWN[known]}/${IN_KNOWN[known-and-more]}}" \
  "New: $NAME, ${IN_KNOWN[known-and-more]}:$FILE:key-as-number-list:$((COUNT + 1))" \
  "FAIL: possible secrets beyond the false alarms known, named above: 1"
finish

start damaged
lines=("Not read: three, 1 commits: gitleaks reports an error.")
for name in two four.git five.git one/.git/modules/six.git one/.git/worktrees/linked/modules/seven.git; do lines+=("Not read: $name: git cannot list its commits"); done
says damaged 2 "$(read_line damaged 1 1 7)" "$(others 0)" "${lines[@]}" \
  "COULD NOT RUN: repositories that could not be read, named above: 6"
says damaged-and-token 1 "$(read_line damaged-and-token 2 1 7)" "$(others 0)" "${lines[@]}" \
  "New: one, $IN_DAMAGED:notes.txt:github-pat:3" "FAIL: possible secrets beyond the false alarms known, named above: 1"
finish

start nobody
says nobody 2 "$(read_line nobody 0 0 1)" "$(others 1)" \
  "COULD NOT RUN: no repository below $(realpath "$WORK/repos/nobody") has such a commit"
finish

start none
says none 2 "COULD NOT RUN: there is no repository below $(realpath "$WORK/repos/none")"
finish

gc_end "the replay says what it finds, and what it cannot read"
