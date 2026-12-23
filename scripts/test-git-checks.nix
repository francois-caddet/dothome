# The test set of the tests of git-checks.nix (scripts/test-git-checks-*.sh, through scripts/lib/git-checks-test.sh). It
# reads dothome's working tree (no ?rev=), and the home configurations as flake.nix declares them, never a copy.
#   config.NAME         the ~/.config/git/config that homeConfigurations.NAME installs, null when it installs none
#   withSetting         the same file for fcaddet with one git setting added, git-checks-test.marker
#   nixSettings         the ~/.config/nix/nix.conf of fcaddet with the module for the NixOS machine, homeModules.fcaddetNixOS,
#                       null when it installs none. home-manager's own NixOS module gives it the nix of the system; here
#                       it is the one of nixpkgs
#   git                 the git that fcaddet installs, null when it installs none
#   checks              the package of the hooks that fcaddet declares, null when it declares none
#   gitleaks, rules     the gitleaks that this package runs, and the configuration it gives it, null without it
#   broken.VARIANT      config.fcaddet with a package where one tool is a stand-in. Each passes the work on to the real
#                       tool and spoils what is said here. gitleaks ends with its real status where no other is named:
#                         missing        there is no gitleaks
#                         errorStatus    gitleaks writes an error line and ends with status 1
#                         otherStatus    it ends with status 3, with no error line
#                         errorLine      it writes an error line
#                         ownLine        it writes the error line that it adds after those of git, and none of git
#                         fatalLine      it writes a fatal line
#                         noReport       it ends with the status for findings and gives no report
#                         emptyReport    it ends with that status and its report names no finding
#                         cutReport      its report cannot be read
#                         silentFinding  it ends with status 0 and its report names a finding
#                         nameRule       it ends with the status for findings and its report names a rule that gives no
#                                        line, for the first file
#                         skippedFile    it says that it read fewer bytes
#                         skippedTogether  the same, but only when it is given more than one file
#                         unreadable     the same, for a folder where a text holds the word unreadable
#                         largeFolder    it reports an error when it is given a folder of more than 40 MB
#                         noCount        it does not say how much it read
#                         sawNothing     for a history, it says that it read nothing, 0 commits, and found nothing
#                         git            one call of git ends with status 128 after its work: the one whose number is
#                                        in CHECKS_TEST_FAIL; the file CHECKS_TEST_CALLS gets the name of the
#                                        command, one line for each call
#                         emptyPatch     git diff prints nothing
#                         doublePatch    git diff prints its patch twice
#                         cutContent     git cat-file gives its first answer without the last 5 bytes, and ends
#                         oddMode        git diff-index gives each file a mode that git does not use
#                         hiddenLines    git log leaves each added line "hidden" out of its patches, also for gitleaks, but
#                                        not out of their number
#                         noNames        git log leaves the names of the two contents out of its patches
#                         cutLog         git log stops 20 bytes before its end for gitleaks, with status 128
#                         emptyLog       git log prints nothing, but for gitleaks
#                         systemFile     git acts as if /etc/gitattributes, which only root can write, took every file
#                                        for a binary one; not when GIT_ATTR_NOSYSTEM tells it to read none
#                         otherNames     git rev-list gives more than the names of the commits
#                         otherFiles     git log --raw gives its answer without the last byte
#                         noPython       there is no Python for the program
#                         noNixfmt, noCommitted, noConvco
#                                        there is no such tool
#                         nixfmtStatus, committedStatus, convcoStatus
#                                        the tool ends with status 3 after its work
#                         nixfmtKilled, convcoKilled, gitleaksKilled
#                                        the tool is killed, as when no memory is left
#                         gitKilled      git is killed at git diff-index and git rev-list
#                         gitStuck       git hash-object ends with status 128, and what COULD NOT RUN then asks of git
#                                        takes 20 seconds
#                         gitUsage       git diff-index and git rev-list do not know an option, as after an update
#                         nixfmtText     nixfmt prints one line more, for a file that is not formatted too
#                         committedRefuses, convcoRefuses
#                                        the tool ends with status 1, whatever the message
#                         committedReason, convcoReason
#                                        the tool gives another reason than those it has, for a message that it refuses
#   badDefaults.CASE    that configuration built from defaults it must refuse: noList and emptyList, where the list of
#                       names never read is not in its place or is empty; sameName, where a default rule has the name of
#                       one of ours; missesToken, where the rule for the token the build plants skips two of its files;
#                       noKeyRule and otherKeyPattern, where gitleaks' rule private-key is not there, or has another
#                       pattern than the one that the build replaces
#   badPackage.CASE     the package of the hooks, with a part that its build must refuse. A configuration with one key under
#                       another name: committedKey and convcoKey; without one of the types: committedType and
#                       convcoType; or that is no configuration: committedText and convcoText. A tool that says a fault in other words: nixfmtWords, committedWords and convcoWords
#   plants.PLANT        the activation package of fcaddet with a git the module must refuse: oldGit and noGit
#   all                 what the tests build before they start, beside what must not build
#   index               what the tests read: the paths of the above, and the files each configuration declares in HOME
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${builtins.currentSystem};
  inherit (pkgs) lib;
  homes = { inherit (dothome.homeConfigurations) fcaddet f_caddet; };
  gitConfigOf = home: home.config.xdg.configFile."git/config".source or null;
  fcaddetWith = module: homes.fcaddet.extendModules { modules = [ module ]; };

  config = lib.mapAttrs (_: gitConfigOf) homes;
  withSetting = gitConfigOf (fcaddetWith {
    programs.git.settings.git-checks-test.marker = "read";
  });
  nixSettings =
    let
      home = homes.fcaddet.extendModules {
        modules = [
          dothome.homeModules.fcaddetNixOS
          { nix.package = pkgs.nix; }
        ];
      };
    in
    home.config.xdg.configFile."nix/nix.conf".source or null;
  git =
    if homes.fcaddet.config.programs.git.enable then
      homes.fcaddet.config.programs.git.package
    else
      null;

  checks = homes.fcaddet.config.fcaddet.gitChecks.package or null;
  gitleaks = if checks == null then null else checks.gitleaks;
  rules = if checks == null then null else checks.rules;
  broken =
    let
      with_ =
        variant: args:
        pkgs.runCommand "gitconfig-${variant}" { } ''
          substitute ${config.fcaddet} $out --replace-fail ${checks} ${
            checks.override (
              _:
              {
                inherit rules;
                inherit (checks) convcoRules committedRules;
                probes = false;
              }
              // args
            )
          }
        '';
      tools = lib.makeBinPath [
        pkgs.coreutils
        pkgs.gnugrep
        pkgs.gnused
      ];
      # What each stand-in runs after the real gitleaks, whose status, report and lines are in $status, report and log.
      gitleaksThat =
        variant: body:
        with_ variant {
          gitleaks = pkgs.writeShellScriptBin "gitleaks" ''
            PATH=${tools}:$PATH
            folder=$(mktemp -d -p .)
            status=0
            ${lib.getExe gitleaks} "$@" >"$folder/report" 2>"$folder/log" || status=$?
            ${body}
            cat "$folder/log" >&2
            cat "$folder/report"
            rm -r "$folder"
            exit "$status"
          '';
        };
      # A stand-in of nixfmt, committed or convco. body: what it does after the real one, whose status is in $status, and
      # whose text is in $text.
      toolThat =
        name: body:
        pkgs.writeShellScriptBin name ''
          status=0
          text=$(${lib.getExe pkgs.${name}} "$@" 2>&1) || status=$?
          ${body}
          if [ -n "$text" ]; then printf '%s\n' "$text"; fi
          exit "$status"
        '';
      none = pkgs.runCommand "no-such-tool" { } "mkdir $out";
      # What each stand-in of git does before it becomes the real git, $real.
      gitThat =
        variant: body:
        with_ variant {
          git = pkgs.writeShellScriptBin "git" ''
            PATH=${tools}
            real=${lib.getExe git}
            ${body}
            exec "$real" "$@"
          '';
        };
    in
    {
      missing = with_ "missing" { gitleaks = none; };
    }
    // lib.mapAttrs with_ {
      # The build still has one.
      noPython.python3 = pkgs.python3 // {
        interpreter = "${none}/bin/python3";
      };
      noNixfmt.nixfmt = none;
      noCommitted.committed = none;
      noConvco.convco = none;
      nixfmtStatus.nixfmt = toolThat "nixfmt" "status=3";
      nixfmtText.nixfmt = toolThat "nixfmt" ''text="staged.nix: not formatted"$'\n'"planted"; status=1'';
      committedStatus.committed = toolThat "committed" "status=3";
      convcoStatus.convco = toolThat "convco" "status=3";
      nixfmtKilled.nixfmt = toolThat "nixfmt" "kill -9 $$";
      convcoKilled.convco = toolThat "convco" "kill -9 $$";
      committedRefuses.committed = toolThat "committed" "status=1";
      convcoRefuses.convco = toolThat "convco" "status=1";
      committedReason.committed = toolThat "committed" ''if [ "$status" = 1 ]; then text="{}"; fi'';
      convcoReason.convco = toolThat "convco" ''if [ "$status" = 1 ]; then text="FAIL  -  planted"; fi'';
    }
    // lib.mapAttrs gitThat {
      git = ''
        echo "$1" >>"$CHECKS_TEST_CALLS"
        count=$(wc -l <"$CHECKS_TEST_CALLS")
        status=0
        "$real" "$@" || status=$?
        if [ "$count" = "$CHECKS_TEST_FAIL" ]; then exit 128; fi
        exit "$status"
      '';
      emptyPatch = ''if [ "$1" = diff ]; then "$real" "$@" >/dev/null; exit; fi'';
      doublePatch = ''if [ "$1" = diff ]; then "$real" "$@"; fi'';
      cutContent = ''
        if [ "$1" = cat-file ]; then
          # Not without end, when the check ends the name with something else.
          IFS= read -r -t 10 -d "" name
          printf '%s\0' "$name" | "$real" "$@" | head -c -5
          exit 0
        fi
      '';
      gitKilled = ''if [ "$1" = diff-index ] || [ "$1" = rev-list ]; then kill -9 $$; fi'';
      gitUsage = ''if [ "$1" = diff-index ] || [ "$1" = rev-list ]; then exit 129; fi'';
      gitStuck = ''
        case "$*" in
          hash-object*) exit 128 ;;
          config* | *MERGE_HEAD | *CHERRY_PICK_HEAD | *REVERT_HEAD) exec sleep 20 ;;
        esac
      '';
      oddMode = ''if [ "$1" = diff-index ]; then "$real" "$@" | sed -z 's/ 100644 / 100600 /'; exit 0; fi'';
      # gitleaks calls git -C.
      hiddenLines = ''
        if [ "$1" = -C ] || [ "$1" = log ]; then "$real" "$@" | sed '/^[+>]hidden$/d'; exit 0; fi
      '';
      noNames = ''
        case " $* " in *" --patch "*) "$real" "$@" | sed '/^index /d'; exit 0 ;; esac
      '';
      cutLog = ''if [ "$1" = -C ]; then "$real" "$@" | head -c -20; exit 128; fi'';
      emptyLog = ''if [ "$1" = log ]; then "$real" "$@" >/dev/null; exit; fi'';
      systemFile = ''
        if [ "$GIT_ATTR_NOSYSTEM" != 1 ]; then
          set -- -c core.attributesFile=${pkgs.writeText "attributes" "* -diff\n"} "$@"
        fi
      '';
      otherNames = ''if [ "$1" = rev-list ]; then "$real" "$@" | sed 's/^/commit /'; exit 0; fi'';
      otherFiles = ''
        case " $* " in *" --raw "*) "$real" "$@" | head -c -1; exit 0 ;; esac
      '';
    }
    // lib.mapAttrs gitleaksThat {
      errorStatus = ''echo "8:00PM ERR planted" >>"$folder/log"; status=1'';
      otherStatus = "status=3";
      gitleaksKilled = "rm -r $folder; kill -9 $$";
      errorLine = ''echo "8:00PM ERR planted" >>"$folder/log"'';
      ownLine = ''echo '8:00PM ERR error="stderr is not empty"' >>"$folder/log"'';
      fatalLine = ''echo "8:00PM FTL planted" >>"$folder/log"'';
      noReport = ''echo -n >"$folder/report"; status=42'';
      emptyReport = ''echo "[]" >"$folder/report"; status=42'';
      cutReport = ''echo "[" >"$folder/report"'';
      silentFinding = ''
        echo '[{"RuleID": "planted", "File": "scan/0/planted", "StartLine": 2, "EndLine": 2}]' >"$folder/report"
        status=0
      '';
      nameRule = ''
        echo '[{"RuleID": "planted", "File": "scan/0/planted", "StartLine": 0, "EndLine": 0}]' >"$folder/report"
        status=42
      '';
      skippedTogether = ''
        if [ -e scan/1 ]; then sed -i 's/scanned ~[0-9]*/scanned ~1/' "$folder/log"; fi
      '';
      skippedFile = ''sed -i 's/scanned ~[0-9]*/scanned ~1/' "$folder/log"'';
      unreadable = ''
        if [ "$1" = dir ] && grep -rqF unreadable scan; then sed -i 's/scanned ~[0-9]*/scanned ~1/' "$folder/log"; fi
      '';
      largeFolder = ''
        if [ "$1" = dir ] && [ "$(du -sb scan | cut -f 1)" -gt 40000000 ]; then echo "8:00PM ERR planted" >>"$folder/log"; fi
      '';
      noCount = ''sed -i /scanned/d "$folder/log"'';
      sawNothing = ''
        if [ "$1" = git ]; then
          sed -i 's/ [0-9]* commits scanned/ 0 commits scanned/; s/scanned ~.* bytes ([^)]*)/scanned ~0 bytes (0)/' "$folder/log"
          echo "[]" >"$folder/report"
          status=0
        fi
      '';
    };

  defaults = "${pkgs.gitleaks.src}/config/gitleaks.toml";
  configure = pkgs.callPackage (/. + "${repo}/git-checks/gitleaks-config.nix");
  nameOfOurs = (builtins.head (lib.importTOML (/. + "${repo}/git-checks/rules.toml")).rules).id;
  badDefaults = {
    noList = configure {
      defaults = pkgs.runCommand "gitleaks-defaults-without-the-list" { } ''
        substitute ${defaults} $out --replace-fail '[allowlist]' '[[allowlists]]'
      '';
    };
    emptyList = configure {
      # The names are the lines between "[allowlist]" and the first bracket that closes a list.
      defaults = pkgs.runCommand "gitleaks-defaults-with-an-empty-list" { } ''
        sed '/^\[allowlist\]$/,/^\]$/ { /^    /d }' ${defaults} >$out
      '';
    };
    missesToken = configure {
      # The rule github-pat allows one file name already, which is replaced here.
      defaults = pkgs.runCommand "gitleaks-defaults-that-skip-a-token" { } ''
        sed '/^id = "github-pat"$/,/^\[\[rules\]\]$/ s,.*README.*,"svg$"\, "node_modules"\,,' ${defaults} >$out
      '';
    };
    noKeyRule = configure {
      defaults = pkgs.runCommand "gitleaks-defaults-without-private-key" { } ''
        sed 's/^id = "private-key"$/id = "private-key-gone"/' ${defaults} >$out
        grep -q '^id = "private-key-gone"$' $out
      '';
    };
    otherKeyPattern = configure {
      defaults = pkgs.runCommand "gitleaks-defaults-with-another-key-pattern" { } ''
        sed '/^id = "private-key"$/,/^keywords/ s/{64,}?/{65,}?/' ${defaults} >$out
        grep -qF '{65,}?' $out
      '';
    };
    sameName = configure {
      defaults = pkgs.runCommand "gitleaks-defaults-with-a-name-of-ours" { } ''
        cp --no-preserve=mode ${defaults} $out
        printf '\n[[rules]]\nid = "${nameOfOurs}"\nregex = "planted"\n' >>$out
      '';
    };
  };

  badPackage =
    let
      changed =
        file: sed:
        pkgs.runCommand (baseNameOf file) { } ''
          sed ${lib.escapeShellArg sed} ${file} >$out
          if cmp -s ${file} $out; then echo "the plant changes nothing" >&2; exit 1; fi
        '';
      committedToml = /. + "${repo}/git-checks/committed.toml";
      convcoYaml = /. + "${repo}/git-checks/convco.yaml";
      # This tool, with the first of these words in place of the second in all that it prints.
      saying =
        name: new: old:
        pkgs.writeShellScriptBin name ''
          status=0
          text=$(${lib.getExe pkgs.${name}} "$@" 2>&1) || status=$?
          if [ -n "$text" ]; then printf '%s\n' "''${text//${old}/${new}}"; fi
          exit "$status"
        '';
    in
    lib.mapAttrs (_: checks.override or (_: null)) {
      committedKey.committedConfig = changed committedToml "s/^subject_length/subject_size/";
      committedType.committedConfig = changed committedToml "/\"perf\"/d";
      committedText.committedConfig = changed committedToml "1s/^/{/";
      convcoKey.convcoConfig = changed convcoYaml "s/^types:/kinds:/";
      convcoType.convcoConfig = changed convcoYaml "/type: perf,/d";
      convcoText.convcoConfig = changed convcoYaml "1s/^/{/";
      nixfmtWords.nixfmt = saying "nixfmt" "unformatted" "not formatted";
      committedWords.committed = saying "committed" "type_not_allowed" "disallowed_commit_type";
      convcoWords.convco = saying "convco" "type that is wrong" "wrong type";
    };

  plants = {
    # Only the version is changed, so that nothing is compiled when the module fails to refuse it.
    oldGit =
      (fcaddetWith {
        programs.git.package = pkgs.git // {
          version = "2.53.0";
        };
      }).activationPackage;
    noGit = (fcaddetWith { programs.git.package = null; }).activationPackage;
  };
