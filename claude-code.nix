# Claude Code and its plugins, each pinned by flake.lock: `nix flake update <input>` moves one deliberately.
# Design: docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md.
# flake.nix passes its inputs here through flake-parts' importApply, which also names this file as the place of its
# definitions; so this module carries them wherever homeModules.fcaddet is imported (the standalone configurations and
# the NixOS system alike).
# Every plugin reaches home-manager through decision 8's check (claude-code/check-plugin-programs.nix): its build fails
# when the check finds a program started by an absolute path (other than through /usr/bin/env), or something it cannot
# read yet; what it does not see is under "Known limits" in claude-code/check-plugin-programs.sh. The sources are in
# claude-code/plugins.nix, which the check's test reads too: 14 from upstream and dothome's own plugin-guard.
{ inputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # The plugin's tree through decision 8's check, named claude-plugin-NAME.
  checked = name: src: pkgs.callPackage ./claude-code/check-plugin-programs.nix { inherit name src; };
  # The plugins, each through decision 8's check: the only values the assertions below accept in
  # programs.claude-code.plugins. A plugin is added here (or in claude-code/plugins.nix), never elsewhere.
  plugins = lib.mapAttrs checked (import ./claude-code/plugins.nix { inherit pkgs inputs; });
  cfg = config.programs.claude-code;
  # The assertions (the user's decisions of 2026-12-16): programs.claude-code adds nothing that Claude Code would load or
  # run beyond the plugins above, from this module or any other (home.nix, the NixOS system): home-manager would link or
  # start it outside decision 8's check. One assertion for each option, so that each refusal names its option. Tested
  # by scripts/test-claude-code-assertions.sh. One is lifted only by the user's decision, recorded in the commit that
  # lifts it: one edit here takes the assertion (or a key of settingsKeys) out, and the same commit updates the test,
  # whose plant for it would then build.
  checkedPaths = map toString (lib.attrValues plugins);
  # Each plugin value with its name; the list form, which home-manager still accepts, by its place.
  pluginEntries =
    if builtins.isList cfg.plugins then
      lib.imap1 (i: value: {
        name = "list entry ${toString i}";
        inherit value;
      }) cfg.plugins
    else
      lib.mapAttrsToList lib.nameValuePair cfg.plugins;
  # The values that are not one of the trees above, compared by store path.
  unchecked = map (e: e.name) (
    lib.filter (e: !(builtins.elem (toString e.value) checkedPaths)) pluginEntries
  );
  names = set: lib.concatStringsSep ", " (lib.attrNames set);
  # The keys of programs.claude-code.settings that make Claude Code 2.1.353 run a command, or load a plugin, a
  # marketplace or an MCP server, one per line; `env` among them, since it can set CLAUDE_CODE_SHELL_PREFIX, the program
  # that wraps every command Claude Code starts. The 24 of the phase 2 plan's fact 15 were read in 2.1.337's settings
  # schema and its documentation. For 2.1.353 (2026-12-19) the list was read again in three sources: the settings type
  # of the Agent SDK built for each version (0.3.337 and 0.3.353, every key compared), the settings documentation and
  # the program's own texts. None of them is complete: the SDK type lacks policyHelpers in both versions; the
  # documentation's key index lacks additionalMarketplaces, pluginRedirects, policyHelpers, proxyAuthHelper and
  # subagentStatusLine; and 2.1.353's texts are strings with no tie between a key's name and its description, searched
  # by wording ("command that outputs", "path to a script" and the like), so a key described otherwise could be missed.
  # So all three are read. Two keys were added: customHeadersHelper (2.1.341), a command whose output adds headers to model
  # requests, read from user settings; and pluginRedirects (2.1.352), which loads a plugin under a new id in place of
  # an enabled one, read from managed settings only. As fact 15 says, a key honoured only from managed or policy
  # settings is refused all the same: it does nothing in the user settings home-manager writes, and the refusal holds
  # if a later version reads it there. Known limit, as for decision 8's check: the list holds for 2.1.353, and is read
  # again in those sources before this module installs a newer Claude Code, since a key added since then would pass
  # unrefused. Read again for 2.1.358 (2026-12-25): the same sources (Agent SDK 0.3.358) and the changelog show no key to
  # add.
  settingsKeys = [
    [ "additionalMarketplaces" ]
    [ "apiKeyHelper" ]
    [ "awsAuthRefresh" ]
    [ "awsCredentialExport" ]
    [ "customHeadersHelper" ]
    [ "enableAllProjectMcpServers" ]
    [ "enabledMcpjsonServers" ]
    [ "enabledPlugins" ]
    [ "env" ]
    [ "extraKnownMarketplaces" ]
    [ "fileSuggestion" ]
    [ "gcpAuthRefresh" ]
    [ "hooks" ]
    [ "managedMcpServers" ]
    [ "otelHeadersHelper" ]
    [ "pluginRedirects" ]
    [ "policyHelper" ]
    [ "policyHelpers" ]
    [ "processWrapper" ]
    [ "proxyAuthHelper" ]
    [
      "sandbox"
      "bwrapPath"
    ]
    [
      "sandbox"
      "ripgrep"
    ]
    [
      "sandbox"
      "socatPath"
    ]
    [ "sshHostCommands" ]
    [ "statusLine" ]
    [ "subagentStatusLine" ]
  ];
  settingsFound = map (p: "`${lib.concatStringsSep "." p}`") (
    lib.filter (p: lib.hasAttrByPath p cfg.settings) settingsKeys
  );
  rule =
    "dothome adds nothing through programs.claude-code that Claude Code would load or run beyond the plugins of "
    + "claude-code/plugins.nix through decision 8's check, since home-manager would link or start it outside that check "
    + "(claude-code.nix; the user's decisions of 2026-12-16)";
  # An option that holds an attribute set must stay empty; an option that holds a folder must stay null.
  empty = option: {
    assertion = cfg.${option} == { };
    message = "programs.claude-code.${option} holds ${names cfg.${option}}. ${rule}";
  };
  unset = option: {
    assertion = cfg.${option} == null;
    message = "programs.claude-code.${option} is the folder ${toString cfg.${option}}. ${rule}";
  };
in
{
  programs.claude-code = {
    enable = true;
    package = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
    # Each attribute name equals the plugin's manifest name: Claude Code loads the folder home-manager links at
    # ~/.claude/skills/NAME as the plugin MANIFEST-NAME@skills-dir, so only equal names give the folder and the plugin
    # one name (design, facts 9 and 10).
    # No plugin beyond these, the 14 from upstream and plugin-guard, and no MCP server, LSP server or skill through
    # programs.claude-code (home-manager links those outside decision 8's check), is added before the check handles its
    # known limits (the user's decision of 2026-12-15; claude-code/check-plugin-programs.sh, "Known limits", whose
    # comment still says 14: a change of that file would give every checked plugin a new store path). plugin-guard is
    # the one exception, decided on 2026-12-16 under the user's delegation, after the user agreed to a 15th plugin
    # that dothome owns: its one hook command, with no chain and no wrapper, is within what the check, pinned to
    # Claude Code 2.1.337, reads.
    inherit plugins;
  };
  assertions = [
    {
      assertion = unchecked == [ ];
      message =
        "programs.claude-code.plugins holds what is not a plugin of claude-code/plugins.nix through decision 8's "
        + "check (compared by store path): ${lib.concatStringsSep ", " unchecked}. ${rule}";
    }
    (empty "mcpServers")
    (empty "lspServers")
    {
      assertion = cfg.skills == { };
      message =
        let
          what =
            if builtins.isAttrs cfg.skills && !lib.isDerivation cfg.skills then
              names cfg.skills
            else
              "the folder ${toString cfg.skills}";
        in
        "programs.claude-code.skills holds ${what}. ${rule}";
    }
    {
      assertion = !cfg.enableMcpIntegration;
      message =
        "programs.claude-code.enableMcpIntegration is true: it would add programs.mcp.servers to Claude Code's MCP "
        + "servers. ${rule}";
    }
    (empty "hooks")
    (unset "hooksDir")
    (empty "agents")
    (unset "agentsDir")
    (empty "commands")
    (unset "commandsDir")
    (empty "outputStyles")
    (empty "rules")
    (unset "rulesDir")
    (empty "marketplaces")
    {
      assertion = settingsFound == [ ];
      message =
        "programs.claude-code.settings holds what makes Claude Code run a command, or load a plugin, a marketplace or "
        + "an MCP server: ${lib.concatStringsSep ", " settingsFound}. ${rule}";
    }
  ];
}
