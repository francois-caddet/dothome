#!/usr/bin/env bash
# Test the two checks that a repository asks for in its file .git-checks, with the hooks that fcaddet declares
# (git-checks.nix, git-checks/): the Nix files that a commit adds or changes are formatted, and its message follows
# Conventional Commits. Real commits and merges in new repositories.
# - A refused commit must leave HEAD where it was, and the hooks must print the text that the case names, all of it and
#   no more, readable by ear.
# - An accepted commit must be made, and the hooks must print nothing.
# - A check that could not run must print one reason, the one that the case names, and how to go on, and no more.
#   The case broken gives the hooks a tool that fails in one way.
# Usage: test-git-checks-asked.sh (no argument).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
source "$(dirname "$0")/lib/git-checks-commit-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-commit-test.sh"
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-asked.sh (no argument)"
CASES=(
  not-asked first-commit words harmless not-a-text index pathspecs
  formatting names moved unreadable dothome
  faults good git-writes empty comments encodings under-way under-way-too advice own-config reftable
  forms merges together quiet off broken few-files git-fails not-fetched arguments nothing-left
)
gc_setup
hook_setup

# --- What the cases use, beside what the two files of scripts/lib give.
BAD_NIX='{a=1;}' GOOD_NIX='{ a = 1; }'
# asks NAME WORD...: sets repo to a new repository whose last commit asks for these checks.
asks() {
  repo=$(new_repo "$1")
  printf '%s\n' "${@:2}" | put "$repo" .git-checks
  past "$repo"
}
# The sentences of a refusal. unformatted PATH...: these files are not formatted. form FAULT...: the message has these
# faults, and is kept where git commit keeps it. form_at COMMAND FAULT...: the same, and COMMAND opens it again.
REFORMAT="Run nix fmt, then stage the files again."
unformatted() {
  local lines
  lines=$(printf 'File %s is not formatted.\n' "$@")
  printf 'Commit refused: %s\n%s\n' "$lines" "$REFORMAT"
}
declare -A SAYS=(
  [first]="The first line must be a type, an optional scope in parentheses, a colon, one space and a description, for example fix(scripts): name the missing file."
  [type]="The type must be one of these 11: build, chore, ci, docs, feat, fix, perf, refactor, revert, style, test."
  [body]="Leave one empty line before the body."
  [footer]="A footer, such as BREAKING CHANGE, needs a text after its colon."
)
form() { form_at "-e -F $repo/.git/COMMIT_EDITMSG" "$@"; }
form_at() {
  faults "${@:2}"
  echo "Reword the message. Git kept it. Run the same git commit again, with its own options, and with this in place of the message:"
  echo "$1"
}
form_of_begun() {
  faults "${@:2}"
  echo "Reword the message. Git kept it. Run this command, with the options that you gave git commit, if any, but not its message:"
  echo "git commit -e -F $1"
}
form_of_merge() {
  faults "${@:2}"
  echo "Reword the message. Git kept it, but a message typed in the editor must be typed again. Run this command:"
  echo "git commit -e -F $1"
}
faults() {
  local fault lines=()
  for fault in "$@"; do lines+=("${SAYS[$fault]}"); done
  printf 'Commit refused: '
  printf '%s\n' "${lines[@]}"
}
EMPTY="Commit refused: The message is empty, or holds only comment lines. Commit again, and write one."
WORDS="The words that exist are formatting and commits, one on each line."
# unknown LINE [WORD]: that line of .git-checks has an unknown word.
unknown() { printf 'Commit refused: Line %s of .git-checks has an unknown word%s.\n%s Correct the line, then stage .git-checks again.\n' "$1" "${2:+, $2}" "$WORDS"; }
NOT_A_TEXT="Commit refused: .git-checks, at the top of the repository, is not an ordinary text file.$NL$WORDS Make it one, then stage .git-checks again."
# refused WHAT TEXT REPO ARGUMENT...: the git command is refused, and TEXT is all that the hooks print.
refused() {
  local what=$1 text=$2
  shift 2
  attempt "$@"
  if [ "$STATUS" -eq 0 ] || [ "$MOVED" = yes ]; then
    bad "$what: the commit was made"
    undo "$1"
  else
    refusal "$what" "$text"
  fi
}
# refusal WHAT TEXT: STATUS and OUT are those of a refusal with this TEXT.
refusal() {
  if [ "$STATUS" -eq 0 ]; then
    bad "$1: it is accepted"
  elif [ "$DIRECT" = yes ] && [ "$STATUS" != 1 ]; then
    said
    bad "$1: the program ends with status $STATUS, not 1"
  elif [ "${#VALUES[@]}" -gt 0 ] && ! no_value "$OUT" "${VALUES[@]}"; then
    bad "$1: $GC_WHY"
  elif [ "$(<"$OUT")" != "$2" ]; then
    said
    bad "$1: it does not say only: ${2//$NL/ / }"
  elif ! by_ear "$OUT"; then
    bad "$1: not readable by ear: $GC_WHY"
  fi
}
# says WHAT TEXT MESSAGE: the program, given a message as at commit-msg, refuses it with TEXT; with an empty TEXT it
# accepts it. Without git, which is faster.
says() {
  printf '%s' "$3" >"$WORK/message" || could_not_run "cannot write a message"
  direct "$repo" commits "$WORK/message"
  if [ -n "$2" ]; then
    refusal "$1" "$2"
  elif [ "$STATUS" != 0 ] || [ -s "$OUT" ]; then
    said
    bad "$1: it is not accepted in silence (status $STATUS)"
  fi
}
# with_broken VARIANT: sets VARIANT_PROGRAM to the program of that variant, whose HOME is homes/broken-VARIANT. It may come
# twice.
with_broken() {
  local configuration home
  configuration=$(gc_index ".broken.$1")
  if [ -z "$configuration" ]; then bad "$1: fcaddet has no git-checks to break"; CHECKS=1; return 1; fi
  home=$WORK/homes/broken-$1
  [ -d "$home" ] || new_home "broken-$1" "$configuration" >/dev/null
  VARIANT_PROGRAM=$(GC_HOME=$home g "$repo" config --get hook.dothome-secrets.command) || could_not_run "$1 has no hook"
  VARIANT_PROGRAM=${VARIANT_PROGRAM%% *}
}
# conflict NAME WORD...: asks, and two branches that change the same line: main is the current one, other has one commit
# more than their base.
conflict() {
  asks "$@"
  put "$repo" notes.txt "The first text."
  past "$repo"
  must "$repo" switch -q -c other
  put "$repo" notes.txt "The text of other."
  past "$repo" "docs: the other one"
  must "$repo" switch -q main
  put "$repo" notes.txt "The text of main."
  past "$repo" "docs: the one of main"
}
# stopped WHAT REPO ARGUMENT...: that git command stops at a conflict, which is then settled and staged.
stopped() {
  if g "${@:2}" </dev/null >"$WORK/stopped.log" 2>&1; then could_not_run "$1: there is no conflict"; fi
  put "$2" notes.txt "The text of both."
}

