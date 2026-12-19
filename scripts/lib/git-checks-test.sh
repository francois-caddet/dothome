# shellcheck shell=bash
# shellcheck disable=SC2034 # the variables set here are read by the scripts that source this file
# The shared helper of the tests of git-checks.nix. Sourced after common.sh, with this line:
#   source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
# A test names its cases in the array CASES, calls gc_setup, runs each case, which ends in ok or wrong, and ends with
# gc_end. Nothing here reads the user's own git configuration, and no secret is written in this file: each one is made
# up when a test runs.

# The address of every commit the tests make: the .gitconfig of each test HOME holds it.
GC_NAME="Test Author" GC_EMAIL="author@example.org"
# Letters without the vowels a, e, i, o, u, and y, so that no value spells a word that gitleaks takes for an example.
_gc_alphabet=BCDFGHJKLMNPQRSTVWXZbcdfghjklmnpqrstvwxz0123456789

declare -A _gc_ended=()
# Each case ends once: ok NAME, or wrong NAME REASON, which may come again for another reason.
_gc_case() {
  local name
  for name in "${CASES[@]}"; do
    if [ "$name" = "$1" ]; then return 0; fi
  done
  could_not_run "CASES does not name the case $1"
}
ok() {
  _gc_case "$1"
  [ -z "${_gc_ended[$1]+set}" ] || could_not_run "the case $1 ended twice"
  _gc_ended[$1]=ok
  echo "ok: $1"
}
wrong() {
  _gc_case "$1"
  [ "${_gc_ended[$1]:-wrong}" = wrong ] || could_not_run "the case $1 ended twice"
  _gc_ended[$1]=wrong
  echo "WRONG: $1: $2"
}
# gc_end TEXT: PASS with TEXT, or FAIL with the names of the cases that went wrong, whose reasons are in the WRONG
# lines. A case of CASES that did not end is wrong too.
gc_end() {
  local name names=()
  [ "${#CASES[@]}" -gt 0 ] || could_not_run "CASES names no case"
  for name in "${CASES[@]}"; do
    if [ -z "${_gc_ended[$name]+set}" ]; then wrong "$name" "the case did not run"; fi
    if [ "${_gc_ended[$name]}" = wrong ]; then names+=("$name"); fi
  done
  if [ "${#names[@]}" -gt 0 ]; then fail "${#names[@]} of ${#CASES[@]} cases: ${names[*]}"; fi
  pass "$1 (${#CASES[@]} cases)"
}

# gc_nix ARGUMENT...: nix with the test set, scripts/test-git-checks.nix, of this repository's working tree.
gc_nix() { nix "$@" --impure --file "$REPO_ROOT/scripts/test-git-checks.nix" --argstr repo "$REPO_ROOT"; }
# gc_nix_works WHAT: a failed build says something of dothome only while nix still evaluates the index, which evaluated
# at the start. When it no longer does, WHAT is COULD NOT RUN.
gc_nix_works() {
  gc_nix eval --json index >/dev/null 2>"$WORK/nix.log" || {
    tail -n 20 "$WORK/nix.log" | sed 's/^/    /' >&2
    could_not_run "$1, and nix now fails on the index too, which evaluated at the start: the failure may be nix's"
  }
}
# gc_index FILTER: prints what jq's FILTER reads in the index, nothing for null.
gc_index() { jq -r "$1 // empty" "$WORK/index.json" || could_not_run "cannot read $1 from the index"; }

