#!/usr/bin/env bash
# Test that the check at push, with the hooks that fcaddet declares (git-checks.nix, git-checks/), reads each changed text
# whole: a secret is refused when a commit changes a part of it, though the part alone would not be seen, and one that the
# commit does not touch is not named. What a push must do is in scripts/lib/git-checks-push-test.sh, and
# scripts/test-git-checks-push.sh is the test of where a whole secret is found and of what is said.
# It can run beside the two other tests of the push.
# Usage: test-git-checks-push-changed.sh (no argument).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
source "$(dirname "$0")/lib/git-checks-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-test.sh"
source "$(dirname "$0")/lib/git-checks-push-test.sh" || could_not_run "cannot load $(dirname "$0")/lib/git-checks-push-test.sh"
[ $# -eq 0 ] || could_not_run "usage: test-git-checks-push-changed.sh (no argument)"
CASES=(
  replaced moved merge merge-three numbers under-a-name in-front each-commit two-ways untouched untouched-merges
  both-kept allow key-blocks large nothing-left
)
gc_setup
hook_setup

# body: sets BODY to the five lines between the first and the last line of a private key, made up.
body() {
  BODY=$(for i in 1 2 3 4 5; do fake_text 64; done) || could_not_run "cannot make up a key"
  VALUES+=("${BODY:0:64}" "${BODY: -64}")
}
# old_body KIND [WHERE]: the same for what stands there before the change. KIND: key, or placeholder, a line that no rule
# takes for a key, and another one for each WHERE.
old_body() {
  if [ "$1" = key ]; then body; else BODY="The key goes here${2:+, $2}."; fi
}
# keyed TEXT: a file with TEXT on line 4, between the first and the last line of a private key, which are always the same.
keyed() {
  printf 'Notes.\n\n-----BEGIN %s-----\n%s\n-----END %s-----\n\nThe end.\n' "PRIVATE KEY" "$1" "PRIVATE KEY"
  ordinary 11 40
}
# its_key COMMIT PATH: the place of that key.
its_key() { in_file "$1" "$2" 3 private-key; }

# --- A part of a secret changes.
start replaced
for kind in key placeholder; do
  pair "replaced-$kind"
  old_body "$kind"
  keyed "$BODY" | put "$repo" server.txt
  past "$repo"
  publish main
  body
  # The first line changes too: what the commit adds is then at two places of the file.
  keyed "$BODY" | sed '1s/$/ Changed./' | put "$repo" server.txt
  record
  place=$(its_key "$COMMIT" server.txt)
  read_history "a $kind" "${place##* }" "$COMMIT~1..$COMMIT"
  excepted "a $kind" "$place" "${place##* }"
done
# The fingerprint has the name of the file in the form that gitleaks gives it.
pair replaced-names
name=$'d\303\251p\303\264t/\377\n.txt'
keyed "The key goes here." | put "$repo" "$name"
chmod +x "$repo/$name"
must "$repo" add -- "$name"
past "$repo"
publish main
body
keyed "$BODY" | put "$repo" "$name"
record
[ "$(g "$repo" ls-tree HEAD:$'d\303\251p\303\264t' | cut -c 1-6)" = 100755 ] || could_not_run "the file is not a program"
print=$'d\303\251p\303\264t/\357\277\275\\n.txt'
excepted "in a program with an odd name" "$(in_file "$COMMIT" 'd\303\251p\303\264t/\377\n.txt' 3 private-key "$print")" \
  "$COMMIT:$print:private-key:3"
finish

start moved
for kind in key placeholder; do
  pair "moved-$kind"
  old_body "$kind"
  { keyed "$BODY"; ordinary 41 80; } | put "$repo" server.txt
  past "$repo"
  publish main
  must "$repo" mv server.txt moved.txt
  body
  { keyed "$BODY"; ordinary 41 80; } | put "$repo" moved.txt
  record
  g "$repo" show --format= --name-status HEAD >"$WORK/kinds" || could_not_run "git cannot show the commit"
  [ "$(cut -c 1 "$WORK/kinds")" = R ] || could_not_run "git does not see a moved file"
  place=$(its_key "$COMMIT" moved.txt)
  refused "a $kind" "$place" "$repo" "${PUSH[@]}"
  read_history "a $kind" "${place##* }" "$COMMIT~1..$COMMIT"
done
# Git may be told to look for copies too, or not to look for a file that moved.
pair copied
body
keyed "$BODY" | put "$repo" server.txt
past "$repo"
publish main
for file in server.txt copy.txt; do body; keyed "$BODY" | put "$repo" "$file"; done
record
places=$(its_key "$COMMIT" server.txt)$NL$(its_key "$COMMIT" copy.txt)
for setting in copies false; do
  must "$repo" config diff.renames "$setting"
  if [ "$setting" = copies ]; then
    g "$repo" show --format= --name-status HEAD >"$WORK/kinds" || could_not_run "git cannot show the commit"
    [ "$(cut -c 1 "$WORK/kinds" | paste -sd ' ')" = "C M" ] || could_not_run "git does not see a copied file"
  fi
  refused "with diff.renames=$setting" "$places" "$repo" "${PUSH[@]}"
done
finish

# conflicted KIND: main and other, which the remote has, have each changed what is between the two lines, and the merge of
# other has stopped at that conflict.
conflicted() {
  local status=0 branch
  old_body "$1"
  keyed "$BODY" | put "$repo" server.txt
  start_with other
  for branch in other main; do
    must "$repo" switch -q "$branch"
    old_body "$1" "says $branch"
    keyed "$BODY" | put "$repo" server.txt
    past "$repo"
  done
  publish main other
  g "$repo" merge other >"$WORK/merge.log" 2>&1 || status=$?
  [ "$status" = 1 ] || could_not_run "the merge has no conflict (status $status)"
}
start merge
for kind in key placeholder; do
  pair "merge-$kind"
  conflicted "$kind"
  body
  keyed "$BODY" | put "$repo" server.txt
  record "Merge other"
  place=$(its_key "$COMMIT" server.txt)
  read_history "a $kind" "${place##* }" "$COMMIT^1..$COMMIT" ^other
  excepted "a $kind" "$place" "${place##* }"
done
finish

start merge-three
for kind in key placeholder; do
  pair "merge-three-$kind"
  old_body "$kind"
  keyed "$BODY" | put "$repo" server.txt
  three
  body
  keyed "$BODY" | put "$repo" server.txt
  record "Merge one and two"
  place=$(its_key "$COMMIT" server.txt)
  read_history "a $kind" "${place##* }" "$COMMIT^1..$COMMIT" ^one ^two
  excepted "a $kind" "$place" "${place##* }"
done
pair merge-three-beside
keyed "The key goes here." | put "$repo" server.txt
three
record "Merge one and two"
body
keyed "$BODY" | put "$repo" server.txt
record
refused "in a commit that is pushed with such a merge" "$(its_key "$COMMIT" server.txt)" "$repo" "${PUSH[@]}"
finish

# list KIND NUMBER...: a key as a list, one number per line, the first on line 4. KIND: nix, or yaml, which has no line
# break at its end. NUMBERS: 16 made-up numbers for it.
list() {
  local text
  if [ "$1" = nix ]; then
    printf '{\n  channel = 15;\n  network_key = [\n'
    printf '    %s\n' "${@:2}"
    printf '  ];\n  adapter = "none";\n}\n'
  else
    text=$(printf 'advanced:\n  channel: 15\n  network_key:\n'; printf '    - %s\n' "${@:2}")
    printf '%s' "$text"
  fi
}
mapfile -t NUMBERS < <(fake_numbers 16)
[ "${#NUMBERS[@]}" = 16 ] || could_not_run "cannot make up 16 numbers"
# other_number INDEX: sets CHANGED to the same numbers but for that one.
other_number() {
  CHANGED=("${NUMBERS[@]}")
  CHANGED[$1]=$(((NUMBERS[$1] + 1) % 256))
}
start numbers
pair numbers
VALUES+=("${NUMBERS[*]}")
for kind in nix yaml; do list "$kind" "${NUMBERS[@]}" | put "$repo" "radio.$kind"; done
past "$repo"
publish main
for kind in nix yaml; do
  for which in 0 7 15; do
    other_number "$which"
    list "$kind" "${CHANGED[@]}" | put "$repo" "radio.$kind"
    record
    refused "$kind, number $((which + 1))" "$(in_file "$COMMIT" "radio.$kind" 3 key-as-number-list)" "$repo" "${PUSH[@]}"
    must "$repo" reset -q --hard HEAD~1
  done
done
pair numbers-and-key
body
{ keyed "$BODY"; list nix "${NUMBERS[@]}"; } | put "$repo" all.txt
past "$repo"
publish main
body
{ keyed "$BODY"; list nix "${CHANGED[@]}"; } | put "$repo" all.txt
record
line=$(sed -n '/network_key/=' "$repo/all.txt")
refused "a key and a number in one file" \
  "$(its_key "$COMMIT" all.txt)$NL$(in_file "$COMMIT" all.txt "$line" key-as-number-list)" "$repo" "${PUSH[@]}"
finish

start under-a-name
for name in password passphrase; do
  pair "under-$name"
  printf 'user: app\n%s:\n  none\nport: 5432\n' "$name" | put "$repo" app.yaml
  past "$repo"
  publish main
  # A digit, as the rule of the first name asks for one, and spaces, as the rule of the second one takes a value in quotes.
  value="$(fake_text 11)7$(fake_text 12)" rule=generic-api-key
  if [ "$name" = passphrase ]; then value="\"$(fake_text 11) $(fake_text 12)\"" rule=wifi-or-shared-key; fi
  VALUES+=("$value")
  printf 'user: app\n%s:\n  %s\nport: 5432\n' "$name" "$value" | put "$repo" app.yaml
  record
  refused "$name" "$(in_file "$COMMIT" app.yaml 2 "$rule")" "$repo" "${PUSH[@]}"
done
finish

# The two keys begin with the same line, so git may take the first line of the known one, now lower down, for the new one:
# the known key is then named too, as at commit.
start in-front
pair in-front
key=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$key")" "$(sed -n 6p <<<"$key")")
{ echo "Notes."; echo "$key"; echo "The end."; } | put "$repo" server.txt
past "$repo"
publish main
new=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$new")" "$(sed -n 6p <<<"$new")")
{ echo "Notes."; echo "$new"; echo "$key"; echo "The end."; } | put "$repo" server.txt
record
g "$repo" show --format= --unified=0 HEAD >"$WORK/patch" || could_not_run "git cannot show the commit"
gc_grep '^@@ -2,0 +3,7 @@' "$WORK/patch" || could_not_run "git does not take the first line of the known key for the new one"
refused "a key in front of a known one" \
  "$(in_file "$COMMIT" server.txt 2 private-key)$NL$(in_file "$COMMIT" server.txt 9 private-key)" "$repo" "${PUSH[@]}"