# --- The file .git-checks.
start not-asked
repo=$(new_repo not-asked)
put "$repo" flake.nix "$BAD_NIX"
# The program finds by itself that nothing is asked, as git-checks-if-asked does for it in a commit.
echo whatever >"$WORK/message"
for hook in formatting "commits $WORK/message"; do
  # shellcheck disable=SC2086 # one or two arguments
  direct "$repo" $hook
  if [ "$STATUS" != 0 ] || [ -s "$OUT" ]; then said; bad "the program, for ${hook%% *}: it is not accepted in silence"; fi
done
accepted "without .git-checks" "$repo" commit -q -m whatever
# Only the one at the top of the repository counts.
put "$repo" sub/.git-checks "formatting${NL}commits"
put "$repo" flake.nix '{b=1;}'
accepted "with one in a folder" "$repo/sub" commit -q -m whatever
: | put "$repo" .git-checks
accepted "with an empty one" "$repo" commit -q -m whatever
printf '# formatting\n\n  # commits\n' | put "$repo" .git-checks
put "$repo" flake.nix '{c=1;}'
accepted "with comments only" "$repo" commit -q -m whatever
# Most repositories ask for nothing, and the two hooks must cost them almost nothing: Python, which takes ten times as long
# to start as git, is not started there.
repo=$(new_repo not-asked-python)
if with_broken noPython; then
  put "$repo" flake.nix "$BAD_NIX"
  must "$repo" config hook.dothome-secrets.enabled false
  GC_HOME=$WORK/homes/broken-noPython accepted "without Python" "$repo" commit -q -m whatever
  put "$repo" .git-checks formatting
  GC_HOME=$WORK/homes/broken-noPython attempt "$repo" commit -q -m "feat: ask"
  if [ "$MOVED" = yes ]; then bad "without Python, a commit is made where it is needed"; fi
fi
# A git that fails is no answer to the question whether the repository asks.
for hook in formatting commits; do
  command=$(g "$repo" config --get "hook.dothome-$hook.command") || [ $? = 1 ] || could_not_run "git cannot read its settings"
  if [ -z "$command" ]; then bad "fcaddet declares no hook dothome-$hook"; continue; fi
  words=("$hook")
  if [ "$hook" = commits ]; then words+=("$WORK/index.json"); fi
  PROGRAM=${command%% *} direct "$WORK" "${words[@]}"
  cannot_said "$hook, outside a repository" "git ls-files failed, with status 128"
done
finish

start first-commit
for format in sha1 sha256; do
  repo=$(new_repo "first-commit-$format" --object-format="$format")
  put "$repo" .git-checks "formatting${NL}commits"
  refused "$format, the message" "$(form first)" "$repo" commit -q -m whatever
  put "$repo" flake.nix "$BAD_NIX"
  refused "$format, the file" "$(unformatted flake.nix)" "$repo" commit -q -m "feat: first"
  put "$repo" flake.nix "$GOOD_NIX"
  accepted "$format, with neither fault" "$repo" commit -q -m "feat: first"
done
finish

start words
repo=$(new_repo words)
printf '\n# What this repository asks for.\n   formatting  \n\n\tcommits\t\n' | put "$repo" .git-checks
accepted "empty lines, comments and spaces" "$repo" commit -q -m "feat: ask"
put "$repo" a.nix "$BAD_NIX"
refused "a word between spaces" "$(unformatted a.nix)" "$repo" commit -q -m "feat: a file"
must "$repo" reset -q --hard
refused "a word between tabs" "$(form first)" "$repo" commit -q --allow-empty -m whatever
# As a Windows editor writes it, with a mark at the start.
printf '\357\273\277formatting\r\n# notes\r\ncommits\r\n' | put "$repo" .git-checks
accepted "Windows line ends" "$repo" commit -q -m "feat: ask again"
put "$repo" a.nix "$BAD_NIX"
refused "Windows line ends, the first word" "$(unformatted a.nix)" "$repo" commit -q -m "feat: a file"
must "$repo" reset -q --hard
refused "Windows line ends, the last word" "$(form first)" "$repo" commit -q --allow-empty -m whatever
must "$repo" update-index --chmod=+x .git-checks
refused "an executable file" "$(form first)" "$repo" commit -q -m whatever
# One word asks for one check.
put "$repo" .git-checks formatting
put "$repo" a.nix "$GOOD_NIX"
accepted "formatting alone" "$repo" commit -q -m whatever
put "$repo" .git-checks commits
put "$repo" a.nix "$BAD_NIX"
accepted "commits alone" "$repo" commit -q -m "feat: a file"

put "$repo" .git-checks "# Notes.${NL}commits${NL}formating"
refused "an unknown word" "$(unknown 3 formating)" "$repo" commit -q -m "feat: a word"
past "$repo"
must "$repo" switch -q -c other
put "$repo" b.txt "A text."
past "$repo"
must "$repo" switch -q main
refused "an unknown word, at git merge" "$(unknown 3 formating)" "$repo" merge -q --no-ff -m "feat: a merge" other
must "$repo" reset -q --hard
# Before anything else: also when the message needs no check.
refused "an unknown word, at a merge of git's own words" "$(unknown 3 formating)" "$repo" merge -q --no-ff other
must "$repo" reset -q --hard
finish

# An unknown word is printed, so only one that can do no harm: it may be a secret that the other hook does not show.
start harmless
repo=$(new_repo harmless)
token
SECRET="Commit refused: 1 possible secret.
File .git-checks, line 2, rule github-pat.
Take the secret out. If it is not a secret, put the comment gitleaks:allow on that line, or on the first line of a list. Then stage the file again."
put "$repo" .git-checks "commits$NL$TOKEN"
refused "a token" "$(unknown 2)$NL$SECRET" "$repo" commit -q -m "feat: a word"
hidden=(
  $'\e[31mformatting' $'form\303\240ting' $'\377\376' $'formatting\rcommits' "commits;" "a1"
  "abcdefghijklmnopqrstuvwxyzabcdef" "formatting # why" "--" $'format\342\200\256ting'
)
for word in "${hidden[@]}"; do
  put "$repo" .git-checks "commits$NL$word"
  refused "a word that is not shown" "$(unknown 2)" "$repo" commit -q -m "feat: a word"
done
for word in Formatting "commits formatting" format-ting nix_fmt; do
  put "$repo" .git-checks "commits$NL$word"
  refused "the word $word" "$(unknown 2 "$word")" "$repo" commit -q -m "feat: a word"
done
finish

