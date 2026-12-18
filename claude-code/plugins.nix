# The plugins dothome declares, as sources before decision 8's check. claude-code.nix runs each through the check
# (claude-code/check-plugin-programs.nix), and so does the check's test, scripts/test-plugin-programs.nix: both read
# this file, so the test builds what the module declares, not a copy of it.
# The 14 from upstream, each pinned by flake.lock:
# - 9 Anthropic plugins as they are: plugins/NAME of the claude-plugins-official input;
# - security-guidance (plugins/security-guidance), patched (claude-code/security-guidance.nix; design decision 12);
# - huggingface-skills: the root of its input;
# - superpowers (the root of its input): a copy with line 1 of hooks/session-start rewritten from #!/bin/sh to
#   #!/usr/bin/env sh (claude-code/superpowers.nix; the user's decisions of 2026-12-18);
# - ralph-loop and plugin-dev (plugins/NAME): copies with line 1 of
#   their #!/bin/bash files rewritten (claude-code/NAME.nix; design, decision 8 and fact 17).
# And dothome's own plugin-guard (claude-code/plugin-guard.nix; the user's decisions of 2026-12-16), whose SessionStart
# hook warns when Claude Code lists a plugin outside decision 8's check: it is given the names of every plugin of this
# file, its own included.
# Each attribute name is the plugin's manifest name (why: claude-code.nix).
{ pkgs, inputs }:
let
  official = inputs.claude-plugins-official;
  # The Claude Code that claude-code.nix installs, as its programs.claude-code.package gives it.
  package = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
  asIs = [
    "code-review"
    "code-simplifier"
    "commit-commands"
    "claude-md-management"
    "pr-review-toolkit"
    "skill-creator"
    "claude-code-setup"
    "explanatory-output-style"
    "hookify"
  ];
  upstream =
    pkgs.lib.genAttrs asIs (name: "${official}/plugins/${name}")
    // {
      superpowers = pkgs.callPackage ./superpowers.nix { src = "${inputs.superpowers}"; };
      ralph-loop = pkgs.callPackage ./ralph-loop.nix { src = "${official}/plugins/ralph-loop"; };
      # Patched for dothome (design decision 12): hooks under a Nix Python with claude-agent-sdk, no end-of-turn
      # review, findings reported to the user and never fixed unasked; the prompt hook as the user chose (phase 2).
      security-guidance = pkgs.callPackage ./security-guidance.nix {
        src = "${official}/plugins/security-guidance";
        hookPython = pkgs.python3.withPackages (ps: [ ps.claude-agent-sdk ]);
        claude = "${package}/bin/claude";
        promptHook = 5;
      };
      plugin-dev = pkgs.callPackage ./plugin-dev.nix { src = "${official}/plugins/plugin-dev"; };
      huggingface-skills = "${inputs.huggingface-skills}";
    };
in
upstream
// {
  plugin-guard = pkgs.callPackage ./plugin-guard.nix {
    src = ./plugin-guard;
    names = builtins.attrNames upstream ++ [ "plugin-guard" ];
    claude = "${package}/bin/claude";
  };
}