finish

# The same text at the same place in several commits is one content for git. What each of them changes there is its own.
start each-commit
pair each-commit
end_with() { sed "s/^The end.\$/$1/"; }
body
FIRST=$BODY
keyed "$FIRST" | put "$repo" server.txt
past "$repo"
publish main
body
SECOND=$BODY
each=()
for key in "$SECOND" "$FIRST" "$SECOND"; do
  keyed "$key" | put "$repo" server.txt
  record
  each+=("$(its_key "$COMMIT" server.txt)")
done
# In these two, the key stays. The text of the second one is that of the commit before the two.
for end in "The real end." "The end."; do
  keyed "$SECOND" | end_with "$end" | put "$repo" server.txt
  record
done
refused "three of five commits" "$(printf '%s\n' "${each[@]}")" "$repo" "${PUSH[@]}"
# The first commit brings the whole key, and the second one changes a part of it.
pair each-commit-new
start_with
each=()
for key in "$FIRST" "$SECOND"; do
  keyed "$key" | put "$repo" server.txt
  record
  each+=("$(its_key "$COMMIT" server.txt)")
done
refused "a new key, and then another in its place" "$(printf '%s\n' "${each[@]}")" "$repo" "${PUSH[@]}"
# In one commit, the same text at two places, and only one of them had another key before.
pair each-place
keyed "$FIRST" | put "$repo" one.txt
keyed "$SECOND" | end_with "Another end." | put "$repo" two.txt
past "$repo"
publish main
for file in one.txt two.txt; do keyed "$SECOND" | put "$repo" "$file"; done
record
refused "one of two files with the same text" "$(its_key "$COMMIT" one.txt)" "$repo" "${PUSH[@]}"
finish