start not-a-text
kinds=(link folder submodule binary utf-16)
for kind in "${kinds[@]}"; do
  repo=$(new_repo "not-a-text-$kind")
  case $kind in
    link)
      put "$repo" words "formatting"
      ln -s words "$repo/.git-checks"
      ;;
    folder) put "$repo" .git-checks/formatting "" ;;
    submodule)
      must "$repo" init -q .git-checks
      must "$repo/.git-checks" commit -q --no-verify --allow-empty -m "docs: empty"
      ;;
    binary) random 100 | write "$repo" .git-checks ;;
    utf-16) printf 'f\0o\0r\0m\0\n\0' | write "$repo" .git-checks ;;
  esac
  must "$repo" add -- .git-checks
  refused "$kind, at pre-commit" "$NOT_A_TEXT" "$repo" commit -q -m "feat: a file"
  echo "feat: a file" >"$WORK/message"
  direct "$repo" commits "$WORK/message"
  refusal "$kind, at commit-msg" "$NOT_A_TEXT"
done
# Announced with git add -N: it is not in the commit.
repo=$(new_repo not-a-text-announced)
write "$repo" .git-checks formating
must "$repo" add -N .git-checks
accepted "announced" "$repo" commit -q --allow-empty -m whatever
# Git refuses a commit before any hook while a file has a conflict.
conflict not-a-text-conflict formatting
put "$repo" .git-checks commits
past "$repo"
must "$repo" switch -q other
put "$repo" .git-checks formating
past "$repo"
if g "$repo" merge main >/dev/null 2>&1; then could_not_run "there is no conflict"; fi
direct "$repo" formatting
refusal "a conflict" "Commit refused: .git-checks has a conflict. Settle it, then stage .git-checks again."
# A large one is read whole.
repo=$(new_repo not-a-text-large)
{ yes "# A comment." || true; } | head -n 400000 | sed '$a commits' | put "$repo" .git-checks
refused "a large one" "$(form first)" "$repo" commit -q -m whatever
finish

# The staged .git-checks decides.
start index
repo=$(new_repo index)
put "$repo" README.md "A repository."
write "$repo" .git-checks commits
accepted "one that is not staged" "$repo" commit -q -m whatever
must "$repo" add .git-checks
rm "$repo/.git-checks"
refused "one that is only staged" "$(form first)" "$repo" commit -q -m whatever
write "$repo" .git-checks formatting
refused "one that says something else in the working folder" "$(form first)" "$repo" commit -q -m whatever
put "$repo" a.txt "A text."
# git commit FILE commits without what else is staged.
accepted "one that is staged, and not in this commit" "$repo" commit -q -m whatever a.txt
must "$repo" add .git-checks
past "$repo"
must "$repo" rm -q --cached .git-checks
put "$repo" a.nix "$BAD_NIX"
accepted "one that the commit takes away" "$repo" commit -q -m whatever
# By hand, the two programs may be started in a folder of the repository.
asks index-from-a-folder formatting
put "$repo" folder/a.nix "$BAD_NIX"
direct "$repo/folder" formatting
refusal "started in a folder" "$(unformatted folder/a.nix)"
gate=$(g "$repo" config --get hook.dothome-formatting.command) || [ $? = 1 ] || could_not_run "git cannot read its settings"
PROGRAM=${gate%% *} direct "$repo/folder" formatting
refusal "the command of the hook, in a folder" "$(unformatted folder/a.nix)"
finish

# Git hands these to its hooks as variables. They change what a path means.
start pathspecs
for option in literal glob noglob icase; do
  asks "pathspecs-$option" formatting commits
  refused "$option, the message" "$(form first)" "$repo" "--$option-pathspecs" commit -q --allow-empty -m whatever
  put "$repo" a.nix "$BAD_NIX"
  refused "$option, the file" "$(unformatted a.nix)" "$repo" "--$option-pathspecs" commit -q -m "feat: a file"
  # The program by itself, as the hooks start another one before it.
  GC_ENV=("GIT_${option^^}_PATHSPECS=1")
  direct "$repo" formatting
  refusal "$option, the program" "$(unformatted a.nix)"
  GC_ENV=()
done
repo=$(new_repo pathspecs-other-case)
put "$repo" .Git-Checks "formatting${NL}commits"
accepted "a file with another name" "$repo" --icase-pathspecs commit -q -m whatever
finish

# --- The formatting of Nix files.
start formatting
asks formatting formatting
put "$repo" good.nix "$GOOD_NIX"
accepted "formatted" "$repo" commit -q -m "feat: good"
put "$repo" b/bad.nix "$BAD_NIX"
put "$repo" a.nix "$BAD_NIX"
put "$repo" good.nix '{ a = 2; }'
refused "two unformatted files" "$(unformatted a.nix b/bad.nix)" "$repo" commit -q -m "feat: bad"
must "$repo" reset -q --hard
put "$repo" good.nix "$BAD_NIX"
refused "a changed file" "$(unformatted good.nix)" "$repo" commit -q -m "feat: bad"
# A partial commit is judged on what is staged.
write "$repo" good.nix "$GOOD_NIX"
refused "unformatted where it is staged" "$(unformatted good.nix)" "$repo" commit -q -m "feat: bad"
put "$repo" good.nix '{ a = 3; }'
write "$repo" good.nix "$BAD_NIX"
accepted "formatted where it is staged" "$repo" commit -q -m "feat: good"
# The hook changes nothing.
before=$(g "$repo" ls-files --stage; cat "$repo/good.nix")
must "$repo" add good.nix
refused "what is then staged" "$(unformatted good.nix)" "$repo" commit -q -m "feat: bad"
if [ "$(cat "$repo/good.nix")" != "$BAD_NIX" ]; then bad "the file in the working folder is changed"; fi
must "$repo" reset -q
if [ "$(g "$repo" ls-files --stage; cat "$repo/good.nix")" != "$before" ]; then bad "the index or the file is changed"; fi
must "$repo" checkout -q -- good.nix

INVALID="Correct what is not valid, then stage the file again."
printf '{\n  a = 1;\n  b = ;\n}\n' | put "$repo" error.nix
refused "a syntax error" "Commit refused: File error.nix is not valid Nix, line 3.$NL$INVALID" "$repo" commit -q -m "feat: error"
put "$repo" a.nix "$BAD_NIX"
refused "both faults" \
  "Commit refused: File a.nix is not formatted.${NL}File error.nix is not valid Nix, line 3.$NL$INVALID$NL$REFORMAT" \
  "$repo" commit -q -m "feat: error"
must "$repo" reset -q --hard
: | put "$repo" empty.nix
refused "an empty file" "Commit refused: File empty.nix is not valid Nix, line 1.$NL$INVALID" "$repo" commit -q -m "feat: empty"
must "$repo" reset -q --hard

must "$repo" rm -q good.nix
ln -s nowhere "$repo/x.nix"
put "$repo" shell.txt "$BAD_NIX"
must "$repo" add .
write "$repo" announced.nix "$BAD_NIX"
must "$repo" add -N announced.nix
accepted "a deleted file, a link, an announced file and another kind" "$repo" commit -q -m "feat: not Nix files"
finish

