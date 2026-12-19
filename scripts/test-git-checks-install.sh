#!/usr/bin/env bash
# Test what git-checks.nix installs, with the test set scripts/test-git-checks.nix:
# - files: fcaddet and f_caddet each install ~/.config/git/config, and neither declares ~/.gitconfig or
#   ~/.config/git/ignore, which are the user's own files. Neither sets core.hooksPath, which would turn off the hooks in
#   a repository's own .git/hooks;
# - both-read: with the files fcaddet installs and a .gitconfig in HOME, a commit has the author of .gitconfig; and git
#   reads a setting of the installed file beside it (fcaddet with one setting added, as the file may hold none);
# - old-git, no-git: fcaddet with git 2.53.0, or with no git, does not evaluate: exactly one assertion fails, its message
#   names 2.54, the first version that runs the hooks of its configuration, and it is readable by ear.
# Usage: test-git-checks-install.sh (no argument). It builds home-manager configurations when an assertion is missing:
# run it through heavy-job (--uses cpu).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-install.sh (no argument)"
CASES=(files both-read old-git no-git)
gc_setup

issues=""
for name in fcaddet f_caddet; do
  declared=$(gc_index ".inHome.$name | map(select(. == \".gitconfig\" or . == \".config/git/ignore\")) | join(\" and \")")
  [ -z "$declared" ] || issues+="; $name declares $declared"
  installed=$(gc_index ".inHome.$name | map(select(. == \".config/git/config\")) | length")
  file=$(gc_index ".config.$name")
  if [ "$installed" != 1 ] || [ ! -f "$file" ]; then
    issues+="; $name installs no ~/.config/git/config"
  elif [ -z "$GC_GIT" ]; then
    issues+="; fcaddet installs no git, which would read the file of $name"
  else
    home=$(new_home "files-$name" "$file")
    # git config ends with status 1 when no file it reads has the setting.
    status=0
    GC_HOME=$home g "$WORK" config --get core.hooksPath >"$WORK/hooks-path" || status=$?
    [ "$status" -le 1 ] || could_not_run "git config failed on the file of $name (status $status)"
    if [ "$status" -eq 0 ]; then issues+="; $name sets core.hooksPath"; fi
  fi
done
if [ -z "$issues" ]; then ok files; else wrong files "${issues#; }"; fi

if [ -z "$GC_GIT" ] || [ -z "$GC_HOME" ]; then
  wrong both-read "fcaddet installs no git, or no configuration file for it"
else
  repo=$(new_repo both-read)
  g "$repo" commit -q --allow-empty -m "test: an empty commit" 2>"$WORK/commit.err" \
    || { sed 's/^/    /' "$WORK/commit.err" >&2; could_not_run "git cannot commit in the test HOME"; }
  author=$(g "$repo" log -1 --format='%an <%ae>')
  with_setting=$(new_home with-setting "$(gc_index .withSetting)")
  # git config ends with status 1 when no file it reads has the setting.
  status=0
  marker=$(GC_HOME=$with_setting g "$repo" config --get git-checks-test.marker) || status=$?
  [ "$status" -le 1 ] || could_not_run "git config failed (status $status)"
  address=$(GC_HOME=$with_setting g "$repo" config --get user.email)
  if [ "$author" != "$GC_NAME <$GC_EMAIL>" ]; then
    wrong both-read "the commit's author is $author, not the one of .gitconfig"
  elif [ "$marker" != read ] || [ "$address" != "$GC_EMAIL" ]; then
    wrong both-read "git does not read the installed configuration file and .gitconfig together"
  else
    ok both-read
  fi
fi

# failed_assertions LOG: the messages of home-manager's "Failed assertions:" list, one per line, without their "- "
# (as scripts/test-claude-code-assertions.sh reads them). It takes each message to be one line.
failed_assertions() {
  awk '{ t = $0; sub(/^[ \t]+/, "", t) }
    t == "Failed assertions:" { n = 0; inside = 1; next }
    inside && substr(t, 1, 2) == "- " { m[++n] = substr(t, 3); next }
    { inside = 0 }
    END { for (i = 1; i <= n; i++) print m[i] }' "$1" || could_not_run "awk cannot read $1"
}
# refused CASE PLANT
refused() {
  local count
  if gc_nix build --no-link "plants.$2" 2>"$WORK/nix.log"; then
    wrong "$1" "it builds: no assertion refuses it"
    return
  fi
  failed_assertions "$WORK/nix.log" >"$WORK/failed"
  sed 's/^/    - /' "$WORK/failed"
  count=$(wc -l <"$WORK/failed")
  if [ "$count" -eq 0 ]; then
    tail -n 20 "$WORK/nix.log" | sed 's/^/    /'
    gc_nix_works "$1 fails without a failed assertion"
    wrong "$1" "it fails, but not by an assertion"
  elif [ "$count" -ne 1 ]; then
    wrong "$1" "$count assertions fail, not one"
  elif ! gc_grep -F 2.54 "$WORK/failed"; then
    wrong "$1" "the failed assertion does not name 2.54"
  elif ! by_ear "$WORK/failed"; then
    wrong "$1" "the assertion's message is not readable by ear: $GC_WHY"
  else
    ok "$1"
  fi
}
refused old-git oldGit
refused no-git noGit

gc_end "git-checks.nix installs git 2.54 or later and its configuration file, and leaves the user's own files alone"
