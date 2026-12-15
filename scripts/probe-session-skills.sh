#!/usr/bin/env bash
# Start one headless Claude Code session (one short model call, not saved to disk) and read its init message: for each
# NAME, the skills, slash commands and agents carrying the prefix "NAME:", and, when the init message lists plugins
# with their folders, the folders NAME was loaded from.
# Usage: probe-session-skills.sh [--reuse] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE...
#   OUT_FILE       the session's stream-json output; never overwritten. With --reuse an earlier OUT_FILE is read
#                  instead of starting a session (for controls).
#   REF_DIR/NAME@REF_MARKETPLACE.txt  the reference inventory (plugin-details.sh capture): a NAME whose inventory
#                  lists skills must show at least one skill or command "NAME:...", one listing agents at least one
#                  agent "NAME:...".
#   EXPECTED_ROOT  every folder NAME was loaded from must be under it (checked when the init message has folders).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

reuse=no
if [ "${1:-}" = --reuse ]; then reuse=yes; shift; fi
[ $# -ge 5 ] || could_not_run "usage: probe-session-skills.sh [--reuse] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE..."
out=$1 refdir=$2 refmarket=$3 root=$4
shift 4
expand_names "$@"
make_workdir
if [ "$reuse" = yes ]; then
  [ -s "$out" ] || could_not_run "--reuse: no output at $out"
else
  [ ! -e "$out" ] || could_not_run "$out exists already"
  command -v claude >/dev/null 2>&1 || could_not_run "claude is not on PATH"
  mkdir "$WORK/cwd"
  # A new session as one started from a terminal: without the variables that tie a process to the Claude Code session
  # running this probe (CLAUDECODE, CLAUDE_PID, CLAUDE_EFFORT, CLAUDE_CODE_*). Their names are printed, never values.
  unset_args=() left_out=()
  for v in $(compgen -e); do
    case $v in CLAUDECODE | CLAUDE_PID | CLAUDE_EFFORT | CLAUDE_CODE_*) unset_args+=(-u "$v"); left_out+=("$v") ;; esac
  done
  echo "started without: ${left_out[*]:-nothing}"
  (cd "$WORK/cwd" && env "${unset_args[@]}" claude -p 'Reply with the single word OK.' --output-format stream-json --verbose --no-session-persistence </dev/null) \
    >"$out" 2>"$WORK/err" || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "the headless session failed"; }
fi
jq -c -n 'first(inputs | select(.type == "system" and .subtype == "init"))' "$out" >"$WORK/init" 2>"$WORK/err" \
  || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $out as stream-json"; }
[ -s "$WORK/init" ] || could_not_run "no init message in $out"
echo "init message keys: $(jq -r 'keys | join(" ")' "$WORK/init")"
has_paths=$(jq -r '(.plugins | type) == "array" and (.plugins | length) > 0 and (.plugins[0] | type) == "object" and (.plugins[0] | has("path"))' "$WORK/init")
names_of='(if type == "object" then (.name // "") else tostring end)'
problems=0
for n in "${NAMES[@]}"; do
  ref="$refdir/$n@$refmarket.txt"
  [ -r "$ref" ] || could_not_run "no reference inventory at $ref"
  sed -e 's/\x1b\[[0-9;?]*[A-Za-z]//g' "$ref" >"$WORK/ref"
  want_skills=$(grep -cE '^  Skills \([1-9]' "$WORK/ref" || true)
  want_agents=$(grep -cE '^  Agents \([1-9]' "$WORK/ref" || true)
  skills=$(jq -r --arg p "$n:" "[(.skills // [])[], (.slash_commands // [])[] | $names_of | select(startswith(\$p))] | length" "$WORK/init")
  agents=$(jq -r --arg p "$n:" "[(.agents // [])[] | $names_of | select(startswith(\$p))] | length" "$WORK/init")
  line="$n: $skills skills or commands, $agents agents"
  if [ "$want_skills" -gt 0 ] && [ "$skills" -eq 0 ]; then line="$line; WRONG: the reference lists skills"; problems=$((problems + 1)); fi
  if [ "$want_agents" -gt 0 ] && [ "$agents" -eq 0 ]; then line="$line; WRONG: the reference lists agents"; problems=$((problems + 1)); fi
  if [ "$has_paths" = true ]; then
    jq -r --arg n "$n" '.plugins[] | select((.name // "") == $n or ((.name // "") | startswith($n + "@"))) | (.path // "")' "$WORK/init" >"$WORK/from"
    if [ ! -s "$WORK/from" ]; then
      line="$line; WRONG: not in the init message's plugin list"; problems=$((problems + 1))
    elif awk -v r="$root/" 'index($0, r) != 1 { bad = 1 } END { exit bad ? 0 : 1 }' "$WORK/from"; then
      line="$line; WRONG: loaded from $(paste -sd , "$WORK/from"), expected only under $root"; problems=$((problems + 1))
    else
      line="$line; loaded from $(paste -sd , "$WORK/from")"
    fi
  fi
  echo "$line"
done
note=""
if [ "$has_paths" != true ]; then note=" (NOTE: the init message lists no plugin folders, so where each plugin came from was NOT checked)"; fi
if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} plugins show their skills and agents$note"; fi
fail "$problems problem(s)$note"
