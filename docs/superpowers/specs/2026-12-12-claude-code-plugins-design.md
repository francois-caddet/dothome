# Claude Code and its plugins, pinned in home-manager

Date: 2026-12-12, revised 2026-12-13 after the first written-form review. Status: design approved by the user section
by section, plus four decisions taken after the review (decisions 8 to 11); written form awaiting review.

## Problem

No Claude Code plugin has updated since March 2026. Claude Code comes from the sadjow/claude-code-nix flake, whose
wrapper sets `DISABLE_AUTOUPDATER=1`; Claude Code 2.1.337 then says: "the auto-updater is off, so plugins update only
with FORCE_AUTOUPDATE_PLUGINS=1 and "autoUpdate": true". The goal is to declare Claude Code and its plugins in
home-manager, each pinned to a revision recorded in `flake.lock`, so that an update is a deliberate `nix flake update`.

## Verified facts

Each was read on 2026-12-12 or 2026-12-13 at the revision named.

1. Claude Code 2.1.337 is installed as a system package (`/etc/nixos/configuration.nix` line 191) through the overlay of
   `github:sadjow/claude-code-nix` (`/etc/nixos/flake.nix` line 19, overlay line 77), locked at
   `1d5632bc351b8adf13b8f04ca828da77ca5a9011`. Its `package.nix` (lines 63-64) wraps the binary with
   `DISABLE_AUTOUPDATER 1` and `DISABLE_INSTALLATION_CHECKS 1`.
2. That flake builds its `packages.<system>.default` with `config.allowUnfree = true` inside the flake (`flake.nix`
   lines 25-35). Its overlay instead calls `package.nix` in the consumer's nixpkgs (lines 18-20), where the unfree
   licence is refused unless allowed. The system allows unfree packages (`configuration.nix` line 147); dothome's two
   standalone configurations do not.
3. The system and dothome use nixpkgs `c555305170f8bdcc9d420912c04cdf3d6d61d08c`. The claude-code flake's own nixpkgs
   is `478c8314389ef60a6286b825d8ab363ab62f73bd` (in `/etc/nixos/flake.lock` the input does not follow). The Claude
   Code installed today is the overlay applied in `c555305`: `/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337`.
   The flake's `package.nix` called in `c555305` with unfree allowed evaluates to that same path (control: the same
   call with another `binName` gives another path).
4. The plugin copies in use were written to `~/.claude/plugins/cache/claude-plugins-official/` on 2026-03-21, two days
   after the date `installed_plugins.json` records, and they are not at the commits it records. Compared byte for byte,
   ignoring Claude Code's runtime files `.in_use` and `__pycache__`, each with a control against a different revision:
   - superpowers 5.0.5 equals `8ea39819eed74fe2a0338e71789f06b30e953041` (2026-03-19); the recorded `eccd4530` differs
     by five files (the `.github/ISSUE_TEMPLATE/` folder and `.github/PULL_REQUEST_TEMPLATE.md`);
   - huggingface-skills 1.0.1 equals `73246ad6dc1a2e7a7f428cefd0e11296d0fff7e3` (2026-03-20); the recorded `4cdabeec`
     differs in `skills/hf-cli/SKILL.md`;
   - the 12 Anthropic plugins linked in this design equal `plugins/<name>` at
     `d53f6ca4cdb000c671dfdc1c181b021e97c25505` (2026-03-18), except ralph-loop (fact 5).

   Upstream on 2026-12-13: superpowers `main` and tag v7.1.0 are both `522986da`, the Anthropic repository's HEAD is
   `c976f697a0dd`, huggingface/skills HEAD is `b6c2970abe68`.
5. ralph-loop's `hooks/stop-hook.sh` and `scripts/setup-ralph-loop.sh` start upstream with `#!/bin/bash` and a blank
   line. In the cache copy and in the marketplace clone (uncommitted change), these two lines were deleted by hand;
   `/bin` on NixOS holds only `sh`. Its `hooks/hooks.json` runs the stop hook by its path.