# --- What the commit adds is a secret by itself too, and read whole the text shows it from another line on.
start two-ways
pair two-ways
first_line=$(pem "PRIVATE KEY" | sed -n 1p)
printf 'Notes.\n%s\nThe key goes here.\nThe end.\n' "$first_line" | put "$repo" server.txt
past "$repo"
publish main
key=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$key")" "$(sed -n 6p <<<"$key")")
printf 'Notes.\n%s\nThe key goes here.\n%s\nThe end.\n' "$first_line" "$key" | put "$repo" server.txt
record
print=$COMMIT:server.txt:private-key:4
excepted "one key, under the first line of another" "$(in_file "$COMMIT" server.txt 4 private-key)" "$print"
# The same at the end of a text without a line break there, where gitleaks does not give the last line of the key.
pair two-ways-end
printf 'Notes.\n%s\nThe key goes here.\n' "$first_line" | put "$repo" server.txt
past "$repo"
publish main
printf 'Changed.\n%s\nThe key goes here.\n%s' "$first_line" "$key" | put "$repo" server.txt
record
refused "the same, at the end of the text" "$(in_file "$COMMIT" server.txt 4 private-key)" "$repo" "${PUSH[@]}"
# Two keys, the second on the last line of the first. The commit changes that line and not the one before it.
pair two-ways-two
two_lists() { printf 'key_one = [\n%s,\n%s ]; key_two = [ %s ];\n' "$(commas "${NUMBERS[@]:0:15}")" "$1" "$(commas "${@:2}")"; }
commas() { local IFS=,; echo "$*"; }
two_lists "${NUMBERS[15]}" 1 2 3 | put "$repo" keys.nix
past "$repo"
publish main
VALUES+=("${NUMBERS[*]}")
other_number 15
two_lists "${CHANGED[15]}" "${NUMBERS[@]}" | put "$repo" keys.nix
record
excepted "two keys, one on the last line of the other" "$(in_file "$COMMIT" keys.nix 3 key-as-number-list)" \
  "$COMMIT:keys.nix:key-as-number-list:3" "$(in_file "$COMMIT" keys.nix 1 key-as-number-list)"
