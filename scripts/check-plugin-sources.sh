#!/usr/bin/env bash
# The plugin sources, read before anything is built. A MAP file has one line per plugin, "NAME FOLDER" (upstream.sh
# trees writes it).
#   check-plugin-sources.sh layout MAP
#     Each folder is self-contained and named as configured: its .claude-plugin/plugin.json names it NAME, every link
#     in it leads somewhere and resolves inside it, and none leads back to a folder that holds it, a loop of links (the
#     plugin folder itself included; a FOLDER that is itself a link is read through it), and no file in it holds
#     ${CLAUDE_PLUGIN_ROOT}/.. or $CLAUDE_PLUGIN_ROOT/.. . Only those two forms, written out, are seen: a file that
#     reaches outside another way ("$CLAUDE_PLUGIN_ROOT"/.., a path built in steps) is not, so the ok line "no
#     ${CLAUDE_PLUGIN_ROOT}/.. in its files" means none of those two forms, not that nothing reaches outside. A loop
#     through two links or more is not seen here; decision 8's check and unseen stop on it. A folder at
#     ROOT/plugins/NAME must also be listed exactly once in ROOT/.claude-plugin/marketplace.json, with source
#     "./plugins/NAME" and description keys only (name, source, description, author, homepage, category, tags,
#     keywords, version, displayName, license, repository): a key such as "strict" or "skills" would let the
#     marketplace add components the folder does not hold.
#   check-plugin-sources.sh engines MAP VERSION
#     No plugin asks for a Claude Code newer than VERSION: in .claude-plugin/plugin.json, engines["claude-code"] is
#     absent or ">=X" with X at most VERSION. Any other form, and any "engines:" line in the front matter of a skill,
#     command or agent, is COULD NOT RUN: a person reads it. "compatibility:" lines are printed for information. A
#     front matter is read as decision 8's check reads it (claude-code/check-plugin-programs.sh, rule 4): from a line 1
#     that is --- followed by spaces or tabs at most, to the next line that starts with ---, each line's final carriage
#     return dropped. A front matter it cannot read so goes to a person too: a line 1 that starts with a byte order
#     mark, a line 1 that is --- followed by more than spaces and tabs, a front matter line with a carriage return
#     inside it. It is COULD NOT RUN when that check is not the one this script was read against (CHECK_SHA256).
#   check-plugin-sources.sh first-line FILE EXPECTED
#     Line 1 of FILE is exactly EXPECTED; a trailing carriage return is a difference. A FILE it cannot read is COULD
#     NOT RUN.
#   check-plugin-sources.sh unseen OLD_MAP NEW_MAP
#     Lists, for the user to look at, what decision 8's check (claude-code/check-plugin-programs.sh) reads but cannot
#     see into: its known limits (phase 1, Task 7b; the user's decisions of 2026-12-15). In each folder of NEW_MAP, it
#     reads every command text the check reads: the "command" of each hook and MCP server in hooks/hooks.json,
#     .mcp.json, .claude-plugin/plugin.json and the files it names; in every .md under commands/ and every SKILL.md,
#     the whole text of each ```! block, from after ```! to the next ```, on the same line or later ones, and each
#     !`...`, which may span lines too, both found as the check finds them (its jq "markdown", Claude Code 2.1.337's
#     patterns). It lists a text that:
#     - holds a shell operator: &&, ||, |, ;, a lone &, a line break, $(, <(, >(, a backtick;
#     - is a ```! block of more than one non-blank line;
#     - has a word after the first (an MCP server's args included) that starts with /, quotes aside;
#     - starts with a wrapper, exactly env, /usr/bin/env, exec, nohup, xargs, timeout, nice, command, sudo, doas,
#       setsid, stdbuf and time; or with (, {, !, eval, source, ., builtin or coproc; or with a shell keyword, if,
#       while, until, case, for, select, function or [[;
#     - starts with a shell (sh, bash, dash, zsh, ksh, mksh, fish) given -c, or with python, python3, node, perl or
#       ruby given -c, -e or --eval (an option cluster such as -ne counts).
#     It also lists every #!/usr/bin/env line 1 whose program word holds a / or a $ (a variable): the first word after
#     /usr/bin/env, or the rest of a word -S..., that is not an option, an option's argument (of -u, -C, -a, --unset,
#     --chdir, --argv0 or --env0-from) or an assignment NAME=VALUE. These lists are exact: a wrapper, a shell, a
#     keyword, an interpreter or an option outside them is not listed, nor is a GNU env form it does not parse,
#     although env runs the program in each: --split-string=/bin/sh, an option cluster such as -iS/bin/sh or
#     -S -iu NAME /bin/sh, or an abbreviated long option such as --uns or --arg (phase 3 replaces this lister).
#     They come from the plan review of 2026-12-15 (the shell keywords from the spec review of phase 1's Task 7b,
#     the options, the variable and the env forms not parsed from the lead's decision, the same day), not from a
#     decision of the user. Each one is
#     marked new, or already present in OLD_MAP's folder of the same plugin (same file, same text). It fails nothing:
#     PASS, with the counts. What it cannot read is COULD NOT RUN, and so is a folder that holds no file at all, where
#     there is nothing to read, and a check that is not the one this script was read against (CHECK_SHA256).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

