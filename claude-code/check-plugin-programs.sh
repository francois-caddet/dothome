#!/usr/bin/env bash
# Decision 8's check (design docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md, decision 8; step 1,
# item 2): no file or command of a plugin starts a program by its absolute path, except through /usr/bin/env.
# Usage: check-plugin-programs.sh NAME DIR
#   NAME  the plugin's name, which starts each finding line
#   DIR   the plugin's folder, read following symbolic links, as Claude Code reads it
# It needs only bash, coreutils, sed, awk and jq on PATH, and reads nothing under scripts/. Each plugin's
# derivation runs it on the tree it outputs (check-plugin-programs.nix); it also runs alone:
#   nix shell --inputs-from /home/francois/Devel/nix/dothome nixpkgs#jq --command claude-code/check-plugin-programs.sh NAME DIR
# Outcomes, the last line starting with PASS:, FAIL: or COULD NOT RUN:
#   exit 0  PASS, with what it read, counted.
#   exit 1  one line per finding, every finding, of two kinds that never mix, then
#           FAIL: B break(s) of decision 8, N case(s) not handled by this check yet
#           - a break of decision 8 (rules 1 to 3): NAME: WHERE: WHAT
#           - a case it does not read or cannot judge: NAME: WHERE: not handled by this check yet (WHY); not a defect of
#             the plugin; claude-code/check-plugin-programs.sh must be extended to read it
#           WHERE is the file, then the manifest key, event, server or line when there is one.
#   exit 2  it cannot read DIR or a file it must read (a JSON file that is not exactly one JSON value included), or it
#           stopped before a verdict.
#
# The rules (decision 8):
# 1. Every file, at any depth, executable or not, whose line 1 starts with #! has #!/usr/bin/env, a blank, then a
#    program word (words starting with -, such as -S, are skipped).
# 2. Every command that the plugin has Claude Code run starts with a program name, /usr/bin/env or
#    ${CLAUDE_PLUGIN_ROOT}/..., quotes aside. Its first word (up to the first blank outside quotes, quotes removed) is
#    read in this order, an unjudged character being a $, a =, a < or a > (a variable, an assignment or a redirection
#    before the program, such as FOO=1 x or 2>&1 /bin/sh): /usr/bin/env passes; a word that starts with
#    ${CLAUDE_PLUGIN_ROOT}/ and whose rest holds no unjudged character and no .. segment goes to rule 3; any other word
#    that holds an unjudged character, and a ${CLAUDE_PLUGIN_ROOT}/ word with a .. segment, is a case not handled; any
#    other word that holds a / is a break; any other word is a program name.
#    The commands: the command of each command hook in hooks/hooks.json, in a hooks file that the manifest
#    (.claude-plugin/plugin.json) names in hooks, and in the manifest's inline hooks object; the command of each MCP
#    server in .mcp.json (its servers at the top level, or under one mcpServers key) and in the manifest's mcpServers
#    (an object of servers, or the path of a file in one of those two shapes; the root's .mcp.json is read once); each
#    !`...` (on the text with its code spans masked) and the first line of each ```! block, in every .md under
#    commands/ and every SKILL.md, as Claude Code 2.1.337 reads them. A file that the manifest names and that does not
#    exist is a COULD NOT RUN. Shapes not read (a manifest hooks or mcpServers array, an MCPB file or URL, a top level
#    or a server that is not an object, a command that is not a string...) are cases not handled.
# 3. A ${CLAUDE_PLUGIN_ROOT}/RELPATH word: that file exists and has a #!/usr/bin/env line 1 (rule 1's form), or it is
#    a named file. A file that does not exist or has another line 1 is a break. The one named file is superpowers'
#    hooks/run-hook.cmd, pinned by its sha256 (at superpowers' 522986da, accepted by the user after its review of
#    2026-12-18); another sha256 is a case not handled (its body is not read).
# 4. Not read, so a case not handled whatever it holds: .lsp.json, monitors/monitors.json, a file under workflows/,
#    settings.json (subagentStatusLine) and plugin.json, each at the plugin's root only; the manifest's lspServers,
#    monitors, experimental.monitors, workflows, commands, agents and skills; a hooks, mcpServers or shell key in the
#    front matter of a SKILL.md, of an .md under agents/ or of an .md under commands/; a headersHelper on an MCP server.
#    A front matter runs from a first line --- to the next line that starts with ---. Its lines are read as plain key
#    lines (KEY: at the line's start, KEY made of letters, digits, _, . and -), comments, blank lines, and indented lines
#    under a key line (its continuation). What else it holds is a case not handled, so that a front matter the check
#    cannot read fully never passes: any other line at its top level (a flow style {...}, a quoted key such as
#    "hooks":, a complex key ? ...), an indented line with no line above it at the top level, and a front matter with
#    no closing --- line while a --- further on may end it. Its opening is read as Claude Code 2.1.337 reads it, which
#    removes a leading byte order mark and takes --- followed by any of JavaScript's \s characters (a non-breaking
#    space, \v, \f and more): a line 1 that starts with a byte order mark, or with --- followed by anything but spaces
#    and tabs (a final carriage return aside), is a case not handled. So is a carriage return inside a line, in any
#    markdown file the check reads: Claude Code's YAML parser reads it as a line break.
# 5. Known keys: any key outside these lists (Claude Code 2.1.337's schemas) is a case not handled, one line per key:
#    the manifest's, an MCP server's, a hooks file's top level, the event names, a matcher's, and each hook type's
#    (see the jq lists below; an unknown hook type is one case not handled, its keys unread). A command hook's shell
#    and powershell keys are known (rule 6).
# 6. A command hook's shell key (Claude Code 2.1.337's schema: "Shell interpreter. 'bash' uses your $SHELL
#    (bash/zsh/sh); 'powershell' uses pwsh."): a shell's name passes, whatever the name (a word of ASCII letters,
#    digits, ., _, + and - that starts with a letter or a digit), except powershell; a value that holds a / is a
#    break (a shell named by a path); powershell, any other string, and a value that is not a string, are cases not
#    handled. The command is read as bash reads it (rule 2): on Linux, Claude Code 2.1.337 runs a hook given without
#    args (a key rule 5 does not know) through /bin/sh -c, bash here, for every value but powershell. Under
#    powershell, PowerShell would read the command, so this check cannot tell what would run (the user's decision of
#    2026-12-18). Its powershell key, the command for Windows, is accepted whatever it holds: Claude Code 2.1.337
#    drops it unread (the user's decisions of 2026-12-18).
# Not breaks: a store path inside a script, a program run by its name, and examples or mentions in markdown outside
# !`...` and ```! blocks. Not read: files for other tools (hooks/hooks-cursor.json, .cursor-plugin/,
# gemini-extension.json).
#
# Known limits (the user's decision, 2026-12-15): it reads one program per command text, its first word, so these pass
# it, neither breaks nor cases not handled:
#   - a later command, after &&, ||, |, ;, a lone &, a line break, or inside $(...), <(...), >(...) or backticks;
#   - the later lines of a ```! block (Claude Code runs the whole block);
#   - a command in a group or after a negation: (, { or ! reads as a program run by its name;
#   - a first word that is a shell keyword, such as if, while, until, case, for, select, function or [[, reads as a
#     program run by its name;
#   - the program run by eval, source, ., builtin or coproc;
#   - code given inline to an interpreter (python3 -c, node -e, perl -e);
#   - the program after a wrapper: env, /usr/bin/env, exec, nohup, xargs, timeout, nice, command, sudo, doas, setsid,
#     stdbuf, time, or a shell given -c;
#   - a #!/usr/bin/env line whose program word holds a /, such as #!/usr/bin/env /bin/sh;
#   - a #!/usr/bin/env line whose program comes after an assignment, a variable or an option's argument
#     (-S A=1 /bin/sh, -S -u NAME /bin/sh, -S ${VAR});
#   - the lists of keys, event names and places that run commands come from Claude Code 2.1.337's schemas; another
#     Claude Code version may run commands from a key or a place these lists do not have, and the check would not see
#     it.
# The rule of the work: no plugin beyond the 14 that dothome declares is added before this check is extended to handle
# these limits (the user's decision, 2026-12-15).
# Tested by scripts/test-plugin-programs.sh.