6. `settings.json` enables 16 marketplace entries, all `@claude-plugins-official`: superpowers, code-review,
   code-simplifier, ralph-loop, commit-commands, security-guidance, claude-md-management, serena, pr-review-toolkit,
   skill-creator, claude-code-setup, explanatory-output-style, plugin-dev, hookify, huggingface-skills,
   rust-analyzer-lsp. It also enables `cc-plugin-you-should-know@builtin`, which this design leaves alone.
7. rust-analyzer-lsp is also installed at project scope in `~/Devel/bcbl`, `~/Devel/llms/tts/burn-tts` and
   `~/Devel/llms/tts/burn-tts-latcritic`. The two burn-tts projects enable it in a git-tracked `.claude/settings.json`;
   bcbl's is untracked. Its plugin directory holds only `LICENSE` and `README.md`; its setting (command
   `rust-analyzer` for `.rs` files) lives in its marketplace entry (`strict: false`), so it has no content to update.
8. home-manager `8eb1f6c4d3ab977a0d154dd4f057cdebefaacc1e` (the revision both `/etc/nixos` and dothome lock),
   `modules/programs/claude-code/`:
   - `plugins` (attribute set, name to path or package; a subdirectory of a store path is accepted, `options.nix`
     lines 218-220) links each plugin at `<configDir>/skills/<name>` when the package version is at least 2.1.157
     (`default.nix` lines 24, 260-269). The link points to a wrapper directory whose top-level entries are symlinks
     into the source (`lib.nix` lines 59-67).
   - `package` is nullable; it is added to `home.packages` (`default.nix` line 351).
   - `configDir` is `~/.claude` while `home.stateVersion` is below 26.11 (dothome has 26.05; `options.nix` lines 76-111).
   - `settings.json` is managed only when `settings`, `marketplaces` or a disabled MCP server is declared
     (`default.nix` line 97).
   - `mcpServers` and `lspServers` go into one generated plugin, directory `claude-code-home-manager`, manifest name
     `hm` (`default.nix` lines 146-198).
9. Claude Code 2.1.337 loads a directory of `~/.claude/skills/` that holds `.claude-plugin/plugin.json` as the plugin
   `<manifest name>@skills-dir` (binary text: "plugins auto-loaded from .claude/skills/"). Its text also describes a
   precedence between two plugins of the same name; how it applies to a `@skills-dir` and a marketplace plugin of the
   same name is not verified. Its CLI has `claude plugin disable|enable <plugin> --scope user` and
   `claude plugin details <name>` (component inventory).
10. Each of the 14 plugins to link has a manifest whose `name` equals its directory name.
11. serena's plugin runs `uvx --from git+https://github.com/oraios/serena serena start-mcp-server`; `uvx` is not
    installed, so serena never starts. nixpkgs `c555305` has no serena package (neither top level nor
    `python3Packages`). The oraios/serena repository has a `flake.nix` building serena from its `uv.lock` with uv2nix
    (`packages.default`).
12. dothome reaches the system from GitHub (`/etc/nixos/flake.nix` line 12, `github:francois-caddet/dothome`), and
    home-manager runs as a NixOS module with `useGlobalPkgs = true` (lines 101-116). `/etc/nixos` is not a git
    repository and the directory belongs to root; its habit is numbered backups (`.bak-claude`, `.bak-claude2`, …,
    `.bak-claude9`).
13. home-manager's settings merge keeps no lasting backup: its snapshot is deleted when the merge ends
    (`modules/lib/generators.nix`, `mkImpureConfigMerger`).
