#!/usr/bin/env bash
# Test of compare-rebuilt-plugins.sh: it compares each plugin folder of a new build with the same plugin's folder in
# an old one, and accepts a file that differs only in the store paths it names.
# It never reads ~/.claude: every folder it gives the script is one it wrote in its own scratch folder (make_workdir).
# Usage: test-compare-rebuilt-plugins.sh REVISION|worktree
#   compare-rebuilt-plugins.sh and lib/common.sh are taken from REVISION of this repository, or from its working tree,
#   and copied into the scratch folder, where they run.
# Each case writes an old and a new root, each holding the plugins planted-a and planted-b as links to folders, as
# home-manager links them, with the same files: a script naming a store path, a text file, an executable. Cases:
#   same             nothing changed: PASS "2 plugins, 6 files: 6 identical, 0 differ only in store paths"
#   store-hash       planted-b's script names the same store name under a new hash: PASS "... 5 identical, 1 differ only
#                    in store paths", and a line "planted-b: run.sh differs only in store paths (same names, new hashes)"
#   store-version    the store name changes version too (bash-5.3 to bash-5.4): PASS with "1 differ only in store
#                    paths", and the line names both: "bash-5.3 -> bash-5.4"
#   after-store-path a change after the store path, past a slash (bin/bash -e to bin/bash -x): FAIL, "content differs:
#                    run.sh"
#   after-name-N     for each byte that may follow a store path's name and is not a name character (blank, quotes,
#                    backtick, ; : , ( ) < > | $ { } [ ] \ & !, a NUL, a control byte, a byte above 127): the name then
#                    that byte, then a change: FAIL "content differs: hooks/run.sh", one case per byte
#   swapped          two store paths of one line in the other order, hashes unchanged: PASS, the line names both name
#                    changes ("coreutils-9.12 -> gnugrep-3.12, gnugrep-3.12 -> coreutils-9.12"), and no "same names" line
#   repeated         the store names foo foo bar against foo bar bar: PASS, the line names "foo -> bar"
#   name-chars       names with every character Nix allows beyond letters, digits, . and - (capitals, _, +, ?, =) change
#                    version: PASS, the line names the three changes
#   placeholder      the old copy holds the placeholder's own text, /nix/store/STORE, where the new one has a store path:
#                    COULD NOT RUN "holds the text /nix/store/STORE"
#   placeholder-swap that text and a store path swap places, the hash unchanged: COULD NOT RUN, the same text
#   inside-store     a change inside the store path, below its name (bin/bash to bin/sh): FAIL, "content differs"
#   text             a text file changed: FAIL "content differs: notes.md"
#   exec-bit         the executable loses its executable bit: FAIL "executable bit differs: tool"
#   only-new         a file added in the new folder: FAIL "only in new: extra.md"
#   only-old         a file removed from the new folder: FAIL "only in old: notes.md"
#   no-plugin        planted-b missing from the new root: FAIL "planted-b: no folder in the new root"
#   no-plugin-old    planted-b missing from the old root: FAIL "planted-b: no folder in the old root"
#   broken-link      a link to nothing in the new folder: FAIL "broken link in new: dangling"
#   broken-link-old  a link to nothing in the old folder only: FAIL "broken link in old: dangling"
#   empty-dir        an empty folder added in the new folder: FAIL "folder only in new: emptydir"
#   empty-dir-old    an empty folder only in the old folder: FAIL "folder only in old: emptydir"
#   disjoint         planted-a holds only notes.md in the old folder and only extra.md in the new one, planted-b removed
#                    from both roots and the names: FAIL (not COULD NOT RUN) "only in new: extra.md"
#   unnamed          the new root holds a third plugin, planted-c, not named: FAIL "in the new root, not named:
#                    planted-c"
#   unnamed-old      the same in the old root: FAIL "in the old root, not named: planted-c"
#   root-link        the new root given as a link to a root holding planted-c, not named: FAIL "in the new root, not
#                    named: planted-c" (find must list the entries of a root given as a link)
#   twice            planted-a given twice: COULD NOT RUN "planted-a is given twice"
#   no-names         no plugin name: COULD NOT RUN "no name given"
#   no-root          the old root does not exist: COULD NOT RUN "no folder at"
# PASS when every case gives its expected status and text; FAIL names the others; COULD NOT RUN when a case cannot be
# set up.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