set -euo pipefail
NAME=${1:-} DIR=${2:-}
verdict="" work=""
on_exit() {
  local status=$?
  if [ -n "$work" ]; then rm -rf -- "$work" || true; fi
  if [ -z "$verdict" ]; then
    echo "COULD NOT RUN: ${NAME:-check-plugin-programs.sh}: the check stopped before its verdict (status $status)"
    exit 2
  fi
}
trap on_exit EXIT
trap 'exit 2' HUP INT TERM
# A verdict or a finding counts only in the script's own shell: in a subshell, a verdict would end that part alone,
# and a finding would be printed but not counted, so that the check could still pass. Either stops the whole check.
main_shell() {
  if [ "$BASHPID" != "$$" ]; then
    echo "COULD NOT RUN: $NAME: in a subshell, where it would not count: $*"
    kill -s TERM "$$"
    exit 2
  fi
}
could_not_run() { main_shell "$*"; verdict=could-not-run; echo "COULD NOT RUN: $NAME: $*"; exit 2; }
if [ $# -ne 2 ] || [ -z "$NAME" ] || [ -z "$DIR" ]; then
  verdict=usage
  echo "COULD NOT RUN: usage: check-plugin-programs.sh NAME DIR"
  exit 2
fi
for tool in jq awk sha256sum realpath mktemp tr sed; do
  command -v "$tool" >/dev/null 2>&1 || could_not_run "$tool is not on PATH"
done
case $DIR in -*) DIR=./$DIR ;; esac
[ -d "$DIR" ] || could_not_run "cannot read the folder $DIR: it is not a folder"
work=$(mktemp -d) || could_not_run "cannot make a temporary folder"