14. nixpkgs `c555305` has Claude Code 2.1.332; the sadjow flake has 2.1.337.
15. security-guidance at `claude-plugins-official` `c976f697` (the head on 2026-12-13; read 2026-12-13, from its
    `README.md` and `hooks/`):
    - It has four checks:
      - pattern warnings when Claude edits or writes a file;
      - a model review of the diff each time Claude finishes a turn (the Stop hook);
      - an agent review after each `git commit` and `git push` that Claude runs;
      - a local search of committed lines for live keys.
    - The two model reviews run on the newest Opus by default and cost the user's tokens or subscription usage on top
      of the session (README line 166). Commits and pushes get at most 20 reviews each, per session, per hour.
    - `ENABLE_STOP_REVIEW=0` turns off only the end-of-turn review (README switch table).
    - Every hook starts through `hooks/sg-python.sh`, which runs the first working interpreter among `python3.13` down
      to `python3.10`, then `python3`.
    - The SessionStart hook runs `ensure_agent_sdk.py`. It does nothing when `claude_agent_sdk` imports in that
      interpreter (`_sdk_on_syspath`, checked before any install). Otherwise it creates a virtualenv in the plugin's
      data folder and installs the latest SDK there with pip, in the background of the session.
    - `ENABLE_STOP_REVIEW=0` alone does not stop that install: only turning off all model reviews does
      (`llm_reviews_switched_off` in `hooks/_base.py`).
    - The plugin writes a debug log to `~/.claude/security/log.txt`. Its hooks report usage numbers in their output,
      which Claude Code may add to its telemetry.
    - The commit and push review runs in the background. It wakes Claude with its findings, and its texts tell Claude
      to act on them:
      - the `rewakeMessage` of its hooks, 6 times in `hooks/hooks.json`: "address or acknowledge the findings below,
        then continue";
      - the findings preamble, "Address each, or briefly note why it doesn't apply", followed by a "Suggested fix" per
        finding: in `_format_vulns_guidance` in `hooks/llm.py` (line 1795), which `security_reminder_hook.py` also uses
        on the commit path, and in `format_findings` in `hooks/review_api.py` (lines 387-393).

      The search that found these was not exhaustive. Claude Code treats hook output as feedback from the user.
16. nixpkgs `c555305` has `python3Packages.claude-agent-sdk` 0.2.180, for Python 3.12 to 3.14:
    - It is built from Anthropic's source tag and is in cache.nixos.org. Upstream's latest is 0.2.192; nixpkgs master
      on 2026-12-13 also has 0.2.180.
    - Built from source, it has no bundled `claude` (its `_bundled` folder holds only a `.gitignore`). The SDK then
      runs the `claude` found on `PATH` (`_find_cli` in `subprocess_cli.py`).
    - Every name the plugin imports from the SDK exists in 0.2.180. This was read, not run.
    - The claude-code flake provides no SDK, at `1d5632bc` or at its head `7039c3c`.

## Decisions

1. **Scope: the shared `fcaddet` module.** Chosen by the user.
2. **Claude Code is installed by home-manager, not by the system.** dothome gets the sadjow flake as an input,
   following dothome's nixpkgs, and sets `programs.claude-code.package` from its `packages` output. No overlay: the
   package output carries its own unfree permission (fact 2), so the standalone setups evaluate, and nothing else in
   `pkgs` changes. Following nixpkgs reproduces exactly the package installed today, same store path (fact 3).
   `/etc/nixos` loses the system package, the overlay and the input. Proposed after checking, approved by the user.
3. **Plugin sources are flake inputs with `flake = false`**: `superpowers`, `claude-plugins-official`,
   `huggingface-skills`. The Anthropic plugins share one input and move together. Chosen by the user.
4. **Step 1 keeps the versions in use today (fact 4); step 2 updates.** The move and the version change are separate,
   so a difference seen after one of them has one cause. Chosen by the user.
5. **serena is packaged from its own flake, in a step of its own (step 3).** Chosen by the user.
6. **The old marketplace entries are uninstalled with `claude plugin uninstall` after the switch**, all of them
   except rust-analyzer-lsp (decision 10): 15 entries. Chosen by the user. home-manager declares no `settings`, so
   `settings.json` stays an ordinary file.
