#!/usr/bin/env bash
# Test that git refuses a secret at commit, with the hooks that fcaddet declares (git-checks.nix, git-checks/), through
# real commits and merges in new repositories. Every value is made up here.
# - A refused commit must leave HEAD where it was, name each secret once, by its file, line and rule, in order, say what
#   to do, be readable by ear and hold no part of a value.
# - An accepted commit must be made, and the hooks must print nothing.
# - A check that could not run must print one reason, the one that the case names, and how to go on, and no more.
#   The cases broken and git-fails give the hooks a tool that fails in one way.
# The case large is timed, with a limit far above what it takes: run nothing else that keeps all processors or the disk
# busy beside this test, a build or another test battery among them.
# Usage: test-git-checks-commit.sh (no argument).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
source "$(dirname "$0")/lib/git-checks-commit-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-commit-test.sh"
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-commit.sh (no argument)"
CASES=(
  clean token two-secrets numbers-changed old-line allow attributes settings replaced traces skipped-names archive-names
  program-like marked unread p12 name-rule pem key-blocks own-config old-setting long-text binary-limit counted-once
  message message-cut message-kept
  forms partial merge-conflict merge-three not-files names large many-files
  own-hooks off no-terminal detached rebase bare f-caddet broken go-on git-fails arguments nothing-left
)
gc_setup
hook_setup

# --- What the cases use, beside what the two files of scripts/lib give.
# two VALUE VALUE: a text of ten lines, with them on the second and the last. body VALUE: a message with VALUE on its
# third line.
two() { printf 'docs: two\nThe first is at %s now.\n3\n4\n5\n6\n7\n8\n9\nThe second is at %s now.\n' "$1" "$2"; }
body() { printf 'docs: a subject\n\nThe packages are at https://packages.example/%s for now.' "$1"; }
# ordinary FIRST LAST: ordinary lines with these numbers, of 70 bytes or so.
ordinary() { for ((i = $1; i <= $2; i++)); do echo "This is line $i of a long text, with nothing of interest in it."; done; }
# list KIND NUMBER...: a key as a list, one number per line, the first on line 4 and the last on line 19. KIND: nix, or
# yaml, which has no line break at its end. NUMBERS: 16 made-up numbers for it.
list() {
  local kind=$1 text
  shift
  if [ "$kind" = nix ]; then
    printf '{\n  channel = 15;\n  network_key = [\n'
    printf '    %s\n' "$@"
    printf '  ];\n  adapter = "none";\n}\n'
  else
    text=$(printf 'advanced:\n  channel: 15\n  network_key:\n'; printf '    - %s\n' "$@")
    printf '%s' "$text"
  fi
}
# with_old_token NAME: sets repo to a repository with a token in its past, and a change of another line staged: a check
# that works makes every call of its tools, and accepts.
with_old_token() {
  repo=$(new_repo "$1")
  token
  notes "$TOKEN" | put "$repo" notes.txt
  past "$repo"
  notes "$TOKEN" | sed 's/^The end.$/The real end./' | put "$repo" notes.txt
}
mapfile -t NUMBERS < <(fake_numbers 16)
[ "${#NUMBERS[@]}" = 16 ] || could_not_run "cannot make up 16 numbers"
# refused WHAT PLACES REPO ARGUMENT...: the git command is refused for exactly the places of PLACES, in this order, one
# per line.
refused() {
  local what=$1 places=$2 count header found
  shift 2
  attempt "$@"
  count=$(wc -l <<<"$places")
  header="Commit refused: $count possible secrets."
  if [ "$count" = 1 ]; then header="Commit refused: 1 possible secret."; fi
  found=$(awk '/^(File |The message,)/' "$OUT") || could_not_run "awk cannot read what git printed"
  if [ "$STATUS" -eq 0 ] || [ "$MOVED" = yes ]; then
    bad "$what: the commit was made"
    undo "$1"
  elif ! gc_grep -xF -e "$header" "$OUT"; then
    said
    bad "$what: it does not say \"$header\""
  elif [ "$found" != "$places" ]; then
    said
    bad "$what: the places are not \"$places\""
  elif ! by_ear "$OUT"; then
    bad "$what: not readable by ear: $GC_WHY"
  elif [ "${#VALUES[@]}" -gt 0 ] && ! no_value "$OUT" "${VALUES[@]}"; then
    bad "$what: $GC_WHY"
  else
    advised "$what" "$places"
  fi
}
# advised WHAT PLACES: what to do is said for each kind of place, and not for a kind that is not there.
advised() {
  local line="" container="" message=""
  if gc_grep -E '^File .*, line [0-9]+, rule ' <<<"$2"; then line=yes; fi
  if gc_grep -E '^File .*, rule pkcs12-file\.$' <<<"$2"; then container=yes; fi
  if gc_grep -E '^The message, line ' <<<"$2"; then message=yes; fi
  holds "$1" "$line" "put the comment gitleaks:allow on that line, or on the first line of a list"
  holds "$1" "$line" "stage the file again"
  holds "$1" "$container" "usually holds a private key"
  holds "$1" "$container" "--no-verify"
  holds "$1" "$container" "fingerprint"
  holds "$1" "$message" "Git kept it"
  holds "$1" "$message" "-e -F "
  holds "$1" "" "dothome-secrets"
}
# unread PATH: why a file that gitleaks skips, or reads in part, cannot be checked.
unread() { echo "File $1, gitleaks does not read it whole"; }
at() { echo "File $1, line $2, rule ${3:-github-pat}."; }
in_message() { echo "The message, line $1, rule ${2:-github-pat}."; }

# --- One secret, or none.
start clean
repo=$(new_repo clean)
put "$repo" README.md "A clean repository."
accepted "the first commit" "$repo" commit -q -m "docs: first"
put "$repo" README.md "A clean repository, changed."
put "$repo" empty </dev/null
printf 'no line break at the end' | put "$repo" last-line
accepted "an empty file and one without a last line break" "$repo" commit -q -m "docs: second"
accepted "no change of a file" "$repo" commit -q --allow-empty -m "docs: third"
finish

start token
for format in sha1 sha256; do
  repo=$WORK/repos/token-$format
  must "$WORK" init -q -b main --object-format="$format" "$repo"
  token
  notes "$TOKEN" | put "$repo" notes.txt
  refused "$format, the first commit" "$(at notes.txt 3)" "$repo" commit -q -m "docs: first"
  notes nothing | put "$repo" notes.txt
  accepted "$format, the first commit without it" "$repo" commit -q -m "docs: first"
  token
  notes "$TOKEN" | put "$repo" folder/notes.txt
  refused "$format, a new file" "$(at folder/notes.txt 3)" "$repo" commit -q -m "docs: second"
  { notes nothing; notes "$TOKEN"; } | put "$repo" notes.txt
  refused "$format, two files" "$(at folder/notes.txt 3)$NL$(at notes.txt 8)" "$repo" commit -q -m "docs: second"
done
finish

# The lines of a file come in the order of their numbers, not of their digits.
start two-secrets
repo=$(new_repo two-secrets)
token
FIRST=$TOKEN
token
two "$FIRST" "$TOKEN" | put "$repo" notes.txt
refused "in one file" "$(at notes.txt 2)$NL$(at notes.txt 10)" "$repo" commit -q -m "docs: first"
put "$repo" notes.txt "Notes."
two "$FIRST" "$TOKEN" >"$WORK/message"
refused "in the message" "$(in_message 2)$NL$(in_message 10)" "$repo" commit -q -F "$WORK/message"
finish

start numbers-changed
repo=$(new_repo numbers-changed)
VALUES+=("${NUMBERS[*]}")
for kind in nix yaml; do list "$kind" "${NUMBERS[@]}" | put "$repo" "radio.$kind"; done
past "$repo"
for kind in nix yaml; do
  for which in 0 7 15; do
    changed=("${NUMBERS[@]}")
    changed[which]=$(((NUMBERS[which] + 1) % 256))
    list "$kind" "${changed[@]}" | put "$repo" "radio.$kind"
    refused "$kind, number $((which + 1))" "$(at "radio.$kind" 3 key-as-number-list)" "$repo" commit -q -m "fix: the key"
    must "$repo" reset -q --hard
  done
done
finish

start old-line
repo=$(new_repo old-line)
list nix "${NUMBERS[@]}" | put "$repo" radio.nix
token
notes "$TOKEN" | put "$repo" notes.txt
past "$repo"
VALUES+=("${NUMBERS[*]}")
list nix "${NUMBERS[@]}" | sed 's/channel = 15/channel = 20/; s/none/usb/' | put "$repo" radio.nix
notes "$TOKEN" | sed 's/^$/A line beside it./' | put "$repo" notes.txt
accepted "the lines before and after a secret" "$repo" commit -q -m "fix: the radio"
{ echo "A line above all others."; notes "$TOKEN"; } | put "$repo" notes.txt
accepted "a secret that moved down by a line" "$repo" commit -q -m "fix: the notes"
sed -i 's/^The end.$//' "$repo/notes.txt"
must "$repo" add notes.txt
accepted "a line taken out" "$repo" commit -q -m "fix: the notes again"
must "$repo" update-index --chmod=+x notes.txt
accepted "a change of the mode alone" "$repo" commit -q -m "fix: the mode"
# What git shows of the change then holds lines that look like the head of a patch and of its parts.
{ cat "$repo/notes.txt"; echo "@@ -1,9 +1,9 @@"; echo "diff --git a/notes.txt b/notes.txt"; } >"$WORK/patch"
put "$repo" notes.txt <"$WORK/patch"
accepted "a text that holds a patch" "$repo" commit -q -m "docs: a patch"
finish

start allow
repo=$(new_repo allow)
token
notes "$TOKEN # gitleaks:allow" | put "$repo" notes.txt
list nix "${NUMBERS[@]}" | sed 's/\[$/[ # gitleaks:allow/' | put "$repo" radio.nix
accepted "on the line, and on the first line of a list" "$repo" commit -q -m "docs: allowed"
notes "$TOKEN" | put "$repo" notes.txt
refused "the comment taken away" "$(at notes.txt 3)" "$repo" commit -q -m "docs: not allowed any more"
finish

