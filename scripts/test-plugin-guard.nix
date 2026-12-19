# The test set of scripts/test-plugin-guard.sh, the test of plugin-guard, dothome's own plugin, and of
# scripts/check-plugin-list.sh steady (the user's decisions of 2026-12-16). It reads dothome's working tree (no ?rev=),
# and it builds plugin-guard as homeConfigurations.fcaddet declares it, through claude-code.nix and decision 8's check,
# never a copy: each case is that value with arguments of plugin-guard's own derivation changed through callPackage's
# override: `claude`, a stand-in that prints the case's list (or fails, for the cases where the hook cannot check), and
# for three cases one more, `limit`, `names` or `jq`.
#   guard        plugin-guard as declared
#   cases.CASE   plugin-guard as declared, with the case's stand-in for claude (and a time limit of 1 s for `slow`, one
#                blank name for `blankNames`, a jq that fails for `jqFails`)
#   bash         the bash the test runs the hooks with: the test builds it with the rest, so that it is in the store
#                (nothing plugin-guard's builds need holds it)
#   index        what the test reads: the guard's names, claude and time limit, whether they are the configuration's,
#                whether plugin-guard refuses no names, the folder of that bash, the jq the hook runs, and for each case
#                its output, its stand-in, and what the hook and steady must say
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${builtins.currentSystem};
  inherit (pkgs) lib bash;
  cfg = dothome.homeConfigurations.fcaddet.config.programs.claude-code;
  # null while fcaddet declares no plugin-guard: the index then says so, and nothing else.
  guard = cfg.plugins.plugin-guard or null;
  names = guard.names;
  # A plugin dothome declares, other than plugin-guard, derived so that this file names none of them.
  first = builtins.head (lib.remove "plugin-guard" names);
  # plugin-guard as declared, with its own derivation's arguments changed.
  withArgs =
    args:
    guard.override (old: {
      src = old.src.override args;
    });
  stand-in =
    case: body:
    pkgs.writeShellScript "planted-claude-${case}" ''
      [ "$*" = "plugin list --json" ] || { echo "planted claude: unexpected arguments: $*" >&2; exit 9; }
      ${body}
    '';
  # The rows of a list, as Claude Code 2.1.337 prints them; the clean list holds one of each allowed kind.
  own = n: {
    id = "${n}@skills-dir";
    version = "1.0.0";
    scope = "user";
    enabled = true;
    installPath = "/planted/home/.claude/skills/${n}";
  };
  rust =
    scope: extra:
    {
      id = "rust-analyzer-lsp@claude-plugins-official";
      version = "1.0.0";
      inherit scope;
      enabled = true;
      installPath = "/planted/cache/rust-analyzer-lsp";
    }
    // extra;
  allowed = [
    (rust "user" { })
    (rust "project" { projectPath = "/planted/project-1"; })
    (rust "project" { projectPath = "/planted/project-2"; })
    (rust "local" { projectPath = "/planted/project-3"; })
    {
      id = "cc-plugin-you-should-know@builtin";
      version = "unknown";
      scope = "user";
      enabled = true;
    }
    {
      id = "anthropic-skills@synced";
      version = "1.0.0";
      scope = "synced";
      enabled = true;
      installPath = "/planted/synced";
    }
  ];
  clean = map own names ++ allowed;
  # The rows without the first plugin's own row.
  others = map own (lib.remove first names) ++ allowed;
  market = id: scope: enabled: {
    inherit id scope enabled;
    version = "1.0.0";
    installPath = "/planted/cache/x";
  };
  prefix = "plugin-guard: Claude Code lists a plugin outside dothome's decision 8 check, or one of dothome's plugins is not loaded: ";
  suffix = ". The same lines: dothome's scripts/check-plugin-list.sh steady.";
  # A case with a list: the lines of rows.jq it must give, sorted as rows.jq sorts them (by code point).
  listCase = rows: lines: {
    inherit rows;
    lines = lib.sort lib.lessThan lines;
    message =
      if lines == [ ] then
        null
      else
        prefix + lib.concatStringsSep "; " (lib.sort lib.lessThan lines) + suffix;
    steady = if lines == [ ] then "pass" else "fail";
  };
  cannot = "plugin-guard: could not run: ";
  noCheck = "; no plugin was checked";
  specs = {
    clean = listCase clean [ ];
    reinstalled = listCase (clean ++ [ (market "${first}@claude-plugins-official" "user" true) ]) [
      "${first}@claude-plugins-official (user scope): a marketplace plugin outside decision 8's check"
    ];
    # Listed in two projects: two rows, one line (rows.jq gives each line once).
    otherMarketplace =
      listCase
        (
          clean
          ++ [
            (market "planted@planted-marketplace" "project" false // { projectPath = "/planted/p"; })
            (market "planted@planted-marketplace" "project" false // { projectPath = "/planted/q"; })
          ]
        )
        [
          "planted@planted-marketplace (project scope): a marketplace plugin outside decision 8's check"
        ];
    rustElsewhere =
      listCase (clean ++ [ (market "rust-analyzer-lsp@planted-marketplace" "user" true) ])
        [
          "rust-analyzer-lsp@planted-marketplace (user scope): a marketplace plugin outside decision 8's check"
        ];
    hidden =
      listCase
        (
          others
          ++ [
            (
              own first
              // {
                enabled = false;
                errors = [ "Not loaded: planted" ];
              }
            )
          ]
        )
        [
          "${first}@skills-dir: not loaded"
        ];
    disabled = listCase (others ++ [ (own first // { enabled = false; }) ]) [
      "${first}@skills-dir: disabled"
    ];
    withError = listCase (others ++ [ (own first // { errors = [ "planted" ]; }) ]) [
      "${first}@skills-dir: enabled, with an error"
    ];
    missing = listCase (lib.filter (r: r.id != "plugin-guard@skills-dir") clean) [
      "plugin-guard@skills-dir: not listed"
    ];
    twice = listCase (clean ++ [ (own first) ]) [ "${first}@skills-dir: listed 2 times at user scope" ];
    projectCopy = listCase (clean ++ [ (own first // { scope = "project"; }) ]) [
      "${first}@skills-dir (project scope): a second copy of one of dothome's plugins"
    ];
    undeclared = listCase (clean ++ [ (own "planted") ]) [
      "planted@skills-dir (user scope): a skills-directory plugin dothome does not declare"
    ];
    inline =
      listCase
        (
          clean
          ++ [
            {
              id = "planted@inline";
              version = "1.0.0";
              scope = "session";
              enabled = true;
              installPath = "/planted";
            }
          ]
        )
        [
          "planted@inline (session scope): a plugin of --plugin-dir or --plugin-url"
        ];
    noSource =
      listCase
        (
          clean
          ++ [
            {
              id = "inline[planted]";
              version = "unknown";
              scope = "session";
              enabled = false;
              installPath = "";
              errors = [ "planted" ];
            }
          ]
        )
        [
          "inline[planted] (session scope): a row whose id names no source"
        ];
    # 2000 problems: a message of over 128 KiB, an argument jq could not start with. The hook gives its text to jq on
    # jq's input and prints it whole. The assert keeps the case at that size: below it, the index does not evaluate.
    manyRows =
      let
        ids = lib.genList (i: "planted-${toString i}@planted-marketplace") 2000;
        c = listCase (clean ++ map (id: market id "user" true) ids) (
          map (id: "${id} (user scope): a marketplace plugin outside decision 8's check") ids
        );
      in
      assert lib.assertMsg (
        builtins.stringLength c.message >= 131072
      ) "manyRows: its message is under 128 KiB";
      c;
    # Text a warning must not carry: an error, paths, a project and an MCP server of a listed plugin.
    leak =
      listCase
        (
          clean
          ++ [
            (
              market "planted@planted-marketplace" "project" true
              // {
                projectPath = "/PLANTED-SECRET/project";
                installPath = "/PLANTED-SECRET/install";
                errors = [ "PLANTED-SECRET in an error" ];
                mcpServers.PLANTED-SECRET = { };
              }
            )
          ]
        )
        [ "planted@planted-marketplace (project scope): a marketplace plugin outside decision 8's check" ];
    two =
      listCase
        (
          lib.filter (r: r.id != "plugin-guard@skills-dir") clean
          ++ [ (market "${first}@claude-plugins-official" "user" true) ]
        )
        [
          "${first}@claude-plugins-official (user scope): a marketplace plugin outside decision 8's check"
          "plugin-guard@skills-dir: not listed"
        ];
    # The cases where the hook cannot check; steady says COULD NOT RUN, except for `slow` (steady has no time limit).
    fails = {
      body = ''echo "PLANTED-SECRET on stderr" >&2; exit 3'';
      message =
        cannot
        + "`claude plugin list --json` ended with status 3 (124 or 137 when it took over ${toString guard.limit} s)"
        + noCheck;
      steady = "could-not-run";
    };
    empty = {
      body = "exit 0";
      message = cannot + "`claude plugin list --json` printed what it cannot read" + noCheck;
      steady = "could-not-run";
    };
    notJson = {
      body = ''echo "PLANTED-SECRET is not JSON"'';
      message = cannot + "`claude plugin list --json` printed what it cannot read" + noCheck;
      steady = "could-not-run";
    };
    notList = {
      body = ''echo '{"id": "PLANTED-SECRET@planted"}' '';
      message = cannot + "`claude plugin list --json` printed what it cannot read" + noCheck;
      steady = "could-not-run";
    };
    # Its stand-in ignores TERM, as Claude Code may, and prints the clean list after 5 s: only timeout's KILL, 1 s after
    # the limit of 1 s, ends it before that (status 137). A hook that does not give claude its own limit (a fixed 8 s,
    # or none) gets the clean list and prints nothing. 5 s lies between the KILL's 2 s, which a loaded machine may send
    # late, and plugin-guard's declared limit (8 s), which a hook that ignores its own limit gives claude. The assert
    # keeps it there: under a declared limit of 5 s or less, such a hook would end the stand-in itself, and with a
    # status the case cannot tell from a right hook's (measured with 3 s), so the case would stop catching it.
    slow =
      let
        limit = 1;
        sleep = 5;
      in
      assert lib.assertMsg (sleep > limit + 1 && sleep < guard.limit) (
        "slow: its stand-in sleeps ${toString sleep} s, which must be over ${toString (limit + 1)} s (its limit and "
        + "timeout's 1 s before the KILL) and under ${toString guard.limit} s (plugin-guard's limit)"
      );
      {
        body = "trap '' TERM; ${pkgs.coreutils}/bin/sleep ${toString sleep}; exec ${pkgs.coreutils}/bin/cat ${listFile "slow" clean}";
        inherit limit;
        message =
          cannot
          + "`claude plugin list --json` ended with status 137 (124 or 137 when it took over ${toString limit} s)"
          + noCheck;
        steady = null;
      };
    # One blank name, which passes the Nix assert (names != [ ]): the hook reads no name, says so, and runs no claude.
    blankNames = {
      names = [ "" ];
      rows = clean;
      message = cannot + "its list of dothome's plugins is missing or empty" + noCheck;
      steady = null;
    };
    # A jq that fails and writes nothing (the hook's stderr is checked apart): the rule fails, then say()'s own jq, and
    # its fallback must speak. Only this case's hook runs that jq; the rule's checks run the declared hook's.
    jqFails = {
      jq = pkgs.writeShellScriptBin "jq" "exit 9";
      rows = clean;
      message = "plugin-guard: it cannot write its warning";
      steady = null;
    };
  };
  # A list as a file, for a stand-in to print.
  listFile = case: rows: pkgs.writeText "planted-list-${case}.json" (builtins.toJSON rows);
  claudeOf =
    case: s:
    if s ? rows then
      stand-in case "exec ${pkgs.coreutils}/bin/cat ${listFile case s.rows}"
    else
      stand-in case s.body;
  # The arguments of plugin-guard's derivation a case may change beside claude.
  caseArgs = [
    "limit"
    "names"
    "jq"
  ];
  cases = lib.mapAttrs (
    case: s:
    withArgs ({ claude = "${claudeOf case s}"; } // lib.filterAttrs (k: _: lib.elem k caseArgs) s)
  ) specs;
in
{
  inherit guard cases bash;
  index =
    if guard == null then
      { hasGuard = false; }
    else
      {
        hasGuard = true;
        inherit names;
        inherit (guard) claude limit;
        # The guard runs the Claude Code the configuration installs, and knows every plugin it declares.
        claudeIsInstalled = guard.claude == "${cfg.finalPackage}/bin/claude";
        namesAreDeclared = lib.sort lib.lessThan names == builtins.attrNames cfg.plugins;
        # claude-code/plugin-guard.nix refuses an empty list of names: its assert stops the evaluation. With one name the
        # same evaluation must succeed (the control), or refusesNoNames would hold whatever the assert does.
        oneNameEvaluates = (builtins.tryEval (withArgs { names = [ "x" ]; }).drvPath).success;
        refusesNoNames = !(builtins.tryEval (withArgs { names = [ ]; }).drvPath).success;
        guardOut = "${guard}";
        bashFolder = "${bash}/bin";
        # The jq that claude-code/plugin-guard.nix writes into the hook (callPackage's jq). The test checks that the hook
        # names it, then runs the rule's checks with it.
        hookJq = "${pkgs.jq}/bin/jq";
        cases = lib.mapAttrs (case: s: {
          out = "${cases.${case}}";
          claude = "${claudeOf case s}";
          inherit (s) message steady;
          lines = s.lines or [ ];
        }) specs;
      };
}
