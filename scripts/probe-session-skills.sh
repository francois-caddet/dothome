#!/usr/bin/env bash
# Start one headless Claude Code session (one short model call, not saved to disk) and read its init message: for each
# NAME, the skills, slash commands and agents carrying the prefix "NAME:", and, when the init message lists plugins
# with their folders, the folders NAME was loaded from.
# Usage: probe-session-skills.sh [--reuse] [--require FILE] [--write] [--debug-file FILE] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE...
#   --require FILE one line per name the session must show, "KIND NAME[|ALIAS]..." (plugin-tree.sh session-names): one
#                  of the alternatives among the session's skills and slash commands for KIND skill or command, among
#                  its agents for KIND agent. The file is read whole before the session starts, and these are COULD NOT
#                  RUN with no session started: a path that is not a readable file, or a file that holds no line; a
#                  line of another form, with an empty alternative or with a control character (a CRLF line end);
#                  another KIND; a name given twice among the skill and command lines, or twice among the agent lines
#                  (the session's one entry could not tell the two apart; the message names both lines).
#   --write        the session also writes one file in its scratch folder with the Write tool (a second short model
#                  request), so that the plugins' PostToolUse hooks for Write run; the stream must show a Write to a
#                  file named probe-write.txt done without error. The paths of the Writes done are printed.
#   --debug-file FILE  the new session's debug log (claude --debug-file); never overwritten, nor written through a
#                  link; its folder must exist; not with --reuse. An absolute path, since the session runs in a
#                  scratch folder. All checked before the session starts.
#   An option with an empty argument, --require or --debug-file given twice, and an unknown option are COULD NOT RUN.
#   OUT_FILE       the session's stream-json output; never overwritten. With --reuse an earlier OUT_FILE is read
#                  instead of starting a session (for controls).
#   REF_DIR/NAME@REF_MARKETPLACE.txt  the reference inventory (plugin-details.sh capture): a NAME whose inventory
#                  lists skills must show at least one skill or command "NAME:...", one listing agents at least one
#                  agent "NAME:...".
#   EXPECTED_ROOT  every folder NAME was loaded from must be under it (checked when the init message has folders).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

reuse=no require="" write=no debug_file=""
while [ $# -gt 0 ]; do
  case $1 in
    --reuse) reuse=yes; shift ;;
    --require)
      { [ $# -ge 2 ] && [ -n "$2" ]; } || could_not_run "--require needs a file"
      [ -z "$require" ] || could_not_run "--require given twice"
      require=$2; shift 2 ;;
    --write) write=yes; shift ;;
    --debug-file)
      { [ $# -ge 2 ] && [ -n "$2" ]; } || could_not_run "--debug-file needs a file"
      [ -z "$debug_file" ] || could_not_run "--debug-file given twice"
      debug_file=$2; shift 2 ;;
    -*) could_not_run "unknown option $1" ;;
    *) break ;;
  esac
