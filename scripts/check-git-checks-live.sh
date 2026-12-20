#!/usr/bin/env bash
# The check to run after the switch: do git's hooks really work on this computer, in the shell that you use?
# Usage: check-git-checks-live.sh (no argument). It uses the HOME and the PATH that it is started with, so run it in a
# new shell, outside a project's development shell: a git from there may be older, and then it runs no hook.
#
# It says one line for each thing checked, then PASS, FAIL or COULD NOT RUN:
# - the git on PATH is 2.54 or later, the first version that runs the hooks of its configuration;
# - the configuration lists dothome-secrets at pre-commit, commit-msg and pre-push, dothome-formatting at pre-commit and
#   dothome-commits at commit-msg, all of them at the global scope (git hook list --show-scope);
# - the configuration does not set core.hooksPath, which would turn off the hooks of a repository's own .git/hooks;
# - merge.log is on, and, on a NixOS machine, nix says "chore(flake): update inputs" for commit-lock-file-summary. Where
#   the machine is not NixOS, that line says NOT CHECKED, aloud, and the verdict is not changed by it;
# - in a throwaway repository, a clean commit and a clean push are accepted; a made-up token is refused at commit, and
#   at push when the commit was made with --no-verify; and the repository asks for formatting and for commits: an
#   unformatted Nix file and a message outside Conventional Commits are refused;
# - a repository's own hook runs, in its .git/hooks and in the folder of its own core.hooksPath.
#
# Harmless by construction. Nothing is written in HOME, no repository of the user is touched, nothing leaves the
# computer. Two things use the real HOME, and only read it: git config --get on a single key (merge.log and
# core.hooksPath), and nix config show on a single setting. Everything else runs in a temporary folder, with a HOME of
# its own: there, ~/.config/git/config of the real HOME is a link, ~/.gitconfig is the script's own (a name, an address,
# and no signing, no template folder and no credential helper), the environment is empty but for HOME, PATH and a few
# settings, git has no system configuration, and the remote of the repositories is a folder of the same temporary folder.
# The token is made up when it runs, written in a file of that folder, and never printed: the script checks that no
# output holds it. Nothing reads the real ~/.gitconfig, which only the two single-key reads see.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
CASES=(
  git-is-2.54-or-later
  hooks-are-listed
  hooks-are-global
  no-hooks-path-in-the-configuration
  merge-log-is-on
  nix-lock-file-message
  clean-commit-and-push-are-accepted
  a-token-is-refused-at-commit
  a-token-is-refused-at-push
  an-unformatted-nix-file-is-refused
  a-message-outside-conventional-commits-is-refused
  a-repository-hook-runs-in-git-hooks
  a-repository-hook-runs-in-its-hooks-path
)
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
[ $# -eq 0 ] || could_not_run "usage: check-git-checks-live.sh (no argument)"

[ -n "${HOME:-}" ] && [ -d "$HOME" ] || could_not_run "HOME is not set, or is not a folder"
GIT=$(command -v git) || could_not_run "no git on PATH"
command -v mktemp >/dev/null 2>&1 || could_not_run "no mktemp on PATH"
make_workdir
mkdir "$WORK/tmp" "$WORK/repos" "$WORK/home" "$WORK/home/.config" "$WORK/home/.config/git" \
  || could_not_run "cannot make the temporary folders"
TH=$WORK/home
OUT=$WORK/out
NOT_CHECKED=0
# The made-up values that no output may show.
VALUES=()

# real ARGUMENT...: reads the real HOME. Used for two kinds of command only: git config --get KEY, nix config show KEY.
# Not in a repository, so that only the user's own configuration counts. Sets STATUS, and OUT holds what it printed.
real() {
  STATUS=0
  env -i -C "$WORK/tmp" HOME="$HOME" PATH="$PATH" ${XDG_CONFIG_HOME:+XDG_CONFIG_HOME="$XDG_CONFIG_HOME"} \
    LC_ALL=C TMPDIR="$WORK/tmp" "$@" </dev/null >"$OUT" 2>&1 || STATUS=$?
}
# lg REPO ARGUMENT...: git in REPO with the HOME of the script, and an empty environment but for PATH and a few settings.
# Sets STATUS, and OUT holds what it printed. Hooks never get a terminal.
lg() {
  local repo=$1
  shift
  STATUS=0
  env -i HOME="$TH" PATH="$PATH" GIT_CONFIG_NOSYSTEM=1 TMPDIR="$WORK/tmp" LC_ALL=C.UTF-8 GIT_TERMINAL_PROMPT=0 \
    "$GIT" -C "$repo" "$@" </dev/null >"$OUT" 2>&1 || STATUS=$?
}
# lgx REPO ARGUMENT...: lg for what only prepares a case: a failure is COULD NOT RUN.
lgx() {
  lg "$@"
  if [ "$STATUS" -ne 0 ]; then
    LC_ALL=C sed -n '1,8s/[^ -~]/?/g; 1,8s/^/    /p' "$OUT" >&2
    could_not_run "git ${*:2:2} failed in a throwaway repository, with status $STATUS"
  fi
}
# shown REASON: for a case that went wrong, the first lines of OUT, unless the token is in them.
shown() {
  if [ "${#VALUES[@]}" -gt 0 ] && ! no_value "$OUT" "${VALUES[@]}"; then
    echo "    (what git printed holds the made-up token, so it is not shown)"
    return 0
  fi
  LC_ALL=C sed -n '1,8s/[^ -~]/?/g; 1,8s/^/    /p' "$OUT"
}
# newrepo NAME: a throwaway repository with its own remote; its path is in REPO. Not in a subshell, so that a failure of
# git there ends the script.
newrepo() {
  local repo=$WORK/repos/$1
  mkdir "$repo" "$WORK/repos/$1.remote" || could_not_run "cannot make the repository $1"
  lgx "$repo" init -q -b main
  lgx "$WORK/repos/$1.remote" init -q --bare -b main
  lgx "$repo" remote add origin "$WORK/repos/$1.remote"
  REPO=$repo
}
# Where the user's configuration file for git is: the one that home-manager installs.
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}/git/config
if [ -e "$CONFIG" ]; then
  ln -s "$(readlink -f "$CONFIG")" "$TH/.config/git/config" || could_not_run "cannot link the configuration file"
  # A rewrite of an address would send a push elsewhere than to the folder of the script.
  status=0
  "$GIT" config --file "$TH/.config/git/config" --get-regexp '^(url\.|include)' \
    >"$WORK/risky" 2>&1 || status=$?
  [ "$status" -le 1 ] || could_not_run "git cannot read $CONFIG (status $status)"
  if [ "$status" -eq 0 ] && gc_grep -e '^url\.' -e '^include' "$WORK/risky"; then
    could_not_run "$CONFIG rewrites addresses or includes another file, so a throwaway push could leave this computer"
  fi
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
  ok git-is-2.54-or-later