# --- What could hide a secret from the check, or give it wrong lines.
# merging NAME: sets repo to a repository where the merge of the branch other, which holds a token, waits for its commit.
merging() {
  repo=$(new_repo "$1")
  put "$repo" README.md "Two branches."
  past "$repo"
  must "$repo" switch -q -c other
  token
  notes "$TOKEN" | put "$repo" theirs.txt
  past "$repo"
  must "$repo" switch -q main
  must "$repo" merge -q --no-ff --no-commit other
}
# known REPO PATH: commits a text with an old token on line 3. then_new: the same text, with a new token on line 9 and
# another first line, so that the old token stands between two changes.
known() {
  token
  OLD=$TOKEN
  { notes "$OLD"; notes nothing; } | put "$1" "$2"
  past "$1"
}
then_new() {
  token
  { notes "$OLD" | sed '1s/.*/Notes, changed./'; echo "Added."; notes "$TOKEN"; } | put "$1" "$2"
}
start attributes
for where in .gitattributes info/attributes core.attributesFile core.bigFileThreshold; do
  repo=$(new_repo "attributes-${where#*/}")
  known "$repo" notes.txt
  for attribute in -diff binary "diff=none -text"; do
    case $where in
      .gitattributes) echo "* $attribute" | put "$repo" .gitattributes ;;
      info/attributes) echo "* $attribute" >"$repo/.git/info/attributes" ;;
      core.attributesFile)
        echo "* $attribute" >"$WORK/attributes"
        must "$repo" config core.attributesFile "$WORK/attributes"
        must "$repo" config diff.none.binary true
        ;;
      core.bigFileThreshold) must "$repo" config core.bigFileThreshold 10 ;;
    esac
    then_new "$repo" notes.txt
    token
    notes "$TOKEN" | put "$repo" new.txt
    refused "$where, $attribute" "$(at new.txt 3)$NL$(at notes.txt 9)" "$repo" commit -q -m "docs: hidden"
  done
done
finish

# Each setting or variable, alone, with an old token that must not be reported and a new one that must.
start settings
printf '#!%s\necho nothing\n' "$(gc_index .bash)/bash" >"$WORK/nothing"
chmod +x "$WORK/nothing"
repo=$(new_repo settings)
known "$repo" notes.txt
echo "* diff=planted" >"$repo/.git/info/attributes"
then_new "$repo" notes.txt
for setting in color.ui=always color.diff=always diff.context=9 diff.interHunkContext=9 diff.noprefix=true \
  diff.external="$WORK/nothing" diff.planted.command="$WORK/nothing" diff.planted.textconv="$WORK/nothing" \
  diff.algorithm=patience core.abbrev=4 core.quotePath=false diff.renames=false diff.relative=true; do
  refused "$setting" "$(at notes.txt 9)" "$repo" -c "$setting" commit -q -m "docs: a setting"
done
# A file or a folder may have the name of a content or of a commit, which git would then take for either.
for content in HEAD:notes.txt :notes.txt; do
  name=$(g "$repo" rev-parse "$content")
  write "$repo" "$name" "A name."
done
refused "files named as the contents" "$(at notes.txt 9)" "$repo" commit -q -m "docs: names"
name=$(g "$repo" rev-parse HEAD)
write "$repo" "$name" "A name."
refused "a file named as the last commit" "$(at notes.txt 9)" "$repo" commit -q -m "docs: names"
rm "$repo/$name"
write "$repo" "$name/results.txt" "A folder."
refused "a folder named as the last commit" "$(at notes.txt 9)" "$repo" commit -q -m "docs: names"
rm -r "${repo:?}/$name"
# With this one, git shows only what lies below the current folder. Git starts the hooks at the top; the program itself
# may be started elsewhere.
mkdir "$repo/subfolder"
must "$repo" config diff.relative true
refused "diff.relative, from a subfolder" "$(at notes.txt 9)" "$repo/subfolder" commit -q -m "docs: a setting"
if [ -n "$PROGRAM" ]; then
  direct "$repo/subfolder" secrets
  if [ "$STATUS" != 1 ] || ! gc_grep -xF "$(at notes.txt 9)" "$OUT"; then said; bad "started in a subfolder: not refused"; fi
fi
must "$repo" config --unset diff.relative
for variable in GIT_DIFF_OPTS=-u9 GIT_EXTERNAL_DIFF="$WORK/nothing" GIT_LITERAL_PATHSPECS=1 GIT_ICASE_PATHSPECS=1 \
  GITLEAKS_CONFIG=/dev/null LC_ALL=fr_FR.UTF-8 LC_ALL=POSIX PYTHONHOME=/nowhere; do
  GC_ENV=("$variable")
  refused "${variable%%=*}" "$(at notes.txt 9)" "$repo" commit -q -m "docs: a variable"
  GC_ENV=()
done
merging settings-merge
name=$(g "$repo" rev-parse other)
write "$repo" "$name" "A name."
accepted "a file named as the merged commit" "$repo" commit -q -m "Merge the other branch"
finish

# git replace shows another content for a file, and the commit holds the real one.
start replaced
repo=$(new_repo replaced)
token
notes nothing | put "$repo" notes.txt
past "$repo"
notes "$TOKEN" | put "$repo" notes.txt
must "$repo" replace "$(g "$repo" rev-parse :notes.txt)" "$(g "$repo" rev-parse HEAD:notes.txt)"
refused "a replaced content" "$(at notes.txt 3)" "$repo" commit -q -m "docs: replaced"
finish

# The user's GIT_TRACE is for the user's command: the hooks' own calls of git stay out of it.
start traces
repo=$(new_repo traces)
put "$repo" README.md "Traced."
GC_ENV=(GIT_TRACE="$WORK/trace" GIT_TRACE2_EVENT="$WORK/trace2")
accepted "with GIT_TRACE" "$repo" commit -q -m "docs: traced"
GC_ENV=()
for trace in trace trace2; do
  [ -s "$WORK/$trace" ] || could_not_run "git wrote no $trace"
  if gc_grep -E 'diff-index|cat-file' "$WORK/$trace"; then bad "the hooks' calls of git are in $trace"; fi
done
finish

start skipped-names
repo=$(new_repo skipped-names)
places=()
for name in app.broker.yaml assets/logo.svg go.sum.txt node_modules/example/index.js notes.zip package-lock.json yarn.lock; do
  token
  notes "$TOKEN" | put "$repo" "$name"
  places+=("$(at "$name" 3)")
done
refused "files that gitleaks does not read by itself" "$(printf '%s\n' "${places[@]}")" "$repo" commit -q -m "docs: names"
must "$repo" rm -q -r --cached .
value=$(fake_text 20)
VALUES+=("$value")
put "$repo" package-lock.json <<END
{
  "packages": {
    "node_modules/example": {
      "resolved": "https://app:$value@packages.example/example-1.0.0.tgz"
    }
  }
}
END
refused "a password in the address of a package" "$(at package-lock.json 4 password-in-url)" "$repo" commit -q -m "docs: lock"
must "$repo" rm -q -r --cached .
sum() { head -c "$1" /dev/urandom | base64 -w 0; }
for path in go.sum module/go.sum; do
  printf 'github.com/example/%s v1.0.0 h1:%s\n' keyed "$(sum 32)" tokens "$(sum 32)" | put "$repo" "$path"
done
accepted "the checksums of go.sum" "$repo" commit -q -m "docs: checksums"
token
notes "$TOKEN" | put "$repo" notes.txt
printf 'github.com/example/%s v1.0.0 h1:%s\n' keyed "$(sum 32)" | put "$repo" go.sum
refused "beside go.sum" "$(at notes.txt 3)" "$repo" commit -q -m "docs: beside checksums"
finish

# A name that makes gitleaks take the file for an archive: each mark, anywhere in the last part of the path, in capitals
# too. Two files may have the same name in two folders. The rest of the name still counts, for the rules that look at it.
start archive-names
repo=$(new_repo archive-names)
places=()
for mark in 7z br bz2 gz lz lz4 mz rar s2 sz tar xz zip zst zz; do
  for name in "a/notes.$mark" "b/notes.$mark" "c/notes.${mark^^}.txt" "d.$mark/notes.txt"; do
    token
    notes "$TOKEN" | put "$repo" "$name"
    places+=("$(at "$name" 3)")
  done
done
refused "all marks" "$(printf '%s\n' "${places[@]}" | LC_ALL=C sort)" "$repo" commit -q -m "docs: archives"
must "$repo" rm -q -r --cached .
value=$(fake_shape 0123456789)
VALUES+=("$value")
put "$repo" db.tar.tf "administrator_login_password = \"$value\""
refused "a rule for the files of one kind" "$(at db.tar.tf 1 hashicorp-tf-password)" "$repo" commit -q -m "feat: a database"
finish

# gitleaks skips a text that starts like a program or a document.
start program-like
repo=$(new_repo program-like)
places=()
number=0
for mark in MZ %PDF- %!PS '{\rtf' '!<arch>' BZh PK; do
  token
  number=$((number + 1))
  { printf '%s' "$mark"; notes "$TOKEN"; } | put "$repo" "start-$number.txt"
  places+=("$(at "start-$number.txt" 3)")
done
refused "texts that start like another kind of file" "$(printf '%s\n' "${places[@]}")" "$repo" commit -q -m "docs: marks"
finish

# What gitleaks skips for its own reasons, it reads once the check has moved the reason: a text with the mark of another
# kind of file at its place, also where a second or a third empty line in front of it brings another mark to its place,
# and a file in a folder named go.sum. Among other texts with secrets, and in a message; without a secret, all go through.
start marked
repo=$(new_repo marked)
# KINDS: the texts, by their name, with the places and the marks in each.
declare -A KINDS=(
  [tar.txt]=${MARKS[tar]} [dicm.txt]=${MARKS[dicm]} [iso.txt]=${MARKS[iso]}
  [two.txt]="$((127 - 1)) DICM 256 ustar" [three.txt]="$((127 - 1)) DICM 256 ustar $((32768 - 2)) CD001"
)
places=()
for name in "${!KINDS[@]}"; do
  token
  # shellcheck disable=SC2086 # the places and the marks are words
  { marked ${KINDS[$name]}; notes "$TOKEN"; } | put "$repo" "$name"
  places+=("$(at "$name" 6)")