done
[ $# -ge 5 ] || could_not_run "usage: probe-session-skills.sh [--reuse] [--require FILE] [--write] [--debug-file FILE] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE..."
if [ "$reuse" = yes ] && [ -n "$debug_file" ]; then could_not_run "--debug-file is for a new session, not for --reuse"; fi
case $debug_file in '' | /*) ;; *) could_not_run "--debug-file needs an absolute path, since the session runs in a scratch folder: $debug_file" ;; esac
# The debug log is a record: nothing may be at its path, not even a link that points nowhere (written through, the log
# would land elsewhere), and its folder must exist and be writable; checked here, before any session starts.
[ -z "$debug_file" ] || need_new_output "$debug_file"
# The requirement file is read whole before the session starts, so that a file the check cannot use costs no model
# call. Each line's KIND gives the list its names are looked for in: "skill" (the skills and slash commands) or "agent".
# A name may appear once in each list: twice, the session's one entry could not tell the two requirements apart, so the
# file is refused, and the message names both lines (counted from 1, blank lines included) with their KIND.
req_kind=() req_list=() req_alts=()
declare -A req_seen=() # "LIST NAME": "LINE KIND" of the line that named it first
if [ -n "$require" ]; then
  { [ -f "$require" ] && [ -r "$require" ]; } || could_not_run "--require: cannot read $require (not a readable file)"
  lineno=0
  while IFS=' ' read -r kind alts rest || [ -n "$kind" ]; do
    lineno=$((lineno + 1))
    if [ -z "$kind" ]; then continue; fi
    # No control character: a CRLF line end would stay in the last name, which the session would then never show. The
    # message says so and shows the line's words as printf %q does ($'...\r'), since printed raw a carriage return would
    # make the line look well formed, in a terminal and through a screen reader.
    if [[ $kind$alts$rest == *[[:cntrl:]]* ]]; then
      could_not_run "$require: a line is not \"KIND NAME[|ALIAS]...\" (a control character): $(printf %q "$kind${alts:+ $alts}${rest:+ $rest}")"
    fi
    # Two words, the second made of names joined by "|", none of them empty.
    if [ -n "$rest" ] || [[ -z $alts || $alts == '|'* || $alts == *'|' || $alts == *'||'* ]]; then
      could_not_run "$require: a line is not \"KIND NAME[|ALIAS]...\": $kind $alts $rest"
    fi
    case $kind in
      skill | command) list=skill ;;
      agent) list=agent ;;
      *) could_not_run "$require: unknown kind $(printf %q "$kind")" ;; # %q as above: never a raw control character
    esac
    IFS='|' read -r -a alt <<<"$alts"
    for a in "${alt[@]}"; do
      if [ -n "${req_seen[$list $a]+set}" ]; then
        read -r first first_kind <<<"${req_seen[$list $a]}"
        if [ "$first" = "$lineno" ]; then could_not_run "$require: line $lineno ($kind) names $a twice"; fi
        could_not_run "$require: lines $first ($first_kind) and $lineno ($kind) both name $a; the session lists it once for both, so this check cannot tell whether both are loaded; ask the user how to check them"
      fi
      req_seen[$list $a]="$lineno $kind"
    done
    req_kind+=("$kind") req_list+=("$list") req_alts+=("$alts")
  done <"$require"
  [ "${#req_kind[@]}" -gt 0 ] || could_not_run "--require: no line in $require"
fi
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
  prompt='Reply with the single word OK.'
  extra=()
  if [ "$write" = yes ]; then
    prompt="Use the Write tool to create the file $WORK/cwd/probe-write.txt, with the single word OK as its content. Then reply with the single word OK."
    extra+=(--allowedTools Write)
  fi
  if [ -n "$debug_file" ]; then
    extra+=(--debug-file "$debug_file")
  fi
  # --allowedTools takes a list (<tools...> in Claude Code 2.1.337): nothing positional may follow it, so extra comes last.
  (cd "$WORK/cwd" && env "${unset_args[@]}" claude -p "$prompt" --output-format stream-json --verbose --no-session-persistence "${extra[@]}" </dev/null) \
    >"$out" 2>"$WORK/err" || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "the headless session failed"; }
fi
jq -c -n 'first(inputs | select(.type == "system" and .subtype == "init"))' "$out" >"$WORK/init" 2>"$WORK/err" \
  || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $out as stream-json"; }
[ -s "$WORK/init" ] || could_not_run "no init message in $out"
echo "init message keys: $(jq -r 'keys | join(" ")' "$WORK/init")"
has_paths=$(jq -r '(.plugins | type) == "array" and (.plugins | length) > 0 and (.plugins[0] | type) == "object" and (.plugins[0] | has("path"))' "$WORK/init")
names_of='(if type == "object" then (.name // "") else tostring end)'
# With --require: the names the session shows, "skill NAME" for its skills and slash commands, "agent NAME" for its
# agents. They are looked up in bash, so that no failing tool can read as a missing name.
declare -A shown=()
if [ -n "$require" ]; then
  jq -r "((.skills // [])[], (.slash_commands // [])[] | \"skill \" + $names_of), ((.agents // [])[] | \"agent \" + $names_of)" \
    "$WORK/init" >"$WORK/shown" || could_not_run "cannot read the skills, slash commands and agents of the init message in $out"
  while IFS= read -r l; do shown[$l]=1; done <"$WORK/shown"
fi
problems=0
for n in "${NAMES[@]}"; do
  ref="$refdir/$n@$refmarket.txt"
  [ -r "$ref" ] || could_not_run "no reference inventory at $ref"
  sed -e 's/\x1b\[[0-9;?]*[A-Za-z]//g' "$ref" >"$WORK/ref"
  # One awk counts both, "SKILLS AGENTS": the inventory's lines "  Skills (N)" and "  Agents (N)" with N above 0. An awk
  # that fails is COULD NOT RUN, never a count of 0, which would silence the WRONG lines below.
  listed=$(awk '/^  Skills \([1-9]/ { s++ } /^  Agents \([1-9]/ { a++ } END { print s + 0, a + 0 }' "$WORK/ref") \
    || could_not_run "cannot count the skills and agents listed in $ref"
  read -r want_skills want_agents <<<"$listed"
  skills=$(jq -r --arg p "$n:" "[(.skills // [])[], (.slash_commands // [])[] | $names_of | select(startswith(\$p))] | length" "$WORK/init")
  agents=$(jq -r --arg p "$n:" "[(.agents // [])[] | $names_of | select(startswith(\$p))] | length" "$WORK/init")
  line="$n: $skills skills or commands, $agents agents"
  if [ "$want_skills" -gt 0 ] && [ "$skills" -eq 0 ]; then line="$line; WRONG: the reference lists skills"; problems=$((problems + 1)); fi
  if [ "$want_agents" -gt 0 ] && [ "$agents" -eq 0 ]; then line="$line; WRONG: the reference lists agents"; problems=$((problems + 1)); fi
  if [ "$has_paths" = true ]; then
    jq -r --arg n "$n" '.plugins[] | select((.name // "") == $n or ((.name // "") | startswith($n + "@"))) | (.path // "")' "$WORK/init" >"$WORK/from"
    # The number of folders not under the root. An awk that fails is COULD NOT RUN, never "all under the root".
    outside=$(awk -v r="$root/" 'index($0, r) != 1 { k++ } END { print k + 0 }' "$WORK/from") \
      || could_not_run "cannot check the folders $n was loaded from: awk failed on $WORK/from"
    if [ ! -s "$WORK/from" ]; then
      line="$line; WRONG: not in the init message's plugin list"; problems=$((problems + 1))
    elif [ "$outside" -gt 0 ]; then
      line="$line; WRONG: loaded from $(paste -sd , "$WORK/from"), expected only under $root"; problems=$((problems + 1))
    else
      line="$line; loaded from $(paste -sd , "$WORK/from")"
    fi
  fi
  echo "$line"
done
if [ -n "$require" ]; then
  missing=0
  for i in "${!req_kind[@]}"; do
    found=no
    IFS='|' read -r -a alt <<<"${req_alts[$i]}"
    for a in "${alt[@]}"; do
      if [ -n "${shown[${req_list[$i]} $a]+set}" ]; then found=yes; break; fi
    done
    if [ "$found" = no ]; then echo "WRONG: the session shows no ${req_kind[$i]} ${req_alts[$i]}"; missing=$((missing + 1)); fi
  done
  echo "required names: ${#req_kind[@]}, shown: $((${#req_kind[@]} - missing))"
  problems=$((problems + missing))
fi
if [ "$write" = yes ]; then
  # One jq run. Its first line counts "CALLS DONE": the Write calls (tool_use blocks of the assistant messages, by id)
  # to a file named probe-write.txt, the one the prompt asks for (in the scratch folder of the session that wrote the
  # stream), and those of them a tool_result of a user message answers without is_error. Each next line is the
  # file_path of a Write call so answered, whatever its file.
  write_report=$(jq -n -r '[inputs] as $all
    | ([$all[] | select(.type == "assistant") | .message.content | if type == "array" then .[] else empty end | objects
        | select(.type == "tool_use" and .name == "Write")] | unique_by(.id)) as $writes
    | ([$all[] | select(.type == "user") | .message.content | if type == "array" then .[] else empty end | objects
        | select(.type == "tool_result" and (.is_error // false) != true) | .tool_use_id] | unique) as $done
    | [$writes[] | select(.input.file_path // "" | tostring | endswith("/probe-write.txt")) | .id] as $calls
    | "\($calls | length) \([$calls[] | select(IN($done[]))] | length)",
      ($writes[] | select(.id | IN($done[])) | .input.file_path // "" | tostring)' "$out") \
    || could_not_run "cannot read the tool calls and their results in $out"
  { read -r calls written; mapfile -t paths; } <<<"$write_report"
  echo "Write calls: $calls, done without error: $written (counting only the calls to a file named probe-write.txt)"
  for p in "${paths[@]}"; do
    echo "written with the Write tool: $p"
  done
  # The lines above may show a file written elsewhere: this one says it is probe-write.txt that was not written.
  if [ "$written" -eq 0 ]; then
    echo "WRONG: the session wrote no file with the Write tool (none named probe-write.txt)"
    problems=$((problems + 1))
  fi
fi
note=""
if [ "$has_paths" != true ]; then note=" (NOTE: the init message lists no plugin folders, so where each plugin came from was NOT checked)"; fi
if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} plugins show their skills and agents$note"; fi
fail "$problems problem(s)$note"