# gc_setup builds the test set and the test HOME, and sets:
#   GC_GIT, GC_CONFIG          the git and the git configuration file that fcaddet installs; empty when it has none
#   GC_GITLEAKS, GC_RULES      gitleaks, and its configuration
#   GC_HOME                    the HOME that g uses; empty when fcaddet has no git configuration file
# To run g with another HOME: GC_HOME=$(new_home NAME CONFIGURATION) once, or GC_HOME=FOLDER before one g.
gc_setup() {
  command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
  need_jq
  make_workdir
  _gc_try_text_checks
  gc_nix eval --json index >"$WORK/index.json" 2>"$WORK/nix.log" \
    || { tail -n 20 "$WORK/nix.log" | sed 's/^/    /' >&2; could_not_run "the test set does not evaluate"; }
  # The links under $WORK keep what is built in the store while the test runs.
  gc_nix build --out-link "$WORK/built" all 2>"$WORK/nix.log" \
    || { tail -n 30 "$WORK/nix.log" | sed 's/^/    /' >&2; could_not_run "the test set does not build"; }
  GC_GIT=$(gc_index .git)
  GC_CONFIG=$(gc_index .config.fcaddet)
  GC_GITLEAKS=$(gc_index .gitleaks)
  GC_RULES=$(gc_index .rules)
  _gc_bash=$(gc_index .bash)
  { [ -x "$GC_GITLEAKS" ] && [ -s "$GC_RULES" ] && [ -x "$_gc_bash/bash" ]; } \
    || could_not_run "gitleaks, its configuration or bash is not where the index says"
  GC_HOME=""
  if [ -n "$GC_CONFIG" ]; then GC_HOME=$(new_home declared "$GC_CONFIG"); fi
}
# new_home NAME CONFIGURATION: makes a HOME with that git configuration file and a .gitconfig, which holds a name and an
# address, as the user's does. Prints its path.
new_home() {
  local home=$WORK/homes/$1
  { [ -f "$2" ] && mkdir -p "$WORK/homes" && mkdir "$home" && mkdir -p "$home/.config/git" \
    && ln -s "$2" "$home/.config/git/config" \
    && printf '[user]\n\tname = %s\n\temail = %s\n' "$GC_NAME" "$GC_EMAIL" >"$home/.gitconfig"; } \
    || could_not_run "cannot make the test HOME $1"
  echo "$home"
}
# g REPO ARGUMENT...: the installed git, in REPO, with nothing in its environment but GC_HOME as HOME, only bash's folder
# on PATH, and no system configuration.
g() {
  local repo=$1
  shift
  { [ -n "$GC_GIT" ] && [ -n "$GC_HOME" ]; } || could_not_run "g: fcaddet installs no git, or there is no test HOME"
  env -i HOME="$GC_HOME" PATH="$_gc_bash" GIT_CONFIG_NOSYSTEM=1 "$GC_GIT" -C "$repo" "$@"
}
# new_repo NAME: makes an empty repository, on the branch main. Prints its path.
new_repo() {
  local repo=$WORK/repos/$1
  { mkdir -p "$WORK/repos" && mkdir "$repo" && g "$repo" init -q -b main; } || could_not_run "cannot make the repository $1"
  echo "$repo"
}

