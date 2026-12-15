# Decision 8's check in a build (design, decision 8; step 1, item 2): the plugin's tree, copied as it is, then
# check-plugin-programs.sh run on exactly that copy, the tree home-manager links; the build fails with the check's lines
# when it does not pass. The sandbox has no /usr/bin/env, so the script runs through bash from the build's inputs, never
# by its path. The derivation is named claude-plugin-NAME and keeps the passthru of the derivation it checks (phase 2's
# check-security-guidance.sh configured reads both on security-guidance). Tested by scripts/test-plugin-programs.sh.
{
  runCommand,
  bash,
  jq,
  lib,
  name,
  src,
}:
runCommand "claude-plugin-${name}"
  {
    nativeBuildInputs = [ jq ];
    passthru = src.passthru or { };
  }
  ''
    cp -r "${src}" "$out"
    ${bash}/bin/bash ${./check-plugin-programs.sh} ${lib.escapeShellArg name} "$out"
  ''