else
  wrong git-is-2.54-or-later "the git on PATH ($GIT) is $number, older than 2.54: it runs no hook of the configuration and says nothing. A shell opened before the switch, or the development shell of a project, may bring it: open a new shell outside any project's shell"
fi

# --- the hooks, as the configuration declares them
newrepo probe; probe=$REPO
missing="" notglobal="" listed=()
check_hook() {
  # check_hook EVENT NAME: lists what git says for EVENT, and compares.
  local event=$1 name=$2 scope="" line
  lg "$probe" hook list --show-scope "$event"
  # Status 1 with no line is "no hook for this event"; anything else that is not 0 is a failure of git.
  [ "$STATUS" -le 1 ] || { shown; could_not_run "git hook list failed for $event (status $STATUS)"; }
  # stderr is in OUT too: the warning of git for an event without a hook has no tab.
  while IFS= read -r line; do
    case $line in
      *$'\t'"$name") scope=${line%%$'\t'*} ;;
    esac
  done <"$OUT"
  if [ -z "$scope" ]; then
    missing+="; $name at $event"
  else
    listed+=("$name at $event")
  fi
  if [ -n "$scope" ] && [ "$scope" != global ]; then
    notglobal+="; $name at $event is $scope"
  fi
}
check_hook pre-commit dothome-secrets
check_hook pre-commit dothome-formatting
check_hook commit-msg dothome-secrets
check_hook commit-msg dothome-commits
check_hook pre-push dothome-secrets
if [ -z "$missing" ]; then
  ok hooks-are-listed
else
  wrong hooks-are-listed "git does not list ${missing#; }. The switch may not have been made yet, or this shell was opened before it, or its git is older than 2.54"
fi
if [ "${#listed[@]}" -eq 0 ]; then
  wrong hooks-are-global "git lists none of the hooks, so none is global"
elif [ -z "$notglobal" ]; then
  ok hooks-are-global
else
  wrong hooks-are-global "${notglobal#; }, not global, so they would not be in every repository"
fi

# --- the user's own configuration, read for one key
real "$GIT" config --get core.hooksPath
if [ "$STATUS" -eq 1 ]; then
  ok no-hooks-path-in-the-configuration
elif [ "$STATUS" -eq 0 ]; then
  wrong no-hooks-path-in-the-configuration "your configuration sets core.hooksPath, so git no longer runs the hooks in a repository's own .git/hooks. Take it out of the configuration"
else
  could_not_run "git config failed on core.hooksPath (status $STATUS)"
fi
real "$GIT" config --type=bool --get merge.log
if [ "$STATUS" -eq 0 ] && [ "$(<"$OUT")" = true ]; then
  ok merge-log-is-on