breaks=0 cases=0 n_shebang=0 n_hook=0 n_server=0 n_server_cmd=0 n_md=0
brk() { main_shell "$1: $2"; printf '%s: %s: %s\n' "$NAME" "$1" "$2"; breaks=$((breaks + 1)); }
not_handled() { main_shell "$1: $2"; printf '%s: %s: not handled by this check yet (%s); not a defect of the plugin; claude-code/check-plugin-programs.sh must be extended to read it\n' "$NAME" "$1" "$2"; cases=$((cases + 1)); }
# shown TEXT: TEXT on one line: \r, \t and \n written so, other control characters as ?, at most 200 characters, then
# "..." when it was cut.
shown() {
  local s=${1//$'\r'/\\r}
  s=${s//$'\t'/\\t}
  s=${s//$'\n'/\\n}
  if [ "${#s}" -gt 200 ]; then s="${s:0:200}..."; fi
  printf '%s' "$s" | tr '\001-\037\177' '?'
}

# The files, at any depth, following links: FILES, their paths relative to DIR. A link that leads nowhere, an entry
# that is neither a file nor a folder, a folder that cannot be read and a loop of links are COULD NOT RUN.
# globasciiranges keeps rule 6's ranges ([A-Za-z0-9] in check_shell) ASCII in any locale, whatever bash's default.
shopt -s dotglob nullglob globasciiranges
FILES=() ancestors=()
walk() {
  local abs=$1 rel=$2 real a e name
  [ -r "$abs" ] && [ -x "$abs" ] || could_not_run "cannot read the folder ${rel:-$DIR}"
  real=$(realpath -e -- "$abs") || could_not_run "cannot resolve the folder ${rel:-$DIR}"
  for a in "${ancestors[@]}"; do
    [ "$a" != "$real" ] || could_not_run "the folder ${rel%/} leads back to a folder that holds it: a loop of links"
  done
  ancestors+=("$real")
  for e in "$abs"/*; do
    name=${e##*/}
    if [ -d "$e" ]; then
      walk "$e" "$rel$name/"
    elif [ -f "$e" ]; then
      FILES+=("$rel$name")
    elif [ -L "$e" ]; then
      could_not_run "$rel$name is a link that leads nowhere"
    else
      could_not_run "$rel$name is neither a file nor a folder"
    fi
  done
  unset 'ancestors[-1]'
}
walk "$DIR" ""

# env_line LINE: LINE is #!/usr/bin/env, a blank, then a program word (words starting with - skipped).
env_line() {
  local -a words
  local w
  case $1 in '#!/usr/bin/env '* | '#!/usr/bin/env'$'\t'*) ;; *) return 1 ;; esac
  read -r -a words <<<"${1#'#!/usr/bin/env'}" || true
  for w in "${words[@]}"; do
    case $w in -*) ;; *) return 0 ;; esac
  done
  return 1
}

# Rule 1.
for rel in "${FILES[@]}"; do
  [ -r "$DIR/$rel" ] || could_not_run "cannot read $rel"
  two="" l1=""
  IFS= read -r -n 2 -d '' two <"$DIR/$rel" || true
  [ "$two" = '#!' ] || continue
  n_shebang=$((n_shebang + 1))
  IFS= read -r l1 <"$DIR/$rel" || true
  env_line "$l1" || brk "$rel" "line 1 is $(shown "$l1"), not #!/usr/bin/env followed by a program"
done

# Rule 4: the root entries the check does not read.
root_entry() { [ -e "$DIR/$1" ] || [ -L "$DIR/$1" ]; }
if root_entry .lsp.json; then not_handled .lsp.json "it does not read LSP servers, which start programs"; fi
if root_entry monitors/monitors.json; then
  not_handled monitors/monitors.json "it does not read monitors, which run commands"
