#!/usr/bin/env bash
# Checks that no repository has an entry for one of the given plugins in its own settings (spec item 7, fact 9): an
# entry NAME@claude-plugins-official, true or false, in a repository's .claude/settings.json or
# .claude/settings.local.json would take the name in that repository.
# Usage: check-repo-settings.sh --home DIR --claude-json FILE --installed FILE --depth N --control ID NAME|@FILE...
# The settings files read are the union of three sources:
#   claude.json  .claude/settings.json and .claude/settings.local.json of each project path under "projects" in the
#                --claude-json file. Nothing else is read from that file, which also holds account data.
#   records      the same two files of each projectPath of the project-scope records in --installed.
#   search       every file named settings.json or settings.local.json in a folder named .claude, found by find under
#                --home, outside its hidden top-level folders, at most --depth levels below it (find -maxdepth),
#                without following symbolic links.
# A project path (of claude.json or records) equal to --home, both resolved with realpath -m, is the home folder as a
# project: its .claude/settings.json is the user-scope settings file, which item 7 changes and check-plugin-list.sh
# checks, so it is skipped and counted once; its .claude/settings.local.json is read as every repository's.
# A listed project path that does not exist is skipped and counted, and so is a listed settings file that does not
# exist (a symbolic link counts as existing). A path is taken as not existing only when the nearest existing folder
# above it can be searched; behind a folder that cannot be searched, a settings file counts as one that cannot be read
# ("a folder on the way cannot be searched"). Each file is read for its enabledPlugins key names only; a file without
# enabledPlugins holds none. A file that cannot be read, is not one JSON object, or has an enabledPlugins that is not an
# object gives COULD NOT RUN, naming the file, never its content; so does a folder the search cannot read.
# Positive control: the project-scope records of --control in --installed, at least one; the search alone must have
# found <projectPath>/.claude/settings.json of each, holding the key --control. An entry found for the names gives FAIL
# even when a file cannot be read or the control is not seen, since it stands whatever the depth.
# It prints only key names (of the names and the control), paths and counts:
#   read: PATH (SOURCES)               each file read, SOURCES naming which of claude.json, records and search gave it
#   skipped: PATH (does not exist)     or skipped: PATH (the user-scope settings file)
#   cannot read: PATH (SOURCES): WHY
#   FOUND: PATH: ID                    each entry of the names
#   control: PATH: ID seen by the home search
# then PASS "F settings files read (A from FILE, B from the install records, C found by the search; S listed paths
# skipped); no entry for the N plugins; the control seen in K repositories", or FAIL "H entries for the N plugins in G
# settings files", or COULD NOT RUN.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

USAGE="usage: check-repo-settings.sh --home DIR --claude-json FILE --installed FILE --depth N --control ID NAME|@FILE..."
home="" cj="" inst="" depth="" ctl=""
while [ $# -gt 0 ]; do
  case $1 in
    --home | --claude-json | --installed | --depth | --control)
      [ $# -ge 2 ] || could_not_run "$USAGE ($1 needs a value)"
      case $1 in
        --home) [ -z "$home" ] || could_not_run "$USAGE (--home given twice)"; home=$2 ;;
        --claude-json) [ -z "$cj" ] || could_not_run "$USAGE (--claude-json given twice)"; cj=$2 ;;
        --installed) [ -z "$inst" ] || could_not_run "$USAGE (--installed given twice)"; inst=$2 ;;
        --depth) [ -z "$depth" ] || could_not_run "$USAGE (--depth given twice)"; depth=$2 ;;
        --control) [ -z "$ctl" ] || could_not_run "$USAGE (--control given twice)"; ctl=$2 ;;
      esac
      shift 2
      ;;
    --*) could_not_run "$USAGE (unknown option $1)" ;;
    *) break ;;
  esac
done
for v in "--home:$home" "--claude-json:$cj" "--installed:$inst" "--depth:$depth" "--control:$ctl"; do
  [ -n "${v#*:}" ] || could_not_run "$USAGE (${v%%:*} is missing)"
done
[[ $depth =~ ^[1-9][0-9]*$ ]] || could_not_run "$USAGE (--depth must be a number of levels, got '$depth')"
[[ $ctl =~ ^[A-Za-z0-9._-]+@[A-Za-z0-9._-]+$ ]] || could_not_run "$USAGE (--control must be a plugin id NAME@MARKETPLACE, got '$ctl')"
expand_names "$@"
IDS=()
declare -A IS_ID=()
for n in "${NAMES[@]}"; do
  [[ $n =~ ^[A-Za-z0-9._-]+$ ]] || could_not_run "'$n' is not a plugin name (letters, digits, '.', '_' and '-')"
  [ -z "${IS_ID[$n@claude-plugins-official]:-}" ] || could_not_run "$n is given twice"
  IS_ID[$n@claude-plugins-official]=1
  IDS+=("$n@claude-plugins-official")
