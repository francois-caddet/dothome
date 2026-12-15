# ralph-loop runs its two scripts by their path, and both start with #!/bin/bash, which NixOS does not have (/bin holds
# only sh). This copy rewrites line 1 of each to #!/usr/bin/env bash through claude-code/line1-patch.nix, and changes
# nothing else. Its guard refuses to build when a script is missing or its line 1 is anything but exactly #!/bin/bash,
# so an upstream change cannot leave a listed file silently unpatched; a new file that breaks decision 8 is caught by
# decision 8's check, not by this guard (design, decision 8). Tested by scripts/test-plugin-patch.sh.
{
  runCommand,
  lib,
  src,
}:
import ./line1-patch.nix { inherit runCommand lib; } {
  name = "ralph-loop";
  inherit src;
  files = [
    "hooks/stop-hook.sh"
    "scripts/setup-ralph-loop.sh"
  ];
}
