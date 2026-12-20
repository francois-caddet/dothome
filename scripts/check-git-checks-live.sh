#!/usr/bin/env bash
# The check to run after the switch: do git's hooks really work on this computer, in the shell that you use?
# Usage: check-git-checks-live.sh (no argument). It uses the HOME, the PATH and the environment that it is started with,
# so run it in a new shell, outside a project's development shell: a git from there may be older, and then it runs no hook.
#
# It says one line for each thing checked, then PASS, FAIL or COULD NOT RUN:
# - the git on PATH is 2.54 or later, the first version that runs the hooks of its configuration. With an older one it
#   stops at once, with FAIL;
# - git, with your own HOME and environment, lists dothome-secrets at pre-commit, commit-msg and pre-push,
#   dothome-formatting at pre-commit and dothome-commits at commit-msg, each at the global scope and none of them
#   disabled (git hook list --show-scope);
# - what git reads of these hooks (git config --get-regexp '^hook\.dothome-') is the same with your own HOME and
#   environment as with the HOME of the script, where only ~/.config/git/config of yours is read. When it differs, the
#   hooks are WRONG, and the text names where to look: ~/.gitconfig, /etc/gitconfig and the variables GIT_CONFIG_GLOBAL,
#   GIT_CONFIG_COUNT and the like of this shell. It is what makes the cases below, which run in the HOME of the script, a
#   fair stand-in for a commit of yours;
# - your configuration does not set core.hooksPath, which would turn off the hooks of a repository's own .git/hooks;
# - merge.log is on, and, on a NixOS machine, nix says "chore(flake): update inputs" for commit-lock-file-summary. Where
#   the machine is not NixOS, that line says NOT CHECKED, aloud, and the cases are counted without it;
# - in a throwaway repository, a clean commit and a clean push are accepted; a made-up token is refused at commit, and
#   at push when the commit was made with --no-verify; and the repository asks for formatting and for commits: an
#   unformatted Nix file and a message outside Conventional Commits are refused;
# - a repository's own hook runs, in its .git/hooks and in the folder of its own core.hooksPath.
#
# What is not seen: a setting that depends on the repository, such as an includeIf on a folder, a git that a shell
# function or alias of yours replaces, and a template folder (init.templateDir) with hooks for new repositories.
#
# Harmless by construction. Nothing is written in HOME, no repository of the user is touched, nothing leaves the
# computer. With your own HOME and environment, three things only read: git hook list and git config --get on named keys,
# in a folder that is not yours, and nix config show on a single setting. Everything else runs in a temporary folder,
# with a HOME of its own: there, ~/.config/git/config of the real HOME is a link, ~/.gitconfig is the script's own (a
# name, an address, and no signing, no template folder and no credential helper), the environment is empty but for HOME,
# PATH and a few settings, git has no system configuration and may use no other transport than a local folder
# (GIT_ALLOW_PROTOCOL=file), and the remote of the repositories is a folder of the same temporary folder, with a name of
# its own, so that no setting of yours for another remote applies to it. A case is ok only when that remote got the
# commit, or stayed as it was.
# The token is made up when it runs, written in a file of that folder, and never printed: nothing that git says is shown
# without a check that it holds no token.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
C_VERSION="the git is 2.54 or later"
C_LISTED="git lists the hooks, and they are the same in your own HOME and in the script's"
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
make_workdir
mkdir "$WORK/tmp" "$WORK/home" "$WORK/home/.config" "$WORK/home/.config/git" \
  || could_not_run "cannot make the temporary folders"
TH=$WORK/home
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

# The git of the helper (g, must, past, put, new_repo, said): the git of PATH, with the HOME of the script.
gc_adopt "$GIT" "$TH" "$PATH"
GC_ENV=(LC_ALL=C.UTF-8 GIT_TERMINAL_PROMPT=0 GIT_ALLOW_PROTOCOL=file)
# real ARGUMENT...: what you would run yourself, with your own HOME and environment, in a folder that is no repository of
# yours. Only reads: git hook list, git config --get on named keys, nix config show. Sets STATUS, OUT holds what it
# printed, and ERR what it said as errors and warnings, which change no verdict.
real() {
  STATUS=0
  env -C "$WORK/tmp" LC_ALL=C TMPDIR="$WORK/tmp" "$@" </dev/null >"$OUT" 2>"$ERR" || STATUS=$?
}
# real_failed WHAT: COULD NOT RUN, with the first lines of what the command said.
real_failed() {
  LC_ALL=C sed -n '1,6s/[^ -~]/?/g; 1,6s/^/    /p' "$ERR" >&2
  could_not_run "$1 failed (status $STATUS)"
}
# lg REPO ARGUMENT...: g, with its status in STATUS and what it printed, errors too, in OUT.
lg() { STATUS=0; g "$@" </dev/null >"$OUT" 2>&1 || STATUS=$?; }
# rev REPO ARGUMENT...: a git command that answers with one line, in REV. A failure is COULD NOT RUN, never an answer.
rev() {
  lg "$@"
  if [ "$STATUS" -ne 0 ]; then said >&2; could_not_run "git ${*:2:3} failed in a throwaway repository (status $STATUS)"; fi
  REV=$(<"$OUT")
}
# remote_head NAME: the commit of main in the throwaway remote of a repository, read by its own folder, so that
# safe.bareRepository does not matter.
remote_head() { rev "$WORK" --git-dir="$WORK/repos/$1.remote" rev-parse --verify main; }
# newrepo NAME: a throwaway repository with its own remote, called by a name that nobody else uses; its path is in REPO.
REMOTE=throwaway-remote-of-the-live-check
newrepo() {
  REPO=$(new_repo "$1")
  new_repo "$1.remote" --bare >/dev/null
  must "$REPO" remote add "$REMOTE" "$WORK/repos/$1.remote"
}
# Where the user's configuration file for git is: the one that home-manager installs.
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}/git/config
if [ -e "$CONFIG" ]; then
  ln -s "$(readlink -f "$CONFIG")" "$TH/.config/git/config" || could_not_run "cannot link the configuration file"
