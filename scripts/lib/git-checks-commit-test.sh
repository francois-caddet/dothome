# shellcheck shell=bash
# shellcheck disable=SC2034 # the variables set here are read by the scripts that source this file
# What the two tests of the checks at commit share, scripts/test-git-checks-commit.sh and scripts/test-git-checks-asked.sh.
# Sourced after common.sh and git-checks-test.sh, with this line:
#   source "$(dirname "$0")/lib/git-checks-commit-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-commit-test.sh"
# Each makes real commits and merges in new repositories.
# - A refused commit must leave HEAD where it was.
# - An accepted commit must be made, and the hooks must print nothing.
# - A check that could not run must print one reason, the one that the case names, and how to go on, and no more.

# editor NAME SCRIPT: sets EDITOR to a program that edits a message with that sed script.
sed_path=$(command -v sed) || could_not_run "sed is not on PATH"
editor() {
  EDITOR=$WORK/editor-$1
  printf '#!%s\nexec %q -i -E %q "$1"\n' "$(gc_index .bash)/bash" "$sed_path" "$2" >"$EDITOR"
  chmod +x "$EDITOR"
}
head_of() {
  local status=0
  g "$1" rev-parse --verify --quiet HEAD || status=$?
  [ "$status" -le 1 ] || could_not_run "git cannot read HEAD"
}
# attempt REPO ARGUMENT...: that git command, a commit or a merge. Sets STATUS, MOVED (whether HEAD changed), and the file
# OUT to all that it prints, without what git itself says when a hook refuses a merge or a reword. For a check that cannot
# run, STATE is begun or reword, see going_on, where the command is not git commit or git merge by itself; and KEPT is what
# opens the message again, at commit-msg.
attempt() {
  local after argument
  CHECKS=$((CHECKS + 1)) STATUS=0 DIRECT=no EVENT=commit AGAIN=${KEPT:-} MOVED=no
  for argument in "${@:2}"; do
    if [ "$argument" = merge ]; then EVENT=merge; fi
  done
  EVENT=${STATE:-$EVENT}
  BEFORE=$(head_of "$1")
  g "$@" </dev/null >"$OUT" 2>&1 || STATUS=$?
  sed -i "/^Not committing merge; use 'git commit' to complete the merge\.\$/d; /^Could not apply [0-9a-f]*\.\.\. /d
    /^You can amend the commit now, with\$/,\$ d" "$OUT" \
    || could_not_run "sed cannot change what git printed"
  after=$(head_of "$1")
  if [ "$BEFORE" != "$after" ]; then MOVED=yes; fi
}
# undo REPO: takes back the commit of attempt, which should have been refused, so that the next check says its own truth.
# What it committed is staged again.
undo() {
  if [ "$MOVED" = no ]; then
    return 0
  elif [ -n "$BEFORE" ]; then
    must "$1" reset -q --soft "$BEFORE" --
  else
    must "$1" update-ref -d HEAD
  fi
}
# accepted WHAT REPO ARGUMENT...: the git command makes a commit, and the hooks print nothing.
accepted() {
  local what=$1
  shift
  attempt "$@"
  if [ "$STATUS" -ne 0 ] || [ "$MOVED" = no ]; then
    said
    bad "$what: the commit was not made (status $STATUS)"
  elif [ -s "$OUT" ]; then
    said
    bad "$what: something was printed"
  fi
}
# cannot WHAT REASON REPO ARGUMENT...: the git command is refused with COULD NOT RUN. REASON: see cannot_said.
cannot() {
  local what=$1 reason=$2
  shift 2
  attempt "$@"
  cannot_said "$what" "$reason"
  if [ "$MOVED" = yes ]; then bad "$what: the commit was made"; fi
  undo "$1"
}
# retried WHAT REPO PLACE EXPECTED [OPTION...]: what OUT gives to open the message again, run in PLACE as git commit with
# these options, commits the message EXPECTED. MENDER is the editor, which must mend the message.
retried() {
  local what=$1 repo=$2 place=$3 expected=$4 line words=() kept
  shift 4
  line=$(awk '/^(git commit )?(--amend )?(--no-verify )?(-v )?-e -F /' "$OUT") || could_not_run "awk cannot read what git printed"
  [ "$(wc -l <<<"$line")" = 1 ] || could_not_run "$what: more than one line has the command"
  # The line is read by the shell, as the user's shell would read it.
  if ! eval "words=(${line#git commit })" 2>/dev/null; then bad "$what: the shell cannot read the command"; return; fi
  if [ "${#words[@]}" = 0 ]; then bad "$what: no line has the command"; return; fi
  attempt "$place" -c core.editor="$MENDER" commit -q "$@" "${words[@]}"
  if [ "$STATUS" -ne 0 ] || [ "$MOVED" = no ]; then said; bad "$what: the command does not commit"; return; fi
  kept=$(g "$repo" log -1 --format=%B)
  if [ "$kept" != "$expected" ]; then bad "$what: the message is not the one that git kept"; fi
}
# merged REPO BRANCH: what git adds to the message of a merge of BRANCH, with merge.log.
merged() { echo "* $2:" && g "$1" log --no-merges --format='  %s' "HEAD..$2" || could_not_run "git log failed"; }