done
for name in a.txt go.sum/notes.txt 'end\' z.txt; do
  token
  notes "$TOKEN" | put "$repo" "$name"
  places+=("$(at "${name//\\/\\\\}" 3)")
done
refused "texts with marks and a folder go.sum, among others" "$(printf '%s\n' "${places[@]}" | LC_ALL=C sort)" \
  "$repo" commit -q -m "docs: marked"
# shellcheck disable=SC2086 # the places and the marks are words
for name in "${!KINDS[@]}"; do { marked ${KINDS[$name]}; notes nothing; } | put "$repo" "$name"; done
for name in a.txt go.sum/notes.txt 'end\' z.txt; do notes nothing | put "$repo" "$name"; done
for name in "${!KINDS[@]}"; do
  token
  # shellcheck disable=SC2086
  { marked ${KINDS[$name]}; notes "$TOKEN"; } >"$WORK/message"
  refused "a message like $name" "$(in_message 6)" "$repo" commit -q --allow-empty --cleanup=verbatim -F "$WORK/message"
  # shellcheck disable=SC2086
  { marked ${KINDS[$name]}; notes nothing; } >"$WORK/message"
  accepted "the same without a secret, and the texts" "$repo" commit -q --allow-empty --cleanup=verbatim -F "$WORK/message"
done
finish

# A text that gitleaks does not read whole, with any number of empty lines in front, is named among others, and so is a
# message. No such text is known: the stand-in unreadable says that gitleaks read less of a folder where a text holds the
# word unreadable.
start unread
configuration=$(gc_index .broken.unreadable)
if [ -z "$configuration" ]; then
  bad "fcaddet has no git-checks for the stand-in unreadable"
  CHECKS=1
else
  unreadable_home=$(new_home unreadable "$configuration")
  repo=$(new_repo unread)
  token
  { echo unreadable; notes "$TOKEN"; } | put "$repo" notes.txt
  GC_HOME=$unreadable_home cannot "a text never read whole" "$(unread notes.txt)" "$repo" commit -q -m "docs: not read"
  for number in 1 2 3 4 5 6; do notes nothing | put "$repo" "many/$number.txt"; done
  # one_of OLD NEW WHERE SHOWN: the same text moved from OLD to NEW, which is WHERE in the list and SHOWN in the reason.
  one_of() {
    must "$repo" mv "$1" "$2"
    GC_HOME=$unreadable_home cannot "the $3 of seven" "$(unread "$4")" "$repo" commit -q -m "docs: not read"
  }
  one_of notes.txt a.txt first a.txt
  one_of a.txt many/3-and.txt fourth many/3-and.txt
  one_of many/3-and.txt $'z\303\251.txt' last 'z\\303\\251.txt'
  refused "the same with gitleaks itself" "$(at $'z\\303\\251.txt' 4)" "$repo" commit -q -m "docs: read"
  must "$repo" rm -q -r --cached .
  { printf 'docs: x\n\nunreadable\n'; echo "At $TOKEN."; } >"$WORK/message"
  KEPT="--no-verify -e -F $repo/.git/COMMIT_EDITMSG" GC_HOME=$unreadable_home cannot "a message never read whole" \
    "The message, gitleaks does not read it whole" \
    "$repo" commit -q --allow-empty --cleanup=verbatim -F "$WORK/message"
fi
finish

start p12
container() { echo "File $1, rule pkcs12-file."; }
repo=$(new_repo p12)
put "$repo" README.md "Certificates."
random 900 | put "$repo" certificate.bin
past "$repo"
random 900 | put "$repo" certs/client.p12
refused "binary" "$(container certs/client.p12)" "$repo" commit -q -m "feat: a certificate"
must "$repo" reset -q --hard
random 900 | put "$repo" $'certs/cl\303\251.p12'
refused "an accent" "$(container 'certs/cl\303\251.p12')" "$repo" commit -q -m "feat: a certificate"
must "$repo" reset -q --hard
random 900 | put "$repo" CLIENT.PFX
put "$repo" text.p12 "Not a certificate."
ln -s README.md "$repo/link.pfx"
must "$repo" add link.pfx
must "$repo" mv certificate.bin moved.p12
token
notes "$TOKEN" | put "$repo" notes.txt
refused "capitals, a link, a moved file and a text, beside a token" \
  "$(container CLIENT.PFX)$NL$(container link.pfx)$NL$(container moved.p12)$NL$(at notes.txt 3)$NL$(container text.p12)" \
  "$repo" commit -q -m "feat: certificates"
must "$repo" reset -q --hard
for name in kept deleted; do random 900 | put "$repo" "$name.p12"; done
past "$repo"
must "$repo" rm -q deleted.p12
random 900 >"$repo/kept.p12"
accepted "one deleted, and one changed but not staged" "$repo" commit -q -m "feat: one certificate less"
must "$repo" add kept.p12
refused "one changed" "$(container kept.p12)" "$repo" commit -q -m "feat: another certificate"
must "$repo" reset -q --hard
must "$repo" switch -q -c other
random 900 | put "$repo" branch.p12
past "$repo"
must "$repo" switch -q main
put "$repo" README.md "Certificates, on main."
past "$repo"
must "$repo" merge -q --no-commit other
accepted "one that the merged branch holds" "$repo" commit -q -m "Merge the other branch"
must "$repo" reset -q --hard HEAD~1
must "$repo" merge -q --no-commit other
random 900 | put "$repo" typed.p12
refused "one added to a merge" "$(container typed.p12)" "$repo" commit -q -m "Merge the other branch"
finish

# A rule on the name alone, other than pkcs12-file, gives no line: gitleaks has none today.
start name-rule
configuration=$(gc_index .broken.nameRule)
if [ -z "$configuration" ]; then
  bad "fcaddet has no git-checks to break"
  CHECKS=1
else
  with_old_token name-rule
  variant_home=$(new_home broken-nameRule "$configuration")
  GC_HOME=$variant_home attempt "$repo" commit -q -m "docs: clean"
  if [ "$STATUS" = 0 ] || ! gc_grep -xF "File notes.txt, rule planted." "$OUT"; then said; bad "it is not refused"; fi
fi
finish

start pem
repo=$(new_repo pem)
pem CERTIFICATE | put "$repo" server.pem
accepted "a certificate" "$repo" commit -q -m "feat: a certificate"
key=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$key")" "$(sed -n 6p <<<"$key")")
{ pem CERTIFICATE; echo "$key"; } | put "$repo" server.pem
refused "a private key after it" "$(at server.pem 8 private-key)" "$repo" commit -q -m "feat: a key"
finish

# --- Blocks of a private key. gitleaks' rule private-key, replaced by two in git-checks/gitleaks-config.nix: private-key
# from a first line to the next last line, and private-key-no-end from a first line to the next first line of any kind.
# An example with fewer than 64 characters inside it takes nothing below it, nor does a first line alone. gitleaks' own
# examples of the rule give the same answers as with its own pattern.
start key-blocks
# blocks FIRST SECOND: a text with these two blocks, the second at line 7 when the first has three lines.
blocks() { printf 'Notes.\n\n%s\n\n%s\n\nThe end.\n' "$1" "$2"; }
# between TEXT: two examples with this line between them.
between() { printf 'Notes.\n\n%s\n%s\n%s\n\nThe end.\n' "$(example_key)" "$1" "$(example_key)"; }
key=$(pem "PRIVATE KEY")
other=$(pem "RSA PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$key")" "$(sed -n 2p <<<"$other")")
repo=$(new_repo key-together)
blocks "$(example_key)" "$key" | put "$repo" server.txt
refused "an example, and a key under it" "$(at server.txt 7 private-key)" "$repo" commit -q -m "feat: a key"
repo=$(new_repo key-filled-in)
blocks "$(example_key)" "$(example_key)" | put "$repo" server.txt
past "$repo"
blocks "$(example_key)" "$key" | put "$repo" server.txt
refused "an example, and a key filled in under it" "$(at server.txt 7 private-key)" "$repo" commit -q -m "feat: a key"
repo=$(new_repo key-between)
between "Below, another one." | put "$repo" server.txt
past "$repo"
between "Below, another one of the same kind." | put "$repo" server.txt
accepted "a change between two examples" "$repo" commit -q -m "docs: examples"
repo=$(new_repo key-two)
printf '%s\n%s\n' "$key" "$other" | put "$repo" server.txt
refused "two keys, one after the other" "$(at server.txt 1 private-key)$NL$(at server.txt 8 private-key)" \
  "$repo" commit -q -m "feat: keys"
repo=$(new_repo key-json)
json=$(pem "RSA PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$json")")
printf '{"key": "%s"}\n' "$(awk '{ printf "%s\\n", $0 }' <<<"$json")" | put "$repo" key.json
refused "a key on one line, in JSON" "$(at key.json 1 private-key)" "$repo" commit -q -m "feat: a key"
mapfile -d '' -t keys < <(key_examples tps)
mapfile -d '' -t others < <(key_examples fps)
{ [ "${#keys[@]}" -gt 0 ] && [ "${#others[@]}" -gt 0 ]; } || could_not_run "gitleaks' test of private-key has no examples"
for text in "${others[@]}"; do [[ $text == *-----BEGIN* ]] || could_not_run "a text without a key of gitleaks has no block"; done
repo=$(new_repo key-gitleaks)
places=()
for i in "${!keys[@]}"; do
  [ "${keys[i]:0:10}" = "-----BEGIN" ] || could_not_run "an example of a key of gitleaks is not one"
  VALUES+=("$(sed -n 2p <<<"${keys[i]}")")
  put "$repo" "key-$i.txt" "${keys[i]}"
  places+=("$(at "key-$i.txt" 1 private-key)")
done
refused "the keys of gitleaks' own test" "$(printf '%s\n' "${places[@]}")" "$repo" commit -q -m "feat: keys"
repo=$(new_repo key-gitleaks-none)
for i in "${!others[@]}"; do put "$repo" "text-$i.txt" "${others[i]}"; done
accepted "the texts without a key of gitleaks' own test" "$repo" commit -q -m "docs: texts"
# Five dashes or more in front of the last line: a patch that removes a key, and a key in comments of SQL.
repo=$(new_repo key-patch)
{ printf 'diff --git a/server.pem b/server.pem\ndeleted file mode 100644\n--- a/server.pem\n+++ /dev/null\n'
  printf '@@ -1,7 +0,0 @@\n'; sed 's/^/-/' <<<"$key"; } | put "$repo" key.patch
refused "a key in a patch that removes it" "$(at key.patch 6 private-key)" "$repo" commit -q -m "feat: a patch"
repo=$(new_repo key-sql)
{ echo 'select 1;'; sed 's/^/--/' <<<"$key"; } | put "$repo" key.sql
refused "a key in comments of SQL" "$(at key.sql 2 private-key)" "$repo" commit -q -m "feat: a key"
# A key without its last line, then another block: each is named.
repo=$(new_repo key-cut)
cut=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$cut")")
{ sed '$d' <<<"$cut"; echo "$other"; } | put "$repo" server.txt
refused "a key without its last line, and one under it" \
  "$(at server.txt 1 private-key-no-end)$NL$(at server.txt 7 private-key)" "$repo" commit -q -m "feat: keys"
