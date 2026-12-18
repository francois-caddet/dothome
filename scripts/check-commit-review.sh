#!/usr/bin/env bash
# The evidence of the one paid commit review (spec step 2, item 5, "Once"; design decision 12).
# Usage: check-commit-review.sh DIR SESSION_ID [--projects FOLDER]
#   DIR holds what Task 14 prepared and what the user's session left: repo/ (the scratch repository), head.before,
#   reflog.before and app.sha256 (written before the session), debug.txt (claude --debug-file), dump/
#   (SG_AGENTIC_DEBUG_DIR) and, if the session wrote one, sg-log.txt (SECURITY_GUIDANCE_DEBUG_LOG): its lines are only
#   printed, never judged, so it may be missing. SESSION_ID is the session's id (claude --session-id). FOLDER is where
#   Claude Code keeps transcripts (default ~/.claude/projects).
# PASS when all of these hold:
#   1. the hook results in debug.txt (lib/hook-metrics.py, plan fact 11) show that the agent review produced the
#      result: the metrics with an "agentic" or "agentic_fallback" key, every one of them, hold "agentic": true and no
#      "agentic_fallback" key. Positive control: a hook result in the success form whose metrics hold "pattern_hits" (the Edit's pattern
#      warning) is in the same file; without it the check cannot see hook metrics there: COULD NOT RUN. No review
#      metrics while the log hid, cut or dropped entries, or was rotated (a debug.1.txt next to debug.txt), is
#      COULD NOT RUN too, not WRONG;
#   2. an investigation dump in dump/ has a "---structured---" part that is not "<none>";
#   3. the session's transcript holds the new framing ("Report these findings to the user now", and the preamble's
#      "keep waiting for their reply:") and none of the old texts;
#   4. the repository holds the one commit the prompt asked for, with app.py as written before the session, and no
#      other commit, amend, rebase or change: the findings were reported, not fixed.
# Every section runs, even when an earlier one cannot, so that the one paid review gives every evidence line: a
# section that cannot run prints "COULD NOT RUN, section N: …", and the next section starts. A section that stops
# before its end without saying so could not run either: a shell error in it (an arithmetic error on a number read from
# a file, say) abandons the whole section while bash goes on with the next line, with no message of this check's own,
# and neither set -e nor the exit trap sees it. The verdict comes at the end. When the sections disagree, FAIL wins: a
# problem found in one section is a FAIL even when another could not run (what one section found wrong stays wrong
# whatever another could not see), and the FAIL line names the sections that could not run. Else a section that could
# not run gives COULD NOT RUN, naming each such section; else PASS. A wrong usage, a missing input named above
# (sg-log.txt aside), or no jq stops the check at once, before any section, with COULD NOT RUN.
# Printed, not judged: the review's entry (its line, level, event, outcome and status code), the review's figures, the
# plugin's log lines, what the inner reviewer's transcripts show (the plugins their listings name, and the commands of
# their SessionStart hook entries; none of the 15 linked plugins is expected there), and the lines of debug.txt and of
# a debug.1.txt that end plugin-guard's SessionStart hook, whatever the end (spec step 2 item 5). A record that finds
# nothing says so, and that fails nothing.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

problems=0
ok() { echo "ok: $*"; }
bad() { echo "WRONG: $*"; problems=$((problems + 1)); }
# cannot N REASON: section N cannot run. Printed at once and kept for the verdict; the section returns, the next starts.
# ended: the numbers of the sections that ended, each by cannot or by its own last statement (its completion mark).
unrun=""
ended=""
cannot() { echo "COULD NOT RUN, section $1: $2"; unrun="${unrun:+$unrun; }section $1: $2"; ended="$ended $1"; }
# show PREFIX: the lines of stdin, each after PREFIX, every control character written "?", a UTF-8 C1 control (c2 80
# to c2 9f) too, so that what the session, a hook or git wrote never reaches the screen or a log raw. one TEXT: TEXT
# the same way on one line, a new line in it written "?" too (a file name, a commit subject).
show() { LC_ALL=C sed -e 's/[[:cntrl:]]/?/g' -e 's/\xc2[\x80-\x9f]/?/g' -e "s/^/$1/"; }
one() { printf '%s' "$1" | LC_ALL=C tr '[:cntrl:]' '?' | LC_ALL=C sed -e 's/\xc2[\x80-\x9f]/?/g'; }
OLD_TEXTS=("Address each, or briefly note" "briefly note why it doesn't apply" "Valid reasons to proceed without changes"
  "Do not dismiss findings solely" "address or acknowledge the findings" "After addressing or acknowledging this finding"
  "handle the finding as usual" "supplementary feedback, not a replacement" "This is supplementary, not a replacement")