7. **The user's own files are untouched**: the skills controlled-comparison, expert-debate, heavy-jobs,
   orca-screen-reader and save-memory, the hook scripts in `~/.claude/hooks`, `CLAUDE.md`, and `skills/synced` (written
   by Claude Code). Bringing them into git is a separate project, designed later. Chosen by the user.
8. **ralph-loop is patched in Nix**: line 1 of its two scripts becomes `#!/usr/bin/env bash`. Chosen by the user.
9. **Before the uninstall, the 15 entries are disabled and the new copies tested alone**, so that a check of the new
   copies cannot be answered by the old ones; `claude plugin enable` reverts. Chosen by the user.
10. **rust-analyzer-lsp stays on the marketplace**, user-wide and in its three projects: not linked, not uninstalled;
    home-manager declares no `lspServers`. It has nothing to update (fact 7), and moving it would mean editing tracked
    files in other repositories or risking two servers in one project. Chosen by the user.
11. **The standalone setups `fcaddet` and `f_caddet` are only built here**, to prove the shared module evaluates for
    them. Switching them on their machines is outside this design. Chosen by the user.
12. **security-guidance, from step 2: the end-of-turn review off, the commit and push review on, the SDK from Nix.**
    - The user wants the commit and push review whatever its token cost, and not the end-of-turn review (fact 15).
      The pattern warnings and the key search stay on. Chosen by the user.
    - The SDK is `python3Packages.claude-agent-sdk` from dothome's nixpkgs (fact 16). Nothing is installed with pip
      or into a virtualenv.
    - The setting and the interpreter apply to this plugin's hooks only. The user's `python3`, `PATH` and
      `settings.json` are unchanged (decisions 6 and 7).
    - Proposed after checking, for the user's approval.
    - **Findings go to the user before any fix.** Every text the plugin sends Claude with review findings that tells it
      to act on them (fact 15) is rewritten to say: report these findings to the user and wait for the user's decision
      before changing any code. The rule itself is in the user's global `CLAUDE.md` ("Findings of an automated review
      go to the user before any fix"); the rewrite removes the contradicting instruction at its source. Chosen by the
      user, 2026-12-13.

## Design

### dothome, step 1

- `flake.nix` gains the inputs:
  - `claude-code`: `github:sadjow/claude-code-nix`, `inputs.nixpkgs.follows = "nixpkgs"`, locked at `1d5632bc` (the
    revision the system uses today);
  - `superpowers`: `github:obra/superpowers`, `flake = false`, locked at `8ea39819`;
  - `claude-plugins-official`: `github:anthropics/claude-plugins-official`, `flake = false`, locked at `d53f6ca4`;
  - `huggingface-skills`: `github:huggingface/skills`, `flake = false`, locked at `73246ad6`.
- A new `claude-code.nix`, given the flake inputs by `flake.nix` and imported by `homeModules.fcaddet`, sets:
  - `programs.claude-code.enable = true`;
  - `programs.claude-code.package` to the claude-code input's `packages.<system>.default`, the system taken from
    `pkgs.stdenv.hostPlatform.system`;
  - `programs.claude-code.plugins`, 14 entries, each attribute name equal to the plugin's manifest name:
    - `superpowers` and `huggingface-skills`: the root of their input;
    - from `claude-plugins-official`, the subdirectory `plugins/<name>` for code-review, code-simplifier,
      commit-commands, security-guidance, claude-md-management, pr-review-toolkit, skill-creator, claude-code-setup,
      explanatory-output-style, plugin-dev and hookify;
    - `ralph-loop`: a derivation copying `plugins/ralph-loop` and rewriting line 1 of `hooks/stop-hook.sh` and
      `scripts/setup-ralph-loop.sh` from `#!/bin/bash` to `#!/usr/bin/env bash`. The derivation fails if either line 1
      is not exactly `#!/bin/bash`, so an upstream change cannot leave a script silently unpatched.
- Not declared: `settings`, `marketplaces`, `context`, `skills`, `agents`, `commands`, `hooks`, `lspServers`,
  `mcpServers` (until step 3).

