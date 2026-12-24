# Claude Code and its plugins, pinned in home-manager

Date: 2026-12-12, revised 2026-12-13 after the first written-form review. Status: design approved by the user section
by section, plus four decisions taken after the review (decisions 8 to 11); written form approved by the user
(`eac837d`). Amended 2026-12-13 for security-guidance (facts 15 and 16, decision 12, step 2 items 2, 3 and 5): the
amendment passed four review rounds and was approved by the user on 2026-12-13 (`b26a941`). Step 2 item 2 then got
one more report item, asked for by the user on 2026-12-13: new or changed skills, agent prompts, commands and
hook-injected texts that contradict the user's `CLAUDE.md`. Amended 2026-12-14, as the user decided after the third
review of the phase 2 plan: in step 2 item 2, which rules the texts are compared with, what is read whole and who
reads; in step 2 item 5, the log line where the commit review's metrics are read. This amendment passed two review
rounds and was approved by the user on 2026-12-14 (`e6e7716`). Amended 2026-12-15, as the user decided after fact 9's
precedence was measured: fact 9, decision 9 (the 15 entries deleted, not disabled), step 1 items 6 to 8 and the undo;
and in decision 6, the rules for `settings.json`, which another session edits too. Item 7's check of the repositories'
own settings is an addition that follows from fact 9, not part of the user's choice itself. This amendment went
through three review rounds; the third found one issue, fixed here. It was approved by the user on 2026-12-15
(`688f76b`). Amended again on 2026-12-15, as the user decided after the review of the ralph-loop patch: decision 8
now covers every declared plugin, not only ralph-loop's two scripts (fact 17; in step 1, the design, item 2 and the
checks after the switch; step 2 item 2; step 3 item 2). It passed three review rounds; the third found one issue,
fixed here. It was approved by the user on 2026-12-15 (`c455c09`), with its three scope choices: markdown examples
left as they are, store paths inside scripts and Nix-built programs run by name allowed, and `hooks/run-hook.cmd`
named and pinned. Amended on 2026-12-16, after the review of the phase 2 plan: decision 8's known limits and the rule
that goes with them, written here for the first time; decisions 13 (the build refuses what `programs.claude-code`
would add outside decision 8's check) and 14 (plugin-guard), decided by the user that day, with the parts the user
left to the lead of this work ("I let you decide") marked as such; and what follows from them in step 2, step 3 item
2, the undo and the out-of-scope list. Approved by the user that day (`4056866`). Amended again the same day, after
the plan's check against it: step 2 item 5 records plugin-guard from the commit session's debug log, since the inner
reviewer's transcript cannot show it (the user's decision), and says what trials showed that day: the inner reviewer,
as security-guidance starts it, is expected to load none of the linked plugins. Approved by the user on 2026-12-17
(`66d6da5`). Amended on 2026-12-18, at the report of the phase 2 plan's Task 8, as the user decided that day: facts
15 and 16 as read at the revisions locked on 2026-12-18; in decision 8, the files its derivation patches (huggingface-
skills' file is gone; superpowers' `hooks/session-start` now starts with `#!/bin/sh`), `hooks/run-hook.cmd` reviewed
and pinned again, and the hook keys `shell` and `powershell`; and in step 2 item 3, the prompt hook's time limit.
Approved by the user that day (`e6f1385`). Amended again the same day, after the plan's revision for it read three
more places that start the SDK install at `03ee161f`: fact 15 lists them. Approved by the user that day (`7f9834e`).
Amended a third time the same day, after the review of `hooks/run-hook.cmd`: decision 8 records what it found, the
user's decision to accept it, and how Claude Code 2.1.337 uses a hook's `shell` and `powershell` keys. Approved by
the user that day (`0e26a89`).

## Problem

No Claude Code plugin has updated since March 2026. Claude Code comes from the sadjow/claude-code-nix flake, whose
wrapper sets `DISABLE_AUTOUPDATER=1`; Claude Code 2.1.337 then says: "the auto-updater is off, so plugins update only
with FORCE_AUTOUPDATE_PLUGINS=1 and "autoUpdate": true". The goal is to declare Claude Code and its plugins in
home-manager, each pinned to a revision recorded in `flake.lock`, so that an update is a deliberate `nix flake update`.

## Verified facts

