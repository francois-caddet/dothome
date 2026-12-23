#!/usr/bin/env bash
# First of all, before anything is made: xtrace and verbose off. SHELLOPTS in the environment, or a BASH_ENV, may have
# turned them on, and bash would then print each command, the made-up token with them. Then bash 4.4 or later, tested
# with BASH_VERSION alone, which even a bash without arrays, or another shell, can read without an error.
set +xv
case ${BASH_VERSION:-} in
  '' | [0-3].* | 4.[0-3].*)
    this_shell=${BASH_VERSION:+bash $BASH_VERSION}
    this_shell=${this_shell:-a shell that is not bash}
    echo "COULD NOT RUN: this script needs bash 4.4 or later, and it runs in $this_shell" >&2
    exit 2
    ;;
esac
# The check to run after the switch: do git's hooks really work on this computer, in the shell that you use?
# Usage: check-git-checks-live.sh (no argument). Run it in a new shell, outside a project's development shell: a git from
# there may be older, and then it runs no hook.
#
# It uses the HOME, the PATH and the environment that it is started with, so that a commit that it refuses is a commit
# like yours. It says one line for each thing checked, then PASS, FAIL or COULD NOT RUN:
# - the git on PATH is 2.54 or later, the first version that runs the hooks of its configuration. With an older one it
#   stops at once, with FAIL;
# - git lists dothome-secrets at pre-commit, commit-msg and pre-push, dothome-formatting at pre-commit and
#   dothome-commits at commit-msg, each global. A word between the scope and the name in git hook list means that git does
#   not run that hook, as with hook.NAME.enabled or hook.EVENT.enabled false: the text then says where to look;
# - core.hooksPath is not set, merge.log is on, and, on a NixOS machine, nix says "chore(flake): update inputs" for
#   commit-lock-file-summary (elsewhere that line says NOT CHECKED and is left out of the count);
# - in throwaway repositories: a clean commit and push are accepted; a made-up token is refused at commit, and at push
#   after --no-verify; an unformatted Nix file and a message outside Conventional Commits are refused where the
#   repository asks for them; a repository's own hook runs in .git/hooks and in its own core.hooksPath.
#
# Not seen: a setting that depends on the repository, such as an includeIf on a folder; a shell function that replaces git.
# Started, as at each commit of yours: the hooks of your own configuration for other events, such as post-commit, a filter
# of a global attributes file, and core.alternateRefsCommand.
#
# Harmless by construction. The repositories are in a temporary folder, empty of templates, and git itself must say that
# they are there before anything is written in them. The remote of each has a name of its own, a folder of the same
# temporary folder, and a case is ok only when it got the commit, or stayed as it was. A shell that sets GIT_DIR, or
# another variable that may lead git elsewhere, is COULD NOT RUN, with a command that runs this without it. The
# commands of the cases get settings that keep out signing, fsmonitor, gc, maintenance, credential helpers, an editor, a
# pager, a prompt, the traces of the shell and every transport but a local folder. Nothing touches hook.*,
# core.hooksPath or what the hooks read. Nothing is written in HOME, but a trace that a file of yours sets with
# trace2.eventTarget, as at every commit of yours. The token is made up when it runs, never printed, and nothing that
# git says is shown without a check that it holds no token.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
C_VERSION="the git is 2.54 or later"
C_LISTED="git lists the five hooks and runs them"
C_GLOBAL="the hooks are global"
C_HOOKSPATH="your configuration sets no core.hooksPath"
C_MERGELOG="merge.log is on"
C_NIX="nix says chore(flake): update inputs for a lock file"
C_CLEAN="a clean commit and push are accepted"
C_TOKEN_COMMIT="a made up token is refused at commit"
C_TOKEN_PUSH="a made up token is refused at push"
C_FORMAT="an unformatted Nix file is refused"
C_MESSAGE="a message outside Conventional Commits is refused"
C_OWN_GIT="a repository's own hook runs in .git/hooks"
C_OWN_PATH="a repository's own hook runs in its core.hooksPath"
CASES=("$C_VERSION" "$C_LISTED" "$C_GLOBAL" "$C_HOOKSPATH" "$C_MERGELOG" "$C_NIX" "$C_CLEAN" "$C_TOKEN_COMMIT"
  "$C_TOKEN_PUSH" "$C_FORMAT" "$C_MESSAGE" "$C_OWN_GIT" "$C_OWN_PATH")
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
[ $# -eq 0 ] || could_not_run "usage: check-git-checks-live.sh (no argument)"

[ -n "${HOME:-}" ] && [ -d "$HOME" ] || could_not_run "HOME is not set, or is not a folder"
GIT=$(command -v git) || could_not_run "no git on PATH"
command -v mktemp >/dev/null 2>&1 || could_not_run "no mktemp on PATH"
# Every trace of git that a variable of the shell asks for is off: these, and any other GIT_TRACE variable that is set.
# For the script's own git commands, GIT_TRACE2, GIT_TRACE2_PERF and GIT_TRACE2_EVENT at 0 also turn off a target that a
# file of yours sets, such as trace2.eventTarget. The hooks' own git commands drop these variables and obey such a
# setting, as at every commit of yours.
TRACES_OFF=(GIT_TRACE=0 GIT_TRACE_PACK_ACCESS=0 GIT_TRACE_PACKET=0 GIT_TRACE_PACKFILE=0 GIT_TRACE_PERFORMANCE=0
  GIT_TRACE_REFS=0 GIT_TRACE_SETUP=0 GIT_TRACE_SHALLOW=0 GIT_TRACE_CURL=0 GIT_TRACE_FSMONITOR=0 GIT_TRACE2=0
  GIT_TRACE2_EVENT=0 GIT_TRACE2_PERF=0)
for var in "${!GIT_TRACE@}"; do TRACES_OFF+=("$var=0"); done
# Before anything else, the variables of the environment that start with GIT_. Only those that reach git count, set and
# exported. Those that git rev-parse --local-env-vars names lead git to another repository, or to another file of
# settings (GIT_CONFIG itself too), except the settings (GIT_CONFIG_PARAMETERS and GIT_CONFIG_COUNT, which are part of
# what is checked) and GIT_NO_REPLACE_OBJECTS, which leads nowhere. Of the others, only the names that follow pass, each
# in the manual of git (git, git-config, git-init) or in git-prompt.sh: any other, such as GIT_REFERENCE_BACKEND or
# GIT_NAMESPACE, may lead git elsewhere, and this script does not know. Each of them is COULD NOT RUN, all named at
# once, with the command that runs this without them.
local_vars=$(env LANGUAGE=en "${TRACES_OFF[@]}" "$GIT" rev-parse --local-env-vars) \
  || could_not_run "git cannot read your configuration, or cannot run: see the line above (git rev-parse --local-env-vars failed)"
# not_exported NAME: bash says that NAME is unset, or set but not exported, so that git does not get it. A failure of
# the test is never a yes: a bash without ${NAME@a} (new in bash 4.4) stops the script there, in COULD NOT RUN, and any
# other failure makes the variable count.
not_exported() { [ "${!1+set}" != set ] || [[ ${!1@a} != *x* ]]; }
# list_git_vars: puts in git_vars the names of the variables that start with GIT_ and that git gets, set and exported,
# from bash's own list of names, "${!GIT_@}": no command makes it, so none can fail unseen there (compgen, which the
# plain bash of nixpkgs does not have, did).
list_git_vars() {
  git_vars=()
  local var
  for var in "${!GIT_@}"; do
    if ! not_exported "$var"; then git_vars+=("$var"); fi
  done
}
# The list is trusted only once it has been seen to work in this bash: in a subshell, with one variable set and exported
# for the test and one set without export, it must name the first and not the second.
probe_status=0
(
  GIT_LIVE_CHECK_PROBE_EXPORTED=1 GIT_LIVE_CHECK_PROBE_UNEXPORTED=1
  export GIT_LIVE_CHECK_PROBE_EXPORTED
  export -n GIT_LIVE_CHECK_PROBE_UNEXPORTED
  list_git_vars
  case " ${git_vars[*]} " in *" GIT_LIVE_CHECK_PROBE_EXPORTED "*) ;; *) exit 3 ;; esac
  case " ${git_vars[*]} " in *" GIT_LIVE_CHECK_PROBE_UNEXPORTED "*) exit 4 ;; esac
) || probe_status=$?
case $probe_status in
  0) ;;
  3)
    could_not_run "the list of git variables does not work in this bash: it did not name" \
      "GIT_LIVE_CHECK_PROBE_EXPORTED, which this script set and exported to test it"
    ;;
  4)
    could_not_run "the list of git variables does not work in this bash: it named" \
      "GIT_LIVE_CHECK_PROBE_UNEXPORTED, which this script set without export to test it"
    ;;
  *) could_not_run "the test of the list of git variables failed (status $probe_status)" ;;