# One secret of two lines. The second line looks like one by itself, so the two readings find it in other lines.
pair two-ways-last-line
two_lines() { printf 'password:\n  secret=%s\n' "$1"; }
two_lines none | put "$repo" settings.yaml
past "$repo"
publish main
two_lines "$(fake_text 11)7$(fake_text 12)" | put "$repo" settings.yaml
VALUES+=("$(sed -n 2p "$repo/settings.yaml")")
record
refused "a secret whose last line is one too" "$(in_file "$COMMIT" settings.yaml 2 generic-api-key)" "$repo" "${PUSH[@]}"
# Two rules, with a secret each that starts on the same line. The lines that the commit adds show only the first one.
pair two-ways-rules
list nix "${NUMBERS[@]}" | put "$repo" keys.nix
past "$repo"
publish main
token
list nix "${NUMBERS[@]}" | sed "s|= \\[|= [ # $TOKEN|" | put "$repo" keys.nix
record
excepted "two rules at one line" "$(in_file "$COMMIT" keys.nix 3)" \
  "$COMMIT:keys.nix:github-pat:3" "$(in_file "$COMMIT" keys.nix 3 key-as-number-list)"
# Two secrets, where the second one starts inside the first and ends elsewhere. The lines that the commit adds show the
# second one, and only the whole text shows the first. First a key without a last line and a whole one, then a list in a
# list: gitleaks counts a comment as a part of it.
for end in "The end." ""; do
  pair "two-ways-cut${end:+-more}"
  body
  printf 'Notes.\n%s\n%s\nMore.\n' "$first_line" "$BODY" | put "$repo" server.txt
  past "$repo"
  publish main
  body
  key=$(pem "PRIVATE KEY")
  VALUES+=("$(sed -n 2p <<<"$key")" "$(sed -n 6p <<<"$key")")
  printf 'Notes.\n%s\n%s\n%s%s' "$first_line" "$BODY" "$key" "${end:+$NL$end$NL}" | put "$repo" server.txt
  record
  excepted "a key without its last line, and a whole one under it${end:+, and more}" "$(in_file "$COMMIT" server.txt 8 private-key)" \
    "$COMMIT:server.txt:private-key:8" "$(in_file "$COMMIT" server.txt 2 private-key-no-end)"
done
pair two-ways-inside
inside() { printf 'key_one = [\n%s,\n# It was key_two = [ %s ]\n%s ];\n' "$(commas "${@:2:8}")" "$1" "$(commas "${@:10}")"; }
inside none "${NUMBERS[@]}" | put "$repo" keys.nix
past "$repo"
publish main
mapfile -t others < <(fake_numbers 16)
[ "${#others[@]}" = 16 ] || could_not_run "cannot make up 16 numbers"
other_number 0
VALUES+=("$(commas "${others[@]}")")
inside "$(commas "${others[@]}")" "${CHANGED[@]}" | put "$repo" keys.nix
record
excepted "a list in a list" "$(in_file "$COMMIT" keys.nix 3 key-as-number-list)" \
  "$COMMIT:keys.nix:key-as-number-list:3" "$(in_file "$COMMIT" keys.nix 1 key-as-number-list)"
finish

# --- What the commit does not touch.
# known_secrets: a text with three secrets of different forms, and lines before, between and after them.
known_secrets() { keyed "$KEY"; list nix "${NUMBERS[@]}"; notes "$KNOWN"; }
start untouched
pair untouched
body
KEY=$BODY
token
KNOWN=$TOKEN
VALUES+=("${NUMBERS[*]}")
known_secrets | put "$repo" known.txt
known_secrets | put "$repo" to-move.txt
past "$repo"
publish main
known_secrets | sed 's/^Notes.$/Notes, changed./; s/channel = 15/channel = 20/; s/none/usb/; s/^Line 25,/Line,/' | put "$repo" known.txt
record
accepted "the lines before, between and after" "$repo" "${PUSH[@]}"
{ echo "One more."; known_secrets | sed '/^Line 25,/d'; } | put "$repo" known.txt
record
accepted "secrets that move down, and a line taken out" "$repo" "${PUSH[@]}"
must "$repo" mv to-move.txt moved.txt
record
accepted "a file moved" "$repo" "${PUSH[@]}"
must "$repo" mv moved.txt again.txt
known_secrets | sed 's/^Line 25,/Line,/' | put "$repo" again.txt
must "$repo" update-index --chmod=+x known.txt
record
accepted "a file moved and changed elsewhere, and a change of the mode" "$repo" "${PUSH[@]}"
finish

start untouched-merges
for kind in key placeholder; do
  pair "untouched-merges-$kind"
  conflicted "$kind"
  must "$repo" checkout -q --theirs server.txt
  must "$repo" add server.txt
  record "Merge other"
  accepted "a $kind of one side, after a conflict" "$repo" "${PUSH[@]}"
