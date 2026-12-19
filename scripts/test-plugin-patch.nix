# The test set of scripts/test-plugin-patch.sh. It reads dothome's lock from the working tree (no ?rev=), so phase 2
# runs it again on a new lock, and it patches through the same files as the module, claude-code/NAME.nix called with
# pkgs.callPackage, never through a copy of them.
#   spec.listed      the test's own list of the 13 files the copies patch, each with its expected line 1 (the design's
#                    decision 8, as amended on 2026-12-18), never read from the patch
#   spec.plants      each planted defect: the copy, the listed file, and its line 1 once planted (null: removed)
#   real.NAME        the copy NAME patched from the locked upstream
#   plants.PLANT     that upstream with the defect planted
#   patched.PLANT    the plant patched by its copy's file, which must refuse to build it
#   empty            claude-code/line1-patch.nix given an empty set of files, which it must refuse at evaluation; the
#                    test reads only its name, so nothing is built
#   otherForm        claude-code/line1-patch.nix given an expected line 1 that it does not rewrite (#!/bin/zsh), which
#                    it must refuse at evaluation; the test reads only its name
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${builtins.currentSystem};
  inherit (pkgs) lib;
  official = dothome.inputs.claude-plugins-official;
  upstream = {
    ralph-loop = "${official}/plugins/ralph-loop";
    plugin-dev = "${official}/plugins/plugin-dev";
    superpowers = "${dothome.inputs.superpowers}";
  };
  # Each listed file with its expected line 1.
  bash = files: lib.genAttrs files (_: "#!/bin/bash");
  listed = {
    ralph-loop = bash [
      "hooks/stop-hook.sh"
      "scripts/setup-ralph-loop.sh"
    ];
    plugin-dev = bash (
      map (f: "skills/${f}") [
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
      ]
    );
    superpowers = {
      "hooks/session-start" = "#!/bin/sh";
    };
  };
  plantSpecs = {
    # Task 7's five, on ralph-loop.
    ralph-loop-stop-hook-env = {
      copy = "ralph-loop";
      file = "hooks/stop-hook.sh";
      line1 = "#!/usr/bin/env bash";
    };
    ralph-loop-setup-sh = {
      copy = "ralph-loop";
      file = "scripts/setup-ralph-loop.sh";
      line1 = "#!/bin/sh";
    };
    ralph-loop-stop-hook-crlf = {
      copy = "ralph-loop";
      file = "hooks/stop-hook.sh";
      line1 = "#!/bin/bash\r";
    };
    ralph-loop-setup-missing = {
      copy = "ralph-loop";
      file = "scripts/setup-ralph-loop.sh";
      line1 = null;
    };
    ralph-loop-stop-hook-missing = {
      copy = "ralph-loop";
      file = "hooks/stop-hook.sh";
      line1 = null;
    };
    # plugin-dev: three listed files, from its three skill folders.
    plugin-dev-missing = {
      copy = "plugin-dev";
      file = "skills/plugin-settings/scripts/validate-settings.sh";
      line1 = null;
    };
    plugin-dev-sh = {
      copy = "plugin-dev";
      file = "skills/hook-development/scripts/test-hook.sh";
      line1 = "#!/bin/sh";
    };
    plugin-dev-crlf = {
      copy = "plugin-dev";
      file = "skills/agent-development/scripts/validate-agent.sh";
      line1 = "#!/bin/bash\r";
    };
    # superpowers: its one file, missing, with a carriage return, with the other form, and already patched.
    superpowers-missing = {
      copy = "superpowers";
      file = "hooks/session-start";
      line1 = null;
    };
    superpowers-crlf = {
      copy = "superpowers";
      file = "hooks/session-start";
      line1 = "#!/bin/sh\r";
    };
    superpowers-bash = {
      copy = "superpowers";
      file = "hooks/session-start";
      line1 = "#!/bin/bash";
    };
    superpowers-env = {
      copy = "superpowers";
      file = "hooks/session-start";
      line1 = "#!/usr/bin/env sh";
    };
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
  # Called as the copies' files call it, with an empty set.
  empty = import (/. + "${repo}/claude-code/line1-patch.nix") { inherit (pkgs) runCommand lib; } {
    name = "planted-empty";
    src = upstream.ralph-loop;
    files = { };
  };
  # Called with an expected line 1 that line1-patch.nix does not rewrite.
  otherForm = import (/. + "${repo}/claude-code/line1-patch.nix") { inherit (pkgs) runCommand lib; } {
    name = "planted-other-form";
    src = upstream.ralph-loop;
    files = {
      "hooks/stop-hook.sh" = "#!/bin/zsh";
    };
  };
in
{
  spec = {
    inherit upstream listed;
    plants = plantSpecs;
  };
  inherit plants empty otherForm;
  real = lib.mapAttrs patch upstream;
  patched = lib.mapAttrs (name: s: patch s.copy plants.${name}) plantSpecs;
}
