#!/usr/bin/env bash
# Compare plugin folders file by file: content and executable bit, links followed, and Claude Code's runtime files
# (.in_use, __pycache__) ignored.
#
#   compare-plugins.sh tree LINKED REFERENCE [--patched RELPATH UPSTREAM_FILE]...
#     One plugin. A --patched file is not compared with REFERENCE's copy: line 1 of UPSTREAM_FILE must be exactly
#     "#!/bin/bash" or "#!/bin/sh" (any other line 1 is COULD NOT RUN), and line 1 of LINKED's copy exactly
#     "#!/usr/bin/env bash" or "#!/usr/bin/env sh" respectively; every later line identical, and the executable bit of
#     LINKED's copy equal to UPSTREAM_FILE's (phase 1's huggingface-skills copy patched a file that is not executable).
#
#   compare-plugins.sh linked --linked-root DIR --cache-root DIR [--exclude-cache NAME]...
#                             [--patched NAME RELPATH UPSTREAM_FILE]... NAME|@FILE...
#     Each NAME: DIR/NAME (a linked plugin) against the single version folder under the cache's NAME/. The NAMEs
#     (taken from the configuration) must be exactly the cache's plugins minus the --exclude-cache ones.
#
#   compare-plugins.sh mapped --linked-root DIR --map MAP [--patched NAME RELPATH]... NAME|@FILE...
#     Each NAME: DIR/NAME against the folder MAP gives for it (one "NAME FOLDER" line per plugin, as upstream.sh trees
#     writes it). A --patched RELPATH of NAME is compared as tree mode does, the map folder's own copy being the
#     upstream file. The NAMEs must be exactly the map's names.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

list_files() {
  find -L "$1" \( -name .in_use -o -name __pycache__ \) -prune -o -type f -printf '%P\n' | LC_ALL=C sort
}
list_broken_links() {
  find -L "$1" \( -name .in_use -o -name __pycache__ \) -prune -o -type l -printf '%P\n' | LC_ALL=C sort
}
exec_bit() { if [ -x "$1" ]; then echo yes; else echo no; fi; }
# same_bytes A B: status 0 when the two files are equal, 1 when they differ. cmp's own failure (status 2, for a file it
# cannot read) is COULD NOT RUN, never a difference.
same_bytes() {
  local s=0
  cmp -s -- "$1" "$2" || s=$?
  case $s in 0 | 1) return "$s" ;; *) could_not_run "cmp could not compare $1 with $2 (status $s)" ;; esac
}