problems=0
ok() { echo "ok: $*"; }
bad() { echo "WRONG: $*"; problems=$((problems + 1)); }

# count FILE WHAT sets COUNT to the number of lines of FILE as awk reads them (a last line without a final newline is
# one). It is an assignment of its own, so a failed awk is COULD NOT RUN, never an empty count in a message.
count() { COUNT=$(awk 'END { print NR }' "$1") || could_not_run "cannot count $2"; }

# Decision 8's check (claude-code/check-plugin-programs.sh) at the sha256 this script was last read against. engines
# reads a front matter as the check does (cmd_engines), and unseen reads what the check reads (unseen_read): a copy of
# its markdown reading (UNSEEN_MD_JQ), and the same JSON files, markdown files and #!/usr/bin/env lines. check_unchanged
# makes both COULD NOT RUN when the check has another sha256, until those places are read again against it and the pin
# is moved. Phase 2 changed it once, at its Task 9.2 (a command hook's shell and powershell keys, and the pin of
# hooks/run-hook.cmd), which none of these places reads; phase 3 changes it.
CHECK_SHA256=4bfc63da442652cfe3b50652aaf92e170ea0c97393838833461e1dedee28b9a3
check_unchanged() {
  local file=$REPO_ROOT/claude-code/check-plugin-programs.sh got
  got=$(sha256sum -- "$file" 2>"$WORK/err") \
    || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read decision 8's check, $file"; }
  got=${got%% *}
  [ "$got" = "$CHECK_SHA256" ] || could_not_run "decision 8's check, $file, has sha256 $got, not $CHECK_SHA256, the one this script was read against. Read again against it: the copy of its markdown reading (UNSEEN_MD_JQ); in unseen_read, which JSON files, which markdown files and which #!/usr/bin/env lines are read; in cmd_engines, where a front matter starts and what it does not read. Then move CHECK_SHA256"
}