done
N=${#IDS[@]}
[ -z "${IS_ID[$ctl]:-}" ] || could_not_run "the control $ctl is one of the names"
need_jq
make_workdir

[ -d "$home" ] || could_not_run "--home $home is not a folder"
HR=$(realpath -e -- "$home") || could_not_run "cannot resolve --home $home"
[ -f "$cj" ] && [ -r "$cj" ] || could_not_run "cannot read --claude-json $cj"
[ -f "$inst" ] && [ -r "$inst" ] || could_not_run "cannot read --installed $inst"

# The project paths, one per line: jq's messages are never shown (they can quote a file), and a path that holds a line
# break or a NUL makes jq fail.
NO_BREAK='if (explode | any(. == 10 or . == 0)) then error("a path holds a line break") else . end'
jq -r "if type == \"object\" and (.projects | type) == \"object\" then .projects | keys_unsorted[] | $NO_BREAK
       else error(\"no projects object\") end" <"$cj" >"$WORK/claude-json.paths" 2>/dev/null \
  || could_not_run "$cj cannot be read as JSON with a projects object of paths"
RECORDS='if type == "object" and (.plugins | type) == "object" and ([.plugins[] | type == "array"] | all)
         then .plugins | to_entries[] | select($id == "" or .key == $id) | .value[] | select(.scope == "project")
           | .projectPath | if type == "string" then . else error("a projectPath that is not a string") end
         else error("no plugins object of record arrays") end'
jq -r --arg id "" "$RECORDS | $NO_BREAK" <"$inst" >"$WORK/records.paths" 2>/dev/null \
  || could_not_run "$inst cannot be read as JSON with a plugins object of install records"
jq -r --arg id "$ctl" "$RECORDS | $NO_BREAK" <"$inst" >"$WORK/control.paths" 2>/dev/null \
  || could_not_run "$inst cannot be read as JSON with a plugins object of install records"

declare -A SRC=() SKIPPED=() SEARCHED=() CONTROL_KEY=() FOUND_IN=()
FILES=()
# FILE SOURCE: FILE is to be read, given by SOURCE (the sources come in the order claude.json, records, search).
add_src() {
  if [ -z "${SRC[$1]:-}" ]; then
    SRC[$1]=$2
    FILES+=("$1")
  else
    case ", ${SRC[$1]}, " in *", $2, "*) ;; *) SRC[$1]="${SRC[$1]}, $2" ;; esac
  fi
}
# PATH: status 0 when PATH does not exist and the nearest existing folder above it can be searched, so that its
# absence is seen; 1 when it exists (a symbolic link counts); 2 when that folder cannot be searched, so that whether
# PATH exists cannot be told. [ -e ] alone is false both in the first case and in the last one.
lookup() {
  local q=$1
  if [ -e "$q" ] || [ -L "$q" ]; then return 1; fi
  while q=$(dirname -- "$q") && [ ! -e "$q" ] && [ ! -L "$q" ]; do :; done
  if [ -d "$q" ] && [ ! -x "$q" ]; then return 2; fi
  return 0
}
# LIST SOURCE: the two settings files of each project path in LIST. A file whose existence cannot be told is read, and
# so counted as one that cannot be read.
listed() {
  local p pr fp name lst
  while IFS= read -r p; do
    pr=$(realpath -m -- "$p") || could_not_run "cannot resolve the project path $p"
    lst=0
    lookup "$pr" || lst=$?
    if [ "$lst" -eq 0 ]; then SKIPPED[$pr]="does not exist"; continue; fi
    for name in settings.json settings.local.json; do
      fp="$pr/.claude/$name"
      if [ "$pr" = "$HR" ] && [ "$name" = settings.json ]; then SKIPPED[$fp]="the user-scope settings file"; continue; fi
      lst=0
      lookup "$fp" || lst=$?
      if [ "$lst" -eq 0 ]; then SKIPPED[$fp]="does not exist"; continue; fi
      add_src "$fp" "$2"
    done
  done <"$1"
}
listed "$WORK/claude-json.paths" claude.json
listed "$WORK/records.paths" records

# The search: from the home folder, its hidden top-level folders pruned, symbolic links not followed (find's default).
st=0
(cd -- "$HR" && find . -mindepth 1 -maxdepth "$depth" -path './.*' -prune -o \( -type f -o -type l \) \
  \( -path '*/.claude/settings.json' -o -path '*/.claude/settings.local.json' \) -print0) \
  >"$WORK/found" 2>"$WORK/find.err" || st=$?
if [ "$st" -ne 0 ] || [ -s "$WORK/find.err" ]; then
  sed 's/^/    /' "$WORK/find.err"
  could_not_run "the home search could not read every folder under $HR (find status $st, $(wc -l <"$WORK/find.err") messages above)"
fi
while IFS= read -r -d '' rel; do
  fp="$HR/${rel#./}"
  SEARCHED[$fp]=1
  add_src "$fp" search