# lone ABOVE LINES KEY: ABOVE, then a first line of a key alone, LINES lines of 40 characters, and KEY.
lone() {
  local i
  printf 'Notes.\n%s-----BEGIN PRIVATE KEY-----\n' "$1"
  for ((i = 0; i < $2; i++)); do echo "Some text of forty characters, no dashes"; done
  echo "$3"
}
changed=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$changed")")
# Below 41 or 82 characters of text, the body of a key changes. The same with an example above.
for lines in 1 2 example; do
  above="" count=$lines
  if [ "$lines" = example ]; then above="$(example_key)$NL" count=2; fi
  repo=$(new_repo "key-lone-$lines")
  lone "$above" "$count" "$key" | put "$repo" server.txt
  past "$repo"
  lone "$above" "$count" "$changed" | put "$repo" server.txt
  place=$((3 + count))
  if [ -n "$above" ]; then place=$((place + 3)); fi
  refused "a key under a first line alone ($lines), its body changed" "$(at server.txt "$place" private-key)" \
    "$repo" commit -q -m "feat: another key"
done
# A key wholly new below a first line alone and a gitleaks:allow: private-key takes the key from its own first line,
# where the comment is not.
repo=$(new_repo key-lone-allow)
lone "" 2 "# gitleaks:allow" | put "$repo" server.txt
past "$repo"
lone "" 2 "# gitleaks:allow$NL$key" | put "$repo" server.txt
refused "a key below a first line alone and a gitleaks:allow" "$(at server.txt 6 private-key)" \
  "$repo" commit -q -m "feat: a key"
# Below a first line alone, each branch fills in one example, and the merge keeps both keys.
repo=$(new_repo key-merge-lone)
lone "" 2 "$(example_key)" | put "$repo" server.txt
past "$repo"
must "$repo" branch other
lone "" 2 "$key" | put "$repo" server.txt
past "$repo" "feat: a key"
must "$repo" switch -q other
lone "" 2 "$changed" | put "$repo" server.txt
past "$repo" "feat: another key"
must "$repo" switch -q main
status=0
g "$repo" merge -q --no-edit other >"$WORK/merge.log" 2>&1 || status=$?
[ "$status" = 1 ] || could_not_run "the merge of the two keys has no conflict (status $status)"
lone "" 2 "$key$NL$changed" | put "$repo" server.txt
refused "two keys of two branches below a first line alone, both kept by their merge" "$(at server.txt 12 private-key)" \
  "$repo" commit -q -m "Merge the other branch"
# A key without its last line ends at the first line of the next block of any kind, which that block keeps: below it a
# certificate, or another key without its last line, also below a first line alone. Each key is then named from its own
# first line, and a later change of its body is refused there.
certificate=$(pem CERTIFICATE)
third=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$third")")
# no_end KEY: that key without its last line.
no_end() { sed '$d' <<<"$1"; }
repo=$(new_repo key-cut-certificate)
{ no_end "$cut"; echo "$certificate"; } | put "$repo" server.txt
refused "a key without its last line, and a certificate under it" "$(at server.txt 1 private-key-no-end)" \
  "$repo" commit -q -m "feat: a key"
# later NAME PLACE RULE BEFORE AFTER: BEFORE committed, then AFTER, which changes the body of one key, is refused at PLACE.
later() {
  repo=$(new_repo "$1")
  echo "$4" | put "$repo" server.txt
  past "$repo"
  echo "$5" | put "$repo" server.txt
  refused "$1, the body of a key changed" "$(at server.txt "$2" "$3")" "$repo" commit -q -m "feat: another key"
}
later key-cut-certificate-key 1 private-key-no-end "$(no_end "$cut"; echo "$certificate"; echo Notes.; echo "$other")" \
  "$(no_end "$changed"; echo "$certificate"; echo Notes.; echo "$other")"
later key-cut-two 7 private-key-no-end "$(no_end "$cut"; no_end "$changed"; echo "$other")" \
  "$(no_end "$cut"; no_end "$third"; echo "$other")"
later key-lone-cut 5 private-key-no-end "$(lone "" 2 "$(no_end "$changed")"; echo "$other")" \
  "$(lone "" 2 "$(no_end "$third")"; echo "$other")"
# A last line with no line break after it, the first line of the next key on the same line, as cat puts two files
# together: private-key ends at the first, and the second keeps its first line.
later key-joined 7 private-key "$(printf '%s' "$key"; echo "$changed")" "$(printf '%s' "$key"; echo "$third")"
finish

# The repository's own files about gitleaks change nothing, nor does the configuration in the environment.
start own-config
repo=$(new_repo own-config)
token
notes "$TOKEN" | put "$repo" notes.txt
configuration='[allowlist]
paths = [".*"]'
for file in .gitleaks.toml gitleaks.toml; do write "$repo" "$file" "$configuration"; done
# The last two are where the check puts its copy of the file.
for path in notes.txt ./notes.txt scan/0/notes.txt ./scan/0/notes.txt; do
  for line in 3 4; do echo "$path:github-pat:$line"; done
done | write "$repo" .gitleaksignore
refused "not tracked" "$(at notes.txt 3)" "$repo" commit -q -m "docs: allowed by the repository"
must "$repo" add .
refused "staged" "$(at notes.txt 3)" "$repo" commit -q -m "docs: allowed by the repository"
GC_ENV=(GITLEAKS_CONFIG="$repo/.gitleaks.toml" GITLEAKS_CONFIG_TOML="$configuration")
refused "in the environment" "$(at notes.txt 3)" "$repo" commit -q -m "docs: allowed by the environment"
GC_ENV=()
finish

# gitleaks reads a text in parts of some 100,000 bytes. This one has several, with an old token in the first, and near its
# end another old one and then a new one.
# An old setting in the user's own configuration makes git print a warning at each command: the check is the same.
start old-setting
WARNING="warning: core.fsyncObjectFiles is deprecated; use core.fsync instead"
old_home=$(new_home old-setting "$GC_CONFIG")
printf '[core]\n\tfsyncObjectFiles = true\n' >>"$old_home/.gitconfig" || could_not_run "cannot write the old setting"
repo=$(new_repo old-setting)
GC_HOME=$old_home g "$repo" status >/dev/null 2>"$WORK/warning" || could_not_run "git status fails with the old setting"
gc_grep -xF -e "$WARNING" "$WORK/warning" || could_not_run "git gives no warning for the old setting"
token
notes "$TOKEN" | put "$repo" notes.txt
GC_HOME=$old_home refused "a secret" "$(at notes.txt 3)" "$repo" commit -q -m "docs: notes"
notes nothing | put "$repo" notes.txt
GC_HOME=$old_home attempt "$repo" commit -q -m "docs: notes"
if [ "$STATUS" -ne 0 ] || [ "$MOVED" = no ]; then
  said
  bad "no secret: the commit was not made (status $STATUS)"
elif gc_grep -v -xF -e "$WARNING" "$OUT"; then
  said
  bad "no secret: something else than git's warning was printed"
fi
finish

start long-text
repo=$(new_repo long-text)
token
FIRST=$TOKEN
token
SECOND=$TOKEN
{ notes "$FIRST"; ordinary 6 5000; notes "$SECOND"; } | put "$repo" notes.txt
past "$repo"
token
{ notes "$FIRST"; ordinary 6 5000; notes "$SECOND"; notes "$TOKEN"; } | put "$repo" notes.txt
refused "near the end" "$(at notes.txt 5008)" "$repo" commit -q -m "docs: a long text"
finish

# A file is binary, and not read, with a NUL byte in its first 8,000.
start binary-limit
repo=$(new_repo binary-limit)
token
# with_nul OFFSET: a text whose byte at that offset, counted from 0, is NUL.
with_nul() {
  local text
  text=$(notes "$TOKEN"; printf 'x%.0s' $(seq 1 "$1"))
  printf '%s\0\n' "${text:0:$1}"
}
with_nul 8000 | put "$repo" text
with_nul 7999 | put "$repo" binary
refused "a NUL byte after the first 8,000, and one in them" "$(at text 3)" "$repo" commit -q -m "docs: two files"
finish

# gitleaks reports this password twice: as it stands, and again once it has decoded it.
start counted-once
repo=$(new_repo counted-once)
value=$(fake_text 24 | tr -d '\n' | base64 -w 0)
VALUES+=("$value")
put "$repo" service.yaml "database: postgres://app:$value@db.example/app"
refused "a password that is also base64" "$(at service.yaml 1 password-in-url)" "$repo" commit -q -m "feat: a database"
finish

# --- The message.
start message
repo=$(new_repo message)
put "$repo" README.md "Messages."
past "$repo"
put "$repo" README.md "Messages, changed."
token
refused "in the body" "$(in_message 3)" "$repo" commit -q -m "$(body "$TOKEN")"
refused "in a line that git takes out" "$(in_message 3)" "$repo" commit -q -m "docs: a subject$NL$NL# at $TOKEN"
refused "beside gitleaks:allow" "$(in_message 3)" "$repo" commit -q -m "$(body "$TOKEN gitleaks:allow")"
refused "in a message that starts with MZ" "$(in_message 1)" "$repo" commit -q -m "MZ at $TOKEN"
printf 'docs: a subject\n\nAt %s' "$TOKEN" >"$WORK/message"
refused "in the last line, without a line break" "$(in_message 3)" "$repo" commit -q --cleanup=verbatim -F "$WORK/message"
put "$repo" notes.txt "https://packages.example/$TOKEN"
refused "also in a file, which comes first" "$(at notes.txt 1)" "$repo" commit -q -m "$(body "$TOKEN")"
must "$repo" rm -q --cached notes.txt
accepted "none" "$repo" commit -q -m "$(body nothing)"
finish

# git commit -v puts the changes in the message, below a line where git cuts them off: here the old token, taken out.
start message-cut
repo=$(new_repo message-cut)
put "$repo" README.md "Messages."
past "$repo"
for mark in '#' ';' '//'; do
  token
  notes "$TOKEN" | put "$repo" notes.txt
  past "$repo"
  notes nothing | put "$repo" notes.txt
  must "$repo" config core.commentString "$mark"
  editor typed '1i docs: typed'
  accepted "the comment mark $mark" "$repo" -c core.editor="$EDITOR" commit -q -v
done
must "$repo" config --unset core.commentString
token
put "$repo" README.md "Messages, changed."
editor typed "1i docs: typed $TOKEN"
refused "above the cut" "$(in_message 1)" "$repo" -c core.editor="$EDITOR" commit -q -v
printf 'docs: a subject\n\n# ------------------------ >8 ------------------------ is the cut line.\nAt %s\n' "$TOKEN" >"$WORK/message"
refused "below a line with words after the cut line" "$(in_message 4)" "$repo" commit -q --cleanup=verbatim -F "$WORK/message"
finish

