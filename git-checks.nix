# Git checks: git itself refuses a commit or a push that holds a secret
# (docs/superpowers/specs/2026-12-19-git-checks-design.md).
# It declares the hook dothome-secrets in git's own configuration, ~/.config/git/config, which home-manager installs with
# the git that the hook needs. Git runs it in every repository, beside the repository's own hooks, and it runs the
# program git-checks (git-checks/): at pre-commit on the staged files, at commit-msg on the message, and at pre-push on
# each commit that no branch known from a remote has. One name for all its events, so that one setting turns the whole
# check off in a repository:
#   git config hook.dothome-secrets.enabled false
# Git reads ~/.config/git/config and ~/.gitconfig, which stays the user's own, as does ~/.config/git/ignore: so
# programs.git.ignores stays unset here. So does programs.git.hooks: it sets core.hooksPath for every repository, and git
# then no longer runs the hooks in a repository's own .git/hooks.
# Tested by scripts/test-git-checks-install.sh, for what is installed, scripts/test-git-checks-commit.sh,
# scripts/test-git-checks-push.sh and scripts/test-git-checks-push-whole.sh, for what is refused, and
# scripts/test-git-checks-rules.sh, for the rules that gitleaks is given. scripts/replay-git-checks.sh reads the commits
# that exist, for false alarms.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.programs.git) package;
  cfg = config.fcaddet.gitChecks;
in
{
  options.fcaddet.gitChecks.package = lib.mkOption {
    type = lib.types.package;
    default = pkgs.callPackage ./git-checks/package.nix { git = package; };
    internal = true;
    description = "The program that the hooks run. An option so that the tests take it from here.";
  };

  config = {
    programs.git = {
      enable = true;
      # A hook must not have the name of a git event: git then stops with an error.
      settings.hook.dothome-secrets = {
        event = [
          "pre-commit"
          "commit-msg"
          "pre-push"
        ];
        command = "${lib.getExe cfg.package} secrets";
      };
    };
    assertions = [
      {
        assertion = package != null && lib.versionAtLeast (lib.getVersion package) "2.54";
        message =
          "git-checks.nix needs git 2.54 or later, and programs.git.package is "
          + (if package == null then "null" else "git ${lib.getVersion package}")
          + ". An older git ignores the hooks of its configuration and says nothing, so nothing would be checked.";
      }
    ];
  };
}