esac
list_git_vars
elsewhere=() unknown=()
for var in $local_vars; do
  case $var in GIT_CONFIG_PARAMETERS | GIT_CONFIG_COUNT | GIT_NO_REPLACE_OBJECTS) continue ;; esac
  if ! not_exported "$var"; then elsewhere+=("$var"); fi
done
for var in "${git_vars[@]}"; do
  # Those of git rev-parse --local-env-vars are seen above.
  case $'\n'$local_vars$'\n' in *$'\n'"$var"$'\n'*) continue ;; esac
  case $var in
    GIT_CONFIG_COUNT | GIT_CONFIG_KEY_[0-9]* | GIT_CONFIG_VALUE_[0-9]* | GIT_CONFIG_PARAMETERS) ;;
    GIT_CONFIG_GLOBAL | GIT_CONFIG_SYSTEM | GIT_CONFIG_NOSYSTEM) ;;
    GIT_ALLOW_PROTOCOL | GIT_TERMINAL_PROMPT | GIT_EDITOR | GIT_SEQUENCE_EDITOR | GIT_ASKPASS | GIT_PAGER | GIT_TRACE*) ;;
    GIT_AUTHOR_NAME | GIT_AUTHOR_EMAIL | GIT_AUTHOR_DATE | GIT_COMMITTER_NAME | GIT_COMMITTER_EMAIL | GIT_COMMITTER_DATE) ;;
    GIT_SSH | GIT_SSH_COMMAND | GIT_SSH_VARIANT | GIT_EXTERNAL_DIFF | GIT_TEMPLATE_DIR | GIT_NO_REPLACE_OBJECTS | GIT_PS1_*) ;;
    GIT_*) unknown+=("$var") ;;
  esac
