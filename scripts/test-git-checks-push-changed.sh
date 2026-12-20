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
  replaced moved merge merge-three numbers under-a-name in-front each-commit two-ways untouched untouched-merges allow
  large nothing-left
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
  keyed "$BODY" | put "$repo" server.txt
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
  # The first change brings a key, and the last one another.
  case $number in 1 | 12) body ;; esac
  many "$BODY" "$number" | put "$repo" large.txt
  record
  case $number in 1 | 12) each+=("$(in_file "$COMMIT" large.txt 115003 private-key)") ;; esac
done
if home_of largeFolder; then
  before=$(now)
  GC_HOME=$VARIANT_HOME refused "12 commits, each with a change in a text of 5 MB" "$(printf '%s\n' "${each[@]}")" "$repo" "${PUSH[@]}"
  echo "    the check of 12 changes in a text of 5 MB takes $(($(now) - before)) ms"
fi
finish

nothing_left
gc_end "a secret that a commit changes in part is refused at push, and one that it does not touch is not named"
