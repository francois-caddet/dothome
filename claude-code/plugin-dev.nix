# plugin-dev's skills have Claude Code run ten scripts by their path, each starting with #!/bin/bash, which NixOS does
# not have (/bin holds only sh). This copy rewrites line 1 of each to #!/usr/bin/env bash through
# claude-code/line1-patch.nix, and changes nothing else. Its guard refuses to build when a script is missing or its
# line 1 is anything but exactly #!/bin/bash, so an upstream change cannot leave a listed file silently unpatched; a new
# file that breaks decision 8 is caught by decision 8's check, not by this guard (design, decision 8 and fact 17).
# Tested by scripts/test-plugin-patch.sh.
{
  runCommand,
  lib,
  src,
}:
import ./line1-patch.nix { inherit runCommand lib; } {
  name = "plugin-dev";
  inherit src;
  files = map (f: "skills/${f}") [
    "agent-development/scripts/validate-agent.sh"
    "hook-development/examples/load-context.sh"
    "hook-development/examples/validate-bash.sh"
    "hook-development/examples/validate-write.sh"
    "hook-development/scripts/hook-linter.sh"
    "hook-development/scripts/test-hook.sh"
    "hook-development/scripts/validate-hook-schema.sh"
    "plugin-settings/examples/read-settings-hook.sh"
    "plugin-settings/scripts/parse-frontmatter.sh"
    "plugin-settings/scripts/validate-settings.sh"
  ];
}
