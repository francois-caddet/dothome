#!/usr/bin/env bash
# Where a flake.lock pins its inputs.
# Usage: check-lock-pins.sh LOCKFILE EXPECTATION...
#   --rev PATH=REV         the input at PATH is locked at exactly REV
#   --unpinned PATH        its recorded "original" has no rev, so `nix flake update` can move it
#   --not-flake PATH       it is locked as a non-flake input (flake = false)
#   --same PATH=OTHER      both resolve to the same lock node (a follows)
#   --absent PATH          there is no input at PATH
#   --unchanged-since OLDLOCK [--except PATH | --except-under PATH]...
#                          every input path of OLDLOCK resolves here to the same locked and original source, except
#                          PATH itself (--except) or PATH and all under it (--except-under). Added inputs are allowed.
#                          Node names are ignored: nix renames nodes when it rewrites a lock. A changed path reads
#                          "PATH: OLDREV became NEWREV (FIELDS)": its locked rev before and after, and every field of
#                          its locked and original entries that differs, such as original.rev or locked.narHash.
# PATH is an input path from the root, its segments separated by "/": home-fcaddet/claude-code/nixpkgs.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

[ $# -ge 2 ] || could_not_run "usage: check-lock-pins.sh LOCKFILE EXPECTATION... (see the head of this script)"
lock=$1
shift
[ -r "$lock" ] || could_not_run "cannot read $lock"
[ "$(jq -r '(.nodes | type) == "object" and (.root | type) == "string"' "$lock")" = true ] \
  || could_not_run "$lock is not a flake lock file"
make_workdir

defs='
def node_at($l; $segs):
  reduce $segs[] as $s ($l.root;
    if . == null then null
    else $l.nodes[.].inputs[$s] as $v
      | if $v == null then null
        elif ($v | type) == "string" then $v
        else node_at($l; $v)
        end
    end);
def paths_from($l; $node; $prefix):
  ($l.nodes[$node].inputs // {}) | to_entries[]
  | ($prefix + [.key]) as $p
  | $p, (if (.value | type) == "string" then paths_from($l; .value; $p) else empty end);
def leaves:
  [paths(if type == "object" or type == "array" then length == 0 else true end) as $q | [$q, getpath($q)]];
'
node_of() { jq -r --arg p "$1" "$defs"'. as $l | node_at($l; $p | split("/")) // "-"' "$lock"; }
need_value() { if [ $# -lt 2 ] || [ -z "$2" ]; then could_not_run "$1 needs a value"; fi; }

checks=0 problems=0
ok() { echo "ok: $*"; }
bad() { echo "WRONG: $*"; problems=$((problems + 1)); }

while [ $# -gt 0 ]; do
  opt=$1
  checks=$((checks + 1))
  case $opt in
    --rev)
      need_value "$@"
      [[ $2 == *=* ]] || could_not_run "--rev needs PATH=REV, not $2"
      ipath=${2%%=*} want=${2#*=}
      shift 2
      node=$(node_of "$ipath")
      if [ "$node" = - ]; then bad "$ipath is not in $lock"; continue; fi
      got=$(jq -r --arg n "$node" '.nodes[$n].locked.rev // "-"' "$lock")
      if [ "$got" = "$want" ]; then ok "$ipath is locked at $got"; else bad "$ipath is locked at $got, expected $want"; fi
      ;;
    --unpinned)
      need_value "$@"
      ipath=$2
      shift 2
      node=$(node_of "$ipath")
      if [ "$node" = - ]; then bad "$ipath is not in $lock"; continue; fi
      original=$(jq -c --arg n "$node" '.nodes[$n].original' "$lock")
      # Each jq result is assigned before its test: set -e stops the script when a jq fails in an assignment, while
      # inside the condition a failed jq would give an empty string, read as WRONG.
      has_rev=$(jq -r --arg n "$node" '.nodes[$n].original | has("rev")' "$lock")
      if [ "$has_rev" = false ]; then
        ok "$ipath: original $original has no rev"
      else
        bad "$ipath: original $original is pinned to a rev"
      fi
      ;;
    --not-flake)
      need_value "$@"
      ipath=$2
      shift 2
      node=$(node_of "$ipath")
      if [ "$node" = - ]; then bad "$ipath is not in $lock"; continue; fi
      not_flake=$(jq -r --arg n "$node" '.nodes[$n].flake == false' "$lock")
      if [ "$not_flake" = true ]; then
        ok "$ipath is locked as a non-flake input"
      else
        bad "$ipath is locked as a flake"
      fi
      ;;
    --same)
      need_value "$@"
      [[ $2 == *=* ]] || could_not_run "--same needs PATH=OTHER, not $2"
      a=${2%%=*} b=${2#*=}
      shift 2
      na=$(node_of "$a")
      nb=$(node_of "$b")
      if [ "$na" = - ] || [ "$nb" = - ]; then bad "$a ($na) or $b ($nb) is not in $lock"
      elif [ "$na" = "$nb" ]; then ok "$a and $b are the same node ($na)"
      else bad "$a is node $na, $b is node $nb"
      fi
      ;;
    --absent)
      need_value "$@"
      ipath=$2
      shift 2
      node=$(node_of "$ipath")
      if [ "$node" = - ]; then ok "$ipath is absent"; else bad "$ipath is present (node $node)"; fi
      ;;
    --unchanged-since)
      need_value "$@"
      old=$2
      shift 2
      [ -r "$old" ] || could_not_run "cannot read $old"
      exact=() under=()
      while [ $# -gt 0 ]; do
        case $1 in
          --except) need_value "$@"; exact+=("$2"); shift 2 ;;
          --except-under) need_value "$@"; under+=("$2"); shift 2 ;;
          *) break ;;
        esac
      done
      exact_json=$(printf '%s\n' "${exact[@]}" | jq -Rn '[inputs | select(. != "")]')
      under_json=$(printf '%s\n' "${under[@]}" | jq -Rn '[inputs | select(. != "")]')
      total=$(jq -r --slurpfile o "$old" "$defs"'$o[0] as $w | [paths_from($w; $w.root; [])] | unique | length' "$lock")
      jq -r --slurpfile o "$old" --argjson exact "$exact_json" --argjson under "$under_json" "$defs"'
        . as $new | $o[0] as $was
        | [paths_from($was; $was.root; [])] | unique[]
        | . as $p | ($p | join("/")) as $ps
        | select(any($exact[]; . == $ps) | not)
        | select(any($under[]; . as $u | $ps == $u or ($ps | startswith($u + "/"))) | not)
        | node_at($was; $p) as $wn
        | select($wn != null)
        | ($was.nodes[$wn] | {locked, original}) as $before
        | node_at($new; $p) as $nn
        | if $nn == null then "\($ps): gone"
          else ($new.nodes[$nn] | {locked, original}) as $after
            | select($after != $before)
            | (($before | leaves) as $lb | ($after | leaves) as $la | ($lb - $la) + ($la - $lb)
               | map(.[0] | map(tostring) | join(".")) | unique | join(", ")) as $fields
            | "\($ps): \($before.locked.rev // "-") became \($after.locked.rev // "-") (\($fields))"
          end' "$lock" >"$WORK/changed"
      if [ -s "$WORK/changed" ]; then
        bad "since $old: $(paste -sd ';' "$WORK/changed")"
      else
        ok "the $total input paths of $old are unchanged (except ${exact[*]:-none}; under ${under[*]:-none})"
      fi
      ;;
    *) could_not_run "unknown expectation $opt" ;;
  esac
done
if [ "$problems" -eq 0 ]; then pass "$checks expectation(s) hold in $lock"; fi
fail "$problems of $checks expectation(s) do not hold in $lock"