# The command that the refusal gives commits the message once the token is out of it. Each in a folder whose name needs
# quoting.
start message-kept
editor typed ""
editor without 's/ghp_[0-9A-Za-z]{36}/nothing/'
MENDER=$EDITOR
for name in "plain" "it's a space" $'d\303\251p\303\264t d\'ici'; do
  repo=$(new_repo "kept $name")
  put "$repo" folder/notes.txt "Notes."
  past "$repo"
  put "$repo" folder/notes.txt "Notes, changed."
  token
  refused "$name, subfolder" "$(in_message 3)" "$repo/folder" commit -q -m "$(body "$TOKEN")"
  holds "$name, subfolder" "" "-v -e"
  retried "$name, subfolder" "$repo" "$repo/folder" "$(body nothing)"
  left=$(g "$repo" status --porcelain)
  if [ -n "$left" ]; then bad "$name, subfolder: the commit does not hold the change"; fi
done
put "$repo" folder/notes.txt "Notes, changed before the amended commit."
refused "--amend" "$(in_message 3)" "$repo" commit -q --amend -m "$(body "$TOKEN")"
retried "--amend" "$repo" "$repo" "$(body nothing)" --amend
count=$(g "$repo" rev-list --count HEAD)
if [ "$count" != 2 ]; then bad "--amend: it added a commit"; fi
write "$repo" folder/notes.txt "Notes, changed again."
refused "-a" "$(in_message 3)" "$repo" commit -q -a -m "$(body "$TOKEN")"
retried "-a" "$repo" "$repo" "$(body nothing)" -a
left=$(g "$repo" status --porcelain)
if [ -n "$left" ]; then bad "-a: the commit does not hold the change"; fi
put "$repo" folder/notes.txt "Notes, changed a third time."
editor typed "1i docs: typed $TOKEN"
# The setting, not the option: the command itself must then hold -v, or the changes would go into the message.
refused "-v" "$(in_message 1)" "$repo" -c core.editor="$WORK/editor-typed" -c commit.verbose=true commit -q
retried "-v" "$repo" "$repo" "docs: typed nothing"
must "$repo" switch -q -c other
put "$repo" other.txt "Other."
past "$repo"
must "$repo" switch -q main
put "$repo" main.txt "Main."
past "$repo"
list=$(merged "$repo" other)
refused "git merge" "$(in_message 3)" "$repo" merge -q -m "$(body "$TOKEN")" other
holds "git merge" yes "typed in the editor must be typed again"
if ! gc_grep -E '^git commit -e -F ' "$OUT"; then bad "git merge: it does not give the whole command"; fi
retried "git merge" "$repo" "$repo" "$(body nothing)$NL$NL$list"
parents=$(g "$repo" log -1 --format=%P)
if [ "$(wc -w <<<"$parents")" != 2 ]; then bad "git merge: the commit is not a merge"; fi
must "$repo" worktree add -q "$WORK/repos/kept elsewhere" -b elsewhere
put "$WORK/repos/kept elsewhere" elsewhere.txt "Elsewhere."
refused "a linked worktree" "$(in_message 3)" "$WORK/repos/kept elsewhere" commit -q -m "$(body "$TOKEN")"
retried "a linked worktree" "$WORK/repos/kept elsewhere" "$WORK/repos/kept elsewhere" "$(body nothing)"
finish

# --- What is committed, not what lies in the working folder.
start forms
repo=$(new_repo forms)
put "$repo" folder/notes.txt "Notes."
put "$repo" other.txt "Other."
past "$repo"
token
notes "$TOKEN" | write "$repo" folder/notes.txt
refused "-a" "$(at folder/notes.txt 3)" "$repo" commit -q -a -m "docs: all"
refused "-a from a subfolder" "$(at folder/notes.txt 3)" "$repo/folder" commit -q -a -m "docs: all"
refused "a file" "$(at folder/notes.txt 3)" "$repo" commit -q -m "docs: one" folder/notes.txt
refused "a file from a subfolder" "$(at folder/notes.txt 3)" "$repo/folder" commit -q -m "docs: one" notes.txt
must "$repo" add folder/notes.txt
refused "staged, from a subfolder" "$(at folder/notes.txt 3)" "$repo/folder" commit -q -m "docs: staged"
refused "--amend" "$(at folder/notes.txt 3)" "$repo" commit -q --amend -m "docs: amended"
write "$repo" other.txt "Other, changed."
accepted "another file than the one staged" "$repo" commit -q -m "docs: other" other.txt
must "$repo" worktree add -q "$WORK/repos/linked" -b linked
notes "$TOKEN" | put "$WORK/repos/linked" folder/linked.txt
refused "a linked worktree" "$(at folder/linked.txt 3)" "$WORK/repos/linked/folder" commit -q -m "docs: linked"
finish

start partial
repo=$(new_repo partial)
put "$repo" notes.txt "Notes."
past "$repo"
put "$repo" notes.txt "Notes, changed."
token
notes "$TOKEN" | write "$repo" notes.txt
notes "$TOKEN" | write "$repo" untracked.txt
accepted "only in the working folder" "$repo" commit -q -m "docs: a part"
must "$repo" add notes.txt
write "$repo" notes.txt "Notes, changed again."
refused "only staged" "$(at notes.txt 3)" "$repo" commit -q -m "docs: the other part"
put "$repo" notes.txt "Notes, changed again."
for name in later.p12 later.txt; do notes "$TOKEN" | write "$repo" "$name"; done
must "$repo" add -N later.p12 later.txt
accepted "files announced with git add -N" "$repo" commit -q -m "docs: without the announced files"
finish

start merge-conflict
repo=$(new_repo merge-conflict)
put "$repo" notes.txt "Notes."
past "$repo"
must "$repo" switch -q -c other
token
{ notes "$TOKEN"; echo "From the other branch."; } | put "$repo" notes.txt
token
THEIRS=$TOKEN
notes "$THEIRS" | put "$repo" theirs.txt
past "$repo"
must "$repo" switch -q main
token
OURS=$TOKEN
notes "$OURS" | put "$repo" ours.txt
put "$repo" notes.txt "Notes, on main."
past "$repo"
status=0
g "$repo" merge other >"$WORK/merge.log" 2>&1 || status=$?
[ "$status" = 1 ] || could_not_run "the merge has no conflict (status $status)"
if [ -n "$PROGRAM" ]; then
  STATE=begun direct "$repo" secrets
  cannot_said "a file whose conflict is not resolved" \
    "git lists a staged file with the mode 000000, which the check does not know"
fi
{ echo "Both."; sed '/^[<=>]/d' "$repo/notes.txt"; } | put "$repo" both.txt
must "$repo" rm -q --cached both.txt
put "$repo" notes.txt <"$repo/both.txt"
token
{ cat "$repo/both.txt"; notes "$TOKEN"; } | put "$repo" notes.txt
lines=$(grep -cF '' "$repo/both.txt")
refused "a token typed in the resolution" "$(at notes.txt $((lines + 3)))" "$repo" commit -q -m "Merge the other branch"
put "$repo" typed.txt "https://packages.example/$TOKEN"
put "$repo" notes.txt <"$repo/both.txt"
refused "a token in a file added to the merge" "$(at typed.txt 1)" "$repo" commit -q -m "Merge the other branch"
must "$repo" rm -q -f typed.txt
accepted "the tokens of both branches" "$repo" commit -q -m "Merge the other branch"
parents=$(g "$repo" log -1 --format=%P)
if [ "$(wc -w <<<"$parents")" != 2 ]; then bad "the commit is not a merge"; fi
merging merge-worktree
must "$repo" merge --abort
must "$repo" worktree add -q "$WORK/repos/merge-linked" -b linked
repo=$WORK/repos/merge-linked
must "$repo" merge -q --no-ff --no-commit other
accepted "the token of the other branch, in a linked worktree" "$repo" commit -q -m "Merge the other branch"
finish

# A merge of three branches is finished by git commit after --no-commit.
start merge-three
repo=$(new_repo merge-three)
put "$repo" README.md "Three branches."
past "$repo"
for branch in second third; do
  must "$repo" switch -q -c "$branch" main
  token
  notes "$TOKEN" | put "$repo" "$branch.txt"
  past "$repo"
done
must "$repo" switch -q main
token
notes "$TOKEN" | put "$repo" first.txt
past "$repo"
for wanted in refused accepted; do
  must "$repo" merge -q --no-commit second third
  [ "$(wc -l <"$repo/.git/MERGE_HEAD")" = 2 ] || could_not_run "git does not merge three branches"
  if [ "$wanted" = refused ]; then
    token
    notes "$TOKEN" | put "$repo" typed.txt
    refused "a token added to the merge" "$(at typed.txt 3)" "$repo" commit -q -m "Merge two branches"
    must "$repo" reset -q --hard
  else
    accepted "the tokens of the three branches" "$repo" commit -q -m "Merge two branches"
  fi
done
finish

# --- Which files, and their names.
start not-files
repo=$(new_repo not-files)
token
KNOWN=$TOKEN
for name in deleted moved changed-and-moved to-link; do { notes "$KNOWN"; echo "This is $name."; } | put "$repo" "$name"; done
put "$repo" target "Target."
ln -s target "$repo/to-file"
must "$repo" add to-file
past "$repo"
must "$repo" rm -q deleted
mkdir "$repo/now"
must "$repo" mv moved now/moved
must "$repo" mv changed-and-moved now/changed
sed -i 's/^The end.$/The real end./' "$repo/now/changed"
must "$repo" add now/changed
must "$repo" update-index --add --cacheinfo "160000,$(g "$repo" rev-parse HEAD),submodule"
ln -s "https://packages.example/$KNOWN" "$repo/link"
must "$repo" add link
accepted "a submodule, a link, a deletion, two moved files" "$repo" commit -q -m "chore: files"
put "$repo" zz-notes.txt "Notes."
past "$repo"
rm "$repo/to-link" "$repo/to-file"
ln -s target "$repo/to-link"
write "$repo" to-file "Target."
must "$repo" add to-link to-file
token
notes "$TOKEN" | put "$repo" zz-notes.txt
refused "a file becomes a link, a link a file, beside a token" "$(at zz-notes.txt 3)" "$repo" commit -q -m "chore: kinds"
must "$repo" reset -q --hard
# The same text, as the target of a link and then as the text of a file.
rm "$repo/link"
printf 'https://packages.example/%s' "$KNOWN" | put "$repo" link
refused "a link becomes a file with its text" "$(at link 1)" "$repo" commit -q -m "chore: a file"
must "$repo" reset -q --hard
# A file becomes a folder: it moves into it, beside a new file with another secret.
must "$repo" mv now/moved temporary
must "$repo" mv now/changed now/moved
must "$repo" mv temporary kept
past "$repo"
must "$repo" mv kept temporary
must "$repo" mv temporary kept.d
mkdir "$repo/kept"
must "$repo" mv kept.d kept/first
echo "One more line." >>"$repo/kept/first"
must "$repo" add kept
{ notes nothing; notes nothing; notes nothing; } | put "$repo" kept/second
accepted "a file moves into a folder of its name" "$repo" commit -q -m "chore: a folder"
must "$repo" config diff.renames copies
put "$repo" copy <"$repo/kept/first"
echo "One more line." >>"$repo/kept/first"
must "$repo" add kept/first
refused "a copy of a file with a known secret" "$(at copy 3)" "$repo" commit -q -m "chore: a copy"
finish