done
pair untouched-merges-clean
body
KEY=$BODY
token
KNOWN=$TOKEN
VALUES+=("${NUMBERS[*]}")
keyed "The key goes here." | put "$repo" server.txt
start_with other
must "$repo" switch -q other
known_secrets | put "$repo" server.txt
past "$repo"
must "$repo" switch -q main
keyed "The key goes here." | sed 's/^Line 25,/Line,/' | put "$repo" server.txt
past "$repo"
publish main other
must "$repo" merge -q --no-commit other
record "Merge other"
accepted "a change of one side beside the secrets of the other" "$repo" "${PUSH[@]}"
must "$repo" switch -q -c again main~1
must "$repo" merge -q --no-commit other
sed -i 's/^Notes.$/Notes, changed./' "$repo/server.txt"
must "$repo" add server.txt
record "Merge other"
accepted "a line changed in the merge itself" "$repo" push -q origin again
# In a merge of three, main and one have the known secrets, and two has another key in their place.
pair untouched-merges-three
known_secrets | put "$repo" server.txt
three
sed -i 's/^Notes.$/Notes, changed./' "$repo/server.txt"
must "$repo" add server.txt
record "Merge one and two"
accepted "a line changed in a merge of three" "$repo" "${PUSH[@]}"
must "$repo" switch -q two
body
keyed "$BODY" | put "$repo" server.txt
past "$repo"
publish two
must "$repo" branch before main~1
for kept in before main; do
  tree=$(g "$repo" rev-parse "$kept^{tree}")
  COMMIT=$(g "$repo" commit-tree -p before -p one -p two -m "Merge one and two" "$tree") || could_not_run "git cannot make a merge"
  accepted "a merge of three with the secrets of two of them, and the text of $kept" "$repo" push -q origin "$COMMIT:refs/heads/with-$kept"
done
# A merge of three puts a key together from lines that two of them have, and main has none. Each line of it is new against
# some of them, and none is new against all: as at commit, the merge adds nothing.
pair untouched-merges-together
start_with one two
body
KEY=$BODY
for branch in one two main; do
  must "$repo" switch -q "$branch"
  body
  case $branch in
    one) keyed "$(head -n 2 <<<"$KEY")$NL$(tail -n 3 <<<"$BODY")" | put "$repo" server.txt ;;
    two) keyed "$(head -n 2 <<<"$BODY")$NL$(tail -n 3 <<<"$KEY")" | put "$repo" server.txt ;;
    main) put "$repo" main.txt "Of main." ;;
  esac
  past "$repo"
done
publish main one two
keyed "$KEY" | put "$repo" server.txt
tree=$(g "$repo" write-tree) || could_not_run "git cannot write the files of the merge"
COMMIT=$(g "$repo" commit-tree -p main -p one -p two -m "Merge one and two" "$tree") || could_not_run "git cannot make a merge"
accepted "a key put together in a merge of three" "$repo" push -q origin "$COMMIT:refs/heads/together"
finish

# The most ordinary conflict: each branch adds a key at the same place, and the merge keeps both. The first and the last line
# are the same in both, so git puts them outside the conflict, once: whoever keeps both keys adds these two lines.
start both-kept
# two_keys KEY KEY: a text with the two, on line 3 and on line 10. sides NAME [PATH [EDIT]]: main and other, which the remote
# has, have each added a key to server.txt, MINE and THEIRS, and the merge of other has stopped at that conflict. PATH: main
# has moved the file there first. EDIT: what sed does to the text of other.
two_keys() { printf 'Notes.\n\n%s\n%s\n\nThe end.\n' "$1" "$2"; ordinary 11 40; }
sides() {
  local status=0 branch key file
  pair "$1"
  two_keys "First." "Second." | put "$repo" server.txt
  start_with other
  for branch in other main; do
    must "$repo" switch -q "$branch"
    file=server.txt
    if [ "$branch" = main ] && [ -n "${2:-}" ]; then
      file=$2
      must "$repo" mv server.txt "$file"
    fi
    key=$(pem "PRIVATE KEY")
    VALUES+=("$(sed -n 2p <<<"$key")" "$(sed -n 6p <<<"$key")")
    if [ "$branch" = main ]; then
      MINE=$key
      two_keys "$key" "Second." | put "$repo" "$file"
    else
      THEIRS=$key
      two_keys "$key" "Second." | sed "${3:-}" | put "$repo" "$file"
    fi
    past "$repo"
  done
  publish main other
  g "$repo" merge other >"$WORK/merge.log" 2>&1 || status=$?
  [ "$status" = 1 ] || could_not_run "the merge has no conflict (status $status)"
}
sides both-kept
two_keys "$MINE" "$THEIRS" | put "$repo" server.txt
record "Merge other"
accepted "both keys" "$repo" "${PUSH[@]}"
sides both-kept-moved moved.txt
two_keys "$MINE" "$THEIRS" | put "$repo" moved.txt
record "Merge other"
accepted "both keys, in a file that one side has moved" "$repo" "${PUSH[@]}"
# A line of the second key is neither branch's.
sides both-kept-changed
body
two_keys "$MINE" "$(sed "4s/.*/$(head -n 1 <<<"$BODY")/" <<<"$THEIRS")" | put "$repo" server.txt
record "Merge other"
refused "both keys, one with a line changed" "$(in_file "$COMMIT" server.txt 10 private-key)" "$repo" "${PUSH[@]}"
# Each line is in one of the branches, and no branch has them all.
sides both-kept-mixed
two_keys "$(head -n 3 <<<"$THEIRS")$NL$(tail -n 4 <<<"$MINE")" "Second." | put "$repo" server.txt
record "Merge other"
refused "one key with lines of both" "$(in_file "$COMMIT" server.txt 3 private-key)" "$repo" "${PUSH[@]}"
# The other branch excuses its key with a comment on its first or last line, and the merge leaves the comment out.
for line in 3 9; do
  sides "both-kept-comment-$line" "" "$line s/\$/ # gitleaks:allow/"
  two_keys "$MINE" "$THEIRS" | put "$repo" server.txt
  record "Merge other"
  refused "both keys, without the comment of one (line $line)" "$(in_file "$COMMIT" server.txt 10 private-key)" "$repo" "${PUSH[@]}"
