# security-guidance, patched for dothome (design decision 12): a copy of the upstream folder in which
# - every hook runs under hookPython, a Python that has claude-agent-sdk, with the end-of-turn review off
#   (ENABLE_STOP_REVIEW=0), whatever interpreters and PYTHONPATH the session has: hooks/sg-python.sh, which every hook
#   command runs, becomes a launcher of that Python;
# - the commit and push reviewer runs `claude`, the Claude Code that home-manager installs (SG_AGENTIC_CLI_PATH);
# - the texts that tell Claude to act on findings tell it instead to report them to the user and to change nothing
#   unless the user asks;
# - the UserPromptSubmit hook is kept ("keep"), dropped ("drop"), or given promptHook seconds, as the user chose.
# security-guidance-patch.py refuses to build when an upstream file no longer has the shape it expects, so an upstream
# change cannot leave another Python, the end-of-turn review or an old instruction in place.
# Tested by scripts/test-security-guidance-patch.sh.
{
  lib,
  runCommand,
  python3,
  src,
  hookPython,
  claude,
  promptHook,
}:
assert lib.assertMsg (
  promptHook == "keep" || promptHook == "drop" || (builtins.isInt promptHook && promptHook > 0)
) "security-guidance: promptHook must be \"keep\", \"drop\" or a whole number of seconds above 0";
runCommand "claude-plugin-security-guidance"
  {
    nativeBuildInputs = [ python3 ];
    # Read by scripts/check-security-guidance.sh (configured) and by the plan's checks, without a build.
    passthru = { inherit hookPython claude promptHook; };
  }
  ''
    cp -r ${src} $out
    chmod -R u+w $out
    python3 ${./security-guidance-patch.py} "$out" ${hookPython}/bin/python3 ${lib.escapeShellArg claude} ${lib.escapeShellArg (toString promptHook)}
  ''