# The name is given to the user, never to nixfmt, which fails on an accent without a locale.
start names
asks names formatting
put "$repo" $'caf\303\251.nix' "$BAD_NIX"
put "$repo" 'a file.nix' "$BAD_NIX"
put "$repo" $'line\nbreak.nix' "$BAD_NIX"
put "$repo" $'\e[31m\377.nix' "$BAD_NIX"
put "$repo" '--version.nix' "$BAD_NIX"
refused "names" "$(unformatted '\033[31m\377.nix' --version.nix 'a file.nix' 'caf\303\251.nix' 'line\nbreak.nix')" \
  "$repo" commit -q -m "feat: names"
must "$repo" reset -q --hard
put "$repo" .nix "$BAD_NIX"
put "$repo" 'x.nix/y.txt' "$BAD_NIX"
refused "a name that is only .nix" "$(unformatted .nix)" "$repo" commit -q -m "feat: names"
finish

start moved
asks moved formatting
put "$repo" a.txt "{a=1;b=2;c=3;}"
put "$repo" old.nix "{z=1;y=2;x=3;}"
past "$repo"
must "$repo" mv a.txt a.nix
refused "a text that becomes a Nix file" "$(unformatted a.nix)" "$repo" commit -q -m "feat: move"
must "$repo" reset -q --hard
must "$repo" mv old.nix new.nix
refused "an unformatted file, moved" "$(unformatted new.nix)" "$repo" commit -q -m "feat: move"
finish

# A Nix file that nixfmt cannot read is never let through in silence.
start unreadable
asks unreadable formatting
printf '{ a = "\351"; }\n' | put "$repo" latin.nix
cannot "not in UTF-8" "File latin.nix is not in UTF-8, so nixfmt cannot read it" "$repo" commit -q -m "feat: latin"
must "$repo" reset -q --hard
random 100 | put "$repo" $'\303\251.nix'
cannot "a binary file" 'File \\303\\251.nix is not in UTF-8, so nixfmt cannot read it' "$repo" commit -q -m "feat: binary"
must "$repo" reset -q --hard
printf '{ a = "\303\251 \360\237\230\200"; } # \342\200\246\n' | put "$repo" accents.nix
accepted "accents in UTF-8" "$repo" commit -q -m "feat: accents"
finish

# dothome asks for both checks, and its own files and nix fmt agree with the hook.
start dothome
CHECKS=1
asked_for=$(sed '/^#/d; /^$/d' "$REPO_ROOT/.git-checks" 2>/dev/null | sort | paste -sd ' ') || asked_for=
if [ "$asked_for" != "commits formatting" ]; then bad "dothome's .git-checks asks for \"$asked_for\""; fi
asks dothome formatting
mapfile -d '' -t files < <(git -C "$REPO_ROOT" ls-files -z -- '*.nix')
[ "${#files[@]}" -gt 10 ] || could_not_run "dothome has only ${#files[@]} Nix files"
(cd "$REPO_ROOT" && cp --parents -- "${files[@]}" "$repo") || could_not_run "cannot copy dothome's Nix files"
must "$repo" add .
accepted "dothome's Nix files" "$repo" commit -q -m "feat: dothome"
for file in "${files[@]}"; do echo >>"$repo/$file"; done
# In the order of their bytes.
mapfile -t files < <(printf '%s\n' "${files[@]}" | LC_ALL=C sort)
refused "an empty line more in each" "$(unformatted "${files[@]}")" "$repo" commit -q -a -m "feat: dothome"
finish

# --- The form of the message.
start faults
asks faults commits
# Seen only by convco.
refused "no space" "$(form first)" "$repo" commit -q --allow-empty -m "feat:no space"
# Seen only by committed.
refused "a body right under the first line" "$(form body)" "$repo" commit -q --allow-empty -m "feat: x${NL}The body."
refused "a breaking change without text" "$(form footer)" "$repo" commit -q --allow-empty -m "feat: x" -m "BREAKING CHANGE:"
# Seen by both.
refused "a type that does not exist" "$(form type)" "$repo" commit -q --allow-empty -m "scripts: x"
refused "no type" "$(form first)" "$repo" commit -q --allow-empty -m "just words"
refused "an empty scope" "$(form first)" "$repo" commit -q --allow-empty -m "feat(): x"
# By one each.
refused "two faults" "$(form first body)" "$repo" commit -q --allow-empty -m "feat:x${NL}The body."
refused "a type that does not exist and no empty line" "$(form first body)" "$repo" commit -q --allow-empty -m "scripts:x${NL}The body."
says "a space before the colon" "$(form_at "-e -F $WORK/message" first)" "fix : x"
says "no description" "$(form_at "-e -F $WORK/message" first)" "fix:"
says "a scope after the mark" "$(form_at "-e -F $WORK/message" first)" "feat!(scripts): x"
says "two scopes" "$(form_at "-e -F $WORK/message" first)" "fix(a)(b): x"
says "a type with a dash" "$(form_at "-e -F $WORK/message" first type)" "fix-up: y"
says "work in progress" "$(form_at "-e -F $WORK/message" first)" "WIP"
says "work in progress, and a message" "$(form_at "-e -F $WORK/message" first)" "wip fix: x"
says "a tab" "$(form_at "-e -F $WORK/message" first)" "fix:	x"
says "another footer without text" "$(form_at "-e -F $WORK/message" footer)" "fix: x${NL}${NL}Refs:"
says "BREAKING-CHANGE without text" "$(form_at "-e -F $WORK/message" footer)" "fix: x${NL}${NL}A body.${NL}${NL}BREAKING-CHANGE: "
finish

start good
asks good commits
for type in build chore ci docs feat fix perf refactor revert style test; do
  accepted "$type" "$repo" commit -q --allow-empty -m "$type: x"
done
accepted "a scope with a dot" "$repo" commit -q --allow-empty -m "fix(flake.lock): x"
accepted "a breaking change" "$repo" commit -q --allow-empty -m "feat(scripts)!: x"
accepted "breaking change in lowercase" "$repo" commit -q --allow-empty -m "feat: x" -m "This is no breaking change: it adds."
accepted "footers" "$repo" commit -q --allow-empty -m "feat: x" -m "Why." -m "Refs: #1${NL}Co-Authored-By: A <a@example.org>"
accepted "a breaking change footer" "$repo" commit -q --allow-empty -m "feat: x" -m "BREAKING CHANGE: the option is gone"
editor good '1s/^/feat(a b): typed/'
accepted "typed in an editor" "$repo" -c core.editor="$EDITOR" commit -q --allow-empty
accepted "a signed one" "$repo" commit -q --allow-empty -s -m "fix: x" --trailer "Refs: #1"
{ printf 'docs: a long one\n\n'; for ((i = 0; i < 20000; i++)); do echo "Line $i of a long text: it has a colon, and it is longer than what many projects ask for."; done; } >"$WORK/long"
accepted "a long first line, and a point" "$repo" commit -q --allow-empty -m "fix: $(printf 'word %.0s' {1..40})end."
accepted "a message of 2 MB" "$repo" commit -q --allow-empty -F "$WORK/long"
finish