fi
if root_entry workflows && [ ! -d "$DIR/workflows" ]; then not_handled workflows "it does not read workflows"; fi
for rel in "${FILES[@]}"; do
  case $rel in workflows/*) not_handled "$rel" "it does not read workflows" ;; esac
done
if root_entry settings.json; then
  not_handled settings.json "it does not read a plugin's own settings.json, where subagentStatusLine is a command Claude Code runs"
fi
if root_entry plugin.json; then
  not_handled plugin.json "Claude Code reads a manifest at plugin.json too, and this check reads only .claude-plugin/plugin.json"
fi

# The JSON and markdown readings, in jq. Each emits records of three fields, each ended by a NUL: a kind, a WHERE and
# a text. Kinds: nh (a case not handled; the text is why), hook (a command hook's command), mcp (an MCP server's
# command), mcp0 (an MCP server with no command), md (a markdown command), shell (a command hook's shell key; the text
# is its value), hooksfile and mcpfile (a file that the manifest names; the text is its path).
read -r -d '' LIB <<'JQ' || true
def z: tostring | split("\u0000") | join("\\0");
def rec($kind; $where; $text): $kind + "\u0000" + ($where | z) + "\u0000" + ($text | z) + "\u0000";
def nh($where; $why): rec("nh"; $where; $why);
def shown: if type == "string" then . else tojson end;
def manifest_keys: ["$schema", "name", "displayName", "version", "description", "author", "homepage", "repository",
  "license", "keywords", "defaultEnabled", "metadata", "engines", "network"];
def server_keys: ["type", "command", "args", "url", "headers", "oauth", "timeout", "request_timeout_ms", "tools",
  "alwaysLoad", "displayName", "bareElicitationCapability", "discoveryCache", "role", "toolPermissions",
  "orgMaxPermission", "network"];
def hooks_file_keys: ["$schema", "description", "hooks"];
def events: ["PreToolUse", "PostToolUse", "PostToolUseFailure", "PostToolBatch", "Notification", "UserPromptSubmit",
  "UserPromptExpansion", "SessionStart", "SessionEnd", "Stop", "StopFailure", "Interrupt", "SubagentStart",
  "SubagentStop", "PreCompact", "PostCompact", "PreModelSwitch", "PostModelSwitch", "PermissionRequest",
  "PermissionDenied", "Setup", "TeammateIdle", "TaskCreated", "TaskCompleted", "Elicitation", "ElicitationResult",
  "ConfigChange", "WorktreeCreate", "WorktreeRemove", "InstructionsLoaded", "CwdChanged", "FileChanged",
  "DirectoryAdded", "MessageDisplay", "PreSkillShellCommand"];
def matcher_keys: ["matcher", "hooks"];
def hook_keys: {
  command: ["type", "command", "if", "shell", "powershell", "timeout", "onFailure", "statusMessage", "once", "async",
    "asyncRewake", "holdsTools", "rewakeMessage", "rewakeSummary", "cloud"],
  prompt: ["type", "prompt", "if", "timeout", "model", "continueOnBlock", "statusMessage", "once"],
  agent: ["type", "prompt", "if", "timeout", "model", "statusMessage", "once"],
  http: ["type", "url", "if", "timeout", "onFailure", "headers", "allowedEnvVars", "statusMessage", "once", "cloud"],
  mcp_tool: ["type", "server", "tool", "input", "if", "timeout", "onFailure", "statusMessage", "once"]
};
def unknown_keys($known; $where; $what):
  keys_unsorted[] | select(IN($known[]) | not) | nh($where + ": key " + .; "a key this check does not know in " + $what);
# hooks_object($where): . is an object of events, each an array of matchers.
def hooks_object($where):
  if type != "object" then nh($where; "hooks that are not an object of events, a shape this check does not read")
  else to_entries[] as $e
    | ($where + ": " + $e.key) as $ew
    | (if ($e.key | IN(events[])) then empty else nh($where + ": event " + $e.key; "an event name this check does not know") end),
      (if ($e.value | type) != "array" then nh($ew; "matchers that are not an array, a shape this check does not read")
       else $e.value | to_entries[] as $m
         | ($ew + ", matcher " + ($m.key + 1 | tostring)) as $mw
         | if ($m.value | type) != "object" then nh($mw; "a matcher that is not an object, a shape this check does not read")
           else ($m.value | unknown_keys(matcher_keys; $mw; "a matcher")),
             (if ($m.value.hooks | type) != "array" then nh($mw; "hooks that are not an array, a shape this check does not read")
              else $m.value.hooks | to_entries[] as $h
                | ($mw + ", hook " + ($h.key + 1 | tostring)) as $hw
                | $h.value as $hook
                | if ($hook | type) != "object" then nh($hw; "a hook that is not an object, a shape this check does not read")
                  elif ($hook.type | type) != "string" or (hook_keys | has($hook.type) | not) then
                    nh($hw + ": type " + ($hook.type | shown); "a hook type this check does not know")
                  else ($hook | unknown_keys(hook_keys[$hook.type]; $hw; "a " + $hook.type + " hook")),
                    (if $hook.type != "command" then empty
                     elif ($hook.command | type) == "string" then rec("hook"; $hw; $hook.command)
                     else nh($hw; "a command hook whose command is not a string, a shape this check does not read") end),
                    (if $hook.type != "command" or ($hook | has("shell") | not) then empty
                     elif ($hook.shell | type) == "string" then rec("shell"; $hw; $hook.shell)
                     else nh($hw + ": key shell"; "a shell key that is not a string, a shape this check does not read") end)
                  end
              end)
           end
       end)
  end;
def hooks_file($where):
  if type != "object" then nh($where; "a top level that is not an object, a shape this check does not read")
  else unknown_keys(hooks_file_keys; $where; "a hooks file's top level"),
    (if has("hooks") then .hooks | hooks_object($where) else nh($where; "no hooks key, a shape this check does not read") end)
  end;
# servers($where): . is an object of MCP servers.
def servers($where):
  to_entries[] as $s
  | ($where + ": server " + $s.key) as $sw
  | if ($s.value | type) != "object" then nh($sw; "a server that is not an object, a shape this check does not read")
    else ($s.value | keys_unsorted[] | select(. == "headersHelper")
           | nh($sw + ": headersHelper"; "it does not read a headersHelper, a command that prints the server's HTTP headers")),
      ($s.value | del(.headersHelper) | unknown_keys(server_keys; $sw; "an MCP server")),
      (if ($s.value | has("command") | not) then rec("mcp0"; $sw; "")
       elif ($s.value.command | type) == "string" then rec("mcp"; $sw; $s.value.command)
       else nh($sw; "a command that is not a string, a shape this check does not read") end)
    end;
def mcp_file($where):
  if type != "object" then nh($where; "a top level that is not an object, a shape this check does not read")
  elif has("mcpServers") then
    if (keys | length) != 1 then nh($where + ": mcpServers"; "an mcpServers key with other keys beside it, a shape this check does not read")
    elif (.mcpServers | type) != "object" then nh($where + ": mcpServers"; "an mcpServers key that is not an object, a shape this check does not read")
    else .mcpServers | servers($where) end
  else servers($where) end;
def manifest:
  ".claude-plugin/plugin.json" as $m
  | if type != "object" then nh($m; "a manifest that is not an object, a shape this check does not read")
    else to_entries[] as $e | ($m + ": " + $e.key) as $w | $e.value as $v
      | if ($e.key | IN(manifest_keys[])) then empty
        elif $e.key == "hooks" then
          if ($v | type) == "string" then rec("hooksfile"; $w; $v)
          elif ($v | type) == "object" then $v | hooks_object($w)
          elif ($v | type) == "array" then nh($w; "an array of hooks, a shape this check does not read")
          else nh($w; "hooks that are not a string, an object or an array, a shape this check does not read") end
        elif $e.key == "mcpServers" then
          if ($v | type) == "string" then
            if ($v | test("\\.(mcpb|dxt)$"; "i") or test("^https?://"; "i")) then nh($w; "it does not read an MCPB file or a URL")
            else rec("mcpfile"; $w; $v) end
          elif ($v | type) == "object" then $v | servers($w)
          elif ($v | type) == "array" then nh($w; "an array of entries, a shape this check does not read")
          else nh($w; "MCP servers that are not an object, an array or a string, a shape this check does not read") end
        elif $e.key == "lspServers" then nh($w; "it does not read LSP servers, which start programs")
        elif $e.key == "monitors" then nh($w; "it does not read monitors, which run commands")
        elif $e.key == "workflows" then nh($w; "it does not read workflows")
        elif ($e.key | IN("commands", "agents", "skills")) then nh($w; "it does not read the folders a manifest adds")
        elif $e.key == "experimental" then
          if ($v | type) != "object" then nh($w; "an experimental that is not an object, a shape this check does not read")
          else $v | keys_unsorted[] as $k
            | if $k == "monitors" then nh($w + ".monitors"; "it does not read monitors, which run commands")
              else nh($w + "." + $k; "a key this check does not know under the manifest's experimental") end
          end
        else nh($w; "a manifest key this check does not know") end
    end;
# The markdown commands, as Claude Code 2.1.337 finds them: the ```! blocks in the raw text, and the !`...` in the text
# whose code spans (not preceded by ! or `) are masked, each command trimmed, an empty one skipped.
def masked:
  . as $t
  | reduce match("`[^`\\n]+`"; "g") as $m ({out: "", pos: 0};
      (if $m.offset == 0 then "" else $t[$m.offset - 1:$m.offset] end) as $before
      | if $before == "!" or $before == "`" then .
        else .out += $t[.pos:$m.offset] + "`" + (" " * ($m.length - 2)) + "`" | .pos = $m.offset + $m.length end)
  | .out + $t[.pos:];
def trimmed: gsub("\r\n"; "\n") | sub("\\A\\s+"; "") | sub("\\s+\\z"; "");
def lineof($t; $offset): $t[0:$offset] | split("\n") | length;
def markdown($where):
  . as $t
  | (match("```!\\s*\\n?([\\s\\S]*?)\\n?```"; "g") | .captures[0] as $c
      | ($c.string // "" | trimmed) as $cmd | select($cmd != "")
      | rec("md"; $where + ":" + (lineof($t; $c.offset) | tostring); $cmd | split("\n")[0])),
    ($t | masked | match("(?:^|(?<=[\\s\\x{FEFF}]))!`([^`]+)`"; "g") | .captures[0] as $c
      | ($c.string // "" | trimmed) as $cmd | select($cmd != "")
      | rec("md"; $where + ":" + (lineof($t; $c.offset) | tostring); $cmd));
JQ

# json REL PROGRAM OUT: PROGRAM's records on DIR/REL, read as exactly one JSON value, in OUT.
json() {
  [ -f "$DIR/$1" ] && [ -r "$DIR/$1" ] || could_not_run "cannot read $1"
  jq -j -s --arg where "$1" "$LIB"' if length == 1 then .[0] | '"$2"' else error("not exactly one JSON value") end' \
    "$DIR/$1" >"$3" 2>"$work/jq.err" \
    || { sed 's/^/    /' "$work/jq.err"; could_not_run "cannot read $1 as exactly one JSON value"; }
}

# first_word TEXT: W, the first word of TEXT as a shell reads it: leading blanks skipped, quotes removed (a backslash
# keeps the next character, within double quotes only before $, `, " or \; a backslash before a line break removes
# both, inside double quotes or not), up to the first blank or line break outside quotes.
first_word() {
  local s=$1 n=${#1} i=0 c q=""
  W=""
  while [ "$i" -lt "$n" ]; do
    case ${s:i:1} in ' ' | $'\t' | $'\n') i=$((i + 1)) ;; *) break ;; esac
  done
  while [ "$i" -lt "$n" ]; do
    c=${s:i:1}
    if [ "$q" = "'" ]; then
      if [ "$c" = "'" ]; then q=""; else W+=$c; fi
    elif [ "$q" = '"' ]; then
      if [ "$c" = '"' ]; then
        q=""
      elif [ "$c" = '\' ] && [ $((i + 1)) -lt "$n" ]; then
        i=$((i + 1))
        c=${s:i:1}
        case $c in '$' | '`' | '"' | '\') W+=$c ;; $'\n') ;; *) W+="\\$c" ;; esac
      else
        W+=$c
      fi
    else
      case $c in
        ' ' | $'\t' | $'\n') break ;;
        "'" | '"') q=$c ;;
        '\')
          i=$((i + 1))
          if [ "$i" -lt "$n" ] && [ "${s:i:1}" != $'\n' ]; then W+=${s:i:1}; fi
          ;;
        *) W+=$c ;;
      esac
    fi
    i=$((i + 1))
  done
}

# The named files of rule 3: NAME:RELPATH and the sha256 each is pinned to (superpowers' at 522986da, reviewed on
# 2026-12-18 against decision 8, a break by the letter that the user accepted unpatched: design, decision 8, and
# the review saved as ~/.local/state/claude-code-plugins-migration/reference/phase-2/run-hook-precheck-1218.md).
pinned() {
  case $NAME:$1 in
    superpowers:hooks/run-hook.cmd) echo 3facdb14c66696caeb49aa2e4ef7cac52a5f6dd54ede160e1239452d3c44cdf4 ;;
  esac
}

# Rule 3: root_file WHERE TEXT RELPATH.
root_file() {
  local where=$1 text=$2 rel=$3 f=$DIR/$3 pin sha l1=""
  if [ ! -e "$f" ]; then
    brk "$where" "the command $(shown "$text") starts \${CLAUDE_PLUGIN_ROOT}/$(shown "$rel"), which does not exist"
    return
  fi
  if [ ! -f "$f" ]; then
    brk "$where" "the command $(shown "$text") starts \${CLAUDE_PLUGIN_ROOT}/$(shown "$rel"), which is not a file"
    return
  fi
  [ -r "$f" ] || could_not_run "cannot read $rel"
  pin=$(pinned "$rel")
  if [ -n "$pin" ]; then
    sha=$(sha256sum -- "$f") || could_not_run "cannot read $rel"
    sha=${sha%% *}
    if [ "$sha" != "$pin" ]; then
      not_handled "$where" "the command $(shown "$text") starts $rel, a file this check names and pins by its sha256, which changed (now $sha): this check does not read its body, so the file must be reviewed"
    fi
    return
  fi
  IFS= read -r l1 <"$f" || true
  if ! env_line "$l1"; then
    brk "$where" "the command $(shown "$text") starts \${CLAUDE_PLUGIN_ROOT}/$(shown "$rel"), whose line 1 is $(shown "$l1"), not #!/usr/bin/env followed by a program"
  fi
}

# unjudged WORD: WORD holds a character this check cannot judge before a program (rule 2): a $, a =, a < or a > (a
# variable, an assignment or a redirection).
unjudged() { case $1 in *'$'* | *=* | *'<'* | *'>'*) return 0 ;; *) return 1 ;; esac; }

# Rule 2: check_command WHERE TEXT.
check_command() {
  local where=$1 text=$2 rest
  first_word "$text"
  if [ -z "$W" ]; then
    not_handled "$where" "the command $(shown "$text") has no first word this check can read"
    return
  fi
  [ "$W" != /usr/bin/env ] || return 0
  case $W in
    '${CLAUDE_PLUGIN_ROOT}/'*)
      rest=${W#'${CLAUDE_PLUGIN_ROOT}/'}
      if ! unjudged "$rest"; then
        case /$rest/ in
          */../*)
            not_handled "$where" "the command $(shown "$text") has the first word $(shown "$W"), which holds a .. segment: this check would read its file beside the folder it checks, not beside the folder Claude Code runs it from"
            ;;
          *) root_file "$where" "$text" "$rest" ;;
        esac
        return
      fi
      ;;
  esac
  if unjudged "$W"; then
    not_handled "$where" "the command $(shown "$text") has the first word $(shown "$W"), which holds a \$, a =, a < or a > (a variable, an assignment or a redirection before the program): this check cannot judge what it starts"
    return
  fi
  case $W in
    */*)
      brk "$where" "the command $(shown "$text") starts $(shown "$W"), a program by its path: decision 8 wants a program name, /usr/bin/env or \${CLAUDE_PLUGIN_ROOT}/"
      ;;
  esac
}