cmd_layout() {
  [ $# -eq 1 ] || could_not_run "usage: check-plugin-sources.sh layout MAP"
  need_jq
  local -A map=()
  local n d real m link f target here market entries source_value keys st read_entries=0
  make_workdir
  read_map "$1" map
  printf '%s\n' "${!map[@]}" | LC_ALL=C sort >"$WORK/names"
  while IFS= read -r n; do
    d=${map[$n]}
    real=$(readlink -f -- "$d")
    m=$(jq -r '.name // ""' "$d/.claude-plugin/plugin.json" 2>"$WORK/err") \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $d/.claude-plugin/plugin.json"; }
    if [ "$m" = "$n" ]; then ok "$n: its manifest names it $n"; else bad "$n: its manifest names it '$m'"; fi
    # -H: a map folder that is itself a link is read through it, so its links are found, and it is not one of them.
    find -H "$d" -type l >"$WORK/links"
    while IFS= read -r link; do
      # A link whose target is missing, or a loop of links, leads nowhere: that is the answer. A link that leads
      # somewhere and that readlink cannot resolve is a tool failure, so COULD NOT RUN.
      if [ ! -e "$link" ]; then
        bad "$n: the link ${link#"$d"/} leads nowhere"
        continue
      fi
      target=$(readlink -f -- "$link" 2>"$WORK/err") \
        || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot resolve the link $link"; }
      here=$(readlink -f -- "${link%/*}" 2>"$WORK/err") \
        || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot resolve the folder of the link $link"; }
      case $target in
        "$real" | "$real"/*)
          # A link to a folder that holds it, the plugin folder included, is a loop of links: decision 8's check and
          # unseen both stop on it. Its target is then the real folder of the link, or a folder above it.
          case $here/ in
            "$target"/*) bad "$n: the link ${link#"$d"/} leads back to a folder that holds it, a loop of links" ;;
            *) ok "$n: the link ${link#"$d"/} stays inside" ;;
          esac
          ;;
        *) bad "$n: the link ${link#"$d"/} resolves to $target, outside the folder" ;;
      esac
    done <"$WORK/links"
    st=0
    grep -rlE -- '\$\{?CLAUDE_PLUGIN_ROOT\}?/\.\.' "$d" >"$WORK/escapes" || st=$?
    case $st in
      0) while IFS= read -r f; do bad "$n: ${f#"$d"/} reaches outside with \${CLAUDE_PLUGIN_ROOT}/.."; done <"$WORK/escapes" ;;
      1) ok "$n: no \${CLAUDE_PLUGIN_ROOT}/.. in its files" ;;
      *) could_not_run "grep could not read all of $d (status $st)" ;;
    esac
    case $d in
      */plugins/"$n")
        # One guard for the marketplace file, missing or not JSON: jq's.
        market="${d%/plugins/"$n"}/.claude-plugin/marketplace.json"
        jq -c --arg n "$n" '[.plugins[] | select(.name == $n)]' "$market" >"$WORK/entries" 2>"$WORK/err" \
          || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $market"; }
        entries=$(jq 'length' "$WORK/entries")
        if [ "$entries" != 1 ]; then
          bad "$n: $entries entries named $n in $market"
        else
          source_value=$(jq -r '.[0].source | if type == "string" then . else tojson end' "$WORK/entries")
          if [ "$source_value" = "./plugins/$n" ]; then
            ok "$n: marketplace source $source_value"
          else
            bad "$n: marketplace source $source_value, expected ./plugins/$n"
          fi
          keys=$(jq -r '.[0] | keys - ["name", "source", "description", "author", "homepage", "category", "tags", "keywords",
                                       "version", "displayName", "license", "repository"] | join(" ")' "$WORK/entries")
          if [ -z "$keys" ]; then ok "$n: its marketplace entry has description keys only"; else bad "$n: its marketplace entry also sets: $keys"; fi
        fi
        read_entries=$((read_entries + 1))
        ;;
    esac
  done <"$WORK/names"
  if [ "$problems" -eq 0 ]; then
    pass "${#map[@]} plugin folder(s) self-contained and named as configured ($read_entries marketplace entries read)"
  fi
  fail "$problems problem(s) in the layout of ${#map[@]} plugin folder(s)"
}