# The first lines that git writes itself, and those that only look like them.
start git-writes
asks git-writes commits
for first in "Merge branch 'other'" 'Revert "just words"' 'Reapply "just words"' "fixup! just words" "squash! just words" "amend! just words"; do
  accepted "$first" "$repo" commit -q --allow-empty -m "$first"
done
accepted "a body under it" "$repo" commit -q --allow-empty -m 'Revert "just words"' -m "This reverts commit 1234567."
for first in "Merged x" "Merge" "Revert the change" 'Revert "just words' 'Revert "x" and more' "Reapply x" "fixup!" "fixup!x" "fixup!  x" "merge x" "A fixup! x"; do
  says "$first" "$(form_at "-e -F $WORK/message" first)" "$first"
done
refused "Merged x, in a commit" "$(form first)" "$repo" commit -q --allow-empty -m "Merged x"
finish

start empty
asks empty commits
refused "no text" "$EMPTY" "$repo" commit -q --allow-empty --allow-empty-message -m ""
refused "spaces" "$EMPTY" "$repo" commit -q --allow-empty --allow-empty-message --cleanup=verbatim -m "  $NL$NL "
refused "a comment only" "$EMPTY" "$repo" commit -q --allow-empty -m "# just words"
editor nothing '1d'
refused "left empty in the editor" "$EMPTY" "$repo" -c core.editor="$EDITOR" commit -q --allow-empty
# With -v, what git shows below its cut line is no message.
put "$repo" a.txt "A text."
refused "left empty in the editor, with -v" "$EMPTY" "$repo" -c core.editor="$EDITOR" commit -q -v
finish

# A comment right under the first line: it counts as a body where it is not taken off.
start comments
asks comments commits
for mode in default strip whitespace verbatim scissors; do
  for mark in '#' ';' //; do
    settings=(-c "commit.cleanup=$mode" -c "core.commentString=$mark")
    editor "comments-$mode" "1s,^,fix: typed\n$mark A note.\n,"
    accepted "$mode, $mark, good" "$repo" "${settings[@]}" -c core.editor="$EDITOR" commit -q --allow-empty
    editor "comments-$mode" "1s,^,fix:typed\n$mark A note.\n,"
    # In this mode git always writes its cut line.
    if [ "$mode" = scissors ]; then option="-v "; else option=""; fi
    refused "$mode, $mark, faulty" "$(form_at "$option-e -F $repo/.git/COMMIT_EDITMSG" first)" "$repo" "${settings[@]}" -c core.editor="$EDITOR" commit -q --allow-empty
  done
done
# With another mark, a line that starts with # is a text as any other, also for the tools.
refused "# as a text, under the first line" "$(form body)" "$repo" -c "core.commentChar=;" commit -q --allow-empty -m "fix: x$NL#12 is gone."
refused "# as a text, in the first line" "$(form first)" "$repo" -c "core.commentChar=;" commit -q --allow-empty -m "#12 is gone"
accepted "# as a text, in the body" "$repo" -c "core.commentChar=;" commit -q --allow-empty -m "fix: x" -m "#12 is gone."
# git warns of this setting itself.
says_auto() {
  GC_ENV=(GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.commentChar GIT_CONFIG_VALUE_0=auto)
  says "$@"
  GC_ENV=()
}
says_auto "auto, good" "" "fix: x$NL# A note."
says_auto "auto, faulty" "$(form_at "-e -F $WORK/message" first)" "just words$NL# A note."
put "$repo" a.txt "A text."
editor typed '1s/^/fix: typed/'
accepted "-v" "$repo" -c core.editor="$EDITOR" commit -q -v
finish

start encodings
asks encodings commits
printf 'fix: \351t\351\n\nL\351ger.\n' >"$WORK/latin"
accepted "Latin-1, as the setting says" "$repo" -c i18n.commitEncoding=ISO-8859-1 commit -q --allow-empty -F "$WORK/latin"
says "Latin-1, without the setting" "" "$(cat "$WORK/latin")"
printf 'fix \351t\351\n' >"$WORK/latin"
refused "Latin-1, faulty" "$(form first)" "$repo" -c i18n.commitEncoding=ISO-8859-1 commit -q --allow-empty -F "$WORK/latin"
accepted "accents" "$repo" commit -q --allow-empty -m $'fix(\303\251t\303\251): \303\251t\303\251 \360\237\230\200'
accepted "Windows line ends" "$repo" commit -q --allow-empty -m $'fix: x\r\n\r\nA body.\r\n\r\nRefs: #1\r\n'
refused "Windows line ends, faulty" "$(form body)" "$repo" commit -q --allow-empty -m $'fix: x\r\nA body.\r\n'
finish

# While git remakes a commit that exists, its message is left alone.
start under-way
for storage in files reftable; do
  conflict "under-way-$storage" commits
  if [ "$storage" = reftable ]; then must "$repo" refs migrate --ref-format=reftable; fi
  stopped "cherry-pick" "$repo" cherry-pick other
  accepted "$storage, a cherry-pick" "$repo" commit -q -m whatever
  refused "$storage, after the cherry-pick" "$(form first)" "$repo" commit -q --allow-empty -m whatever
  put "$repo" notes.txt "Another text."
  past "$repo"
  stopped "revert" "$repo" revert --no-edit HEAD~2
  accepted "$storage, a revert" "$repo" commit -q -m whatever
  refused "$storage, after the revert" "$(form first)" "$repo" commit -q --allow-empty -m whatever
done
for backend in merge apply; do
  conflict "under-way-rebase-$backend" commits
  stopped "rebase --$backend" "$repo" rebase "--$backend" other
  accepted "a rebase --$backend" "$repo" commit -q -m whatever
  must "$repo" rebase --skip
  refused "after the rebase --$backend" "$(form first)" "$repo" commit -q --allow-empty -m whatever
  if [ "$backend" = merge ]; then
    editor todo '1s/^pick/reword/'
    GC_ENV=(GIT_SEQUENCE_EDITOR="$EDITOR")
    editor whatever '1s/.*/whatever else/'
    # Git itself says what it commits here.
    attempt "$repo" -c core.editor="$EDITOR" rebase -q -i HEAD~1
    GC_ENV=()
    if [ "$STATUS" != 0 ] || [ "$(g "$repo" log -1 --format=%s)" != "whatever else" ]; then
      said
      bad "a reword in a rebase: it is not made"
    fi
  fi
done
finish

# The same in a linked worktree, whose git folder is not .git. What is checked all the same: the files, and the words of
# .git-checks.
start under-way-too
conflict under-way-too formatting commits
stopped "cherry-pick" "$repo" cherry-pick other
put "$repo" a.nix "$BAD_NIX"
refused "an unformatted file in a cherry-pick" "$(unformatted a.nix)" "$repo" commit -q -m whatever
must "$repo" rm -q -f a.nix
put "$repo" .git-checks formating
echo whatever >"$WORK/message"
direct "$repo" commits "$WORK/message"
refusal "an unknown word in a cherry-pick" "$(unknown 1 formating)"
must "$repo" reset -q --hard
linked=$WORK/repos/under-way-linked
must "$repo" worktree add -q "$linked" other
stopped "rebase in a linked worktree" "$linked" rebase main
accepted "a rebase in a linked worktree" "$linked" commit -q -m whatever
must "$linked" rebase --skip
refused "after the rebase in a linked worktree" "$(form_at "-e -F $repo/.git/worktrees/under-way-linked/COMMIT_EDITMSG" first)" \
  "$linked" commit -q --allow-empty -m whatever