elif [ "$STATUS" -le 1 ]; then
  wrong merge-log-is-on "merge.log is not on in your configuration, so a merge message does not list the merged commits"
else
  could_not_run "git config failed on merge.log (status $STATUS)"
fi
if [ -e /etc/NIXOS ]; then
  command -v nix >/dev/null 2>&1 || could_not_run "this is NixOS, but there is no nix on PATH"
  real nix config show commit-lock-file-summary
  [ "$STATUS" -eq 0 ] || { shown; could_not_run "nix config show failed (status $STATUS)"; }
  if [ "$(<"$OUT")" = "chore(flake): update inputs" ]; then
    ok nix-lock-file-message
  else
    wrong nix-lock-file-message "nix does not say \"chore(flake): update inputs\" for commit-lock-file-summary, so nix flake update --commit-lock-file makes a commit that a repository asking for Conventional Commits refuses. The switch may not have been made yet"
  fi
else
  echo "NOT CHECKED: nix-lock-file-message: this is not a NixOS machine, where nixos.nix sets the message of nix for a lock file"
  NOT_CHECKED=1
  _gc_ended["nix-lock-file-message"]=ok
fi

# --- a repository that asks for everything. A clean commit and a clean push, with the hooks, in one of them.
# seed REPO: the files of the repository that asks for formatting and for commits, staged.
seed() {
  printf 'formatting\ncommits\n' >"$1/.git-checks" || could_not_run "cannot write .git-checks"
  printf '{ a = 1; }\n' >"$1/formatted.nix" || could_not_run "cannot write a file"
  lgx "$1" add -- .git-checks formatted.nix
}
newrepo clean; repo=$REPO
seed "$repo"
lg "$repo" commit -q -m "docs: ask for the checks"
status_commit=$STATUS
if [ "$status_commit" -ne 0 ]; then
  wrong clean-commit-and-push-are-accepted "a clean commit is refused or fails"
  shown
else
  lg "$repo" push -q origin main
  if [ "$STATUS" -ne 0 ]; then
    wrong clean-commit-and-push-are-accepted "a clean push is refused or fails"
    shown
  else
    lg "$repo" rev-parse --verify -q HEAD
    head_after=$(<"$OUT")
    lg "$WORK/repos/clean.remote" rev-parse --verify -q main
    if [ "$STATUS" -ne 0 ] || [ "$(<"$OUT")" != "$head_after" ]; then
      wrong clean-commit-and-push-are-accepted "the clean push was accepted, but the remote does not hold the commit"
    else
      ok clean-commit-and-push-are-accepted
    fi
  fi
fi

# The repository for the faults starts from a commit made without the hooks, whatever the cases before found.
newrepo asks; repo=$REPO
seed "$repo"
past_commit() { lgx "$1" commit -q --no-verify -m "${2:-docs: ask for the checks}"; }
past_commit "$repo"
lgx "$repo" push -q --no-verify origin main

# A made-up token, refused at commit.
VALUES=()
TOKEN=$(fake_token)
VALUES+=("$TOKEN")
printf 'github_token = "%s"\n' "$TOKEN" >"$repo/config.txt" || could_not_run "cannot write a file"
lgx "$repo" add -- config.txt
lg "$repo" rev-parse HEAD
before=$(<"$OUT")
lg "$repo" commit -q -m "feat: add a setting"
status_commit=$STATUS
# A commit that was accepted is taken back, so that the next case starts from the same place.
if [ "$status_commit" -eq 0 ]; then lgx "$repo" reset -q --soft HEAD^; fi
if [ "$status_commit" -eq 0 ]; then
  wrong a-token-is-refused-at-commit "a commit that holds a made-up token was accepted"
  shown
elif ! no_value "$OUT" "$TOKEN"; then
  wrong a-token-is-refused-at-commit "the refusal shows the token"
elif gc_grep -F -e "COULD NOT RUN" "$OUT"; then
  wrong a-token-is-refused-at-commit "the check could not run, so git refused for that and not for the token"
  shown
elif ! gc_grep -F -e "Commit refused:" "$OUT" || ! gc_grep -F -e "possible secret" "$OUT"; then
  wrong a-token-is-refused-at-commit "git refused, but not with the refusal of dothome's secrets check"
  shown
else
  lg "$repo" rev-parse HEAD
  if [ "$(<"$OUT")" != "$before" ]; then
    wrong a-token-is-refused-at-commit "git refused, but a commit was made"
  else
    ok a-token-is-refused-at-commit
  fi
fi

# The same token, refused at push after --no-verify.
lgx "$repo" commit -q --no-verify -m "feat: add a setting"
lg "$WORK/repos/asks.remote" rev-parse main
remote_before=$(<"$OUT")
lg "$repo" push -q origin main
if [ "$STATUS" -eq 0 ]; then
  wrong a-token-is-refused-at-push "a push of a commit with a made-up token was accepted"
  shown
