#!/usr/bin/env bash
# The upstream side of the flake inputs that carry plugins, read independently of the lock.
#   upstream.sh heads LOCK OUT_FILE INPUT...
#     For each INPUT (a root input of LOCK, locked as type github): the commit its repository's default branch points
#     to now (git ls-remote URL HEAD). OUT_FILE, which must not exist, gets one "INPUT=REV" line each, the form
#     check-lock-pins.sh --rev takes.
#   upstream.sh tags LOCK INPUT...
#     For each INPUT: the tags of its repository that point at the revision LOCK holds, or "no tag".
#   upstream.sh trees LOCK OUT_MAP NAME|@FILE...
#     The plugin folders at the revisions LOCK holds, fetched with builtins.fetchTree; each tree's NAR hash must be the
#     lock's narHash. OUT_MAP, which must not exist, gets one "NAME FOLDER" line per plugin, sorted. A NAME that is
#     also a root input of LOCK is that input's root; every other NAME is plugins/NAME of the claude-plugins-official
#     input. A NAR hash that differs from the lock, or a missing folder, is a FAIL, and no map is written. Each NAME
#     is one folder name (letters, digits, ".", "_" and "-"; not "." or ".."), given once: it is the first word of
#     its map line, and the map names a plugin once (Task 2's read_map refuses a name given twice); any other is
#     COULD NOT RUN.
# OUT_FILE and OUT_MAP are records. Each is checked before any network read (it must not exist, and its folder must
# be writable), and written at the end, never over a file; a write that fails removes what it wrote, so that a rerun
# is not refused with "exists already".
# It reads from GitHub, and trees adds the fetched trees to the Nix store (a fetch, not a build). No credential
# prompt is ever shown: with GIT_TERMINAL_PROMPT=0 alone, git still opened an ssh-askpass dialog for a repository
# that asked for credentials (measured 2026-12-13), so the askpass variables and the credential helper are emptied
# too; a repository that asks is COULD NOT RUN.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

check_lock() {
  [ -r "$1" ] || could_not_run "cannot read $1"
  [ "$(jq -r '(.nodes | type) == "object" and (.root | type) == "string"' "$1")" = true ] \
    || could_not_run "$1 is not a flake lock file"
}

