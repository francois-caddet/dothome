# huggingface-skills has one #!/bin/bash file, a reference script of its hugging-face-tool-builder skill, not
# executable upstream and left so; NixOS has no /bin/bash (/bin holds only sh) (design, decision 8 and fact 17). This
# copy rewrites its line 1 through claude-code/line1-patch.nix, which describes the patch and its guard. Tested by
# scripts/test-plugin-patch.sh.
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
