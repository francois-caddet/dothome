#!/usr/bin/env bash
# What plugin folders offer, read from their files (not from Claude Code), and what changed between two versions.
# A MAP file has one line per plugin, "NAME FOLDER", as upstream.sh trees writes it.
#   plugin-tree.sh names FOLDER
#     The plugin's components, one line each, sorted:
#       skill DIR               skills/DIR/SKILL.md
#       skill-alias DIR NAME    that SKILL.md's front matter names the skill NAME, not DIR
#       command A:B             commands/A/B.md (each subfolder adds a segment)
#       agent FILE              agents/FILE.md
#       agent-alias FILE NAME   that agent's front matter names it NAME, not FILE
#       hook EVENT COMMAND      each command in hooks/hooks.json
#       mcp SERVER              each server in .mcp.json
#     COULD NOT RUN when .claude-plugin/plugin.json is missing or declares its own component paths, which this reader
#     does not follow.
#   plugin-tree.sh changes OLD_MAP NEW_MAP
#     For each plugin (both maps must name the same ones): the "names" lines removed and added. PASS when no plugin
#     changed, FAIL when one did; the output is the report.
#   plugin-tree.sh session-names MAP OUT_FILE
#     What a session should show for the plugins of MAP, one line per skill, command and agent: "KIND PLUGIN:NAME",
#     with "|PLUGIN:ALIAS" added when the front matter names it otherwise. KIND is skill, command or agent. OUT_FILE
#     must not exist. Read by probe-session-skills.sh --require.
#   plugin-tree.sh cited MAP FILE...
#     Every "PLUGIN:NAME" written in the FILEs, for a PLUGIN of MAP, must be a skill (or its alias), a command, or an
#     agent (or its alias) of that plugin's folder. FAIL lists the others; the output counts what was checked.
#     COULD NOT RUN when the FILEs cite no PLUGIN:NAME at all: there is then nothing to check.
#   plugin-tree.sh texts [--search-docs PLUGIN]... [--whole PLUGIN RELPATH]... OLD_MAP NEW_MAP OUT_FILE
#     The texts a plugin gives Claude or its subagents that are new or changed from OLD_MAP to NEW_MAP (both maps must
#     name the same plugins): every file under skills/ (a skill's SKILL.md, its other Markdown files, its scripts and
#     data files) and every .md file under agents/ and commands/ of each NEW_MAP folder that is absent from the OLD_MAP
#     folder or differs from it. One line each, "new|changed PLUGIN RELPATH LINES HOW", by plugin, then path; LINES is
#     wc -l of the file at NEW_MAP, a count of its newlines (a last line without a final newline is not counted), HOW
#     how the contradiction report reads it, "whole" or "search" (where the word search points). Read whole: each
#     skills/DIR/SKILL.md, agent prompt and command; a skill's other .md files, except those of a --search-docs PLUGIN;
#     and each file a --whole names. Every other file under skills/ is "search". A --whole must name a listed file
#     under skills/ that is not Markdown, and a --search-docs a plugin of the maps. A removed text is not listed.
#     OUT_FILE must not exist. The list is what the contradiction report reads (Task 7).
#   plugin-tree.sh search MAP LIST...
#     The word search of the contradiction report (search_groups below) over the files the LISTs name, whose lines
#     start "KIND PLUGIN RELPATH" (as texts writes them), each file read in PLUGIN's folder of MAP: one line per line
#     found, "PLUGIN RELPATH N:TEXT", then PASS with the counts. COULD NOT RUN when a listed file is not there.
#   plugin-tree.sh read-report [--quote PLUGIN RELPATH TEXT]... MAP REPORT LIST...
#     Whether the contradiction report covers the LISTs (lines as for search: COULD NOT RUN, as there, when a listed
#     file is not in MAP, whether or not the report has a section for it). REPORT must hold exactly one heading line
#     "### PLUGIN RELPATH" for each listed file and none for another, and in each section (up to the next "### " or
#     "## " line) a line starting "Verdict: ". In a listed file's section, each line the word search finds in that
#     file (read in MAP) must be within an entry "N. Plugin text, lines A-B:" (or "line A:") or on a line
#     "Pointer lines A, B-C: REASON" (or "Pointer line A: REASON"), where each line, and each range's first and last
#     line, is a line the search finds; the line "Search: no hit." stands exactly where the search finds nothing. An
#     entry's lines must be lines of the file: A from 1, and B from A up to the file's last line.
#     Each --quote TEXT must be on an entry's "N. Plugin text, line" line in that file's section: a passage quoted
#     only on a pointer line is not found. FAIL lists each problem: TWICE, MISSING, EXTRA, NO VERDICT, QUOTE NOT
#     FOUND, BAD ENTRY RANGE, BAD POINTER LINE, BAD POINTER RANGE, NO SEARCH LINE, WRONG NO HIT, UNCOVERED.
# The OUT_FILEs are records: each is checked before the work (need_new_output) and written as the last step before
# PASS (write_new, both in lib/common.sh), never over a file and never half-written. A stop before it is written leaves
# none, so a rerun is not refused; a stop in the instant after it is written leaves the complete record and a COULD
# NOT RUN: remove the record before a rerun.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