elif ! no_value "$OUT" "$TOKEN"; then
  wrong a-token-is-refused-at-push "the refusal shows the token"
elif gc_grep -F -e "COULD NOT RUN" "$OUT"; then
  wrong a-token-is-refused-at-push "the check could not run, so git refused for that and not for the token"
  shown
elif ! gc_grep -F -e "Push refused: 1 possible secret." "$OUT"; then
  wrong a-token-is-refused-at-push "git refused, but not with the refusal of dothome's secrets check"
  shown
else
  lg "$WORK/repos/asks.remote" rev-parse main
  if [ "$(<"$OUT")" != "$remote_before" ]; then
    wrong a-token-is-refused-at-push "git refused, but the remote changed"
  else
    ok a-token-is-refused-at-push
  fi
fi
lgx "$repo" reset -q --hard HEAD^

# The two things that the repository asks for.
printf '{a=1;}\n' >"$repo/loose.nix" || could_not_run "cannot write a file"
lgx "$repo" add -- loose.nix
lg "$repo" commit -q -m "feat: add a file"
accepted=$STATUS
if [ "$STATUS" -eq 0 ]; then
  wrong an-unformatted-nix-file-is-refused "a commit of a Nix file that nixfmt would change was accepted"
  shown
elif ! gc_grep -F -e "Commit refused: File loose.nix is not formatted." "$OUT"; then
  wrong an-unformatted-nix-file-is-refused "git refused, but not for the formatting of the file"
  shown
else
  ok an-unformatted-nix-file-is-refused
fi
if [ "$accepted" -eq 0 ]; then lgx "$repo" reset -q --soft HEAD^; fi
lgx "$repo" reset -q
rm -f -- "$repo/loose.nix" || could_not_run "cannot remove a file"
printf 'A change.\n' >"$repo/notes.txt" || could_not_run "cannot write a file"
lgx "$repo" add -- notes.txt
lg "$repo" commit -q -m "fixed some things"
if [ "$STATUS" -eq 0 ]; then
  wrong a-message-outside-conventional-commits-is-refused "a message outside Conventional Commits was accepted"
  shown
elif ! gc_grep -F -e "The first line must be a type" "$OUT"; then
  wrong a-message-outside-conventional-commits-is-refused "git refused, but not for the form of the message"
  shown
else
  ok a-message-outside-conventional-commits-is-refused
fi

# A repository's own hook, in the two places where git looks for it.
own_hook() {
  # own_hook FILE MARK: the hook FILE, which writes MARK.
  printf '#!/usr/bin/env bash\ntouch %q\n' "$2" >"$1" || could_not_run "cannot write a hook"
  chmod +x "$1" || could_not_run "cannot make a hook executable"
}
mark_ran() {
  # mark_ran CASE REPO MARK: a clean commit in REPO makes MARK, and is accepted.
  lgx "$2" add -- own.txt
  lg "$2" commit -q -m "docs: a change"
  if [ "$STATUS" -ne 0 ]; then
    wrong "$1" "a clean commit is refused or fails in a repository with its own hook"
    shown
  elif [ ! -e "$3" ]; then
    wrong "$1" "the hook of the repository did not run"
  else
    ok "$1"
  fi
}
newrepo own-git; repo=$REPO
# The empty template folder leaves .git/hooks out.
mkdir -p "$repo/.git/hooks" || could_not_run "cannot make a folder"
own_hook "$repo/.git/hooks/pre-commit" "$WORK/ran-git"
printf 'one\n' >"$repo/own.txt" || could_not_run "cannot write a file"
mark_ran a-repository-hook-runs-in-git-hooks "$repo" "$WORK/ran-git"
newrepo own-path; repo=$REPO
mkdir "$repo/hooks" || could_not_run "cannot make a folder"
own_hook "$repo/hooks/pre-commit" "$WORK/ran-path"
lgx "$repo" config core.hooksPath "$repo/hooks"
printf 'one\n' >"$repo/own.txt" || could_not_run "cannot write a file"
mark_ran a-repository-hook-runs-in-its-hooks-path "$repo" "$WORK/ran-path"

# What to do, said once, when something is wrong.
for name in "${CASES[@]}"; do
  if [ "${_gc_ended[$name]:-}" = wrong ]; then
    echo "Something is wrong. First open a new shell, outside the development shell of any project, and run this again."
    echo "If it still fails, the switch may not have been made, or git is not the one of the configuration: see the lines above."
    break
  fi
done
gc_end "git's hooks work on this computer$([ "$NOT_CHECKED" -eq 0 ] || echo " ($NOT_CHECKED not checked, said above)")"