# The JSON files already read, by their real paths: a file that the manifest names and that was read is not read again.
read_json=()
first_read() {
  local real r
  real=$(realpath -e -- "$DIR/$1") || could_not_run "cannot resolve $1"
  for r in "${read_json[@]}"; do
    [ "$r" != "$real" ] || return 1
  done
  read_json+=("$real")
}

# follow WHERE PATH PROGRAM: the file that the manifest names at WHERE, a path relative to the plugin's root.
follow() {
  local where=$1 path=$2 prog=$3 rel
  case $path in
    '' | /* | *'$'*)
      not_handled "$where" "the path $(shown "$path"), which this check does not resolve"
      return
      ;;
  esac
  rel=$path
  while [ "${rel#./}" != "$rel" ]; do rel=${rel#./}; done
  case /$rel/ in
    */../*)
      not_handled "$where" "the path $(shown "$path") holds a .. segment, which this check does not resolve"
      return
      ;;
  esac
  [ -e "$DIR/$rel" ] || could_not_run "$where names $path, which does not exist in $DIR"
  first_read "$rel" || return 0
  json "$rel" "$prog" "$work/followed"
  records "$work/followed"
}

# Rule 6: check_shell WHERE VALUE, the shell key of a command hook. A path is a break; powershell is a case not
# handled (the user's decision of 2026-12-18); another shell's name passes; any other string is a case not handled.
check_shell() {
  case $2 in
    */*) brk "$1: key shell" "its shell key $(shown "$2") names a shell by a path, not by its name"; return 0 ;;
    powershell) not_handled "$1: key shell" "its shell key is powershell: PowerShell would read the command, and this check reads commands as bash does"; return 0 ;;
    '' | [!A-Za-z0-9]* | *[!A-Za-z0-9._+-]*) ;;
    *) return 0 ;; # a shell's name
  esac
  not_handled "$1: key shell" "its shell key is \"$(shown "$2")\", not a shell's name: a word of ASCII letters, digits, ., _, + and - that starts with a letter or a digit"
}