fi
cat >"$TH/.gitconfig" <<EOF || could_not_run "cannot write the configuration of the script"
[user]
	name = $GC_NAME
	email = $GC_EMAIL
[commit]
	gpgSign = false
[tag]
	gpgSign = false
[push]
	gpgSign = false
	default = simple
	autoSetupRemote = false
	followTags = false
[init]
	templateDir =
[credential]
	helper =
[core]
	fsmonitor = false
[gc]
	auto = 0
[maintenance]
	auto = false
EOF

# --- the git
version=$("$GIT" --version) || could_not_run "git --version failed"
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

# --- the hooks, as git lists them with your own HOME and environment
newrepo probe
probe=$REPO
missing="" notglobal="" disabled="" listed=()
check_hook() {
  # check_hook EVENT NAME: what git lists for EVENT, and compares.
  local event=$1 name=$2 scope="" line
  real "$GIT" -C "$probe" hook list --show-scope "$event"
  # Status 1 with no line is "no hook for this event"; anything else that is not 0 is a failure of git.
  [ "$STATUS" -le 1 ] || real_failed "git hook list for $event"
  while IFS= read -r line; do
    case $line in
      *$'\t'disabled$'\t'"$name") scope=disabled ;;
      *$'\t'"$name") scope=${line%%$'\t'*} ;;
    esac
  done <"$OUT"
  if [ -z "$scope" ]; then
    missing+="; $name at $event"
    return 0
  fi
  listed+=("$name at $event")
  if [ "$scope" = disabled ]; then
    disabled+="; $name at $event is disabled"
  elif [ "$scope" != global ]; then
    notglobal+="; $name at $event is $scope"
  fi
}
check_hook pre-commit dothome-secrets
check_hook pre-commit dothome-formatting
check_hook commit-msg dothome-secrets
check_hook commit-msg dothome-commits
check_hook pre-push dothome-secrets
# The cases below run in the HOME of the script, with the installed file alone. What your own git reads of these hooks,
# with ~/.gitconfig, /etc/gitconfig and the environment, must be the same. Both are asked in the same folder.
real "$GIT" -C "$probe" config --get-regexp '^hook\.dothome-'
[ "$STATUS" -le 1 ] || real_failed "git config for the hooks"
mv "$OUT" "$WORK/theirs" || could_not_run "cannot keep the settings of the hooks"
lg "$probe" config --get-regexp '^hook\.dothome-'
[ "$STATUS" -le 1 ] || { said >&2; could_not_run "git config for the hooks failed in the script's HOME (status $STATUS)"; }
same=yes
cmp -s "$OUT" "$WORK/theirs" || { [ $? -eq 1 ] || could_not_run "cmp failed"; same=no; }
if [ "$same" = no ]; then
  wrong "$C_LISTED" "another setting changes the hooks, so what the check does here is not what a commit of yours does. Look at ~/.gitconfig, at /etc/gitconfig, and at the variables GIT_CONFIG_GLOBAL, GIT_CONFIG_SYSTEM and GIT_CONFIG_COUNT of this shell. What to do: take the setting out, or turn a check off only for one repository, with git config hook.NAME.enabled false in it"
elif [ -n "$disabled" ]; then
  wrong "$C_LISTED" "${disabled#; }. Disabled hooks run nothing"
elif [ -z "$missing" ]; then
  ok "$C_LISTED"
else
  wrong "$C_LISTED" "git does not list ${missing#; }. The switch may not have been made yet, or this shell was opened before it"
fi
if [ "${#listed[@]}" -eq 0 ]; then
  wrong "$C_GLOBAL" "git lists none of the hooks, so none is global"
elif [ -z "$notglobal" ]; then
  ok "$C_GLOBAL"
else
  wrong "$C_GLOBAL" "${notglobal#; }, not global, so they would not be in every repository"
fi

# --- your own configuration, read for one key
real "$GIT" config --get core.hooksPath
if [ "$STATUS" -eq 1 ]; then
  ok "$C_HOOKSPATH"
