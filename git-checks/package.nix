# The program git-checks, which the hooks of git-checks.nix run, and git-checks-if-asked, which starts it only in a
# repository that asks for a check. Every tool that they start is written into them by its full path: git, gitleaks with
# dothome's configuration (gitleaks-config.nix), nixfmt, committed and convco with theirs, and Python, which imports
# nothing from the repository or from the user's own folders (-I); and the git that gitleaks runs (gitleaks-git.sh). The
# build fails when a placeholder is not replaced, when committed or convco does not read in its configuration what is
# written there, and when a tool does not say a fault in the words that the program looks for, as after an update of
# nixpkgs.
# Tested by scripts/test-git-checks-commit.sh, scripts/test-git-checks-push.sh, scripts/test-git-checks-push-whole.sh
# and scripts/test-git-checks-push-changed.sh, which take gitleaks and its configuration from here, by
# scripts/test-git-checks-asked.sh, and by scripts/test-git-checks-rules.sh, for what the build refuses.
{
  lib,
  runCommand,
  callPackage,
  bash,
  git,
  gitleaks,
  nixfmt,
  committed,
  convco,
  gnused,
  python3,
  runtimeShell,
  rules ? callPackage ./gitleaks-config.nix { inherit gitleaks python3; },
  committedConfig ? ./committed.toml,
  convcoConfig ? ./convco.yaml,
  # For a key that it does not know, committed uses its own default and says nothing.
  committedRules ?
    runCommand "committed.toml"
      {
        nativeBuildInputs = [
          committed
          python3
        ];
      }
      ''
        if ! committed --config ${committedConfig} --dump-config - >read || ! python3 - >&2 <<'END'
        import re, tomllib
        ours, read = (tomllib.load(open(name, "rb")) for name in ("${committedConfig}", "read"))
        types = re.search(r'^TYPES = "(.*)"$', open("${./git-checks.py}").read(), re.MULTILINE)[1].split(", ")
        assert ours["allowed_types"] == types, "other types than in git-checks.py"
        for key, value in ours.items():
            assert read.get(key) == value, key
        END
        then
          echo "git-checks: committed does not read the types of git-checks.py and the rest of committed.toml (above)" >&2
          exit 1
        fi
        cp ${committedConfig} $out
      '',
  # For a configuration that it cannot read, convco uses its own defaults and says nothing.
  convcoRules ? runCommand "convco.yaml" { nativeBuildInputs = [ convco ]; } ''
    convco -c ${convcoConfig} config >read
    {
      sed -n 's/^TYPES = "\(.*\)"$/\1/p' ${./git-checks.py} | sed 's/, /\n/g' | sed 's/^/type: /'
      echo 'scopeRegex: ^[^()]+$'
    } >expected
    if ! grep -E '^ *type: |^scopeRegex: ' read | sed 's/^ *//' | diff expected - >&2; then
      echo "git-checks: convco does not read the types of git-checks.py and our scopeRegex in convco.yaml (above)" >&2
      exit 1
    fi
    cp ${convcoConfig} $out
  '',
  # Whether the build tries the tools. The tests turn this off, for their tools that fail.
  probes ? true,
}:
let
  # A fault that a tool says in words the program does not know is COULD NOT RUN, or all the sentences in place of one.
  tryTools = ''
    git init -q asked
    cd asked
    printf 'formatting\ncommits\n' >.git-checks
    # probe FAULT LINES ARGUMENT...: the program with these arguments refuses that fault, in so many lines.
    probe() {
      git add .
      status=0
      $out/bin/git-checks "''${@:3}" 2>../said || status=$?
      if [ "$status" != 1 ] || [ "$(wc -l <../said)" != "$2" ]; then
        cat ../said >&2
        echo "git-checks: not refused as it must be: $1 (above, with status $status)" >&2
        exit 1
      fi
    }
    echo '{a=1;}' >a.nix
    probe "an unformatted file" 2 formatting
    echo '{' >a.nix
    probe "a file that is not valid Nix" 2 formatting
    # message FAULT TEXT: that one for a message.
    message() {
      printf "$2" >../message
      probe "$1" 3 commits ../message
    }
    message "a first line without a type" 'words'
    message "an unknown type" 'words: x'
    message "a body without an empty line before it" 'fix: x\ny'
    message "a footer without a text" 'fix: x\n\nBREAKING CHANGE:'
  '';
in
runCommand "git-checks"
  {
    nativeBuildInputs = [
      git
      python3
    ];
    passthru = {
      inherit
        gitleaks
        rules
        committedRules
        convcoRules
        ;
    };
    meta.mainProgram = "git-checks";
  }
  ''
    mkdir -p $out/bin $out/libexec/gitleaks
    substitute ${./gitleaks-git.sh} $out/libexec/gitleaks/git \
      --replace-fail @bash@ ${bash}/bin/bash \
      --replace-fail @git@ ${git}/bin/git \
      --replace-fail @sed@ ${gnused}/bin/sed
    substitute ${./git-checks.py} $out/bin/git-checks \
      --replace-fail @python@ ${python3.interpreter} \
      --replace-fail @git@ ${git}/bin/git \
      --replace-fail @gitleaksgit@ $out/libexec/gitleaks/git \
      --replace-fail @gitleaks@ ${gitleaks}/bin/gitleaks \
      --replace-fail @rules@ ${rules} \
      --replace-fail @nixfmt@ ${nixfmt}/bin/nixfmt \
      --replace-fail @committed@ ${committed}/bin/committed \
      --replace-fail @committedrules@ ${committedRules} \
      --replace-fail @convco@ ${convco}/bin/convco \
      --replace-fail @convcorules@ ${convcoRules}
    substitute ${./if-asked.sh} $out/bin/git-checks-if-asked \
      --replace-fail @shell@ ${runtimeShell} \
      --replace-fail @git@ ${git}/bin/git \
      --replace-fail @program@ $out/bin/git-checks
    if grep -n '@[a-z]\+@' $out/bin/* $out/libexec/gitleaks/git >&2; then
      echo "git-checks: a placeholder is left (above)" >&2
      exit 1
    fi
    python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' $out/bin/git-checks
    bash -n $out/libexec/gitleaks/git
    chmod +x $out/bin/* $out/libexec/gitleaks/git
    ${lib.optionalString probes tryTools}
  ''