# records FILE: the records in FILE.
records() {
  local kind where text
  while IFS= read -r -d '' -u 3 kind && IFS= read -r -d '' -u 3 where && IFS= read -r -d '' -u 3 text; do
    case $kind in
      nh) not_handled "$where" "$text" ;;
      hook) n_hook=$((n_hook + 1)) && check_command "$where" "$text" ;;
      shell) check_shell "$where" "$text" ;;
      mcp) n_server=$((n_server + 1)) n_server_cmd=$((n_server_cmd + 1)) && check_command "$where" "$text" ;;
      mcp0) n_server=$((n_server + 1)) ;;
      md) n_md=$((n_md + 1)) && check_command "$where" "$text" ;;
      hooksfile) follow "$where" "$text" 'hooks_file($where)' ;;
      mcpfile) follow "$where" "$text" 'mcp_file($where)' ;;
      *) could_not_run "an unknown record from jq: $(shown "$kind")" ;;
    esac
  done 3<"$1"
}

# Rule 2's JSON files: the root's hooks file and .mcp.json first, so that a manifest naming them reads them once.
if root_entry hooks/hooks.json; then
  first_read hooks/hooks.json || true
  json hooks/hooks.json 'hooks_file($where)' "$work/hooks"
  records "$work/hooks"
fi
if root_entry .mcp.json; then
  first_read .mcp.json || true
  json .mcp.json 'mcp_file($where)' "$work/mcp"
  records "$work/mcp"