# input_of LOCK INPUT sets OWNER, REPO, REV and NAR from the lock entry of a root input locked as type github.
input_of() {
  local g
  g=$(jq -r --arg i "$2" '.nodes[.root].inputs[$i] as $n
    | if ($n | type) != "string" then "-"
      else .nodes[$n].locked | if .type == "github" then "\(.owner) \(.repo) \(.rev) \(.narHash)" else "-" end
      end' "$1") || could_not_run "cannot read $1"
  read -r OWNER REPO REV NAR <<<"$g"
  [ "$OWNER" != - ] || could_not_run "$2 is not a root input of $1 locked as type github"
  # The narHash is matched by its form: jq prints a missing one as "null", which is not empty.
  [[ $OWNER =~ ^[A-Za-z0-9._-]+$ && $REPO =~ ^[A-Za-z0-9._-]+$ && $REV =~ ^[0-9a-f]{40}$ \
    && $NAR =~ ^sha256-[A-Za-z0-9+/]+=*$ ]] \
    || could_not_run "$2: unexpected github entry in $1: $g"
}

ls_remote() {
  GIT_TERMINAL_PROMPT=0 GIT_ASKPASS='' SSH_ASKPASS='' \
    timeout 120 git -c credential.helper= -c core.askPass= ls-remote "$@"
}

# need_new_output OUT: OUT must not exist, and its folder must exist and be writable.
need_new_output() {
  local dir
  dir=$(dirname -- "$1")
  [ ! -e "$1" ] || could_not_run "$1 exists already"
  { [ -d "$dir" ] && [ -w "$dir" ]; } || could_not_run "cannot write $1: no writable folder $dir"
}

# write_new FILE OUT copies FILE to OUT, which must not exist: set -C refuses a file that exists, and a copy that fails
# removes the file it created.
write_new() {
  ( set -C; : >"$2" ) 2>"$WORK/err" || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot create $2"; }
  # From here OUT is the empty file this run has just created.
  if ! cat -- "$1" >"$2" 2>"$WORK/err"; then
    sed 's/^/    /' "$WORK/err" >&2
    rm -f -- "$2" || true
    [ ! -e "$2" ] || could_not_run "cannot write $2, nor remove the partial file: remove it before a rerun"
    could_not_run "cannot write $2; the partial file is removed"
  fi
}

cmd_heads() {
  [ $# -ge 3 ] || could_not_run "usage: upstream.sh heads LOCK OUT_FILE INPUT..."
  local lock=$1 out=$2 i s tip
  shift 2
  check_lock "$lock"
  need_new_output "$out"
  command -v git >/dev/null 2>&1 || could_not_run "git is not on PATH"
  make_workdir
  : >"$WORK/heads"
  for i in "$@"; do
    input_of "$lock" "$i"
    s=0
    ls_remote "https://github.com/$OWNER/$REPO" HEAD >"$WORK/ls" 2>"$WORK/err" || s=$?
    if [ "$s" -ne 0 ]; then
      sed 's/^/    /' "$WORK/err" >&2
      could_not_run "git ls-remote https://github.com/$OWNER/$REPO failed (status $s)"
    fi
    tip=$(awk '$2 == "HEAD" { print $1 }' "$WORK/ls")
    [[ $tip =~ ^[0-9a-f]{40}$ ]] || could_not_run "no HEAD commit for $OWNER/$REPO in the answer: $(head -c 200 "$WORK/ls")"
    echo "$i=$tip" >>"$WORK/heads"
    if [ "$tip" = "$REV" ]; then
      echo "$i: $OWNER/$REPO HEAD is $tip, the locked revision"
    else
      echo "$i: $OWNER/$REPO HEAD is $tip (locked: $REV)"
    fi
  done
  write_new "$WORK/heads" "$out"
  pass "$# head(s) written to $out"
}

cmd_tags() {
  [ $# -ge 2 ] || could_not_run "usage: upstream.sh tags LOCK INPUT..."
  local lock=$1 i s found
  shift
  check_lock "$lock"
  command -v git >/dev/null 2>&1 || could_not_run "git is not on PATH"
  make_workdir
  for i in "$@"; do
    input_of "$lock" "$i"
    s=0
    ls_remote --tags "https://github.com/$OWNER/$REPO" >"$WORK/ls" 2>"$WORK/err" || s=$?
    if [ "$s" -ne 0 ]; then
      sed 's/^/    /' "$WORK/err" >&2
      could_not_run "git ls-remote --tags https://github.com/$OWNER/$REPO failed (status $s)"
    fi
    # A lightweight tag's line carries the commit itself; an annotated tag's commit is on its "^{}" line.
    found=$(awk -v rev="$REV" '$1 == rev { sub(/^refs\/tags\//, "", $2); sub(/\^\{\}$/, "", $2); print $2 }' "$WORK/ls" \
      | LC_ALL=C sort -u | paste -sd ' ')
    echo "$i: $OWNER/$REPO at $REV: ${found:-no tag} ($(wc -l <"$WORK/ls") tag lines read)"
  done
  pass "tags read for $# input(s)"
}

cmd_trees() {
  [ $# -ge 3 ] || could_not_run "usage: upstream.sh trees LOCK OUT_MAP NAME|@FILE..."
  local lock=$1 out=$2 n i rel s got folder isroot problems=0
  local -A root=() seen=()
  shift 2
  check_lock "$lock"
  need_new_output "$out"
  command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
  expand_names "$@"
  # Every name is checked before anything is fetched (see the head of this script).
  for n in "${NAMES[@]}"; do
    [[ $n =~ ^[A-Za-z0-9._-]+$ && $n != . && $n != .. ]] || could_not_run "$n: not a plugin name"
    [ -z "${seen[$n]+set}" ] || could_not_run "$n is given twice"
    seen[$n]=1
  done
  make_workdir
  : >"$WORK/map"
  for n in "${NAMES[@]}"; do
    # The result is assigned before its test: inside the test, a jq that failed would read as "not a root input".
    isroot=$(jq -r --arg i "$n" '.nodes[.root].inputs | has($i)' "$lock") \
      || could_not_run "cannot read the root inputs of $lock"
    if [ "$isroot" = true ]; then
      i=$n rel=""
    else
      i=claude-plugins-official rel="/plugins/$n"
    fi
    if [ -z "${root[$i]+set}" ]; then
      input_of "$lock" "$i"
      # The field is "path", not "outPath": nix eval --json prints a set that has an outPath as that path alone.
      s=0
      nix eval --impure --json --expr "let t = builtins.fetchTree { type = \"github\"; owner = \"$OWNER\"; repo = \"$REPO\"; rev = \"$REV\"; }; in { path = t.outPath; narHash = t.narHash; }" \
        >"$WORK/tree" 2>"$WORK/err" || s=$?
      if [ "$s" -ne 0 ]; then
        sed 's/^/    /' "$WORK/err" >&2
        could_not_run "cannot fetch github:$OWNER/$REPO/$REV (status $s)"
      fi
      folder=$(jq -r '.path' "$WORK/tree")
      got=$(jq -r '.narHash' "$WORK/tree")
      [ -d "$folder" ] || could_not_run "fetchTree gave no folder for github:$OWNER/$REPO/$REV ($folder)"
      if [ "$got" = "$NAR" ]; then
        echo "$i: github:$OWNER/$REPO/$REV is $folder, NAR hash $got as locked"
      else
        echo "WRONG: $i: github:$OWNER/$REPO/$REV has NAR hash $got, the lock says $NAR"
        problems=$((problems + 1))
      fi
      root[$i]=$folder
    fi
    if [ -d "${root[$i]}$rel" ]; then
      echo "$n ${root[$i]}$rel" >>"$WORK/map"
    else
      echo "WRONG: $n: no folder ${rel#/} in the $i input"
      problems=$((problems + 1))
    fi
  done
  [ "$problems" -eq 0 ] || fail "$problems problem(s); no map written"
  LC_ALL=C sort "$WORK/map" >"$WORK/map.sorted" || could_not_run "cannot sort the map"
  write_new "$WORK/map.sorted" "$out"
  pass "${#NAMES[@]} plugin folder(s) mapped in $out"
}

[ $# -ge 1 ] || could_not_run "usage: upstream.sh heads|tags|trees ... (see the head of this script)"
sub=$1
shift
case $sub in
  heads) cmd_heads "$@" ;;
  tags) cmd_tags "$@" ;;
  trees) cmd_trees "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
