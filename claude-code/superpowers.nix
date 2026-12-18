# superpowers' SessionStart hook runs hooks/run-hook.cmd, which runs hooks/session-start. At the revision locked on
# 2026-12-18, line 1 of hooks/session-start is #!/bin/sh, a program by its absolute path, which decision 8 does not
# allow (design, decision 8; the user's decisions of 2026-12-18). This copy rewrites it to #!/usr/bin/env sh through
# claude-code/line1-patch.nix, which describes the patch and its guard. Tested by scripts/test-plugin-patch.sh.
{
  runCommand,
  lib,
  src,
}:
import ./line1-patch.nix { inherit runCommand lib; } {
  name = "superpowers";
  inherit src;
  files = {
    "hooks/session-start" = "#!/bin/sh";
  };
}
