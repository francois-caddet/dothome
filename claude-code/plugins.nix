# The 14 plugins dothome declares, as sources before decision 8's check, each pinned by flake.lock. claude-code.nix
# runs each through the check (claude-code/check-plugin-programs.nix), and so does the check's test,
# scripts/test-plugin-programs.nix: both read this file, so the test builds what the module declares, not a copy of it.
# - 10 Anthropic plugins as they are: plugins/NAME of the claude-plugins-official input;
# - superpowers: the root of its input;
# - ralph-loop and plugin-dev (plugins/NAME), and huggingface-skills (the root of its input): copies with line 1 of
#   their #!/bin/bash files rewritten (claude-code/NAME.nix; design, decision 8 and fact 17).
# Each attribute name is the plugin's manifest name (why: claude-code.nix).
{ pkgs, inputs }:
let
  official = inputs.claude-plugins-official;
  asIs = [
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
pkgs.lib.genAttrs asIs (name: "${official}/plugins/${name}")
// {
  superpowers = "${inputs.superpowers}";
  ralph-loop = pkgs.callPackage ./ralph-loop.nix { src = "${official}/plugins/ralph-loop"; };
  plugin-dev = pkgs.callPackage ./plugin-dev.nix { src = "${official}/plugins/plugin-dev"; };
  huggingface-skills = pkgs.callPackage ./huggingface-skills.nix {
    src = "${inputs.huggingface-skills}";
  };
}