finish

# The refusal tells how to open the message again, and this works as it is said.
start advice
asks advice commits
editor mend '1s/^feat:/feat: /'
MENDER=$EDITOR
printf 'feat:a long message\n\nWhich is kept.\n' >"$WORK/kept"
refused "from a file" "$(form first)" "$repo" commit -q --allow-empty -F "$WORK/kept"
retried "from a file" "$repo" "$repo" "feat: a long message$NL${NL}Which is kept." --allow-empty
put "$repo" 'a folder/a.txt' "A text."
editor typed '1s/^/feat:typed\n\nWith a body./'
refused "from an editor, with -v" "$(form_at "-v -e -F $repo/.git/COMMIT_EDITMSG" first)" \
  "$repo" -c core.editor="$EDITOR" commit -q -v
retried "from an editor, with -v" "$repo" "$repo/a folder" "feat: typed$NL${NL}With a body."
conflict 'advice of a merge' commits
must "$repo" reset -q --hard HEAD~1
put "$repo" main.txt "A text."
past "$repo"
list=$(merged "$repo" other)
refused "at git merge" "$(form_of_merge "'$repo/.git/MERGE_MSG'" first)" "$repo" merge -q --no-ff -m "feat:a merge" other
retried "at git merge" "$repo" "$repo" "feat: a merge$NL$NL$list"
if [ "$(g "$repo" rev-list --no-walk --parents HEAD | wc -w)" != 3 ]; then bad "at git merge: the commit is no merge"; fi
# With --continue, git merge starts git commit, and takes none of its options.
conflict 'advice of --continue' commits
list=$(merged "$repo" other)
stopped "merge" "$repo" merge other
editor typed '1s/.*/feat:typed/'
refused "at git merge --continue" "$(form_of_begun "'$repo/.git/COMMIT_EDITMSG'" first)" "$repo" -c core.editor="$EDITOR" merge --continue
retried "at git merge --continue" "$repo" "$repo" "feat: typed$NL$NL$list"
if [ "$(g "$repo" rev-list --no-walk --parents HEAD | wc -w)" != 3 ]; then bad "at git merge --continue: the commit is no merge"; fi
# The same words, where git commit was typed: its options have a say in what is committed.
for way in unstaged later author; do
  conflict "advice-$way" commits
  if g "$repo" merge other </dev/null >"$WORK/stopped.log" 2>&1; then could_not_run "git merge has no conflict"; fi
  options=(-a) author=$GC_NAME
  write "$repo" notes.txt "The text of both."
  if [ "$way" != unstaged ]; then must "$repo" add notes.txt; fi
  if [ "$way" = later ]; then write "$repo" notes.txt "A later text of both."; fi
  if [ "$way" = author ]; then options=(--author="Someone Else <else@example.org>") author="Someone Else"; fi
  refused "git commit in a merge, $way" "$(form_of_begun "$repo/.git/COMMIT_EDITMSG" first)" \
    "$repo" commit -q "${options[@]}" -m "feat:a merge"
  retried "git commit in a merge, $way" "$repo" "$repo" "feat: a merge" "${options[@]}"
  if [ "$(g "$repo" show HEAD:notes.txt)" != "$(<"$repo/notes.txt")" ]; then bad "git commit in a merge, $way: another content"; fi
  if [ "$(g "$repo" log -1 --format=%an)" != "$author" ]; then bad "git commit in a merge, $way: another author"; fi
  if [ "$(g "$repo" rev-list --no-walk --parents HEAD | wc -w)" != 3 ]; then bad "git commit in a merge, $way: no merge"; fi
done
finish

# The repository cannot change what is asked, nor can a variable or a setting of git.
start own-config
asks own-config commits
for file in committed.toml .committed.toml; do put "$repo" "$file" 'allowed_types = ["whatever"]'; done
for file in .versionrc .convco; do put "$repo" "$file" "types:$NL  - type: whatever$NL    section: Whatever"; done
past "$repo"
# convco also takes options from the environment, and stops when it does not know the value. Any bash that is no sh runs
# the file of BASH_ENV first.
echo 'exit 0' >"$WORK/bash-env" || could_not_run "cannot write a file"
GC_ENV=(CONVCO_CONFIG="$repo/.convco" CONVCO_MAX_COUNT=none BASH_ENV="$WORK/bash-env")
refused "a type that the repository allows" "$(form type)" "$repo" commit -q --allow-empty -m "whatever: x"
accepted "a type that it does not allow" "$repo" commit -q --allow-empty -m "fix: x"
GC_ENV=()
finish

# What git init takes from the user's settings for a new repository, such as the one that convco is given.
start reftable
mkdir "$WORK/template" || could_not_run "cannot make a folder"
GC_HOME=$(new_home reftable "$GC_CONFIG")
printf '[init]\n\tdefaultRefFormat = reftable\n\tdefaultObjectFormat = sha256\n\ttemplateDir = %s\n' "$WORK/template" >>"$GC_HOME/.gitconfig"
conflict reftable commits
[ "$(g "$repo" rev-parse --show-ref-format)" = reftable ] || could_not_run "the repository has no reftable storage"
accepted "a good message" "$repo" commit -q --allow-empty -m "fix: x"
refused "a faulty one" "$(form first)" "$repo" commit -q --allow-empty -m whatever
stopped "cherry-pick" "$repo" cherry-pick other
accepted "a cherry-pick" "$repo" commit -q -m whatever
echo '[core' >"$WORK/template/config" || could_not_run "cannot write a file"
accepted "with a template that git cannot use" "$repo" commit -q --allow-empty -m "fix: x"
GC_HOME=$WORK/homes/declared
finish

# --- The ways to commit, as in test-git-checks-commit.sh.
start forms
asks forms formatting commits
put "$repo" sub/a.nix "$GOOD_NIX"
accepted "from a folder" "$repo/sub" commit -q -m "feat: a"
write "$repo" sub/a.nix "$BAD_NIX"
refused "commit -a, from a folder" "$(unformatted sub/a.nix)" "$repo/sub" commit -q -a -m "feat: a"
must "$repo" reset -q
put "$repo" b.nix "$BAD_NIX"
write "$repo" sub/a.nix '{ a = 5; }'
accepted "commit FILE, beside a faulty one" "$repo/sub" commit -q -m "feat: a" a.nix
refused "commit FILE, a faulty one" "$(unformatted b.nix)" "$repo/sub" commit -q -m "feat: b" ../b.nix
must "$repo" reset -q --hard
must "$repo" worktree add -q "$WORK/repos/forms-linked"
linked=$WORK/repos/forms-linked
put "$linked" c.nix "$BAD_NIX"
refused "in a linked worktree, the file" "$(unformatted c.nix)" "$linked" commit -q -m "feat: c"
put "$linked" c.nix "$GOOD_NIX"
refused "in a linked worktree, the message" "$(form_at "-e -F $repo/.git/worktrees/forms-linked/COMMIT_EDITMSG" first)" \
  "$linked" commit -q -m whatever
