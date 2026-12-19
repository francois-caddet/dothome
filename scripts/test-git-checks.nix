# The test set of the tests of git-checks.nix (scripts/test-git-checks-*.sh, through scripts/lib/git-checks-test.sh). It
# reads dothome's working tree (no ?rev=), and the home configurations as flake.nix declares them, never a copy.
#   config.NAME         the ~/.config/git/config that homeConfigurations.NAME installs, null when it installs none
#   withSetting         the same file for fcaddet with one git setting added, git-checks-test.marker
#   git                 the git that fcaddet installs, null when it installs none
#   gitleaks, rules     gitleaks, and the configuration it is given
#   badDefaults.CASE    that configuration built from defaults it must refuse: noList and emptyList, where the list of
#                       names never read is not in its place or is empty; sameName, where a default rule has the name of
#                       one of ours; missesToken, where the rule for the token the build plants skips two of its files
#   plants.PLANT        the activation package of fcaddet with a git the module must refuse: oldGit and noGit
#   all                 what the tests build before they start, beside what must not build
#   index               what the tests read: the paths of the above, and the files each configuration declares in HOME
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${builtins.currentSystem};
  inherit (pkgs) lib gitleaks;
  homes = { inherit (dothome.homeConfigurations) fcaddet f_caddet; };
  gitConfigOf = home: home.config.xdg.configFile."git/config".source or null;
  fcaddetWith = module: homes.fcaddet.extendModules { modules = [ module ]; };

  config = lib.mapAttrs (_: gitConfigOf) homes;
  withSetting = gitConfigOf (fcaddetWith {
    programs.git.settings.git-checks-test.marker = "read";
  });
  git =
    if homes.fcaddet.config.programs.git.enable then
      homes.fcaddet.config.programs.git.package
    else
      null;

  defaults = "${gitleaks.src}/config/gitleaks.toml";
  configure = pkgs.callPackage (/. + "${repo}/git-checks/gitleaks-config.nix");
  rules = configure { };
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
    sameName = configure {
      defaults = pkgs.runCommand "gitleaks-defaults-with-a-name-of-ours" { } ''
        cp --no-preserve=mode ${defaults} $out
        printf '\n[[rules]]\nid = "${nameOfOurs}"\nregex = "planted"\n' >>$out
      '';
    };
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
    gitleaks
    rules
    badDefaults
    plants
    ;
  all = lib.filter (x: x != null) (
    lib.attrValues config
    ++ [
      withSetting
      git
      gitleaks
      rules
      pkgs.bash
    ]
  );
  index =
    let
      pathOf = x: if x == null then null else "${x}";
    in
    {
      config = lib.mapAttrs (_: pathOf) config;
      withSetting = pathOf withSetting;
      git = if git == null then null else lib.getExe git;
      gitleaks = lib.getExe gitleaks;
      rules = "${rules}";
      bash = "${pkgs.bash}/bin";
      inHome = lib.mapAttrs (
        _: home: map (file: file.target) (lib.attrValues home.config.home.file)
      ) homes;
    };
}