done
# The other branch has the file as a binary one, and the merge changes a line of the key of main.
sides both-kept-binary "" '1s/$/\x00/'
body
two_keys "$(sed "4s/.*/$(head -n 1 <<<"$BODY")/" <<<"$MINE")" "Second." | put "$repo" server.txt
record "Merge other"
refused "a key with a line changed, beside a binary file" "$(in_file "$COMMIT" server.txt 3 private-key)" "$repo" "${PUSH[@]}"
# Only the other branch has the file, and the merge changes a line of its key.
pair both-kept-one-side
start_with other
must "$repo" switch -q other
body
keyed "$BODY" | put "$repo" server.txt
past "$repo"
must "$repo" switch -q main
put "$repo" main.txt "Of main."
past "$repo"
publish main other
must "$repo" merge -q --no-commit other
keyed "$(sed "2s/.*/$(fake_text 64)/" <<<"$BODY")" | put "$repo" server.txt
record "Merge other"
refused "a key with a line changed, in a file that main has not" "$(in_file "$COMMIT" server.txt 3 private-key)" "$repo" "${PUSH[@]}"
# A merge of three that keeps the keys of two of them, where git takes the first line of the second key for a new one against
# each of the three: it is named again. What stands together in a parent is left out for a merge of two only.
pair both-kept-three
keys() { printf 'Notes.\n%s\nThe end.\n' "$*"; }
start_with one two
KEYS=()
for branch in one two main; do
  must "$repo" switch -q "$branch"
  if [ "$branch" = main ]; then
    keys Nothing. | put "$repo" server.txt
  else
    KEYS+=("$(pem "PRIVATE KEY")")
    VALUES+=("$(sed -n 2p <<<"${KEYS[-1]}")" "$(sed -n 6p <<<"${KEYS[-1]}")")
    keys "${KEYS[-1]}" | put "$repo" server.txt
  fi
  past "$repo"
done
publish main one two
keys "${KEYS[0]}$NL${KEYS[1]}" | put "$repo" server.txt
tree=$(g "$repo" write-tree) || could_not_run "git cannot write the files of the merge"
COMMIT=$(g "$repo" commit-tree -p main -p one -p two -m "Merge one and two" "$tree") || could_not_run "git cannot make a merge"
refused "both keys, in a merge of three" "$(in_file "$COMMIT" server.txt 9 private-key)" "$repo" push -q origin "$COMMIT:refs/heads/both"
# main has changed a line of a key, and the merge takes the whole file of the other branch, with the line as it was.
pair both-kept-taken
body
keyed "$BODY" | put "$repo" server.txt
start_with other
keyed "$(sed '2s/.*/'"$(fake_text 64)"'/' <<<"$BODY")" | put "$repo" server.txt
past "$repo"
must "$repo" switch -q other
put "$repo" other.txt "Of other."
past "$repo"
must "$repo" switch -q main
publish main other
must "$repo" merge -q --no-commit other
must "$repo" checkout -q other -- server.txt
record "Merge other"
accepted "the key of the other branch, in place of the changed one" "$repo" "${PUSH[@]}"
finish

start allow
pair allow
VALUES+=("${NUMBERS[*]}")
allowed() { list "$1" "${@:2}" | sed 's/network_key.*$/& # gitleaks:allow/'; }
for kind in nix yaml; do allowed "$kind" "${NUMBERS[@]}" | put "$repo" "radio.$kind"; done
past "$repo"
publish main
other_number 7
for kind in nix yaml; do allowed "$kind" "${CHANGED[@]}" | put "$repo" "radio.$kind"; done
record
accepted "a number, under a first line with the comment" "$repo" "${PUSH[@]}"
for kind in nix yaml; do list "$kind" "${CHANGED[@]}" | put "$repo" "radio.$kind"; done
record
refused "the comment taken away" \
  "$(in_file "$COMMIT" radio.nix 3 key-as-number-list)$NL$(in_file "$COMMIT" radio.yaml 3 key-as-number-list)" "$repo" "${PUSH[@]}"