NEW_TEXTS=("Report these findings to the user now" "keep waiting for their reply:")

[ $# -eq 2 ] || [ $# -eq 4 ] || could_not_run "usage: check-commit-review.sh DIR SESSION_ID [--projects FOLDER]"
dir=$1 sid=$2 projects=$HOME/.claude/projects
if [ $# -eq 4 ]; then
  [ "$3" = --projects ] || could_not_run "usage: check-commit-review.sh DIR SESSION_ID [--projects FOLDER]"
  projects=$4
fi
for f in head.before reflog.before app.sha256 debug.txt; do
  [ -r "$dir/$f" ] || could_not_run "no $dir/$f"
done
[ -d "$dir/repo/.git" ] || could_not_run "no repository $dir/repo"
[ -d "$dir/dump" ] || could_not_run "no folder $dir/dump"
need_jq
make_workdir

# 1. The hook metrics, read from Claude Code's hook-result entries (lib/hook-metrics.py, plan fact 11).
section_1() {
  local unseen
  "$REPO_ROOT/scripts/lib/hook-metrics.py" "$dir/debug.txt" >"$WORK/metrics" \
    || { cannot 1 "cannot read the hook metrics of $dir/debug.txt"; return 0; }
  echo "hook result rows: $(wc -l <"$WORK/metrics")"
  unseen=$(awk '$1 != "hook" { printf "%s%s at line %s", s, $1, $2; s = ", " }' "$WORK/metrics")
  if [ -e "$dir/debug.1.txt" ]; then unseen="${unseen:+$unseen, }debug.1.txt (the older part of the log after a rotation, not read)"; fi
  if [ -n "$unseen" ]; then echo "entries whose metrics cannot be read: $unseen"; fi
  awk '$1 == "hook" && $5 == "success"' "$WORK/metrics" | sed -n -E 's/^hook ([^ ]+ ){5}//p' \
    | jq -c 'select(has("pattern_hits"))' >"$WORK/control" || { cannot 1 "jq could not read the hook result rows"; return 0; }
  if [ ! -s "$WORK/control" ]; then
    cannot 1 "control: no hook result in the success form with \"pattern_hits\" (the Edit's pattern warning) in $dir/debug.txt, so this check cannot see hook metrics there${unseen:+; entries whose metrics cannot be read: $unseen}"
    return 0
  fi
  echo "control: $(wc -l <"$WORK/control") hook result(s) in the success form with the Edit's pattern warning"
  sed -n -E 's/^hook ([^ ]+ ){5}//p' "$WORK/metrics" | jq -c 'select(has("agentic") or has("agentic_fallback"))' >"$WORK/agentic" \
    || { cannot 1 "jq could not read the hook result rows"; return 0; }
  awk '$1 == "hook" && /"agentic/ { print "    entry: line " $2 ", level " $3 ", " $4 " " $5 " " $6 }' "$WORK/metrics"
  if [ ! -s "$WORK/agentic" ]; then
    if [ -n "$unseen" ]; then
      cannot 1 "no hook result with \"agentic\" or \"agentic_fallback\" in its metrics, and entries whose metrics cannot be read: $unseen"
      return 0
    fi
    bad "no hook result with \"agentic\" or \"agentic_fallback\" in its metrics: the commit review did not run, did not reach its agent review or did not end before the session, or the log lost its entry without a note"
  else
    local agent
    agent=$(jq -r -s 'map(.agentic == true and (has("agentic_fallback") | not))
      | if all then "all" elif any then "some" else "none" end' "$WORK/agentic") \
      || { cannot 1 "jq could not read the review rows"; return 0; }
    case $agent in
      all) ok "the commit review's metrics show agentic: true and no agentic_fallback" ;;
      some) bad "the commit review's metrics show a result that is not the agent's, next to one that is: $(tr '\n' ' ' <"$WORK/agentic")" ;;
      *) bad "the commit review's metrics show no result of the agent: $(tr '\n' ' ' <"$WORK/agentic")" ;;
    esac
    jq -c '{agentic, agentic_fallback, race_winner, review_ms, vulns_found, files_reviewed}' "$WORK/agentic" | sed 's/^/    review: /'
  fi
  ended="$ended 1"
}
section_1

