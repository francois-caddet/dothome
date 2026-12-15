#!/usr/bin/env bash
# Where Claude Code comes from.
#   check-claude-install.sh hm-eval CONFIG EXPECTED_PATH [--names-out FILE] [-- NIX_ARGUMENT...]
#     CONFIG: a home-manager configuration as a flake attribute path, for example
#     "git+file:///path/to/dothome#homeConfigurations.fcaddet.config", or a NixOS system's
#     "/etc/nixos#nixosConfigurations.HOST.config.home-manager.users.USER". programs.claude-code must be enabled (false
#     is FAIL), its finalPackage must be EXPECTED_PATH and be in home.packages. Each attribute is evaluated on its own,
#     so a failure names it; finalPackage is read only once enable is true (home-manager defines it only then).
#     --names-out FILE (FILE must not exist, in a folder that does) receives, on PASS only, the declared plugin names
#     (the attribute names of programs.claude-code.plugins, sorted), one per line. NIX_ARGUMENTs go to every
#     `nix eval` (for example --override-input NAME URL).
#   check-claude-install.sh toplevel TOPLEVEL EXPECTED_PATH USER both|hm-only
#     In a built NixOS system (a folder with sw/bin and etc): USER's per-user profile has bin/claude resolving under
#     EXPECTED_PATH; with "both" the system profile (sw/bin/claude) has a claude too, with "hm-only" it has none (not
#     even a broken link).
#   check-claude-install.sh live EXPECTED_PATH VERSION
#     On this PATH: exactly one claude (the same path listed twice counts once), /etc/profiles/per-user/<this
#     user>/bin/claude, resolving under EXPECTED_PATH, and `claude --version` of the first claude on PATH starting with
#     "VERSION " (or equal to VERSION). A --version that exits non-zero is WRONG.
# EXPECTED_PATH is an absolute path without a trailing slash, such as a store path; a link "comes from" it when it
# resolves to a path under EXPECTED_PATH/.
# Test only: CHECK_CLAUDE_INSTALL_PROFILES=DIR makes live look for DIR/<user>/bin/claude instead of
# /etc/profiles/per-user/<user>/bin/claude, and live then says so on its first line. A real check never sets it.
# Exit 0 PASS, 1 FAIL, 2 COULD NOT RUN (lib/common.sh).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

U_HM="check-claude-install.sh hm-eval CONFIG EXPECTED_PATH [--names-out FILE] [-- NIX_ARGUMENT...]"
U_TOP="check-claude-install.sh toplevel TOPLEVEL EXPECTED_PATH USER both|hm-only"
U_LIVE="check-claude-install.sh live EXPECTED_PATH VERSION"

