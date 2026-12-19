# The test set of scripts/test-plugin-programs.sh, the test of decision 8's check (design, decision 8; step 1, item 2).
# It reads dothome's lock from the working tree (no ?rev=), so phase 2 runs it again on a new lock, and it builds
# through the same files as the module, never through a copy of them: claude-code/plugins.nix, the sources (which
# calls the files claude-code/NAME.nix), and claude-code/check-plugin-programs.nix, called with pkgs.callPackage.
#   plugins.NAME     the plugins as the module declares them, each through decision 8's check
#   plants.PLANT     a copy of one of them (its host) with one planted defect (two for i8-two-refusals); its builder
#                    checks that the copy holds what it plants, and fails otherwise
#   checked.PLANT    that copy through decision 8's check, which must refuse it
#   index            the names, derivations and outputs of all of these, and what each plant's log must hold:
#                    `breaks` and `notHandled`, each line given by the start of its WHERE and texts it must hold
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${builtins.currentSystem};
  inherit (pkgs) lib;
  cc = /. + "${repo}/claude-code";
  check = name: src: pkgs.callPackage (cc + "/check-plugin-programs.nix") { inherit name src; };
  # The sources from the file the module reads (claude-code.nix): the 14 from upstream and dothome's plugin-guard.
  sources = import (cc + "/plugins.nix") {
    inherit pkgs;
    inherit (dothome) inputs;
  };
  plugins = lib.mapAttrs check sources;

  root = "\${CLAUDE_PLUGIN_ROOT}";
  json = builtins.toJSON;
  # A hooks file with one event, one matcher and one hook.
  hooksFile =
    event: hook:
    json {
      hooks.${event} = [
        {
          matcher = "*";
          hooks = [ hook ];
        }
      ];
    };
  shHook = {
    type = "command";
    command = "/bin/sh -c x";
  };
  shServer = {
    command = "/bin/sh";
    args = [
      "-c"
      "x"
    ];
  };
  manifestKey = k: ".claude-plugin/plugin.json: ${k}";
  # U+FEFF and U+00A0, written as JSON escapes so that the source shows them.
  bom = builtins.fromJSON ''"\ufeff"'';
  nbsp = builtins.fromJSON ''"\u00a0"'';
  # A plant: its host, and its change:
  #   files       PATH = TEXT, written whole (a file the host has is replaced)
  #   executable  paths made executable
  #   manifest    keys set at the top level of the host's .claude-plugin/plugin.json
  #   stripLine1  paths whose line 1 is removed
  #   append      { path; text; }: one line appended
  # and the lines its log must hold: breaks and notHandled, each { where; needles; }: a finding line of that kind that
  # starts with "HOST: WHERE" and holds each needle. A plant with no break expected must have no break line, and one
  # with no case not handled expected no not-handled line.
  plantSpecs = {
    # 1. Files whose line 1 is #!/bin/bash, #!/bin/sh and #!/usr/bin/python3; no command starts them.
    i1-bin-bash = {
      host = "code-review";
      files."PLANTED-bin-bash.sh" = "#!/bin/bash\necho planted\n";
      executable = [ "PLANTED-bin-bash.sh" ];
      breaks = [
        {
          where = "PLANTED-bin-bash.sh";
          needles = [ "#!/bin/bash" ];
        }
      ];
    };
    i1-bin-sh = {
      host = "code-simplifier";
      files."scripts/deep/PLANTED-bin-sh" = "#!/bin/sh\necho planted\n";
      executable = [ "scripts/deep/PLANTED-bin-sh" ];
      breaks = [
        {
          where = "scripts/deep/PLANTED-bin-sh";
          needles = [ "#!/bin/sh" ];
        }
      ];
    };
    i1-python = {
      host = "plugin-dev";
      files."skills/planted/PLANTED-python.py" = "#!/usr/bin/python3\nprint('planted')\n";
      breaks = [
        {
          where = "skills/planted/PLANTED-python.py";
          needles = [ "#!/usr/bin/python3" ];
        }
      ];
    };
    # 2. Hook commands in hooks/hooks.json: /bin/sh -c x, and the quoted form superpowers uses.
    i2-hook = {
      host = "claude-md-management";
      files."hooks/hooks.json" = hooksFile "PreToolUse" shHook;
      breaks = [
        {
          where = "hooks/hooks.json";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    i2-hook-quoted = {
      host = "superpowers";
      files."hooks/hooks.json" = hooksFile "SessionStart" {
        type = "command";
        command = "\"/bin/sh\" -c x";
      };
      breaks = [
        {
          where = "hooks/hooks.json";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    # 3. The same command in the manifest's hooks, and in a hooks file the manifest names.
    i3-manifest-hooks = {
      host = "commit-commands";
      manifest.hooks.PreToolUse = [
        {
          matcher = "Bash";
          hooks = [ shHook ];
        }
      ];
      breaks = [
        {
          where = manifestKey "hooks";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    i3-manifest-hooks-file = {
      host = "security-guidance";
      manifest.hooks = "./hooks/planted-hooks.json";
      files."hooks/planted-hooks.json" = hooksFile "PreToolUse" shHook;
      breaks = [
        {
          where = "hooks/planted-hooks.json";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    # 4. An MCP server command /bin/sh: in .mcp.json's two shapes, in the manifest's object, in a file it names.
    i4-mcp-top = {
      host = "pr-review-toolkit";
      files.".mcp.json" = json { planted = shServer; };
      breaks = [
        {
          where = ".mcp.json";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    i4-mcp-servers = {
      host = "skill-creator";
      files.".mcp.json" = json { mcpServers.planted = shServer; };
      breaks = [
        {
          where = ".mcp.json";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    i4-manifest-mcp = {
      host = "claude-code-setup";
      manifest.mcpServers.planted = shServer;
      breaks = [
        {
          where = manifestKey "mcpServers";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    i4-manifest-mcp-file = {
      host = "hookify";
      manifest.mcpServers = "./planted-mcp.json";
      files."planted-mcp.json" = json { planted = shServer; };
      breaks = [
        {
          where = "planted-mcp.json";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    # 5. Markdown commands: !`...` in an .md under commands/ (one folder down) and in a SKILL.md, and a ```! block.
    i5-command = {
      host = "commit-commands";
      files."commands/planted/planted.md" =
        "---\ndescription: planted\n---\n\nPlanted: !`/bin/sh -c x`\n";
      breaks = [
        {
          where = "commands/planted/planted.md";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    i5-skill = {
      host = "claude-md-management";
      files."skills/planted/SKILL.md" =
        "---\nname: planted\ndescription: planted\n---\n\n!`/bin/sh -c x`\n";
      breaks = [
        {
          where = "skills/planted/SKILL.md";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    i5-block = {
      host = "code-review";
      files."commands/planted-block.md" = "---\ndescription: planted\n---\n\n```!\n/bin/sh -c x\n```\n";
      breaks = [
        {
          where = "commands/planted-block.md";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    # 6. A hook command that starts a plugin file with no #! line and not named: explanatory-output-style's own hook
    # script, its line 1 removed, its hook command written here (never relying on the form upstream gives it).
    i6-no-shebang = {
      host = "explanatory-output-style";
      files."hooks/hooks.json" = json {
        hooks.SessionStart = [
          {
            hooks = [
              {
                type = "command";
                command = "${root}/hooks-handlers/session-start.sh";
              }
            ];
          }
        ];
      };
      stripLine1 = [ "hooks-handlers/session-start.sh" ];
      breaks = [
        {
          where = "hooks/hooks.json";
          needles = [ "hooks-handlers/session-start.sh" ];
        }
      ];
    };
    # 7. Cases the check does not read or cannot judge: each fails with its own not-handled line, and no break line.
    i7-lsp-file = {
      host = "code-review";
      files.".lsp.json" = json { planted = shServer; };
      notHandled = [
        {
          where = ".lsp.json";
          needles = [ ];
        }
      ];
    };
    i7-manifest-lsp = {
      host = "code-simplifier";
      manifest.lspServers.planted = shServer;
      notHandled = [
        {
          where = manifestKey "lspServers";
          needles = [ ];
        }
      ];
    };
    i7-monitors-file = {
      host = "commit-commands";
      files."monitors/monitors.json" = json [ { command = "/bin/sh -c x"; } ];
      notHandled = [
        {
          where = "monitors/monitors.json";
          needles = [ ];
        }
      ];
    };
    i7-manifest-monitors = {
      host = "security-guidance";
      manifest.monitors = [ { command = "/bin/sh -c x"; } ];
      notHandled = [
        {
          where = manifestKey "monitors";
          needles = [ ];
        }
      ];
    };
    i7-manifest-experimental-monitors = {
      host = "claude-md-management";
      manifest.experimental.monitors = [ { command = "/bin/sh -c x"; } ];
      notHandled = [
        {
          where = manifestKey "experimental.monitors";
          needles = [ ];
        }
      ];
    };
    i7-workflows-file = {
      host = "pr-review-toolkit";
      files."workflows/planted.yml" = "run: /bin/sh -c x\n";
      notHandled = [
        {
          where = "workflows/planted.yml";
          needles = [ ];
        }
      ];
    };
    i7-manifest-workflows = {
      host = "skill-creator";
      manifest.workflows = [ "./planted-workflows" ];
      notHandled = [
        {
          where = manifestKey "workflows";
          needles = [ ];
        }
      ];
    };
    i7-manifest-commands = {
      host = "claude-code-setup";
      manifest.commands = [ "./planted-commands" ];
      notHandled = [
        {
          where = manifestKey "commands";
          needles = [ ];
        }
      ];
    };
    i7-manifest-agents = {
      host = "explanatory-output-style";
      manifest.agents = [ "./planted-agents" ];
      notHandled = [
        {
          where = manifestKey "agents";
          needles = [ ];
        }
      ];
    };
    i7-manifest-skills = {
      host = "plugin-dev";
      manifest.skills = [ "./planted-skills" ];
      notHandled = [
        {
          where = manifestKey "skills";
          needles = [ ];
        }
      ];
    };
    i7-skill-frontmatter-hooks = {
      host = "hookify";
      files."skills/planted/SKILL.md" =
        "---\nname: planted\ndescription: planted\nhooks:\n  PreToolUse:\n    - matcher: Bash\n      hooks:\n        - type: command\n          command: /bin/sh -c x\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "skills/planted/SKILL.md";
          needles = [ "hooks" ];
        }
      ];
    };
    i7-agent-frontmatter-mcp = {
      host = "ralph-loop";
      files."agents/planted.md" =
        "---\nname: planted\ndescription: planted\nmcpServers:\n  planted:\n    command: /bin/sh\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "agents/planted.md";
          needles = [ "mcpServers" ];
        }
      ];
    };
    i7-agent-frontmatter-shell = {
      host = "superpowers";
      files."agents/planted-shell.md" =
        "---\nname: planted\ndescription: planted\nshell: /bin/sh\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "agents/planted-shell.md";
          needles = [ "shell" ];
        }
      ];
    };
    i7-command-frontmatter-hooks = {
      host = "code-review";
      files."commands/planted-hooks.md" =
        "---\ndescription: planted\nhooks:\n  Stop:\n    - hooks:\n        - type: command\n          command: /bin/sh -c x\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "commands/planted-hooks.md";
          needles = [ "hooks" ];
        }
      ];
    };
    i7-mcp-list = {
      host = "code-simplifier";
      files.".mcp.json" = json { mcpServers = [ shServer ]; };
      notHandled = [
        {
          where = ".mcp.json";
          needles = [ "mcpServers" ];
        }
      ];
    };
    i7-headers-helper = {
      host = "commit-commands";
      files.".mcp.json" = json {
        mcpServers.planted = {
          url = "https://example.invalid/mcp";
          headersHelper = "/bin/sh -c x";
        };
      };
      notHandled = [
        {
          where = ".mcp.json";
          needles = [ "headersHelper" ];
        }
      ];
    };
    i7-settings = {
      host = "security-guidance";
      files."settings.json" = json {
        subagentStatusLine = {
          type = "command";
          command = "/bin/sh -c x";
        };
      };
      notHandled = [
        {
          where = "settings.json";
          needles = [ "subagentStatusLine" ];
        }
      ];
    };
    i7-manifest-mcp-array = {
      host = "claude-md-management";
      manifest.mcpServers = [ { planted = shServer; } ];
      notHandled = [
        {
          where = manifestKey "mcpServers";
          needles = [ ];
        }
      ];
    };
    i7-manifest-mcpb = {
      host = "pr-review-toolkit";
      manifest.mcpServers = "./server.mcpb";
      notHandled = [
        {
          where = manifestKey "mcpServers";
          needles = [ ];
        }
      ];
    };
    i7-run-hook-changed = {
      host = "superpowers";
      append = [
        {
          path = "hooks/run-hook.cmd";
          text = ": PLANTED-decision-8";
        }
      ];
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "hooks/run-hook.cmd" ];
        }
      ];
    };
    i7-word-dollar = {
      host = "skill-creator";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "\"$CLAUDE_PLUGIN_ROOT/hooks/x.sh\"";
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "$CLAUDE_PLUGIN_ROOT/hooks/x.sh" ];
        }
      ];
    };
    i7-word-braced-var = {
      host = "claude-code-setup";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "\"${root}/hooks/\${H}.sh\"";
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "${root}/hooks/\${H}.sh" ];
        }
      ];
    };
    i7-word-dotdot = {
      host = "plugin-dev";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "\"${root}/../x.sh\"";
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "${root}/../x.sh" ];
        }
      ];
    };
    i7-manifest-hooks-array = {
      host = "hookify";
      manifest.hooks = [
        {
          PreToolUse = [
            {
              matcher = "Bash";
              hooks = [ shHook ];
            }
          ];
        }
      ];
      notHandled = [
        {
          where = manifestKey "hooks";
          needles = [ ];
        }
      ];
    };
    i7-root-plugin-json = {
      host = "ralph-loop";
      files."plugin.json" = json { name = "planted"; };
      notHandled = [
        {
          where = "plugin.json";
          needles = [ ];
        }
      ];
    };
    i7-manifest-key = {
      host = "huggingface-skills";
      manifest.plantedKey = 1;
      notHandled = [
        {
          where = manifestKey "plantedKey";
          needles = [ ];
        }
      ];
    };
    i7-mcp-key = {
      host = "code-review";
      files.".mcp.json" = json {
        mcpServers.planted = {
          url = "https://example.invalid/mcp";
          plantedKey = 1;
        };
      };
      notHandled = [
        {
          where = ".mcp.json";
          needles = [ "plantedKey" ];
        }
      ];
    };
    i7-hook-key = {
      host = "code-simplifier";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "true";
        plantedKey = 1;
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "plantedKey" ];
        }
      ];
    };
    i7-hooks-top-key = {
      host = "commit-commands";
      files."hooks/hooks.json" = json {
        plantedKey = 1;
        hooks.PreToolUse = [
          {
            matcher = "*";
            hooks = [
              {
                type = "command";
                command = "true";
              }
            ];
          }
        ];
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "plantedKey" ];
        }
      ];
    };
    i7-hooks-event = {
      host = "security-guidance";
      files."hooks/hooks.json" = hooksFile "PlantedEvent" {
        type = "command";
        command = "true";
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "PlantedEvent" ];
        }
      ];
    };
    i7-matcher-key = {
      host = "claude-md-management";
      files."hooks/hooks.json" = json {
        hooks.PreToolUse = [
          {
            matcher = "*";
            hooks = [
              {
                type = "command";
                command = "true";
              }
            ];
            plantedKey = 1;
          }
        ];
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "plantedKey" ];
        }
      ];
    };
    i7-hook-type = {
      host = "pr-review-toolkit";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "plantedType";
        command = "true";
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "plantedType" ];
        }
      ];
    };
    i7-experimental-key = {
      host = "skill-creator";
      manifest.experimental.plantedKey = 1;
      notHandled = [
        {
          where = manifestKey "experimental.plantedKey";
          needles = [ ];
        }
      ];
    };
    # A first word holding < or >, a redirection before the program: not a program, so not handled (team-lead's
    # decision, 2026-12-15, from the user's Q2): one that would read as a program name, one that would read as a path.
    i7-word-redirect-fd = {
      host = "commit-commands";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "2>&1 /bin/sh -c x";
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "2>&1" ];
        }
      ];
    };
    i7-word-redirect-in = {
      host = "code-review";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "</dev/null /bin/sh -c x";
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "</dev/null" ];
        }
      ];
    };
    # A front matter that the check cannot read fully: a line that is not a plain key line, a comment, a blank line or an
    # indented line under a key (the first four, each holding hooks that no plain key line shows), and a front matter with
    # no closing --- line while a --- further on may end it (the last) (team-lead's decision, 2026-12-15).
    i7-front-matter-flow = {
      host = "claude-md-management";
      files."skills/planted/SKILL.md" =
        "---\n{name: planted, description: planted, hooks: {Stop: [{hooks: [{type: command, command: /bin/sh -c x}]}]}}\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "skills/planted/SKILL.md";
          needles = [ "front matter line 2" ];
        }
      ];
    };
    i7-front-matter-quoted-key = {
      host = "code-simplifier";
      files."agents/planted-quoted.md" =
        "---\nname: planted\ndescription: planted\n\"ho\\u006fks\":\n  Stop:\n    - hooks:\n        - type: command\n          command: /bin/sh -c x\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "agents/planted-quoted.md";
          needles = [ "front matter line 4" ];
        }
      ];
    };
    i7-front-matter-complex-key = {
      host = "pr-review-toolkit";
      files."commands/planted-complex.md" =
        "---\ndescription: planted\n? hooks\n:\n  Stop:\n    - hooks:\n        - type: command\n          command: /bin/sh -c x\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "commands/planted-complex.md";
          needles = [ "front matter line 3" ];
        }
      ];
    };
    i7-front-matter-indented = {
      host = "skill-creator";
      files."skills/planted/SKILL.md" =
        "---\n  name: planted\n  description: planted\n  hooks:\n    Stop:\n      - hooks:\n          - type: command\n            command: /bin/sh -c x\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "skills/planted/SKILL.md";
          needles = [ "front matter line 2" ];
        }
      ];
    };
    i7-front-matter-unclosed = {
      host = "hookify";
      files."skills/planted/SKILL.md" = "---\nname: planted\ndescription: planted---\n\nPlanted.\n";
      notHandled = [
        {
          where = "skills/planted/SKILL.md";
          needles = [ "no closing" ];
        }
      ];
    };
    # A front matter that Claude Code reads and the check could not see (team-lead's finding, 2026-12-15, on Claude Code
    # 2.1.337): a byte order mark before line 1's ---, which Claude Code removes; a non-breaking space after it, which
    # JavaScript's \s takes; and a carriage return inside a line, which Claude Code's YAML parser reads as a line break.
    # One in each kind of markdown file the check reads, each holding hooks.
    i7-front-matter-bom = {
      host = "commit-commands";
      files."commands/planted-bom.md" =
        "${bom}---\ndescription: planted\nhooks:\n  Stop:\n    - hooks:\n        - type: command\n          command: /bin/sh -c x\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "commands/planted-bom.md: line 1";
          needles = [ "byte order mark" ];
        }
      ];
    };
    i7-front-matter-nbsp = {
      host = "security-guidance";
      files."agents/planted-nbsp.md" =
        "---${nbsp}\nname: planted\ndescription: planted\nhooks:\n  Stop:\n    - hooks:\n        - type: command\n          command: /bin/sh -c x\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "agents/planted-nbsp.md: line 1";
          needles = [ "starts with ---" ];
        }
      ];
    };
    i7-front-matter-lone-cr = {
      host = "explanatory-output-style";
      files."skills/planted/SKILL.md" =
        "---\nname: planted\rdescription: planted\rhooks:\r  Stop:\r    - hooks:\r        - type: command\r          command: /bin/sh -c x\n---\n\nPlanted.\n";
      notHandled = [
        {
          where = "skills/planted/SKILL.md: line 2";
          needles = [ "carriage return" ];
        }
      ];
    };
    # 8. Two refusals in one plant: a #!/bin/sh file that no command starts (a break), and an .lsp.json (not handled).
    i8-two-refusals = {
      host = "claude-code-setup";
      files."PLANTED-two.sh" = "#!/bin/sh\necho planted\n";
      files.".lsp.json" = json { };
      breaks = [
        {
          where = "PLANTED-two.sh";
          needles = [ "#!/bin/sh" ];
        }
      ];
      notHandled = [
        {
          where = ".lsp.json";
          needles = [ ];
        }
      ];
    };
    # 9. A command hook's shell key (the user's decisions of 2026-12-18; the check's rule 6): a path is a break;
    # powershell, a string that is not a shell's name, and a value that is not a string, are cases not handled;
    # another shell's name passes, so beside another refusal it adds neither a break nor a case not handled (a plant
    # must be refused, and the test reports a line of a kind only when the plant expects none of that kind). The real
    # superpowers, whose SessionStart hook has "shell": "bash" and a powershell key, passes; test-plugin-programs.sh
    # checks that it still has them.
    i9-shell-path = {
      host = "code-simplifier";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "true";
        shell = "/bin/bash";
      };
      breaks = [
        {
          where = "hooks/hooks.json";
          needles = [
            "key shell"
            "/bin/bash"
          ];
        }
      ];
    };
    i9-shell-not-name = {
      host = "commit-commands";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "true";
        shell = "bash -e";
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [
            "key shell"
            "bash -e"
          ];
        }
      ];
    };
    i9-shell-not-string = {
      host = "pr-review-toolkit";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "true";
        shell = [ "bash" ];
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [
            "key shell"
            "not a string"
          ];
        }
      ];
    };
    i9-shell-name-and-break = {
      host = "code-review";
      files."hooks/hooks.json" = hooksFile "PreToolUse" (shHook // { shell = "zsh"; });
      breaks = [
        {
          where = "hooks/hooks.json";
          needles = [ "/bin/sh" ];
        }
      ];
    };
    i9-shell-name-and-key = {
      host = "claude-code-setup";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "true";
        shell = "pwsh";
        plantedKey = 1;
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [ "plantedKey" ];
        }
      ];
    };
    i9-shell-powershell = {
      host = "claude-md-management";
      files."hooks/hooks.json" = hooksFile "PreToolUse" {
        type = "command";
        command = "true";
        shell = "powershell";
      };
      notHandled = [
        {
          where = "hooks/hooks.json";
          needles = [
            "key shell"
            "PowerShell would read"
          ];
        }
      ];
    };
  };
  esc = lib.escapeShellArg;
  # plantTree NAME SPEC: the host's tree with the plant's change. The builder then checks that the copy holds what it
  # plants, and fails otherwise: the test reports a plant that does not build as COULD NOT RUN.
  plantTree =
    name: s:
    let
      src = sources.${s.host};
      files = s.files or { };
      manifest = s.manifest or { };
    in
    pkgs.runCommand "plugin-programs-plant-${name}" { nativeBuildInputs = [ pkgs.jq ]; } ''
      set -euo pipefail
      cp -r ${esc "${src}"} "$out"
      chmod -R u+w "$out"
      cd "$out"
      bad() { echo "the plant ${name} does not hold what it plants: $*" >&2; exit 1; }
      ${lib.concatStrings (
        lib.mapAttrsToList (p: text: ''
          mkdir -p "$(dirname ${esc p})"
          printf '%s' ${esc text} > ${esc p}
        '') files
      )}
      ${lib.concatMapStrings (p: "chmod +x ${esc p}\n") (s.executable or [ ])}
      ${lib.optionalString (manifest != { }) ''
        jq --argjson p ${esc (json manifest)} '. + $p' .claude-plugin/plugin.json > "$TMPDIR/manifest"
        cat "$TMPDIR/manifest" > .claude-plugin/plugin.json
      ''}
      ${lib.concatMapStrings (p: "sed -i 1d ${esc p}\n") (s.stripLine1 or [ ])}
      ${lib.concatMapStrings (a: "printf '%s\\n' ${esc a.text} >> ${esc a.path}\n") (s.append or [ ])}
      # What the copy must hold.
      ${lib.concatStrings (
        lib.mapAttrsToList (p: text: ''
          cmp -s ${esc p} <(printf '%s' ${esc text}) || bad ${esc "${p} does not hold its text"}
        '') files
      )}
      ${lib.concatMapStrings (p: "[ -x ${esc p} ] || bad ${esc "${p} is not executable"}\n") (
        s.executable or [ ]
      )}
      ${lib.optionalString (manifest != { }) ''
        jq -e --argjson p ${esc (json manifest)} '. as $m | $p | to_entries | all(.key as $k | .value == $m[$k])' \
          .claude-plugin/plugin.json > /dev/null || bad "the manifest does not hold the planted keys"
      ''}
      ${lib.concatMapStrings (p: ''
        [ "$(head -c 2 ${esc "${src}/${p}"})" = '#!' ] || bad ${esc "line 1 of the host's ${p} is not a #! line"}
        [ "$(head -c 2 ${esc p})" != '#!' ] || bad ${esc "line 1 of ${p} is still a #! line"}
        cmp -s ${esc p} <(tail -n +2 ${esc "${src}/${p}"}) || bad ${esc "${p} is not the host's file without its line 1"}
      '') (s.stripLine1 or [ ])}
      ${lib.concatMapStrings (a: ''
        [ "$(tail -n 1 ${esc a.path})" = ${esc a.text} ] || bad ${esc "the last line of ${a.path} is not the appended line"}
        cmp -s -n "$(stat -c %s ${esc "${src}/${a.path}"})" ${esc "${src}/${a.path}"} ${esc a.path} || bad ${esc "${a.path} does not start with the host's file"}
        [ "$(stat -c %s ${esc a.path})" -gt "$(stat -c %s ${esc "${src}/${a.path}"})" ] || bad ${esc "${a.path} is not longer than the host's file"}
      '') (s.append or [ ])}
    '';
  plants = lib.mapAttrs plantTree plantSpecs;
  checked = lib.mapAttrs (n: s: check s.host plants.${n}) plantSpecs;
  # Not outPath: builtins.toJSON writes a set that holds an outPath as that path alone.
  info = d: {
    inherit (d) name drvPath;
    output = d.outPath;
  };
  # A source with a passthru, which its checked derivation must keep (phase 2 reads security-guidance's). Never built.
  passthruProbe = check "passthru-probe" (
    pkgs.runCommand "passthru-probe-source" { passthru.plantedPassthru = "kept"; } "mkdir $out"
  );
in
{
  inherit plugins plants checked;
  index = {
    plugins = lib.mapAttrs (n: d: info d // { source = "${sources.${n}}"; }) plugins;
    plants = lib.mapAttrs (
      n: s:
      info checked.${n}
      // {
        inherit (s) host;
        breaks = s.breaks or [ ];
        notHandled = s.notHandled or [ ];
      }
    ) plantSpecs;
    passthru = passthruProbe.plantedPassthru or "lost";
  };
}