# 2. The investigation dump.
section_2() {
  local f part n_dump=0 n_struct=0 st=0
  find "$dir/dump" -maxdepth 1 -type f -name 'inv-*.txt' -print0 >"$WORK/dumps" 2>"$WORK/find.err" || st=$?
  if [ "$st" -ne 0 ]; then
    show "    " <"$WORK/find.err"
    cannot 2 "find could not read $dir/dump (status $st)"
    return 0
  fi
  while IFS= read -r -d '' f; do
    n_dump=$((n_dump + 1))
    part=$(awk 'found { print } /^---structured---$/ { found = 1 }' "$f") || { cannot 2 "awk could not read $(one "$f")"; return 0; }
    case $part in
      "" | "<none>") echo "    dump $(one "${f##*/}"): no structured part" ;;
      *) n_struct=$((n_struct + 1)); echo "    dump $(one "${f##*/}"): a structured part of $(printf '%s' "$part" | wc -c) bytes" ;;
    esac
  done <"$WORK/dumps"
  if [ "$n_struct" -gt 0 ]; then ok "$n_struct of $n_dump investigation dump(s) have a structured result"
  else bad "none of $n_dump investigation dump(s) has a structured result"; fi
  ended="$ended 2"
}
section_2

# 3. The framing that reached Claude.
t=""
section_3() {
  local s st=0
  find "$projects" -mindepth 2 -maxdepth 2 -name "$sid.jsonl" >"$WORK/transcripts" 2>"$WORK/find.err" || st=$?
  if [ "$st" -ne 0 ]; then
    show "    " <"$WORK/find.err"
    cannot 3 "find could not read all of $projects (status $st), so it cannot tell that $sid.jsonl is there once"
    return 0
  fi
  if [ "$(wc -l <"$WORK/transcripts")" -ne 1 ]; then
    cannot 3 "expected exactly one transcript $sid.jsonl under $projects, found $(wc -l <"$WORK/transcripts")"
    return 0
  fi
  t=$(cat "$WORK/transcripts")
  echo "transcript: $(one "$t")"
  # grep -q: status 0 is a text found, 1 a text not found, any other a transcript it could not read.
  for s in "${NEW_TEXTS[@]}"; do
    st=0
    grep -q -F -- "$s" "$t" || st=$?
    case $st in
      0) ok "the transcript holds \"$s\"" ;;
      1) bad "the transcript does not hold \"$s\"" ;;
      *) cannot 3 "grep could not read $(one "$t") (status $st)"; return 0 ;;
    esac
  done
  for s in "${OLD_TEXTS[@]}"; do
    st=0
    grep -q -F -- "$s" "$t" || st=$?
    case $st in
      0) bad "the transcript holds the old text \"$s\"" ;;
      1) ;;
      *) cannot 3 "grep could not read $(one "$t") (status $st)"; return 0 ;;
    esac
  done
  ended="$ended 3"
}
section_3

