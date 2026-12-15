# huggingface-skills has one #!/bin/bash file, a reference script of its hugging-face-tool-builder skill, not
# executable upstream and left so. NixOS has no /bin/bash (/bin holds only sh). This copy rewrites its line 1 to
# #!/usr/bin/env bash through claude-code/line1-patch.nix, and changes nothing else. Its guard refuses to build when the
# file is missing or its line 1 is anything but exactly #!/bin/bash, so an upstream change cannot leave it silently
# unpatched; a new file that breaks decision 8 is caught by decision 8's check, not by this guard (design, decision 8
# and fact 17). Tested by scripts/test-plugin-patch.sh.
{
  runCommand,
  lib,
  src,
}:
import ./line1-patch.nix { inherit runCommand lib; } {
  name = "huggingface-skills";
  inherit src;
  files = [ "skills/hugging-face-tool-builder/references/find_models_by_paper.sh" ];
}
