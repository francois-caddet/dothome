#!/usr/bin/env bash
# How long security-guidance's UserPromptSubmit hook makes a prompt wait, measured on copies of the user's
# repositories, with no model call (spec step 2, item 2; design decision 12).
#   time-prompt-hook.sh census ROOT OUT
#     Every git work tree under ROOT, on ROOT's file system, one line each in OUT, most tracked files first, then by
#     folder: "FILES BYTES ORIGIN FOLDER". FILES is the count of files git lists in the index; BYTES is the tracked
#     files' size at HEAD; ORIGIN is the remote "origin" in lower case, without its scheme, user (and password) or
#     ".git", with each space, "%" or control character in it written %XX (both bytes of a UTF-8 C1 control), or "-"
#     when there is none; FOLDER, the rest of the line, is absolute and may hold spaces. Folders named node_modules,
#     target, .cache, .direnv, .cargo, .rustup, .local, .npm and .claude are left out: build outputs, caches and tools'
#     own clones. Skipped, each with a line that says why: a .git that is not the top of a work tree; a work tree git
#     cannot list, cannot size at HEAD (a partial clone that lacks blobs, for one) or whose origin it cannot read; a
#     folder whose name holds a control character (a UTF-8 C1 one too, whatever the locale), which a line of OUT
#     cannot carry. When find cannot read a folder,
#     a note gives find's own lines. OUT must not exist.
#   time-prompt-hook.sh copy SOURCE DEST [--factor N]
#     DEST becomes a copy of the work tree SOURCE as the hook sees it: a clone that holds its own copy of SOURCE's
#     objects, with no alternates and no hard links (the hook's git writes objects and freshens the files of those it
#     finds, which in shared or linked files would change SOURCE's modification times), checked out at SOURCE's HEAD,
#     then SOURCE's modified tracked files copied in and its deleted tracked files removed. Ignored and untracked files
#     are left out. "Modified" is git diff-index's: changed, or with file information (time, size)
#     that differs from the index. A file that replaces a tracked link is copied in as a file: nothing is written where
#     the link points. Not carried, and said so: staged additions and the new sides of staged renames (counted in the
#     PASS line), and SOURCE's repository-local settings, in its git folder's config, its config.worktree and the files
#     they include, that change how git keeps the index (core.fsmonitor, core.untrackedCache, feature.manyFiles,
#     core.splitIndex, index.version, index.threads, index.skipHash, core.sparseCheckout; their values are printed, each
#     with its scope, or "none set"). COULD NOT RUN when SOURCE borrows objects (an objects/info/alternates file, as
#     clone --shared or --reference leaves): its copy would borrow them too, and the hook's git would freshen files in
#     the folders it names. COULD NOT RUN also when DEST exists, when the free space where DEST goes is less than N
#     times (default 2) the tracked bytes plus the size of SOURCE's objects folder (its main repository's, for a linked
#     work tree), and when N, or one of these numbers as git, du or df gives it, has more than 18 digits.
#   time-prompt-hook.sh time PLUGIN DEST RUNS OUTDIR
#     Runs PLUGIN's UserPromptSubmit hook command (it must have exactly one) RUNS times (1 to 18 digits) in DEST, as
#     Claude Code does for the prompts of one session, with no network (unshare -n -c), ENABLE_STOP_REVIEW=0, and a
#     scratch HOME, state folder and debug log in OUTDIR (which must not exist, in a folder that does; it is kept as
#     the record). Prints
#     each run's wall time (read from bash's clock, no process) and the hook's own "UPS: took" figures, then their
#     minimum, median and maximum. COULD NOT RUN, before any run, when DEST is in a git repository but not in a work
#     tree (a bare repository, or a git folder), and when it is a git work tree without an index file, where the hook
#     would take HEAD in place of the working tree and say nothing. FAIL when the hook logs that it took no
#     baseline, or HEAD in place of a snapshot of the working tree: "Failed to capture git baseline", a failed
#     "Snapshot: " step, or no copy of the index ("no index copy slot came free", "no index copy that is known to hold
#     no gitlinks").
# Nothing is written in the repositories that census and copy read. They run git commands that write nothing there
# (rev-parse, ls-files, ls-tree, config --get, diff-index, and a clone that reads them), not git diff, which rewrites
# the index when a file's time changed and its content did not, with GIT_OPTIONAL_LOCKS=0 too (measured with git
# 2.56.1). GIT_NO_LAZY_FETCH keeps git from fetching what a partial clone lacks, over the network, into the repository.
# Every git command of census and copy runs with core.fsmonitor=false: a repository's core.fsmonitor names a program
# that ls-files and diff-index would run.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