cmd_tree() {
  [ $# -ge 2 ] || could_not_run "usage: compare-plugins.sh tree LINKED REFERENCE [--patched RELPATH UPSTREAM_FILE]..."
  local linked=$1 ref=$2
  shift 2
  [ -d "$linked" ] || could_not_run "no folder at $linked"
  [ -d "$ref" ] || could_not_run "no folder at $ref"
  local -A patched=()
  while [ $# -gt 0 ]; do
    { [ "$1" = --patched ] && [ $# -ge 3 ]; } || could_not_run "unexpected argument: $1"
    patched[$2]=$3
    shift 3
  done
  make_workdir
  list_files "$linked" >"$WORK/linked"
  list_files "$ref" >"$WORK/ref"
  [ -s "$WORK/linked" ] || could_not_run "no file under $linked"
  [ -s "$WORK/ref" ] || could_not_run "no file under $ref"
  LC_ALL=C comm -23 "$WORK/linked" "$WORK/ref" >"$WORK/only-linked"
  LC_ALL=C comm -13 "$WORK/linked" "$WORK/ref" >"$WORK/only-ref"
  LC_ALL=C comm -12 "$WORK/linked" "$WORK/ref" >"$WORK/both"
  list_broken_links "$linked" >"$WORK/broken"
  local diffs=0 compared=0 p up upfirst want first
  while IFS= read -r p; do echo "only in linked: $p"; diffs=$((diffs + 1)); done <"$WORK/only-linked"
  while IFS= read -r p; do echo "only in reference: $p"; diffs=$((diffs + 1)); done <"$WORK/only-ref"
  while IFS= read -r p; do echo "broken link in linked: $p"; diffs=$((diffs + 1)); done <"$WORK/broken"
  while IFS= read -r p; do
    if [ -n "${patched[$p]+set}" ]; then continue; fi
    compared=$((compared + 1))
    if ! same_bytes "$linked/$p" "$ref/$p"; then echo "content differs: $p"; diffs=$((diffs + 1)); fi
    if [ "$(exec_bit "$linked/$p")" != "$(exec_bit "$ref/$p")" ]; then
      echo "executable bit differs: $p (linked $(exec_bit "$linked/$p"), reference $(exec_bit "$ref/$p"))"
      diffs=$((diffs + 1))
    fi
  done <"$WORK/both"
  for p in "${!patched[@]}"; do
    up=${patched[$p]}
    [ -r "$up" ] || could_not_run "cannot read the upstream file $up"
    upfirst=$(head -n 1 "$up")
    case $upfirst in
      '#!/bin/bash') want='#!/usr/bin/env bash' ;;
      '#!/bin/sh') want='#!/usr/bin/env sh' ;;
      *) could_not_run "line 1 of the upstream file $up is neither #!/bin/bash nor #!/bin/sh (it is: $(printf '%q' "$upfirst"))" ;;
    esac
    if [ ! -f "$linked/$p" ]; then echo "patched file missing in linked: $p"; diffs=$((diffs + 1)); continue; fi
    [ -r "$linked/$p" ] || could_not_run "cannot read the linked file $linked/$p"
    compared=$((compared + 1))
    # head is assigned before its test: set -e stops the script when head fails, while inside the test a failed head
    # would give an empty line 1, read as a difference.
    first=$(head -n 1 "$linked/$p")
    if [ "$first" != "$want" ]; then
      echo "line 1 of $p is not exactly $want"
      diffs=$((diffs + 1))
    fi
    # Each tail writes to a file with its own status check, so a tail that fails is COULD NOT RUN, never "differs".
    tail -n +2 "$linked/$p" >"$WORK/tail-linked" || could_not_run "tail could not read $linked/$p"
    tail -n +2 "$up" >"$WORK/tail-up" || could_not_run "tail could not read $up"
    if ! same_bytes "$WORK/tail-linked" "$WORK/tail-up"; then
      echo "after line 1, $p differs from $up"
      diffs=$((diffs + 1))
    fi
    if [ "$(exec_bit "$linked/$p")" != "$(exec_bit "$up")" ]; then
      echo "executable bit differs: $p (linked $(exec_bit "$linked/$p"), upstream $(exec_bit "$up"))"
      diffs=$((diffs + 1))
    fi
  done
  if [ "$diffs" -eq 0 ]; then pass "$linked matches $ref ($compared files compared)"; fi
  fail "$diffs difference(s) between $linked and $ref ($compared files compared)"
}

cmd_linked() {
  local root="" cache=""
  local -a exclude=() p_name=() p_rel=() p_up=() args=()
  while [ $# -gt 0 ]; do
    case $1 in
      --linked-root) [ $# -ge 2 ] || could_not_run "--linked-root needs a folder"; root=$2; shift 2 ;;
      --cache-root) [ $# -ge 2 ] || could_not_run "--cache-root needs a folder"; cache=$2; shift 2 ;;
      --exclude-cache) [ $# -ge 2 ] || could_not_run "--exclude-cache needs a name"; exclude+=("$2"); shift 2 ;;
      --patched)
        [ $# -ge 4 ] || could_not_run "--patched needs NAME RELPATH UPSTREAM_FILE"
        p_name+=("$2"); p_rel+=("$3"); p_up+=("$4"); shift 4 ;;
      --*) could_not_run "unknown option $1" ;;
      *) args+=("$1"); shift ;;
    esac
  done
  { [ -n "$root" ] && [ -n "$cache" ]; } || could_not_run "--linked-root and --cache-root are required"
  [ -d "$root" ] || could_not_run "no folder at $root"
  [ -d "$cache" ] || could_not_run "no folder at $cache"
  expand_names "${args[@]}"
  make_workdir
  printf '%s\n' "${NAMES[@]}" | LC_ALL=C sort -u >"$WORK/declared"
  find "$cache" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort >"$WORK/cache-all"
  : >"$WORK/excluded"
  if [ "${#exclude[@]}" -gt 0 ]; then printf '%s\n' "${exclude[@]}" | LC_ALL=C sort -u >"$WORK/excluded"; fi
  LC_ALL=C comm -23 "$WORK/cache-all" "$WORK/excluded" >"$WORK/expected"
  local problems=0 unrunnable=0 n i status versions
  if ! same_bytes "$WORK/declared" "$WORK/expected"; then
    echo "the configured plugins are not the cache's plugins minus the excluded ones:"
    LC_ALL=C comm -23 "$WORK/declared" "$WORK/expected" | sed 's/^/  configured, not in the cache: /'
    LC_ALL=C comm -13 "$WORK/declared" "$WORK/expected" | sed 's/^/  in the cache, not configured: /'
    problems=$((problems + 1))
  fi
  for n in "${NAMES[@]}"; do
    local -a extra=()
    for i in "${!p_name[@]}"; do
      if [ "${p_name[$i]}" = "$n" ]; then extra+=(--patched "${p_rel[$i]}" "${p_up[$i]}"); fi
    done
    if [ ! -d "$root/$n" ]; then echo "$n: FAIL, no linked folder at $root/$n"; problems=$((problems + 1)); continue; fi
    if [ ! -d "$cache/$n" ]; then echo "$n: COULD NOT RUN, not in the cache"; unrunnable=$((unrunnable + 1)); continue; fi
    find "$cache/$n" -mindepth 1 -maxdepth 1 -type d >"$WORK/versions"
    versions=$(wc -l <"$WORK/versions")
    if [ "$versions" -ne 1 ]; then
      echo "$n: COULD NOT RUN, $versions version folders in $cache/$n"; unrunnable=$((unrunnable + 1)); continue
    fi
    status=0
    "$SCRIPT_PATH" tree "$root/$n" "$(cat "$WORK/versions")" "${extra[@]}" >"$WORK/out" 2>&1 || status=$?
    sed 's/^/    /' "$WORK/out"
    case $status in
      0) echo "$n: PASS" ;;
      1) echo "$n: FAIL"; problems=$((problems + 1)) ;;
      *) echo "$n: COULD NOT RUN"; unrunnable=$((unrunnable + 1)) ;;
    esac
  done
  if [ "$unrunnable" -gt 0 ]; then could_not_run "$unrunnable plugin(s) could not be compared ($problems other problem(s))"; fi
  if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} plugins match their cache copies"; fi
  fail "$problems problem(s) among ${#NAMES[@]} plugins"
}