start names
repo=$(new_repo names)
put "$repo" README.md "Names."
past "$repo"
declare -A shown=(
  ['a space.txt']='a space.txt'
  [$'d\303\251p\303\264t/\303\251t\303\251.txt']='d\303\251p\303\264t/\303\251t\303\251.txt'
  [$'line\nbreak.txt']='line\nbreak.txt'
  [$'tab\tand \e[31mred.txt']='tab\tand \033[31mred.txt'
  [$'not-utf-8-\377.txt']='not-utf-8-\377.txt'
  [$'not-utf-8-\377/notes.zip']='not-utf-8-\377/notes.zip'
  ['back\slash.txt']='back\\slash.txt'
  ['-option.txt']='-option.txt'
  ['*.txt']='*.txt'
  [':(top)top.txt']=':(top)top.txt'
)
for name in "${!shown[@]}"; do
  token
  notes "$TOKEN" | write "$repo" "$name"
  GC_ENV=(GIT_LITERAL_PATHSPECS=1)
  must "$repo" add -- "$name"
  GC_ENV=()
  refused "a new file, ${shown[$name]}" "$(at "${shown[$name]}" 3)" "$repo" commit -q -m "docs: a name"
  past "$repo"
  token
  { notes nothing; notes "$TOKEN"; } | write "$repo" "$name"
  refused "a known file, ${shown[$name]}" "$(at "${shown[$name]}" 8)" "$repo" commit -q -a -m "docs: a name"
  must "$repo" reset -q --hard
done
finish

start large
repo=$(new_repo large)
random 20000000 | put "$repo" large.bin
before=$(now)
accepted "20 MB" "$repo" commit -q -m "feat: a large file"
took=$(($(now) - before))
echo "    a commit of a binary file of 20 MB takes $took ms"
if [ "$took" -gt 3000 ]; then bad "it takes $took ms, more than 3 seconds"; fi
finish

# The names, in all, are longer than a command may take: a quarter of the stack limit, which is set to the usual 8 MB, as
# a machine with a higher one takes more.
start many-files
repo=$(new_repo many-files)
long=$(printf 'folder%.0s' {1..30})
folder=$long/$long/$long
ulimit -S -s 8192 || could_not_run "cannot set the stack limit"
limit=$(getconf ARG_MAX) || could_not_run "getconf does not say how long a command may be"
name=$folder/$long-10000.txt
[ "$((3000 * ${#name}))" -gt "$limit" ] || could_not_run "3,000 names of ${#name} bytes fit in a command, of $limit bytes"
mkdir -p "$repo/$folder" || could_not_run "cannot make a folder"
for ((i = 10000; i < 13000; i++)); do echo "File $i." >"$repo/$folder/$long-$i.txt"; done
must "$repo" add .
token
notes "$TOKEN" | put "$repo" notes.txt
before=$(now)
refused "3,000 new files" "$(at notes.txt 3)" "$repo" commit -q -m "feat: many files"
echo "    the check of 3,000 new files takes $(($(now) - before)) ms"
put "$repo" notes.txt "Notes."
past "$repo"
for ((i = 10000; i < 13000; i++)); do echo "File $i, changed." >"$repo/$folder/$long-$i.txt"; done
before=$(now)
accepted "3,000 changed files" "$repo" commit -q -a -m "feat: many changes"
echo "    the commit of 3,000 changed files takes $(($(now) - before)) ms"
# The same again, with a git that counts its calls. The case git-fails says how many there are for a commit of one file.
configuration=$(gc_index .broken.git)
if [ -z "$configuration" ]; then
  bad "fcaddet has no git-checks whose calls of git could be counted"
else
  git_home=$(new_home counting-git "$configuration")
  for ((i = 10000; i < 13000; i++)); do echo "File $i, changed again." >"$repo/$folder/$long-$i.txt"; done
  : >"$WORK/calls"
  GC_ENV=(CHECKS_TEST_FAIL=none CHECKS_TEST_CALLS="$WORK/calls")
  GC_HOME=$git_home accepted "3,000 changed files, counted" "$repo" commit -q -a -m "feat: many changes again"
  GC_ENV=()
  calls=$(wc -l <"$WORK/calls")
  if [ "$calls" -lt 1 ] || [ "$calls" -gt 20 ]; then bad "the hooks call git $calls times for 3,000 changed files"; fi
fi
finish

# --- Where the hooks run.
start own-hooks
for where in .git/hooks own-hooks; do
  repo=$(new_repo "with-${where##*/}")
  mkdir -p "$repo/$where"
  for event in pre-commit commit-msg; do
    printf '#!%s\necho run >>%q\n' "$(gc_index .bash)/bash" "$repo/.git/$event-ran" >"$repo/$where/$event"
    chmod +x "$repo/$where/$event"
  done
  if [ "$where" = own-hooks ]; then must "$repo" config core.hooksPath own-hooks; fi
  token
  notes "$TOKEN" | put "$repo" notes.txt
  refused "$where" "$(at notes.txt 3)" "$repo" commit -q -m "docs: first"
  if [ ! -e "$repo/.git/pre-commit-ran" ]; then bad "$where: the repository's own hook did not run, on a refused commit"; fi
  rm -f "$repo/.git/pre-commit-ran"
  put "$repo" notes.txt "Notes."
  accepted "$where" "$repo" commit -q -m "docs: first"
  for event in pre-commit commit-msg; do
    if [ ! -e "$repo/.git/$event-ran" ]; then bad "$where: the repository's own $event hook did not run"; fi
  done
done
finish

start off
repo=$(new_repo off)
must "$repo" config hook.dothome-secrets.enabled false
token
notes "$TOKEN" | put "$repo" notes.txt
accepted "turned off" "$repo" commit -q -m "$(body "$TOKEN")"
repo=$(new_repo on)
notes "$TOKEN" | put "$repo" notes.txt
refused "another repository" "$(at notes.txt 3)" "$repo" commit -q -m "docs: first"
finish

# Without a terminal, and with an input that never ends: a git that takes more than 60 seconds ends with status 124.
start no-terminal
repo=$(new_repo no-terminal)
mkfifo "$WORK/never" || could_not_run "cannot make a pipe"
{ timeout_path=$(command -v timeout) && setsid_path=$(command -v setsid); } || could_not_run "timeout or setsid is not on PATH"
printf '#!%s\nexec %q 60 %q --wait %q "$@" <>%q\n' \
  "$(gc_index .bash)/bash" "$timeout_path" "$setsid_path" "$GC_GIT" "$WORK/never" >"$WORK/git-no-terminal"
chmod +x "$WORK/git-no-terminal"
put "$repo" notes.txt "Notes."
GC_GIT=$WORK/git-no-terminal accepted "a clean commit" "$repo" commit -q -m "docs: no terminal"
token
notes "$TOKEN" | put "$repo" notes.txt
GC_GIT=$WORK/git-no-terminal refused "a token" "$(at notes.txt 3)" "$repo" commit -q -m "docs: no terminal"
finish

start detached
repo=$(new_repo detached)
put "$repo" notes.txt "Notes."
past "$repo"
must "$repo" switch -q --detach
put "$repo" notes.txt "Notes, changed."
accepted "a clean commit" "$repo" commit -q -m "docs: detached"
token
notes "$TOKEN" | put "$repo" notes.txt
refused "a token" "$(at notes.txt 3)" "$repo" commit -q -m "docs: detached"
finish

# A commit made by hand while a rebase has stopped, and the end of a cherry-pick that had a conflict.
start rebase
for command in rebase cherry-pick; do
  repo=$(new_repo "stopped-$command")
  put "$repo" notes.txt "Notes."
  past "$repo"
  must "$repo" switch -q -c other
  put "$repo" notes.txt "Notes, on the other branch."
  past "$repo"
  must "$repo" switch -q main
  put "$repo" notes.txt "Notes, on main."
  past "$repo"
  status=0
  if [ "$command" = rebase ]; then
    must "$repo" switch -q other
    g "$repo" rebase main >"$WORK/stopped.log" 2>&1 || status=$?
    finish_it=(commit -q -m "docs: by hand")
  else
    g "$repo" cherry-pick other >"$WORK/stopped.log" 2>&1 || status=$?
    finish_it=(-c core.editor=true cherry-pick --continue)
  fi
  [ "$status" = 1 ] || could_not_run "the $command does not stop (status $status)"
  token
  notes "$TOKEN" | put "$repo" notes.txt
  refused "$command, a token in the resolution" "$(at notes.txt 3)" "$repo" "${finish_it[@]}"
  put "$repo" notes.txt "Notes, on both."
  attempt "$repo" "${finish_it[@]}"
  if [ "$STATUS" != 0 ] || [ "$MOVED" = no ]; then said; bad "$command: a clean resolution is not committed"; fi
done
finish

# A bare repository with a working folder elsewhere, as for the files of a HOME.
start bare
must "$WORK" init -q --bare -b main "$WORK/repos/bare.git"
mkdir "$WORK/repos/bare"
repo=$WORK/repos/bare
GC_ENV=(GIT_DIR="$WORK/repos/bare.git" GIT_WORK_TREE="$repo")
put "$repo" notes.txt "Notes."
accepted "a clean commit" "$repo" commit -q -m "docs: bare"
token
notes "$TOKEN" | put "$repo" notes.txt
refused "a token" "$(at notes.txt 3)" "$repo" commit -q -m "docs: bare"
GC_ENV=()
finish

start f-caddet
configuration=$(gc_index .config.f_caddet)
if [ -z "$configuration" ]; then
  bad "f-caddet has no git configuration"
  CHECKS=1
else
  other_home=$(new_home f_caddet "$configuration")
  repo=$(new_repo f-caddet)
  token
  notes "$TOKEN" | put "$repo" notes.txt
  GC_HOME=$other_home refused "a token" "$(at notes.txt 3)" "$repo" commit -q -m "docs: first"