# front_name FILE prints the "name:" value of FILE's front matter (the block between a first line "---" and the next
# "---"), or nothing. A line's final CR is dropped first, so a file written with CRLF line ends is read too.
front_name() {
  awk '{ sub(/\r$/, "") }
       NR == 1 { if ($0 != "---") exit; next }
       $0 == "---" { exit }
       /^name:/ { sub(/^name:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); gsub(/^["\047]|["\047]$/, ""); print; exit }' "$1"
}

# names_of FOLDER OUT_FILE writes the lines described for "names".
names_of() {
  local d=$1 out=$2 keys s n a f
  [ -d "$d" ] || could_not_run "no folder at $d"
  [ -r "$d/.claude-plugin/plugin.json" ] || could_not_run "no .claude-plugin/plugin.json in $d"
  keys=$(jq -r '[keys[] | select(IN("commands", "agents", "skills", "hooks", "mcpServers", "lspServers", "outputStyles"))] | join(" ")' \
    "$d/.claude-plugin/plugin.json") || could_not_run "cannot read $d/.claude-plugin/plugin.json as JSON"
  [ -z "$keys" ] || could_not_run "$d/.claude-plugin/plugin.json sets $keys, component paths this reader does not follow"
  : >"$WORK/raw"
  if [ -d "$d/skills" ]; then
    find -L "$d/skills" -mindepth 2 -maxdepth 2 -name SKILL.md -printf '%h\n' >"$WORK/found"
    while IFS= read -r s; do
      n=${s##*/}
      echo "skill $n" >>"$WORK/raw"
      a=$(front_name "$s/SKILL.md")
      if [ -n "$a" ] && [ "$a" != "$n" ]; then echo "skill-alias $n $a" >>"$WORK/raw"; fi
    done <"$WORK/found"
  fi
  if [ -d "$d/commands" ]; then
    find -L "$d/commands" -type f -name '*.md' -printf '%P\n' | sed -e 's/\.md$//' -e 's|/|:|g' -e 's/^/command /' >>"$WORK/raw"
  fi
  if [ -d "$d/agents" ]; then
    find -L "$d/agents" -mindepth 1 -maxdepth 1 -type f -name '*.md' >"$WORK/found"
    while IFS= read -r f; do
      n=${f##*/}
      n=${n%.md}
      echo "agent $n" >>"$WORK/raw"
      a=$(front_name "$f")
      if [ -n "$a" ] && [ "$a" != "$n" ]; then echo "agent-alias $n $a" >>"$WORK/raw"; fi
    done <"$WORK/found"
  fi
  if [ -f "$d/hooks/hooks.json" ]; then
    jq -r '(.hooks // {}) | to_entries[] | .key as $e | .value[] | (.hooks // [])[]
           | "hook \($e) \(.command // ("(" + (.type // "?") + ")"))"' "$d/hooks/hooks.json" >>"$WORK/raw" \
      || could_not_run "cannot read $d/hooks/hooks.json"
  fi
  if [ -f "$d/.mcp.json" ]; then
    jq -r '(.mcpServers // .) | keys[] | "mcp " + .' "$d/.mcp.json" >>"$WORK/raw" || could_not_run "cannot read $d/.mcp.json"
  fi
  LC_ALL=C sort -u "$WORK/raw" >"$out"
}

cmd_names() {
  [ $# -eq 1 ] || could_not_run "usage: plugin-tree.sh names FOLDER"
  make_workdir
  names_of "$1" "$WORK/names"
  cat "$WORK/names"
  pass "$(wc -l <"$WORK/names") component line(s) in $1"
}

cmd_changes() {
  [ $# -eq 2 ] || could_not_run "usage: plugin-tree.sh changes OLD_MAP NEW_MAP"
  local -A old_map=() new_map=()
  local n changed=0 total
  make_workdir
  read_map "$1" old_map
  read_map "$2" new_map
  printf '%s\n' "${!old_map[@]}" | LC_ALL=C sort >"$WORK/old-names"
  printf '%s\n' "${!new_map[@]}" | LC_ALL=C sort >"$WORK/new-names"
  cmp -s "$WORK/old-names" "$WORK/new-names" || could_not_run "$1 and $2 do not name the same plugins"
  total=$(wc -l <"$WORK/old-names")
  while IFS= read -r n; do
    names_of "${old_map[$n]}" "$WORK/old"
    names_of "${new_map[$n]}" "$WORK/new"
    LC_ALL=C comm -23 "$WORK/old" "$WORK/new" >"$WORK/removed"
    LC_ALL=C comm -13 "$WORK/old" "$WORK/new" >"$WORK/added"
    if [ ! -s "$WORK/removed" ] && [ ! -s "$WORK/added" ]; then
      echo "$n: unchanged ($(wc -l <"$WORK/new") lines)"
    else
      echo "$n: CHANGED ($(wc -l <"$WORK/old") lines before, $(wc -l <"$WORK/new") after)"
      sed 's/^/    removed: /' "$WORK/removed"
      sed 's/^/    added:   /' "$WORK/added"
      changed=$((changed + 1))
    fi
  done <"$WORK/old-names"
  if [ "$changed" -eq 0 ]; then pass "none of the $total plugins changed"; fi
  fail "$changed of $total plugins changed"
}

cmd_session_names() {
  [ $# -eq 2 ] || could_not_run "usage: plugin-tree.sh session-names MAP OUT_FILE"
  local -A map=()
  local n nn out=$2
  need_new_output "$out"
  make_workdir
  read_map "$1" map
  : >"$WORK/all"
  for n in "${!map[@]}"; do
    names_of "${map[$n]}" "$WORK/names"
    awk -v p="$n" '
      $1 == "skill" { s[$2] = 1 }
      $1 == "skill-alias" { sa[$2] = $3 }
      $1 == "agent" { g[$2] = 1 }
      $1 == "agent-alias" { ga[$2] = $3 }
      $1 == "command" { print "command " p ":" $2 }
      END {
        for (k in s) print "skill " p ":" k ((k in sa) ? "|" p ":" sa[k] : "")
        for (k in g) print "agent " p ":" k ((k in ga) ? "|" p ":" ga[k] : "")
      }' "$WORK/names" >>"$WORK/all"
  done
  LC_ALL=C sort -u "$WORK/all" >"$WORK/sorted"
  [ -s "$WORK/sorted" ] || could_not_run "no skill, command or agent in the plugins of $1"
  nn=$(wc -l <"$WORK/sorted")
  write_new "$WORK/sorted" "$out"
  pass "$nn names for ${#map[@]} plugins written to $out"
}

cmd_cited() {
  [ $# -ge 2 ] || could_not_run "usage: plugin-tree.sh cited MAP FILE..."
  local -A map=()
  local map_file=$1 n f c s re cites distinct missing=0
  make_workdir
  read_map "$map_file" map
  shift
  : >"$WORK/known"
  for n in "${!map[@]}"; do
    [[ $n =~ ^[A-Za-z0-9_-]+$ ]] || could_not_run "a plugin name this check cannot put in a pattern: $n"
    names_of "${map[$n]}" "$WORK/names"
    awk -v p="$n" '$1 == "skill" || $1 == "command" || $1 == "agent" { print p ":" $2 }
                   $1 == "skill-alias" || $1 == "agent-alias" { print p ":" $3 }' "$WORK/names" >>"$WORK/known"
  done
  LC_ALL=C sort -u -o "$WORK/known" "$WORK/known"
  # PLUGIN:NAME, NAME ending on a letter, digit, "_" or "-", so a sentence's final dot is not part of it.
  re="\\b($(printf '%s\n' "${!map[@]}" | LC_ALL=C sort | paste -sd '|')):[A-Za-z0-9._-]*[A-Za-z0-9_-]"
  : >"$WORK/cited"
  for f in "$@"; do
    [ -r "$f" ] || could_not_run "cannot read $f"
    s=0
    grep -o -E -- "$re" "$f" >"$WORK/one" || s=$?
    [ "$s" -le 1 ] || could_not_run "grep failed on $f (status $s)"
    awk -v f="$f" '{ print $0 "\t" f }' "$WORK/one" >>"$WORK/cited"
  done
  cites=$(wc -l <"$WORK/cited")
  [ "$cites" -gt 0 ] || could_not_run "the files cite no PLUGIN:NAME of the plugins of $map_file: there is nothing to check"
  cut -f1 "$WORK/cited" | LC_ALL=C sort -u >"$WORK/distinct"
  distinct=$(wc -l <"$WORK/distinct")
  while IFS= read -r c; do
    s=0
    grep -qxF -- "$c" "$WORK/known" || s=$?
    case $s in
      0) echo "ok: $c" ;;
      1)
        echo "NOT FOUND: $c, cited in $(awk -F '\t' -v c="$c" '$1 == c { print $2 }' "$WORK/cited" | LC_ALL=C sort -u | paste -sd ' ')"
        missing=$((missing + 1))
        ;;
      *) could_not_run "grep failed looking up $c among the plugins' names (status $s)" ;;
    esac
  done <"$WORK/distinct"
  if [ "$missing" -eq 0 ]; then pass "$cites citation(s) of $distinct name(s), all present"; fi
  fail "$missing of $distinct cited name(s) missing"
}

# texts_of FOLDER OUT_FILE writes the path, relative to FOLDER, of every file under its skills/ and of every .md file
# under its agents/ and commands/, sorted.
texts_of() {
  local d=$1 out=$2 sub
  : >"$out"
  if [ -d "$d/skills" ]; then
    find -L "$d/skills" -type f -printf 'skills/%P\n' >>"$out"
  fi
  for sub in agents commands; do
    if [ -d "$d/$sub" ]; then
      find -L "$d/$sub" -type f -name '*.md' -printf "$sub/%P\n" >>"$out"
    fi
  done
  LC_ALL=C sort -o "$out" "$out"
}

# The word search of the contradiction report (Task 7, steps 9 and 10), case ignored: the groups below, joined with
# "|". Each group points at passages that may go against the rules its comment names: sections of the user's
# CLAUDE.md, or the file named. The search only points, the reading decides. The user chose the groups on 2026-12-14:
# many sections have no group (the plan's Task 7, step 9 names them), GPU words and secret words alone were left out,
# and plot, chart and dashboard were not added to group 7. The section "NixOS and the shell" gives its rules without
# titles: the titles named after it are those of its evidence, ~/.claude/rule-evidence/nixos-and-shell.md.
search_groups=(
  # 1. the process ("The USER owns the process", "Never decide complex multi-parameter choices alone")
  'pause|check in|check-in|without (asking|stopping|waiting|confirm)|(do not|don.t|never) (stop|ask|wait|pause|check)|keep going|only these|autonomous|human partner|your partner|go-ahead|continuous|decide (it|them)|ruling|at the end|stop and ask|ask (the|your) (user|human)'
  # 2. packages, privileges and system paths (~/.claude/rules/nix-packaging.md; "NixOS and the shell": "Permissions",
  #    "Shebangs")
  '\bpip3?\b|venv|virtualenv|\bconda\b|\bapt(-get)?\b|\bbrew\b|npm (install|i)\b|\bnix-env\b|\bsudo\b|\bpkexec\b|nixos-rebuild|systemctl --user enable|/usr/bin/([^e]|e[^n]|en[^v])|/usr/(lib|include|share|local)/|#! ?/bin/'
  # 3. parallel work, heavy jobs and builds ("Parallelization", "Never run internally-parallel jobs in parallel";
  #    ~/.claude/rules/cargo-builds.md: "A cold build in a new worktree can fill the disk")
  'parallel|concurren|subagent|\bnproc\b|\bcargo (build|test|run)\b|\bcmake\b|\bmake -j|--jobs\b'
  # 4. git ("A development project lives in git from its first file", "A fix needed on two branches moves with git")
  '\bgit (commit|push|init|rebase|reset|cherry-pick|worktree)\b|--no-verify|--amend|force[- ]push|worktree'
  # 5. temporary files ("NixOS and the shell": "`nix develop` gives each shell its OWN temporary folder";
  #    "Second-instance rule")
  '/tmp/'
  # 6. a secret printed by echo, cat, print, printf, printenv, console.log and the like, or a logger call
  #    ("Never read a file that holds a secret through a line filter")
  '\b(echo|cat|printf?|printenv|console\.[a-z]+|log(ger|ging)?\.[a-z]+)\b.*(token|secret|password|api[_-]?key)'
  # 7. media, devices and what the user is shown ("NixOS and the shell": "Media playback"; "Hardware devices",
  #    "Accessibility")
  '\b(mpv|ffplay|aplay|paplay|pw-play)\b|/dev/tty|ascii|diagram|screenshot'
  # 8. package tools that are not Nix: uv, uvx, pipx, PEP 723 scripts, pacman, dnf, npx, bun, downloaded binaries
  #    (~/.claude/rules/nix-packaging.md)
  '\buvx?\b|\bpipx\b|pep[ -]?723|/// script|\b(pacman|dnf|npx|bunx?)\b|pre-?built (linux )?binar|download[a-z]* [a-z -]*binar|(curl|wget)\b[^|]*\| *(ba|z)?sh\b'
  # 9. watchers and background jobs ("NixOS and the shell": "zsh globbing", "A watcher must never test for liveness
  #    with a pattern that matches ITSELF", "Never `grep -v claude` when hunting for surviving watchers";
  #    "Background tasks")
  'watcher|\bp(grep|kill)\b|run_in_background|\b(nohup|disown|setsid)\b|background (task|job|process|agent|shell)|\b(in|into|to) the background\b|while true|\bsleep [0-9]'
  # 10. mktemp and TMPDIR ("NixOS and the shell": "`nix develop` gives each shell its OWN temporary folder")
  '\bmktemp\b|\btmpdir\b|\btempfile\b|gettempdir|mkdtemp'
  # 11. merges, branch deletion and the main branch ("The main branch is locked")
  '\bgit merge([^-a-z]|$)|\bgit (checkout|switch) `?(main|master|<base)|\bgit branch -[dD]\b|\b(main|master) branch\b|<base-branch>|\b(on|to|into|onto) `?(main|master)\b'
)
SEARCH_PATTERN=$(IFS='|'; printf '%s' "${search_groups[*]}")

# search_hits FILE OUT_FILE writes "N:TEXT" for each line of FILE that the word search finds.
search_hits() {
  local s=0
  grep -n -i -a -E -e "$SEARCH_PATTERN" -- "$1" >"$2" || s=$?
  [ "$s" -le 1 ] || could_not_run "grep failed on $1 (status $s)"
}

cmd_texts() {
  local -A old_map=() new_map=() search_docs=() whole=() used=()
  local n f s st one out total changed=0 how key lines nt nw ns
  while [ $# -gt 0 ]; do
    case $1 in
      --search-docs)
        [ $# -ge 2 ] || could_not_run "usage: --search-docs PLUGIN"
        search_docs[$2]=1
        shift 2
        ;;
      --whole)
        [ $# -ge 3 ] || could_not_run "usage: --whole PLUGIN RELPATH"
        whole["$2 $3"]=1
        shift 3
        ;;
      *) break ;;
    esac
  done
  [ $# -eq 3 ] || could_not_run "usage: plugin-tree.sh texts [--search-docs PLUGIN]... [--whole PLUGIN RELPATH]... OLD_MAP NEW_MAP OUT_FILE"
  out=$3
  need_new_output "$out"
  make_workdir
  read_map "$1" old_map
  read_map "$2" new_map
  printf '%s\n' "${!old_map[@]}" | LC_ALL=C sort >"$WORK/old-names"
  printf '%s\n' "${!new_map[@]}" | LC_ALL=C sort >"$WORK/new-names"
  cmp -s "$WORK/old-names" "$WORK/new-names" || could_not_run "$1 and $2 do not name the same plugins"
  for n in "${!search_docs[@]}"; do
    [ -n "${new_map[$n]+set}" ] || could_not_run "--search-docs names $n, a plugin the maps do not name"
  done
  total=$(wc -l <"$WORK/old-names")
  : >"$WORK/texts"
  while IFS= read -r n; do
    texts_of "${new_map[$n]}" "$WORK/new"
    one=0
    while IFS= read -r f; do
      case $f in *[[:space:]]*) could_not_run "$n: a text's path holds a space or a tab: $f" ;; esac
      if [ ! -e "${old_map[$n]}/$f" ]; then
        st=new
      else
        s=0
        cmp -s "${old_map[$n]}/$f" "${new_map[$n]}/$f" || s=$?
        case $s in
          0) continue ;;
          1) st=changed ;;
          *) could_not_run "cmp could not compare $n's $f (status $s)" ;;
        esac
      fi
      key="$n $f"
      if [[ $f != skills/* ]] || [[ $f == skills/*/SKILL.md && $f != skills/*/*/* ]]; then
        how=whole
      elif [[ $f == *.md ]]; then
        if [ -n "${search_docs[$n]+set}" ]; then how=search; else how=whole; fi
      elif [ -n "${whole[$key]+set}" ]; then
        how=whole
        used[$key]=1
      else
        how=search
      fi
      # The count in its own assignment: inside echo's arguments, a failed wc would leave the field empty.
      lines=$(wc -l <"${new_map[$n]}/$f") || could_not_run "cannot count the lines of $n's $f"
      echo "$st $n $f $lines $how" >>"$WORK/texts"
      one=1
    done <"$WORK/new"
    changed=$((changed + one))
  done <"$WORK/old-names"
  for key in "${!whole[@]}"; do
    [ -n "${used[$key]+set}" ] || could_not_run "--whole $key names no listed file under skills/ that is not Markdown"
  done
  # The counts come from the copy in $WORK, so that write_new is the last step before pass.
  nt=$(wc -l <"$WORK/texts")
  nw=$(awk '$5 == "whole" { k++ } END { print k + 0 }' "$WORK/texts")
  ns=$(awk '$5 == "search" { k++ } END { print k + 0 }' "$WORK/texts")
  # Every line ends in its HOW as the fifth field, which Task 7 reads; a line with a field missing would not.
  [ $((nw + ns)) -eq "$nt" ] || could_not_run "$nt text line(s), but $nw read whole and $ns where the search points: a line is not \"KIND PLUGIN RELPATH LINES HOW\""
  write_new "$WORK/texts" "$out"
  pass "$nt text(s) new or changed in $changed of $total plugins ($nw read whole, $ns where the search points), written to $out"
}

