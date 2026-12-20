# The program git-checks, which the hooks of git-checks.nix run. Every tool that it starts is written into it by its full
# path: git, gitleaks with dothome's configuration (gitleaks-config.nix), and Python, which imports nothing from the
# repository or from the user's own folders (-I). The build fails when a placeholder is not replaced.
# Tested by scripts/test-git-checks-commit.sh, scripts/test-git-checks-push.sh and scripts/test-git-checks-push-whole.sh,
# which take gitleaks and its configuration from here.
{
  runCommand,
  callPackage,
  git,
  gitleaks,
  python3,
  rules ? callPackage ./gitleaks-config.nix { inherit gitleaks python3; },
}:
runCommand "git-checks"
  {
    nativeBuildInputs = [ python3 ];
    passthru = { inherit gitleaks rules; };
    meta.mainProgram = "git-checks";
  }
  ''
    mkdir -p $out/bin
    substitute ${./git-checks.py} $out/bin/git-checks \
      --replace-fail @python@ ${python3.interpreter} \
      --replace-fail @git@ ${git}/bin/git \
      --replace-fail @gitleaks@ ${gitleaks}/bin/gitleaks \
      --replace-fail @rules@ ${rules}
    if grep -n '@[a-z]\+@' $out/bin/git-checks >&2; then
      echo "git-checks: a placeholder is left (above)" >&2
      exit 1
    fi
    python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' $out/bin/git-checks
    chmod +x $out/bin/git-checks
  ''
