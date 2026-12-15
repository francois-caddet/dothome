#!/usr/bin/env bash
# Capture and compare the component inventories `claude plugin details` prints.
#   plugin-details.sh capture OUT_DIR MARKETPLACE NAME|@FILE...
#     Saves `claude plugin details NAME@MARKETPLACE` as OUT_DIR/NAME@MARKETPLACE.txt (never overwrites one) and checks
#     that each capture holds a component inventory and names NAME@MARKETPLACE. A plugin that claude reports as not
#     found is a FAIL; a capture without an inventory for any other reason is COULD NOT RUN.
#   plugin-details.sh compare REF_DIR REF_MARKETPLACE NEW_DIR NEW_MARKETPLACE NAME|@FILE...
#     For each NAME the "Component inventory" sections of the two captures must list the same items (skill, agent,
#     command, hook, MCP and LSP names), compared one item per line, so the terminal width that wrapped the output
#     does not matter. Description, source and token estimates are not compared.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

clean() { sed -e 's/\x1b\[[0-9;?]*[A-Za-z]//g' -e 's/\r$//' "$1"; }
# The "Component inventory" section, one item per line ("Skills (17): brainstorming"), whatever the terminal width that
# wrapped it: a line that does not start with two spaces continues the previous entry, and runs of spaces count as one.
inventory() {
  clean "$1" | awk '
    function flush(   i, head, rest, n, k, items) {
      if (cur == "") return
      gsub(/ +/, " ", cur)
      sub(/ $/, "", cur)
      i = index(cur, ")")
      head = substr(cur, 1, i)
      rest = substr(cur, i + 1)
      sub(/^ /, "", rest)
      print head
      if (rest != "") { n = split(rest, items, /, /); for (k = 1; k <= n; k++) print head ": " items[k] }
      cur = ""
    }
    /^Component inventory$/ { on = 1; next }
    /^Projected token cost$/ { flush(); on = 0; next }
    !on || /^[[:space:]]*$/ { next }
    /^  / { flush(); cur = substr($0, 3); next }
    { cur = cur " " $0 }
    END { flush() }'
}

cmd_capture() {
  [ $# -ge 3 ] || could_not_run "usage: plugin-details.sh capture OUT_DIR MARKETPLACE NAME|@FILE..."
  local out=$1 market=$2 n f status joined problems=0 unrunnable=0
  shift 2
  expand_names "$@"
  command -v claude >/dev/null 2>&1 || could_not_run "claude is not on PATH"
  [ -d "$out" ] || could_not_run "no folder at $out"
  for n in "${NAMES[@]}"; do
    [ ! -e "$out/$n@$market.txt" ] || could_not_run "$out/$n@$market.txt exists already; a capture is never overwritten"
  done
  make_workdir
  for n in "${NAMES[@]}"; do
    f="$out/$n@$market.txt"
    status=0
    claude plugin details "$n@$market" >"$f" 2>&1 </dev/null || status=$?
    clean "$f" >"$WORK/clean"
    inventory "$f" >"$WORK/inventory"
    if [ ! -s "$WORK/inventory" ]; then
      joined=$(tr -s '\n' ' ' <"$WORK/clean")
      case $joined in
        *"Plugin \"$n@$market\" not found"*)
          echo "$n@$market: not installed (claude plugin details says not found)"
          problems=$((problems + 1))
          ;;
        *)
          echo "$n@$market: COULD NOT RUN, no component inventory and no not-found message (exit status $status); first lines:"
          head -n 3 "$WORK/clean" | sed 's/^/    /'
          unrunnable=$((unrunnable + 1))
          ;;
      esac
    elif ! grep -qF -- "$n@$market" "$WORK/clean"; then
      echo "$n@$market: the capture does not name $n@$market; its source line: $(grep -m 1 'Source:' "$WORK/clean" || echo none)"
      problems=$((problems + 1))
    else
      echo "$n@$market: captured; $(grep -m 1 'Source:' "$WORK/clean" | sed 's/^ *//'); $(head -n 1 "$WORK/inventory" | sed 's/^ *//')"
    fi
  done
  if [ "$unrunnable" -gt 0 ]; then could_not_run "$unrunnable capture(s) could not be made ($problems other problem(s))"; fi
  if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} capture(s) in $out"; fi
  fail "$problems of ${#NAMES[@]} capture(s) are not usable"
}

cmd_compare() {
  [ $# -ge 5 ] || could_not_run "usage: plugin-details.sh compare REF_DIR REF_MARKETPLACE NEW_DIR NEW_MARKETPLACE NAME|@FILE..."
  local rdir=$1 rmarket=$2 ndir=$3 nmarket=$4 n r f s problems=0 unrunnable=0
  shift 4
  expand_names "$@"
  make_workdir
  for n in "${NAMES[@]}"; do
    r="$rdir/$n@$rmarket.txt"
    f="$ndir/$n@$nmarket.txt"
    if [ ! -r "$r" ] || [ ! -r "$f" ]; then echo "$n: COULD NOT RUN, $r or $f is missing"; unrunnable=$((unrunnable + 1)); continue; fi
    inventory "$r" >"$WORK/ref"
    inventory "$f" >"$WORK/new"
    if [ ! -s "$WORK/ref" ] || [ ! -s "$WORK/new" ]; then echo "$n: COULD NOT RUN, an inventory is empty"; unrunnable=$((unrunnable + 1)); continue; fi
    s=0
    diff -u --label "$n@$rmarket" --label "$n@$nmarket" "$WORK/ref" "$WORK/new" || s=$?
    case $s in
      0) echo "$n: same components" ;;
      1) echo "$n: DIFFERENT components"; problems=$((problems + 1)) ;;
      *) echo "$n: COULD NOT RUN, diff failed (status $s)"; unrunnable=$((unrunnable + 1)) ;;
    esac
  done
  if [ "$unrunnable" -gt 0 ]; then could_not_run "$unrunnable plugin(s) could not be compared"; fi
  if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} plugin(s) have the same components"; fi
  fail "$problems of ${#NAMES[@]} plugin(s) differ"
}

[ $# -ge 1 ] || could_not_run "usage: plugin-details.sh capture|compare ... (see the head of this script)"
sub=$1
shift
case $sub in
  capture) cmd_capture "$@" ;;
  compare) cmd_compare "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
