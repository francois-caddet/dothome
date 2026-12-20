#!/usr/bin/env bash
# Read again every commit that the user made since 1 January 2026, on any branch, in every repository below ROOT, as the
# check at push does (git-checks history), to find its false alarms. Linked worktrees are left out: their commits are in
# their repository.
# It prints how much it read, and each possible secret by its repository, commit, path, rule and line, never its value:
# that may be a real one, so do not look at it in a way that shows it.
# PASS when nothing is found beyond the false alarms known (KNOWN below), FAIL when something is. COULD NOT RUN when
# there is no repository or no such commit, when a repository cannot be read, or when a token planted in a new
# repository is not found first. git-checks itself compares, for all the commits, how much gitleaks reads with how much
# git says they add: a difference is a repository that cannot be read.
# It changes nothing in the repositories, not even a date, and fetches nothing. To show a merge, git writes objects, and
# gives a new date to the file of one that it has already. So git never runs in a repository: it reads a copy of its git
# folder, in a folder that only the user can open, and the copy is removed as soon as it is read. Where a part of it, such as
# the objects, is in another repository, git would reach that one, so such a repository is not read.
# It uses the program and the git of this repository's working tree, with the user's own git configuration.
# Usage: replay-git-checks.sh ROOT. It keeps several processors busy for a minute or so.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
[ $# -eq 1 ] || could_not_run "usage: replay-git-checks.sh ROOT"
ROOT=$(cd "$1" 2>/dev/null && pwd -P) || could_not_run "there is no folder $1"
# The same commits as those that the rules were chosen on (the design, "Measured on 2026-12-19").
COMMITS=(--all --since=2026-01-01 "--author=[Cc]addet")
AT_ONCE=6
# The false alarms known, one per line: how many, the repository, the file and the rule.
KNOWN="1 llms/tts/burn-tts CLAUDE.md generic-api-key
2 mcus/alif-b1 tools/ahi-probe/src/main.rs key-as-number-list"

command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
need_jq
make_workdir
gc_nix eval --json index >"$WORK/index.json" 2>"$WORK/nix.log" \
  || { tail -n 20 "$WORK/nix.log" | sed 's/^/    /' >&2; could_not_run "the test set does not evaluate"; }
gc_nix build --out-link "$WORK/checks" checks 2>"$WORK/nix.log" \
  || { tail -n 30 "$WORK/nix.log" | sed 's/^/    /' >&2; could_not_run "the program does not build"; }
GIT=$(gc_index .git)
PROGRAM=$WORK/checks/bin/git-checks
[ -x "$GIT" ] && [ -x "$PROGRAM" ] || could_not_run "fcaddet installs no git, or declares no git-checks"

# Nothing of the caller's git, and no fetch, even where a partial clone lacks an object.
for name in $(compgen -e GIT_ || true); do unset "$name"; done
export GIT_NO_LAZY_FETCH=1

# listing FOLDER: the name, kind, size, dates (of the content and of the rest) and mode of all that is in it.
listing() { find "$1" -printf '%P %y %s %T@ %C@ %m %l\0' | sort -z; }

# find_repositories ROOT: sets FOLDERS to the git folders of the repositories below it, a bare one only when its name ends
# in .git, and NAMES to what each is called. Adds to UNREADABLE what cannot be read.
find_repositories() {
  local found path name folder line status=0
  declare -A seen=()
  FOLDERS=() NAMES=()
  find "$1" -name .git -prune -print0 -o -type d -name '*.git' -print0 >"$WORK/found" 2>"$WORK/find.log" || status=$?
  if [ "$status" != 0 ]; then UNREADABLE+=("folders that find cannot read, $(wc -l <"$WORK/find.log") of them"); fi
  mapfile -d '' -t found <"$WORK/found"
  for path in "${found[@]}"; do
    name=${path#"$1"}
    name=${name#/}
    folder=$path
    if [ "${path##*/}" != .git ]; then
      # A folder may be called x.git and be no repository.
      if [ ! -e "$path/HEAD" ] && [ ! -e "$path/objects" ]; then continue; fi
    else
      name=${name%.git}
      name=${name%/}
      if [ -f "$path" ]; then
        # Of a submodule or a linked worktree: the file says where the folder is.
        line=""
        IFS= read -r line <"$path" || true
        folder=${line#gitdir: }
        if [ "${folder#/}" = "$folder" ]; then folder=${path%/.git}/$folder; fi
        if [ -f "$folder/commondir" ]; then continue; fi
      fi
    fi
    name=${name:-.}
    if ! folder=$(cd "$folder" 2>/dev/null && pwd -P); then
      UNREADABLE+=("$name: its git folder cannot be opened")
      continue
    fi
    if [ -n "${seen[$folder]+set}" ]; then continue; fi
    seen[$folder]=yes
    FOLDERS+=("$folder") NAMES+=("$name")
  done
}
# copy_folder FOLDER RESULT: copies a git folder to RESULT.copy, as it was at one moment, and its listing to
# RESULT.before. Where the file system can, the copy shares the contents and costs nothing.
copy_folder() {
  local attempt
  for attempt in 1 2 3; do
    rm -rf "$2.copy"
    if listing "$1" >"$2.before" && cp -r --reflink=auto --no-preserve=mode "$1/." "$2.copy" \
      && listing "$1" >"$2.after" && cmp -s "$2.before" "$2.after"; then
      return 0
    fi
  done
  return 1
}
# read_repository FOLDER RESULT: writes the number of commits to RESULT.commits, and then, when there is one, what the
# program prints to RESULT.found and RESULT.errors, and its status to RESULT.status. Or the reason why it cannot be read to
# RESULT.why.
read_repository() {
  local status=0 links
  umask 077
  if ! copy_folder "$1" "$2"; then
    echo "it cannot be copied, or it changes meanwhile" >"$2.why"
    return
  fi
  if ! links=$(find "$2.copy" -path "$2.copy/hooks" -prune -o -type l -print); then
    echo "its copy cannot be listed" >"$2.why"
    return
  elif [ -s "$2.copy/objects/info/alternates" ] || [ -n "$links" ]; then
    echo "a part of it is in another repository" >"$2.why"
    return
  fi
  mkdir "$2.empty" "$2.tmp" || return
  # GIT_WORK_TREE: that of a submodule is given from its git folder, and is not there from the copy.
  export GIT_DIR=$2.copy GIT_WORK_TREE=$2.empty TMPDIR=$2.tmp
  cd "$2.empty" || return
  if ! "$GIT" rev-list --count "${COMMITS[@]}" >"$2.commits"; then
    echo "git cannot list its commits" >"$2.why"
  elif [ "$(<"$2.commits")" != 0 ]; then
    "$PROGRAM" history "${COMMITS[@]}" >"$2.found" 2>"$2.errors" || status=$?
    echo "$status" >"$2.status"
  fi
}
# The readers, each a group of processes, are stopped before the copies are removed.
stop_readers() {
  local group
  for group in $(jobs -rp); do kill -TERM -- "-$group" 2>/dev/null || true; done
  wait || true
}
set -m
trap 'status=$?; set +e; stop_readers; (exit "$status"); _on_exit' EXIT

# replay ROOT: reads the repositories below it. Sets FOLDERS and NAMES; READ and TOTAL, the repositories that have such
# commits, and these commits; OTHERS, the repositories without one; FOUND, the repository, a tab, and the fingerprint of each
# possible secret; UNREADABLE; and CHANGED, the repositories that are not at the end as they were when they were copied.
replay() {
  local number result count status name line
  UNREADABLE=() FOUND=() CHANGED=() READ=0 TOTAL=0 OTHERS=0
  find_repositories "$1"
  rm -rf "$WORK/results"
  mkdir "$WORK/results" || could_not_run "cannot make a folder for the results"
  for number in "${!FOLDERS[@]}"; do
    while [ "$(jobs -rp | wc -l)" -ge "$AT_ONCE" ]; do wait -n || true; done
    result=$WORK/results/$number
    { read_repository "${FOLDERS[number]}" "$result" || true; rm -rf "$result.copy"; } </dev/null >"$result.log" 2>&1 &
  done
  wait
  for number in "${!FOLDERS[@]}"; do
    name=${NAMES[number]} result=$WORK/results/$number
    if ! listing "${FOLDERS[number]}" >"$result.after" || ! cmp -s "$result.before" "$result.after"; then
      CHANGED+=("$name")
    fi
    count=""
    if [ -s "$result.commits" ]; then count=$(<"$result.commits"); fi
    if [ -s "$result.why" ]; then
      UNREADABLE+=("$name: $(<"$result.why")")
      continue
    elif [ "$count" = 0 ]; then
      OTHERS=$((OTHERS + 1))
      continue
    fi
    status=none
    if [ -s "$result.status" ]; then status=$(<"$result.status"); fi
    case $count,$status in
      [0-9]*,[01])
        READ=$((READ + 1)) TOTAL=$((TOTAL + count))
        if { [ "$status" = 1 ] && [ ! -s "$result.found" ]; } || { [ "$status" = 0 ] && [ -s "$result.found" ]; }; then
          could_not_run "in $name, what git-checks prints and its status do not say the same"
        fi
        while IFS= read -r line; do FOUND+=("$name"$'\t'"$line"); done <"$result.found"
        ;;
      *,2) UNREADABLE+=("$name, $count commits: $(sed -n '1s/^COULD NOT RUN: //p' "$result.errors")") ;;
      *) UNREADABLE+=("$name, ${count:-no number of} commits: its reading stopped, with status $status") ;;
    esac
  done
}

# First the same with made-up repositories, whose files must not change, not even their dates. They are made with no
# configuration of the user, so that no hook stands in the way.
# plant REPOSITORY AUTHOR ARGUMENT...: that git command there.
plant() {
  env HOME="$WORK/no-home" XDG_CONFIG_HOME="$WORK/no-home" GIT_CONFIG_NOSYSTEM=1 \
    GIT_AUTHOR_DATE="2026-06-01T12:00:00Z" GIT_COMMITTER_DATE="2026-06-01T12:00:00Z" \
    "$GIT" -C "$WORK/planted/$1" -c user.name="$2" -c user.email=planted@example.org "${@:3}" >>"$WORK/plant.log" 2>&1 \
    || could_not_run "cannot make the repository $1 for the trial: git $3 failed"
}
# plant_file REPOSITORY AUTHOR FILE TEXT: a commit with that file.
plant_file() {
  echo "$4" >"$WORK/planted/$1/$3" || could_not_run "cannot write a file for the trial"
  plant "$1" "$2" add -- "$3"
  plant "$1" "$2" commit -q -m "docs: $3"
}
TOKEN=$(fake_token)
ME="Francois Caddet"
for name in mine theirs holder; do
  mkdir -p "$WORK/planted/$name" || could_not_run "cannot make a folder for the trial"
  plant "$name" "$ME" init -q -b main
  plant_file "$name" "$ME" first.txt "First."
done
# mine: 8 commits, with a linked worktree, which must not be read twice. To show the first merge, git makes again some
# objects that the repository has, in a pack. The token is in the second merge, and the last commit on a branch alone.
plant mine "$ME" switch -q -c other
plant_file mine "$ME" other.txt "Other."
plant mine "$ME" switch -q main
plant_file mine "$ME" main.txt "Main."
plant mine "$ME" merge -q --no-ff -m "docs: merge other" other
plant mine "$ME" gc -q
plant mine "$ME" switch -q other
plant_file mine "$ME" more.txt "More."
plant mine "$ME" switch -q main
plant_file mine "$ME" again.txt "Again."
plant mine "$ME" merge -q --no-ff --no-commit other
plant_file mine "$ME" notes.txt "At $TOKEN"
plant mine "$ME" worktree add -q "$WORK/planted/linked" other
plant mine "$ME" switch -q -c alone
plant_file mine "$ME" alone.txt "Alone."
plant mine "$ME" switch -q main
planted=$("$GIT" -C "$WORK/planted/mine" rev-parse HEAD) || could_not_run "the planted commit has no name"
# theirs: one commit of the user, and a token of somebody else.
plant_file theirs Somebody notes.txt "At $TOKEN"
# holder: 2 commits. Its submodule is a clone of mine, so it has 8 commits and the same token.
plant holder "$ME" -c protocol.file.allow=always submodule add -q "$WORK/planted/mine" module
plant holder "$ME" commit -q -m "docs: a submodule"
listing "$WORK/planted" >"$WORK/planted-before" || could_not_run "cannot list the files of the trial"
replay "$WORK/planted"
listing "$WORK/planted" >"$WORK/planted-after" || could_not_run "cannot list the files of the trial"
if [ "${#UNREADABLE[@]}" != 0 ]; then
  could_not_run "a repository of the trial cannot be read: ${UNREADABLE[0]}"
elif [ "$READ" != 4 ] || [ "$TOTAL" != 19 ]; then
  could_not_run "the trial has 19 commits of the user in 4 repositories, but $TOTAL in $READ are read"
elif [ "$(printf '%s\n' "${FOUND[@]}" | sort)" != "$(printf '%s\t%s\n' holder/module "$planted:notes.txt:github-pat:1" \
  mine "$planted:notes.txt:github-pat:1")" ]; then
  could_not_run "the planted token is not found in its two places, and only there: ${#FOUND[@]} found"
elif ! cmp -s "$WORK/planted-before" "$WORK/planted-after"; then
  could_not_run "reading the repositories of the trial changes something in them"
fi

before=$(now)
replay "$ROOT"
took=$((($(now) - before + 500) / 1000))
[ "${#FOLDERS[@]}" -gt 0 ] || could_not_run "there is no repository below $ROOT"
echo "$TOTAL commits read, in $READ of the ${#FOLDERS[@]} repositories below $ROOT, in $took seconds."
echo "Repositories without a commit of the user since 1 January 2026: $OTHERS."
[ "$READ" -gt 0 ] || [ "${#UNREADABLE[@]}" -gt 0 ] || could_not_run "no repository below $ROOT has such a commit"
for line in "${UNREADABLE[@]}"; do echo "Not read: $line"; done
# The trial shows that this is not the doing of this script.
for line in "${CHANGED[@]}"; do echo "Changed by something else meanwhile: $line"; done

# COMMIT:PATH:RULE:LINE, where the path may hold colons. A path as gitleaks gives it, with b/ in front, is another one.
declare -A left=()
while read -r count name; do left[$name]=$count; done <<<"$KNOWN"
new=0 known=0
for line in "${FOUND[@]}"; do
  name=${line%%$'\t'*} print=${line#*$'\t'}
  path=${print#*:}
  path=${path%:*}
  key="$name ${path%:*} ${path##*:}"
  if [ "${left[$key]:-0}" -gt 0 ]; then
    left[$key]=$((left[$key] - 1)) known=$((known + 1))
    echo "Known: $name, $print"
  else
    new=$((new + 1))
    echo "New: $name, $print"
  fi
done
if [ "$new" -gt 0 ]; then fail "possible secrets beyond the false alarms known, named above: $new"; fi
[ "${#UNREADABLE[@]}" = 0 ] || could_not_run "repositories that could not be read, named above: ${#UNREADABLE[@]}"
pass "nothing is found beyond the false alarms known, $known of them"
