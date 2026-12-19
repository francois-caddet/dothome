# Git checks: git itself refuses a commit or a push that holds a secret
# (docs/superpowers/specs/2026-12-19-git-checks-design.md).
# This is the base: the git that the checks need, installed by home-manager with its ~/.config/git/config. Git reads that
# file and ~/.gitconfig, which stays the user's own, as does ~/.config/git/ignore: so programs.git.ignores stays unset
# here. So does programs.git.hooks: it sets core.hooksPath for every repository, and git then no longer runs the hooks in
# a repository's own .git/hooks.
# Tested by scripts/test-git-checks-install.sh. The configuration of gitleaks, the tool that looks for secrets, is in
# git-checks/, tested by scripts/test-git-checks-rules.sh.
{ config, lib, ... }:
let
  inherit (config.programs.git) package;
in
{
  programs.git.enable = true;
  assertions = [
    {
      assertion = package != null && lib.versionAtLeast (lib.getVersion package) "2.54";
      message =
        "git-checks.nix needs git 2.54 or later, and programs.git.package is "
        + (if package == null then "null" else "git ${lib.getVersion package}")
        + ". An older git ignores the hooks of its configuration and says nothing, so nothing would be checked.";
    }
  ];
}
