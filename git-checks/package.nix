# The program git-checks, which the hooks of git-checks.nix run, and git-checks-if-asked, which starts it only in a
# repository that asks for a check. Every tool that they start is written into them by its full path: git, gitleaks with
# dothome's configuration (gitleaks-config.nix), nixfmt, committed and convco with theirs, and Python, which imports
# nothing from the repository or from the user's own folders (-I). The build fails when a placeholder is not replaced,
# and when convco does not read in convco.yaml what is written there.
# Tested by scripts/test-git-checks-commit.sh, scripts/test-git-checks-push.sh and
# scripts/test-git-checks-push-whole.sh, which take gitleaks and its configuration from here, and by
# scripts/test-git-checks-asked.sh.
{
  runCommand,
  callPackage,
  git,
  gitleaks,
  nixfmt,
  committed,
  convco,
  python3,
  runtimeShell,
  rules ? callPackage ./gitleaks-config.nix { inherit gitleaks python3; },
  # For a configuration that it cannot read, convco uses its own defaults and says nothing.
  convcoRules ? runCommand "convco.yaml" { nativeBuildInputs = [ convco ]; } ''
    convco -c ${./convco.yaml} config >read
    {
      sed -n 's/^TYPES = "\(.*\)"$/\1/p' ${./git-checks.py} | sed 's/, /\n/g' | sed 's/^/type: /'
      echo 'scopeRegex: ^[^()]+$'
    } >expected
    if ! grep -E '^ *type: |^scopeRegex: ' read | sed 's/^ *//' | diff expected - >&2; then
      echo "git-checks: convco does not read the types of git-checks.py and our scopeRegex in convco.yaml (above)" >&2
      exit 1
    fi
    cp ${./convco.yaml} $out
  '',
}:
runCommand "git-checks"
  {
    nativeBuildInputs = [ python3 ];
    passthru = { inherit gitleaks rules convcoRules; };
    meta.mainProgram = "git-checks";
  }
  ''
    mkdir -p $out/bin
    substitute ${./git-checks.py} $out/bin/git-checks \
      --replace-fail @python@ ${python3.interpreter} \
      --replace-fail @git@ ${git}/bin/git \
      --replace-fail @gitleaks@ ${gitleaks}/bin/gitleaks \
      --replace-fail @rules@ ${rules} \
      --replace-fail @nixfmt@ ${nixfmt}/bin/nixfmt \
      --replace-fail @committed@ ${committed}/bin/committed \
      --replace-fail @committedrules@ ${./committed.toml} \
      --replace-fail @convco@ ${convco}/bin/convco \
      --replace-fail @convcorules@ ${convcoRules}
    substitute ${./if-asked.sh} $out/bin/git-checks-if-asked \
      --replace-fail @shell@ ${runtimeShell} \
      --replace-fail @git@ ${git}/bin/git \
      --replace-fail @program@ $out/bin/git-checks
    if grep -n '@[a-z]\+@' $out/bin/* >&2; then
      echo "git-checks: a placeholder is left (above)" >&2
      exit 1
    fi
    python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' $out/bin/git-checks
    chmod +x $out/bin/*
  ''
