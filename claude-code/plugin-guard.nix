# dothome's own plugin, plugin-guard (the user's decisions of 2026-12-16): at each session start its SessionStart hook
# reads `claude plugin list --json` and warns, with a systemMessage, when Claude Code lists a plugin outside decision
# 8's check, or one of dothome's plugins not loaded; it never stops the session (claude-code/plugin-guard/hooks/
# session-start says how). The folder claude-code/plugin-guard holds its files. This copy writes into the hook the store
# paths of the programs it runs (claude, jq, timeout) and its time limit, and writes hooks/declared-plugins, the
# plugins dothome declares, one per line; so the hook takes nothing from PATH but the bash of its #!/usr/bin/env line.
# The build fails when a placeholder of the hook is not replaced. The copy is named plugin-guard; claude-code.nix passes
# it through decision 8's check, as every plugin. Tested by scripts/test-plugin-guard.sh, which builds this derivation
# as claude-code/plugins.nix declares it, with a stand-in for claude (callPackage's override).
{
  runCommand,
  lib,
  jq,
  coreutils,
  src,
  names,
  claude,
  limit ? 8,
}:
assert lib.assertMsg (
  names != [ ]
) "plugin-guard: the list of the plugins dothome declares is empty";
runCommand "plugin-guard"
  {
    passthru = { inherit claude names limit; };
  }
  ''
    cp -r ${src} $out
    chmod -R u+w $out
    substituteInPlace $out/hooks/session-start \
      --replace-fail @claude@ ${lib.escapeShellArg claude} \
      --replace-fail @jq@ ${jq}/bin/jq \
      --replace-fail @timeout@ ${coreutils}/bin/timeout \
      --replace-fail @limit@ ${toString limit}
    if grep -n '@[a-z]*@' $out/hooks/session-start >&2; then
      echo "plugin-guard: hooks/session-start keeps a placeholder (above)" >&2
      exit 1
    fi
    printf '%s\n' ${lib.escapeShellArgs names} >$out/hooks/declared-plugins
  ''
