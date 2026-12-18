# plugin-dev's skills have Claude Code run ten scripts by their path, each starting with #!/bin/bash, which NixOS does
# not have (/bin holds only sh): the ten listed below (design, decision 8 and fact 17). This copy rewrites line 1 of
# each through claude-code/line1-patch.nix, which describes the patch and its guard. Tested by
# scripts/test-plugin-patch.sh.
{
  runCommand,
  lib,
  src,
}:
import ./line1-patch.nix { inherit runCommand lib; } {
  name = "plugin-dev";
  inherit src;
  files = lib.genAttrs (map (f: "skills/${f}") [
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
  ]) (_: "#!/bin/bash");
}
