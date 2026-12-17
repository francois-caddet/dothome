#!/usr/bin/env bash
# What `claude plugin list --json` reports at each stage of the move to home-manager.
# Usage: check-plugin-list.sh after-switch|after-deletion|after-uninstall|steady DECLARED_NAMES_FILE
#   steady: the rule of plugin-guard, dothome's own plugin (claude-code/plugin-guard/hooks/rows.jq, the file its
#   SessionStart hook applies; the user's decisions of 2026-12-16), with the names of DECLARED_NAMES_FILE: one line
#   "WRONG: PROBLEM" for each problem it finds, then FAIL; PASS when it finds none. It applies rows.jq as it is in this
#   working tree, the hook the copy in the generation last switched to: the two differ between an edit of rows.jq and
#   the next switch. The other modes are below.
#   The state of an entry, from the list alone (it carries the reason a copy is not loaded):
#     absent                       not listed;
#     enabled, disabled            listed with no errors;
#     not loaded, taken by ID      disabled, and its first error is Claude Code 2.1.337's text for a copy hidden by an
#                                  installed plugin of the same name, for its own NAME, ID being that plugin:
#                                  Not loaded — the name "NAME" is already taken by an installed plugin (ID), which takes
#                                  precedence. Give the plugin at ~/.claude/skills/NAME a different "name" (in plugin.json
#                                  or SKILL.md frontmatter) to load this copy.
#     enabled, error: TEXT         otherwise, TEXT being its first error up to the first ". ";
#     disabled, error: TEXT
#   Entries with the same id (and scope, when one is checked) are joined by commas.
#   The marketplace entries are NAME@claude-plugins-official for each declared NAME, plus serena:
#     after-switch     each NAME@skills-dir not loaded, taken by NAME@claude-plugins-official; the marketplace entries
#                      enabled at user scope
#     after-deletion   each NAME@skills-dir enabled; the marketplace entries disabled at user scope
#     after-uninstall  each NAME@skills-dir enabled, so none is "Not loaded"; no marketplace entry listed, at any scope
#   Every mode but steady: rust-analyzer-lsp@claude-plugins-official enabled at user scope and in its three projects;
#   cc-plugin-you-should-know@builtin enabled.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

[ $# -eq 2 ] || could_not_run "usage: check-plugin-list.sh after-switch|after-deletion|after-uninstall|steady DECLARED_NAMES_FILE"
mode=$1
case $mode in after-switch | after-deletion | after-uninstall | steady) ;; *) could_not_run "unknown mode $mode" ;; esac
expand_names "@$2"
command -v claude >/dev/null 2>&1 || could_not_run "claude is not on PATH"
make_workdir
claude plugin list --json >"$WORK/list" 2>"$WORK/err" </dev/null \
  || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "claude plugin list --json failed"; }
[ "$(jq -r 'type' "$WORK/list")" = array ] || could_not_run "claude plugin list --json did not print a list"

if [ "$mode" = steady ]; then
  rule=$REPO_ROOT/claude-code/plugin-guard/hooks/rows.jq
  [ -r "$rule" ] || could_not_run "cannot read $rule"
  jq -nr -f "$rule" --args "${NAMES[@]}" <"$WORK/list" >"$WORK/found" 2>"$WORK/err" \
    || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "$rule could not read the list"; }
  rows=$(jq length "$WORK/list") || could_not_run "jq could not count the rows of the list"
  [ -s "$WORK/found" ] || pass "the $rows rows of the list follow plugin-guard's rule, with the ${#NAMES[@]} names of $2"
  sed 's/^/WRONG: /' "$WORK/found"
  fail "$(wc -l <"$WORK/found") problem(s) in the $rows rows of the list, by plugin-guard's rule (${#NAMES[@]} names, from $2)"
fi

problems=0 checked=0
# The states of the entries with this id (and scope, when given), joined by commas, or "absent" (see the head).
state() {
  jq -r --arg id "$1" --arg scope "${2:-}" '
    def first_error: (.errors // []) | if type == "array" then (.[0] // null) else . end;
    def hidden_by($name):
      ("Not loaded — the name \"" + $name + "\" is already taken by an installed plugin (") as $head
      | ("), which takes precedence. Give the plugin at ~/.claude/skills/" + $name
         + " a different \"name\" (in plugin.json or SKILL.md frontmatter) to load this copy.") as $tail
      | if type == "string" and startswith($head) and endswith($tail) and length > ($head | length) + ($tail | length)
        then .[($head | length):(length - ($tail | length))] else null end;
    def entry_state:
      (if .enabled == true then "enabled" else "disabled" end) as $on
      | (.id | sub("@[^@]*$"; "")) as $name
      | first_error as $e
      | if $e == null then $on
        elif .enabled != true and ($e | hidden_by($name)) != null then "not loaded, taken by \($e | hidden_by($name))"
        else "\($on), error: \($e | if type == "string" then . else tojson end | split(". ")[0])"
        end;
    [.[] | select(.id == $id and ($scope == "" or .scope == $scope)) | entry_state]
    | if length == 0 then "absent" else join(",") end' "$WORK/list"
}
expect() {  # ID EXPECTED_STATE [SCOPE]
  local got
  got=$(state "$1" "${3:-}") || could_not_run "jq could not read the state of $1 in the list"
  checked=$((checked + 1))
  if [ "$got" = "$2" ]; then
    echo "ok: $1${3:+ ($3)}: $got"
  else
    echo "WRONG: $1${3:+ ($3)}: $got, expected $2"
    problems=$((problems + 1))
  fi
}
for n in "${NAMES[@]}"; do
  case $mode in
    after-switch) expect "$n@skills-dir" "not loaded, taken by $n@claude-plugins-official" ;;
    after-deletion | after-uninstall) expect "$n@skills-dir" enabled ;;
  esac
done
for n in "${NAMES[@]}" serena; do
  case $mode in
    after-switch) expect "$n@claude-plugins-official" enabled user ;;
    after-deletion) expect "$n@claude-plugins-official" disabled user ;;
    after-uninstall) expect "$n@claude-plugins-official" absent ;;
  esac
done
expect rust-analyzer-lsp@claude-plugins-official enabled user
expect rust-analyzer-lsp@claude-plugins-official enabled,enabled,enabled project
expect cc-plugin-you-should-know@builtin enabled
if [ "$problems" -eq 0 ]; then pass "$checked entries match $mode"; fi
fail "$problems of $checked entries do not match $mode"