fi
finish

# --- A tool that fails.
# What each stand-in of scripts/test-git-checks.nix makes the check say.
declare -A REASONS=(
  [missing]="gitleaks cannot be started"
  [errorStatus]="gitleaks failed, with status 1"
  [otherStatus]="gitleaks failed, with status 3"
  [errorLine]="gitleaks reports an error"
  [ownLine]="gitleaks reports an error"
  [fatalLine]="gitleaks reports an error"
  [noReport]="gitleaks gives no report that can be read"
  [cutReport]="gitleaks gives no report that can be read"
  [emptyReport]="gitleaks' status and its report do not say the same"
  [silentFinding]="gitleaks' status and its report do not say the same"
  [noCount]="gitleaks does not say how much it read"
  [emptyPatch]="git does not show the lines that a staged file changes"
  [doublePatch]="git does not show the lines that a staged file changes"
  [cutContent]="git stopped in the middle of a staged file"
  [oddMode]="git lists a staged file with the mode 100600, which the check does not know"
  [gitleaksKilled]="gitleaks was killed"
  [gitKilled]="git diff-index was killed"
  [gitUsage]="git diff-index failed, with status 129"
)
start broken
echo "docs: clean" >"$WORK/message"
for variant in missing errorStatus otherStatus errorLine ownLine fatalLine noReport emptyReport cutReport silentFinding \
  noCount gitleaksKilled; do
  configuration=$(gc_index ".broken.$variant")
  if [ -z "$configuration" ]; then bad "$variant: fcaddet has no git-checks to break"; CHECKS=1; continue; fi
  variant_home=$(new_home "broken-$variant" "$configuration")
  with_old_token "broken-$variant"
  program=$(GC_HOME=$variant_home g "$repo" config --get hook.dothome-secrets.command) || could_not_run "$variant has no hook"
  # Started without git: in a commit, one hook could accept and the other refuse in its place, with the same reason.
  PROGRAM=${program%% *} direct "$repo" secrets
  cannot_said "$variant, at pre-commit" "${REASONS[$variant]}"
  PROGRAM=${program%% *} direct "$repo" secrets "$WORK/message"
  cannot_said "$variant, at commit-msg" "${REASONS[$variant]}"
done
# In real commits: a gitleaks that reads less than it was given, where the reason tells which hook refused, then one that
# does so only when it is given several files, which commit-msg never gives.
for variant in skippedFile skippedTogether; do
  configuration=$(gc_index ".broken.$variant")
  if [ -z "$configuration" ]; then bad "$variant: fcaddet has no git-checks to break"; continue; fi
  variant_home=$(new_home "broken-$variant" "$configuration")
  with_old_token "broken-$variant"
  if [ "$variant" = skippedFile ]; then
    GC_HOME=$variant_home cannot "$variant, at pre-commit" "$(unread notes.txt)" "$repo" commit -q -m "docs: clean"
    must "$repo" reset -q --hard
    KEPT="--no-verify -e -F $repo/.git/COMMIT_EDITMSG" GC_HOME=$variant_home cannot "$variant, at commit-msg" \
      "The message, gitleaks does not read it whole" "$repo" commit -q --allow-empty -m "docs: clean"
  else
    put "$repo" other.txt "Other."
    GC_HOME=$variant_home cannot "$variant" "gitleaks read 1 bytes of the +([0-9]) it was given" \
      "$repo" commit -q -m "docs: clean"
  fi
done
finish

# What to do then, as the text of COULD NOT RUN says it: the same git command with --no-verify, git commit --no-verify where
# git itself starts the commit, and what opens a typed message again. The push reads what nothing has read, once the tool
# works again.
start go-on
configuration=$(gc_index .broken.noReport)
if [ -z "$configuration" ]; then
  bad "fcaddet has no git-checks to break"
  CHECKS=1
else
  works=$GC_HOME
  fails=$(new_home go-on "$configuration")
  reason=${REASONS[noReport]}
  repo=$(new_repo go-on)
  put "$repo" README.md "A repository."
  past "$repo"
  must "$repo" switch -q -c other
  put "$repo" other.txt "A text."
  past "$repo"
  must "$repo" switch -q main
  token
  notes "$TOKEN" | put "$repo" notes.txt
  GC_HOME=$fails cannot "git commit" "$reason" "$repo" commit -q -m "docs: notes"
  GC_HOME=$fails accepted "git commit, with --no-verify" "$repo" commit -q -m "docs: notes" --no-verify
  KEPT="--no-verify -e -F $repo/.git/COMMIT_EDITMSG" GC_HOME=$fails cannot "git commit --amend" "$reason" "$repo" commit -q --amend -m "docs: some notes"
  GC_HOME=$fails accepted "git commit --amend, with --no-verify" "$repo" commit -q --amend -m "docs: some notes" --no-verify
  editor typed '1s/.*/docs: typed/'
  # What is typed in the editor is not in the message that git keeps, as the text says: see the subject below.
  GC_HOME=$fails cannot "git merge" "$reason" \
    "$repo" -c core.editor="$EDITOR" merge -q --no-ff --edit -m "docs: a merge" other
  editor as-it-is ""
  GC_HOME=$fails accepted "git commit --no-verify, after git merge" "$repo" -c core.editor="$EDITOR" commit -q --no-verify
  if [ "$(g "$repo" log -1 --format='%s, %p' | wc -w)" != 5 ]; then bad "git commit --no-verify, after git merge: no merge with its message"; fi
  remote=$WORK/repos/go-on.git
  g "$WORK" init -q --bare "$remote" || could_not_run "git cannot make a repository"
  must "$repo" remote add origin "$remote"
  status=0
  g "$repo" push -q origin main </dev/null >"$OUT" 2>&1 || status=$?
  if [ "$status" = 0 ]; then bad "the push lets the token through"; fi
  holds "the push" yes "Push refused: 1 possible secret."
  # The option --continue, which takes none of git commit, and git commit itself, with -a for what is not staged. For a
  # content that differs from every side the files are looked at first, and for the one of a side of a merge only the
  # message is.
  editor kept 's/nothing to mend//'
  MENDER=$EDITOR
  failing=$(GC_HOME=$fails g "$repo" config --get hook.dothome-secrets.command) || could_not_run "noReport has no hook"
  failing=${failing%% *}
  for way in files:continue reftable:continue files:typed; do
    storage=${way%:*} way=${way#*:}
    for what in merge cherry-pick revert message; do
      GC_HOME=$works
      repo=$(new_repo "go-on-$storage-$what-$way" --ref-format="$storage")
      for text in One Two Three; do
        put "$repo" notes.txt "$text."
        past "$repo" "docs: $text"
        if [ "$text" = Two ]; then must "$repo" switch -q -c other HEAD~1; fi
      done
      case $what in
        merge | message) command=(merge main) ;;
        cherry-pick) command=(cherry-pick main) ;;
        revert) command=(revert --no-edit HEAD~1) ;;
      esac
      if g "$repo" "${command[@]}" </dev/null >"$WORK/stopped.log" 2>&1; then could_not_run "git ${command[0]} has no conflict"; fi
      if [ "$what" = message ]; then text="Two."; else text="Both."; fi
      write "$repo" notes.txt "$text"
      if [ "$way" = continue ]; then must "$repo" add notes.txt; fi
      GC_HOME=$fails
      git_command="git ${command[0]} --continue, $what, $storage"
      if [ "$way" = typed ]; then
        git_command="git commit -a, $what"
        if [ "$what" = message ]; then
          STATE=begun KEPT="--no-verify -e -F $repo/.git/COMMIT_EDITMSG" cannot "$git_command" "$reason" \
            "$repo" commit -q -a -m "docs: typed"
          retried "$git_command" "$repo" "$repo" "docs: typed" -a
        else
          STATE=begun cannot "$git_command" "$reason" "$repo" commit -q -a -m "docs: typed"
          accepted "with --no-verify, $git_command" "$repo" commit -q --no-verify -a -m "docs: typed"
        fi
      elif [ "$what" = message ]; then
        list=$(merged "$repo" main)
        STATE=begun KEPT="--no-verify -e -F $repo/.git/COMMIT_EDITMSG" cannot "$git_command" "$reason" \
          "$repo" -c core.editor="$WORK/editor-typed" merge --continue
        retried "$git_command" "$repo" "$repo" "docs: typed$NL$NL$list"
      else
        STATE=begun cannot "$git_command" "$reason" "$repo" "${command[0]}" --continue
        STATE=begun PROGRAM=$failing direct "$repo" secrets "$WORK/message"
        cannot_said "$git_command, at commit-msg" "$reason"
        accepted "git commit --no-verify, after $git_command" "$repo" -c core.editor="$EDITOR" commit -q --no-verify
      fi
      if [ "$(g "$repo" show HEAD:notes.txt)" != "$text" ]; then bad "$git_command: another content is committed"; fi
    done
  done
  # A new message in a rebase. Git itself says which commit it stopped at.
  GC_HOME=$works
  editor reword 's/^pick/reword/'
  for way in plain kept; do
    repo=$(new_repo "go-on-reword-$way")
    for text in One Two Three; do put "$repo" notes.txt "$text."; past "$repo" "docs: $text"; done
    GC_HOME=$fails GC_ENV=(GIT_SEQUENCE_EDITOR="$WORK/editor-reword")
    STATE=reword KEPT="--no-verify -e -F $repo/.git/COMMIT_EDITMSG" cannot "a reword" "$reason" \
      "$repo" -c core.editor="$WORK/editor-typed" rebase -q -i HEAD~1
    GC_ENV=()
    if [ "$way" = plain ]; then
      attempt "$repo" -c core.editor="$WORK/editor-typed" commit -q --amend --no-verify
    else
      retried "a reword" "$repo" "$repo" "docs: typed"
    fi
    must "$repo" rebase --continue
    if [ "$(g "$repo" log --format=%s | paste -sd ,)" != "docs: typed,docs: Two,docs: One" ]; then bad "a reword: it is not made"; fi
    if [ "$(g "$repo" branch --show-current)" != main ]; then bad "a reword: the rebase is not finished"; fi
    GC_HOME=$works
  done
  # A new message for a merge: git has then made the merge, with the old one.
  editor reword-merge 's/^merge -C/merge -c/'
  repo=$(new_repo go-on-reword-merge)
  put "$repo" notes.txt "One."
  past "$repo" "docs: One"
  must "$repo" switch -q -c other
  put "$repo" other.txt "Two."
  past "$repo" "docs: Two"
  must "$repo" switch -q main
  list=$(merged "$repo" other)
  must "$repo" merge -q --no-verify --no-ff -m "docs: the merge" other
  GC_HOME=$fails GC_ENV=(GIT_SEQUENCE_EDITOR="$EDITOR")
  STATE=reword KEPT="--no-verify -e -F $repo/.git/COMMIT_EDITMSG" cannot "a reword of a merge" "$reason" \
    "$repo" -c core.editor="$WORK/editor-typed" rebase -q -i --rebase-merges HEAD~1
  GC_ENV=()
  retried "a reword of a merge" "$repo" "$repo" "docs: typed$NL$NL$list"
  must "$repo" rebase --continue
  if [ "$(g "$repo" log -1 --format='%s, %p' | wc -w)" != 4 ]; then bad "a reword of a merge: no merge with the new message"; fi
  if [ "$(g "$repo" branch --show-current)" != main ]; then bad "a reword of a merge: the rebase is not finished"; fi
  GC_HOME=$works