elif [ "$STATUS" -eq 0 ]; then
  wrong "$C_HOOKSPATH" "your configuration sets core.hooksPath, so git no longer runs the hooks in a repository's own .git/hooks. Take it out of the configuration"
else
  real_failed "git config for core.hooksPath"
fi
real "$GIT" config --type=bool --get merge.log
if [ "$STATUS" -eq 0 ] && [ "$(<"$OUT")" = true ]; then
  ok "$C_MERGELOG"
elif [ "$STATUS" -le 1 ]; then
  wrong "$C_MERGELOG" "merge.log is not on in your configuration, so a merge message does not list the merged commits"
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
    wrong "$C_NIX" "nix does not say \"chore(flake): update inputs\" for commit-lock-file-summary, so nix flake update --commit-lock-file makes a commit that a repository asking for Conventional Commits refuses. The switch may not have been made yet"
  fi
fi

# --- a repository that asks for everything. A clean commit and a clean push, with the hooks, in one of them.
# seed REPO: the files of the repository that asks for formatting and for commits, staged.
seed() {
  printf 'formatting\ncommits\n' | put "$1" .git-checks
  put "$1" formatted.nix "{ a = 1; }"
}
newrepo clean
repo=$REPO
seed "$repo"
lg "$repo" commit -q -m "docs: ask for the checks"
if [ "$STATUS" -ne 0 ]; then
  wrong "$C_CLEAN" "a clean commit is refused or fails"
  said
else
  lg "$repo" push -q "$REMOTE" main
  if [ "$STATUS" -ne 0 ]; then
    wrong "$C_CLEAN" "a clean push is refused or fails"
    said
  else
    rev "$repo" rev-parse --verify HEAD
    head_after=$REV
    remote_head clean
    if [ "$REV" != "$head_after" ]; then
      wrong "$C_CLEAN" "the clean push was accepted, but the throwaway remote does not hold the commit"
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
  wrong "$C_TOKEN_COMMIT" "a commit that holds a made-up token was accepted"
  said
elif ! no_value "$OUT" "$TOKEN"; then
  wrong "$C_TOKEN_COMMIT" "the refusal shows the token"
elif gc_grep -F -e "COULD NOT RUN" "$OUT"; then
  wrong "$C_TOKEN_COMMIT" "the check could not run, so git refused for that and not for the token"
  said
elif ! gc_grep -F -e "Commit refused:" "$OUT" || ! gc_grep -F -e "possible secret" "$OUT"; then
  wrong "$C_TOKEN_COMMIT" "git refused, but not with the refusal of dothome's secrets check"
  said
else
  rev "$repo" rev-parse --verify HEAD
  if [ "$REV" != "$before" ]; then
    wrong "$C_TOKEN_COMMIT" "git refused, but a commit was made"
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
  wrong "$C_TOKEN_PUSH" "a push of a commit with a made-up token was accepted"
  said
elif ! no_value "$OUT" "$TOKEN"; then
  wrong "$C_TOKEN_PUSH" "the refusal shows the token"
elif gc_grep -F -e "COULD NOT RUN" "$OUT"; then
  wrong "$C_TOKEN_PUSH" "the check could not run, so git refused for that and not for the token"
  said
elif ! gc_grep -F -e "Push refused: 1 possible secret." "$OUT"; then
  wrong "$C_TOKEN_PUSH" "git refused, but not with the refusal of dothome's secrets check"
  said
else
  remote_head asks
  if [ "$REV" != "$remote_before" ]; then
    wrong "$C_TOKEN_PUSH" "git refused, but the throwaway remote changed"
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
  wrong "$C_FORMAT" "a commit of a Nix file that nixfmt would change was accepted"
  said
elif ! gc_grep -F -e "Commit refused: File loose.nix is not formatted." "$OUT"; then
  wrong "$C_FORMAT" "git refused, but not for the formatting of the file"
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
  wrong "$C_MESSAGE" "a message outside Conventional Commits was accepted"
  said
elif ! gc_grep -F -e "The first line must be a type" "$OUT"; then
  wrong "$C_MESSAGE" "git refused, but not for the form of the message"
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
    wrong "$1" "a clean commit is refused or fails in a repository with its own hook"
    said
  elif [ ! -e "$3" ]; then
    wrong "$1" "the hook of the repository did not run"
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
must "$repo" config core.hooksPath "$repo/hooks"
printf 'one\n' >"$repo/own.txt" || could_not_run "cannot write a file"
mark_ran "$C_OWN_PATH" "$repo" "$WORK/ran-path"

# What to do, said once, when something is wrong. The FAIL line puts each case on a line of its own.
for name in "${CASES[@]}"; do
  if [ "${_gc_ended[$name]:-}" = wrong ]; then
    echo "Something is wrong. First open a new shell, outside the development shell of any project, and run this again."
    echo "If it still fails, the switch may not have been made, or a setting of yours changes the hooks: see the lines above."
    break
  fi
done
IFS=$'\n' gc_end "git's hooks work on this computer"