done <"$WORK/found"

# Each file, for the enabledPlugins key names among the names and the control.
KEYS='[inputs] as $v
  | if ($v | length) != 1 or ($v[0] | type) != "object" then error("not one JSON object")
    elif ($v[0] | has("enabledPlugins") | not) then empty
    elif ($v[0].enabledPlugins | type) != "object" then error("enabledPlugins is not an object")
    else $v[0].enabledPlugins | keys_unsorted[] | select(. as $k | $ARGS.positional | index([$k]))
    end'
SORTED=()
if [ "${#FILES[@]}" -gt 0 ]; then
  printf '%s\0' "${FILES[@]}" | LC_ALL=C sort -z >"$WORK/files" || could_not_run "cannot sort the list of settings files"
  mapfile -d '' -t SORTED <"$WORK/files"
fi
[ "${#SORTED[@]}" -eq "${#FILES[@]}" ] || could_not_run "cannot sort the list of settings files"
UNREAD=()
nfound=0 nread=0 na=0 nb=0 nc=0
for fp in "${SORTED[@]}"; do
  if [ ! -f "$fp" ] || [ ! -r "$fp" ]; then
    lst=0
    lookup "$fp" || lst=$?
    case $lst in
      2) why="a folder on the way cannot be searched" ;;
      0) why="it does not exist any more" ;;
      *) why="it cannot be opened for reading" ;;
    esac
    echo "cannot read: $fp (${SRC[$fp]}): $why"
    UNREAD+=("$fp")
    continue
  fi
  if ! jq -n -r "$KEYS" --args "${IDS[@]}" "$ctl" <"$fp" >"$WORK/keys" 2>/dev/null; then
    echo "cannot read: $fp (${SRC[$fp]}): not one JSON object with an enabledPlugins object"
    UNREAD+=("$fp")
    continue
  fi
  echo "read: $fp (${SRC[$fp]})"
  nread=$((nread + 1))
  case ", ${SRC[$fp]}, " in *", claude.json, "*) na=$((na + 1)) ;; esac
  case ", ${SRC[$fp]}, " in *", records, "*) nb=$((nb + 1)) ;; esac
  case ", ${SRC[$fp]}, " in *", search, "*) nc=$((nc + 1)) ;; esac
  while IFS= read -r k; do
    if [ "$k" = "$ctl" ]; then
      CONTROL_KEY[$fp]=1
    elif [ -n "${IS_ID[$k]:-}" ]; then
      FOUND_IN[$fp]=$((${FOUND_IN[$fp]:-0} + 1))
      nfound=$((nfound + 1))
      echo "FOUND: $fp: $k"
    fi
  done <"$WORK/keys"
done
nskipped=0
if [ "${#SKIPPED[@]}" -gt 0 ]; then
  printf '%s\0' "${!SKIPPED[@]}" | LC_ALL=C sort -z >"$WORK/skipped" || could_not_run "cannot sort the list of skipped paths"
  while IFS= read -r -d '' p; do
    echo "skipped: $p (${SKIPPED[$p]})"
    nskipped=$((nskipped + 1))
  done <"$WORK/skipped"
fi
[ "$nskipped" -eq "${#SKIPPED[@]}" ] || could_not_run "cannot list the skipped paths"

# The control: each project-scope record's repository, seen by the search alone with the key.
CONTROL=() MISSED=()
declare -A CSEEN=()
while IFS= read -r p; do
  cf="$(realpath -m -- "$p")/.claude/settings.json" || could_not_run "cannot resolve the project path $p"
  [ -z "${CSEEN[$cf]:-}" ] || continue
  CSEEN[$cf]=1
  if [ -n "${SEARCHED[$cf]:-}" ] && [ -n "${CONTROL_KEY[$cf]:-}" ]; then
    echo "control: $cf: $ctl seen by the home search"
    CONTROL+=("$cf")
  else
    MISSED+=("$cf")
  fi
done <"$WORK/control.paths"

if [ "$nfound" -gt 0 ]; then
  fail "$nfound entries for the $N plugins in ${#FOUND_IN[@]} settings files"
fi
if [ "${#UNREAD[@]}" -gt 0 ]; then
  could_not_run "${#UNREAD[@]} settings files cannot be read (see the cannot read lines): $(printf '%s; ' "${UNREAD[@]}" | sed 's/; $//')"
fi
[ "${#CSEEN[@]}" -gt 0 ] || could_not_run "no project-scope record of $ctl in $inst"
if [ "${#MISSED[@]}" -gt 0 ]; then
  could_not_run "the home search did not reach $(printf '%s, ' "${MISSED[@]}" | sed 's/, $//') with $ctl: the search is not deep enough"
fi
pass "$nread settings files read ($na from $cj, $nb from the install records, $nc found by the search; $nskipped listed paths skipped); no entry for the $N plugins; the control seen in ${#CONTROL[@]} repositories"
