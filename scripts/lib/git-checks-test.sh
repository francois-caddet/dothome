# shellcheck shell=bash
# shellcheck disable=SC2034 # the variables set here are read by the scripts that source this file
# The shared helper of the tests of git-checks.nix. Sourced after common.sh, with this line:
#   source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
# A test names its cases in the array CASES, calls gc_setup, runs each case, which ends in ok or wrong, and ends with
# gc_end. Nothing here reads the user's own git configuration, and no secret is written in this file: each one is made
# up when a test runs. Tested by scripts/test-git-checks-helper.sh.

# The address of every commit the tests make: the .gitconfig of each test HOME holds it.
GC_NAME="Test Author" GC_EMAIL="author@example.org"
# The letters and digits of made-up values. a, e, i, o, u, y, m and p are left out, so that a value spells none of the
# words that gitleaks takes for an example, but for 000000 and xxxxxx. No case should rest on gitleaks' rule
# generic-api-key all the same: it also refuses a value without a digit, which comes up now and then.
_gc_alphabet=BCDFGHJKLNQRSTVWXZbcdfghjklnqrstvwxz0123456789

declare -A _gc_ended=()
# Each case ends once: ok NAME, or wrong NAME REASON, which may come again for another reason. In a subshell or a
# pipeline it would be lost, so there it is COULD NOT RUN, as a verdict is.
_gc_case() {
  local name
  _verdict_here "the end of the case $1"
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

# gc_nix ARGUMENT...: nix with the test set, scripts/test-git-checks.nix, of this repository's working tree. What it prints
# as errors goes to $WORK/nix.log, from here and not from where this function is called: a script that is stopped meanwhile
# says so in its trap, which prints where the function does.
gc_nix() {
  nix "$@" --impure --file "$REPO_ROOT/scripts/test-git-checks.nix" --argstr repo "$REPO_ROOT" 2>"$WORK/nix.log"
}
# gc_nix_works WHAT: a failed build says something of dothome only while nix still evaluates the index, which evaluated
# at the start. When it no longer does, WHAT is COULD NOT RUN.
gc_nix_works() {
  gc_nix eval --json index >/dev/null || {
    tail -n 20 "$WORK/nix.log" | sed 's/^/    /' >&2
    could_not_run "$1, and nix now fails on the index too, which evaluated at the start: the failure may be nix's"
  }
}
# gc_index FILTER: prints what jq's FILTER reads in the index, nothing for null.
gc_index() { jq -r "$1 // empty" "$WORK/index.json" || could_not_run "cannot read $1 from the index"; }

# gc_setup builds the test set and the test HOME, and sets:
#   GC_GIT, GC_CONFIG          the git and the git configuration file that fcaddet installs; empty when it has none
#   GC_GITLEAKS, GC_RULES      the gitleaks that its hooks run, and their configuration; empty when it has no hooks
#   GC_HOME                    the HOME that g uses; empty when fcaddet has no git configuration file
# To run g with another HOME: GC_HOME=$(new_home NAME CONFIGURATION) once, or GC_HOME=FOLDER before one g. To run it
# with more in its environment: GC_ENV=(NAME=VALUE ...), and GC_ENV=() after it.
gc_setup() {
  local twice
  twice=$(printf '%s\n' "${CASES[@]}" | sort | uniq -d | paste -sd ' ') || could_not_run "cannot read the names in CASES"
  [ -z "$twice" ] || could_not_run "CASES names a case twice: $twice"
  command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
  need_jq
  make_workdir
  _gc_try_text_checks
  gc_nix eval --json index >"$WORK/index.json" \
    || { tail -n 20 "$WORK/nix.log" | sed 's/^/    /' >&2; could_not_run "the test set does not evaluate"; }
  # The links under $WORK keep what is built in the store while the test runs.
  gc_nix build --out-link "$WORK/built" all \
    || { tail -n 30 "$WORK/nix.log" | sed 's/^/    /' >&2; could_not_run "the test set does not build"; }
  GC_GIT=$(gc_index .git)
  GC_CONFIG=$(gc_index .config.fcaddet)
  GC_GITLEAKS=$(gc_index .gitleaks)
  GC_RULES=$(gc_index .rules)
  _gc_bash=$(gc_index .bash)
  [ -x "$_gc_bash/bash" ] || could_not_run "bash is not where the index says"
  mkdir "$WORK/hooks-tmp" || could_not_run "cannot make the temporary folder of the hooks"
  GC_HOME="" GC_ENV=()
  if [ -n "$GC_CONFIG" ]; then GC_HOME=$(new_home declared "$GC_CONFIG"); fi
}
# gc_adopt GIT HOME PATH: for a script that needs no test set (scripts/check-git-checks-live.sh): g then runs that git, with
# that HOME, and PATH as its PATH. Call it after make_workdir.
gc_adopt() {
  GC_GIT=$1 GC_HOME=$2 _gc_bash=$3 GC_ENV=()
  mkdir "$WORK/hooks-tmp" || could_not_run "cannot make the temporary folder of the hooks"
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
# on PATH, no system configuration, and $WORK/hooks-tmp as the temporary folder of the hooks.
g() {
  local repo=$1
  shift
  { [ -n "$GC_GIT" ] && [ -n "$GC_HOME" ]; } || could_not_run "g: fcaddet installs no git, or there is no test HOME"
  env -i HOME="$GC_HOME" PATH="$_gc_bash" GIT_CONFIG_NOSYSTEM=1 TMPDIR="$WORK/hooks-tmp" "${GC_ENV[@]}" \
    "$GC_GIT" -C "$repo" "$@"
}
# new_repo NAME [OPTION...]: makes an empty repository, on the branch main, with these options of git init. Prints its path.
new_repo() {
  local repo=$WORK/repos/$1
  { mkdir -p "$WORK/repos" && mkdir "$repo" && g "$repo" init -q -b main "${@:2}"; } \
    || could_not_run "cannot make the repository $1"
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
# fake_shape PATTERN [CHARACTERS]: each digit of PATTERN becomes a character drawn from CHARACTERS (letters and digits),
# the same digit the same character, two digits two characters. The pattern so sets the entropy, which chance could
# bring under a rule's limit in a short text: 012345 gives six different characters, 00001122 three.
fake_shape() {
  local drawn text="" i
  drawn=$(fold -w 1 <<<"${2:-$_gc_alphabet}" | shuf -n 10 | tr -d '\n') || could_not_run "cannot make up a text"
  for ((i = 0; i < ${#1}; i++)); do text+=${drawn:${1:i:1}:1}; done
  [ "${#text}" -eq "${#1}" ] || could_not_run "cannot make up a text of the shape $1"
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
# breaks, and no punctuation mark three times in a row. Each FINGERPRINT must end a line of the text, alone there or
# after a space. Its letters may be outside ASCII, nothing else of it: a file name may have an accent, which macOS writes
# as a mark of its own after the letter (U+0300 to U+036F). gitleaks gives a byte that is not UTF-8 as U+FFFD.
by_ear() {
  local file=$1 text="" line before start fingerprint letters
  local -A shown=()
  shift
  GC_WHY=""
  for fingerprint in "$@"; do
    [ -n "$fingerprint" ] || could_not_run "by_ear: an empty fingerprint"
  done
  # A NUL byte, which bash would drop, becomes another control character.
  tr '\000' '\001' <"$file" >"$WORK/by-ear" || could_not_run "by_ear cannot read $file"
  while IFS= read -r line || [ -n "$line" ]; do
    before=$line
    for fingerprint in "$@"; do
      case $line in
        "$fingerprint" | *" $fingerprint")
          shown[$fingerprint]=yes
          start=${line%"$fingerprint"}
          if [ "${#start}" -lt "${#before}" ]; then before=$start; fi
          ;;
      esac
    done
    # The marks first, as bytes: sed knows no range of them as characters.
    letters=$(LC_ALL=C sed -E $'s/\314[\200-\277]|\315[\200-\257]|\357\277\275/x/g' <<<"${line#"$before"}" \
      | LC_ALL=C.UTF-8 sed 's/[[:alpha:]]/x/g') || could_not_run "by_ear: sed failed"
    text+=$before$letters$'\n'
  done <"$WORK/by-ear"
  for fingerprint in "$@"; do
    if [ -z "${shown[$fingerprint]+set}" ]; then GC_WHY="no line ends with the fingerprint, whole"; return 1; fi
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
# no_value FILE VALUE...: none of the values is in the text, nor 8 characters in a row of one. Only letters and digits
# count, in the value and in the text. So a value cut over two lines is seen, and a VALUE may be a list of numbers, seen
# whether spaces, commas or line breaks stand between them in the text. Give it made-up values, not words: one that
# holds "password" is also seen in the rule's name, password-in-url.
no_value() {
  local file=$1 text value pieces i
  shift
  GC_WHY=""
  [ $# -gt 0 ] || could_not_run "no_value: no value given"
  text=$(LC_ALL=C tr -cd '[:alnum:]' <"$file") || could_not_run "no_value cannot read $file"
  for value in "$@"; do
    value=$(LC_ALL=C tr -cd '[:alnum:]' <<<"$value") || could_not_run "no_value: tr failed"
    [ -n "$value" ] || could_not_run "no_value: a value has no letter and no digit"
    # grep takes each line of its pattern as a text to look for.
    pieces=${value:0:8}
    for ((i = 1; i + 8 <= ${#value}; i++)); do pieces+=$'\n'${value:i:8}; done
    if gc_grep -F -e "$pieces" <<<"$text"; then
      GC_WHY="it holds a value that must not be shown, or a part of it"
      return 1
    fi
  done
}
# gc_grep ARGUMENT...: whether grep finds something. A grep that fails is COULD NOT RUN, never "not found".
gc_grep() {
  local status=0
  LC_ALL=C grep -q "$@" || status=$?
  [ "$status" -le 1 ] || could_not_run "grep failed (status $status)"
  return "$status"
}
# Each reason of by_ear and no_value is seen, and good texts pass, before any test relies on them.
_gc_try_text_checks() {
  local file=$WORK/text name=$'d\303\251p\303\264t.txt' from_macos=$'de\314\201po\314\202t.txt' value list bad
  printf 'Refused.\nFingerprint: %s:1\nFingerprint: %s:12\nFingerprint: %s:1\n' "$name" "$name" "$from_macos" >"$file"
  by_ear "$file" "$name:1" "$name:12" "$name:1" "$from_macos:1" || could_not_run "by_ear refuses a good text: $GC_WHY"
  if by_ear "$file"; then could_not_run "by_ear accepts an accent outside a fingerprint"; fi
  printf 'Fingerprint: depot.txt:12\n' >"$file"
  for bad in depot.txt:1 pot.txt:12 other.txt:12; do
    if by_ear "$file" "$bad"; then could_not_run "by_ear accepts a text without the fingerprint $bad"; fi
  done
  for bad in '' ' \n' 'a\tb' 'a\033[31mb' 'a\0b' 'a \342\200\246' 'a...' 'a\n---\n'; do
    # shellcheck disable=SC2059 # each text is a printf format
    printf "$bad" >"$file"
    if by_ear "$file"; then could_not_run "by_ear accepts a bad text: $bad"; fi
  done
  for bad in $'\303\251\342\200\246' $'\303\251\e' $'\303\251---'; do
    printf 'Fingerprint: %s\n' "$bad" >"$file"
    if by_ear "$file" "$bad"; then could_not_run "by_ear accepts more than a letter in a fingerprint"; fi
  done

  value=$(fake_text 12) list=$(fake_numbers 16 | paste -sd ' ')
  printf 'A value, %s, is at line 3.\n' "${value:0:7}" >"$file"
  no_value "$file" "$value" "$list" || could_not_run "no_value refuses a good text"
  for bad in "$value" "${value:0:8}" "${value:4}" "${value:0:6}"$'\n  '"${value:6}" "$list" "${list// /, }" "${list// /$'\n'}"; do
    printf 'It is %s.\n' "$bad" >"$file"
    if no_value "$file" "no such value" "$value" "$list"; then could_not_run "no_value misses a value or a part of one"; fi
  done
}

# --- What the tests of the hooks share. One calls hook_setup after gc_setup. start CASE begins a case and finish ends it:
# ok when no check of it went wrong, COULD NOT RUN when it made none. bad REASON: a check of it went wrong.
NL=$'\n'
# hook_setup sets PROGRAM, the program that fcaddet's hook runs, empty without one, and OUT, the file that holds what the
# last command of a check printed.
hook_setup() {
  OUT=$WORK/out
  # git config ends with status 1 when there is no such setting.
  PROGRAM=$(g "$WORK" config --get hook.dothome-secrets.command) || [ $? = 1 ] || could_not_run "git cannot read its settings"
  PROGRAM=${PROGRAM%% *}
  [ -z "$PROGRAM" ] || [ -x "$PROGRAM" ] || could_not_run "the program of the hook is not there: $PROGRAM"
}
start() { CASE=$1 CHECKS=0 BAD=no DIRECT=no EVENT="" AGAIN="" FAULT="" VALUES=(); }
bad() { BAD=yes; wrong "$CASE" "$1"; }
finish() {
  [ "$CHECKS" -gt 0 ] || could_not_run "the case $CASE checks nothing"
  if [ "$BAD" = no ]; then ok "$CASE"; fi
}
# token: sets TOKEN to a new made-up token, which no output may show.
token() { TOKEN=$(fake_token); VALUES+=("$TOKEN"); }
# put REPO PATH [TEXT]: writes TEXT and a line break, or stdin, to that file of the repository, and stages it.
put() { write "$@"; must "$1" add -- "$2"; }
write() {
  mkdir -p "$(dirname "$1/$2")" || could_not_run "cannot make the folder of a file"
  if [ $# -gt 2 ]; then printf '%s\n' "$3"; else cat; fi >"$1/$2" || could_not_run "cannot write a file"
}
# notes VALUE: a text of five lines with VALUE on the third.
notes() { printf 'Notes.\n\nThe packages are at https://packages.example/%s for now.\n\nThe end.\n' "$1"; }
# random BYTES: a NUL byte and then that many random ones.
random() { printf '\0'; head -c "$1" /dev/urandom; }
# marked [PLACE MARK]...: three lines of a text, "docs: x", an empty one, and one of x with each MARK at its PLACE, in bytes
# from the start of the text; the places must grow. gitleaks skips a text with the mark of a tar archive, of a DICOM image
# or of a disc image at the place where it looks for it. MARKS has those places once the check has put an empty line in
# front, as it does first: one byte less for each line more.
declare -A MARKS=([tar]="256 ustar" [dicm]="127 DICM" [iso]="32768 CD001")
marked() {
  local text=$'docs: x\n\n' fill
  while [ $# -gt 0 ]; do
    [ "$1" -ge "${#text}" ] || could_not_run "marked: the places do not grow"
    printf -v fill '%*s' "$(($1 - ${#text}))" ""
    text+=${fill// /x}$2
    shift 2
  done
  printf '%s\n' "$text"
}
# pem KIND: a block of that kind, with a made-up content.
pem() {
  local i
  printf -- '-----BEGIN %s-----\n' "$1"
  for i in 1 2 3 4 5; do fake_text 64; done
  printf -- '-----END %s-----\n' "$1"
}
# example_key: the block of a private key with one line of text inside, far fewer than the 64 characters of a key.
example_key() { printf -- '-----BEGIN PRIVATE KEY-----\nThe key goes here.\n-----END PRIVATE KEY-----\n'; }
# key_examples tps|fps: the texts that gitleaks' own test of its rule private-key takes for a key (tps) or not (fps), each
# followed by a NUL, from the source of the gitleaks that the hooks run.
key_examples() {
  local source
  source=$(gc_index .keyExamples) && [ -f "$source" ] || could_not_run "the test set names no examples of gitleaks"
  LC_ALL=C awk -v want="$1" '
    /^func PrivateKey\(\)/ { inside = 1 }
    inside && /^}/ { inside = 0 }
    inside && $0 ~ ("^\t" want " := \\[\\]string\\{") { list = 1; text = substr($0, index($0, "{") + 1) "\n"; next }
    list && /^\t}/ { list = 0 }
    list { text = text $0 "\n" }
    END { n = split(text, parts, "`"); for (i = 2; i <= n; i += 2) printf "%s%c", parts[i], 0 }
  ' "$source" || could_not_run "awk cannot read the examples of gitleaks"
}
# stopped_while_removing WHAT REPO ARGUMENT...: the program with these arguments, where it reads MANY texts, stopped while it
# removes its temporary folder, and stopped again by another signal while it removes the rest a second time (two of the
# same count as one): it must say only the first, and leave nothing. many_files REPO: puts so many small files there.
MANY=10000
many_files() { seq 1 "$MANY" | split -l 1 -a 3 - "$1/file-" || could_not_run "cannot make $MANY files"; }
stopped_while_removing() {
  local what=$1 repo=$2 pid left=0 second=0 full=no attempt
  shift 2
  event_of "$@"
  for attempt in 1 2 3; do
    CHECKS=$((CHECKS + 1)) STATUS=0 DIRECT=yes left=0 second=0
    env -i -C "$repo" HOME="$GC_HOME" TMPDIR="$WORK/hooks-tmp" "$PROGRAM" "$@" </dev/null >"$OUT" 2>&1 &
    pid=$!
    # Once all the texts are there, until one of them is gone. A folder may go while find looks at it.
    while kill -0 "$pid" 2>/dev/null && [ "$(_texts 2>/dev/null)" -lt "$MANY" ]; do sleep 0.01; done
    while kill -0 "$pid" 2>/dev/null && [ "$(_texts 2>/dev/null)" = "$MANY" ]; do full=yes; done
    # It stands still, so that nothing of this depends on the time.
    if kill -s STOP "$pid" 2>/dev/null; then
      left=$(_texts)
      kill -s TERM "$pid"
      kill -s CONT "$pid"
      # The first try stops at once; once texts go again, the second one runs, and it must not stop.
      while kill -0 "$pid" 2>/dev/null && [ "$(_texts 2>/dev/null)" -ge "$left" ]; do :; done
      if kill -s STOP "$pid" 2>/dev/null; then
        second=$(_texts)
        kill -s INT "$pid"
        kill -s CONT "$pid"
      fi
    fi
    wait "$pid" || STATUS=$?
    if [ "$left" -gt 0 ] && [ "$second" -gt 0 ]; then break; fi
  done
  if [ "$full" = no ]; then
    bad "$what: the check does not write the $MANY texts"
    return
  fi
  [ "$left" -gt 0 ] || could_not_run "$what: the check cannot be stopped before its folder is gone"
  [ "$second" -gt 0 ] || could_not_run "$what: the check cannot be stopped again before the rest of its folder is gone"
  cannot_said "$what" "the check was stopped by SIGTERM"
  left=$(find "$WORK/hooks-tmp" -mindepth 1 | wc -l)
  if [ "$left" -gt 0 ]; then bad "$what: the check left $left files"; rm -rf "${WORK:?}/hooks-tmp/"*; fi
}
_texts() { find "$WORK/hooks-tmp" -mindepth 3 -maxdepth 3 -path '*/scan/*' | wc -l; }
# now: the time in milliseconds.
now() { date +%s%3N || could_not_run "date failed"; }
# must REPO ARGUMENT...: a git command that only prepares a case.
must() {
  g "$@" </dev/null >"$WORK/must.log" 2>&1 || {
    if [ -n "${VALUES+set}" ] && ! no_value "$WORK/must.log" "${VALUES[@]}"; then
      echo "    (what git printed holds a made-up value, so it is not shown)" >&2
    else
      sed 's/^/    /' "$WORK/must.log" >&2
    fi
    could_not_run "git ${*:2:2} failed"
  }
}
# past REPO SUBJECT: commits what is staged without the checks.
past() { must "$1" commit -q --no-verify -m "${2:-docs: before}"; }
# said: prints OUT when it holds none of the values, for the reader of a wrong case.
said() {
  if [ "${#VALUES[@]}" -gt 0 ] && ! no_value "$OUT" "${VALUES[@]}"; then echo "    (what it printed holds a value)"; return 0; fi
  LC_ALL=C sed -n '1,12s/[^ -~]/?/g; 1,12s/^/    /p' "$OUT"
}
# holds WHAT WANTED TEXT: OUT holds that TEXT, or does not when WANTED is empty.
holds() {
  if [ -n "$2" ] && ! gc_grep -F -e "$3" "$OUT"; then bad "$1: it does not say: $3"; fi
  if [ -z "$2" ] && gc_grep -F -e "$3" "$OUT"; then bad "$1: it says, out of place: $3"; fi
}
# going_on REASON: what follows COULD NOT RUN and that REASON: where the fault is, and what to do next. That depends on
# EVENT:
# - commit: git commit;
# - merge: git merge;
# - begun: what finishes a merge, a cherry-pick or a revert. Git gives no sign of whether it is git commit, perhaps with
#   options, or the option --continue, which takes none: the text is for both;
# - reword: a commit that git rebase makes for a new message;
# - push;
# - none: git did not start the program.
# AGAIN is empty, or the options that open the message again, when it is the one of commit-msg: then the text says so.
# FAULT is empty, or where the fault is, for a REASON that does not tell: NO_ROOM or NOT_FETCHED.
NO_ROOM="The computer may have no room or no memory left."
NOT_FETCHED="This is a partial clone, so git may need the remote: try again when the remote answers."
going_on() {
  local fault="The fault is in dothome's checks." pushed=" They must be repaired before the push." next again=""
  local kept="${NL}Git kept the message. To use it, run" yours="with the options that you gave git commit, if any"
  case ${FAULT:-$1} in
    "$NO_ROOM" | "$NOT_FETCHED") fault=$FAULT pushed="" ;;
    *"is not in UTF-8, so nixfmt cannot read it") fault="Save the file in UTF-8, then stage it again." ;;
    "git cannot read the content of "* | "git stopped in the middle of "*)
      # Git itself cannot commit a content that is gone.
      echo "Nothing was checked, so git refuses. The repository may be damaged, which git fsck shows."
      return
      ;;
    # These two do not read the repository.
    "git init failed, "* | "git stripspace failed, "*) ;;
    "git "*" failed, with status 128") fault="The repository may be damaged, which git fsck shows." pushed="" ;;
    *" was killed" | *" was killed on the file "* | "an unexpected FileNotFoundError, "* | "an unexpected IsADirectoryError, "* \
      | "an unexpected MemoryError, "*)
      fault=$NO_ROOM pushed=""
      ;;
    "the check was stopped by "*)
      fault="It was stopped from outside: run the same command again." pushed=""
      case $EVENT in
        merge) fault="It was stopped from outside: to try again, run git commit." ;;
        reword) fault="It was stopped from outside: to try again, run git commit --amend, then git rebase --continue." ;;
      esac
      ;;
  esac
  case $EVENT in
    commit)
      next=" To commit now, add --no-verify: the push checks for secrets again."
      again="$kept the same git commit again, with its own options, and with this in place of the message:$NL$AGAIN"
      ;;
    merge)
      # git commit opens its message by itself.
      next=" To commit now, run git commit --no-verify: the push checks for secrets again."
      next+="${NL}Git kept the message, but a message typed in the editor must be typed again."
      ;;
    begun)
      next=" To commit now, run git commit --no-verify, $yours: the push checks for secrets again."
      again="$kept this command, $yours, but not its message:${NL}git commit $AGAIN"
      ;;
    reword)
      next=" To commit now, run git commit --amend --no-verify, then git rebase --continue: the push checks for secrets again."
      again="$kept this command, then git rebase --continue:${NL}git commit --amend $AGAIN"
      ;;
    push) next=$pushed ;;
    none)
      echo "Nothing was checked."
      return
      ;;
    *) could_not_run "the case $CASE does not say at which event a check could not run" ;;
  esac
  echo "Nothing was checked, so git refuses. $fault$next${AGAIN:+$again}"
}
# cannot_said WHAT REASON: what is printed is COULD NOT RUN with that REASON, and how to go on, and nothing else. REASON is
# a pattern of bash, for the numbers that a case cannot know.
cannot_said() {
  local expected=no next
  next=$(going_on "$2") || exit 2
  # shellcheck disable=SC2053 # REASON is a pattern
  if [[ $(<"$OUT") == "COULD NOT RUN: "$2.$NL$next ]]; then expected=yes; fi
  if [ "$STATUS" -eq 0 ]; then
    bad "$1: it is accepted"
  elif [ "$DIRECT" = yes ] && [ "$STATUS" != 2 ]; then
    said
    bad "$1: the program ends with status $STATUS, not 2"
  elif [ "${#VALUES[@]}" -gt 0 ] && ! no_value "$OUT" "${VALUES[@]}"; then
    bad "$1: $GC_WHY"
  elif [ "$expected" = no ]; then
    said
    bad "$1: it does not say only COULD NOT RUN, \"$2\", and: $next"
  elif ! by_ear "$OUT"; then
    bad "$1: not readable by ear: $GC_WHY"
  fi
}
# event_of ARGUMENT...: sets EVENT, the event at which git starts the program with these arguments, and AGAIN, for the
# message that they name.
event_of() {
  AGAIN=""
  case $#:${1:-} in
    1:secrets | 1:formatting) EVENT=${STATE:-commit} ;;
    2:secrets | 2:commits) EVENT=${STATE:-commit} AGAIN="--no-verify -e -F $2" ;;
    3:secrets) EVENT=push ;;
    *) EVENT=none ;;
  esac
}
# direct FOLDER ARGUMENT...: the program of the hook, started in that folder with the standard input of direct and
# GC_ENV. Sets STATUS and OUT, and DIRECT, as STATUS is then the program's own and not that of git: 1 when it refuses, 2
# when it could not run; and EVENT and AGAIN (event_of).
direct() {
  event_of "${@:2}"
  CHECKS=$((CHECKS + 1)) STATUS=0 DIRECT=yes
  env -i -C "$1" HOME="$GC_HOME" TMPDIR="$WORK/hooks-tmp" "${GC_ENV[@]}" "$PROGRAM" "${@:2}" >"$OUT" 2>&1 || STATUS=$?
}