export GIT_NO_LAZY_FETCH=1

BASE_PATH="/etc/profiles/per-user/$(id -un)/bin:/run/current-system/sw/bin"

# The settings of a source's own repository (its config, config.worktree and the files they include) that change how
# git keeps the index; copy names them, as it does not carry them.
INDEX_SETTINGS=(core.fsmonitor core.untrackedCache feature.manyFiles core.splitIndex index.version index.threads
  index.skipHash core.sparseCheckout)

# git_src ARG...: git, for the repositories that census and copy read and for the copy, with core.fsmonitor=false, so
# that no program a repository's configuration names is run.
git_src() { git -c core.fsmonitor=false "$@"; }

# has_ctrl TEXT: TEXT holds a control character: an ASCII one, or a UTF-8 C1 one (c2 80 to c2 9f), which [[:cntrl:]]
# does not see in the C locale.
has_ctrl() { [[ $1 == *[[:cntrl:]]* ]] || [[ $1 == *$'\302'[$'\200'-$'\237']* ]]; }

# is_count TEXT: TEXT is a whole number of 1 to 18 digits, with no leading zero unless it is 0. bash's arithmetic takes
# a longer number modulo 2^64, past every overflow check. The digits are listed, not given as ranges: in a UTF-8 locale
# a range goes by collation and takes other digits too (the superscript two, the Arabic-Indic ones).
is_count() { [[ $1 =~ ^(0|[123456789][0123456789]{0,17})$ ]]; }

# q TEXT: TEXT, or, when it holds a control character, TEXT as bash quotes it ($'...'), so none is printed raw.
q() { if has_ctrl "$1"; then printf '%q' "$1"; else printf '%s' "$1"; fi; }

# show: the lines of stdin, indented, each control character written "?", a UTF-8 C1 control (c2 80 to c2 9f) too.
show() { LC_ALL=C sed -e 's/[[:cntrl:]]/?/g' -e 's/\xc2[\x80-\x9f]/?/g' -e 's/^/    /'; }

# tracked_bytes TOP: the size in bytes of the files at HEAD of the work tree TOP; a submodule's entry has no size
# ("-"). Fails when git fails, or gives a size that is not a number: "BAD" for a blob that a partial clone lacks.
tracked_bytes() {
  git_src -C "$1" ls-tree -r -l HEAD \
    | LC_ALL=C awk '$4 == "-" { next } $4 !~ /^[0-9]+$/ { bad = 1; exit } { s += $4 } END { if (bad) exit 1; printf "%d\n", s }'
}

