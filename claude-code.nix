# Claude Code and its plugins, each pinned by flake.lock: `nix flake update <input>` moves one deliberately.
# Design: docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md.
# flake.nix passes its inputs here through flake-parts' importApply, which also names this file as the place of its
# definitions; so this module carries them wherever homeModules.fcaddet is imported (the standalone configurations and
# the NixOS system alike).
# Every plugin reaches home-manager through decision 8's check (claude-code/check-plugin-programs.nix): its build fails
# when the check finds a program started by an absolute path (other than through /usr/bin/env), or something it cannot
# read yet; what it does not see is under "Known limits" in claude-code/check-plugin-programs.sh. The 14 sources are in
# claude-code/plugins.nix, which the check's test reads too.
{ inputs }:
{ lib, pkgs, ... }:
let
  # The plugin's tree through decision 8's check, named claude-plugin-NAME.
  checked = name: src: pkgs.callPackage ./claude-code/check-plugin-programs.nix { inherit name src; };
in
{
  programs.claude-code = {
    enable = true;
    package = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
    # Each attribute name equals the plugin's manifest name: Claude Code loads the folder home-manager links at
    # ~/.claude/skills/NAME as the plugin MANIFEST-NAME@skills-dir, so only equal names give the folder and the plugin
    # one name (design, facts 9 and 10).
    # No plugin beyond these 14, and no MCP server, LSP server or skill through programs.claude-code (home-manager links
    # those outside decision 8's check), is added before the check handles its known limits (the user's decision of
    # 2026-12-15; claude-code/check-plugin-programs.sh, "Known limits").
    plugins = lib.mapAttrs checked (import ./claude-code/plugins.nix { inherit pkgs inputs; });
  };
}
