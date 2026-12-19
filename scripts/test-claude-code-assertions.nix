# The test set of scripts/test-claude-code-assertions.sh, the test of claude-code.nix's assertions (the user's decisions
# of 2026-12-16: nothing through programs.claude-code that Claude Code would load or run, other than the plugins of
# claude-code/plugins.nix through decision 8's check). It reads dothome's working tree (no ?rev=), so it tests the
# module before its commit, and it evaluates the home configurations as flake.nix declares them, through claude-code.nix
# itself, never through a copy of it.
#   configurations.NAME   homeConfigurations.NAME as declared, each one clean
#   plants.PLANT          homeConfigurations.fcaddet extended by one module, which sets what one assertion refuses
#   allowed               homeConfigurations.fcaddet extended by one module, which sets what the assertions leave alone
#   allowedReached        for each value allowed sets, by name, whether it reached allowed's configuration
#   index                 the configurations' names; for each plant, how its refusal must read: the one failed
#                         assertion's message starts with `starts` and holds each of `holds`; and the refused keys
#                         the allowed case's settings hold, which must be none
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${builtins.currentSystem};
  inherit (pkgs) lib;
  configurations = dothome.homeConfigurations;
  # The module's plugins as claude-code/plugins.nix gives them, before decision 8's check, read as
  # scripts/test-plugin-programs.nix reads them.
  sources = import (/. + "${repo}/claude-code/plugins.nix") {
    inherit pkgs;
    inherit (dothome) inputs;
  };
  # The plugins plant's name: the first of the module's plugins, so that this file names none of them. With no plugin,
  # builtins.head fails, and the index with it (COULD NOT RUN).
  exemplar = builtins.head (builtins.attrNames sources);
  # A folder for the options that take one: a store path, built only when an assertion is missing.
  folder = pkgs.writeTextFile {
    name = "planted-folder";
    destination = "/planted.md";
    text = "Planted.\n";
  };
  folderPath = builtins.unsafeDiscardStringContext "${folder}";
  # A plant of an option that holds an attribute set: one entry, planted-OPTION.
  entry = option: value: {
    module.programs.claude-code.${option}."planted-${option}" = value;
    starts = "programs.claude-code.${option} holds ";
    holds = [ "holds planted-${option}." ];
  };
  # A plant of an option that holds a folder.
  inFolder = option: {
    module.programs.claude-code.${option} = folder;
    starts = "programs.claude-code.${option} is the folder ";
    holds = [ "is the folder ${folderPath}." ];
  };
  # The keys of programs.claude-code.settings that make Claude Code 2.1.353 run a command, or load a plugin, a
  # marketplace or an MCP server: the 24 of the phase 2 plan's fact 15, read for 2.1.337, and the two added since, read
  # again for 2.1.353 on 2026-12-19: customHeadersHelper (2.1.341, read from user settings) and pluginRedirects
  # (2.1.352, read from managed settings only, refused all the same as fact 15 says of such keys). This list is the
  # test's own, not the module's: each key is planted, and the refusal must name each one, so that a key the module
  # loses is found.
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
  # The allowed case (the user's decision of 2026-12-17): fcaddet with what the assertions leave alone set away from its
  # default, context, configDir, mutableSettings, and settings outside the 26 keys (sandbox.enabled sits beside the
  # refused sandbox keys on purpose). Each setting is a path and its value; none may hold one of settingsKeys (the
  # index's allowedRefused).
  allowedContext = "Allowed context.\n";
  allowedSettings = [
    {
      path = [ "model" ];
      value = "allowed";
    }
    {
      path = [
        "permissions"
        "allow"
      ];
      value = [ ];
    }
    {
      path = [
        "sandbox"
        "enabled"
      ];
      value = true;
    }
  ];
  # The settings value the allowed case plants, read by the plant and by the index's allowedRefused alike.
  allowedSettingsValue = lib.foldl' lib.recursiveUpdate { } (
    map (s: lib.setAttrByPath s.path s.value) allowedSettings
  );
  allowed = configurations.fcaddet.extendModules {
    modules = [
      (
        { config, ... }:
        {
          programs.claude-code = {
            context = allowedContext;
            configDir = "${config.home.homeDirectory}/.claude-allowed";
            mutableSettings = true;
            settings = allowedSettingsValue;
          };
        }
      )
    ];
  };
  # Whether each value allowed sets reached its configuration. Read only once allowed builds: home-manager throws on any
  # read of a configuration while one of its assertions fails. A setting must be there and equal: an absent key is not a
  # null value.
  allowedReached =
    let
      cfg = allowed.config.programs.claude-code;
    in
    {
      context = cfg.context == allowedContext;
      configDir = cfg.configDir == "${allowed.config.home.homeDirectory}/.claude-allowed";
      mutableSettings = cfg.mutableSettings;
    }
    // lib.listToAttrs (
      map (
        s:
        lib.nameValuePair "settings.${lib.concatStringsSep "." s.path}" (
          lib.hasAttrByPath s.path cfg.settings && lib.getAttrFromPath s.path cfg.settings == s.value
        )
      ) allowedSettings
    );
  plantSpecs = {
    # The exemplar's source, not the tree decision 8's check builds from it, under its own name: only the comparison by
    # store path can refuse it, since the name is one of the module's.
    plugins = {
      module.programs.claude-code.plugins.${exemplar} = lib.mkForce sources.${exemplar};
      starts = "programs.claude-code.plugins holds what is not a plugin of claude-code/plugins.nix";
      holds = [ "(compared by store path): ${exemplar}." ];
    };
    # The same source as the one entry of the list form, which home-manager still accepts (with a warning): assertion 1
    # names an entry of that form by its place.
    pluginsList = {
      module.programs.claude-code.plugins = lib.mkForce [ sources.${exemplar} ];
      starts = "programs.claude-code.plugins holds what is not a plugin of claude-code/plugins.nix";
      holds = [ "(compared by store path): list entry 1." ];
    };
    mcpServers = {
      module.programs.claude-code.mcpServers.planted-mcp = {
        type = "http";
        url = "https://example.invalid/mcp";
      };
      starts = "programs.claude-code.mcpServers holds ";
      holds = [ "holds planted-mcp." ];
    };
    lspServers = {
      module.programs.claude-code.lspServers.planted-lsp = {
        command = "planted-lsp";
        extensionToLanguage.".planted" = "planted";
      };
      starts = "programs.claude-code.lspServers holds ";
      holds = [ "holds planted-lsp." ];
    };
    skills = {
      module.programs.claude-code.skills.planted-skill =
        "---\nname: planted-skill\ndescription: planted\n---\n\nPlanted.\n";
      starts = "programs.claude-code.skills holds ";
      holds = [ "holds planted-skill." ];
    };
    # The folder form of skills: a store path given as a string, as home-manager's own test
    # skills-store-path-dir.nix gives one.
    skillsFolder = {
      module.programs.claude-code.skills = "${folder}";
      starts = "programs.claude-code.skills holds the folder ";
      holds = [ "holds the folder ${folderPath}." ];
    };
    mcpIntegration = {
      module.programs.claude-code.enableMcpIntegration = true;
      starts = "programs.claude-code.enableMcpIntegration is true";
      holds = [ ];
    };
    hooks = entry "hooks" "#!/usr/bin/env bash\ntrue\n";
    hooksDir = inFolder "hooksDir";
    agents = entry "agents" "---\nname: planted-agents\ndescription: planted\n---\n\nPlanted.\n";
    agentsDir = inFolder "agentsDir";
    commands = entry "commands" "Planted.\n";
    commandsDir = inFolder "commandsDir";
    outputStyles = entry "outputStyles" "Planted.\n";
    rules = entry "rules" "Planted.\n";
    rulesDir = inFolder "rulesDir";
    marketplaces = entry "marketplaces" folder;
    # Every key of settingsKeys at once, each set to a string.
    settings = {
      module.programs.claude-code.settings = lib.foldl' lib.recursiveUpdate { } (
        map (p: lib.setAttrByPath p "planted") settingsKeys
      );
      starts =
        "programs.claude-code.settings holds what makes Claude Code run a command, or load a plugin, a marketplace or "
        + "an MCP server: ";
      holds = map (p: "`${lib.concatStringsSep "." p}`") settingsKeys;
    };
  };
  plants = lib.mapAttrs (
    _: s: configurations.fcaddet.extendModules { modules = [ s.module ]; }
  ) plantSpecs;
in
{
  inherit
    configurations
    plants
    allowed
    allowedReached
    ;
  index = {
    configurations = builtins.attrNames configurations;
    plants = lib.mapAttrs (_: s: { inherit (s) starts holds; }) plantSpecs;
    # The refused keys the allowed case's settings hold, by the module's own rule (a key is held when its path is
    # there), from the value the case plants alone: no configuration is read.
    allowedRefused = map (lib.concatStringsSep ".") (
      builtins.filter (p: lib.hasAttrByPath p allowedSettingsValue) settingsKeys
    );
  };
}