cmd_mapped() {
  local root="" mapf="" n i status problems=0 unrunnable=0
  local -a p_name=() p_rel=() args=()
  local -A ref=()
  while [ $# -gt 0 ]; do
    case $1 in
      --linked-root) [ $# -ge 2 ] || could_not_run "--linked-root needs a folder"; root=$2; shift 2 ;;
      --map) [ $# -ge 2 ] || could_not_run "--map needs a file"; mapf=$2; shift 2 ;;
      --patched)
        [ $# -ge 3 ] || could_not_run "--patched needs NAME RELPATH"
        p_name+=("$2"); p_rel+=("$3"); shift 3 ;;
      --*) could_not_run "unknown option $1" ;;
      *) args+=("$1"); shift ;;
    esac
  done
  { [ -n "$root" ] && [ -n "$mapf" ]; } || could_not_run "--linked-root and --map are required"
  [ -d "$root" ] || could_not_run "no folder at $root"
  expand_names "${args[@]}"
  make_workdir
  read_map "$mapf" ref
  printf '%s\n' "${NAMES[@]}" | LC_ALL=C sort >"$WORK/given"
  LC_ALL=C uniq -d "$WORK/given" >"$WORK/given-twice"
  [ ! -s "$WORK/given-twice" ] || could_not_run "$(head -n 1 "$WORK/given-twice") is given twice"
  printf '%s\n' "${!ref[@]}" | LC_ALL=C sort >"$WORK/mapped"
  if ! same_bytes "$WORK/given" "$WORK/mapped"; then
    LC_ALL=C comm -23 "$WORK/given" "$WORK/mapped" | sed 's/^/  given, not in the map: /'
    LC_ALL=C comm -13 "$WORK/given" "$WORK/mapped" | sed 's/^/  in the map, not given: /'
    could_not_run "the names given are not the names of $mapf"
  fi
  for i in "${!p_name[@]}"; do
    [ -n "${ref[${p_name[$i]}]+set}" ] || could_not_run "--patched names ${p_name[$i]}, which is not in $mapf"
  done
  for n in "${NAMES[@]}"; do
    local -a extra=()
    for i in "${!p_name[@]}"; do
      if [ "${p_name[$i]}" = "$n" ]; then extra+=(--patched "${p_rel[$i]}" "${ref[$n]}/${p_rel[$i]}"); fi
    done
    if [ ! -d "$root/$n" ]; then echo "$n: FAIL, no linked folder at $root/$n"; problems=$((problems + 1)); continue; fi
    status=0
    "$SCRIPT_PATH" tree "$root/$n" "${ref[$n]}" "${extra[@]}" >"$WORK/out" 2>&1 || status=$?
    sed 's/^/    /' "$WORK/out"
    case $status in
      0) echo "$n: PASS" ;;
      1) echo "$n: FAIL"; problems=$((problems + 1)) ;;
      *) echo "$n: COULD NOT RUN"; unrunnable=$((unrunnable + 1)) ;;
    esac
  done
  if [ "$unrunnable" -gt 0 ]; then could_not_run "$unrunnable plugin(s) could not be compared ($problems other problem(s))"; fi
  if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} plugins match the folders of $mapf"; fi
  fail "$problems problem(s) among ${#NAMES[@]} plugins"
}

[ $# -ge 1 ] || could_not_run "usage: compare-plugins.sh tree|linked|mapped ... (see the head of this script)"
sub=$1
shift
case $sub in
  tree) cmd_tree "$@" ;;
  linked) cmd_linked "$@" ;;
  mapped) cmd_mapped "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
