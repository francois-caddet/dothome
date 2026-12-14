#!/usr/bin/env bash
# Test of build-configs.sh: what it builds when the tree changes during a build, and what it does when git status fails,
# HEAD names no commit, or the committed lock lacks an input.
# It never touches this repository's tree: each case runs in a new scratch repository under its own scratch folder.
# Usage: test-build-configs.sh REVISION|worktree
#   build-configs.sh and lib/common.sh are taken from REVISION of this repository, or from its working tree, and copied
#   into each scratch repository. That repository's flake gives the text of its f.txt as each output, so what a build
#   gives shows which state of the tree nix read. A stand-in nix, first on PATH, runs "nix build --no-link
#   --print-out-paths INSTALLABLE ARGUMENT..." as the real "nix eval --raw INSTALLABLE ARGUMENT..." and passes "nix eval"
#   on; after its first call it changes the scratch repository, as a build of several minutes lets anyone do. A stand-in
#   nix-store gives a path's closure as that path alone.
# Cases and their expected results:
#   clean         nothing changes: PASS, every output is the committed text
#   edit          f.txt is edited after the first nix call: the same
#   commit        a commit changes f.txt after the first nix call: the same
#   system-edit   --system ... --with-this-repo, f.txt edited after the first nix call: the same, the system and its
#                 home-manager generation included
#   dirty         the tree is dirty from the start: COULD NOT RUN "is not clean", nix never called, no OUT_DIR
#   status-fails  git status fails (a damaged index; git rev-parse HEAD still works): COULD NOT RUN "git status failed",
#                 nix never called, no OUT_DIR
#   no-commit     HEAD names no commit (an unborn branch, nothing tracked, everything ignored, so git status works
#                 and shows nothing): COULD NOT RUN "git rev-parse HEAD failed", nix never called, no OUT_DIR
#   lock-gap      a commit whose flake.nix declares an input (a folder of the case, as a path: input) that its
#                 flake.lock lacks: FAIL, both standalone builds refused by nix ("requires lock file changes"), no PASS,
#                 and the tree still clean (no flake.lock written into it)
# Each case prints the status build-configs.sh ended with.
# PASS when every case gives its expected result; FAIL names the others. COULD NOT RUN when a case cannot be set up, or
# when its change or its damage did not happen, since the case would then test nothing.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

[ $# -eq 1 ] || could_not_run "usage: test-build-configs.sh REVISION|worktree"
src=$1
command -v git >/dev/null 2>&1 || could_not_run "git is not on PATH"
real_nix=$(command -v nix) || could_not_run "nix is not on PATH"
make_workdir
mkdir -p "$WORK/src/lib" "$WORK/bin" "$WORK/sys"
for f in build-configs.sh lib/common.sh; do
  if [ "$src" = worktree ]; then
    cp "$REPO_ROOT/scripts/$f" "$WORK/src/$f" || could_not_run "cannot copy scripts/$f from the working tree"
  else
    git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$WORK/src/$f" || could_not_run "no scripts/$f at $src"
  fi
done
echo "build-configs.sh under test: $src (sha256 $(sha256sum "$WORK/src/build-configs.sh" | cut -c1-16))"

cat >"$WORK/bin/nix" <<'EOF'
#!/usr/bin/env bash
# Stand-in nix of test-build-configs.sh (see there).
set -uo pipefail
echo "nix $*" >>"$TBC_LOG"
st=0
case ${1:-} in
  build)
    if [ "${2:-}" != --no-link ] || [ "${3:-}" != --print-out-paths ]; then echo "stand-in nix: unexpected arguments: $*" >&2; exit 3; fi
    shift 3
    "$TBC_REAL_NIX" eval --raw "$@" || st=$? ;;
  eval) shift; "$TBC_REAL_NIX" eval "$@" || st=$? ;;
  *) echo "stand-in nix: unexpected arguments: $*" >&2; exit 3 ;;
esac
if [ "$(wc -l <"$TBC_LOG")" -eq 1 ]; then
  case $TBC_CHANGE in
    none) ;;
    edit) printf edited >"$TBC_REPO/f.txt" ;;
    commit) printf committed-later >"$TBC_REPO/f.txt" && git -C "$TBC_REPO" -c user.name=test -c user.email=test@invalid -c commit.gpgsign=false commit -q -m later f.txt ;;
  esac