cmd_engines() {
  [ $# -eq 2 ] || could_not_run "usage: check-plugin-sources.sh engines MAP VERSION"
  need_jq
  local -A map=()
  local n d e x f want=$2 newest unclear=0 unread=0
  [[ $want =~ ^[0-9]+(\.[0-9]+)*$ ]] || could_not_run "VERSION must be numbers separated by dots, not $want"
  make_workdir
  check_unchanged
  read_map "$1" map
  printf '%s\n' "${!map[@]}" | LC_ALL=C sort >"$WORK/names"
  while IFS= read -r n; do
    d=${map[$n]}
    e=$(jq -r '.engines | if . == null then "-" elif type == "object" then (.["claude-code"] // "-" | tostring) else "?" end' \
      "$d/.claude-plugin/plugin.json" 2>"$WORK/err") \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $d/.claude-plugin/plugin.json"; }
    case $e in
      -) ok "$n: asks for no Claude Code version" ;;
      ">="*)
        x=${e#>=}
        x=${x// /}
        if [[ $x =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
          newest=$(printf '%s\n%s\n' "$x" "$want" | sort -V | tail -n 1)
          if [ "$newest" = "$want" ]; then
            ok "$n: asks for Claude Code $e, which $want satisfies"
          else
            bad "$n: asks for Claude Code $e, newer than $want"
          fi
        else
          echo "UNCLEAR: $n: engines claude-code \"$e\""
          unclear=$((unclear + 1))
        fi
        ;;
      *)
        echo "UNCLEAR: $n: engines \"$e\" (only an absent value or \">=X\" is read here)"
        unclear=$((unclear + 1))
        ;;
    esac
    : >"$WORK/md"
    if [ -d "$d/skills" ]; then find -L "$d/skills" -mindepth 2 -maxdepth 2 -name SKILL.md >>"$WORK/md"; fi
    if [ -d "$d/commands" ]; then find -L "$d/commands" -type f -name '*.md' >>"$WORK/md"; fi
    if [ -d "$d/agents" ]; then find -L "$d/agents" -mindepth 1 -maxdepth 1 -type f -name '*.md' >>"$WORK/md"; fi
    : >"$WORK/front"
    # The front matter as decision 8's check reads it (see the head of this script), in bytes (LC_ALL=C). What it does
    # not read is UNCLEAR too, a front matter not read here: a line 1 that starts with a byte order mark, a line 1 that
    # is --- followed by more than spaces and tabs, and a front matter line with a carriage return inside it, which
    # Claude Code's YAML parser reads as a line break.
    while IFS= read -r f; do
      LC_ALL=C awk -v f="${f#"$d"/}" -v n="$n" '
        NR == 1 {
          if (index($0, "\357\273\277") == 1) { print "UNCLEAR: " n ": " f ": line 1 starts with a byte order mark: its front matter is not read here"; exit }
          sub(/\r$/, "")
          if ($0 ~ /^---[ \t]*$/) next
          if (substr($0, 1, 3) == "---") print "UNCLEAR: " n ": " f ": line 1 is --- followed by more than spaces and tabs: its front matter is not read here"
          exit
        }
        { sub(/\r$/, "") }
        /\r/ { print "UNCLEAR: " n ": " f ": line " NR ": a carriage return inside the line: its front matter is not read here"; exit }
        /^---/ { exit }
        /^engines:/ { print "UNCLEAR: " n ": " f ": " $0 }
        /^compatibility:/ { print "information: " n ": " f ": " $0 }' "$f" >>"$WORK/front"
    done <"$WORK/md"
    cat "$WORK/front"
    unclear=$((unclear + $(awk '/^UNCLEAR/ { c++ } END { print c + 0 }' "$WORK/front")))
    unread=$((unread + $(awk '/^UNCLEAR: .*: its front matter is not read here$/ { c++ } END { print c + 0 }' "$WORK/front")))
  done <"$WORK/names"
  if [ "$unclear" -gt 0 ]; then
    # The plan's text when every front matter was read (Task 3, step 4, Expected 4), else the front matters not read.
    if [ "$unread" -gt 0 ]; then
      could_not_run "$unclear statement(s) about the Claude Code version need a person, $unread of them front matter(s) not read here ($problems other problem(s))"
    fi
    could_not_run "$unclear statement(s) about the Claude Code version need a person ($problems other problem(s))"
  fi
  if [ "$problems" -eq 0 ]; then pass "none of the ${#map[@]} plugin(s) asks for a Claude Code newer than $want"; fi
  fail "$problems plugin(s) ask for a Claude Code newer than $want"
}

cmd_first_line() {
  [ $# -eq 2 ] || could_not_run "usage: check-plugin-sources.sh first-line FILE EXPECTED"
  local got
  make_workdir
  # One guard for a FILE that is missing, is a folder, or cannot be read: head's.
  got=$(head -n 1 -- "$1" 2>"$WORK/err") || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $1"; }
  if [ "$got" = "$2" ]; then pass "line 1 of $1 is exactly $2"; fi
  fail "line 1 of $1 is $(printf '%q' "$got"), not exactly $2"
}

# The jq program of unseen_read: which candidates are listed, and how. A candidate is {file, place, text, args, block};
# args is null for a #! line, else the list of arguments (an MCP server's args; empty for the others); block is true
# for the text of a ```! block.
read -r -d '' UNSEEN_JQ <<'JQ' || true
def words: [splits("[ \t\r\n]+")] | map(select(length > 0));
def unq: gsub("^[\"']+|[\"']+$"; "");
def envprog:
  .[14:] | words
  | reduce .[] as $x ({skip: false, prog: null};
      if .prog != null then .
      elif .skip then .skip = false
      elif ($x | IN("-u", "-C", "-a", "--unset", "--chdir", "--argv0", "--env0-from")) then .skip = true
      elif ($x | test("^-S.")) then .prog = $x[2:]
      elif ($x | startswith("-")) then .
      elif ($x | test("^[A-Za-z_][A-Za-z0-9_]*=")) then .
      else .prog = $x end)
  | .prog // "";
def kinds:
  if .args == null then
    (.text | envprog) as $p
    | (if ($p | contains("/")) then ["a #!/usr/bin/env program word with a /"]
       elif ($p | contains("$")) then ["a #!/usr/bin/env program word with a variable"] else [] end)
  else
    (.text | sub("\\s+$"; "")) as $t | (($t | words) + .args) as $w | (($w[0] // "") | unq) as $w0
    | [ (if ($t | test("&&|[|;`\n]|[$<>][(]|(^|[^<>&])&($|[^<>&])")) then "a shell operator" else empty end),
        (if .block then ($t | split("\n") | map(select(test("\\S"))) | length) as $n
           | (if $n > 1 then "a ```! block of \($n) non-blank lines" else empty end) else empty end),
        (if ($w0 | IN("env", "/usr/bin/env", "exec", "nohup", "xargs", "timeout", "nice", "command", "sudo", "doas", "setsid",
                      "stdbuf", "time", "(", "{", "!", "eval", "source", ".", "builtin", "coproc",
                      "if", "while", "until", "case", "for", "select", "function", "[[")) then "starts with " + $w0
         elif ($w0 | IN("sh", "bash", "dash", "zsh", "ksh", "mksh", "fish"))
              and any($w[1:][]; unq | test("^-[A-Za-z]*c[A-Za-z]*$")) then "a shell given -c"
         elif ($w0 | IN("python", "python3", "node", "perl", "ruby"))
              and any($w[1:][]; unq | test("^(-[A-Za-z]*[ce][A-Za-z]*|--eval)$")) then "an interpreter given inline code"
         else empty end),
        (if any($w[1:][]; unq | startswith("/")) then "a later word that starts with /" else empty end) ]
  end;
select(kinds | length > 0)
| {file, place, kinds: (kinds | join(", ")),
   shown: ((.text | tojson) + (if (.args // []) == [] then "" else " with args " + (.args | tojson) end)),
   key: ([.file, .text, .args] | tojson)}
JQ

# The jq program that reads one markdown file's commands, with $f its path in the folder: as decision 8's check reads
# them (its jq "markdown", copied, which follows Claude Code 2.1.337): each ```! block, from after ```! to the next ```,
# on the same line or later ones, whole; and each !`...`, which may span lines, in the text whose code spans (not
# preceded by ! or `) are masked. Each is trimmed, and an empty one is skipped. It is a candidate whole, at the line it
# starts on.
read -r -d '' UNSEEN_MD_JQ <<'JQ' || true
def masked:
  . as $t
  | reduce match("`[^`\\n]+`"; "g") as $m ({out: "", pos: 0};
      (if $m.offset == 0 then "" else $t[$m.offset - 1:$m.offset] end) as $before
      | if $before == "!" or $before == "`" then .
        else .out += $t[.pos:$m.offset] + "`" + (" " * ($m.length - 2)) + "`" | .pos = $m.offset + $m.length end)
  | .out + $t[.pos:];
def trimmed: gsub("\r\n"; "\n") | sub("\\A\\s+"; "") | sub("\\s+\\z"; "");
def lineof($t; $offset): $t[0:$offset] | split("\n") | length;
. as $t
| (match("```!\\s*\\n?([\\s\\S]*?)\\n?```"; "g") | .captures[0] as $c
    | ($c.string // "" | trimmed) as $cmd | select($cmd != "")
    | {file: $f, place: "line \(lineof($t; $c.offset))", text: $cmd, args: [], block: true}),
  ($t | masked | match("(?:^|(?<=[\\s\\x{FEFF}]))!`([^`]+)`"; "g") | .captures[0] as $c
    | ($c.string // "" | trimmed) as $cmd | select($cmd != "")
    | {file: $f, place: "line \(lineof($t; $c.offset))", text: $cmd, args: []})
JQ

# unseen_read NAME FOLDER OUT: what cmd_unseen lists in FOLDER, as JSON lines in OUT, and a "read:" line saying what it
# read. It reads what decision 8's check reads, following links as the check does.
unseen_read() {
  local n=$1 d=$2 out=$3 f named nj nm ne nl
  : >"$WORK/u-json"
  : >"$WORK/u-cands"
  for f in hooks/hooks.json .mcp.json .claude-plugin/plugin.json; do
    if [ -e "$d/$f" ]; then printf '%s\n' "$f" >>"$WORK/u-json"; fi
  done
  if [ -e "$d/.claude-plugin/plugin.json" ]; then
    # The files the manifest names, as the check follows them: a hooks string always; an mcpServers string unless it
    # ends in .mcpb or .dxt or starts with http:// or https://, in any case, which the check does not read.
    jq -r '(.hooks | if type == "array" then .[] else . end | strings),
      (.mcpServers | if type == "array" then .[] else . end | strings
        | select(test("\\.(mcpb|dxt)$"; "i") or test("^https?://"; "i") | not))' \
      "$d/.claude-plugin/plugin.json" >"$WORK/u-named" 2>"$WORK/err" \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $d/.claude-plugin/plugin.json"; }
    # A named file that is missing, or not JSON, stops at the one guard below, jq's.
    while IFS= read -r named; do
      printf '%s\n' "${named#./}" >>"$WORK/u-json"
    done <"$WORK/u-named"
  fi
  LC_ALL=C sort -u -o "$WORK/u-json" "$WORK/u-json"
  while IFS= read -r f; do
    jq -c --arg f "$f" 'paths(type == "object" and (.command | type) == "string") as $p | getpath($p) as $o
      | {file: $f, place: ($p | map(if type == "number" then "[\(.)]" else ".\(.)" end) | join("") | ltrimstr(".")),
         text: $o.command, args: (if ($o.args | type) == "array" then $o.args | map(tostring) else [] end)}' \
      "$d/$f" >>"$WORK/u-cands" 2>"$WORK/err" \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $d/$f"; }
  done <"$WORK/u-json"
  count "$WORK/u-cands" "the commands read in the JSON files of $d"
  nj=$COUNT
  # The walk of the folder, once: the markdown files and the #!/usr/bin/env lines are both read from it, so its one
  # handler is the guard for a folder it cannot read. A link that leads nowhere, anywhere in it, is COULD NOT RUN, as
  # in the check's walk; until here it was skipped, a hooks/hooks.json or .mcp.json included. Under find -L, -type l is
  # such a link (a loop of links is find's error).
  find -L "$d" \( -type l -fprint "$WORK/u-nowhere" \) -o \( -type f -print0 \) >"$WORK/u-files" 2>"$WORK/err" \
    || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "find could not read all of $d"; }
  if [ -s "$WORK/u-nowhere" ]; then
    IFS= read -r f <"$WORK/u-nowhere"
    could_not_run "$n: ${f#"$d"/} is a link that leads nowhere"
  fi
  [ -s "$WORK/u-files" ] || could_not_run "$n: no file in $d, so nothing to read there"
  # The markdown files the check reads commands from: every SKILL.md, and every .md under commands/.
  : >"$WORK/u-md"
  while IFS= read -r -d '' f; do
    case $f in "$d"/commands/*.md | */SKILL.md) printf '%s\0' "$f" >>"$WORK/u-md" ;; esac
  done <"$WORK/u-files"
  : >"$WORK/u-mdc"
  while IFS= read -r -d '' f; do
    jq -R -s -c --arg f "${f#"$d/"}" "$UNSEEN_MD_JQ" "$f" >>"$WORK/u-mdc" 2>"$WORK/err" \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "jq could not read $f"; }
  done <"$WORK/u-md"
  jq -s -c 'sort_by(.file, (.place | ltrimstr("line ") | tonumber))[]' "$WORK/u-mdc" >>"$WORK/u-cands"
  LC_ALL=C sort -z -o "$WORK/u-files" "$WORK/u-files"
  LC_ALL=C xargs -0 awk 'FNR == 1 { if ($0 ~ /^#!\/usr\/bin\/env[ \t]/) print FILENAME "\t" $0; nextfile }' \
    <"$WORK/u-files" >"$WORK/u-env" 2>"$WORK/err" \
    || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "awk could not read line 1 of every file of $d"; }
  jq -R -c --arg d "$d/" 'split("\t") | {file: (.[0] | ltrimstr($d)), place: "line 1", text: (.[1:] | join("\t")), args: null}' \
    "$WORK/u-env" >>"$WORK/u-cands"
  jq -c "$UNSEEN_JQ" "$WORK/u-cands" >"$out"
  # Each count in an assignment of its own (count), before the echo that shows them.
  count "$WORK/u-mdc" "the markdown commands read in $d"
  nm=$COUNT
  count "$WORK/u-env" "the #!/usr/bin/env lines read in $d"
  ne=$COUNT
  count "$out" "the texts to list in $d"
  nl=$COUNT
  echo "read: $n: $nj command(s) in JSON files, $nm in markdown, $ne #!/usr/bin/env line(s); $nl to list"
}

cmd_unseen() {
  [ $# -eq 2 ] || could_not_run "usage: check-plugin-sources.sh unseen OLD_MAP NEW_MAP"
  need_jq
  local -A old=() new=()
  local n u un listed=0 fresh=0 plugins=0
  make_workdir
  check_unchanged
  read_map "$1" old
  read_map "$2" new
  printf '%s\n' "${!new[@]}" | LC_ALL=C sort >"$WORK/names"
  while IFS= read -r n; do
    : >"$WORK/u-old"
    if [ -n "${old[$n]+set}" ]; then unseen_read "$n" "${old[$n]}" "$WORK/u-old" >/dev/null; fi
    unseen_read "$n" "${new[$n]}" "$WORK/u-new"
    jq -r --arg n "$n" --slurpfile old "$WORK/u-old" '.key as $k
      | "UNSEEN: \($n): \(.file): \(.place): \(.kinds): \(.shown) (\(if any($old[]; .key == $k) then "already present in the old map" else "new" end))"' \
      "$WORK/u-new" >"$WORK/u-lines"
    cat "$WORK/u-lines"
    count "$WORK/u-lines" "the lines listed for $n"
    u=$COUNT
    un=$(awk '/ \(new\)$/ { c++ } END { print c + 0 }' "$WORK/u-lines")
    listed=$((listed + u))
    fresh=$((fresh + un))
    if [ "$u" -gt 0 ]; then plugins=$((plugins + 1)); fi
  done <"$WORK/names"
  pass "$listed command text(s) or #! line(s) listed in $plugins of ${#new[@]} plugin folder(s), $fresh new and $((listed - fresh)) already present in the old map; decision 8's check cannot see into them (its known limits): listed for the user to look at, not failed"
}

[ $# -ge 1 ] || could_not_run "usage: check-plugin-sources.sh layout|engines|first-line|unseen ... (see the head of this script)"
sub=$1
shift
case $sub in
  layout) cmd_layout "$@" ;;
  engines) cmd_engines "$@" ;;
  first-line) cmd_first_line "$@" ;;
  unseen) cmd_unseen "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
