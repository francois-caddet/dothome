# Claude Code and its plugins, pinned in home-manager

Date: 2026-12-12. Status: design approved by the user section by section; written form awaiting review.

## Problem

No Claude Code plugin has updated since 2026-03-19. Claude Code comes from the sadjow/claude-code-nix flake, whose
wrapper sets `DISABLE_AUTOUPDATER=1`; Claude Code 2.1.337 then says: "the auto-updater is off, so plugins update only
with FORCE_AUTOUPDATE_PLUGINS=1 and "autoUpdate": true". The goal is to declare Claude Code and its plugins in
home-manager, each pinned to a revision recorded in `flake.lock`, so that an update is a deliberate `nix flake update`.

## Verified facts

Each was read on 2026-12-12 at the revision named.

1. Claude Code 2.1.337 is installed as a system package (`/etc/nixos/configuration.nix` line 191) through the overlay of
   `github:sadjow/claude-code-nix` (`/etc/nixos/flake.nix` line 19, overlay line 77), locked at
   `1d5632bc351b8adf13b8f04ca828da77ca5a9011`. Its `package.nix` wraps the binary with `DISABLE_AUTOUPDATER 1` and
   `DISABLE_INSTALLATION_CHECKS 1`.
2. That flake builds its `packages.<system>.default` with `config.allowUnfree = true` inside the flake (`flake.nix`
   lines 25-35). Its overlay instead calls `package.nix` in the consumer's nixpkgs (lines 18-20), where the unfree
   licence is refused unless allowed. The system allows unfree packages; dothome's two standalone configurations do not.
3. The plugins in use are the marketplace copies from March: superpowers 5.0.5 (`eccd45305a06aacccbd1d96f384b30e626a25ca0`),
   the Anthropic marketplace at `d53f6ca4cdb000c671dfdc1c181b021e97c25505` (2026-03-18), huggingface-skills 1.0.1
   (`4cdabeec700d084152c21e0e6a7e697671ab319e`). Upstream on 2026-12-12: superpowers tag v7.1.0, Anthropic marketplace
   HEAD `c976f697a0dd`, huggingface/skills HEAD `b6c2970abe68`.
4. `settings.json` enables 16 marketplace entries, all `@claude-plugins-official`: superpowers, code-review,
   code-simplifier, ralph-loop, commit-commands, security-guidance, claude-md-management, serena, pr-review-toolkit,
   skill-creator, claude-code-setup, explanatory-output-style, plugin-dev, hookify, huggingface-skills,
   rust-analyzer-lsp. It also enables `cc-plugin-you-should-know@builtin`, which this design leaves alone.
5. home-manager `8eb1f6c4d3ab977a0d154dd4f057cdebefaacc1e` (the revision both `/etc/nixos` and dothome lock),
   `modules/programs/claude-code/`:
   - `plugins` (attribute set, name to path or package) links each plugin as one directory symlink at
     `<configDir>/skills/<name>` when the package version is at least 2.1.157 (`default.nix` lines 24, 260-269).
   - `package` is nullable; it is added to `home.packages` (`default.nix` line 351).
   - `configDir` is `~/.claude` while `home.stateVersion` is below 26.11 (dothome has 26.05; `options.nix` lines 76-111).
   - `settings.json` is managed only when `settings`, `marketplaces` or a disabled MCP server is declared
     (`default.nix` line 97).
   - `mcpServers` and `lspServers` go into one generated plugin, directory `claude-code-home-manager`, manifest name
     `hm` (`default.nix` lines 146-198).
