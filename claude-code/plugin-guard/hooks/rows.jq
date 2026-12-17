# The rule of plugin-guard, dothome's own plugin (the user's decisions of 2026-12-16), applied by its SessionStart hook
# (session-start, beside this file) and by dothome's scripts/check-plugin-list.sh steady, so that both apply one rule.
# Input: what `claude plugin list --json` prints in Claude Code 2.1.337, a list of rows, each with an id, NAME@SOURCE,
# and a scope. $ARGS.positional: the plugins dothome declares (claude-code/plugins.nix), plugin-guard included.
# Run it with jq -n, so that it reads its input itself: anything but exactly one list of objects (no input at all
# included) stops jq with an error, never an empty output.
# Output: one line per problem, sorted, naming a plugin id, its scope and why, and nothing else from the list (no error
# text, path or project); nothing when all is well.
# A row, by its SOURCE, the text after the id's last @:
# - builtin (Claude Code's own plugins) and synced (plugins synced from claude.ai: plugins the user enabled there,
#   downloaded to ~/.claude/plugins/synced, which load in every session): allowed. A known limit, the user's decision of
#   2026-12-16: such a plugin can carry hooks or MCP servers outside decision 8's check, and this rule says nothing of
#   it; the setting syncClaudeAiPlugins: false turns the sync off;
# - rust-analyzer-lsp@claude-plugins-official: allowed, at any scope and in any number of projects;
# - skills-dir, for a plugin dothome declares: allowed at user scope, the folder home-manager links in ~/.claude/skills;
#   at another scope (a project's .claude/skills) it is a second copy, a problem;
# - anything else is a problem: any other marketplace plugin, one of dothome's own names included, enabled or not; a
#   skills-dir plugin dothome does not declare; a plugin of --plugin-dir or --plugin-url (inline); an id with no source.
# And each declared plugin must have exactly one skills-dir row at user scope, enabled, with no error.
def source: if (.id | type) == "string" and (.id | test("@[^@]+$")) then .id | sub("^.*@"; "") else null end;
def name: .id | sub("@[^@]*$"; "");
def where: "\(.id | tostring) (\(.scope // "no" | tostring) scope)";
def errors: (.errors // []) | length;
[inputs]
| if length != 1 then error("\(length) JSON values, not one list") else .[0] end
| if type != "array" or any(.[]; type != "object") then error("not a list of rows") else . end
| . as $rows
| $ARGS.positional as $declared
| [ ( $rows[]
      | source as $s
      | if $s == "builtin" or $s == "synced" or .id == "rust-analyzer-lsp@claude-plugins-official" then empty
        elif $s == "skills-dir" and (name | IN($declared[])) then
          (if .scope == "user" then empty else "\(where): a second copy of one of dothome's plugins" end)
        elif $s == "skills-dir" then "\(where): a skills-directory plugin dothome does not declare"
        elif $s == "inline" then "\(where): a plugin of --plugin-dir or --plugin-url"
        elif $s == null then "\(where): a row whose id names no source"
        else "\(where): a marketplace plugin outside decision 8's check"
        end ),
    ( $declared[] as $n
      | [ $rows[] | select(.id == "\($n)@skills-dir" and .scope == "user") ] as $own
      | if ($own | length) == 0 then "\($n)@skills-dir: not listed"
        elif ($own | length) > 1 then "\($n)@skills-dir: listed \($own | length) times at user scope"
        elif $own[0].enabled != true and ($own[0] | errors) > 0 then "\($n)@skills-dir: not loaded"
        elif $own[0].enabled != true then "\($n)@skills-dir: disabled"
        elif ($own[0] | errors) > 0 then "\($n)@skills-dir: enabled, with an error"
        else empty
        end ) ]
| unique[]
