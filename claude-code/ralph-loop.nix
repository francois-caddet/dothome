# ralph-loop runs its two scripts by their path, and both start with #!/bin/bash, which NixOS does not have (/bin holds
# only sh): its Stop hook runs hooks/stop-hook.sh, and its /ralph-loop command runs scripts/setup-ralph-loop.sh (design,
# decision 8). This copy rewrites line 1 of each through claude-code/line1-patch.nix, which describes the patch and its
# guard. Tested by scripts/test-plugin-patch.sh.
{
  runCommand,
  lib,
  src,
}:
import ./line1-patch.nix { inherit runCommand lib; } {
  name = "ralph-loop";
  inherit src;
  files = lib.genAttrs [
    "hooks/stop-hook.sh"
    "scripts/setup-ralph-loop.sh"
  ] (_: "#!/bin/bash");
}
