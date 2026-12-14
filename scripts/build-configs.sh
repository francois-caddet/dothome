#!/usr/bin/env bash
# Build every configuration that imports homeModules.fcaddet, from the COMMITTED state of this repository: the commit
# HEAD names when it starts, which every nix call then names too (git+file://...?rev=), so an edit or a commit made
# during the build cannot change what is built.
# Usage: build-configs.sh OUT_DIR [--system FLAKE NIXOS_CONFIGURATION HM_USER [--with-this-repo]]
#   Always builds homeConfigurations.fcaddet and homeConfigurations.f_caddet (their activation packages), with the
#   lock file as committed (any lock change refused): else nix would lock an input that the lock lacks, write a new
#   flake.lock into the working tree, and build what the commit does not hold.
#   --system also builds FLAKE#nixosConfigurations.NIXOS_CONFIGURATION: with its lock file as it is (any lock change
#   refused), or, with --with-this-repo, its home-fcaddet input overridden by this repository (nothing written). An
#   override changes FLAKE's lock in memory, which --no-update-lock-file does not stop; an input that this
#   repository's lock lacks is caught by the two builds above.
# Writes into OUT_DIR, which must not exist: commit (the built commit), NAME.path and NAME.log for each build, and for
# a system build system-hm.path, the home-manager generation of HM_USER inside that system.
# Heavy: run it through heavy-job (--uses cpu).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

[ $# -ge 1 ] || could_not_run "usage: build-configs.sh OUT_DIR [--system FLAKE NIXOS_CONFIGURATION HM_USER [--with-this-repo]]"
out=$1
shift
sys_flake="" sys_name="" hm_user="" with_repo=no
if [ $# -gt 0 ]; then
  { [ "$1" = --system ] && [ $# -ge 4 ]; } || could_not_run "unexpected arguments: $*"
  sys_flake=$2 sys_name=$3 hm_user=$4
  shift 4
  if [ $# -gt 0 ]; then
    { [ "$1" = --with-this-repo ] && [ $# -eq 1 ]; } || could_not_run "unexpected arguments: $*"
    with_repo=yes
  fi
fi
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
[ ! -e "$out" ] || could_not_run "$out exists already; every build gets a new folder"
st=$(git -C "$REPO_ROOT" status --porcelain) || could_not_run "git status failed in $REPO_ROOT"
[ -z "$st" ] || could_not_run "the working tree of $REPO_ROOT is not clean; only a commit is built"
rev=$(git -C "$REPO_ROOT" rev-parse --verify HEAD) || could_not_run "git rev-parse HEAD failed in $REPO_ROOT"
mkdir -p "$out"
echo "$rev" >"$out/commit"
echo "commit: $rev"
repo="git+file://$REPO_ROOT?rev=$rev"
failed=()
build() {  # NAME INSTALLABLE [NIX_ARGUMENT]...
  local name=$1
  shift
  echo "building $name: $1"
  if nix build --no-link --print-out-paths "$@" >"$out/$name.path" 2>"$out/$name.log"; then
    echo "built $name: $(cat "$out/$name.path")"
  else
    echo "FAILED $name; last lines of $out/$name.log:"
    tail -n 15 "$out/$name.log" | sed 's/^/    /'
    failed+=("$name")
  fi
}
build fcaddet "$repo#homeConfigurations.fcaddet.activationPackage" --no-update-lock-file
build f_caddet "$repo#homeConfigurations.f_caddet.activationPackage" --no-update-lock-file
if [ -n "$sys_flake" ]; then
  if [ "$with_repo" = yes ]; then sysargs=(--override-input home-fcaddet "$repo"); else sysargs=(--no-update-lock-file); fi
  build system "$sys_flake#nixosConfigurations.$sys_name.config.system.build.toplevel" "${sysargs[@]}"
  if [ -s "$out/system.path" ]; then
    hm=$(nix eval --raw "$sys_flake#nixosConfigurations.$sys_name.config.home-manager.users.$hm_user.home.activationPackage" "${sysargs[@]}" 2>>"$out/system.log") \
      || could_not_run "cannot evaluate the home-manager generation of $hm_user (see $out/system.log)"
    nix-store -q --requisites "$(cat "$out/system.path")" >"$out/system.closure"
    grep -qxF -- "$hm" "$out/system.closure" || could_not_run "$hm is not in the closure of the built system"
    echo "$hm" >"$out/system-hm.path"
    echo "home-manager generation of $hm_user: $hm"
  fi
fi
if [ "${#failed[@]}" -eq 0 ]; then pass "built from commit $(cat "$out/commit") into $out"; fi
fail "did not build: ${failed[*]} (logs in $out)"
