# Claude Code and its plugins, each pinned by flake.lock: `nix flake update <input>` moves one deliberately.
# Design: docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md.
# flake.nix passes its inputs here, so this module carries them wherever homeModules.fcaddet is imported (the
# standalone configurations and the NixOS system alike).
# Every plugin reaches home-manager through decision 8's check (claude-code/check-plugin-programs.nix): its build fails
# when a file or command of the plugin starts a program by an absolute path, except through /usr/bin/env. ralph-loop,
# plugin-dev and huggingface-skills are first copied with line 1 of their #!/bin/bash files rewritten
# (claude-code/NAME.nix; design, fact 17).
{ inputs }:
{ lib, pkgs, ... }:
let
  official = inputs.claude-plugins-official;
  # The plugin's tree through decision 8's check, named claude-plugin-NAME.
  checked = name: src: pkgs.callPackage ./claude-code/check-plugin-programs.nix { inherit name src; };
  # Anthropic plugins as they are: plugins/NAME of the claude-plugins-official input.
  officialAsIs = [
    "code-review"
    "code-simplifier"
    "commit-commands"
    "security-guidance"
    "claude-md-management"
    "pr-review-toolkit"
    "skill-creator"
    "claude-code-setup"
    "explanatory-output-style"
    "hookify"
  ];
in
{
  programs.claude-code = {
    enable = true;
    package = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
    # Each attribute name equals the plugin's manifest name.
    # No plugin beyond these 14 is added before decision 8's check handles its known limits (the user's decision of
    # 2026-12-15; claude-code/check-plugin-programs.sh, "Known limits").
    plugins = lib.mapAttrs checked (
      lib.genAttrs officialAsIs (name: "${official}/plugins/${name}")
      // {
        superpowers = "${inputs.superpowers}";
        ralph-loop = pkgs.callPackage ./claude-code/ralph-loop.nix {
          src = "${official}/plugins/ralph-loop";
        };
        plugin-dev = pkgs.callPackage ./claude-code/plugin-dev.nix {
          src = "${official}/plugins/plugin-dev";
        };
        huggingface-skills = pkgs.callPackage ./claude-code/huggingface-skills.nix {
          src = "${inputs.huggingface-skills}";
        };
      }
    );
  };
}