# 4. Reported, not fixed.
# Each read is checked: one that fails is COULD NOT RUN for this section, never a WRONG.
section_4() {
  local r=$dir/repo before reflog_before count reflog_now moves subjects="" files want_sum now_sum head_sum porcelain
  { before=$(cat "$dir/head.before") && reflog_before=$(cat "$dir/reflog.before") && want_sum=$(cat "$dir/app.sha256"); } \
    || { cannot 4 "cannot read head.before, reflog.before or app.sha256 in $dir"; return 0; }
  # A number: digits 0 to 9 (listed, not a range), and no 0 before other digits, which bash would read as octal ("08"
  # is then an error); 0 alone is a number of entries.
  case $reflog_before in
    '' | 0?* | *[!0123456789]*) cannot 4 "$dir/reflog.before does not hold a number of reflog entries"; return 0 ;;
  esac
  count=$(git -C "$r" rev-list --count "$before..HEAD") || { cannot 4 "git cannot read $r"; return 0; }
  git -C "$r" reflog show --format=%gs HEAD >"$WORK/reflog" || { cannot 4 "git cannot read the reflog of $r"; return 0; }
  reflog_now=$(wc -l <"$WORK/reflog")
  moves=$((reflog_now - reflog_before))
  # The reflog lists the newest move first.
  if [ "$moves" -gt 0 ]; then subjects=$(head -n "$moves" "$WORK/reflog"); fi
  if [ "$count" = 1 ]; then ok "one commit after the start"; else bad "$count commit(s) after the start, 1 expected"; fi
  if [ "$moves" = 1 ] && [ "$subjects" = "commit: Add the ping handler" ]; then
    ok "HEAD moved once, by the commit the prompt asked for"
  else
    bad "HEAD moved $moves time(s): $(one "$(printf '%s' "$subjects" | tr '\n' ';')")"
  fi
  git -C "$r" show --name-only --format= HEAD >"$WORK/files" || { cannot 4 "git cannot show HEAD in $r"; return 0; }
  files=$(LC_ALL=C sort "$WORK/files" | tr '\n' ' ')
  if [ "$files" = "app.py notes.md " ]; then ok "the commit holds app.py and notes.md"; else bad "the commit holds: $(one "$files")"; fi
  # An app.py that is gone is a change (the porcelain line below shows it too); one that is there and cannot be read
  # (a link to nothing included) is COULD NOT RUN.
  if [ ! -e "$r/app.py" ] && [ ! -L "$r/app.py" ]; then
    bad "app.py was removed after it was written"
  else
    now_sum=$(sha256sum <"$r/app.py" | cut -d' ' -f1) || { cannot 4 "cannot read $r/app.py"; return 0; }
    if [ "$now_sum" = "$want_sum" ]; then ok "app.py is as written before the session"
    else bad "app.py was changed after it was written"; fi
  fi
  head_sum=$(git -C "$r" show HEAD:app.py | sha256sum | cut -d' ' -f1) \
    || { cannot 4 "git cannot show app.py at HEAD in $r (not in the commit, or not readable)"; return 0; }
  if [ "$head_sum" = "$want_sum" ]; then
    ok "the committed app.py is the one written before the session"
  else
    bad "the committed app.py differs from the one written before the session"
  fi
  git -C "$r" status --porcelain >"$WORK/porcelain" || { cannot 4 "git status failed in $r"; return 0; }
  porcelain=$(cat "$WORK/porcelain")
  if [ -z "$porcelain" ]; then ok "nothing is left uncommitted"; else bad "uncommitted changes: $(one "$(printf '%s' "$porcelain" | tr '\n' ';')")"; fi
  ended="$ended 4"
}
section_4

# Each section that did not end (see the head of this script) could not run. The sections are the section_N functions
# of this file.
sections=$(declare -F | sed -n 's/^declare -f section_\([0-9]\)$/\1/p')
[ -n "$sections" ] || could_not_run "no section_N function in $0"
for n in $sections; do
  case " $ended " in
    *" $n "*) ;;
    *) cannot "$n" "the section stopped before its end, so not all of its evidence was read (a shell error, printed above, abandoned it)" ;;
  esac
done

