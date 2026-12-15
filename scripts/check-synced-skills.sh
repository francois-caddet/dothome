#!/usr/bin/env bash
# The skills synced from claude.ai, as a headless session lists them: each name in their manifest must appear as
# anthropic-skills:<name> among the skills or the slash commands of the session's init message.
# Usage: check-synced-skills.sh OUT_FILE SYNCED_ROOT
#   OUT_FILE     a session's stream-json output, as probe-session-skills.sh writes it; only read.
#   SYNCED_ROOT  the folder of the synced skills (/home/francois/.claude/skills/synced). It must hold exactly one
#                <id>/manifest.json whose "skills" list names at least one skill; the names come from there, never
#                from a list in this script, since the user enables and disables them on claude.ai.
# The manifest is read first, so an empty one is COULD NOT RUN with or without a session.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

[ $# -eq 2 ] || could_not_run "usage: check-synced-skills.sh OUT_FILE SYNCED_ROOT"
out=$1 root=$2
make_workdir
[ -d "$root" ] || could_not_run "no folder $root"
find "$root" -mindepth 2 -maxdepth 2 -name manifest.json -type f >"$WORK/manifests"
count=$(wc -l <"$WORK/manifests")
[ "$count" -eq 1 ] || could_not_run "$count manifest.json files under $root, expected exactly one"
manifest=$(cat "$WORK/manifests")
names_jq='.skills | if type == "array" then .[] | .name else error("no skills list") end
  | if type == "string" and test("^[A-Za-z0-9._-]+$") then . else error("not a plain skill name: \(tojson)") end'
jq -r "$names_jq" "$manifest" >"$WORK/names" 2>"$WORK/err" \
  || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read the skill names of $manifest"; }
[ -s "$WORK/names" ] || could_not_run "$manifest lists no skill"
echo "names from $manifest: $(wc -l <"$WORK/names")"
[ -s "$out" ] || could_not_run "no session output at $out"
jq -c -n 'first(inputs | select(.type == "system" and .subtype == "init"))' "$out" >"$WORK/init" 2>"$WORK/err" \
  || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $out as stream-json"; }
[ -s "$WORK/init" ] || could_not_run "no init message in $out"
lists=$(jq -r '(.skills | type) == "array" and (.slash_commands | type) == "array"' "$WORK/init")
[ "$lists" = true ] || could_not_run "the init message in $out has no skills or no slash_commands list"
names_of='(if type == "object" then (.name // "") else tostring end)'
problems=0 total=0
while IFS= read -r n; do
  total=$((total + 1))
  seen=$(jq -r --arg s "anthropic-skills:$n" "[.skills[], .slash_commands[] | $names_of | select(. == \$s)] | length" "$WORK/init")
  if [ "$seen" -gt 0 ]; then
    echo "anthropic-skills:$n: listed"
  else
    echo "anthropic-skills:$n: WRONG: absent from the session"
    problems=$((problems + 1))
  fi
done <"$WORK/names"
if [ "$problems" -eq 0 ]; then pass "the session lists the $total skills synced from claude.ai as anthropic-skills:<name>"; fi
fail "$problems of the $total skills synced from claude.ai are not listed by the session"