done
if [ "${#elsewhere[@]}" -gt 0 ] || [ "${#unknown[@]}" -gt 0 ]; then
  found="" without="" it="it is"
  for var in "${elsewhere[@]}"; do
    found+="$var is set in this shell, and leads git to another repository. "
    without+=" -u $var"
  done
  for var in "${unknown[@]}"; do
    found+="$var is set in this shell, and this script does not know whether it leads git elsewhere. "
    without+=" -u $var"
  done
  if [ $((${#elsewhere[@]} + ${#unknown[@]})) -gt 1 ]; then it="one of them is"; fi
  # A file of yours may set one in every shell: the command runs this script, by the path it was started by, without
  # them.
  printf -v started %q "$0"
  could_not_run "${found}Open a new shell. If $it set there too, run: env$without $started"
fi
make_workdir
mkdir "$WORK/tmp" "$WORK/repos" || could_not_run "cannot make the temporary folders"
REAL_WORK=$(readlink -f "$WORK") || could_not_run "cannot find the temporary folder"
OUT=$WORK/out
ERR=$WORK/err
# The made-up values that no output may show.
VALUES=()
# What this script cannot check here: not a case, and said aloud.
if [ ! -e /etc/NIXOS ]; then
  echo "NOT CHECKED: $C_NIX. This is not a NixOS machine, where nixos.nix sets the message of nix for a lock file."
  kept=()
  for name in "${CASES[@]}"; do
    if [ "$name" != "$C_NIX" ]; then kept+=("$name"); fi
  done
  CASES=("${kept[@]}")
fi

# The helper's git (must, put, past, said) is this git, with the user's own HOME, PATH and environment.
gc_adopt "$GIT" "$HOME" "$PATH"
# What can start a program or leave this computer, kept out of the commands of the cases. It names no hook.*, no
# core.hooksPath and nothing that the hooks read.
CASE_SETTINGS=(-c commit.gpgSign=false -c tag.gpgSign=false -c push.gpgSign=false -c core.fsmonitor=false -c gc.auto=0
  -c maintenance.auto=false -c credential.helper= -c core.askPass=true -c core.editor=true -c core.pager=cat
  -c init.templateDir= -c core.excludesFile= -c push.default=simple -c push.autoSetupRemote=false -c push.followTags=false
  -c "user.name=$GC_NAME" -c "user.email=$GC_EMAIL")
# g REPO ARGUMENT...: git in REPO, a folder of the temporary folder, with the user's environment and these settings. It
# replaces the helper's g, which empties the environment. No step depends on a cd.
g() {
  local repo=$1
  shift
  case $repo in
    "$WORK" | "$WORK"/*) ;;
    *) could_not_run "a git command was asked for a folder outside the temporary folder: $repo" ;;
  esac
  env LANGUAGE=en TMPDIR="$WORK/hooks-tmp" GIT_ALLOW_PROTOCOL=file GIT_TERMINAL_PROMPT=0 GIT_EDITOR=true GIT_SEQUENCE_EDITOR=true \
    GIT_ASKPASS=true GIT_PAGER=cat "${TRACES_OFF[@]}" "$GC_GIT" --no-pager -C "$repo" "${CASE_SETTINGS[@]}" "$@"
}
# real ARGUMENT...: what you would run yourself, with your own environment, in a folder that is no repository of yours.
# Only reads: git hook list, git config --get, nix config show. Sets STATUS, OUT holds what it printed, and ERR what it
# said as errors and warnings, which change no verdict.
real() {
  STATUS=0
  env -C "$WORK/tmp" LC_ALL=C TMPDIR="$WORK/tmp" "${TRACES_OFF[@]}" "$@" </dev/null >"$OUT" 2>"$ERR" || STATUS=$?
}
# real_failed WHAT: COULD NOT RUN, with the first lines of what the command said.
real_failed_text() { LC_ALL=C sed -n '1,6s/[^ -~]/?/g; 1,6s/^/    /p' "$ERR" >&2; }
real_failed() {
  real_failed_text
  could_not_run "$1 failed (status $STATUS)"
}
# not_so CASE REASON: the case is not so. The fault first, then what should be: "WRONG: REASON. It should be: CASE."
not_so() {
  local reason=${2%.}
  wrong "$1" "$2" >/dev/null
  echo "WRONG: $reason. It should be: $1."
}
# lg REPO ARGUMENT...: g, with its status in STATUS and what it printed, errors too, in OUT.
lg() { STATUS=0; g "$@" </dev/null >"$OUT" 2>&1 || STATUS=$?; }
# rev REPO ARGUMENT...: a git command that answers with one line, in REV. A failure is COULD NOT RUN, never an answer.
rev() {
  STATUS=0
  g "$@" </dev/null >"$OUT" 2>"$ERR" || STATUS=$?
  if [ "$STATUS" -ne 0 ]; then
    if [ "${#VALUES[@]}" -gt 0 ] && ! no_value "$ERR" "${VALUES[@]}"; then echo "    (what git printed holds a made-up value)" >&2; else real_failed_text; fi
    could_not_run "git ${*:2:3} failed in a throwaway repository (status $STATUS)"
  fi
  REV=$(<"$OUT")
}
# remote_head NAME: the commit of main in the throwaway remote of a repository, read by its own folder, so that
# safe.bareRepository does not matter.
remote_head() { rev "$WORK" --git-dir="$WORK/repos/$1.remote" rev-parse --verify main; }
# makerepo NAME [OPTION...]: an empty repository with no template, in the temporary folder. Before anything is written in
# it, git itself must say that its git folder, and its top folder if it has one, are there.
makerepo() {
  local dir=$WORK/repos/$1
  mkdir "$dir" || could_not_run "cannot make the folder of the repository $1"
  lg "$dir" init -q -b main --template= "${@:2}"
  if [ "$STATUS" -ne 0 ]; then said >&2; could_not_run "git init failed for the throwaway repository $1 (status $STATUS)"; fi
  # A bare repository is named by its folder: safe.bareRepository may refuse to find it.
  if [ "${2:-}" = --bare ]; then rev "$WORK" --git-dir="$dir" rev-parse --absolute-git-dir; else rev "$dir" rev-parse --absolute-git-dir; fi
  if [ "$REV" != "$REAL_WORK/repos/$1/.git" ] && [ "$REV" != "$REAL_WORK/repos/$1" ]; then
    could_not_run "git does not say that the repository $1 is where it was made: $REV"
  fi
  if [ "${2:-}" != --bare ]; then
    rev "$dir" rev-parse --show-toplevel
    [ "$REV" = "$REAL_WORK/repos/$1" ] || could_not_run "git does not say that the top folder of the repository $1 is where it was made: $REV"
  fi
}
# newrepo NAME: a repository with a remote of its own name, which nobody else uses; its path is in REPO.
REMOTE=throwaway-remote-of-the-live-check
newrepo() {
  makerepo "$1"
  makerepo "$1.remote" --bare
  REPO=$WORK/repos/$1
  must "$REPO" remote add "$REMOTE" "$WORK/repos/$1.remote"
}

# --- the git
version=$(env LANGUAGE=en "${TRACES_OFF[@]}" "$GIT" --version) || could_not_run "git --version failed"
number=${version#git version }
if [[ $number =~ ^([0-9]+)\.([0-9]+) ]]; then
  major=${BASH_REMATCH[1]} minor=${BASH_REMATCH[2]}
else
  could_not_run "cannot read the version of git from: $version"
fi
if [ "$major" -gt 2 ] || { [ "$major" -eq 2 ] && [ "$minor" -ge 54 ]; }; then
  ok "$C_VERSION"
else
  # Nothing after this can be true of such a git: it knows no git hook list and runs no hook of the configuration.
  fail "the git on PATH ($GIT) is $number, older than 2.54: it runs no hook of the configuration and says nothing. Nothing else is checked. A shell opened before the switch, or the development shell of a project, may bring it. What to do: open a new shell outside any project's shell, and run this again"
fi

# --- the hooks, as git lists them
newrepo probe
probe=$REPO
missing="" notglobal="" off="" listed=()
check_hook() {
  # check_hook EVENT NAME: what git lists for EVENT, and compares.
  local event=$1 name=$2 scope="" line rest word=""
  real "$GIT" -C "$probe" hook list --show-scope "$event"
  # Status 1 with no line is "no hook for this event"; anything else that is not 0 is a failure of git.
  [ "$STATUS" -le 1 ] || real_failed "git hook list for $event"
  while IFS= read -r line; do
    case $line in
      # A word between the scope and the name: git does not run the hook (disabled, event-disabled, and any other).
      *$'\t'*$'\t'"$name")
        scope=${line%%$'\t'*}
        rest=${line#*$'\t'}
        word=${rest%%$'\t'*}
        ;;
      *$'\t'"$name") scope=${line%%$'\t'*} ;;
    esac
  done <"$OUT"
  if [ -z "$scope" ]; then
    missing+="; $name at $event"
    return 0
  fi
  listed+=("$name at $event")
  if [ -n "$word" ]; then
    off+="; $name at $event, which git lists as $word"
  elif [ "$scope" != global ]; then
    notglobal+="; $name at $event is $scope"
  fi
}
check_hook pre-commit dothome-secrets
check_hook pre-commit dothome-formatting
check_hook commit-msg dothome-secrets
check_hook commit-msg dothome-commits
check_hook pre-push dothome-secrets
if [ -n "$off" ]; then
  not_so "$C_LISTED" "git does not run ${off#; }. Look at hook.NAME.enabled and hook.EVENT.enabled in ~/.gitconfig, in /etc/gitconfig, in the installed file, and in the variables GIT_CONFIG_GLOBAL, GIT_CONFIG_SYSTEM and GIT_CONFIG_COUNT of this shell"
elif [ -z "$missing" ]; then
  ok "$C_LISTED"
else
  not_so "$C_LISTED" "git does not list ${missing#; }. The switch may not have been made yet, or this shell was opened before it"
fi
if [ "${#listed[@]}" -eq 0 ]; then
  not_so "$C_GLOBAL" "git lists none of the hooks, so none is global"
elif [ -z "$notglobal" ]; then
  ok "$C_GLOBAL"
else
  not_so "$C_GLOBAL" "${notglobal#; }, not global, so they would not be in every repository"
fi

# --- your own configuration, read for one key
real "$GIT" config --get core.hooksPath
if [ "$STATUS" -eq 1 ]; then
  ok "$C_HOOKSPATH"
elif [ "$STATUS" -eq 0 ]; then
  not_so "$C_HOOKSPATH" "your configuration sets core.hooksPath, so git no longer runs the hooks in a repository's own .git/hooks. Take it out of the configuration"
else
  real_failed "git config for core.hooksPath"
fi
real "$GIT" config --type=bool --get merge.log
if [ "$STATUS" -eq 0 ] && [ "$(<"$OUT")" = true ]; then
  ok "$C_MERGELOG"
elif [ "$STATUS" -le 1 ]; then
  not_so "$C_MERGELOG" "merge.log is not on in your configuration, so a merge message does not list the merged commits"
else
  real_failed "git config for merge.log"
fi
if [ -e /etc/NIXOS ]; then
  command -v nix >/dev/null 2>&1 || could_not_run "this is NixOS, but there is no nix on PATH"
  real nix config show commit-lock-file-summary
  [ "$STATUS" -eq 0 ] || real_failed "nix config show"
  if [ "$(<"$OUT")" = "chore(flake): update inputs" ]; then
    ok "$C_NIX"
  else
    not_so "$C_NIX" "nix does not say \"chore(flake): update inputs\" for commit-lock-file-summary, so nix flake update --commit-lock-file makes a commit that a repository asking for Conventional Commits refuses. The switch may not have been made yet"
  fi
fi

# --- a repository that asks for everything. A clean commit and a clean push, with the hooks, in one of them.
# seed REPO: the files of the repository that asks for formatting and for commits, staged.
seed() {
  put "$1" .git-checks $'formatting\ncommits'
  put "$1" formatted.nix "{ a = 1; }"
}
newrepo clean
repo=$REPO
seed "$repo"
lg "$repo" commit -q -m "docs: ask for the checks"
if [ "$STATUS" -ne 0 ]; then
  not_so "$C_CLEAN" "a clean commit is refused or fails"
  said
else
  lg "$repo" push -q "$REMOTE" main
  if [ "$STATUS" -ne 0 ]; then
    not_so "$C_CLEAN" "a clean push is refused or fails"
    said
  else
    rev "$repo" rev-parse --verify HEAD
    head_after=$REV
    remote_head clean
    if [ "$REV" != "$head_after" ]; then
      not_so "$C_CLEAN" "the clean push was accepted, but the throwaway remote does not hold the commit"
    else
      ok "$C_CLEAN"
    fi
  fi
fi

# The repository for the faults starts from a commit made without the hooks, whatever the cases before found.
newrepo asks
repo=$REPO
seed "$repo"
past "$repo"
must "$repo" push -q --no-verify "$REMOTE" main

# A made-up token, refused at commit.
TOKEN=$(fake_token)
VALUES+=("$TOKEN")
printf 'github_token = "%s"\n' "$TOKEN" >"$repo/config.txt" || could_not_run "cannot write a file"
must "$repo" add -- config.txt
rev "$repo" rev-parse --verify HEAD
before=$REV
lg "$repo" commit -q -m "feat: add a setting"
status_commit=$STATUS
# A commit that was accepted is taken back, so that the next case starts from the same place.
if [ "$status_commit" -eq 0 ]; then must "$repo" reset -q --soft HEAD^; fi
if [ "$status_commit" -eq 0 ]; then
  not_so "$C_TOKEN_COMMIT" "a commit that holds a made-up token was accepted"
  said
elif ! no_value "$OUT" "$TOKEN"; then
  not_so "$C_TOKEN_COMMIT" "the refusal shows the token"
elif gc_grep -F -e "COULD NOT RUN" "$OUT"; then
  not_so "$C_TOKEN_COMMIT" "the check could not run, so git refused for that and not for the token"
  said
elif ! gc_grep -F -e "Commit refused:" "$OUT" || ! gc_grep -F -e "possible secret" "$OUT"; then
  not_so "$C_TOKEN_COMMIT" "git refused, but not with the refusal of dothome's secrets check"
  said
else
  rev "$repo" rev-parse --verify HEAD
  if [ "$REV" != "$before" ]; then
    not_so "$C_TOKEN_COMMIT" "git refused, but a commit was made"
  else
    ok "$C_TOKEN_COMMIT"
  fi
fi

# The same token, refused at push after --no-verify.
must "$repo" commit -q --no-verify -m "feat: add a setting"
remote_head asks
remote_before=$REV
lg "$repo" push -q "$REMOTE" main
if [ "$STATUS" -eq 0 ]; then
  not_so "$C_TOKEN_PUSH" "a push of a commit with a made-up token was accepted"
  said
elif ! no_value "$OUT" "$TOKEN"; then
  not_so "$C_TOKEN_PUSH" "the refusal shows the token"
elif gc_grep -F -e "COULD NOT RUN" "$OUT"; then
  not_so "$C_TOKEN_PUSH" "the check could not run, so git refused for that and not for the token"
  said
elif ! gc_grep -F -e "Push refused: 1 possible secret." "$OUT"; then
  not_so "$C_TOKEN_PUSH" "git refused, but not with the refusal of dothome's secrets check"
  said
else
  remote_head asks
  if [ "$REV" != "$remote_before" ]; then
    not_so "$C_TOKEN_PUSH" "git refused, but the throwaway remote changed"
  else
    ok "$C_TOKEN_PUSH"
  fi
fi
must "$repo" reset -q --hard HEAD^

# The two things that the repository asks for.
printf '{a=1;}\n' >"$repo/loose.nix" || could_not_run "cannot write a file"
must "$repo" add -- loose.nix
lg "$repo" commit -q -m "feat: add a file"
accepted=$STATUS
if [ "$STATUS" -eq 0 ]; then
  not_so "$C_FORMAT" "a commit of a Nix file that nixfmt would change was accepted"
  said
elif ! gc_grep -F -e "Commit refused: File loose.nix is not formatted." "$OUT"; then
  not_so "$C_FORMAT" "git refused, but not for the formatting of the file"
  said
else
  ok "$C_FORMAT"
fi
if [ "$accepted" -eq 0 ]; then must "$repo" reset -q --soft HEAD^; fi
must "$repo" reset -q
rm -f -- "$repo/loose.nix" || could_not_run "cannot remove a file"
printf 'A change.\n' >"$repo/notes.txt" || could_not_run "cannot write a file"
must "$repo" add -- notes.txt
lg "$repo" commit -q -m "fixed some things"
if [ "$STATUS" -eq 0 ]; then
  not_so "$C_MESSAGE" "a message outside Conventional Commits was accepted"
  said
elif ! gc_grep -F -e "The first line must be a type" "$OUT"; then
  not_so "$C_MESSAGE" "git refused, but not for the form of the message"
  said
else
  ok "$C_MESSAGE"
fi

# A repository's own hook, in the two places where git looks for it.
# own_hook FILE MARK: the hook FILE, which writes MARK.
own_hook() {
  printf '#!/usr/bin/env bash\ntouch %q\n' "$2" >"$1" || could_not_run "cannot write a hook"
  chmod +x "$1" || could_not_run "cannot make a hook executable"
}
# mark_ran CASE REPO MARK: a clean commit in REPO makes MARK, and is accepted.
mark_ran() {
  must "$2" add -- own.txt
  lg "$2" commit -q -m "docs: a change"
  if [ "$STATUS" -ne 0 ]; then
    not_so "$1" "a clean commit is refused or fails in a repository with its own hook"
    said
  elif [ ! -e "$3" ]; then
    not_so "$1" "the hook of the repository did not run"
  else
    ok "$1"
  fi
}
newrepo own-git
repo=$REPO
# The empty template folder leaves .git/hooks out.
mkdir -p "$repo/.git/hooks" || could_not_run "cannot make a folder"
own_hook "$repo/.git/hooks/pre-commit" "$WORK/ran-git"
printf 'one\n' >"$repo/own.txt" || could_not_run "cannot write a file"
mark_ran "$C_OWN_GIT" "$repo" "$WORK/ran-git"
newrepo own-path
repo=$REPO
mkdir "$repo/hooks" || could_not_run "cannot make a folder"
own_hook "$repo/hooks/pre-commit" "$WORK/ran-path"
must "$repo" config --file "$repo/.git/config" core.hooksPath "$repo/hooks"
printf 'one\n' >"$repo/own.txt" || could_not_run "cannot write a file"
mark_ran "$C_OWN_PATH" "$repo" "$WORK/ran-path"

# What to do, said once, when something is wrong. The last line says what is not so, so that heard alone it is no good news.
names="" count=0
for name in "${CASES[@]}"; do
  if [ -z "${_gc_ended[$name]+set}" ]; then wrong "$name" "the case did not run"; fi
  if [ "${_gc_ended[$name]}" = wrong ]; then
    count=$((count + 1))
    names+="${names:+; }$name"
  fi
done
if [ "$count" -gt 0 ]; then
  echo "Something is wrong. First open a new shell, outside the development shell of any project, and run this again."
  echo "If it still fails, the switch may not have been made, or a setting of yours changes the hooks: see the lines above."
  fail "$count of ${#CASES[@]} are not so: $names"
fi
pass "git's hooks work on this computer (${#CASES[@]} cases)"