accepted "in a linked worktree" "$linked" commit -q -m "feat: c"
refused "--amend" "$(form first)" "$repo" commit -q --amend -m whatever
accepted "--amend, good" "$repo" commit -q --amend -m "feat: other words"
# With --no-edit, the message of a commit that is made again.
must "$repo" commit -q --no-verify --amend --allow-empty -m whatever
refused "--amend --no-edit" "$(form first)" "$repo" commit -q --amend --no-edit --allow-empty
finish

start merges
conflict merges formatting commits
must "$repo" switch -q other
put "$repo" theirs.nix "$BAD_NIX"
past "$repo"
must "$repo" switch -q main
stopped "merge" "$repo" merge other
# The commits that are merged exist already.
accepted "finished after a conflict, git's own message" "$repo" commit -q --no-edit
must "$repo" reset -q --hard HEAD~1
stopped "merge" "$repo" merge other
put "$repo" mine.nix "$BAD_NIX"
refused "a faulty file in the merge itself" "$(unformatted mine.nix)" "$repo" commit -q --no-edit
must "$repo" reset -q --hard
must "$repo" switch -q -c side HEAD~1
put "$repo" side.txt "A text."
past "$repo"
refused "a faulty message" "$(form_of_merge "$repo/.git/MERGE_MSG" first)" "$repo" merge -q --no-ff -m whatever main
must "$repo" reset -q --hard
list=$(merged "$repo" main)
accepted "git's own message" "$repo" merge -q --no-ff main
if [ "$(g "$repo" log -1 --format=%b)" != "$list" ]; then bad "git's own message does not list the merged commits"; fi
must "$repo" reset -q --hard HEAD~1
must "$repo" merge -q --squash main
editor same '1s/^/&/'
refused "the text of merge --squash" "$(form first)" "$repo" -c core.editor="$EDITOR" commit -q
must "$repo" reset -q --hard
linked=$WORK/repos/merges-linked
must "$repo" worktree add -q -b linked "$linked" HEAD~1
refused "a faulty message, in a linked worktree" "$(form_of_merge "$repo/.git/worktrees/merges-linked/MERGE_MSG" first)" \
  "$linked" merge -q --no-ff -m whatever main
finish

# Two hooks that refuse the same commit: each says its own, one after the other.
start together
asks together formatting commits
token
notes "$TOKEN" | put "$repo" notes.txt
put "$repo" a.nix "$BAD_NIX"
refused "a secret and an unformatted file" "$(unformatted a.nix)
Commit refused: 1 possible secret.
File notes.txt, line 3, rule github-pat.
Take the secret out. If it is not a secret, put the comment gitleaks:allow on that line, or on the first line of a list. Then stage the file again." \
  "$repo" commit -q -m "feat: two faults"
finish

start quiet
asks quiet commits
token
secret="Commit refused: 1 possible secret.
The message, line 1, rule github-pat.
Reword the message. Git kept it. Run the same git commit again, with its own options, and with this in place of the message:
-e -F $repo/.git/COMMIT_EDITMSG"
for first in "See https://packages.example/$TOKEN for it" "$TOKEN: x"; do
  fault=first
  if [ "$first" = "$TOKEN: x" ]; then fault="first type"; fi
  # shellcheck disable=SC2086 # one or two names of faults
  refused "a token in a faulty first line" "$(form $fault)$NL$secret" "$repo" commit -q --allow-empty -m "$first"
done
finish

start off
asks off formatting commits
must "$repo" config hook.dothome-formatting.enabled false
put "$repo" a.nix "$BAD_NIX"
refused "commits, where formatting is off" "$(form first)" "$repo" commit -q -m whatever
accepted "formatting off" "$repo" commit -q -m "feat: a file"
must "$repo" config --unset hook.dothome-formatting.enabled
must "$repo" config hook.dothome-commits.enabled false
accepted "commits off" "$repo" commit -q --allow-empty -m whatever
put "$repo" a.nix '{b=1;}'
refused "formatting, where commits is off" "$(unformatted a.nix)" "$repo" commit -q -m whatever
finish

# --- A tool that fails.
start broken
asks broken formatting commits
put "$repo" a.nix "$GOOD_NIX"
echo "docs: clean" >"$WORK/good"
echo "just words" >"$WORK/faulty"
# tool VARIANT HOOK REASON [MESSAGE]: that hook ends with COULD NOT RUN.
tool() {
  local arguments=("$2")
  if [ "$2" = commits ]; then arguments+=("${4:-$WORK/good}"); fi
  if with_broken "$1"; then
    PROGRAM=$VARIANT_PROGRAM direct "$repo" "${arguments[@]}"
    cannot_said "$1, $2" "$3"
  fi
}
tool noNixfmt formatting "nixfmt cannot be started"
tool noCommitted commits "committed cannot be started"
tool noConvco commits "convco cannot be started"
# Each hook needs its own tools alone.
for pair in noNixfmt:commits noCommitted:formatting noConvco:formatting; do
  if with_broken "${pair%:*}"; then
    words=("${pair#*:}")
    if [ "${words[0]}" = commits ]; then words+=("$WORK/good"); fi
    PROGRAM=$VARIANT_PROGRAM direct "$repo" "${words[@]}"
    if [ "$STATUS" != 0 ] || [ -s "$OUT" ]; then said; bad "$pair: it is not accepted in silence"; fi
  fi
done
tool nixfmtStatus formatting "nixfmt failed on the file a.nix, with status 3"
tool nixfmtText formatting "nixfmt failed on the file a.nix, with status 1"
put "$repo" a.nix "$BAD_NIX"
tool nixfmtStatus formatting "nixfmt failed on the file a.nix, with status 3"
put "$repo" a.nix "$GOOD_NIX"
tool nixfmtKilled formatting "nixfmt was killed on the file a.nix"
tool convcoKilled commits "convco was killed"
tool committedStatus commits "committed failed, with status 3"
tool convcoStatus commits "convco failed, with status 3"
tool committedRefuses commits "committed refuses a message that is right"
tool convcoRefuses commits "convco refuses a message that is right"
# In commits, where the message goes by git-checks-if-asked: refused, and made with what the text says.
echo "just words" >"$WORK/words"
if with_broken noConvco; then
  works=$GC_HOME
  GC_HOME=$WORK/homes/broken-noConvco
  KEPT="--no-verify -e -F $repo/.git/COMMIT_EDITMSG" cannot "a commit" "convco cannot be started" "$repo" commit -q -F "$WORK/words"
  accepted "a commit, with --no-verify" "$repo" commit -q -F "$WORK/words" --no-verify
  # A message that was typed, which no other file has.
  editor typed '1s/^/docs: typed\n\nA long message./'
  editor kept 's/nothing to mend//'
  MENDER=$EDITOR
  for option in "" "-v "; do
    put "$repo" typed.txt "A text.$option"
    KEPT="--no-verify $option-e -F $repo/.git/COMMIT_EDITMSG" cannot "a typed message" "convco cannot be started" \
      "$repo" -c core.editor="$WORK/editor-typed" commit -q ${option:+-v}
    retried "a typed message" "$repo" "$repo" "docs: typed$NL${NL}A long message."
  done
  must "$repo" switch -q -c other
  put "$repo" other.txt "A text."
  past "$repo"
  must "$repo" switch -q main
  cannot "a merge" "convco cannot be started" "$repo" merge -q --no-ff -F "$WORK/words" other
  accepted "git commit --no-verify, after it" "$repo" commit -q --no-edit --no-verify
  GC_HOME=$works