# origin_of TOP: the remote "origin" of the work tree TOP as census writes it (see the head of this script), or "-".
# Fails when git cannot read it.
origin_of() {
  local url st=0
  url=$(git_src -C "$1" config --get remote.origin.url 2>/dev/null) || st=$?
  if [ "$st" -eq 1 ]; then
    echo -
    return 0
  fi
  [ "$st" -eq 0 ] || return 1
  printf '%s' "$url" | LC_ALL=C awk '
    BEGIN { RS = "\0"; for (i = 0; i < 256; i++) ord[sprintf("%c", i)] = i }
    {
      u = tolower($0)
      sub(/^[a-z+]+:\/\//, "", u)
      sub(/^[^@\/]*@/, "", u)
      sub(/:/, "/", u)
      sub(/\/+$/, "", u)
      sub(/\.git$/, "", u)
      sub(/\/+$/, "", u)
      out = ""
      for (i = 1; i <= length(u); i++) {
        c = substr(u, i, 1)
        d = ord[substr(u, i + 1, 1)]
        if (ord[c] == 194 && d >= 128 && d <= 159) { out = out sprintf("%%c2%%%02x", d); i++; continue }
        out = out ((c == "%" || ord[c] <= 32 || ord[c] == 127) ? sprintf("%%%02x", ord[c]) : c)
      }
      print (out == "" ? "-" : out)
    }
    END { if (NR == 0) print "-" }'
}

cmd_census() {
  [ $# -eq 2 ] || could_not_run "usage: time-prompt-hook.sh census ROOT OUT"
  local root=$1 out=$2 dir g top real here files bytes origin why st=0 n=0 skipped=0
  [ -d "$root" ] || could_not_run "no folder $root"
  root=$(cd -- "$root" && pwd -P) || could_not_run "cannot enter $root"
  { [ ! -e "$out" ] && [ ! -L "$out" ]; } || could_not_run "$out exists; a record is never overwritten"
  dir=$(dirname -- "$out")
  { [ -d "$dir" ] && [ -w "$dir" ]; } || could_not_run "cannot write $out: no writable folder $dir"
  make_workdir
  find "$root" -xdev \( -name node_modules -o -name target -o -name .cache -o -name .direnv -o -name .cargo \
    -o -name .rustup -o -name .local -o -name .npm -o -name .claude \) -prune \
    -o -name .git -prune -print0 >"$WORK/gits" 2>"$WORK/find.err" || st=$?
  if [ "$st" -ne 0 ]; then
    echo "note: find could not read $(wc -l <"$WORK/find.err") folder(s) under $root:"
    show <"$WORK/find.err"
  fi
  : >"$WORK/rows"
  while IFS= read -r -d '' g; do
    top=${g%/.git}
    why=""
    if has_ctrl "$top"; then
      why="its name holds a control character, which a line of the record cannot carry"
    elif ! real=$(git_src -C "$top" rev-parse --show-toplevel 2>/dev/null); then
      why="git could not list it"
    elif ! here=$(cd -- "$top" && pwd -P); then
      why="it cannot be entered"
    elif [ "$real" != "$here" ]; then
      why="not the top of a work tree: git takes it as part of $(q "$real")"
    elif ! files=$(git_src -C "$top" ls-files 2>/dev/null | wc -l); then
      why="git could not list it"
    elif ! bytes=$(tracked_bytes "$top" 2>/dev/null); then
      why="git could not size its files at HEAD"
    elif ! origin=$(origin_of "$top"); then
      why="git could not read its origin"
    fi
    if [ -n "$why" ]; then
      echo "skipped ($why): $(q "$top")"
      skipped=$((skipped + 1))
      continue
    fi
    printf '%s %s %s %s\n' "$files" "$bytes" "$origin" "$top" >>"$WORK/rows"
    n=$((n + 1))
  done <"$WORK/gits"
  [ "$n" -gt 0 ] || could_not_run "no git work tree found under $root ($skipped skipped)"
  LC_ALL=C sort -k1,1nr -k4 "$WORK/rows" >"$WORK/sorted" || could_not_run "cannot sort the rows"
  head -n 10 "$WORK/sorted"
  write_new "$WORK/sorted" "$out"
  pass "$n work tree(s) listed in $out ($skipped skipped)"
}

cmd_copy() {
  [ $# -eq 2 ] || [ $# -eq 4 ] || could_not_run "usage: time-prompt-hook.sh copy SOURCE DEST [--factor N]"
  local src=$1 dest=$2 factor=2 top here toplevel head bytes need common objdir obj total avail parent f k v st settings=""
  local n_mod=0 n_del=0 n_add alt names="" l scope lines=()
  if [ $# -eq 4 ]; then
    [ "$3" = --factor ] || could_not_run "usage: time-prompt-hook.sh copy SOURCE DEST [--factor N]"
    factor=$4
  fi
  is_count "$factor" || could_not_run \
    "--factor takes a whole number of at most 18 digits, written without a leading zero, not '$(q "$factor")'"
  top=$(git_src -C "$src" rev-parse --show-toplevel 2>/dev/null) || could_not_run "$src is not in a git work tree"
  here=$(cd -- "$src" && pwd -P) || could_not_run "cannot enter $src"
  toplevel=$(cd -- "$top" && pwd -P) || could_not_run "cannot enter $top"
  [ "$here" = "$toplevel" ] || could_not_run "$src is not the top of its work tree ($top)"
  { [ ! -e "$dest" ] && [ ! -L "$dest" ]; } || could_not_run "$dest exists"
  parent=$(dirname -- "$dest")
  [ -d "$parent" ] || could_not_run "no folder $parent"
  head=$(git_src -C "$top" rev-parse --verify HEAD) || could_not_run "$top has no HEAD"
  bytes=$(tracked_bytes "$top") \
    || could_not_run "cannot list the tracked files of $top, or git gave a size that is not a number"
  is_count "$bytes" \
    || could_not_run "the tracked size of $top is not a number of at most 18 digits: '$(q "$bytes")'"
  need=$((bytes * factor))
  if [ "$factor" -ne 0 ] && [ $((need / factor)) -ne "$bytes" ]; then
    could_not_run "--factor $factor times $bytes tracked bytes is too large a number"
  fi
  # The clone copies the whole objects folder, which for a linked work tree is its main repository's.
  common=$(git_src -C "$top" rev-parse --path-format=absolute --git-common-dir) \
    || could_not_run "git could not name the git folder of $top"
  objdir=$common/objects
  # A source that borrows objects (clone --shared or --reference) would give a copy that borrows them too, from the
  # same folders, where the hook's git would freshen their files; du would count only the source's own.
  alt=$objdir/info/alternates
  if [ -e "$alt" ] || [ -L "$alt" ]; then
    mapfile -t lines <"$alt" || could_not_run "$top borrows objects: $alt cannot be read"
    for l in "${lines[@]}"; do
      case $l in '' | '#'*) continue ;; /*) ;; *) l=$objdir/$l ;; esac
      names+="${names:+, }$(q "$l")"
    done
    [ -n "$names" ] || could_not_run \
      "$alt names no folder; $top is refused all the same, as a source that has this file is never copied"
    could_not_run "$top borrows objects: $alt names $names;" \
      "its copy would borrow them too, and the hook's git would freshen files there"
  fi
  obj=$(du -s -B1 -- "$objdir" | cut -f1) || could_not_run "du could not size $objdir"
  is_count "$obj" || could_not_run "du gave no size of $objdir in at most 18 digits: '$(q "$obj")'"
  total=$((need + obj))
  [ "$total" -ge "$need" ] \
    || could_not_run "--factor $factor times $bytes tracked bytes, plus $obj bytes of objects, is too large a number"
  need=$total
  avail=$(df -B1 --output=avail -- "$parent" | tail -n 1 | tr -d ' ') || could_not_run "df could not read $parent"
  is_count "$avail" \
    || could_not_run "df gave no number of free bytes for $parent in at most 18 digits: '$(q "$avail")'"
  echo "objects to copy: $obj bytes in $objdir"
  echo "tracked bytes: $bytes; free where the copy goes: $avail; factor $factor"
  [ "$avail" -ge "$need" ] || could_not_run "not enough free space in $parent: $avail bytes, $need needed"
  make_workdir
  git_src -C "$top" diff-index --name-only -z --no-renames --ignore-submodules=all --diff-filter=MT HEAD >"$WORK/modified" \
    || could_not_run "git diff-index could not list the modified files of $top"
  git_src -C "$top" diff-index --name-only -z --no-renames --ignore-submodules=all --diff-filter=D HEAD >"$WORK/deleted" \
    || could_not_run "git diff-index could not list the deleted files of $top"
  # With renames off, the new side of a staged rename is a staged addition.
  git_src -C "$top" diff-index --cached --name-only -z --no-renames --ignore-submodules=all --diff-filter=A HEAD \
    >"$WORK/added" || could_not_run "git diff-index could not list the staged additions of $top"
  n_add=$(tr -cd '\0' <"$WORK/added" | wc -c)
  git_src clone --quiet --no-hardlinks --no-checkout -- "$top" "$dest" || could_not_run "git clone failed"
  git_src -C "$dest" checkout --quiet --detach "$head" || could_not_run "git checkout failed in $dest"
  while IFS= read -r -d '' f; do
    # Removed first: cp onto a link would write where the link points, outside the copy.
    rm -f -- "$dest/$f" || could_not_run "cannot remove $(q "$f") from $dest before copying it in"
    cp -P -- "$top/$f" "$dest/$f" || could_not_run "cannot copy $(q "$f") from $top into $dest"
    n_mod=$((n_mod + 1))
  done <"$WORK/modified"
  while IFS= read -r -d '' f; do
    rm -f -- "$dest/$f" || could_not_run "cannot remove $(q "$f") from $dest"
    n_del=$((n_del + 1))
  done <"$WORK/deleted"
  for k in "${INDEX_SETTINGS[@]}"; do
    st=0
    # Every value git reads, with its scope: the repository's own are "local" (its config and the files it includes)
    # and "worktree" (config.worktree); "command" is git_src's own -c.
    git_src -C "$top" config --show-scope -z --get-all "$k" >"$WORK/setting" 2>/dev/null || st=$?
    if [ "$st" -eq 0 ]; then
      while IFS= read -r -d '' scope && IFS= read -r -d '' v; do
        case $scope in
          local | worktree) settings+=" $k=$(q "$v") ($scope)" ;;
        esac
      done <"$WORK/setting"
    elif [ "$st" -ne 1 ]; then
      settings+=" $k=(unreadable, git status $st)"
    fi
  done
  echo "local settings of $top that the copy does not carry:${settings:- none set}"
  pass "$dest: a clone of $top at $head, $n_mod modified file(s) copied in, $n_del deleted file(s) removed, $n_add staged addition(s) not carried"
}

cmd_time() {
  [ $# -eq 4 ] || could_not_run "usage: time-prompt-hook.sh time PLUGIN DEST RUNS OUTDIR"
  local plugin=$1 dest=$2 runs=$3 out=$4 parent inside idx n_cmd cmd i st t0 t1 wall took base odd log l w h failed=0
  local re='UPS: took ([0-9]+\.[0-9]+)s \(baseline ([0-9]+\.[0-9]+)s'
  local bad=()
  { is_count "$runs" && [ "$runs" != 0 ]; } || could_not_run \
    "RUNS must be a whole number above 0, of at most 18 digits, written without a leading zero, not '$(q "$runs")'"
  [ -d "$plugin" ] || could_not_run "no folder $plugin"
  [ -d "$dest" ] || could_not_run "no folder $dest"
  { [ ! -e "$out" ] && [ ! -L "$out" ]; } || could_not_run "$out exists; a record is never overwritten"
  parent=$(dirname -- "$out")
  [ -d "$parent" ] || could_not_run "no folder $parent"
  # Absolute, as Claude Code gives them: the hook runs in DEST, where a relative name would lead elsewhere.
  plugin=$(cd -- "$plugin" && pwd -P) || could_not_run "cannot enter $plugin"
  dest=$(cd -- "$dest" && pwd -P) || could_not_run "cannot enter $dest"
  # Outside a git repository, the hook says that it took no baseline (FAIL). A bare repository or a git folder has no
  # working tree, and in a work tree without an index file the hook takes HEAD and says nothing: both are refused.
  if inside=$(git_src -C "$dest" rev-parse --is-inside-work-tree 2>/dev/null); then
    [ "$inside" = true ] || could_not_run \
      "$dest is in a git repository but not in a work tree (a bare repository, or a git folder); no run was made"
    idx=$(git_src -C "$dest" rev-parse --path-format=absolute --git-path index) \
      || could_not_run "git could not name the index file of $dest"
    [ -f "$idx" ] \
      || could_not_run "$dest has no index file ($idx): the hook would take HEAD in place of the working tree; no run was made"
  fi
  command -v unshare >/dev/null 2>&1 || could_not_run "no unshare, so the runs cannot be kept off the network"
  need_jq
  n_cmd=$(jq '[.hooks.UserPromptSubmit[]?.hooks[]?.command] | length' "$plugin/hooks/hooks.json") \
    || could_not_run "cannot read $plugin/hooks/hooks.json"
  [ "$n_cmd" != 0 ] || could_not_run "no UserPromptSubmit hook command in $plugin/hooks/hooks.json"
  [ "$n_cmd" = 1 ] \
    || could_not_run "$plugin/hooks/hooks.json has $n_cmd UserPromptSubmit hook commands; this script times exactly one"
  cmd=$(jq -er '[.hooks.UserPromptSubmit[]?.hooks[]?.command][0] | strings' "$plugin/hooks/hooks.json") \
    || could_not_run "no UserPromptSubmit hook command in $plugin/hooks/hooks.json"
  # The runs' own tools, tried once, so that a failure of theirs is never taken for the hook's.
  make_workdir
  st=0
  (cd "$dest" && unshare -n -c env -i PATH="$BASE_PATH" bash -c 'exit 0') >"$WORK/preflight" 2>&1 || st=$?
  if [ "$st" -ne 0 ]; then
    show <"$WORK/preflight"
    could_not_run "the runs' own tools (unshare -n -c, env -i, bash on $BASE_PATH) do not start here (status $st); no run was made"
  fi
  mkdir -- "$out" || could_not_run "cannot make $out"
  out=$(cd -- "$out" && pwd -P) || could_not_run "cannot enter $out"
  mkdir -- "$out/home" "$out/state" || could_not_run "cannot make the scratch home and state folders in $out"
  echo "hook command: $cmd"
  for ((i = 1; i <= runs; i++)); do
    log=$out/log-$i.txt
    jq -n --arg cwd "$dest" --arg p "timing run $i" \
      '{hook_event_name: "UserPromptSubmit", session_id: "p2-timing", cwd: $cwd, prompt: $p}' >"$out/input-$i.json" \
      || could_not_run "cannot write $out/input-$i.json"
    st=0
    # Microseconds from bash's own clock, whose decimal sign follows the locale (a comma in French): no process is
    # started inside the timed span.
    t0=${EPOCHREALTIME/[.,]/}
    (cd "$dest" && unshare -n -c env -i PATH="$BASE_PATH" HOME="$out/home" SECURITY_WARNINGS_STATE_DIR="$out/state" \
      SECURITY_GUIDANCE_DEBUG_LOG="$log" ENABLE_STOP_REVIEW=0 SG_AGENTIC_CLI_PATH=/nonexistent/claude \
      CLAUDE_PLUGIN_ROOT="$plugin" bash -c "$cmd") <"$out/input-$i.json" >"$out/stdout-$i.txt" 2>"$out/stderr-$i.txt" || st=$?
    t1=${EPOCHREALTIME/[.,]/}
    wall=$(((t1 - t0) / 1000))
    if [ "$st" -ne 0 ]; then
      sed 's/^/stderr: /' "$out/stderr-$i.txt" | show
      could_not_run "run $i: the hook exited with status $st"
    fi
    { [ -f "$log" ] && [ -r "$log" ]; } || could_not_run "run $i: the hook wrote no log ($log)"
    st=0
    grep -F -e 'UPS: preserving prior baseline' -e 'UPS: took ' -e 'Failed to capture git baseline' -e 'Snapshot: ' \
      -e 'no index copy slot came free' -e 'no index copy that is known to hold no gitlinks' -- "$log" >"$WORK/hits" \
      || st=$?
    [ "$st" -le 1 ] || could_not_run "run $i: grep could not read the hook's log $log (status $st)"
    took="" base="" odd="" bad=()
    while IFS= read -r l; do
      case $l in
        *'UPS: preserving prior baseline'*)
          could_not_run "run $i: the hook kept an earlier baseline instead of taking one, so this run measured nothing" ;;
        *'UPS: took '*)
          if [[ $l =~ $re ]]; then took=${BASH_REMATCH[1]} base=${BASH_REMATCH[2]}; else odd=$l; fi ;;
        *) bad+=("$l") ;;
      esac
    done <"$WORK/hits"
    if [ -z "$took" ] && [ -n "$odd" ]; then
      printf '%s\n' "$odd" | show
      could_not_run "run $i: the hook's 'UPS: took' line (above) has a form this script cannot read"
    fi
    [ -n "$took" ] || could_not_run "run $i: no 'UPS: took' line in the hook's log"
    if [ "${#bad[@]}" -gt 0 ]; then
      printf '%s\n' "${bad[@]}" | show
      failed=$((failed + 1))
    fi
    echo "run $i: wall $wall ms; the hook's own figure $took s, of which the baseline $base s"
    echo "$wall" >>"$out/wall-ms.txt"
    echo "$took" >>"$out/hook-s.txt"
  done
  w=$(spread "$out/wall-ms.txt") || could_not_run "cannot summarise the wall times of $out/wall-ms.txt"
  h=$(spread "$out/hook-s.txt") || could_not_run "cannot summarise the hook's figures of $out/hook-s.txt"
  echo "wall ms: $w"
  echo "hook s: $h"
  [ "$failed" -eq 0 ] || fail "$failed of $runs run(s) could not take the baseline in $dest"
  pass "$runs run(s) of the prompt hook in $dest; the record is $out"
}

# spread FILE: "min X, median Y, max Z" of the numbers in FILE, one per line. Fails when FILE holds none.
spread() {
  LC_ALL=C sort -g -- "$1" \
    | LC_ALL=C awk 'NF { v[++n] = $1 } END { if (n == 0) exit 1; m = (n % 2) ? v[(n + 1) / 2] : (v[n / 2] + v[n / 2 + 1]) / 2; printf "min %s, median %s, max %s", v[1], m, v[n] }'
}

[ $# -ge 1 ] || could_not_run "usage: time-prompt-hook.sh census|copy|time ... (see the head of this script)"
sub=$1
shift
case $sub in
  census) cmd_census "$@" ;;
  copy) cmd_copy "$@" ;;
  time) cmd_time "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
