# The test set of scripts/test-ralph-loop-patch.sh. `real` is ralph-loop patched from the locked upstream. Each
# `plants.<name>` is that upstream with one defect planted, and `plant-<name>` is that plant patched by
# claude-code/ralph-loop.nix, which must refuse to build it.
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${builtins.currentSystem};
  upstream = "${dothome.inputs.claude-plugins-official}/plugins/ralph-loop";
  patch = src: pkgs.callPackage (/. + "${repo}/claude-code/ralph-loop.nix") { inherit src; };
  # upstream, with line 1 of SCRIPT replaced by FIRSTLINE
  withFirstLine = name: script: firstLine: pkgs.runCommand "ralph-loop-plant-${name}" { } ''
    cp -r "${upstream}" "$out"
    chmod -R u+w "$out"
    { printf '%s\n' ${pkgs.lib.escapeShellArg firstLine}; tail -n +2 "${upstream}/${script}"; } > "$out/${script}"
  '';
  # upstream, without SCRIPT
  without = name: script: pkgs.runCommand "ralph-loop-plant-${name}" { } ''
    cp -r "${upstream}" "$out"
    chmod -R u+w "$out"
    rm "$out/${script}"
  '';
  plants = {
    stop-hook-env = withFirstLine "stop-hook-env" "hooks/stop-hook.sh" "#!/usr/bin/env bash";
    setup-sh = withFirstLine "setup-sh" "scripts/setup-ralph-loop.sh" "#!/bin/sh";
    stop-hook-crlf = withFirstLine "stop-hook-crlf" "hooks/stop-hook.sh" "#!/bin/bash\r";
    setup-missing = without "setup-missing" "scripts/setup-ralph-loop.sh";
    stop-hook-missing = without "stop-hook-missing" "hooks/stop-hook.sh";
  };
in
{
  inherit upstream plants;
  real = patch upstream;
  plant-stop-hook-env = patch plants.stop-hook-env;
  plant-setup-sh = patch plants.setup-sh;
  plant-stop-hook-crlf = patch plants.stop-hook-crlf;
  plant-setup-missing = patch plants.setup-missing;
  plant-stop-hook-missing = patch plants.stop-hook-missing;
}