finish

# --- Blocks of a private key, as in the case key-blocks of scripts/test-git-checks-commit.sh, and two keys that two
# branches put into one block, which their merge keeps as two blocks.
start key-blocks
blocks() { printf 'Notes.\n\n%s\n\n%s\n\nThe end.\n' "$1" "$2"; }
between() { printf 'Notes.\n\n%s\n%s\n%s\n\nThe end.\n' "$(example_key)" "$1" "$(example_key)"; }
key=$(pem "PRIVATE KEY")
other=$(pem "RSA PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$key")" "$(sed -n 2p <<<"$other")")
pair key-together
blocks "$(example_key)" "$key" | put "$repo" server.txt
record
refused "an example, and a key under it" "$(in_file "$COMMIT" server.txt 7 private-key)" "$repo" "${PUSH[@]}"
pair key-filled-in
blocks "$(example_key)" "$(example_key)" | put "$repo" server.txt
past "$repo"
publish main
blocks "$(example_key)" "$key" | put "$repo" server.txt
record
refused "an example, and a key filled in under it" "$(in_file "$COMMIT" server.txt 7 private-key)" "$repo" "${PUSH[@]}"
pair key-between
between "Below, another one." | put "$repo" server.txt
past "$repo"
publish main
between "Below, another one of the same kind." | put "$repo" server.txt
record
accepted "a change between two examples" "$repo" "${PUSH[@]}"
pair key-two
printf '%s\n%s\n' "$key" "$other" | put "$repo" server.txt
record
refused "two keys, one after the other" \
  "$(in_file "$COMMIT" server.txt 1 private-key)$NL$(in_file "$COMMIT" server.txt 8 private-key)" "$repo" "${PUSH[@]}"
pair key-json
json=$(pem "RSA PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$json")")
printf '{"key": "%s"}\n' "$(awk '{ printf "%s\\n", $0 }' <<<"$json")" | put "$repo" key.json
record
refused "a key on one line, in JSON" "$(in_file "$COMMIT" key.json 1 private-key)" "$repo" "${PUSH[@]}"
mapfile -d '' -t keys < <(key_examples tps)
mapfile -d '' -t others < <(key_examples fps)
{ [ "${#keys[@]}" -gt 0 ] && [ "${#others[@]}" -gt 0 ]; } || could_not_run "gitleaks' test of private-key has no examples"
for text in "${others[@]}"; do [[ $text == *-----BEGIN* ]] || could_not_run "a text without a key of gitleaks has no block"; done
pair key-gitleaks
for i in "${!keys[@]}"; do
  [ "${keys[i]:0:10}" = "-----BEGIN" ] || could_not_run "an example of a key of gitleaks is not one"
  VALUES+=("$(sed -n 2p <<<"${keys[i]}")")
  put "$repo" "key-$i.txt" "${keys[i]}"
done
record
places=$(for i in "${!keys[@]}"; do in_file "$COMMIT" "key-$i.txt" 1 private-key; done)
refused "the keys of gitleaks' own test" "$places" "$repo" "${PUSH[@]}"
pair key-gitleaks-none
for i in "${!others[@]}"; do put "$repo" "text-$i.txt" "${others[i]}"; done
record
accepted "the texts without a key of gitleaks' own test" "$repo" "${PUSH[@]}"
# An example, a line, and a block with a line of text, where each branch puts a key. The merge keeps both, as two blocks.
pair key-merge
{ example_key; echo "A note."; example_key; } | put "$repo" server.txt
past "$repo"
publish main
must "$repo" branch other
in_block() { printf -- '-----BEGIN PRIVATE KEY-----\n%s\n-----END PRIVATE KEY-----\n' "$@"; }
body
first=$BODY
{ example_key; echo "A note."; in_block "$first"; } | put "$repo" server.txt
record "feat: a key"
ONE=$COMMIT
must "$repo" checkout -q other
body
second=$BODY
{ example_key; echo "A note."; in_block "$second"; } | put "$repo" server.txt
record "feat: another key"
TWO=$COMMIT
must "$repo" checkout -q main
if g "$repo" merge -q --no-edit other >/dev/null 2>&1; then could_not_run "the merge of the two keys has no conflict"; fi
{ example_key; echo "A note."; in_block "$first"; in_block "$second"; } | put "$repo" server.txt
record "merge: both keys"
refused "two keys of two branches, both kept by their merge" \
  "$(in_file "$ONE" server.txt 5 private-key)$NL$(in_file "$TWO" server.txt 5 private-key)" "$repo" "${PUSH[@]}"