### Order of step 1

1. Commit the dothome changes locally; nothing is pushed yet.
2. Checks and captures before anything changes, all without a switch:
   - the standalone home configurations `fcaddet` and `f_caddet` build;
   - the NixOS system builds with `--override-input home-fcaddet` pointing at the local checkout;
   - the home-manager Claude Code package is `/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337`, the
     path installed today (fact 3);
   - `claude plugin details <name>@claude-plugins-official` for the 14 plugins is saved, as the reference for item 7;
   - each of the 14 linked plugin directories, compared through its links with its cache copy and ignoring `.in_use`
     and `__pycache__`, is byte-identical, except ralph-loop's two scripts; each of those two equals its upstream
     file at `d53f6ca4` with line 1 replaced, and nothing else differs. Positive control: the same comparison against
     a different revision, or a different plugin, must report differences.
3. Push dothome to GitHub, after asking the user.
4. In `/etc/nixos`, after numbered backups (`pkexec`, the directory belongs to root): remove `claude-code` from
   `environment.systemPackages`, remove the overlay line and the `claude-code` input from `flake.nix`, run
   `nix flake update home-fcaddet` (root-owned lock: `pkexec`), build the system and check that Claude Code now comes
   only from home-manager.
5. The user runs `nixos-rebuild switch`. Running sessions keep working: their store paths and the old plugin
   downloads remain.
6. Checks after the switch: `which -a claude` names only the home-manager copy, version 2.1.337; `claude plugin list`
   shows the 14 plugins as `@skills-dir`.
7. Disable and test (decision 9). Every plugin is named in full from here on, because after the switch a bare name such
   as `superpowers` matches both copies. Copy `settings.json` aside, run
   `claude plugin disable <name>@claude-plugins-official --scope user` for the 15 entries, then check:
   - `claude plugin list` shows the 14 `@skills-dir` plugins enabled and the 15 marketplace entries disabled;
     `rust-analyzer-lsp@claude-plugins-official` is still enabled;
   - `claude plugin details <name>@skills-dir` lists, for each of the 14, the same components (skill, agent, command
     and hook names) as the reference saved at item 2; the lines naming the source or the plugin id differ by nature;
   - in a new session, the skills appear under their plugin prefix (for example `superpowers:brainstorming`);
   - ralph-loop's linked `hooks/stop-hook.sh`, run by its path with its input from `/dev/null`, in a folder without
     `.claude/ralph-loop.local.md` (so no live loop is touched), exits with code 0 and no "bad interpreter".
     Positive control: the unpatched upstream file, run the same way, fails with "bad interpreter".

   If a check fails: `claude plugin enable <name>@claude-plugins-official` for the 15 entries restores the previous
   state.
8. At a moment the user chooses, after being told: check the size of `~/.claude/plugins/` and `settings.json`, take an
   archive of the folder and a copy of the file, run `claude plugin uninstall <name>@claude-plugins-official
   --scope user` for the 15 entries, then `claude plugin list` again. The uninstall also deletes each plugin's
   `~/.claude/plugins/data/<id>/` (they are empty today, and inside the archive). rust-analyzer-lsp is not touched.

Between items 5 and 7, sessions see both copies of each plugin; which one wins is not verified (fact 9). Doing item 7
soon after the switch keeps that window short.

### Step 2: the latest plugin versions

1. `nix flake update superpowers claude-plugins-official huggingface-skills`. Claude Code stays at its revision. The
   report names the release tag each new revision corresponds to, if any (superpowers: v7.1.0 today).
2. Before building, read and report to the user:
   - each plugin's skill names before and after, in particular any superpowers skill that `CLAUDE.md` cites and that
     was renamed or removed between 5.0.5 and the new version;
   - whether the 11 Anthropic plugins and ralph-loop are still at `plugins/<name>` and still self-contained, and
     whether ralph-loop's two scripts still start with `#!/bin/bash` (otherwise the patch derivation fails, by design);
   - whether any manifest asks for a Claude Code newer than 2.1.337;
   - for security-guidance (decision 12): whether its hooks still all start through `hooks/sg-python.sh`, the SDK
     version nixpkgs gives against upstream's latest, and the facts of fact 15 as read at the new revision.