Each was read on 2026-12-12 or 2026-12-13 at the revision named, unless it says otherwise (facts 9 and 17; fact
15, read again on 2026-12-18).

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
   `<manifest name>@skills-dir` (binary text: "plugins auto-loaded from .claude/skills/"). Its CLI has
   `claude plugin disable|enable <plugin> --scope user` and `claude plugin details <name>` (component inventory), and
   no command that deletes a plugin's entry from `settings.json` without uninstalling the plugin (searched in
   `claude plugin --help` and `claude plugin disable --help`, read in a scratch configuration on 2026-12-15; no
   capture was kept, so the plan captures both again with its evidence).
   **Precedence, measured on 2026-12-15** (four times independently, in scratch configurations without network:
   `HOME` and `CLAUDE_CONFIG_DIR` pointed at copies of the plugin folders, with a `settings.json` written for the
   test):
   - While `settings.json` has an `enabledPlugins` entry for an installed marketplace plugin, `true` or `false`, that
     plugin takes the name: the `@skills-dir` copy of the same name is listed "Not loaded — the name … is already
     taken by an installed plugin (…), which takes precedence", and `claude plugin details <name>@skills-dir` says
     not found. So a disabled marketplace plugin still hides the new copy; explicit `<name>@skills-dir: true`
     entries, measured beside `false` marketplace entries, change nothing.
   - The `@skills-dir` copy loads once the entry is deleted, the marketplace plugin staying installed (it is then
     listed as disabled, and `claude plugin details <name>@claude-plugins-official` says not found), or once the
     marketplace plugin is uninstalled.
   - `claude plugin enable <name>@claude-plugins-official --scope user` writes the entry back as `true`, and the
     marketplace copy takes the name again.
   - In the binary, the names taken by marketplace plugins are collected without a check of `enabled`, unlike the
     two other cases the same function handles (plugins loaded with `--plugin-dir`, and synced copies).
   - A `false` entry left after the plugin's install record is gone still takes the name for the 12 linked plugins
     whose source is a folder of the marketplace (all but superpowers and huggingface-skills; serena, the 13th such
     entry, has no `@skills-dir` copy). `claude plugin list` then leaves the marketplace plugin out of its installed
     plugins (text and `--json`), while the `@skills-dir` line still says its name is taken by it.
   - Inferred, not measured: an entry in a repository's own settings (`.claude/settings.json` or
     `.claude/settings.local.json`) takes the name in that repository only, and an uninstall run from another folder
     does not see it.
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
15. security-guidance at `claude-plugins-official` `03ee161f` (the revision locked on 2026-12-18), from its
    `README.md` and `hooks/`. First read at `c976f697` (the head on 2026-12-13) on 2026-12-13, read again at
    `03ee161f` on 2026-12-18; the line numbers below are those of `03ee161f`:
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
    - `ensure_agent_sdk.py` installs the SDK. It does nothing when `claude_agent_sdk` imports in that interpreter
      (`_sdk_on_syspath`, checked before any install). At `03ee161f` (not at `c976f697`) it also does nothing when
      no review can run (no credential, cloud provider or gateway sign-in) and no SDK is installed yet, unless the
      PostToolUse hook started it for a session known to be able to run a review, which passes `--review-can-run`
      (`SKIP_NO_CREDENTIALS`, `ensure_agent_sdk.py` lines 113 and 1140; `security_reminder_hook.py` lines 3882 and
      3940). Otherwise it creates a virtualenv and installs the latest SDK there with pip. The virtualenv goes in the
      plugin's data folder when Claude Code gives one (`CLAUDE_PLUGIN_DATA`, `~/.claude/plugins/data/<plugin id with
      "@" as "-">/`), otherwise in `~/.claude/security/` (`agent_sdk_dir` in `hooks/_base.py`). Whether Claude Code
      gives the `@skills-dir` copy a data folder is not verified. These start it:
      - the SessionStart hook, in the background of the session;
      - every PostToolUse hook, through `_maybe_bootstrap_agent_sdk_async` (`security_reminder_hook.py` lines
        3839-3887, called at line 3940). When the SDK does not import, this starts it detached, in a session of its
        own: at most once every 5 minutes when the session is known to be able to run a review, once per session
        when that is not known yet, and never when it is known that no review can run (`llm.known_to_review`,
        lines 3937-3940). At `c976f697` it ran at most once every 5 minutes, whatever the credentials. It is not
        limited to remote setups;
      - at `03ee161f` (not at `c976f697`), the commit review, the push review and the Stop hook, through
        `_llm_review_off` (line 516), which each of them calls (lines 2237, 2781 and 3366): when model reviews are on
        and a review can run, it calls `_maybe_bootstrap_agent_sdk_async` without a session (line 525), so at most
        once every 5 minutes. The Stop hook calls it before its own switch (`ENABLE_STOP_REVIEW`, lines 3378-3381),
        so also when the end-of-turn review is off. Read on 2026-12-18 during the phase 2 plan's revision, and
        checked by the lead.
    - `ENABLE_STOP_REVIEW=0` alone does not stop that install: only turning off all model reviews does
      (`llm_reviews_switched_off` in `hooks/_base.py`).
    - The UserPromptSubmit hook is marked `"holdsTools": true`. Upstream, that lets the prompt go to the model without
      waiting for the hook. Claude Code 2.1.337 honours the mark only for security-guidance from an official
      marketplace: `hNe(pluginId)` requires the name `security-guidance`, and `Xwe` accepts only marketplaces of the
      official set, which does not include `skills-dir`. This was read in the program, not run. In the copy
      home-manager links, the hook would therefore make each prompt wait:
      - It starts Python and takes a git snapshot of the repository (`handle_user_prompt_submit`,
        `security_reminder_hook.py` lines 914-947). With `ENABLE_STOP_REVIEW=0`, only the turn baseline is taken.
      - The baseline is also read by the pattern warnings on Write, to skip patterns a file held before the turn,
        except `github_actions_workflow`, which the baseline never excuses (lines 4045-4059). At `c976f697` the same
        rule was excepted, as the only path rule: it then matched any edit of a workflow file by its path; at
        `03ee161f` it matches only workflow text that puts an outsider's text or code to use (`patterns.py` lines
        125-128, and the new `workflow_patterns.py`).
      - The plugin's own comment puts a worktree walk at 2-5 s in a very large repository (line 952). Measured on
        2026-12-18 on copies of the user's three largest work trees (the phase 2 plan's Task 7a; the third a full
        checkout of a tree the user keeps sparse; the file cache's state not measured): about 0.19 to 0.25 s a
        prompt once git's index is refreshed, 0.63 s in a fresh copy of nixpkgs before that, and 1.5 s once.
      - The background wake-up (`asyncRewake`) has no such plugin gate.
    - The commit reviewer's `claude`: the plugin first tries `SG_AGENTIC_CLI_PATH`, `CLAUDE_CODE_EXECPATH` and fixed
      paths such as `~/.local/bin/claude` (`_user_cli_path`, `llm.py` lines 1012-1038). Only then does the SDK search
      `PATH`.
    - The plugin writes a debug log to `~/.claude/security/log.txt`. Its hooks report usage numbers in their output,
      which Claude Code may add to its telemetry.
    - The commit and push review runs in the background. It wakes Claude with its findings. Claude Code treats hook
      output as feedback from the user. Three kinds of text tell Claude to act on findings:
      - The plugin's fixed framing texts:
        - the `rewakeMessage` of its hooks in `hooks/hooks.json`: "address or acknowledge the findings below, then
          continue". It appears five times for commit, push and `gt`, and once for Stop;
        - the findings preamble, "Address each, or briefly note why it doesn't apply", in `_format_vulns_guidance` in
          `hooks/llm.py` (line 1820). Both review paths and the hook's commit and push paths use it;
        - `CONTINUATION_SUFFIX` (`security_reminder_hook.py` lines 228-233): "After addressing or acknowledging this
          finding, continue with the user's original request". It is appended to every commit and push finding.
        - Others are reached only by the end-of-turn review: `NO_EDIT_RECORD_NOTE` (lines 241-249) and the Stop
          `rewakeMessage`.
        - `format_findings` in `hooks/review_api.py` (lines 389-395) holds the same preamble, but no hook calls it.
      - The per-finding suggestions:
        - a "Suggested fix" line under each finding, written by the reviewer model itself (`llm.py` line 1829);
        - for live keys, the plugin's own fix texts (`key_scan.py` lines 335-345). If the commit is not pushed, they
          say to amend it, or to take the key out with a fixup commit and a rebase.
      - About 48 pattern-warning reminders, sent while Claude edits a file, for example "Use AES-256-GCM." (counted
        at `c976f697`, not counted again).
    - A commit review races a single-request review that starts after 180 s (`security_reminder_hook.py` lines
      1703-1797).
16. nixpkgs `c555305` has `python3Packages.claude-agent-sdk` 0.2.180:
    - It is there for Python 3.12 to 3.15; 3.11 refuses it. `python3` there is 3.14.10, so `python3Packages` means
      3.14.
    - It is built from Anthropic's source tag. The 3.13 and 3.14 builds are in cache.nixos.org; the 3.12 and 3.15
      builds are not.
    - Upstream's latest was 0.2.192 on 2026-12-13 and is 0.2.199 on 2026-12-18; nixpkgs master on 2026-12-13 also
      had 0.2.180.
    - Built from source, it has no bundled `claude` (its `_bundled` folder holds only a `.gitignore`). When the plugin
      passes no path (fact 15), the SDK runs the `claude` found on `PATH` (`_find_cli` in `subprocess_cli.py`).
    - Every name the plugin imports from the SDK exists in 0.2.180. This was read, not run.
    - The claude-code flake provides no SDK, at `1d5632bc` or at its head `7039c3c`.
17. At the pinned revisions of fact 4 (read 2026-12-15), 83 files of the 14 plugins start with a `#!` line: 70 with
    `#!/usr/bin/env` (bash, python3, `-S uv run`, tsx, node) and 13 with `#!/bin/bash`:
    - ralph-loop, 2: `hooks/stop-hook.sh` and `scripts/setup-ralph-loop.sh` (fact 5);
    - plugin-dev, 10, all executable, run when one of its skills says so:
      `skills/agent-development/scripts/validate-agent.sh`; in `skills/hook-development/`, `examples/load-context.sh`,
      `examples/validate-bash.sh`, `examples/validate-write.sh`, `scripts/hook-linter.sh`, `scripts/test-hook.sh`
      and `scripts/validate-hook-schema.sh`; in `skills/plugin-settings/`, `examples/read-settings-hook.sh`,
      `scripts/parse-frontmatter.sh` and `scripts/validate-settings.sh`;
    - huggingface-skills, 1, not executable:
      `skills/hugging-face-tool-builder/references/find_models_by_paper.sh`.

    No hook command starts with an absolute path. Each starts with `python3` (hookify, security-guidance) or with a
    file of the plugin itself (`${CLAUDE_PLUGIN_ROOT}/…`):
    - explanatory-output-style's `hooks-handlers/session-start.sh`, line 1 `#!/usr/bin/env bash`;
    - ralph-loop's `hooks/stop-hook.sh`, line 1 `#!/bin/bash` until patched;
    - superpowers' `hooks/run-hook.cmd`, a Windows and Unix polyglot with no `#!` line, which the shell runs itself.
      Its Unix part runs `exec bash …`, by name.

    The only MCP server is huggingface-skills', a URL. The commands Claude Code runs from markdown (``!`…` `` lines
    and ```` ```! ```` blocks, such as ralph-loop's `commands/ralph-loop.md` and commit-commands' `git` lines) start
    with a program name or a plugin file. Elsewhere in markdown, `#!/bin/bash` and `/bin/sh` appear in examples and
    mentions, text Claude reads and not files run: plugin-dev 55 lines, claude-code-setup 1, huggingface-skills 2,
    and a few mentions in superpowers' release notes and ralph-loop's README.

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
   `settings.json` stays an ordinary file. Another session, alif-b1, edits that file too: each side announces each
   change it makes by the file's sha256 before and after (never its content), checks the file against the last
   announced value before changing it, and never puts a copy back over a file that changed after the copy. Decided
   by the user on 2026-12-15.