# Five dashes or more in front of the last line: a patch that removes a key, and a key in comments of SQL.
pair key-patch
{ printf 'diff --git a/server.pem b/server.pem\ndeleted file mode 100644\n--- a/server.pem\n+++ /dev/null\n'
  printf '@@ -1,7 +0,0 @@\n'; sed 's/^/-/' <<<"$key"; } | put "$repo" key.patch
{ echo 'select 1;'; sed 's/^/--/' <<<"$key"; } | put "$repo" key.sql
record
refused "a key in a patch that removes it, and in comments of SQL" \
  "$(in_file "$COMMIT" key.patch 6 private-key)$NL$(in_file "$COMMIT" key.sql 2 private-key)" "$repo" "${PUSH[@]}"
# A key without its last line, then another block: each is named.
pair key-cut
cut=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$cut")")
{ sed '$d' <<<"$cut"; echo "$other"; } | put "$repo" server.txt
record
refused "a key without its last line, and one under it" \
  "$(in_file "$COMMIT" server.txt 1 private-key-no-end)$NL$(in_file "$COMMIT" server.txt 7 private-key)" "$repo" "${PUSH[@]}"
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
  pair "key-lone-$lines"
  lone "$above" "$count" "$key" | put "$repo" server.txt
  past "$repo"
  publish main
  lone "$above" "$count" "$changed" | put "$repo" server.txt
  record
  place=$((3 + count))
  if [ -n "$above" ]; then place=$((place + 3)); fi
  refused "a key under a first line alone ($lines), its body changed" "$(in_file "$COMMIT" server.txt "$place" private-key)" \
    "$repo" "${PUSH[@]}"
done
# Below a first line alone, each branch fills in one example, and the merge keeps both keys.
pair key-merge-lone
lone "" 2 "$(example_key)" | put "$repo" server.txt
past "$repo"
publish main
must "$repo" branch other
lone "" 2 "$(in_block "$first")" | put "$repo" server.txt
record "feat: a key"
ONE=$COMMIT
must "$repo" checkout -q other
lone "" 2 "$(in_block "$second")" | put "$repo" server.txt
record "feat: another key"
TWO=$COMMIT
must "$repo" checkout -q main
if g "$repo" merge -q --no-edit other >/dev/null 2>&1; then could_not_run "the merge of the two keys has no conflict"; fi
lone "" 2 "$(in_block "$first")$NL$(in_block "$second")" | put "$repo" server.txt
record "merge: both keys"
refused "two keys of two branches below a first line alone, both kept by their merge" \
  "$(in_file "$ONE" server.txt 5 private-key)$NL$(in_file "$TWO" server.txt 5 private-key)" "$repo" "${PUSH[@]}"
# A key without its last line ends at the first line of the next block of any kind, which that block keeps: below it a
# certificate, or another key without its last line, also below a first line alone. Each key is then named from its own
# first line, and a later change of its body is refused there.
certificate=$(pem CERTIFICATE)
third=$(pem "PRIVATE KEY")
VALUES+=("$(sed -n 2p <<<"$third")")
# no_end KEY: that key without its last line.
no_end() { sed '$d' <<<"$1"; }
pair key-cut-certificate
{ no_end "$cut"; echo "$certificate"; } | put "$repo" server.txt
record
refused "a key without its last line, and a certificate under it" "$(in_file "$COMMIT" server.txt 1 private-key-no-end)" \
  "$repo" "${PUSH[@]}"
# later NAME PLACE RULE BEFORE AFTER: BEFORE pushed, then AFTER, which changes the body of one key, is refused at PLACE.
later() {
  pair "$1"
  echo "$4" | put "$repo" server.txt
  past "$repo"
  publish main
  echo "$5" | put "$repo" server.txt
  record
  refused "$1, the body of a key changed" "$(in_file "$COMMIT" server.txt "$2" "$3")" "$repo" "${PUSH[@]}"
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

# The check reads the texts of a large push in parts. The stand-in lets gitleaks read no folder of more than 40 MB.
start large
pair large
many() { ordinary 1 115000; keyed "$1"; echo "This is the text $2."; }
old_body placeholder
many "$BODY" 0 | put "$repo" large.txt
[ "$(wc -c <"$repo/large.txt")" -gt 5000000 ] || could_not_run "the text is smaller than it should be"
past "$repo"
publish main
each=()
for number in {1..12}; do
  body
  many "$BODY" "$number" | put "$repo" large.txt
  record
  each+=("$(in_file "$COMMIT" large.txt 115003 private-key)")
done
if home_of largeFolder; then
  before=$(now)
  GC_HOME=$VARIANT_HOME refused "12 commits, each with another key in a text of 5 MB" "$(printf '%s\n' "${each[@]}")" "$repo" "${PUSH[@]}"
  echo "    the check of 12 changes in a text of 5 MB takes $(($(now) - before)) ms"
fi
finish

nothing_left
gc_end "a secret that a commit changes in part is refused at push, and one that it does not touch is not named"