[ $# -eq 1 ] || could_not_run "usage: test-compare-rebuilt-plugins.sh REVISION|worktree"
src=$1
make_workdir
mkdir -p "$WORK/src/lib" "$WORK/cases" || could_not_run "cannot make the scratch folders"
for f in compare-rebuilt-plugins.sh lib/common.sh; do
  if [ "$src" = worktree ]; then
    cp "$REPO_ROOT/scripts/$f" "$WORK/src/$f" || could_not_run "cannot copy scripts/$f from the working tree"
  else
    git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$WORK/src/$f" || could_not_run "no scripts/$f at $src"
  fi
done
chmod 755 "$WORK/src/compare-rebuilt-plugins.sh"
echo "compare-rebuilt-plugins.sh under test: $src (sha256 $(sha256sum "$WORK/src/compare-rebuilt-plugins.sh" | cut -c1-16))"

H1=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
H2=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
# plugin DIR STORE_HASH STORE_NAME: one plugin folder, its script naming /nix/store/STORE_HASH-STORE_NAME/bin/bash.
plugin() {
  mkdir -p "$1/hooks" || could_not_run "cannot make $1"
  printf '#!/nix/store/%s-%s/bin/bash -e\necho planted\n' "$2" "$3" >"$1/hooks/run.sh" || could_not_run "cannot write $1/hooks/run.sh"
  printf '# planted notes\n' >"$1/notes.md" || could_not_run "cannot write $1/notes.md"
  printf 'planted tool\n' >"$1/tool" && chmod 755 "$1/tool" || could_not_run "cannot write $1/tool"
}
# setup CASE: CASE/old and CASE/new, each a root of links to the folders CASE/store-old-* and CASE/store-new-*.
setup() {
  local c=$WORK/cases/$1 n side
  mkdir -p "$c/old" "$c/new" || could_not_run "cannot make the roots of $1"
  for side in old new; do
    for n in planted-a planted-b; do
      plugin "$c/store-$side-$n" "$H1" bash-5.3
      ln -s "$c/store-$side-$n" "$c/$side/$n" || could_not_run "cannot link $c/$side/$n"
    done
  done
}

problems=0
# run_case CASE STATUS TEXT [ARGUMENT...]: runs the script on CASE's roots (or on the ARGUMENTs, when given) and checks
# its status and that its output holds TEXT.
run_case() {
  local name=$1 want=$2 text=$3 status=0
  shift 3
  local c=$WORK/cases/$name
  local -a args=("$c/old" "$c/new" planted-a planted-b)
  if [ $# -gt 0 ]; then args=("$@"); fi
  "$WORK/src/compare-rebuilt-plugins.sh" "${args[@]}" >"$c.out" 2>&1 || status=$?
  if [ "$status" -ne "$want" ]; then
    echo "WRONG: $name: status $status, expected $want"; sed 's/^/    /' "$c.out"; problems=$((problems + 1)); return
  fi
  if ! grep -qF -- "$text" "$c.out"; then
    echo "WRONG: $name: the output does not hold: $text"; sed 's/^/    /' "$c.out"; problems=$((problems + 1)); return
  fi
  echo "ok: $name: status $status, \"$text\""
}

setup same
run_case same 0 "PASS: 2 plugins, 6 files: 6 identical, 0 differ only in store paths"

setup store-hash
plugin "$WORK/cases/store-hash/store-new-planted-b" "$H2" bash-5.3
run_case store-hash 0 "planted-b: hooks/run.sh differs only in store paths (same names, new hashes)"
grep -qF "PASS: 2 plugins, 6 files: 5 identical, 1 differ only in store paths" "$WORK/cases/store-hash.out" \
  || { echo "WRONG: store-hash: no PASS line with the counts"; problems=$((problems + 1)); }

setup store-version
plugin "$WORK/cases/store-version/store-new-planted-b" "$H2" bash-5.4
run_case store-version 0 "bash-5.3 -> bash-5.4"
grep -qF "1 differ only in store paths" "$WORK/cases/store-version.out" \
  || { echo "WRONG: store-version: no count of files differing only in store paths"; problems=$((problems + 1)); }

setup after-store-path
printf '#!/nix/store/%s-bash-5.3/bin/bash -x\necho planted\n' "$H2" >"$WORK/cases/after-store-path/store-new-planted-b/hooks/run.sh" \
  || could_not_run "cannot plant after-store-path"
run_case after-store-path 1 "content differs: hooks/run.sh"

setup inside-store
printf '#!/nix/store/%s-bash-5.3/bin/sh -e\necho planted\n' "$H2" >"$WORK/cases/inside-store/store-new-planted-b/hooks/run.sh" \
  || could_not_run "cannot plant inside-store"
run_case inside-store 1 "content differs: hooks/run.sh"

# after-name cases: each byte follows the store name, then the old file says a and the new one says b.
i=0
for b in ' ' '"' "'" '`' ';' ':' ',' '(' ')' '<' '>' '|' '$' '{' '}' '[' ']' '\\' '&' '!' '\000' '\001' '\303\251'; do
  i=$((i + 1)); setup "after-name-$i"
  printf "#!/nix/store/%s-bash-5.3${b}a\n" "$H1" >"$WORK/cases/after-name-$i/store-old-planted-b/hooks/run.sh" || could_not_run "cannot plant after-name-$i"
  printf "#!/nix/store/%s-bash-5.3${b}b\n" "$H2" >"$WORK/cases/after-name-$i/store-new-planted-b/hooks/run.sh" || could_not_run "cannot plant after-name-$i"
  run_case "after-name-$i" 1 "content differs: hooks/run.sh"
done
[ "$i" -eq 23 ] || could_not_run "the after-name cases are $i, not 23"

setup swapped
printf 'PATH=/nix/store/%s-coreutils-9.12/bin:/nix/store/%s-gnugrep-3.12/bin\n' "$H1" "$H2" >"$WORK/cases/swapped/store-old-planted-b/hooks/run.sh" || could_not_run "cannot plant swapped"
printf 'PATH=/nix/store/%s-gnugrep-3.12/bin:/nix/store/%s-coreutils-9.12/bin\n' "$H2" "$H1" >"$WORK/cases/swapped/store-new-planted-b/hooks/run.sh" || could_not_run "cannot plant swapped"
run_case swapped 0 "(coreutils-9.12 -> gnugrep-3.12, gnugrep-3.12 -> coreutils-9.12)"
if grep -qF "same names" "$WORK/cases/swapped.out"; then echo "WRONG: swapped: the output says same names"; problems=$((problems + 1)); fi

setup repeated
printf '/nix/store/%s-foo /nix/store/%s-foo /nix/store/%s-bar\n' "$H1" "$H1" "$H1" >"$WORK/cases/repeated/store-old-planted-b/hooks/run.sh" || could_not_run "cannot plant repeated"
printf '/nix/store/%s-foo /nix/store/%s-bar /nix/store/%s-bar\n' "$H1" "$H1" "$H1" >"$WORK/cases/repeated/store-new-planted-b/hooks/run.sh" || could_not_run "cannot plant repeated"
run_case repeated 0 "foo -> bar"
if grep -qF "same names" "$WORK/cases/repeated.out"; then echo "WRONG: repeated: the output says same names"; problems=$((problems + 1)); fi

setup name-chars
printf '/nix/store/%s-perl5.40-JSON_PP-4.16 /nix/store/%s-libstdc++-14 /nix/store/%s-x?y=1\n' "$H1" "$H1" "$H1" >"$WORK/cases/name-chars/store-old-planted-b/hooks/run.sh" || could_not_run "cannot plant name-chars"
printf '/nix/store/%s-perl5.40-JSON_PP-4.17 /nix/store/%s-libstdc++-15 /nix/store/%s-x?y=2\n' "$H2" "$H2" "$H2" >"$WORK/cases/name-chars/store-new-planted-b/hooks/run.sh" || could_not_run "cannot plant name-chars"
run_case name-chars 0 "(perl5.40-JSON_PP-4.16 -> perl5.40-JSON_PP-4.17, libstdc++-14 -> libstdc++-15, x?y=1 -> x?y=2)"

setup placeholder
printf 'a /nix/store/STORE b\n' >"$WORK/cases/placeholder/store-old-planted-b/hooks/run.sh" || could_not_run "cannot plant placeholder"
printf 'a /nix/store/%s-foo b\n' "$H1" >"$WORK/cases/placeholder/store-new-planted-b/hooks/run.sh" || could_not_run "cannot plant placeholder"
run_case placeholder 2 "holds the text /nix/store/STORE"

setup placeholder-swap
printf '/nix/store/STORE /nix/store/%s-foo\n' "$H1" >"$WORK/cases/placeholder-swap/store-old-planted-b/hooks/run.sh" || could_not_run "cannot plant placeholder-swap"
printf '/nix/store/%s-foo /nix/store/STORE\n' "$H1" >"$WORK/cases/placeholder-swap/store-new-planted-b/hooks/run.sh" || could_not_run "cannot plant placeholder-swap"
run_case placeholder-swap 2 "holds the text /nix/store/STORE"

setup text
printf '# planted notes, changed\n' >"$WORK/cases/text/store-new-planted-a/notes.md" || could_not_run "cannot plant text"
run_case text 1 "content differs: notes.md"

setup exec-bit
chmod 644 "$WORK/cases/exec-bit/store-new-planted-a/tool" || could_not_run "cannot plant exec-bit"
run_case exec-bit 1 "executable bit differs: tool"

setup only-new
printf 'extra\n' >"$WORK/cases/only-new/store-new-planted-a/extra.md" || could_not_run "cannot plant only-new"
run_case only-new 1 "only in new: extra.md"

setup only-old
rm "$WORK/cases/only-old/store-new-planted-a/notes.md" || could_not_run "cannot plant only-old"
run_case only-old 1 "only in old: notes.md"

setup no-plugin
rm "$WORK/cases/no-plugin/new/planted-b" || could_not_run "cannot plant no-plugin"
run_case no-plugin 1 "planted-b: no folder in the new root"

setup no-plugin-old
rm "$WORK/cases/no-plugin-old/old/planted-b" || could_not_run "cannot plant no-plugin-old"
run_case no-plugin-old 1 "planted-b: no folder in the old root"

setup broken-link-old
ln -s "$WORK/cases/broken-link-old/nothing-here" "$WORK/cases/broken-link-old/store-old-planted-a/dangling" || could_not_run "cannot plant broken-link-old"
run_case broken-link-old 1 "broken link in old: dangling"

setup empty-dir
mkdir "$WORK/cases/empty-dir/store-new-planted-a/emptydir" || could_not_run "cannot plant empty-dir"
run_case empty-dir 1 "folder only in new: emptydir"

setup empty-dir-old
mkdir "$WORK/cases/empty-dir-old/store-old-planted-a/emptydir" || could_not_run "cannot plant empty-dir-old"
run_case empty-dir-old 1 "folder only in old: emptydir"

setup disjoint
rm "$WORK/cases/disjoint/store-old-planted-a/hooks/run.sh" "$WORK/cases/disjoint/store-old-planted-a/tool" "$WORK/cases/disjoint/store-new-planted-a/hooks/run.sh" "$WORK/cases/disjoint/store-new-planted-a/tool" "$WORK/cases/disjoint/store-new-planted-a/notes.md" \
  && rmdir "$WORK/cases/disjoint/store-old-planted-a/hooks" "$WORK/cases/disjoint/store-new-planted-a/hooks" \
  && printf 'extra\n' >"$WORK/cases/disjoint/store-new-planted-a/extra.md" && rm "$WORK/cases/disjoint/old/planted-b" "$WORK/cases/disjoint/new/planted-b" \
  || could_not_run "cannot plant disjoint"
run_case disjoint 1 "only in new: extra.md" "$WORK/cases/disjoint/old" "$WORK/cases/disjoint/new" planted-a

setup broken-link
ln -s "$WORK/cases/broken-link/nothing-here" "$WORK/cases/broken-link/store-new-planted-a/dangling" || could_not_run "cannot plant broken-link"
run_case broken-link 1 "broken link in new: dangling"

setup unnamed
plugin "$WORK/cases/unnamed/store-new-planted-c" "$H1" bash-5.3
ln -s "$WORK/cases/unnamed/store-new-planted-c" "$WORK/cases/unnamed/new/planted-c" || could_not_run "cannot plant unnamed"
run_case unnamed 1 "in the new root, not named: planted-c"

setup unnamed-old
plugin "$WORK/cases/unnamed-old/store-old-planted-c" "$H1" bash-5.3
ln -s "$WORK/cases/unnamed-old/store-old-planted-c" "$WORK/cases/unnamed-old/old/planted-c" || could_not_run "cannot plant unnamed-old"
run_case unnamed-old 1 "in the old root, not named: planted-c"

setup root-link
plugin "$WORK/cases/root-link/store-new-planted-c" "$H1" bash-5.3
ln -s "$WORK/cases/root-link/store-new-planted-c" "$WORK/cases/root-link/new/planted-c" && ln -s "$WORK/cases/root-link/new" "$WORK/cases/root-link/new-link" \
  || could_not_run "cannot plant root-link"
run_case root-link 1 "in the new root, not named: planted-c" "$WORK/cases/root-link/old" "$WORK/cases/root-link/new-link" planted-a planted-b

setup twice
run_case twice 2 "COULD NOT RUN: planted-a is given twice" "$WORK/cases/twice/old" "$WORK/cases/twice/new" planted-a planted-b planted-a

setup no-names
run_case no-names 2 "COULD NOT RUN: no name given" "$WORK/cases/no-names/old" "$WORK/cases/no-names/new"

setup no-root
run_case no-root 2 "COULD NOT RUN: no folder at $WORK/cases/no-root/absent" "$WORK/cases/no-root/absent" "$WORK/cases/no-root/new" planted-a planted-b

if [ "$problems" -eq 0 ]; then pass "every case of compare-rebuilt-plugins.sh gives its expected result"; fi
fail "$problems case(s) wrong"
