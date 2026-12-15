#!/usr/bin/env bash
# Capture and compare the component inventories `claude plugin details` prints.
#   plugin-details.sh capture OUT_DIR MARKETPLACE NAME|@FILE...
#     Saves `claude plugin details NAME@MARKETPLACE` as OUT_DIR/NAME@MARKETPLACE.txt (never overwrites one). A capture
#     is accepted when claude exits 0, its component inventory is complete (see inventory below) and its source line is
#     exactly "  Source: NAME@MARKETPLACE". A plugin that claude reports as not found (that message and exit status 1)
#     is a FAIL, and so is a capture whose source line names another plugin. Anything else is COULD NOT RUN: another
#     exit status, an inventory cut before its end, no inventory and no not-found message, a tool that fails.
#   plugin-details.sh compare REF_DIR REF_MARKETPLACE NEW_DIR NEW_MARKETPLACE NAME|@FILE...
#     For each NAME the "Component inventory" sections of the two captures must list the same items (skill, agent,
#     command, hook, MCP and LSP names), compared one item per line, so the terminal width that wrapped the output
#     does not matter. Description, source and token estimates are not compared. A section cut before its end, on
#     either side, is COULD NOT RUN.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

clean() { sed -e 's/\x1b\[[0-9;?]*[A-Za-z]//g' -e 's/\r$//' "$1"; }
# The "Component inventory" section, one item per line ("Skills (17): brainstorming"), whatever the terminal width that
# wrapped it: a line that does not start with two spaces continues the previous entry, and runs of spaces count as one.
# The section is complete only when the "Projected token cost" heading, which claude 2.1.337 prints after it for every
# plugin, follows it. Without that heading the section was cut (claude stopped, or the file is truncated): the status is
# then 3, whatever items were printed, because a list cut at the same line in two captures would compare as the same.
# No section at all prints nothing, with status 0.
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
    /^Component inventory$/ { on = 1; opened = 1; next }
    /^Projected token cost$/ { if (on) closed = 1; flush(); on = 0; next }
    !on || /^[[:space:]]*$/ { next }
    /^  / { flush(); cur = substr($0, 3); next }
    { cur = cur " " $0 }
    END { flush(); if (opened && !closed) exit 3 }'
}

cmd_capture() {
  [ $# -ge 3 ] || could_not_run "usage: plugin-details.sh capture OUT_DIR MARKETPLACE NAME|@FILE..."
  local out=$1 market=$2 n f status section named reason joined problems=0 unrunnable=0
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
    section=0
    inventory "$f" >"$WORK/inventory" || section=$?
    # claude 2.1.337 exits 0 when it prints an inventory and 1 when it says not found; any other pairing is not trusted.
    reason=""
    if [ "$section" -eq 3 ]; then
      reason="its component inventory is cut, no \"Projected token cost\" heading follows it (exit status $status)"
    elif [ "$section" -ne 0 ]; then
      reason="reading its component inventory failed (status $section)"
    elif [ ! -s "$WORK/inventory" ]; then
      joined=$(tr -s '\n' ' ' <"$WORK/clean")
      case $joined in
        *"Plugin \"$n@$market\" not found"*)
          if [ "$status" -eq 1 ]; then
            echo "$n@$market: not installed (claude plugin details says not found)"
            problems=$((problems + 1))
          else
            reason="a not-found message but exit status $status, not 1"
          fi
          ;;
        *) reason="no component inventory and no not-found message (exit status $status)" ;;
      esac
    elif [ "$status" -ne 0 ]; then
      reason="a complete inventory but exit status $status, not 0"
    else
      # The whole source line, not a part of the output: asking for "powers" must not accept superpowers' capture.
      # A grep that fails (status 2 or more) is not a "does not name".
      named=0
      grep -qxF -- "  Source: $n@$market" "$WORK/clean" || named=$?
      case $named in
        0) echo "$n@$market: captured; $(grep -m 1 'Source:' "$WORK/clean" | sed 's/^ *//'); $(head -n 1 "$WORK/inventory" | sed 's/^ *//')" ;;
        1)
          echo "$n@$market: the capture does not name $n@$market; its source line: $(grep -m 1 'Source:' "$WORK/clean" || echo none)"
          problems=$((problems + 1))
          ;;
        *) reason="grep failed (status $named) on its source line" ;;
      esac
    fi
    if [ -n "$reason" ]; then
      echo "$n@$market: COULD NOT RUN, $reason; first lines:"
      head -n 3 "$WORK/clean" | sed 's/^/    /'
      unrunnable=$((unrunnable + 1))
    fi
  done
  if [ "$unrunnable" -gt 0 ]; then could_not_run "$unrunnable capture(s) could not be made ($problems other problem(s))"; fi
  if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} capture(s) in $out"; fi
  fail "$problems of ${#NAMES[@]} capture(s) are not usable"
}

cmd_compare() {
  [ $# -ge 5 ] || could_not_run "usage: plugin-details.sh compare REF_DIR REF_MARKETPLACE NEW_DIR NEW_MARKETPLACE NAME|@FILE..."
  local rdir=$1 rmarket=$2 ndir=$3 nmarket=$4 n r f s sr sn problems=0 unrunnable=0
  shift 4
  expand_names "$@"
  make_workdir
  for n in "${NAMES[@]}"; do
    r="$rdir/$n@$rmarket.txt"
    f="$ndir/$n@$nmarket.txt"
    if [ ! -r "$r" ] || [ ! -r "$f" ]; then echo "$n: COULD NOT RUN, $r or $f is missing"; unrunnable=$((unrunnable + 1)); continue; fi
    sr=0
    inventory "$r" >"$WORK/ref" || sr=$?
    sn=0
    inventory "$f" >"$WORK/new" || sn=$?
    if [ "$sr" -ne 0 ] || [ "$sn" -ne 0 ]; then
      echo "$n: COULD NOT RUN, an inventory is cut or unreadable (status 3 is cut: no \"Projected token cost\" heading follows it)"
      echo "    status $sr: $r"
      echo "    status $sn: $f"
      unrunnable=$((unrunnable + 1))
      continue
    fi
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