fi
# A reason that the program does not know gives every sentence.
for variant in committedReason convcoReason; do
  if with_broken "$variant"; then
    PROGRAM=$VARIANT_PROGRAM direct "$repo" commits "$WORK/faulty"
    refusal "$variant" "$(form_at "-e -F $WORK/faulty" first type body footer)"
  fi
done
finish

# With too few open files for a pipe, neither git-checks-if-asked nor the program may end as if nothing was found.
start few-files
asks few-files formatting commits
put "$repo" a.nix "$BAD_NIX"
gate=$(g "$repo" config --get hook.dothome-formatting.command) || [ $? = 1 ] || could_not_run "git cannot read its settings"
if [ -z "$gate" ]; then
  bad "fcaddet declares no hook for the formatting"
else
  # limited OPTION LIMIT PROGRAM: runs it with this option of ulimit. Sets STATUS and OUT.
  limited() {
    CHECKS=$((CHECKS + 1)) STATUS=0 DIRECT=yes EVENT=commit AGAIN=""
    (ulimit "$1" "$2" && exec env -i -C "$repo" HOME="$GC_HOME" TMPDIR="$WORK/hooks-tmp" "$3" formatting) >"$OUT" 2>&1 || STATUS=$?
  }
  counted=0
  for limit in {3..16}; do
    limited -n "$limit" "${gate%% *}"
    if [ "$STATUS" = 0 ]; then bad "git-checks-if-asked, with $limit open files: it is accepted"; fi
    if [ "$STATUS" = 1 ] && [ "$(<"$OUT")" = "$(unformatted a.nix)" ]; then counted=$((counted + 1)); fi
  done
  # Enough of them in the end, so that the others were too few.
  if [ "$counted" = 0 ] || [ "$counted" = 14 ]; then bad "git-checks-if-asked works with $counted of the 14 limits"; fi
  # The program says where the fault is, once it can start and cannot start git.
  said=no
  for limit in {3..16}; do
    limited -n "$limit" "$PROGRAM"
    if [ "$STATUS" = 0 ]; then bad "the program, with $limit open files: it is accepted"; fi
    if gc_grep -F "COULD NOT RUN: git cannot be started." "$OUT"; then
      said=yes
      FAULT=$NO_ROOM cannot_said "the program, with $limit open files" "git cannot be started"
    fi
  done
  if [ "$said" = no ]; then bad "with no limit does the program say that git cannot be started"; fi
  # Where no process can be started, the questions to git for the text cannot either.
  limited -u 1 "$PROGRAM"
  FAULT=$NO_ROOM cannot_said "the program, with one process" "git cannot be started"
fi
finish

# Each call of git that the two hooks make, one after the other, ends with a status that says so.
start git-fails
asks git-fails formatting commits
put "$repo" a.nix "$GOOD_NIX"
if with_broken git; then
  for hook in formatting commits; do
    words=("$hook")
    if [ "$hook" = commits ]; then words+=("$WORK/good"); fi
    for ((call = 1; call <= 30; call++)); do
      : >"$WORK/calls"
      GC_ENV=(CHECKS_TEST_FAIL="$call" CHECKS_TEST_CALLS="$WORK/calls")
      PROGRAM=$VARIANT_PROGRAM direct "$repo" "${words[@]}"
      GC_ENV=()
      if [ "$(wc -l <"$WORK/calls")" -lt "$call" ]; then break; fi
      cannot_said "$hook, call $call of git" "git $(sed -n "${call}p" "$WORK/calls") failed, with status 128"
    done
    echo "    $hook made $((call - 1)) calls of git"
    if [ "$call" -lt 4 ] || [ "$call" -gt 30 ]; then bad "$hook made $((call - 1)) calls of git, which is not believable"; fi
    if [ "$STATUS" != 0 ] || [ -s "$OUT" ]; then said; bad "$hook: with no failed call, it is not accepted in silence"; fi
  done
fi
finish

# In a partial clone whose remote does not answer, and whose working folder leaves .git-checks out, its content is not
# there. Git commits without it.
start not-fetched
asks not-fetched formatting commits
must "$repo" config uploadpack.allowFilter true
source=$repo repo=$WORK/repos/not-fetched-partial
must "$WORK" clone -q --no-checkout --filter=blob:none "file://$source" "$repo"
must "$repo" sparse-checkout set --no-cone '/*' '!/.git-checks'
must "$repo" checkout -q main
mv "$source" "$source-away" || could_not_run "cannot move a repository"
put "$repo" a.txt "A text."
direct "$repo" formatting
FAULT=$NOT_FETCHED cannot_said "at pre-commit" "git cannot read the content of the file .git-checks"
accepted "git commit --no-verify" "$repo" commit -q --no-verify -m "docs: a text"
finish

start arguments
if [ -z "$PROGRAM" ]; then
  bad "fcaddet declares no hook"
  CHECKS=1
else
  asks arguments formatting commits
  # runs WHAT REASON FOLDER ARGUMENT...
  runs() {
    direct "${@:3}"
    cannot_said "$1" "$2"
  }
  runs "formatting, with an argument" "git-checks was not told what to check" "$repo" formatting a
  runs "commits, without a message" "git-checks was not told what to check" "$repo" commits
  runs "commits, with two" "git-checks was not told what to check" "$repo" commits a b
  # A message that cannot be read cannot be opened again either.
  direct "$repo" commits nothing
  AGAIN="" cannot_said "a message that is not there" "an unexpected FileNotFoundError, at line +([0-9]) of git-checks"
  runs "outside a repository" "git ls-files failed, with status 128" "$WORK" formatting
fi
finish

start nothing-left
CHECKS=1
left=$(find "$WORK/hooks-tmp" -mindepth 1 | wc -l)
if [ "$left" -gt 0 ]; then bad "the hooks left $left files in their temporary folder"; fi
finish

gc_end "git checks the formatting and the message where a repository asks for it"