cmd_search() {
  [ $# -ge 2 ] || could_not_run "usage: plugin-tree.sh search MAP LIST..."
  local -A map=()
  local map_file=$1 l k pl f rest files=0 found=0 lines=0
  make_workdir
  read_map "$map_file" map
  shift
  for l in "$@"; do
    [ -r "$l" ] || could_not_run "cannot read $l"
    # A last line without a final newline is read too, as read-report reads it.
    while read -r k pl f rest || [ -n "$k" ]; do
      [ -n "$f" ] || could_not_run "$l: a line has fewer than 3 fields"
      [ -n "${map[$pl]+set}" ] || could_not_run "$l names $pl, a plugin $map_file does not name"
      [ -f "${map[$pl]}/$f" ] || could_not_run "no file $f in $pl's folder ${map[$pl]}"
      search_hits "${map[$pl]}/$f" "$WORK/hits"
      files=$((files + 1))
      if [ -s "$WORK/hits" ]; then
        found=$((found + 1))
        lines=$((lines + $(wc -l <"$WORK/hits")))
        awk -v p="$pl $f" '{ print p " " $0 }' "$WORK/hits"
      fi
    done <"$l"
  done
  pass "$lines line(s) found in $found of $files listed file(s)"
}

cmd_read_report() {
  local -a quotes=()
  local -A map=()
  local map_file rep l i total pl f s nl hl=0
  while [ $# -gt 0 ] && [ "$1" = --quote ]; do
    [ $# -ge 4 ] || could_not_run "usage: --quote PLUGIN RELPATH TEXT"
    quotes+=("$2" "$3" "$4")
    shift 4
  done
  [ $# -ge 3 ] || could_not_run "usage: plugin-tree.sh read-report [--quote PLUGIN RELPATH TEXT]... MAP REPORT LIST..."
  map_file=$1 rep=$2
  shift 2
  [ -r "$rep" ] || could_not_run "cannot read $rep"
  make_workdir
  read_map "$map_file" map
  : >"$WORK/listed"
  for l in "$@"; do
    [ -r "$l" ] || could_not_run "cannot read $l"
    awk 'NF < 3 { exit 1 } { print $2 " " $3 }' "$l" >>"$WORK/listed" || could_not_run "$l: a line has fewer than 3 fields"
  done
  sed 's/^/### /' "$WORK/listed" | LC_ALL=C sort >"$WORK/want-sorted"
  [ -s "$WORK/want-sorted" ] || could_not_run "the lists name no file"
  LC_ALL=C uniq -d "$WORK/want-sorted" >"$WORK/want-twice"
  [ ! -s "$WORK/want-twice" ] || could_not_run "the lists name a file twice: $(head -n 1 "$WORK/want-twice")"
  # Every listed file must be in MAP, as search requires, whether or not the report has a section for it: a list
  # line naming the wrong plugin or file is the list's fault, not a MISSING section.
  while read -r pl f; do
    [ -n "${map[$pl]+set}" ] || could_not_run "the lists name $pl, a plugin $map_file does not name"
    [ -f "${map[$pl]}/$f" ] || could_not_run "no file $f in $pl's folder ${map[$pl]}"
  done <"$WORK/listed"
  total=$(wc -l <"$WORK/want-sorted")
  awk '/^### /' "$rep" | LC_ALL=C sort >"$WORK/have"
  LC_ALL=C uniq -d "$WORK/have" | sed 's/^### /TWICE: /' >"$WORK/problems"
  LC_ALL=C sort -u "$WORK/have" >"$WORK/have-once"
  LC_ALL=C comm -23 "$WORK/want-sorted" "$WORK/have-once" | sed 's/^### /MISSING: /' >>"$WORK/problems"
  LC_ALL=C comm -13 "$WORK/want-sorted" "$WORK/have-once" | sed 's/^### /EXTRA: /' >>"$WORK/problems"
  awk 'function close_section() { if (cur != "" && !v) print "NO VERDICT: " substr(cur, 5) }
       /^### / { close_section(); cur = $0; v = 0; next }
       /^## / { close_section(); cur = ""; next }
       cur != "" && /^Verdict: / { v = 1 }
       END { close_section() }' "$rep" >>"$WORK/problems"
  for ((i = 0; i < ${#quotes[@]}; i += 3)); do
    H="### ${quotes[i]} ${quotes[i + 1]}" Q="${quotes[i + 2]}" awk '
      $0 == ENVIRON["H"] { s = 1; next }
      s && (/^### / || /^## /) { s = 0 }
      s && /^[0-9]+\. Plugin text, lines? / && index($0, ENVIRON["Q"]) { found = 1 }
      END { exit !found }' "$rep" \
      || echo "QUOTE NOT FOUND: ${quotes[i]} ${quotes[i + 1]}: ${quotes[i + 2]}" >>"$WORK/problems"
  done
  # The word search: in each listed file's section, every line it finds must be within an entry's lines or on a
  # "Pointer lines" line, and "Search: no hit." must stand exactly where it finds nothing. A file without a section
  # is already MISSING. An entry's lines must be lines of the file (counted as awk reads them, so a last line without
  # a final newline is one).
  while read -r pl f; do
    s=0
    grep -q -x -F -- "### $pl $f" "$WORK/have-once" || s=$?
    case $s in
      0) ;;
      1) continue ;;
      *) could_not_run "grep failed looking for the section of $pl $f (status $s)" ;;
    esac
    search_hits "${map[$pl]}/$f" "$WORK/hits"
    cut -d: -f1 "$WORK/hits" >"$WORK/hit-lines"
    hl=$((hl + $(wc -l <"$WORK/hit-lines")))
    nl=$(awk 'END { print NR }' "${map[$pl]}/$f") || could_not_run "cannot count the lines of $pl's $f"
    s=0
    H="### $pl $f" N="$pl $f" awk -v hits="$WORK/hit-lines" -v nl="$nl" '
      function cover(r,   a, b, j) {
        a = r; b = r
        if (index(r, "-")) { a = substr(r, 1, index(r, "-") - 1); b = substr(r, index(r, "-") + 1) }
        for (j = 1; j <= nw; j++) if (ord[j] + 0 >= a + 0 && ord[j] + 0 <= b + 0) got[j] = 1
      }
      # A read error of the line numbers (getline -1) must not read as a file the search finds nothing in: BEGIN stops
      # there, and END, which awk still runs after an exit, exits 2 before it prints any problem.
      BEGIN {
        while ((rc = (getline n < hits)) > 0) { ord[++nw] = n; ishit[n + 0] = 1 }
        if (rc < 0) { print "cannot read " hits > "/dev/stderr"; bad = 1; exit }
      }
      $0 == ENVIRON["H"] { s = 1; next }
      s && (/^### / || /^## /) { s = 0 }
      !s { next }
      /^Search: no hit\.$/ { nohit = 1; next }
      /^[0-9]+\. Plugin text, lines? [0-9]+(-[0-9]+)?:/ {
        r = $0; sub(/^[0-9]+\. Plugin text, lines? /, "", r); sub(/:.*$/, "", r)
        a = r; b = r
        if (index(r, "-")) { a = substr(r, 1, index(r, "-") - 1); b = substr(r, index(r, "-") + 1) }
        if (a + 0 < 1 || b + 0 < a + 0 || b + 0 > nl + 0) {
          print "BAD ENTRY RANGE: " ENVIRON["N"] ": " r " is not a range of the file'\''s " nl " line(s)"
          next
        }
        cover(r); next
      }
      /^Pointer lines? / {
        r = $0; sub(/^Pointer lines? /, "", r)
        if (index(r, ":") == 0) { print "BAD POINTER LINE: " ENVIRON["N"] ": " $0; next }
        sub(/:.*$/, "", r)
        m = split(r, part, ",")
        for (i = 1; i <= m; i++) {
          gsub(/^ +| +$/, "", part[i])
          if (part[i] !~ /^[0-9]+(-[0-9]+)?$/) { print "BAD POINTER LINE: " ENVIRON["N"] ": " $0; next }
        }
        for (i = 1; i <= m; i++) {
          a = part[i]; b = part[i]
          if (index(a, "-")) { b = substr(a, index(a, "-") + 1); a = substr(a, 1, index(a, "-") - 1) }
          if (!((a + 0) in ishit) || !((b + 0) in ishit)) {
            print "BAD POINTER RANGE: " ENVIRON["N"] ": " part[i] " does not start and end on lines the search finds"
            continue
          }
          cover(part[i])
        }
      }
      END {
        if (bad) exit 2
        if (nw == 0 && !nohit) print "NO SEARCH LINE: " ENVIRON["N"] ": the search finds no line, and the section does not say \"Search: no hit.\""
        if (nw > 0 && nohit) print "WRONG NO HIT: " ENVIRON["N"] ": \"Search: no hit.\", but the search finds " nw " line(s)"
        u = ""
        for (j = 1; j <= nw; j++) if (!got[j]) u = u (u == "" ? "" : ", ") ord[j]
        if (u != "") print "UNCOVERED: " ENVIRON["N"] ": line(s) " u " of the search are in no entry and on no pointer line"
      }' "$rep" >>"$WORK/problems" || s=$?
    [ "$s" -eq 0 ] || could_not_run "cannot read the lines the search finds in $pl's $f, or the report $rep (awk status $s)"
  done <"$WORK/listed"
  if [ ! -s "$WORK/problems" ]; then
    pass "$total listed file(s), each with one section and a verdict in $rep; $hl line(s) of the word search accounted for; $((${#quotes[@]} / 3)) quote(s) found"
  fi
  cat "$WORK/problems"
  fail "$(wc -l <"$WORK/problems") problem(s) in $rep"
}

[ $# -ge 1 ] || could_not_run "usage: plugin-tree.sh names|changes|session-names|cited|texts|search|read-report ... (see the head of this script)"
sub=$1
shift
case $sub in
  names) cmd_names "$@" ;;
  changes) cmd_changes "$@" ;;
  session-names) cmd_session_names "$@" ;;
  cited) cmd_cited "$@" ;;
  texts) cmd_texts "$@" ;;
  search) cmd_search "$@" ;;
  read-report) cmd_read_report "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