fi
exit "$st"
EOF
cat >"$WORK/bin/nix-store" <<'EOF'
#!/usr/bin/env bash
# Stand-in nix-store of test-build-configs.sh: "-q --requisites PATH" gives PATH alone.
if [ $# -ne 3 ] || [ "$1" != -q ] || [ "$2" != --requisites ]; then echo "stand-in nix-store: unexpected arguments: $*" >&2; exit 3; fi
printf '%s\n' "$3"
EOF
chmod 755 "$WORK/bin/nix" "$WORK/bin/nix-store"
# The stand-in of /etc/nixos, as a path: flake. Its home-fcaddet input is always overridden (--with-this-repo).
cat >"$WORK/sys/flake.nix" <<'EOF'
{
  inputs.home-fcaddet.url = "git+file:///nonexistent-test-build-configs";
  outputs = { self, home-fcaddet }: {
    nixosConfigurations.t.config.system.build.toplevel = home-fcaddet.homeConfigurations.fcaddet.activationPackage;
    nixosConfigurations.t.config.home-manager.users.u.home.activationPackage = home-fcaddet.homeConfigurations.f_caddet.activationPackage;
  };
}
EOF

g() { git -C "$1" -c user.name=test -c user.email=test@invalid -c commit.gpgsign=false "${@:2}"; }
newrepo() {  # DIR: the copied scripts and a flake whose outputs are the text of f.txt, in one commit
  local d=$1
  mkdir -p "$d/scripts/lib" || return 1
  cp "$WORK/src/build-configs.sh" "$d/scripts/build-configs.sh" || return 1
  cp "$WORK/src/lib/common.sh" "$d/scripts/lib/common.sh" || return 1
  chmod 755 "$d/scripts/build-configs.sh" || return 1
  printf committed >"$d/f.txt" || return 1
  cat >"$d/flake.nix" <<'EOF' || return 1
{
  outputs = { self }: {
    homeConfigurations.fcaddet.activationPackage = builtins.readFile ./f.txt;
    homeConfigurations.f_caddet.activationPackage = builtins.readFile ./f.txt;
  };
}
EOF
  g "$d" init -q -b main || return 1
  g "$d" add flake.nix f.txt scripts/build-configs.sh scripts/lib/common.sh || return 1
  g "$d" commit -q -m committed || return 1
  local st
  st=$(g "$d" status --porcelain) || return 1
  [ -z "$st" ] || return 1
}

problems=()
cases=0
run_case() {  # NAME CHANGE PLANT EXPECTED-STATUS EXPECTED-TEXT [BUILD-CONFIGS ARGUMENT]...
  local name=$1 change=$2 plant=$3 want=$4 text=$5
  shift 5
  local d=$WORK/case-$name st=0 c0 calls n got porc wrong=""
  local -a outs=(fcaddet f_caddet)
  if [ $# -gt 0 ]; then outs+=(system system-hm); fi
  cases=$((cases + 1))
  echo "case $name:"
  newrepo "$d/repo" || could_not_run "case $name: cannot make its scratch repository"
  c0=$(git -C "$d/repo" rev-parse HEAD)
  case $plant in
    none) ;;
    dirty) printf edited >"$d/repo/f.txt" ;;
    index)
      head -c 20 "$d/repo/.git/index" >"$d/index" && mv "$d/index" "$d/repo/.git/index" || could_not_run "case $name: cannot damage the index"
      if git -C "$d/repo" status --porcelain >/dev/null 2>&1; then could_not_run "case $name: git status still works with the damaged index"; fi
      [ "$(git -C "$d/repo" rev-parse HEAD 2>/dev/null)" = "$c0" ] || could_not_run "case $name: git rev-parse HEAD fails too with the damaged index"
      ;;
    unborn)  # a branch with no commit yet, nothing tracked, everything ignored: git status works and shows nothing
      git -C "$d/repo" symbolic-ref HEAD refs/heads/no-commit && git -C "$d/repo" read-tree --empty \
        && mkdir -p "$d/repo/.git/info" && printf '*\n' >>"$d/repo/.git/info/exclude" \
        || could_not_run "case $name: cannot make HEAD name no commit"
      porc=$(git -C "$d/repo" status --porcelain) || could_not_run "case $name: git status fails with no commit"
      [ -z "$porc" ] || could_not_run "case $name: git status is not clean with no commit: $porc"
      if git -C "$d/repo" rev-parse --verify HEAD >/dev/null 2>&1; then could_not_run "case $name: HEAD still names a commit"; fi
      ;;
    lockgap)  # a commit whose flake.nix declares an input that its flake.lock lacks (it has none): a folder of the case
      mkdir -p "$d/extra" && printf extra >"$d/extra/f" || could_not_run "case $name: cannot make the input's folder"
      cat >"$d/repo/flake.nix" <<EOF || could_not_run "case $name: cannot write the new flake.nix"
{
  inputs.extra = { url = "path:$d/extra"; flake = false; };
  outputs = { self, extra }: {
    homeConfigurations.fcaddet.activationPackage = builtins.readFile ./f.txt;
    homeConfigurations.f_caddet.activationPackage = builtins.readFile ./f.txt;
  };
}
EOF
      g "$d/repo" commit -q -m "an input that flake.lock lacks" flake.nix || could_not_run "case $name: cannot commit the new input"
      if git -C "$d/repo" cat-file -e HEAD:flake.lock 2>/dev/null; then could_not_run "case $name: the commit holds a flake.lock"; fi
      c0=$(git -C "$d/repo" rev-parse HEAD)
      ;;
  esac
  : >"$d/nix.calls"
  PATH="$WORK/bin:$PATH" TBC_REAL_NIX=$real_nix TBC_REPO=$d/repo TBC_LOG=$d/nix.calls TBC_CHANGE=$change \
    "$d/repo/scripts/build-configs.sh" "$d/out" "$@" >"$d/run.out" 2>&1 || st=$?
  sed 's/^/    /' "$d/run.out"
  echo "    build-configs.sh ended with status $st"
  calls=$(wc -l <"$d/nix.calls")
  case $change in
    edit) [ "$(cat "$d/repo/f.txt")" = edited ] || could_not_run "case $name: f.txt was not edited during the build" ;;
    commit) [ "$(git -C "$d/repo" rev-parse HEAD)" != "$c0" ] || could_not_run "case $name: no commit was made during the build" ;;
  esac
  [ "$st" = "$want" ] || wrong+="; status $st, not $want"
  grep -qF -- "$text" "$d/run.out" || wrong+="; no \"$text\""
  if [ "$want" = 0 ]; then
    grep -qF -- "PASS: built from commit $c0 " "$d/run.out" || wrong+="; the PASS line does not name $c0"
    [ "$(cat "$d/out/commit" 2>/dev/null)" = "$c0" ] || wrong+="; $d/out/commit is not $c0"
    for n in "${outs[@]}"; do
      got=$(cat "$d/out/$n.path" 2>/dev/null) || got="(no $n.path)"
      [ "$got" = committed ] || wrong+="; $n gives '$got', not 'committed'"
    done
  elif [ "$plant" = lockgap ]; then
    [ "$calls" -eq 2 ] || wrong+="; nix was called $calls time(s), not 2"
    for n in fcaddet f_caddet; do
      grep -qF -- "$text" "$d/out/$n.log" 2>/dev/null || wrong+="; $n.log does not hold the refusal"
    done
    if grep -q '^PASS' "$d/run.out"; then wrong+="; build-configs.sh printed PASS"; fi
    porc=$(git -C "$d/repo" status --porcelain) || porc="(git status failed)"
    [ -z "$porc" ] || wrong+="; the tree is not clean after the run: $porc"
  else
    [ "$calls" -eq 0 ] || wrong+="; nix was called $calls time(s)"
    [ ! -e "$d/out" ] || wrong+="; $d/out was created"
  fi
  if [ -z "$wrong" ]; then
    echo "case $name: as expected"
  else
    echo "WRONG: case $name: ${wrong#; }"
    problems+=("$name")
  fi
}

run_case clean none none 0 "PASS: built from commit"
run_case edit edit none 0 "PASS: built from commit"
run_case commit commit none 0 "PASS: built from commit"
run_case system-edit edit none 0 "PASS: built from commit" --system "path:$WORK/sys" t u --with-this-repo
run_case dirty none dirty 2 "is not clean"
run_case status-fails none index 2 "git status failed"
run_case no-commit none unborn 2 "git rev-parse HEAD failed"
run_case lock-gap none lockgap 1 "requires lock file changes but they're not allowed due to '--no-update-lock-file'"
if [ "${#problems[@]}" -eq 0 ]; then pass "$cases cases as expected for build-configs.sh at $src"; fi
fail "${#problems[@]} of $cases cases not as expected for build-configs.sh at $src: ${problems[*]}"