3. security-guidance becomes a derivation, like ralph-loop:
   - It is a copy of `plugins/security-guidance` whose hooks all run with `ENABLE_STOP_REVIEW=0`.
   - They run under a Python from dothome's nixpkgs that has `claude-agent-sdk`, whatever interpreters are on `PATH`.
   - The derivation fails if the upstream files no longer have the shape the patch expects, so an upstream change
     cannot leave a hook running another Python, or the end-of-turn review back on.
   - The commit reviewer runs the Claude Code that home-manager installs.
   - The texts that tell Claude to act on findings are rewritten (decision 12). Before the patch is written, the plan
     reads the code at the new revision for every such text, not only those fact 15 lists. The derivation fails if a
     text it rewrites is not found exactly as expected.
   - How the patch reaches every hook is settled in the plan.
4. Then the same build checks, push (after asking), `nix flake update home-fcaddet`, the user's switch, and a new
   session confirming the skills under their names.
5. security-guidance checks (decision 12):
   - **Before the switch, on the built plugin:** every hook command reaches the Nix Python with
     `ENABLE_STOP_REVIEW=0`, and `claude_agent_sdk` imports in that Python. `ensure_agent_sdk.py`, run with a scratch
     data folder, finds the SDK and installs nothing. The end-of-turn review does not run; this is shown without a
     model call. The built plugin holds none of the old instructions to act on findings, and the new text is where
     each one was; a planted change to one of the upstream texts makes the derivation fail.
   - **After the switch:** the first new session creates no `agent-sdk-*` entry, either in
     `~/.claude/plugins/data/` or in `~/.claude/security/`.
   - **Once:** a commit review runs to its end with the Nix SDK, in a scratch repository. It costs one review. If it
     cannot be made to work with SDK 0.2.180, the work stops and the user decides.

### Step 3: serena

1. Add `github:oraios/serena` as an input. Whether it follows nixpkgs is decided in the plan after measuring its build
   both ways.
2. Declare `programs.claude-code.mcpServers.serena` with the Nix-built `serena` as command and the arguments read from
   `external_plugins/serena/.mcp.json` at the pinned `claude-plugins-official` revision (today: `start-mcp-server`).
   This creates the generated plugin `claude-code-home-manager` (fact 8): 15 `@skills-dir` entries from then on.
3. Check that the server starts and that its tools appear in a new session (named `mcp__plugin_hm_serena__…`).
4. To check: whether serena downloads language servers itself at run time, a download the flake would not pin.
5. Its tools are offered in every session.

## Checks and failures

Each check reports passed, failed or could not run. A failure, or a check that could not run, stops the work: no next
step, and the output goes to the user. Nothing is retried until it turns green.

## Undo

- Before the disable (step 1, item 7): `nixos-rebuild switch --rollback` restores the system Claude Code and removes
  the home-manager package and links in one go; the old marketplace plugins are still installed and enabled. dothome:
  `git revert`. `/etc/nixos`: the numbered backups.
- The disable is undone by `claude plugin enable <name>@claude-plugins-official` for the same 15 entries, or by
  putting back the copy of `settings.json`.
- The uninstall is the one step a rollback cannot undo. The archive of `~/.claude/plugins/` and the copy of
  `settings.json` taken just before it restore the previous state; this is why the item 7 checks must pass before the
  uninstall is offered.

## Out of scope

- The user's own skills, hooks and `CLAUDE.md` (decision 7).
- rust-analyzer-lsp, which stays on the marketplace (decision 10).
- Switching the standalone setups on their machines (decision 11).
- Updating Claude Code itself (`nix flake update claude-code` can be done at any time, separately).
- The marketplace registration (`extraKnownMarketplaces`, `known_marketplaces.json`) stays as it is.