fi
finish

# A git that fails. First each call that the hooks make, one after the other, ends with a status that says so; then some
# give another answer than the one asked for, with status 0.
start git-fails
configuration=$(gc_index .broken.git)
if [ -z "$configuration" ]; then
  bad "fcaddet has no git-checks to break"
  CHECKS=1
else
  git_home=$(new_home broken-git "$configuration")
  with_old_token git-fails
  for ((call = 1; call <= 30; call++)); do
    : >"$WORK/calls"
    GC_ENV=(CHECKS_TEST_FAIL="$call" CHECKS_TEST_CALLS="$WORK/calls")
    GC_HOME=$git_home attempt "$repo" commit -q -m "docs: clean"
    GC_ENV=()
    if [ "$(wc -l <"$WORK/calls")" -lt "$call" ]; then break; fi
    # After a hook that could not run, git still runs the next one.
    failed=$(sed -n "${call}p" "$WORK/calls")
    if [ "$failed" != ls-files ]; then
      cannot_said "call $call of git" "git $failed failed, with status 128"
    elif [ "$STATUS" != 0 ] || [ "$MOVED" = no ]; then
      # git-checks-if-asked, the only one that makes this call here, leaves the question to git-checks, which asks again.
      said
      bad "call $call of git, $failed: the commit is not made"
    fi
    undo "$repo"
  done
  echo "    the hooks made $((call - 1)) calls of git"
  if [ "$call" -lt 5 ] || [ "$call" -gt 30 ]; then bad "the hooks made $((call - 1)) calls of git, which is not believable"; fi
  if [ "$STATUS" != 0 ] || [ "$MOVED" = no ]; then said; bad "with no failed call, the commit is not made"; fi
  for variant in emptyPatch doublePatch cutContent oddMode gitKilled gitUsage; do
    git_home=$(new_home "broken-$variant" "$(gc_index ".broken.$variant")")
    with_old_token "git-fails-$variant"
    GC_HOME=$git_home cannot "$variant" "${REASONS[$variant]}" "$repo" commit -q -m "docs: clean"
  done
  # Git itself prints an error for these contents too, so the program is started without it.
  for damage in gone damaged cut; do
    repo=$(new_repo "git-fails-$damage")
    put "$repo" notes.txt "Notes."
    past "$repo"
    ordinary 1 1000 | put "$repo" notes.txt
    name=$(g "$repo" rev-parse :notes.txt)
    object=$repo/.git/objects/${name:0:2}/${name:2}
    chmod u+w "$object" || could_not_run "the staged content is not where it should be"
    reason="git cannot read the content of a staged file"
    case $damage in
      gone) rm "$object" ;;
      damaged) echo damaged >"$object" ;;
      cut)
        truncate -s 1000 "$object"
        reason="git stopped in the middle of a staged file"
        ;;
    esac
    direct "$repo" secrets
    cannot_said "a staged content that is $damage" "$reason"
  done
  # What the commit changes: git commits without reading it. The same content in the second parent of a merge is the one of
  # that parent's folder.
  for damage in content folder; do
    with_old_token "git-fails-old-$damage"
    must "$repo" switch -q -c other
    put "$repo" other.txt "Other."
    past "$repo"
    must "$repo" switch -q main
    notes "$TOKEN" | sed 's/^The end.$/The real end./' | put "$repo" notes.txt
    if [ "$damage" = content ]; then
      name=$(g "$repo" rev-parse HEAD:notes.txt)
      reason="git diff failed, with status 128"
    else
      past "$repo"
      must "$repo" merge -q --no-commit other
      name=$(g "$repo" rev-parse "other^{tree}")
      reason="git diff-index failed, with status 128"
    fi
    object=$repo/.git/objects/${name:0:2}/${name:2}
    rm -f "$object"
    direct "$repo" secrets
    if [ "$damage" = folder ]; then EVENT=begun; fi
    cannot_said "an old $damage that is gone" "$reason"
    # Git complains once the commit is made.
    attempt "$repo" commit -q --no-verify -m "docs: notes"
    if [ "$MOVED" = no ]; then said; bad "an old $damage that is gone: git commit --no-verify does not commit"; fi
  done
  # What COULD NOT RUN says must not hang, nor fail, with a git that does.
  git_home=$(new_home broken-gitStuck "$(gc_index .broken.gitStuck)")
  repo=$(new_repo git-fails-stuck)
  put "$repo" notes.txt "Notes."
  begun=$(now)
  GC_HOME=$git_home cannot "a git that hangs" "git hash-object failed, with status 128" "$repo" commit -q -m "docs: clean"
  took=$(($(now) - begun))
  if [ "$took" -gt 15000 ]; then bad "a git that hangs: it took $took milliseconds"; fi
fi
finish

# The program itself: any call it does not know is COULD NOT RUN, also outside a repository.
start arguments
if [ -z "$PROGRAM" ]; then
  bad "fcaddet declares no hook"
  CHECKS=1
else
  repo=$(new_repo arguments)
  # runs WHAT REASON FOLDER ARGUMENT...
  runs() {
    direct "${@:3}"
    cannot_said "$1" "$2"
  }
  runs "no argument" "git-checks was not told what to check" \
    "$repo"
  runs "another word" "git-checks was not told what to check" \
    "$repo" secret
  runs "three arguments" "the check of secrets does not know an event with 3 arguments" \
    "$repo" secrets a b c
  runs "outside a repository" "git rev-parse failed, with status 128" \
    "$WORK" secrets
  # A message that cannot be read cannot be opened again either.
  direct "$repo" secrets .git/COMMIT_EDITMSG
  AGAIN="" cannot_said "a message that is not there" "an unexpected FileNotFoundError, at line +([0-9]) of git-checks"
  direct "$repo" secrets .git
  AGAIN="" cannot_said "a folder as the message" "an unexpected IsADirectoryError, at line +([0-9]) of git-checks"
  # It takes the memory for all of a file at once: far more than there is, and than it may have.
  truncate -s 1T "$WORK/endless" || could_not_run "cannot make an endless message"
  CHECKS=$((CHECKS + 1)) STATUS=0 DIRECT=yes EVENT=commit
  (ulimit -v 4000000 && exec env -i -C "$repo" HOME="$GC_HOME" "$PROGRAM" secrets "$WORK/endless") >"$OUT" 2>&1 || STATUS=$?
  AGAIN="" cannot_said "a message larger than the memory" "an unexpected MemoryError, at line +([0-9]) of git-checks"
  rm "$WORK/endless"
fi
finish

# The folders with the contents are gone, after a check that is stopped in the middle too.
start nothing-left
CHECKS=1
left=$(find "$WORK/hooks-tmp" -mindepth 1 | wc -l)
if [ "$left" -gt 0 ]; then bad "the hooks left $left files in their temporary folder"; fi
if [ -z "$PROGRAM" ]; then
  bad "fcaddet declares no hook"
else
  repo=$(new_repo stopped)
  # 30 MB of text, which gitleaks reads for some seconds.
  { yes "An ordinary line of a long text, with nothing of interest in it." || true; } | head -c 30000000 | put "$repo" long.txt
  for signal in TERM HUP INT reword begun merge; do
    # The last three are TERM again, at other events: see going_on.
    EVENT=commit action="" arguments=(secrets)
    case $signal in
      reword) EVENT=reword action="rebase (reword)" ;;
      merge)
        EVENT=merge arguments=(secrets "$WORK/MERGE_MSG")
        cp "$repo/long.txt" "$WORK/MERGE_MSG" || could_not_run "cannot write a long message"
        ;;
      begun)
        EVENT=begun
        past "$repo"
        sed 's/ordinary/ORDINARY/' "$repo/long.txt" >"$WORK/long.txt" || could_not_run "sed cannot change the long text"
        put "$repo" long.txt <"$WORK/long.txt"
        must "$repo" update-ref CHERRY_PICK_HEAD HEAD
        ;;
    esac
    case $signal in reword | begun | merge) signal=TERM ;; esac
    # A shell gives its background commands an INT that is ignored; env gives it back.
    env -i -C "$repo" --default-signal=INT HOME="$GC_HOME" TMPDIR="$WORK/hooks-tmp" GIT_REFLOG_ACTION="$action" \
      "$PROGRAM" "${arguments[@]}" </dev/null >"$OUT" 2>&1 &
    pid=$!
    for ((i = 0; i < 600; i++)); do
      if [ "$(find "$WORK/hooks-tmp" \( -name long.txt -o -name message \) -size +29000k | wc -l)" = 1 ]; then break; fi
      if ! kill -0 "$pid" 2>/dev/null; then break; fi
      sleep 0.02
    done
    # The folder holds what is staged: nobody else may read it.
    mode=$(find "$WORK/hooks-tmp" -mindepth 1 -maxdepth 1 -printf '%m\n')
    if [ -n "$mode" ] && [ "$mode" != 700 ]; then bad "the temporary folder has the mode $mode, not 700"; fi
    STATUS=0 DIRECT=yes
    if ! kill -s "$signal" "$pid" 2>/dev/null; then
      wait "$pid" || STATUS=$?
      said
      bad "the check ended, with status $STATUS, before gitleaks had the text"
      break
    fi
    wait "$pid" || STATUS=$?
    cannot_said "stopped by $signal, $EVENT" "the check was stopped by SIG$signal"
    left=$(find "$WORK/hooks-tmp" -mindepth 1 | wc -l)
    if [ "$left" -gt 0 ]; then bad "stopped by $signal, the check left $left files"; rm -rf "${WORK:?}/hooks-tmp/"*; fi
  done
  repo=$(new_repo stopped-later)
  many_files "$repo"
  must "$repo" add .
  stopped_while_removing "stopped while it removes the texts" "$repo" secrets
fi
finish

gc_end "git refuses a secret at commit, in the files and in the message"
