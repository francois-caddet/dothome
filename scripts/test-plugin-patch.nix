# The test set of scripts/test-plugin-patch.sh. It reads dothome's lock from the working tree (no ?rev=), so phase 2
# runs it again on a new lock, and it patches through the same files as the module, claude-code/NAME.nix called with
# pkgs.callPackage, never through a copy of them.
#   spec.listed      the test's own list of the 13 files of the design's fact 17, never read from the patch
#   spec.plants      each planted defect: the copy, the listed file, and its line 1 once planted (null: removed)
#   real.NAME        the copy NAME patched from the locked upstream
#   plants.PLANT     that upstream with the defect planted
#   patched.PLANT    the plant patched by its copy's file, which must refuse to build it
#   empty            claude-code/line1-patch.nix given an empty list of files, which it must refuse at evaluation; the
#                    test reads only its name, so nothing is built
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${builtins.currentSystem};
  inherit (pkgs) lib;
  official = dothome.inputs.claude-plugins-official;
  upstream = {
    ralph-loop = "${official}/plugins/ralph-loop";
    plugin-dev = "${official}/plugins/plugin-dev";
    huggingface-skills = "${dothome.inputs.huggingface-skills}";
  };
  listed = {
    ralph-loop = [
      "hooks/stop-hook.sh"
      "scripts/setup-ralph-loop.sh"
    ];
    plugin-dev = map (f: "skills/${f}") [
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
    huggingface-skills = [ "skills/hugging-face-tool-builder/references/find_models_by_paper.sh" ];
  };
  hfFile = builtins.head listed.huggingface-skills;
  plantSpecs = {
    # Task 7's five, on ralph-loop.
    ralph-loop-stop-hook-env = { copy = "ralph-loop"; file = "hooks/stop-hook.sh"; line1 = "#!/usr/bin/env bash"; };
    ralph-loop-setup-sh = { copy = "ralph-loop"; file = "scripts/setup-ralph-loop.sh"; line1 = "#!/bin/sh"; };
    ralph-loop-stop-hook-crlf = { copy = "ralph-loop"; file = "hooks/stop-hook.sh"; line1 = "#!/bin/bash\r"; };
    ralph-loop-setup-missing = { copy = "ralph-loop"; file = "scripts/setup-ralph-loop.sh"; line1 = null; };
    ralph-loop-stop-hook-missing = { copy = "ralph-loop"; file = "hooks/stop-hook.sh"; line1 = null; };
    # plugin-dev: three listed files, from its three skill folders.
    plugin-dev-missing = { copy = "plugin-dev"; file = "skills/plugin-settings/scripts/validate-settings.sh"; line1 = null; };
    plugin-dev-sh = { copy = "plugin-dev"; file = "skills/hook-development/scripts/test-hook.sh"; line1 = "#!/bin/sh"; };
    plugin-dev-crlf = { copy = "plugin-dev"; file = "skills/agent-development/scripts/validate-agent.sh"; line1 = "#!/bin/bash\r"; };
    # huggingface-skills: its one file.
    huggingface-skills-missing = { copy = "huggingface-skills"; file = hfFile; line1 = null; };
    huggingface-skills-env = { copy = "huggingface-skills"; file = hfFile; line1 = "#!/usr/bin/env bash"; };
    huggingface-skills-crlf = { copy = "huggingface-skills"; file = hfFile; line1 = "#!/bin/bash\r"; };
  };
  plant =
    name: s:
    pkgs.runCommand "plugin-patch-plant-${name}" { } (
      ''
        cp -r "${upstream.${s.copy}}" "$out"
        chmod -R u+w "$out"
      ''
      + (
        if s.line1 == null then
          ''
            rm "$out/${s.file}"
          ''
        else
          ''
            { printf '%s\n' ${lib.escapeShellArg s.line1}; tail -n +2 "${upstream.${s.copy}}/${s.file}"; } > "$out/${s.file}"
          ''
      )
    );
  patch = copy: src: pkgs.callPackage (/. + "${repo}/claude-code/${copy}.nix") { inherit src; };
  plants = lib.mapAttrs plant plantSpecs;
  # Called as the copies' files call it, with an empty list.
  empty = import (/. + "${repo}/claude-code/line1-patch.nix") { inherit (pkgs) runCommand lib; } {
    name = "planted-empty";
    src = upstream.ralph-loop;
    files = [ ];
  };
in
{
  spec = {
    inherit upstream listed;
    plants = plantSpecs;
  };
  inherit plants empty;
  real = lib.mapAttrs patch upstream;
  patched = lib.mapAttrs (name: s: patch s.copy plants.${name}) plantSpecs;
}