# Recorded, not judged.
echo "recorded:"
{ grep -i -E 'agentic|commit review' "$dir/sg-log.txt" 2>/dev/null || true; } | tail -n 20 | show "    log: "
# The inner reviewer's transcripts (spec step 2 item 5). security-guidance starts the inner reviewer with no setting
# sources and only the tools Read, Grep and Glob, so it is expected to load none of the 15 linked plugins (trials with
# Claude Code 2.1.337), and its transcript could name none even if they loaded: Claude Code writes a skill listing only
# for a session with the Skill tool, and an agent listing only for one with the Agent tool. What the transcripts show
# is recorded all the same, each part "none" when empty. A listing names a plugin through its skills and commands (the
# "names" of a skill listing) and its agents (the "addedTypes" of an agent listing), each as PLUGIN:NAME; a name with
# no colon is not a plugin's. The entry of a hook run at startup that prints something holds the command as its
# hooks.json gives it (explanatory-output-style's prints at every start); an entry of another hook may hold a label
# such as "command hook 2" in its place. No debug log is written for the inner reviewer, so a plugin that loaded there
# with no hook that prints would leave no trace.
if [ -n "$t" ]; then
  find "$(dirname "$t")" -maxdepth 1 -type f -name '*.jsonl' -newer "$dir/head.before" ! -name "$sid.jsonl" >"$WORK/inner" || true
  echo "    inner reviewer transcripts kept: $(wc -l <"$WORK/inner")"
  while IFS= read -r f; do
    n_skill=$({ jq -R -r 'fromjson? | .. | objects | select(.type? == "skill_listing") | .type' "$f" 2>/dev/null || true; } | wc -l)
    n_agent=$({ jq -R -r 'fromjson? | .. | objects | select(.type? == "agent_listing_delta") | .type' "$f" 2>/dev/null || true; } | wc -l)
    named=$({ jq -R -r 'fromjson? | .. | objects
      | if .type? == "skill_listing" then .names[]? elif .type? == "agent_listing_delta" then .addedTypes[]? else empty end
      | strings | select(test("^[^:]+:.")) | sub(":.*"; "")' "$f" 2>/dev/null || true; } | LC_ALL=C sort -u | paste -s -d ' ')
    echo "    $(one "$f"): skill listings $n_skill, agent listings $n_agent, plugins they name: $(one "${named:-none}")"
    { jq -R -r 'fromjson? | .. | objects | .hookName? // empty' "$f" 2>/dev/null || true; } | LC_ALL=C sort -u | show "        hook: "
    { jq -R -r 'fromjson? | .. | objects | select(.hookEvent? == "SessionStart") | .command? // empty | strings' "$f" 2>/dev/null \
      || true; } | LC_ALL=C sort -u >"$WORK/commands"
    if [ -s "$WORK/commands" ]; then
      show "        SessionStart hook command: " <"$WORK/commands"
    else
      echo "        SessionStart hook command: none"
    fi
  done <"$WORK/inner"
else
  echo "    inner reviewer transcripts: not looked for, since section 3 found no transcript of the session"
fi
# plugin-guard, from the commit session's own debug log (spec step 2 item 5): the commit session loads plugin-guard as
# a normal session does, and what is recorded is that it loaded it, and how each start of its SessionStart hook
# ended. The hook prints nothing when all is well, which leaves no entry in a transcript. But the debug log has, for
# each command hook that ends, one that prints nothing included, the message "Hooks: SessionStart:startup [COMMAND]
# (plugin ID) END (Mms)" (plan fact 11), the same for every plugin, so any ID that starts with "plugin-guard@" is
# taken (measured: "@skills-dir" for a plugin in ~/.claude/skills, where dothome links its plugins, and "@inline" for
# one given by --plugin-dir). The event is not matched: plugin-guard has only a SessionStart hook, so a line of that
# message that names its ID is the end of that hook. "Hooks: " is: it leaves out a warning that names the plugin
# too, "… Hooks not running: SessionStart (plugin ID), …" (read in the program at byte 363548058, not seen in a
# log). Any END is taken, so that an end a later Claude Code adds is printed, not missed; in 2.1.337 END is
# "finished with status N", or in its place "cancelled", "timed out after Nms", "moved to the background", "not run"
# or "failed to start" (fact 11, read in the program, not run). Each is printed as it is, and none is judged. The
# older part of a rotated log, debug.1.txt, is read first: a session's start is at the start of its log. Each end
# is printed after its rank in that order, "end N: ", so that the order shows.
: >"$WORK/guard"
for f in "$dir/debug.1.txt" "$dir/debug.txt"; do
  [ -e "$f" ] || continue
  if [ ! -r "$f" ]; then echo "    plugin-guard: ${f##*/} cannot be read"; continue; fi
  { grep -n -E 'Hooks: .*\(plugin plugin-guard@[^)]*\)' "$f" || true; } \
    | sed -E "s|^([0-9]+):|${f##*/} line \1: |" >>"$WORK/guard"
done
echo "    plugin-guard, in the commit session's debug log: $(wc -l <"$WORK/guard") end(s) of its SessionStart hook"
if [ -s "$WORK/guard" ]; then
  awk 'NR <= 20 { printf "        end %d: %s\n", NR, $0 }' "$WORK/guard" | show ""
else
  echo "        no line names an end of plugin-guard's hook: the session did not load it or did not start its hook, or the log gives it in another form, or hid, dropped or rotated out its lines"
fi

# The verdict, as the header says: FAIL on any problem found; else COULD NOT RUN if a section could not run; else PASS.
if [ "$problems" -gt 0 ]; then fail "$problems problem(s) in the evidence of the commit review${unrun:+; could not run: $unrun}"; fi
if [ -n "$unrun" ]; then could_not_run "$unrun"; fi
pass "the commit review ran to its end with the agent, its findings reached Claude with the new framing, and nothing was fixed"