6. Claude Code 2.1.337 loads a directory of `~/.claude/skills/` that holds `.claude-plugin/plugin.json` as the plugin
   `<manifest name>@skills-dir` ("plugins auto-loaded from .claude/skills/", read in the binary's text).
7. Each of the 14 plugins to link has a manifest whose `name` equals its directory name (read in the March copies).
8. rust-analyzer-lsp's directory holds only `LICENSE` and `README.md`. Its language-server setting is in its
   marketplace entry (`strict: false`): command `rust-analyzer`, extension `.rs` mapped to `rust`.
9. serena's plugin runs `uvx --from git+https://github.com/oraios/serena serena start-mcp-server`; `uvx` is not
   installed, so serena never starts. nixpkgs (`478c8314`) has no serena package. The oraios/serena repository has a
   `flake.nix` building serena from its `uv.lock` with uv2nix (`packages.default`).
10. dothome reaches the system from GitHub (`/etc/nixos/flake.nix` line 12, `github:francois-caddet/dothome`), and
    home-manager runs as a NixOS module with `useGlobalPkgs = true` (lines 101-116). `/etc/nixos` is not a git
    repository; its habit is dated `.bak-claude` copies.
11. home-manager's settings merge keeps no lasting backup: its snapshot is deleted when the merge ends
    (`modules/lib/generators.nix`, `mkImpureConfigMerger`).
12. nixpkgs `478c8314` has Claude Code 2.1.332; the sadjow flake has 2.1.337.

## Decisions

1. **Scope: the shared `fcaddet` module**, so the plugins reach all three setups (this NixOS machine, the standalone
   `fcaddet` and `f_caddet`). Chosen by the user.
2. **Claude Code is installed by home-manager, not by the system.** dothome gets the sadjow flake as an input,
   following dothome's nixpkgs, and sets `programs.claude-code.package` from its `packages` output. No overlay: the
   package output carries its own unfree permission (fact 2), so the standalone setups evaluate, and nothing else in
   `pkgs` changes. `/etc/nixos` loses the system package, the overlay and the input. Proposed after checking, approved by
   the user.
3. **Plugin sources are flake inputs with `flake = false`**: `superpowers`, `claude-plugins-official`,
   `huggingface-skills`. The 12 Anthropic plugins share one input and move together. Chosen by the user.
4. **Step 1 keeps today's revisions; step 2 updates.** The move and the version change are separate, so a difference
   seen after one of them has one cause. Chosen by the user.
5. **serena is packaged from its own flake, in a step of its own (step 3).** Chosen by the user.
6. **The 16 old marketplace entries are uninstalled with `claude plugin uninstall` after the switch.** Chosen by the
   user. Consequence: home-manager declares no `settings`, so `settings.json` stays an ordinary file.
7. **The user's own files are untouched**: the skills controlled-comparison, expert-debate, heavy-jobs,
   orca-screen-reader and save-memory, the hook scripts in `~/.claude/hooks`, `CLAUDE.md`, and `skills/synced` (written
   by Claude Code). Bringing them into git is a separate project, designed later. Chosen by the user.

## Design

### dothome, step 1

- `flake.nix` gains the inputs:
  - `claude-code`: `github:sadjow/claude-code-nix`, `inputs.nixpkgs.follows = "nixpkgs"`, locked at `1d5632bc` (the
    revision the system uses today);
  - `superpowers`: `github:obra/superpowers`, `flake = false`, locked at `eccd4530`;
  - `claude-plugins-official`: `github:anthropics/claude-plugins-official`, `flake = false`, locked at `d53f6ca4`;
  - `huggingface-skills`: `github:huggingface/skills`, `flake = false`, locked at `4cdabeec`.
- A new `claude-code.nix`, given the flake inputs by `flake.nix` and imported by `homeModules.fcaddet`, sets:
  - `programs.claude-code.enable = true`;
  - `programs.claude-code.package` to the claude-code input's `packages.<system>.default`, the system taken from
    `pkgs.stdenv.hostPlatform.system`;
  - `programs.claude-code.plugins`, 14 entries, each attribute name equal to the plugin's manifest name:
    - `superpowers` and `huggingface-skills`: the root of their input;
    - from `claude-plugins-official`, the subdirectory `plugins/<name>` for code-review, code-simplifier,
      ralph-loop, commit-commands, security-guidance, claude-md-management, pr-review-toolkit, skill-creator,
      claude-code-setup, explanatory-output-style, plugin-dev and hookify;
  - `programs.claude-code.lspServers.rust-analyzer`: command `rust-analyzer` (from the PATH, so the project's
    toolchain), `extensionToLanguage` `.rs` to `rust`, as in fact 8.
- Not declared: `settings`, `marketplaces`, `context`, `skills`, `agents`, `commands`, `hooks`, `mcpServers` (until
  step 3).

### Order of step 1

1. Commit the dothome changes locally; nothing is pushed yet.
2. Checks, all builds without a switch:
   - the standalone home configurations `fcaddet` and `f_caddet` build;
   - the NixOS system builds with `--override-input home-fcaddet` pointing at the local checkout;
   - each of the 14 linked plugin directories is byte-identical to its March copy under
     `~/.claude/plugins/cache/claude-plugins-official/`, with a positive control: the same comparison against a
     different revision of one plugin must report differences.
3. Push dothome to GitHub, after asking the user.
4. In `/etc/nixos`, after dated backups: remove `claude-code` from `environment.systemPackages` (root-owned file:
   `pkexec`), remove the overlay line and the `claude-code` input from `flake.nix`, run `nix flake update home-fcaddet`
   (root-owned lock: `pkexec`), build the system and check that Claude Code now comes only from home-manager.
5. The user runs `nixos-rebuild switch`. Running sessions keep working: their store paths and the old plugin
   downloads remain.
6. Checks after the switch:
   - `which -a claude` names only the home-manager copy, version 2.1.337;
   - `claude plugin list` shows the 14 plugins as `@skills-dir`;
   - in a new session, the skills keep their plugin prefix (for example `superpowers:brainstorming`). This is the one
     behaviour not yet proven (fact 6 shows the plugin name, not the skill names).
7. At a moment the user chooses, after being told: check the size of `~/.claude/plugins/` and `settings.json`, take a
   dated archive of the folder and a copy of the file, run `claude plugin uninstall` for the 16 entries, then
   `claude plugin list` again. Sessions started between 5 and 7 load each plugin twice; doing 7 soon keeps that short.

### Step 2: the latest plugin versions

1. `nix flake update superpowers claude-plugins-official huggingface-skills`. Claude Code stays at its revision.
2. Before building, read and report to the user:
   - each plugin's skill names before and after, in particular any superpowers skill that `CLAUDE.md` cites and that
     was renamed or removed between 5.0.5 and 7.1.0;
   - whether the 12 Anthropic plugins are still at `plugins/<name>` and still self-contained;
   - whether rust-analyzer-lsp's catalogue entry changed;
   - whether any manifest asks for a Claude Code newer than 2.1.337.
3. Then the same build checks, push (after asking), `nix flake update home-fcaddet`, the user's switch, and a new
   session confirming the skills under their names.

### Step 3: serena

1. Add `github:oraios/serena` as an input. Whether it follows nixpkgs is decided in the plan after measuring its build
   both ways.
2. Declare `programs.claude-code.mcpServers.serena` with the Nix-built `serena` as command and the arguments read from
   `external_plugins/serena/.mcp.json` at the pinned `claude-plugins-official` revision (today: `start-mcp-server`).
3. Check that the server starts and that its tools appear in a new session (named `mcp__plugin_hm_serena__…`, fact 5).
4. To check: whether serena downloads language servers itself at run time, a download the flake would not pin.
5. Its tools are offered in every session.

## Checks and failures

Each check reports passed, failed or could not run. A failure, or a check that could not run, stops the work: no next
step, and the output goes to the user. Nothing is retried until it turns green.

## Undo

- Before the uninstall (step 1, item 7): `nixos-rebuild switch --rollback` restores the system Claude Code and removes
  the home-manager package and links in one go; the old marketplace plugins are still installed and enabled. dothome:
  `git revert`. `/etc/nixos`: the dated backups.
- The uninstall is the one step a rollback cannot undo. The archive of `~/.claude/plugins/` and the copy of
  `settings.json` taken just before it restore the previous state; this is why the step 6 checks must pass before the
  uninstall is offered.

## Out of scope

- The user's own skills, hooks and `CLAUDE.md` (decision 7).
- Updating Claude Code itself (`nix flake update claude-code` can be done at any time, separately).
- The marketplace registration (`extraKnownMarketplaces`, `known_marketplaces.json`) stays as it is.