in
{
  inherit
    config
    withSetting
    git
    checks
    gitleaks
    rules
    badDefaults
    badPackage
    broken
    plants
    ;
  all = lib.filter (x: x != null) (
    lib.attrValues config
    ++ [
      withSetting
      nixSettings
      git
      gitleaks
      rules
      pkgs.bash
      pkgs.bashNonInteractive
    ]
    ++ lib.optionals (checks != null) (lib.attrValues broken)
    # Its source, for the examples of keys (keyExamples): a gitleaks from the binary cache does not bring it.
    ++ lib.optional (gitleaks != null) gitleaks.src
  );
  index =
    let
      pathOf = x: if x == null then null else "${x}";
    in
    {
      config = lib.mapAttrs (_: pathOf) config;
      withSetting = pathOf withSetting;
      nixSettings = pathOf nixSettings;
      git = if git == null then null else lib.getExe git;
      gitleaks = if gitleaks == null then null else lib.getExe gitleaks;
      rules = pathOf rules;
      broken = if checks == null then null else lib.mapAttrs (_: pathOf) broken;
      bash = "${pkgs.bash}/bin";
      # gitleaks' own test of its rule private-key, with the texts it takes for a key and not.
      keyExamples =
        if gitleaks == null then null else "${gitleaks.src}/cmd/generate/config/rules/privatekey.go";
      # The bash of a development shell of nixpkgs, which has no compgen.
      bashNonInteractive = "${pkgs.bashNonInteractive}/bin";
      inHome = lib.mapAttrs (
        _: home: map (file: file.target) (lib.attrValues home.config.home.file)
      ) homes;
    };
}