# fake_numbers COUNT: random numbers up to 255, one per line.
fake_numbers() {
  local numbers
  numbers=$(od -An -v -tu1 -w1 -N "$1" /dev/urandom | tr -d ' ') || could_not_run "cannot make up numbers"
  [ "$(wc -l <<<"$numbers")" -eq "$1" ] || could_not_run "cannot make up $1 numbers"
  echo "$numbers"
}
# fake_text LENGTH: random letters and digits.
fake_text() {
  local number text=""
  fake_numbers "$1" >"$WORK/fake.$BASHPID" || could_not_run "cannot make up a text"
  while read -r number; do text+=${_gc_alphabet:number % ${#_gc_alphabet}:1}; done <"$WORK/fake.$BASHPID"
  [ "${#text}" -eq "$1" ] || could_not_run "cannot make up a text of $1 characters"
  echo "$text"
}
# fake_token: a text in the form of a GitHub personal access token.
fake_token() {
  local text
  text=$(fake_text 36) || could_not_run "cannot make up a token"
  echo "ghp_$text"
}

# The two checks of a text for the user. Each returns 0, or 1 with the reason in GC_WHY, which quotes nothing of the
# text: if by_ear FILE; then ...; else wrong CASE "$GC_WHY"; fi
# by_ear FILE [FINGERPRINT]...: the text is readable by ear: it is not empty, it holds only printable ASCII and line
# breaks, and no punctuation mark three times in a row. Each FINGERPRINT must be in the text as given, and its letters,
# nothing else of it, may be outside ASCII: a file name may have an accent.
by_ear() {
  local file=$1 text fingerprint plain
  shift
  GC_WHY=""
  # A NUL byte, which bash would drop, becomes another control character.
  text=$(tr '\000' '\001' <"$file") || could_not_run "by_ear cannot read $file"
  for fingerprint in "$@"; do
    [ -n "$fingerprint" ] || could_not_run "by_ear: an empty fingerprint"
    case $text in *"$fingerprint"*) ;; *) GC_WHY="it does not hold the fingerprint"; return 1 ;; esac
    # shellcheck disable=SC2001 # bash would read the letters in the caller's locale
    plain=$(LC_ALL=C.UTF-8 sed 's/[[:alpha:]]/x/g' <<<"$fingerprint") || could_not_run "by_ear: sed failed"
    text=${text//"$fingerprint"/"$plain"}
  done
  if [ -z "${text//[[:space:]]/}" ]; then GC_WHY="it is empty"; return 1; fi
  if gc_grep -aE '[^ -~]' <<<"$text"; then
    GC_WHY="it holds a control character or a character outside ASCII"
    return 1
  fi
  if gc_grep -aE '([[:punct:]])\1\1' <<<"$text"; then
    GC_WHY="it holds a punctuation mark three times in a row"
    return 1
  fi
}
# no_value FILE VALUE...: none of the values, each of one line, is in the text.
no_value() {
  local file=$1 value
  shift
  GC_WHY=""
  [ $# -gt 0 ] || could_not_run "no_value: no value given"
  for value in "$@"; do
    case $value in "" | *$'\n'*) could_not_run "no_value: a value is empty or has several lines" ;; esac
    if gc_grep -aF -e "$value" -- "$file"; then GC_WHY="it holds a value that must not be shown"; return 1; fi
  done
}
# gc_grep ARGUMENT...: whether grep finds something. A grep that fails is COULD NOT RUN, never "not found".
gc_grep() {
  local status=0
  LC_ALL=C grep -q "$@" || status=$?
  [ "$status" -le 1 ] || could_not_run "grep failed (status $status)"
  return "$status"
}
# Each reason of by_ear and no_value is seen once, and a good text passes, before any test relies on them.
_gc_try_text_checks() {
  local file=$WORK/text name=$'d\303\251p\303\264t' bad
  printf 'Found in %s.txt, line 3.\n' "$name" >"$file"
  by_ear "$file" "$name.txt" || could_not_run "by_ear refuses a good text: $GC_WHY"
  no_value "$file" "line 4" || could_not_run "no_value refuses a good text"
  if no_value "$file" "line 4" "line 3"; then could_not_run "no_value misses a value"; fi
  if by_ear "$file"; then could_not_run "by_ear accepts an accent outside a fingerprint"; fi
  if by_ear "$file" "other.txt"; then could_not_run "by_ear accepts a text without the fingerprint"; fi
  for bad in '' ' \n' 'a\tb' 'a\033[31mb' 'a\0b' 'a \342\200\246' 'a...' 'a\n---\n'; do
    # shellcheck disable=SC2059 # each text is a printf format
    printf "$bad" >"$file"
    if by_ear "$file"; then could_not_run "by_ear accepts a bad text: $bad"; fi
  done
  for bad in $'\303\251\342\200\246' $'\303\251\e' $'\303\251---'; do
    printf 'Found in %s.\n' "$bad" >"$file"
    if by_ear "$file" "$bad"; then could_not_run "by_ear accepts more than a letter in a fingerprint"; fi
  done
}