problems=0
ok() { echo "ok: $*"; }
bad() { echo "WRONG: $*"; problems=$((problems + 1)); }
verdict() {  # PASS_TEXT FAIL_TEXT
  if [ "$problems" -eq 0 ]; then pass "$1"; fi
  fail "$2 ($problems problem(s))"
}
nonempty() {  # USAGE ARGUMENT...
  local usage=$1 a
  shift
  for a in "$@"; do [ -n "$a" ] || could_not_run "an argument is empty; usage: $usage"; done
}
# An empty, relative or slash-ended EXPECTED_PATH would make "resolves under EXPECTED_PATH/" match the wrong paths.
check_expected() {
  case $1 in
    */) could_not_run "EXPECTED_PATH must be an absolute path without a trailing slash, not '$1'" ;;
    /*) ;;
    *) could_not_run "EXPECTED_PATH must be an absolute path without a trailing slash, not '$1'" ;;
  esac
}

CONFIG=""
NIXARGS=()
ev() {  # OUTPUT_NAME ATTRIBUTE [NIX_EVAL_OPTION]...: evaluates CONFIG.ATTRIBUTE into $WORK/OUTPUT_NAME
  local file=$1 attr=$2
  shift 2
  nix eval "$CONFIG.$attr" "$@" "${NIXARGS[@]}" >"$WORK/$file" 2>"$WORK/$file.err" \
    || { sed 's/^/    /' "$WORK/$file.err" >&2; could_not_run "cannot evaluate $CONFIG.$attr"; }
}

cmd_hm_eval() {
  [ $# -ge 2 ] || could_not_run "usage: $U_HM"
  local expected=$2 names_out="" enable got n in_packages
  CONFIG=$1
  shift 2
  nonempty "$U_HM" "$CONFIG" "$expected"
  check_expected "$expected"
  if [ "${1:-}" = --names-out ]; then
    { [ $# -ge 2 ] && [ -n "$2" ]; } || could_not_run "--names-out needs a file"
    names_out=$2
    shift 2
    { [ ! -e "$names_out" ] && [ ! -L "$names_out" ]; } || could_not_run "$names_out exists already"
    [ -d "$(dirname "$names_out")" ] || could_not_run "there is no folder $(dirname "$names_out") for $names_out"
  fi
  if [ $# -gt 0 ]; then
    [ "$1" = -- ] || could_not_run "unexpected argument: $1"
    shift
  fi
  NIXARGS=("$@")
  need_jq
  make_workdir

  ev enable programs.claude-code.enable --json
  enable=$(cat "$WORK/enable")
  case $enable in
    true) ;;
    false) fail "programs.claude-code.enable is false in $CONFIG" ;;
    *) could_not_run "programs.claude-code.enable is $enable, neither true nor false, in $CONFIG" ;;
  esac
  ev package programs.claude-code.finalPackage --raw --apply 'p: p.outPath'
  got=$(cat "$WORK/package")
  ev packages home.packages --json --apply 'map (p: p.outPath)'
  ev names programs.claude-code.plugins --json --apply builtins.attrNames
  jq -r '.[]' "$WORK/names" >"$WORK/names.txt" || could_not_run "cannot read the plugin names: $(head -c 200 "$WORK/names")"
  n=$(wc -l <"$WORK/names.txt")
  echo "package: $got"
  echo "declared plugins ($n): $(paste -sd ' ' "$WORK/names.txt")"

  if [ "$got" = "$expected" ]; then ok "the package is $expected"; else bad "the package is $got, expected $expected"; fi
  in_packages=$(jq --arg p "$got" 'any(.[]; . == $p)' "$WORK/packages") || could_not_run "cannot read home.packages"
  if [ "$in_packages" = true ]; then ok "it is in home.packages"; else bad "$got is not in home.packages"; fi

  if [ -n "$names_out" ] && [ "$problems" -eq 0 ]; then
    # noclobber: a FILE made since the check above is not overwritten.
    (set -C && cat "$WORK/names.txt" >"$names_out") 2>"$WORK/names_out.err" \
      || { sed 's/^/    /' "$WORK/names_out.err" >&2; could_not_run "cannot write $names_out"; }
    echo "declared names written to $names_out"
  fi
  verdict "home-manager installs $got in $CONFIG" "home-manager does not install Claude Code from $expected in $CONFIG"
}

cmd_toplevel() {
  [ $# -eq 4 ] || could_not_run "usage: $U_TOP"
  local top=$1 expected=$2 user=$3 mode=$4 r
  nonempty "$U_TOP" "$@"
  check_expected "$expected"
  case $mode in both | hm-only) ;; *) could_not_run "the mode is both or hm-only, not $mode" ;; esac
  { [ -d "$top/sw/bin" ] && [ -d "$top/etc" ]; } || could_not_run "$top is not a built NixOS system"
  local profile="$top/etc/profiles/per-user/$user"
  local per="$profile/bin/claude" sys="$top/sw/bin/claude"

  if [ -e "$per" ]; then
    r=$(readlink -f -- "$per") || could_not_run "cannot resolve $per"
    case $r in
      "$expected"/*) ok "the per-user profile of $user has claude from $expected ($r)" ;;
      *) bad "the per-user profile of $user has claude from $r, expected $expected" ;;
    esac
  elif [ -L "$per" ]; then
    bad "the per-user profile of $user has a broken claude link to $(readlink -m -- "$per")"
  elif [ -e "$profile" ]; then
    bad "the per-user profile of $user has no claude"
  else
    bad "the per-user profile of $user has no claude: there is no $profile"
  fi

  if [ -e "$sys" ]; then
    r=$(readlink -f -- "$sys") || could_not_run "cannot resolve $sys"
    if [ "$mode" = both ]; then ok "the system profile has claude too ($r)"; else bad "the system profile still has claude ($r)"; fi
  elif [ -L "$sys" ]; then
    r="a broken link to $(readlink -m -- "$sys")"
    if [ "$mode" = both ]; then bad "the system profile has no claude ($r)"; else bad "the system profile still has claude ($r)"; fi
  elif [ "$mode" = hm-only ]; then
    ok "the system profile has no claude"
  else
    bad "the system profile has no claude"
  fi
  verdict "$top installs Claude Code as '$mode' expects" "$top does not install Claude Code as '$mode' expects"
}

cmd_live() {
  [ $# -eq 2 ] || could_not_run "usage: $U_LIVE"
  local expected=$1 version=$2 root=/etc/profiles/per-user me want p r v vs
  nonempty "$U_LIVE" "$@"
  check_expected "$expected"
  if [ -n "${CHECK_CLAUDE_INSTALL_PROFILES:-}" ]; then
    root=$CHECK_CLAUDE_INSTALL_PROFILES
    echo "TEST ONLY: per-user profiles are looked for in $root (CHECK_CLAUDE_INSTALL_PROFILES), not /etc/profiles/per-user"
  fi
  me=$(id -un) || could_not_run "id -un failed"
  want="$root/$me/bin/claude"

  local -a found=() distinct=()
  local -A times=()
  mapfile -t found < <(type -a -P claude || true)
  for p in "${found[@]}"; do
    if [ -z "${times[$p]:-}" ]; then distinct+=("$p"); times[$p]=1; else times[$p]=$((times[$p] + 1)); fi
  done
  [ "${#distinct[@]}" -gt 0 ] || fail "no claude on PATH"
  for p in "${distinct[@]}"; do
    if [ "${times[$p]}" -gt 1 ]; then echo "on PATH: $p (listed ${times[$p]} times)"; else echo "on PATH: $p"; fi
  done
  if [ "${#distinct[@]}" -eq 1 ] && [ "${distinct[0]}" = "$want" ]; then ok "the only claude on PATH is $want"; else bad "expected only $want on PATH"; fi

  r=$(readlink -f -- "${distinct[0]}") || could_not_run "cannot resolve ${distinct[0]}"
  case $r in "$expected"/*) ok "it runs $r" ;; *) bad "the first claude runs $r, expected under $expected" ;; esac
  vs=0
  v=$("${distinct[0]}" --version 2>&1 </dev/null) || vs=$?
  if [ "$vs" -ne 0 ]; then
    bad "${distinct[0]} --version exited $vs: $v"
  else
    case $v in "$version "* | "$version") ok "version: $v" ;; *) bad "version: $v, expected $version" ;; esac
  fi
  verdict "Claude Code $version comes only from home-manager ($want)" "the claude on PATH is not Claude Code $version from $want alone"
}

[ $# -ge 1 ] || could_not_run "usage: check-claude-install.sh hm-eval|toplevel|live ... (see the head of this script)"
sub=$1
shift
case $sub in
  hm-eval) cmd_hm_eval "$@" ;;
  toplevel) cmd_toplevel "$@" ;;
  live) cmd_live "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