fi
if root_entry .claude-plugin/plugin.json; then
  json .claude-plugin/plugin.json manifest "$work/manifest"
  records "$work/manifest"
fi

# Rule 2's markdown commands and rule 4's front matter keys.
for rel in "${FILES[@]}"; do
  commands=no front_matter=no
  case $rel in
    commands/*.md) commands=yes front_matter=yes ;;
    agents/*.md) front_matter=yes ;;
  esac
  case /$rel in */SKILL.md) commands=yes front_matter=yes ;; esac
  [ "$commands" = yes ] || [ "$front_matter" = yes ] || continue
  # A carriage return inside a line (rule 4), the first line that holds one: Claude Code's YAML parser reads it as a
  # line break, so the lines read here would not be the lines Claude Code reads. Bytes, so LC_ALL=C.
  cr_line=$(LC_ALL=C awk '/\r./ { print NR; exit }' "$DIR/$rel") || could_not_run "cannot read $rel"
  [ -z "$cr_line" ] || not_handled "$rel: line $cr_line" "a carriage return inside the line, which Claude Code's YAML parser reads as a line break; this check reads only lines that end with a newline, after at most one carriage return"
  if [ "$front_matter" = yes ]; then
    # The front matter (rule 4): from a first line ---, to the next line that starts with ---. Each finding is KIND, a
    # tab, the line's number, a tab and its text: bom (line 1 starts with a byte order mark, U+FEFF, as UTF-8 bytes),
    # opening (line 1 starts with --- followed by more than spaces and tabs), key (a plain key line hooks, mcpServers or
    # shell), line (a line at the top level that is not a plain key line, a comment or a blank line), indented (an
    # indented line with no line above it at the top level), unclosed (no closing line, while a --- further on may end
    # the front matter). Bytes, so LC_ALL=C.
    LC_ALL=C awk 'NR == 1 {
        if (index($0, "\357\273\277") == 1) { printf "bom\t1\t\n"; none = 1; exit }
        sub(/\r$/, "")
        if ($0 ~ /^---[ \t]*$/) next
        if (substr($0, 1, 3) == "---") printf "opening\t1\t%s\n", $0
        none = 1; exit
      }
      { sub(/\r$/, "") }
      /^---/ { closed = 1; exit }
      { n++; text[n] = $0; at[n] = NR; if (index($0, "---")) dashes = 1 }
      END {
        if (none || NR == 0) exit
        if (!closed) { if (dashes) printf "unclosed\t1\t\n"; exit }
        top = 0
        for (i = 1; i <= n; i++) {
          l = text[i]
          if (l ~ /^[ \t]*$/ || l ~ /^[ \t]*#/) continue
          if (l ~ /^[ \t]/) { if (!top) { printf "indented\t%d\t%s\n", at[i], l; top = 1 }; continue }
          top = 1
          if (l ~ /^[A-Za-z0-9_][A-Za-z0-9_.-]*[ \t]*:([ \t]|$)/) {
            k = l; sub(/[ \t]*:.*$/, "", k)
            if (k == "hooks" || k == "mcpServers" || k == "shell") printf "key\t%d\t%s\n", at[i], k
          } else printf "line\t%d\t%s\n", at[i], l
        }
      }' "$DIR/$rel" >"$work/front-matter" || could_not_run "cannot read $rel"
    while IFS=$'\t' read -r fm_kind fm_line fm_text; do
      case $fm_kind in
        bom)
          not_handled "$rel: line 1" "it starts with a byte order mark (U+FEFF), which Claude Code removes before it looks for a front matter; this check reads a front matter only behind a line 1 that is --- followed by spaces or tabs at most"
          ;;
        opening)
          not_handled "$rel: line 1" "it starts with --- followed by more than spaces and tabs, $(shown "$fm_text"), which Claude Code may read as a front matter's opening; this check reads a front matter only behind a line 1 that is --- followed by spaces or tabs at most"
          ;;
        key)
          case $fm_text in
            hooks) why="it does not read hooks set in a front matter" ;;
            mcpServers) why="it does not read MCP servers set in a front matter" ;;
            shell) why="it does not read a shell set in a front matter, which picks the program that runs its commands" ;;
            *) could_not_run "an unknown front matter key record for $rel: $(shown "$fm_text")" ;;
          esac
          not_handled "$rel: front matter key $fm_text" "$why"
          ;;
        line)
          not_handled "$rel: front matter line $fm_line" "a front matter line it cannot read, $(shown "$fm_text"): it reads only plain key lines, comments, blank lines and indented lines under a key"
          ;;
        indented)
          not_handled "$rel: front matter line $fm_line" "an indented front matter line with no line above it at the top level, $(shown "$fm_text"), which it cannot read"
          ;;
        unclosed)
          not_handled "$rel: front matter" "a front matter with no closing --- line, while a --- further on may end it, which it cannot read"
          ;;
        *) could_not_run "an unknown front matter record for $rel: $(shown "$fm_kind")" ;;
      esac
    done <"$work/front-matter"
  fi
  if [ "$commands" = yes ]; then
    jq -j -R -s --arg where "$rel" "$LIB"' markdown($where)' "$DIR/$rel" >"$work/markdown" 2>"$work/jq.err" \
      || { sed 's/^/    /' "$work/jq.err"; could_not_run "cannot read $rel"; }
    records "$work/markdown"
  fi
done

if [ $((breaks + cases)) -gt 0 ]; then
  verdict=fail
  echo "FAIL: $breaks break(s) of decision 8, $cases case(s) not handled by this check yet"
  exit 1
fi
verdict=pass
echo "PASS: $NAME: decision 8 holds: $n_shebang file(s) with a #! line, $n_hook hook command(s), $n_server MCP server(s) ($n_server_cmd with a command), $n_md markdown command(s)"
exit 0