7. **The user's own files are untouched**: the skills controlled-comparison, expert-debate, heavy-jobs,
   measurement-analysis, orca-screen-reader, save-knowledge-and-skills (save-memory until 2026-12-24) and
   tests-and-guards, the folders `~/.claude/rules` and `~/.claude/rule-evidence`, the hook scripts in `~/.claude/hooks`,
   `CLAUDE.md`, and `skills/synced` (written by Claude Code). Bringing them into git is a separate project, designed later. Chosen by the user.
8. **No declared plugin starts a program by its absolute path, except through `/usr/bin/env`.** Chosen by the user:
   for ralph-loop's two scripts on 2026-12-13, for every plugin on 2026-12-15.
   - Every file of a declared plugin whose line 1 is a `#!` line has `#!/usr/bin/env PROGRAM…`.
   - Every command a plugin has Claude Code run starts with a program name, `/usr/bin/env`, or a file of the plugin
     itself (`${CLAUDE_PLUGIN_ROOT}/…`), quotes aside. These are the hook commands (`hooks/hooks.json`, or the file
     the manifest names, and the manifest's `hooks`), the MCP server commands (`.mcp.json` and the manifest's
     `mcpServers`), and the ``!`…` `` lines and ```` ```! ```` blocks of `commands/*.md` and of each `SKILL.md`. Files
     for other tools, such as superpowers' `hooks/hooks-cursor.json` for Cursor, are not read.
   - The check fails closed on the other components of Claude Code 2.1.337 known to run commands, or that may:
     LSP servers (`.lsp.json`, the manifest's `lspServers`), monitors (`monitors/monitors.json`, the manifest's
     `monitors` or `experimental.monitors`), workflows (`workflows/`, the manifest's `workflows`), and `hooks`,
     `mcpServers` or `shell` in the frontmatter of a skill, an agent or a command. None of the 14 has one today; a
     plugin that has one does not build, and the user decides.
   - When a command's first word, quotes aside, is a file of the plugin, that file must have a `#!/usr/bin/env`
     line 1, or be named as one without a `#!` line. Today only superpowers' `hooks/run-hook.cmd` (fact 17) is named,
     exempted by name and pinned by its sha256: if upstream changes it, the build fails and the user decides, as for
     a named file's line 1. The check does not parse its body. It changed at the revision locked on 2026-12-18 (its
     sha256 is now `3facdb14c66696caeb49aa2e4ef7cac52a5f6dd54ede160e1239452d3c44cdf4`): its Unix part now picks a
     shell, `$BASH`, else `bash`, `zsh` or `sh` by name, else `/bin/sh` by its path, and runs the named script
     through it. The user decided on 2026-12-18 to have its new body reviewed against this decision and to pin it
     again; if the review finds a break, the user decides before the pin. The review, the same day, found a break by
     the letter: Claude Code 2.1.337 runs every hook command given without `args` on Linux through `/bin/sh -c`,
     `/bin/sh` here being bash, so the file's first branch takes `$BASH`, which is `/bin/sh`, and starts `/bin/sh`
     again by that path to run the script, the same program Claude Code itself runs the hook with; its last branch
     names `/bin/sh` by its path too, and cannot be reached here. NixOS provides `/bin/sh` while its shell environment
     is on, the default (`environment.shell.enable`; `environment.binsh`, linked at each activation; the bashless
     profile turns it off), and it is on here. The user accepted it the same day ("If this path exists, we don't have
     to patch it"): the file is pinned with this body, unpatched, and the pin stops the build if upstream changes it.
   - A command hook's `shell` key, which Claude Code 2.1.337 knows, must name a shell by its name, not by a path. On
     Linux, Claude Code 2.1.337 uses it only to choose between PowerShell (`powershell`) and the rest, which, if given
     without `args`, it runs through `/bin/sh -c` whatever the value (read in the program on 2026-12-18). Its
     `powershell` key, the same command for Windows, is not in Claude Code 2.1.337's schema, which drops it unread
     (read on 2026-12-18): it is accepted as a key that never runs here, as the user decided it would be if Claude
     Code ignores it. Both keys came with superpowers' SessionStart hook at the revision locked on 2026-12-18
     (`"shell": "bash"`); decided by the user on 2026-12-18.
   - Where upstream breaks the rule, a derivation rewrites line 1 of the files it names from exactly `#!/bin/bash` to
     `#!/usr/bin/env bash`, or from exactly `#!/bin/sh` to `#!/usr/bin/env sh`. Each named file has one expected
     line 1, named with it, and only that line is rewritten. At phase 1's revisions these were
     fact 17's 13 files. From the revisions locked on 2026-12-18 (the user's decisions of that day): ralph-loop's 2
     and plugin-dev's 10, unchanged, and superpowers' `hooks/session-start`, whose line 1 is now `#!/bin/sh` (it was
     `#!/usr/bin/env bash`). huggingface-skills' file is gone with its skill, so huggingface-skills has none.
   - The home configuration does not build if a declared plugin breaks the rule: a named file whose line 1 is not
     exactly the line 1 named for it (`#!/bin/bash` for ralph-loop's and plugin-dev's files, `#!/bin/sh` for
     superpowers' `hooks/session-start`), or any other file or command that breaks it, such as a new script an
     update brings. The message names the file, and the user decides.
   - The rule is about how a plugin's files and commands start. A Nix store path inside a script, such as the Python
     that security-guidance's launcher runs (decision 12), is allowed, and so are programs that Nix builds and a
     plugin runs by name, such as serena's wrapper (step 3), whose own line 1 is a store path, and superpowers'
     `hooks/run-hook.cmd` starting `/bin/sh` through `$BASH`, accepted by the user on 2026-12-18 (above). Examples and
     mentions in markdown that Claude Code does not run are text, and are left as they are.
   - **Known limits, and the rule that comes with them.** The user decided on 2026-12-15 that they stay known
     limits for the 14 plugins.
     - What the check reads: one program per command text. Its lists of keys, events and places come from Claude
       Code 2.1.337.
     - What it does not see:
       - a later command after `&&`, `||`, `|`, `;`, a lone `&` or a line break, or inside `$(…)`, `<(…)`, `>(…)`
         or backticks;
       - the later lines of a ```` ```! ```` block;
       - a command in a group, after a negation, or after a shell keyword such as `if` or `for`;
       - the program after a wrapper (`env /bin/sh`, `bash -c '/bin/sh'`), or run by `eval`, `source`, `.`,
         `builtin` or `coproc`;
       - code given inline to an interpreter (`python3 -c`);
       - a `#!/usr/bin/env` line whose program word holds a `/`, or comes after an assignment, a variable or an
         option's argument;
       - what a Claude Code other than 2.1.337 adds. This one is a real gap, to be fixed when there is time or when
         it matters.
     - What was found: none of the 14 hides a program started by an absolute path in these ways, at phase 1's
       revisions or at the upstream heads of 2026-12-15. Five command texts do have one of these forms, the same at
       both revisions, all starting programs by name: `!` lines of plugin-dev's
       `skills/command-development/SKILL.md` (lines 811, 828, 848, 849 and 863), with `|`, `&&` or `||` before
       `grep` or `echo`.
     - The rule: no plugin beyond the 14 (the user's decision of 2026-12-15), and no MCP server, LSP server or skill
       through `programs.claude-code` (in `claude-code.nix`'s comment since phase 1's Task 8 review, `9e54514`;
       made the build's rule by the user on 2026-12-16, decision 13), is added before the check handles them. The
       one exception is plugin-guard, decided on 2026-12-16 by the lead of this work under the user's delegation
       (decision 14).
     - An update of the 14 lists the command texts in these forms that its rules recognise, and each
       `#!/usr/bin/env` line whose program word holds a `/` or a variable, each marked new or already present, and
       fails on none of them (the user's decision of 2026-12-15; step 2 item 2). Its rules are the plan's, with exact
       lists of wrappers, shells and interpreters; a form outside them, and the version gap, are not listed.
9. **Before the uninstall, the 15 entries are deleted from `settings.json` and the new copies tested alone**, so that a
   check of the new copies cannot be answered by the old ones; the old plugins stay installed until step 1 item 8, and
   `claude plugin enable` reverts. The entries are deleted, not disabled, because a disabled entry still hides the new
   copy (fact 9); Claude Code has no command for it, so a script deletes the 15 keys from `enabledPlugins`. The script
   stops, changing nothing, unless each of the 15 keys is there; it checks the file's sha256 again just before
   replacing it; the new file keeps every other key and value and the file's mode, and differs from the old one only
   by the 15 keys. Chosen by the user on 2026-12-15, in place of the disable chosen first.
10. **rust-analyzer-lsp stays on the marketplace**, user-wide and in its three projects: not linked, not uninstalled;
    home-manager declares no `lspServers`. It has nothing to update (fact 7), and moving it would mean editing tracked
    files in other repositories or risking two servers in one project. Chosen by the user.
11. **The standalone setups `fcaddet` and `f_caddet` are only built here**, to prove the shared module evaluates for
    them. Switching them on their machines is outside this design. Chosen by the user.
12. **security-guidance, from step 2: the end-of-turn review off, the commit and push review on, the SDK from Nix.**
    - The user wants the commit and push review whatever its token cost, and not the end-of-turn review (fact 15).
      The pattern warnings and the key search stay on. Chosen by the user.
    - The SDK is `claude-agent-sdk` from the nixpkgs that home-manager's `pkgs` gives: the system's through
      `useGlobalPkgs` (fact 12), dothome's in the standalone setups. Both are `c555305` today (fact 16). Nothing is
      installed with pip or into a virtualenv.
    - The setting and the interpreter apply to this plugin's hooks only. The user's `python3`, `PATH` and
      `settings.json` are unchanged (decisions 6 and 7).
    - Proposed after checking, for the user's approval.
    - **Findings go to the user before any fix.** Chosen by the user, 2026-12-13, with this meaning and scope:
      - **Meaning:** Claude reports the findings to the user at once, each with its file, line, claim and Claude's
        reading of it. It changes no code and no commit to address them unless the user asks, and otherwise goes on
        with what it was doing. Its work does not stop.
      - **Rewritten:** the plugin's fixed framing texts (fact 15). Their instruction to address the findings becomes
        the new text: "Report these findings to the user now, each with its file, line, what it claims and your
        reading of it. Do not change any code or any commit to address them unless the user asks you to. Then
        continue with the user's original request, or keep waiting for their reply." "Any commit" covers the amend
        and rebase that the live-key suggestions ask for. What is replaced in each text:
        - each `rewakeMessage` in `hooks/hooks.json`: the whole value;
        - the findings preamble, in `hooks/llm.py` and `hooks/review_api.py`: from "Address each" to the end of the
          string, including "Valid reasons to proceed without changes …" and "Do not dismiss findings …". The new
          text takes its place and ends with the colon that leads into the list;
        - `CONTINUATION_SUFFIX`: the whole text after its leading blank line;
        - `NO_EDIT_RECORD_NOTE`: its last sentence, "If it is your change, handle the finding as usual.", becomes "If
          it is your change, report it the same way and do not fix it unless the user asks you to."

        This includes the texts reached only by the end-of-turn review and by `format_findings`, so that the built
        plugin holds none of the old instructions.
      - **Left as they are:** the per-finding suggestions (the model's "Suggested fix" and the live-key fix texts).
        Under the new framing they are suggestions to report, not instructions to follow.
      - **Out of the rule:** the pattern warnings. They concern the edit Claude is making at that moment and wake no
        one.
      - The rule itself is in the user's global `CLAUDE.md` ("Findings of an automated review go to the user before any
        fix"). The rewrite removes the contradicting instruction at its source.
    - **The prompt hook is measured first.** In the copy home-manager links, the UserPromptSubmit hook makes each
      prompt wait (fact 15). Before anything is built, its time is measured on copies of the user's largest
      repositories. The user then chooses: keep it, drop it from the linked copy, or keep it with a time limit.
      Chosen by the user, 2026-12-13. The user chose a time limit of 5 seconds on 2026-12-18 (step 2 item 3).
13. **The build refuses whatever `programs.claude-code` would add outside decision 8's check.** Chosen by the user on
    2026-12-16: the rule of decision 8 that `claude-code.nix` stated only as a comment is enforced by home-manager
    assertions in the module, and they cover every option of `programs.claude-code` that makes home-manager link or
    start something Claude Code would load or run, and the keys of its `settings` that make Claude Code run a command.
    Each refusal names its option or key:
    - a plugin that is not one of the trees decision 8's check builds, compared by store path, so that a value under
      one of the declared names that bypasses the check is refused too;
    - any entry of `mcpServers`, `lspServers`, `skills`, `hooks`, `agents`, `commands`, `outputStyles`, `rules` and
      `marketplaces`, any folder in `hooksDir`, `agentsDir`, `commandsDir` and `rulesDir`, and `enableMcpIntegration`
      set to true. home-manager links the MCP and LSP servers into a plugin of its own, which decision 8's check does
      not read today (step 3 item 2 would have it read);
    - any of the 24 keys of `settings` that make Claude Code 2.1.337 run a command, or load a plugin, a marketplace
      or an MCP server, read in the settings schema the binary carries and in Claude Code's documentation: among
      them `hooks`, `statusLine`, `apiKeyHelper`, `enabledPlugins`, `extraKnownMarketplaces` and `env`, which can set
      a prefix that wraps every command Claude Code starts. The phase 2 plan lists the 24, and the keys read and left
      off.

    Not refused: `context` (the text written as `CLAUDE.md`, which runs nothing), `package` (Claude Code itself),
    `configDir` and `mutableSettings` (where and how home-manager writes its files), and the other keys of
    `settings`. Today both home configurations leave every refused option empty. The assertions are in the module,
    so they hold in the two standalone configurations and in the NixOS system alike. The 24 keys share decision 8's
    version limit: a key a later Claude Code adds would pass, so the list is read again in the schema and
    documentation of a newer Claude Code before the module installs it. An assertion, or one key of the list, is
    lifted only by the user's decision, later: one edit of `claude-code.nix` takes it out, the same commit updates its
    test, and the commit's message records the decision. Declaring the user's settings in home-manager later remains a
    separate change (decision 6); a plugin of the user's own would go in `claude-code/plugins.nix`, through decision
    8's check and its rule.
14. **plugin-guard warns about plugins outside decision 8's check; no managed settings.** Chosen by the user on
    2026-12-16, among the options reported that day: a check run from a terminal, `check-plugin-list.sh steady`, and
    a SessionStart hook in a 15th plugin that dothome owns, plugin-guard. `/etc/nixos` does not change.
    - Both apply one rule to what `claude plugin list --json` prints, with the names of the plugins dothome declares.
      Allowed: the built-in plugins (`@builtin`); the plugins synced from claude.ai (`@synced`);
      `rust-analyzer-lsp@claude-plugins-official` (decision 10), at any scope and in any number of projects; and each
      declared plugin's `@skills-dir` row at user scope. A problem: any other marketplace plugin, enabled or not; a
      skills-directory plugin dothome does not declare, or a second copy of a declared one in a project; a plugin
      given on the command line; a row that names no source; and a declared plugin without exactly one `@skills-dir`
      row at user scope, enabled and without an error, plugin-guard itself included.
    - The hook warns and never stops a session: what it finds is the user's to remove. It prints nothing when all is
      well; otherwise one message that Claude Code shows the user, naming plugin ids, scopes and reasons only, never a
      path, an error text, a project or a setting. When it cannot check, it says so. It runs only programs given by
      their store paths (the Claude Code home-manager installs, jq, `timeout`), and bash through `#!/usr/bin/env`
      (decision 8). Its time limit for the list, with the second after it in which `timeout` kills, stays below the
      hook's own timeout, so that it can still say it gave up; its test checks this.
    - The plugins synced from claude.ai are plugins the user enabled on claude.ai, which Claude Code downloads to
      `~/.claude/plugins/synced` and loads in every session. They stay allowed (the user's choice, "Allow all
      synced"), with a known limit: such a plugin can carry hooks or MCP servers that decision 8's check never reads,
      and plugin-guard does not warn about it. The setting `syncClaudeAiPlugins: false` turns the sync off; decision
      13 does not refuse it.
    - Its cost: Claude Code runs SessionStart hooks when a session starts, resumes, is cleared, compacted or forked.
      Each run is one `claude plugin list --json` and one jq, and sends Claude Code's telemetry event for that command
      unless telemetry is off. The list alone took 0.57 to 0.63 s in the user's home (ten runs, 2026-12-16).
      Sessions that other programs start pay it too, such as security-guidance's commit reviewer. The hook is timed in
      a scratch home before the switch and in the user's home after it.
    - plugin-guard is the one exception to decision 8's rule of 2026-12-15 (no plugin beyond the 14 before the check
      handles its known limits). The user agreed to a 15th plugin that dothome owns; that it is the one exception was
      decided by the lead of this work under the user's delegation ("I let you decide"): its one hook command has no
      chain and no wrapper, and its one file with a `#!` line has `#!/usr/bin/env bash`, so none of the known limits
      applies to it. It goes through decision 8's check and decision 13's assertions like every declared plugin.
    - Left out: Claude Code's managed settings, `/etc/claude-code/managed-settings.json` written through
      `environment.etc` in `/etc/nixos`, with `strictKnownMarketplaces` set to the official marketplace and the
      skills directory. They would stop a plugin of another marketplace before its download, where plugin-guard warns
      once it is listed, but would not catch a second plugin of the official marketplace itself, which plugin-guard
      does. They would also cut off every other marketplace (none is in use today), be a system change outside
      dothome that every undo would have to name, and make this machine one with managed settings, whose effects in
      Claude Code were not mapped.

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
      explanatory-output-style, plugin-dev, hookify and ralph-loop;
    - `ralph-loop`, `plugin-dev` and `huggingface-skills` are copies whose files listed in fact 17 have line 1
      rewritten from `#!/bin/bash` to `#!/usr/bin/env bash` (decision 8). The copy fails to build if a listed file is
      missing or its line 1 is not exactly `#!/bin/bash`, so an upstream change cannot leave a listed file silently
      unpatched. Each of the three copies has these refusals seen red: a listed file missing, and a line 1 that is
      not exactly `#!/bin/bash`, a carriage return included;
    - every one of the 14 passes decision 8's check, which fails the build on any other file or command that breaks
      the rule, a new upstream script included.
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
     and `__pycache__`, is byte-identical, except the 13 files of fact 17. Each of those equals its upstream file
     at the pinned revision with line 1 replaced, and nothing else differs. Each file's executable bit equals its
     upstream file's. Positive controls: the same comparison against a different revision, or a different plugin,
     must report differences, and so must a copy with one executable bit cleared;
   - decision 8's check passes on the 14 plugins as declared, and fails on each of these plants, naming it in the
     message:
     - files with line 1 `#!/bin/bash`, `#!/bin/sh` and `#!/usr/bin/python3`;
     - in `hooks/hooks.json`, a hook command `/bin/sh -c x`, and one in the quoted form superpowers uses
       (`"/bin/sh" -c x`); the same command in the manifest's `hooks`, and in a hooks file the manifest names;
     - an MCP server command `/bin/sh`, in `.mcp.json` and in the manifest's `mcpServers`;
     - ``!`/bin/sh -c x` `` in a `commands/*.md` and in a `SKILL.md`, and a ```` ```! ```` block starting `/bin/sh`;
     - a hook command that starts a plugin file with no `#!` line and not named in decision 8, and a changed
       `hooks/run-hook.cmd`;
     - for the fail-closed rule: an `.lsp.json` and a manifest `lspServers`; a `monitors/monitors.json`, a manifest
       `monitors` and a manifest `experimental.monitors`; a `workflows/` file and a manifest `workflows`; `hooks` in
       a skill's frontmatter, `mcpServers` and `shell` in an agent's, and `hooks` in a command's.
3. Push dothome to GitHub, after asking the user.
4. In `/etc/nixos`, after numbered backups (`pkexec`, the directory belongs to root): remove `claude-code` from
   `environment.systemPackages`, remove the overlay line and the `claude-code` input from `flake.nix`, run
   `nix flake update home-fcaddet` (root-owned lock: `pkexec`), build the system and check that Claude Code now comes
   only from home-manager.
5. The user runs `nixos-rebuild switch`. Running sessions keep working: their store paths and the old plugin
   downloads remain.
6. Checks after the switch: `which -a claude` names only the home-manager copy, version 2.1.337; `claude plugin list`
   shows the 14 plugins as `@skills-dir`, not loaded because the marketplace plugin of the same name takes precedence
   (fact 9), and the 15 marketplace entries enabled.
7. Delete the old entries and test (decision 9). Every plugin is named in full from here on, because after the switch a
   bare name such as `superpowers` matches both copies. Check `settings.json` against the last announced sha256
   (decision 6), copy it aside (the copy is evidence only, never put back: decision 6), delete the 15 keys
   `<name>@claude-plugins-official` from its `enabledPlugins` (decision 9), record and announce the old and new
   sha256, then check:
   - `claude plugin list` shows the 14 `@skills-dir` plugins loaded and enabled, and the 15 marketplace plugins still
     installed and disabled; `rust-analyzer-lsp@claude-plugins-official` is still enabled;
   - no repository has an entry for one of the 15 in its own settings (fact 9). The settings files read are the
     union of three sources, since none alone is complete (on 2026-12-15 `~/.claude.json` listed 16 project paths,
     while 79 such files existed in 70 repositories under `~/Devel`):
     - `.claude/settings.json` and `.claude/settings.local.json` of each project path under `projects` in
       `~/.claude.json` (only those paths are read from that file, which also holds account data);
     - the same two files of each `projectPath` of the project-scope records in `installed_plugins.json`;
     - every `.claude/settings.json` and `.claude/settings.local.json` found under the home folder, outside its hidden
       top-level folders, to a depth the plan sets.

     Each file is read for its `enabledPlugins` key names only. A listed path or file that does not exist is skipped
     and counted; one that exists but cannot be read or parsed makes the check could not run. Positive control: the
     search of the home folder alone reaches the `.claude/settings.json` of the three repositories where
     rust-analyzer-lsp is installed at project scope, each with its `rust-analyzer-lsp@claude-plugins-official` key
     seen (the other two sources already list them, so only this shows the search is deep enough; the files sit 4 to 5
     levels below the home folder). An entry found for one of the 15 is a failure: it
     stops the work before item 8 and goes to the user;
   - `claude plugin details <name>@skills-dir` lists, for each of the 14, the same components (skill, agent, command
     and hook names) as the reference saved at item 2; the lines naming the source or the plugin id differ by nature;
   - in a new session, the skills appear under their plugin prefix (for example `superpowers:brainstorming`);
   - ralph-loop's linked `hooks/stop-hook.sh`, run by its path with its input from `/dev/null`, in a folder without
     `.claude/ralph-loop.local.md` (so no live loop is touched), exits with code 0 and no "bad interpreter".
     Positive control: the unpatched upstream file, run the same way, fails with "bad interpreter";
   - one of plugin-dev's patched scripts, chosen in the plan as one that writes nothing when run with no argument, run
     by its linked path the same way in a scratch folder, shows that it ran: its own usage text, an exit status
     other than 126 and 127, and no "bad interpreter". Positive control: its upstream file, run the same way, gives
     "bad interpreter";
   - ralph-loop's linked `scripts/setup-ralph-loop.sh`, which its command runs by its path, run with `--help` in a
     scratch folder, prints its help ("Ralph Loop - Interactive self-referential development loop"), exits with
     code 0 and writes nothing (its help branch exits before any write). Positive control: the upstream file, run
     the same way, gives "bad interpreter".

   If a check fails: `claude plugin enable <name>@claude-plugins-official --scope user` for the 15 entries writes them
   back and restores the previous state (fact 9).
8. At a moment the user chooses, after being told: check the size of `~/.claude/plugins/` and `settings.json`, check
   `settings.json` against the last announced sha256, take an archive of the folder and a copy of the file (evidence
   only, never put back), run `claude plugin uninstall <name>@claude-plugins-official --scope user` for the 15
   plugins, record and announce the old and new sha256 of `settings.json` if it changed, then `claude plugin list`
   again: the 14 `@skills-dir` plugins loaded, none of the 15 listed, rust-analyzer-lsp as before (user scope and its
   three projects), and no "Not loaded" line for any of the 14. The uninstall also tries to delete the data folder
   `~/.claude/plugins/data/<id>/` of the 6 of the 15 that have one (explanatory-output-style, hookify, ralph-loop,
   security-guidance, serena, superpowers; empty today, and inside the archive): the traces show the attempt, in a
   scratch configuration that had no data folders, so the deletion itself is left to the measurement below. It does
   not delete a plugin's cache folder: it writes an `.orphaned_at` marker in it (measured). Claude Code's cleanup
   deletes a cache folder that has no install record once its marker is more than 14 days old, at its next sweep,
   unless a live session uses it (read in the binary, not run). rust-analyzer-lsp is not touched.
   Every uninstall measured so far started from a disabled entry; one from the state item 7 leaves, installed with no
   entry, is not measured yet. While the plan is written, it is measured in a scratch configuration, from that state,
   with the 6 empty data folders present as on the real setup, and must show: each of the 15 records gone from
   `installed_plugins.json`, the 6 data folders gone, each cache folder still there with `.orphaned_at` written,
   `settings.json` unchanged, and the 14 `@skills-dir` copies still loaded. Any other result goes to the user before
   the plan chooses another way.

Between items 5 and 7, sessions use the old marketplace copies, as before the switch (fact 9); the new copies are first
used from item 7 on.

### Step 2: the latest plugin versions

Before item 1, the module gains decision 13's assertions and decision 14's plugin-guard, so that the update and
everything built after it are checked under them.

1. `nix flake update superpowers claude-plugins-official huggingface-skills`. Claude Code stays at its revision. The
   report names the release tag each new revision corresponds to, if any (superpowers: v7.1.0 today).
2. Before building, read and report to the user:
   - each plugin's skill names before and after, in particular any superpowers skill that `CLAUDE.md` cites and that
     was renamed or removed between 5.0.5 and the new version;
   - every new or changed skill, agent prompt (`agents/`) or command (`commands/`) of the plugins whose text
     contradicts a rule of the user's global `CLAUDE.md`, quoting both texts with their line numbers as read on the
     day of the report. Every section of `CLAUDE.md` counts, not only the process rules (decided by the user on
     2026-12-14; the plan's third review named rules outside them that the new texts plausibly touch: heavy jobs and
     the machine locks, free disk space before a cold build in a new worktree, Python packages from Nix only, a
     project in git from its first file). Agent prompts and commands were added by the user on 2026-12-13, after a
     reviewer noted that plugins such as plugin-dev, hookify and pr-review-toolkit give Claude process instructions
     through them. The texts the plugins' hooks inject into the conversation count too (added by the user,
     2026-12-13), read at the new revision:
     - explanatory-output-style: the fixed instructions its SessionStart hook adds
       (`hooks-handlers/session-start.sh`);
     - ralph-loop: its Stop hook blocks the stop and sends the user's own prompt back to keep the loop going
       (`hooks/stop-hook.sh`, lines 181-188 at `c976f697`). The fixed texts that tell Claude how to behave in the loop
       are in its command, `commands/ralph-loop.md` (lines 16-18, "CRITICAL RULE: …"), together with the output of
       `scripts/setup-ralph-loop.sh`, which that command runs and adds to its prompt; the report reads them together;
     - hookify: its own fixed texts only, in `core/rule_engine.py` (rule-name headings) and `hooks/*.py` (error
       notices). The messages of the user's rule files are the user's own. The report may find no instruction of
       hookify's own;
     - superpowers' SessionStart hook injects a skill, already covered, and security-guidance's texts are handled by
       decision 12.
     What is read, and by whom (decided by the user on 2026-12-14):
     - read whole: each skill's `SKILL.md`, each agent prompt, each command, the hook texts above, and a skill's other
       Markdown files, except huggingface-skills' ones;
     - huggingface-skills' other Markdown skill files (55 files, 11,488 lines when counted on 2026-12-13, mostly
       references about its own tools) are read where a word search points. A contradiction there worded in a way
       the search does not catch may be missed;
     - a skill's scripts and data files (Python, JSON, requirements lists and the like), in every plugin, are read
       where the same word search points, except the superpowers scripts of the next item (decided by the user on
       2026-12-14). When counted on 2026-12-14, the new or changed ones were:
       - huggingface-skills: 33 files, 8,624 lines, among them `skills/hf-cloud-python-env-setup/scripts/setup_env.py`,
         which makes a virtualenv and installs with pip;
       - superpowers, besides the six scripts of the next item: 8 files (brainstorming's five server files,
         systematic-debugging's `find-polluter.sh`, writing-skills' `render-graphs.js` and
         `references/graphviz-conventions.dot`);
       - the linked Anthropic plugins: 3 files (skill-creator's `scripts/improve_description.py` and
         `scripts/run_loop.py`, plugin-dev's `skills/mcp-integration/examples/sse-server.json`);
     - the scripts of superpowers' skills that print instructions to Claude or a subagent count as texts too, read
       whole. In 7.1.0 they are executing-plans' `scripts/task-start` and `scripts/task-done`, and
       subagent-driven-development's `scripts/task-brief`, `scripts/review-package`, `scripts/sdd-repo` and
       `scripts/sdd-workspace`; for example, `task-brief` lines 210-212 print "Its Global Constraints bind this task";
     - three ordinary subagents read, not an agent team (the user's choice under `CLAUDE.md`'s "Parallelization"):
       one for superpowers, one for huggingface-skills, one for the other plugins and the hook texts.
     Examples, read on 2026-12-13 in superpowers `executing-plans` 7.1.0 (also in 6.4.1):
     - "Four things stop you, and only these" and "Conflicts, ambiguities, plan defects — decide them" (lines 43 and
       36), against `CLAUDE.md`'s "Between steps I stop only for a question or a debatable choice", which stops for
       a choice with more than one reasonable answer, a finding that changes an approved decision, and a failed check
       where the plan says to stop; and against "A procedure that seems unreasonable is a question for the user";
     - "no reviewer per task. One fresh-context review of the whole branch at the end" (lines 8-10), against "No
       chained series of commits": one step, its checks, its review, then the next.

     The user's `CLAUDE.md` takes precedence over a skill, agent prompt or command; the report lets the user decide
     whether a rule or a plugin's text needs changing. Added by the user, 2026-12-13;
   - whether the 11 Anthropic plugins and ralph-loop are still at `plugins/<name>` and still self-contained, and
     whether the files decision 8's derivation names still start with the line 1 named for each (fact 17's 13 files
     with `#!/bin/bash` at phase 1's revisions), and every file or command of the new revisions
     that breaks decision 8. The build fails on either, by design; the report lists them, and the user decides;
   - the command texts and `#!/usr/bin/env` lines that decision 8's check cannot see into (its known limits), each
     marked new or already present; they fail nothing (the user's decision of 2026-12-15 to have this list; its rules
     are the plan's);
   - whether any manifest asks for a Claude Code newer than 2.1.337;
   - for security-guidance (decision 12):
     - whether its hooks still all start through `hooks/sg-python.sh`;
     - the SDK version nixpkgs gives, against upstream's latest;
     - the facts of fact 15 as read at the new revision, including every text that tells Claude to act on findings.
       The code is re-read for such texts at each update: an exact-match guard catches a changed or removed text,
       not a new one;
     - the time the UserPromptSubmit hook takes, measured on copies of the user's largest repositories, without a
       model call (decision 12). The user then chooses keep, drop or a time limit, and that choice goes into item 3.
       - A copy holds the tracked files and the working tree's modified files, so that the snapshot's hashing cost
         is real (`capture_git_baseline` runs `git add -u` on a throwaway index, `hooks/diffstate.py` lines
         691-711). It leaves out ignored files such as build outputs, and free disk space is checked before copying.
       - A plain file copy changes every file's inode and ctime, so `git add -u` would hash every tracked file again
         at each prompt and overstate the time. The copy is therefore either a clone plus the modified files, or
         refreshed once with `git status` before timing; the report says which.
       - The report says whether the file cache was warm or cold for each time.
3. security-guidance becomes a derivation, like ralph-loop:
   - It is a copy of `plugins/security-guidance` whose hooks all run with `ENABLE_STOP_REVIEW=0`.
   - They run under a Python from the nixpkgs of decision 12 that has `claude-agent-sdk`. This holds whatever
     interpreters are on `PATH`, and whatever `PYTHONPATH` the session passes on, for example from `nix develop`.
     `python -I` is not usable: the hooks import their sibling modules from the script's folder.
   - The commit reviewer runs the Claude Code that home-manager installs, named explicitly (for example through
     `SG_AGENTIC_CLI_PATH`), not found by the plugin's fixed paths or `PATH` (fact 15).
   - The fixed framing texts are rewritten as decision 12 says. The derivation fails if a text it rewrites is not
     found exactly as expected, matched in its source form: the `review_api.py` preamble and `CONTINUATION_SUFFIX`
     are each split over adjacent string literals. In `hooks/hooks.json`, every `rewakeMessage` must equal the new
     text after the patch.
   - The UserPromptSubmit hook is kept, dropped or given a time limit, as the user chose at item 2. The user chose on
     2026-12-18 to keep it with a time limit of 5 seconds.
   - The derivation fails if the upstream files no longer have the shape the patch expects, so an upstream change
     cannot leave a hook running another Python, the end-of-turn review back on, or an old instruction in place.
   - How the patch reaches every hook is settled in the plan.
4. Then the same build checks, push (after asking), `nix flake update home-fcaddet`, the user's switch, a new
   session confirming the skills under their names, `check-plugin-list.sh steady` passing, and plugin-guard's hook
   timed in the user's home (decision 14).
   - At the revisions locked on 2026-12-18 (decision 8, the user's decisions of that day), the copies whose files
     have line 1 rewritten are ralph-loop, plugin-dev and superpowers; huggingface-skills is the root of its input,
     with no copy. The superpowers copy has its refusals seen red, as step 1 has them for its copies: its listed
     file missing, and a line 1 that is not exactly `#!/bin/sh`, a carriage return included. Decision 8's check has
     its new rule on a hook's `shell` key seen failing on a planted value that is a path.
5. security-guidance checks (decision 12):
   - **Before the switch, on the built plugin:**
     - Every hook command reaches the Nix Python with `ENABLE_STOP_REVIEW=0`, and `claude_agent_sdk` imports in that
       Python. It also imports with a foreign `PYTHONPATH` that holds a planted `claude_agent_sdk` raising a
       distinctive error on import. As a positive control, the same Nix Python run without the protection, with the
       same `PYTHONPATH`, must fail with that planted error, not with a plain "module not found".
     - `ensure_agent_sdk.py`, run with a scratch data folder, reports outcome 0 (`NOOP_SYSTEM`) and creates nothing.
     - The end-of-turn review is shown off by its own gate: skip reason 50, or the log line "Stop hook:
       ENABLE_STOP_REVIEW=0". This is not shown by an earlier exit such as missing credentials. It is run with a
       dummy key and `ANTHROPIC_BASE_URL` pointing at a closed local port, so no model can be reached even if the
       gate were broken.
     - The built plugin holds none of the old framing texts, and the new text is where each one was. This is checked
       on the strings as Python loads them (the modules imported and their texts compared), and on `hooks.json` with
       a JSON reader. A planted change to one of the upstream texts makes the derivation fail.
   - **After the switch:** a first new session that edits a file, so that the SessionStart and the PostToolUse
     install paths both run (the plugin's PostToolUse hooks for shell commands fire only on git commit, git push
     and `gt`). At `03ee161f` the PostToolUse path runs only when the hook does not know that no review can run
     (`llm.known_to_review`, fact 15); otherwise this checks the outcome only. The same session also reaches the
     Stop path at the end of each turn when a review can run; the commit and push paths are reached only by a commit
     or a push. It creates no `agent-sdk-*` entry, searched recursively under `~/.claude/plugins/data/` and
     `~/.claude/security/`.
   - **Once:** a commit review runs to its end with the Nix SDK, in a scratch repository. It costs one review.
     - The commit adds a source file with a planted, obvious vulnerability that is not a key, so that the model
       review has a finding to report. A live key would be reported by the local key search without any model
       review.
     - It runs with `SG_AGENTIC_NO_RACE=1`, so that the single-request review cannot start in a race. With the race
       off, the plugin sets no time limit of its own: only Claude Code's limit on the hook applies. The scratch
       repository is kept tiny, and the time the review took is recorded.
     - The evidence shows the agent review produced the result, not a fallback (chosen by the user, 2026-12-13):
       - the hook's metrics show `agentic: true` and no `agentic_fallback` key (`security_reminder_hook.py` lines
         2575-2595 at `c976f697`; `llm.py` sets `agentic` at line 2520 there, and none of its fallback returns
         carry it);
       - the investigation dump written with `SG_AGENTIC_DEBUG_DIR` (`llm.py` lines 2772-2779 at `c976f697`) has a
         "---structured---" part that is not `<none>`. The dump file alone proves nothing: it is also written when
         the investigation returns nothing and the review falls back.
       - The metrics exist only in the hook's output (`emit_metrics`, then `write_hook_output` in `hooks/_base.py`),
         not in the plugin's `log.txt`. They are read from Claude Code's debug output (its `--debug-file` option).
         Read in Claude Code 2.1.337's program, not run:
         - Each command hook's result is logged as a message "Hook <name> (<event>) <outcome>:", then, when there is
           output, a newline and the hook's output. It is logged whether the hook ran in the foreground, in the
           background, or in the background with a wake-up (`asyncRewake`), as the commit review does.
         - The output is the hook's stdout alone when the outcome is "success" and stderr is empty. Otherwise it is a
           "stdout:" part and a "stderr:" part, each present only when not empty. An outcome "error" adds " status
           code N" after the colon when the exit code is known, and is logged at level ERROR; other outcomes at level
           DEBUG.
         - No such message is logged for a hook that succeeded with no output; an output over 4,000,000 characters is
           replaced by a notice.
         - The file holds one entry per line, `<time> [<LEVEL>] <message>`. A message that spans several lines, as
           each of these that carries output does, is stored as a single JSON string, so the reader decodes it
           before looking for the metrics.
         - The commit review that finds something, as the planted one must, writes its metrics to stdout and its
           findings to stderr and exits 2 (`security_reminder_hook.py` lines 2681-2690 at `c976f697`). So the target
           entry reads "Hook <name> (PostToolUse) error: status code 2", level ERROR, with the metrics in its
           "stdout:" part. A review with no finding exits 0 and takes the success form.
         - The first form of this item named the "Hooks: Found sync response" lines; a hook with a wake-up never
           reaches them, so a working review would have been reported as failed. Corrected by the user's decision
           on 2026-12-14, after the third review of the phase 2 plan.
         - As a positive control, the metrics of another hook must appear in the same file, read the same way: for
           example an Edit whose content matches one of the plugin's patterns (a clean edit prints no metrics,
           `security_reminder_hook.py` lines 4060-4077 at `c976f697`). That control has the success form only, so
           the reader is also shown, before the paid run, to find the metrics in a planted entry of the error form
           above, stored as the file stores it (one JSON string), and to report none in an entry without them.
       - A kept transcript or the absence of "SDK unavailable" is not enough: the two investigation fallbacks also
         run the inner Claude Code.
     - The finding reaches Claude with the new framing.
     - What is recorded about the plugins that load:
       - The inner reviewer. security-guidance starts it with no setting sources (`setting_sources=[]`) and only the
         tools Read, Grep and Glob. A session started with the same tools and setting sources, in a scratch home,
         loaded none of the plugins in `~/.claude/skills`. With those tools alone, the plugins loaded, but the
         transcript held no skill or agent listing. A normal session, the control, loaded them and named them.
       - So the inner reviewer is expected to load none of the 15 linked plugins, and its transcript could name none
         by its skills, commands or agents even if they loaded. The commit review records what the inner reviewer's
         transcripts show all the same: the plugins their listings name, and the command of each SessionStart hook
         entry, each "none" when there is none. The debug log, which could tell, is not written: security-guidance
         starts the inner reviewer with no debug option, and in trials the environment alone
         (`CLAUDE_CODE_DEBUG_LOGS_DIR`, `CLAUDE_DEBUG=1`) turned no debug log on.
       - plugin-guard (decision 14) is recorded from the commit session itself, which loads it as a normal session
         does. That session's debug log has a message "Hooks: SessionStart:startup [COMMAND] (plugin ID) finished with
         status N", followed by the hook's time in milliseconds, for each hook that finishes, one that prints nothing
         included, unlike the "Hook <name> (<event>) <outcome>:" message above. For a plugin of the skills directory
         the ID ends in `@skills-dir`. A hook that does not finish has another ending in place of "finished with
         status N" (read in the program, not run).
       - Measured with Claude Code 2.1.337 on 2026-12-16, offline, in a scratch home. The user's decision of that day:
         the record says what can be seen, and says plainly what cannot.
     - If it fails, the work stops and the user decides.

### Step 3: serena

1. Add `github:oraios/serena` as an input. Whether it follows nixpkgs is decided in the plan after measuring its build
   both ways.
2. Declare `programs.claude-code.mcpServers.serena` with `serena` as command, by its name (decision 8). The package is
   serena's flake `packages.default`, a wrapper whose `bin` holds only `serena` and `serena-hooks` (read at serena's
   main branch on 2026-12-15), not `serena-env`, which would also put its own `python3` on `PATH`. It goes in the
   user's profile, which puts it on `PATH`. The arguments are read from `external_plugins/serena/.mcp.json` at the
   pinned `claude-plugins-official` revision (today: `start-mcp-server`). This creates the generated plugin
   `claude-code-home-manager` (fact 8): 16 `@skills-dir` plugins from then on, with plugin-guard. Decision 8's check
   also reads that generated plugin.
   - Two decisions stand in the way of this item as written, and step 3 settles them first. Decision 8's rule of
     2026-12-15 wants the check to handle its known limits before anything is added beyond the 14, so step 3 starts
     by extending it. Decision 13, of 2026-12-16, refuses any entry of `mcpServers`, so step 3's plan proposes how
     serena meets it: the assertion lifted for serena alone, or serena brought in another way. The user decides.
   - serena's plugin is added to plugin-guard's names, or plugin-guard warns about it at every session start.
3. Check that the server starts and that its tools appear in a new session (named `mcp__plugin_hm_serena__…`).
4. To check: whether serena downloads language servers itself at run time, a download the flake would not pin.
5. Its tools are offered in every session.

## Checks and failures

Each check reports passed, failed or could not run. A failure, or a check that could not run, stops the work: no next
step, and the output goes to the user. Nothing is retried until it turns green.

## Undo

- Before the deletion (step 1, item 7): `nixos-rebuild switch --rollback` restores the system Claude Code and removes
  the home-manager package and links in one go; the old marketplace plugins are still installed and enabled. dothome:
  `git revert`. `/etc/nixos`: the numbered backups.
- The deletion is undone by `claude plugin enable <name>@claude-plugins-official --scope user` for the same 15
  entries, which writes them back and keeps every other change to `settings.json`: the state before item 7. A copy
  of `settings.json` is never put back over a file that changed after the copy (decision 6). After item 7, a system
  rollback comes after this enable, never before it: with the entries deleted and the links gone, no copy of the 14
  would load.
- The uninstall is the one step a rollback cannot undo; this is why the item 7 checks must pass before the uninstall
  is offered. Putting back what the uninstall removed, from the archive of `~/.claude/plugins/` taken just before
  it, returns to the state just before item 8 (old plugins installed with no entry, new copies in use); `claude
  plugin enable` for the 15 then returns to the state before item 7. What is put back: the 15 install records, the 6
  data folders, and the 15 cache folders where Claude Code's cleanup has deleted them since. A cache folder whose
  record is back is kept by the cleanup, which also removes a leftover `.orphaned_at` marker at its next sweep (read
  in the binary, not run), so a marker seen right after the put-back is not a failure. `installed_plugins.json`, which
  the put-back must change, goes to the user instead if it changed after the uninstall in any other way (a plugin
  installed meanwhile). Every other file under `~/.claude/plugins/` is left as it is, including the ones Claude Code
  rewrites by itself.
- An undo of step 2 keeps decision 13's assertions (the user's decision of 2026-12-16) and decision 14's plugin-guard
  (decided the same day by the lead of this work, under the user's delegation): it goes back to phase 1's plugin
  versions, and both still apply to them. How the undo tells their commits from the others is settled in the plan.

## Out of scope

- The user's own skills, hooks and `CLAUDE.md` (decision 7).
- rust-analyzer-lsp, which stays on the marketplace (decision 10).
- Switching the standalone setups on their machines (decision 11).
- Updating Claude Code itself (`nix flake update claude-code` can be done at any time, separately). Decision 13's
  keys are read again in the new version before it is installed, and decision 8's version limit applies from then on.
  So is how it starts a hook command, on which the acceptance of superpowers' `hooks/run-hook.cmd` rests (decision 8;
  proposed by the lead on 2026-12-18, for the user's approval with this amendment).
- Claude Code's managed settings (decision 14).
- The marketplace registration (`extraKnownMarketplaces`, `known_marketplaces.json`) stays as it is.
