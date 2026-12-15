#!/usr/bin/env bash
# Run one `claude plugin` action on marketplace entries, one by one, at user scope; stop at the first failure.
# Usage: plugin-action.sh enable|uninstall NAME|@FILE...
#   Acts on NAME@claude-plugins-official. Prints each entry acted on, so a partial run says how far it went. Any other
#   action (disable among them: a disabled entry still hides the @skills-dir copy) is refused before claude is called.
#   uninstall  each entry in turn; PASS "uninstall: N entries".
#   enable     first reads `claude plugin list --json` once, before any change; a list that fails or cannot be read is
#              COULD NOT RUN, with nothing enabled. Every entry not listed at user scope is refused before any enable:
#              Claude Code 2.1.337 enables an entry with no install record and exits 0, and that entry hides the
#              @skills-dir copy while nothing loads in its place. An entry already enabled at user scope is skipped
#              ("already enabled: ID (user)"), since Claude Code refuses to enable it again (exit 1). The others are
#              enabled in turn; PASS "enable: N entries, E enabled, A already enabled".
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -ge 2 ] || could_not_run "usage: plugin-action.sh enable|uninstall NAME|@FILE..."
action=$1
shift
case $action in enable | uninstall) ;; *) could_not_run "unknown action $action" ;; esac
expand_names "$@"
command -v claude >/dev/null 2>&1 || could_not_run "claude is not on PATH"
ids=()
for n in "${NAMES[@]}"; do ids+=("$n@claude-plugins-official"); done

if [ "$action" = uninstall ]; then
  count=0
  for id in "${ids[@]}"; do
    claude plugin uninstall "$id" --scope user </dev/null || fail "uninstall $id failed after $count of ${#ids[@]} entries; not continuing"
    count=$((count + 1))
    echo "done: uninstall $id"
  done
  pass "uninstall: ${#ids[@]} entries"
fi

need_jq
make_workdir
claude plugin list --json >"$WORK/list" 2>"$WORK/err" </dev/null \
  || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "claude plugin list --json failed; nothing is enabled"; }
[ "$(jq -r 'type' "$WORK/list")" = array ] || could_not_run "claude plugin list --json did not print a list; nothing is enabled"
# The state of each entry at user scope: enabled (when any of its user-scope entries is), disabled, or absent.
declare -A user_state=()
missing=() todo=()
for id in "${ids[@]}"; do
  st=$(jq -r --arg id "$id" '[.[] | select(.id == $id and .scope == "user") | .enabled == true]
    | if length == 0 then "absent" elif any then "enabled" else "disabled" end' "$WORK/list") \
    || could_not_run "jq could not read the state of $id in the list; nothing is enabled"
  user_state[$id]=$st
  case $st in
    absent) missing+=("$id") ;;
    disabled) todo+=("$id") ;;
  esac
done
if [ "${#missing[@]}" -gt 0 ]; then
  could_not_run "not installed at user scope: ${missing[*]}; enabling would write an entry that hides the @skills-dir copy while nothing loads in its place; nothing is enabled"
fi
enabled=0 already=0
for id in "${ids[@]}"; do
  if [ "${user_state[$id]}" = enabled ]; then
    echo "already enabled: $id (user)"
    already=$((already + 1))
    continue
  fi
  claude plugin enable "$id" --scope user </dev/null || fail "enable $id failed after $enabled of ${#todo[@]} entries to enable; not continuing"
  enabled=$((enabled + 1))
  echo "done: enable $id"
done
pass "enable: ${#ids[@]} entries, $enabled enabled, $already already enabled"
