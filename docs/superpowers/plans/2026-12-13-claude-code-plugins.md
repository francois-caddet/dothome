# Claude Code and its plugins in home-manager: Implementation Plan, Phase 1

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> The user's rules come first, whichever skill runs the plan:
> - Run one task at a time, with its checks. Each task ends with a report, and the next task starts only on a go-ahead.
> - The gates marked **GATE** wait for the user.
> - No script chains one step into the next.
> - Every dothome commit goes on the branch `claude-code-plugins`, never on master. Master gets the work only by the user's merge, which Task 11 asks for before the push (rule 6).

**Goal:** Claude Code 2.1.337 and 14 of its plugins come from home-manager, each pinned in `flake.lock` at the revision in use today. The 15 old marketplace entries are deleted from `settings.json`, so that the new copies are tested alone, then the 15 old plugins are uninstalled.

**Architecture:**
- dothome gets four new flake inputs and one new module, `claude-code.nix`. `flake.nix` passes its inputs to that module through a closure, and `homeModules.fcaddet` imports it.
- ralph-loop, plugin-dev and huggingface-skills are copies in which line 1 of the 13 files of spec fact 17 becomes `#!/usr/bin/env bash`. A copy refuses to build if a listed file is missing or its line 1 is not exactly `#!/bin/bash` (Tasks 7 and 7b).
- Every plugin reaches home-manager through decision 8's check, which fails the build on any file or command that starts a program by an absolute path, except through `/usr/bin/env` (Task 7b).
- `/etc/nixos` loses its own Claude Code. The user switches.
- Every check is a script in `scripts/` with three outcomes. Each check is seen failing, or reporting the absent state, before the change it checks.

**Tech stack:**
- Nix 2.36 flakes, flake-parts, home-manager `8eb1f6c4` (module `programs.claude-code`).
- bash scripts, with jq taken from the locked nixpkgs.
- Claude Code CLI 2.1.337 (`claude plugin list|details|enable|uninstall`, `claude -p`). `claude plugin disable` is not used: a disabled entry still hides the new copy (spec fact 9).
- The heavy-job lock wrapper.

Spec: `docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md` at `eac837d`, with the amendment of 2026-12-15 approved by the user (`8cb21bf`): fact 9, decisions 6 and 9 (the 15 entries deleted from `settings.json`, not disabled), step 1 items 6 to 8, and the undo. Also with the second amendment of 2026-12-15, approved by the user (`c455c09`, recorded at `d1ff7ba`): decision 8 for every declared plugin, fact 17, step 1's design and items 2 and 7, step 2 item 2 and step 3 item 2. Task 7b and the tasks after it follow it. Suggested location for this plan: `docs/superpowers/plans/2026-12-13-claude-code-plugins.md`.

---

## How the spec's items map to tasks

| Spec "Order of step 1" item | Tasks |
|---|---|
| 1. Commit the dothome changes locally | 0 to 7, 7b, 8 |
| 2. Checks and captures before anything changes | 9, 9b, 10 |
| 3. Push, after asking | 11 |
| 4. `/etc/nixos`, then the system build | 12 |
| 5. The user's switch | 13 |
| 6. Checks after the switch | 14 |
| 7. Delete the old entries and test | 15 |
| 8. Uninstall | 16 |

**Order note (not a reorder of the spec):** each check script is written and run red before the change it checks. So the script commits come inside item 1, before the module commits, and the red runs of the after-switch checks happen in Task 9, before the switch. One check is the exception: `check-synced-skills.sh` checks what must stay as it is, the skills synced from claude.ai, so it passes before the switch, and its controls plant the absence it must see.

## Choices on the five open points

1. **Locking at exact revisions while the URLs stay unpinned.**
   - Mechanism: `flake.nix` names the four inputs without a revision. One `nix flake lock` adds them, with `--override-input <name> github:<owner>/<repo>/<rev>` for each.
   - Why this works, from nix 2.36.0's source, read at the 2.36.0 tag (`src/libflake/flake.cc` and `src/nix/flake.cc`). The installed nix was 2.36.0 when this plan was written (`/nix/store/2k0k60h2bzva1ic8smphmppq7d5fi5s3-nix-2.36.0`); Task 6 step 1 confirms it again before the lock is touched.
     - In `src/libflake/flake.cc`, an input overridden on the command line gets the **flake.nix** reference written as its lock node's `original`: `auto ref = (input2.ref && inputIsOverride) ? *input2.ref : *input.ref;` then `make_ref<LockedNode>(lockedRef, ref, ...)`. The override URL is used only when flake.nix gives no reference. The source comment calls such overrides "sticky unless you use --no-write-lock-file".
     - An existing lock entry is reused only when its original matches flake.nix and there is no command-line override. So a later plain `nix flake lock` keeps the entry, and `nix flake update <name>` re-resolves it from the unpinned URL.
     - `nix flake lock --help` says `--override-input` "implies --no-write-lock-file". That holds while the arguments are parsed. `CmdFlakeLock::run()` (and `CmdFlakeUpdate::run()`) in `src/nix/flake.cc` then set `lockFlags.writeLockFile = true`, so `nix flake lock` does write the lock.
     - Result: the lock holds the exact revision, its `original` stays unpinned, and a later `nix flake update <name>` moves it.
   - Task 6 proves this on this machine with four checks:
     - `check-lock-pins.sh` confirms `locked.rev` is exactly the spec's revision for all four inputs.
     - The same script confirms that none of the four `original` entries carries a `rev`.
     - A second `nix flake lock` without overrides leaves `flake.lock` byte-identical, which shows the override is sticky.
     - In a throwaway clone, `nix flake update superpowers` moves superpowers away from `8ea39819` while the other three stay put.
   - If any of these fails, the work stops and goes to the user. There is no workaround.
2. **How `claude-code.nix` gets the inputs.**
   - `claude-code.nix` is a function `{ inputs }: <module>`. `homeModules.fcaddet` imports `(import ./claude-code.nix { inherit inputs; })`.
   - The closure carries dothome's inputs wherever the module is imported: both standalone configurations, and the NixOS system, which imports `homeModules.fcaddet` from GitHub.
   - Why not `_module.args` or `extraSpecialArgs`: dothome does not control the system's `home-manager.extraSpecialArgs`, and an `inputs` module argument could clash with a consumer's own.
3. **The ralph-loop derivation.**
   - `claude-code/ralph-loop.nix` takes `{ runCommand, src }`. It copies `src`, and for each of the two scripts:
     - it fails if the file is missing;
     - it fails if `head -n 1` is not exactly `#!/bin/bash` (a trailing carriage return also fails);
     - otherwise it rewrites line 1 with `sed`.
   - `runCommand` runs `buildCommand` only, with no fixup phase, so nothing else rewrites shebangs.
   - `scripts/test-ralph-loop-patch.sh` builds the real source plus four planted defects, and checks that each defect is refused with the guard's own message. A mutation run then disables the guard to prove the test can go red.
   - **Amended on 2026-12-15 (decision 8 for every plugin).** Task 7b extends the patch to plugin-dev and huggingface-skills, with the same guard, and adds decision 8's check, which every plugin goes through. Its test `scripts/test-plugin-patch.sh` replaces `scripts/test-ralph-loop-patch.sh` and keeps its plants.
4. **Where captures go: `/home/francois/.local/state/claude-code-plugins-migration/`, mode 700, outside the repository.**
   - Contents:
     - `phase-1.log`, the plan's log;
     - `reference/`: plugin inventories, declared names, the upstream copies of the 13 patched files and their list (Task 9, step 6), lock copies, the notices record of `settings.json` (Task 15, step 1), and the captures of `claude plugin --help` and `claude plugin disable --help` (Task 15, step 2);
     - `builds/`;
     - `backups/`: the `settings.json` copies (evidence only, never put back: spec decision 6), the plugins archive, and the copy of `installed_plugins.json` taken just after the uninstall (Task 16, step 4), which guards the uninstall's undo;
     - `work/`, deletable.
   - Why outside the repo:
     - it is durable, unlike the session scratchpad or a `nix develop` temporary folder;
     - it holds copies of `settings.json`, so it must never be near a repository that is pushed to GitHub;
     - it needs no `.gitignore`.
5. **The byte comparison is `scripts/compare-plugins.sh`.**
   - `tree` compares one plugin folder with a reference. `linked` compares every configured plugin with its cache copy.
   - Phase 2 can add a reference mode if it needs one.

## Spec conflicts

None found. These checks are additions, none of which changes a decision:
- the executable bit is compared along with the bytes;
- a baseline build at the current commit, so a build failure can be attributed;
- a check that none of the 14 names is already under `~/.claude/skills`;
- after the switch, `/run/current-system` must be the system built at Task 12, and `home-manager-francois.service` must have succeeded;
- the byte comparison is run again through the live links after the switch;
- the deletion of the 15 entries, the repositories check and the uninstall's undo are scripts, written test first and committed before the merge (Task 9b), so that they are reviewed before they touch `settings.json` or `~/.claude/plugins`;
- the repositories check also runs once in Task 9b, read-only, on the real home folder: an entry found there goes to the user before the merge rather than at item 7;
- `plugin-action.sh enable` skips an entry already enabled, and refuses an entry that is not installed before any enable (Task 9, step 4). Measured on 2026-12-15 in a scratch configuration (Claude Code 2.1.337, no network): `claude plugin enable` for a plugin with no install record exits 0 and writes `true`, and that entry hides the `@skills-dir` copy while no marketplace copy loads (spec fact 9);
- the captures of `claude plugin --help` and `claude plugin disable --help` (spec fact 9) are taken in Task 15, step 2, just before the deletion they justify;
- `compare-plugins.sh` compares a patched file's executable bit with its upstream file's, where Task 3 required the bit set: spec item 2 asks for the upstream bit, and huggingface-skills' patched file is not executable (Task 7b, step 1);
- decision 8's check fails closed on points the spec leaves open: it reads the `.md` files at any depth under `commands/`; a first word that holds a `/` is a break, unless it is `/usr/bin/env` or starts with `${CLAUDE_PLUGIN_ROOT}/`, and a `${CLAUDE_PLUGIN_ROOT}/…` file that does not exist is a break; a first word that holds a `$`, a `=`, a `<` or a `>` (the last two, a redirection before the program such as `2>&1 /bin/sh`: the lead applied the user's decision on `$` and `=` to them during Task 7b's implementation), a word that starts with `${CLAUDE_PLUGIN_ROOT}/` and holds a `..` segment (the plan review of 2026-12-15), and a named file whose sha256 changed, are cases not handled, since the check cannot judge them (the user's decision of 2026-12-15, "I agree with you. It's safer."); the check knows the keys of the manifest, of an MCP server and of the hooks, from Claude Code 2.1.337's schemas, and any other key fails it as not handled (the user's decision of the same day, same words); the MCP servers are read in the two shapes of `.mcp.json` and in the manifest's object or file path, the manifest's hooks in its object or file path, and any other shape, a manifest array or MCPB file among them, fails the check as not handled; a manifest with a `commands`, `agents` or `skills` key fails it as not handled (the user's decision of 2026-12-15); and, by the user's rule that what the check does not read fails as not handled, so do a `headersHelper` on any MCP server, a `settings.json` at the plugin's root (its `subagentStatusLine`) and a `plugin.json` at the plugin's root (a second place where Claude Code 2.1.337 looks for a manifest) (the plan reviews of 2026-12-15), and so does a front matter that the check cannot read fully: a line at its top level that is not a plain `KEY:` line, a comment or a blank line (a flow style `{…}`, a quoted key, a complex key `? …`), an indented line with no line above it at the top level, a front matter with no closing `---` line while a `---` further on may end it, and a line 1 that starts with a byte order mark, or with `---` followed by anything but spaces and tabs (a final carriage return aside), since Claude Code 2.1.337 removes the mark and takes `---` followed by any of JavaScript's `\s` characters as a front matter's opening; so does a carriage return inside a line of any markdown file the check reads, which Claude Code's YAML parser reads as a line break (the lead applied to them the user's rule that what the check does not read fails as not handled, during Task 7b's implementation). A case the check does not read or cannot judge gets its own line, which says that the check does not handle it yet, that it is not a defect of the plugin, and that `claude-code/check-plugin-programs.sh` must be extended to read it, distinct from a break of decision 8 (Task 7b);
- the check's test has thirty-four plants more than the spec lists: one plant with two refusals, a break and a case not handled, both named, since the check lists every one and phase 2's report relies on it; an MCP server command in the second shape of `.mcp.json` and in a file that the manifest's `mcpServers` names, since without them a check that reads only one shape passes the whole test; an `.mcp.json` in a shape the check does not read; a manifest `commands`, `agents` and `skills` key, one plant each (the user's decision of 2026-12-15); a `headersHelper` on an MCP server, and a `settings.json` and a `plugin.json` at the plugin's root; a manifest `mcpServers` array holding a `/bin/sh` server, and a manifest `hooks` array holding a `/bin/sh` hook, which a check that read the arrays would name as breaks; a manifest `mcpServers` naming an MCPB file, which a check that took it for a file would stop on with a 2; a first word that holds a `$`, and two that start with `${CLAUDE_PLUGIN_ROOT}/`, one holding a `${H}` and one a `..` segment, which a check that sent them to rule 3 would name as breaks (the plan review of 2026-12-15); two first words that hold a redirection, `2>&1 /bin/sh -c x` and `</dev/null /bin/sh -c x`, and five front matters that the check cannot read fully, a flow style line, a quoted key, a complex key and indented lines with no line above them at the top level, each holding hooks that no plain key line shows, and one with no closing `---` line while a `---` further on may end it: the check without these rules passed six of them and named `</dev/null /bin/sh -c x` as a break (Task 7b's implementation, 2026-12-15); three front matters that Claude Code reads, one in each kind of markdown file the check reads, each holding hooks: a byte order mark before line 1's `---`, a non-breaking space after it, and carriage returns inside the lines, which the check without these rules passed (Task 7b's implementation, 2026-12-15); a key not known in the manifest, in an MCP server and in a hook, one plant each (the user's decisions of 2026-12-15); and, so that each level the check reads has a plant that only its reading catches, a key not known at a hooks file's top level, in a matcher and under the manifest's `experimental`, an event name not known and a hook `type` not known, one plant each (the plan review of 2026-12-15). The spec's plant of a changed `hooks/run-hook.cmd` now expects a line of a case not handled. A second mutation run takes the not-handled wording out of the check, and every not-handled plant must then turn WRONG (Task 7b);
- decision 8's check has known limits, recorded as such (the user's decision of 2026-12-15, on the plan review's A2, in the user's words "Yes, record them as [known] limits for now, but when we will want to add a new plugin, we will have to handle this first."): it reads one program per command text, so it does not see a later command after `&&`, `||`, `|`, `;`, a lone `&` or a line break, or inside `$(…)`, `<(…)`, `>(…)` or backticks, the later lines of a ```` ```! ```` block, a command in a group, after a negation or after a shell keyword (`if`, `while`, `until`, `case`, `for`, `select`, `function` or `[[`, named by the spec review of Task 7b's commits), the program after a wrapper such as `env /bin/sh` or `bash -c '/bin/sh'`, the program run by `eval`, `source`, `.`, `builtin` or `coproc`, code given inline to an interpreter such as `python3 -c`, a `#!/usr/bin/env` line whose program word holds a `/`, or a `#!/usr/bin/env` line whose program comes after an assignment, a variable or an option's argument (`-S A=1 /bin/sh`, `-S -u NAME /bin/sh`, `-S ${VAR}`, named by the quality review of Task 7b's commits). It has one more: the lists of keys, event names and places that run commands come from Claude Code 2.1.337's schemas; another Claude Code version may run commands from a key or a place these lists do not have, and the check would not see it. This is a real gap, recorded as a known limit (the user's decision of 2026-12-15), to be fixed when there is time or when it becomes an issue, for example at a Claude Code update; in the user's words: "what I means is that we keep in memory that it will have to be fixed at some point if we have the time and if we encounter a situation in which it's an issue. But I never said that it's not an issue." None of the 14 hides a program that holds a `/` in these ways; they have 5 command texts with later commands, all programs run by name (`grep`, `echo`), in plugin-dev's `skills/command-development/SKILL.md`. As a rule of the work, no plugin beyond these 14 is added before the check is extended to handle them, so phase 3, which adds serena, starts with that (Task 7b; Task 8);
- Task 8 builds each declared plugin as declared and again with a planted break in a copy of its input, so that each of the 14 is seen to go through the check (Task 8, step 4b);
- at item 2, the check also runs alone on each linked folder of the built generation (Task 10, step 3b);
- the undo checks, before it reverts anything, that B is a commit on the branch after `eac837d` with no merge commit between them, that the list it computes from git is not empty, and that no undo was made and not redone, whose record is `$M/work/undo-stage-1-reverts` ("Undo, by stage").

## File structure (dothome)

Most new scripts are checks with three outcomes. Five are tools: `run-check.sh`, `build-configs.sh`, `plugin-action.sh`, `delete-plugin-entries.sh` and `restore-plugins.sh`.

| File | Role |
|---|---|
| `scripts/lib/common.sh` | Shared helpers, sourced and not executable: three outcomes (a stop before a verdict, by an error or by HUP, INT or TERM, is COULD NOT RUN, and a verdict counts only in the script's own shell), scratch folder, `@FILE` name lists (an empty list is COULD NOT RUN), jq from the locked nixpkgs. |
| `scripts/run-check.sh` | Runs one check, appends it and its outcome to the log, keeps its status, and handles `--expect` with `--expect-text` for red runs and controls. |
| `scripts/build-configs.sh` | Builds `fcaddet`, `f_caddet` and optionally the system, from the commit `HEAD` names when it starts, which every nix call names. |
| `scripts/test-build-configs.sh` | The test of `build-configs.sh`, on scratch repositories with a stand-in `nix`: a tree changed during a build, a dirty tree, a failing `git status`, a `HEAD` that names no commit. |
| `scripts/test-check-tools.sh` | The test of `run-check.sh` and `common.sh`, on copies in a scratch folder: the expected text, the log, a process left running, signals, verdicts in a subshell, the folders `common.sh` finds, and the source line of every script of `scripts/`. |
| `scripts/check-lock-pins.sh` | Checks pinned revisions, unpinned originals, follows, absences, and what stayed unchanged since an older lock. |
| `scripts/compare-plugins.sh` | The byte and mode comparison (open point 5). A patched file keeps its upstream executable bit (Task 7b). |
| `scripts/plugin-details.sh` | Captures and compares `claude plugin details` inventories. |
| `scripts/check-claude-install.sh` | Where Claude Code comes from: the home-manager evaluation, a built system, or the live `PATH`. |
| `scripts/test-plugin-patch.sh` and `scripts/test-plugin-patch.nix` | The test of the line-1 patch of the three copies (Task 7b). They replace Task 7's `scripts/test-ralph-loop-patch.sh` and `scripts/test-ralph-loop-patch.nix`. |
| `scripts/test-plugin-programs.sh` and `scripts/test-plugin-programs.nix` | The test of decision 8's check: the 14 plugins pass, and each planted break fails (Task 7b). |
| `scripts/check-plugin-list.sh` | The `claude plugin list --json` state after the switch, after the deletion of the 15 entries, and after the uninstall. |
| `scripts/test-ralph-stop-hook.sh` | Runs the linked Stop hook by its path, with a positive control. |
| `scripts/test-plugin-script.sh` | Runs a linked patched script by its path, with its upstream file as the positive control (spec item 7: plugin-dev's `parse-frontmatter.sh`, and ralph-loop's `setup-ralph-loop.sh --help`). |
| `scripts/probe-session-skills.sh` | One headless session: the plugin prefixes and plugin folders it reports. |
| `scripts/check-synced-skills.sh` | The skills synced from claude.ai: a session still lists each as `anthropic-skills:<name>`. |
| `scripts/plugin-action.sh` | `claude plugin enable|uninstall` over the marketplace entries, stopping at the first failure; `enable` skips an entry already enabled and refuses one that is not installed. |
| `scripts/test-plugin-tools.sh` | The test of `plugin-action.sh` and `check-plugin-list.sh`, with a stand-in `claude`. |
| `scripts/delete-plugin-entries.sh` and `scripts/test-delete-plugin-entries.sh` | Deletes the 15 keys from `enabledPlugins` (spec decision 9); its test, on scratch files. |
| `scripts/check-repo-settings.sh` and `scripts/test-check-repo-settings.sh` | No repository has an entry for one of the 15 in its own settings (spec item 7); its test, on a scratch home folder. |
| `scripts/restore-plugins.sh` and `scripts/test-restore-plugins.sh` | The uninstall's undo: puts back the 15 records, the data folders and the cache folders, and nothing else; its test, on a scratch plugins folder. |
| `claude-code/ralph-loop.nix`, and the patch of plugin-dev and huggingface-skills | The line-1 patch of the three copies (Task 7; Task 7b, in one shared file or one per plugin, as the implementer chooses). |
| `claude-code/check-plugin-programs.sh`, and the Nix file that runs it | Decision 8's check (Task 7b): it runs in each plugin's build, and alone on any folder. |
| `claude-code.nix` | The module. |
| `flake.nix`, `flake.lock` | Four inputs, one import. |

Outside dothome, in Task 12 only: `/etc/nixos/configuration.nix` line 191, `/etc/nixos/flake.nix` lines 19 and 77, and `/etc/nixos/flake.lock`.

## Rules for every task

1. **Shell.** The Bash tool runs zsh.
   - Start each block with the variables it uses, quote every expansion, and pass lists as `@FILE` to the scripts. Never use `$(cat file)` unquoted.
   - Never use `path` as a variable name: in zsh it is the `PATH` array. This was measured while writing this plan.
   - Write `"${REV}:path"` with the braces.
2. **Logging.** Every check runs through `scripts/run-check.sh "$L" "<label>" [--expect N --expect-text TEXT] -- <check>`.
   - A red run or a control gives the status it must produce with `--expect`: 1 for FAIL, 2 for COULD NOT RUN. With `--expect-text` it gives a text that only the intended path prints, matched as a fixed string: the reason in that path's own message, never a bare `FAIL` or `COULD NOT RUN`. A check that stops before that point, or for another reason (a usage error, a missing tool, a crash), then fails the control even with the same status.
   - `run-check` then exits 0 when the status is N and the output holds TEXT, and 1 with `NOT AS EXPECTED (…)` otherwise, naming what differed.
   - The check's output goes to a file first; `run-check` prints it, and adds it to the log, when the check ends. So a process the check leaves running cannot hold `run-check`, and a job's log gets the check's output only at its end.
3. **Stopping.** These outcomes stop the work and go to the user, with the log's last block: FAIL where PASS was expected, COULD NOT RUN, NOT AS EXPECTED, or a missing outcome line. Nothing is retried until it turns green.
4. **Heavy jobs.** Every `nix build` other than a fetch runs under `/home/francois/.claude/skills/heavy-jobs/heavy-job run …` with `--uses cpu`, the wrapper outermost.
   - First run `heavy-job status` and `ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15`.
   - Jobs with an ETA under 30 minutes: Bash `run_in_background: true`.
   - Longer jobs: `--detach --log <file>`. Then a background watcher on the wrapper's PID, `while kill -0 <PID> 2>/dev/null; do sleep 60; done; tail -n 5 <log>`. Also look at the job directly about every 10 minutes, with `heavy-job status` and the logs the job writes as it goes (`build-configs.sh` writes one per build in its output folder, `<name>.log`); a watcher's silence is not a result. The job's own log gets the check's output only when the check ends (rule 2).
   - The job's outcome is the wrapper's last line, `heavy-job: done, status N`, plus run-check's `outcome:` line.
   - Add `--session <name>` if the running session has a name; otherwise the session ID is used.
5. **Secrets.** Never print `~/.claude/settings.json`, nor any `/etc/nixos` file other than the three lines this plan removes. Compare copies with `cmp` or `sha256sum` only. `delete-plugin-entries.sh` reads the file and prints only key names and sha256 prefixes; `check-repo-settings.sh` reads only the `enabledPlugins` key names of the repositories' settings, and only the project paths of `~/.claude.json`. Another session, alif-b1, edits `settings.json` too and announces each change by its sha256: Tasks 15 and 16 and the undo check the file against the last notice before they change it, record and announce each change they make, and never put a copy back: the copies are evidence only (spec decision 6; Task 15, step 1, and "Undo, by stage").
6. **Commits.**
   - Every commit of this plan goes on the branch `claude-code-plugins`, never on master (the user's `CLAUDE.md`: "The main branch is locked: work reaches it by a branch and the user's merge"). The session never commits on master and never merges into master: master gets the work only by the user's merge, which Task 11 asks for before the push.
   - Each block that commits starts, after its variables, with the branch check below; Task 0, step 1 starts with it too. It prints `on the branch claude-code-plugins`, or COULD NOT RUN and ends the block before anything is staged; that COULD NOT RUN stops the work (rule 3). The Expected lists do not repeat its line.
     ```
     BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
     ```
   - A commit after the user's merge, such as a revert of "Undo, by stage", also goes on the branch, and reaches master only by another merge by the user, before any push.
   - Stage explicit paths, never `-A`.
   - Check `git diff --cached --summary`: executables show `create mode 100755`.
   - Every message ends with:
     ```
     Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
     Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
     ```
7. **Running scripts.** Scripts are run by their path (their shebang), never as `bash script`.

Constants used below:
```
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
L=$M/phase-1.log
C=/home/francois/.claude/plugins/cache/claude-plugins-official
MP=/home/francois/.claude/plugins/marketplaces/claude-plugins-official
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
```

---

### Task 0: Preflight and the records folder

**Files:** none in the repository. Creates the folder `$M`.

- [ ] **Step 1: State of the repository and the machine**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; the work stops"; exit 2; fi
git -C "$R" status --porcelain; echo "porcelain-end"
git -C "$R" merge-base --is-ancestor eac837d HEAD && echo "HEAD descends from eac837d"
git -C "$R" merge-base --is-ancestor master HEAD && echo "the branch holds master"
git -C "$R" log --oneline -3
/home/francois/.claude/skills/heavy-jobs/heavy-job status
df -h /nix/store /home
```
Expected:
- nothing printed between the porcelain command and `porcelain-end`, and the saved plan already committed;
- "HEAD descends from eac837d", then "the branch holds master": the user's merge in Task 11 can then be a fast-forward;
- at least 50 GB available. Today 1.1 TB is free.

The branch check comes first (rule 6). Its COULD NOT RUN, or a missing "the branch holds master", stops the work: the user decides, for example `git -C "$R" switch claude-code-plugins`, or bringing the branch level with master.

- [ ] **Step 2: The facts this plan relies on are still true**

```bash
C=/home/francois/.claude/plugins/cache/claude-plugins-official
readlink -f /run/current-system/sw/bin/claude
ls -A "$C"
ls -A /home/francois/.claude/skills
```
Expected:
- `/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337/bin/claude`;
- 16 plugin folders in the cache;
- in `~/.claude/skills`, only `controlled-comparison`, `expert-debate`, `heavy-jobs`, `orca-screen-reader`, `save-memory`, `synced` and `.trash`.

Anything else stops the work.

- [ ] **Step 3: The records folder and the log**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration
mkdir -m 700 "$M"
mkdir -m 700 "$M/reference" "$M/builds" "$M/backups" "$M/work"
{ echo "Phase 1 log, Claude Code plugins in home-manager. Started $(date -Is)."; echo "dothome HEAD $(git -C /home/francois/Devel/nix/dothome rev-parse HEAD)"; } > "$M/phase-1.log"
ls -ld "$M"
```
Expected: `drwx------` for `$M`. If `$M` already exists, stop and ask: the folder is never reused silently.

---

### Task 1: Shared helpers, the logging runner, the build script, and the baseline build

**Files:**
- Create: `scripts/lib/common.sh` (step 1; its new version in step 10; the stop after a verdict in a subshell in step 17)
- Create: `scripts/run-check.sh` (step 2; its new version in step 10)
- Create: `scripts/build-configs.sh` (step 3; its source line in step 10, its fix in step 13, its lock refusal in step 20)
- Create: `scripts/test-check-tools.sh` (step 9; five more cases in step 16)
- Create: `scripts/test-build-configs.sh` (step 12; one more case in step 19)

**What has run.** Steps 1 to 8 ran on 2026-12-14. Step 5's commit is `2cbe5d5`, with the three files exactly as steps 1 to 3 give them. Step 7's baseline PASSed, `fcaddet` `/nix/store/s6d97zmmwcp001hsbzgrm7vawq65achl-home-manager-generation` and `f_caddet` `/nix/store/55n3zb23gp58wn4kzfscrq419s8mqj2z-home-manager-generation`, and its logs hold no "Git tree … is dirty" warning. Step 8's control FAILed as expected. The code review of `2cbe5d5` then found two defects in `build-configs.sh`:
1. Every nix call named the repository without a revision, so each one read the working tree as it was at that moment, not the commit recorded at the start. A file edited, or a commit made, while `fcaddet` built changed what `f_caddet`, the system and the home-manager evaluation got, and the script still printed PASS "built from commit <the recorded sha>". Nix 2.36 reads a `git+file` URL without `?rev=` from the working tree, dirty or not (it only warns "Git tree … is dirty"), and one with `?rev=` from that commit; `--override-input` behaves the same.
2. The clean-tree check `[ -z "$(git -C "$REPO_ROOT" status --porcelain)" ]` passed when `git status` failed: `set -e` does not see a command substitution inside `[ ]`.

It also found, in `run-check.sh` and `lib/common.sh`:
3. `--expect` checked the status alone. A control whose check stopped early for another reason with the same status, such as a crash under `set -u` before the intended check, or a usage error, still read as `as expected`.
4. Eight smaller defects:
   - `--expect` took any value, a word or nothing;
   - the outcome line could follow the check's last line on the same line, when that line had no newline;
   - a failed write of the check's output or of the outcome to the log was not reported (one of the header was);
   - a process the check left running held `run-check` until it ended, through the pipe to `tee`;
   - a verdict given in a subshell or a pipeline ended that part alone, and the script went on;
   - HUP, INT and TERM ended a script with the signal's status (129, 130, 143), and its message said "status 0";
   - the traps came after `set -euo pipefail`, so a failure between the two ended a script with no message, and a script whose `source` of `common.sh` failed went on;
   - each caller of `expand_names` checked for an empty list itself, so a caller that forgot would run on no name.

Steps 9 to 15 fix them on the branch, test first, the tools first: every later script sources `common.sh`, and every check runs through `run-check.sh`, so both are final before Task 2. Step 9 writes the test of the two tools and runs it red, step 10 changes them and runs it green, and step 11 commits them and runs step 4's controls of `run-check.sh` again in the new form. Step 12 writes the test of `build-configs.sh` and runs it red, step 13 fixes the script and runs the test green, with step 4's dirty-tree control, and step 14 commits both and runs step 6's control. Step 15 builds that commit pinned, compares it with the baseline, and runs step 8's control.

Steps 9 to 15 ran on 2026-12-14, as given below. Step 11's commit is `9ec4381` and step 14's `67ba846`. Step 9's red run gave the 25 cases it lists, and step 12's the five; each test then passed, on the working tree and at `HEAD`. Step 15's pinned build of `67ba846` gave the baseline's two paths (`fcaddet: SAME`, `f_caddet: SAME`, no "is dirty" warning), and its control, `control-fail-2`, FAILed as expected. The code review of `67ba846` then found two more defects:
5. A verdict given in a subshell stopped the script only where `set -e` saw the subshell's status. In a condition (`if v=$(…)`, `x=$(…) || true`, `if ( … )`), after `local`, or in an argument, it ended the subshell alone, and the script went on to a verdict of its own, PASS included.
6. The two standalone builds of `build-configs.sh` let nix change the lock. At a commit whose `flake.lock` lacks an input that its `flake.nix` declares, nix 2.36 locks that input, writes a new `flake.lock` into the working tree (`git status` shows it as added), although the URL names the commit, and builds: the script printed PASS for a commit that does not build as committed. The system build refused lock changes already.

Steps 16 to 22 fix them in the same way, test first: step 16 adds five cases to the test of `common.sh` and runs it red against `67ba846`, step 17 changes `common.sh` and runs the test green, and step 18 commits both. Step 19 adds a case to the test of `build-configs.sh` and runs it red, step 20 fixes the script and runs the test green, and step 21 commits both. Step 22 builds that commit pinned and compares it with the baseline.

Steps 16 to 22 ran on 2026-12-14, as given below. Step 18's commit is `857bb7b` and step 21's `835cae8`. Step 16's red run gave the five cases it lists, and step 19's the one; each test then passed, on the working tree and at `HEAD` (36 and 8 cases). Step 22's pinned build of `835cae8`, in `$M/builds/baseline-pinned-2`, gave the baseline's two paths (`fcaddet: SAME`, `f_caddet: SAME`), and the tree stayed clean. The spec review and the code quality review of steps 16 to 22 found no defect.

Steps 1 to 22 below are kept as they ran. Steps 1 to 3 give the files as `2cbe5d5` holds them, steps 9 to 14 the changes that `9ec4381` and `67ba846` hold, and steps 16 to 21 those that `857bb7b` and `835cae8` hold. The controls of steps 4, 6 and 8 used `2cbe5d5`'s `run-check.sh`, whose `--expect` takes no text: with step 10's `run-check.sh`, those lines stop at its usage check, and steps 11, 13, 14 and 15 give them in the new form.

- [ ] **Step 1: Write `scripts/lib/common.sh`**

```bash
# shellcheck shell=bash
# Sourced by the scripts of scripts/. Each one ends in exactly one of three outcomes, never silently:
#   exit 0  PASS           the checked state is the expected one
#   exit 1  FAIL           the checked state is wrong or absent
#   exit 2  COULD NOT RUN  a tool or an input is missing, the usage is wrong, or the script stopped before a verdict
set -euo pipefail

SCRIPT_PATH="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK=""
_verdict=""

_on_exit() {
  local status=$?
  if [ -n "$WORK" ] && [ -d "$WORK" ]; then
    chmod -R u+w "$WORK" 2>/dev/null || true
    rm -rf -- "$WORK" || true
  fi
  if [ -z "$_verdict" ]; then
    echo "COULD NOT RUN: $(basename "$0") stopped before reaching a verdict (status $status)" >&2
    exit 2
  fi
}
trap _on_exit EXIT

pass() { _verdict=pass; echo "PASS: $*"; exit 0; }
fail() { _verdict=fail; echo "FAIL: $*"; exit 1; }
could_not_run() { _verdict=could-not-run; echo "COULD NOT RUN: $*" >&2; exit 2; }

# A private scratch folder, removed on exit.
make_workdir() { if [ -z "$WORK" ]; then WORK="$(mktemp -d)"; fi; }

# Names from the arguments; an argument "@FILE" stands for the names in FILE, one per line. Sets NAMES.
expand_names() {
  NAMES=()
  local a line
  for a in "$@"; do
    if [ "${a#@}" != "$a" ]; then
      [ -r "${a#@}" ] || could_not_run "cannot read the names file ${a#@}"
      while IFS= read -r line || [ -n "$line" ]; do
        if [ -n "$line" ]; then NAMES+=("$line"); fi
      done <"${a#@}"
    else
      NAMES+=("$a")
    fi
  done
}

# jq from the nixpkgs this flake locks, when jq is not on PATH: nix shell gives its path, and its folder goes first on
# PATH. Failing to get it is COULD NOT RUN, never FAIL, so a red run (--expect 1) cannot pass because a tool is missing.
need_jq() {
  if command -v jq >/dev/null 2>&1; then return 0; fi
  make_workdir
  local jq_bin
  jq_bin=$(nix shell --inputs-from "$REPO_ROOT" nixpkgs#jq -c sh -c 'command -v jq' 2>"$WORK/need_jq.err") \
    || { sed 's/^/    /' "$WORK/need_jq.err" >&2; could_not_run "cannot get jq with nix shell --inputs-from $REPO_ROOT nixpkgs#jq"; }
  [ -x "$jq_bin" ] || could_not_run "nix shell gave no usable jq (got: $jq_bin)"
  PATH="$(dirname "$jq_bin"):$PATH"
  export PATH
  command -v jq >/dev/null 2>&1 || could_not_run "jq is still not on PATH after adding $(dirname "$jq_bin")"
}
```

- [ ] **Step 2: Write `scripts/run-check.sh`**

```bash
#!/usr/bin/env bash
# Run one check, append a header, its whole output and its outcome to a log, and keep its status.
# Usage: run-check.sh LOG LABEL [--expect STATUS] -- COMMAND [ARGUMENT]...
#   Without --expect it exits with the command's status: 0 PASS, 1 FAIL, 2 COULD NOT RUN (any other status: 2).
#   With --expect N (a red run before a change, or a control) it exits 0 when the command's status is N, else 1.
set -uo pipefail
usage() { echo "COULD NOT RUN: usage: run-check.sh LOG LABEL [--expect STATUS] -- COMMAND [ARGUMENT]..." >&2; exit 2; }
[ $# -ge 4 ] || usage
log=$1 label=$2
shift 2
expect=""
if [ "$1" = --expect ]; then
  [ $# -ge 4 ] || usage
  expect=$2
  shift 2
fi
[ "$1" = -- ] || usage
shift
[ $# -ge 1 ] || usage
{
  echo '---'
  echo "$(date -Is) $label"
  printf 'command:'
  printf ' %q' "$@"
  echo
  if [ -n "$expect" ]; then echo "expected status: $expect"; fi
} >>"$log" || { echo "COULD NOT RUN: cannot write to $log" >&2; exit 2; }
"$@" 2>&1 | tee -a "$log"
status=${PIPESTATUS[0]}
case $status in
  0) word=PASS ;;
  1) word=FAIL ;;
  2) word="COULD NOT RUN" ;;
  *) word="COULD NOT RUN (unexpected status)" ;;
esac
if [ -z "$expect" ]; then
  echo "outcome: status $status, $word" | tee -a "$log"
  case $status in 0 | 1 | 2) exit "$status" ;; *) exit 2 ;; esac
fi
if [ "$status" = "$expect" ]; then
  echo "outcome: status $status, $word, as expected" | tee -a "$log"
  exit 0
fi
echo "outcome: status $status, $word, NOT AS EXPECTED (expected $expect)" | tee -a "$log"
exit 1
```

- [ ] **Step 3: Write `scripts/build-configs.sh`**

```bash
#!/usr/bin/env bash
# Build every configuration that imports homeModules.fcaddet, from the COMMITTED state of this repository.
# Usage: build-configs.sh OUT_DIR [--system FLAKE NIXOS_CONFIGURATION HM_USER [--with-this-repo]]
#   Always builds homeConfigurations.fcaddet and homeConfigurations.f_caddet (their activation packages).
#   --system also builds FLAKE#nixosConfigurations.NIXOS_CONFIGURATION: with its lock file as it is (any lock change
#   refused), or, with --with-this-repo, its home-fcaddet input overridden by this repository (nothing written).
# Writes into OUT_DIR, which must not exist: commit (the built commit), NAME.path and NAME.log for each build, and for
# a system build system-hm.path, the home-manager generation of HM_USER inside that system.
# Heavy: run it through heavy-job (--uses cpu).
source "$(dirname "$0")/lib/common.sh"

[ $# -ge 1 ] || could_not_run "usage: build-configs.sh OUT_DIR [--system FLAKE NIXOS_CONFIGURATION HM_USER [--with-this-repo]]"
out=$1
shift
sys_flake="" sys_name="" hm_user="" with_repo=no
if [ $# -gt 0 ]; then
  { [ "$1" = --system ] && [ $# -ge 4 ]; } || could_not_run "unexpected arguments: $*"
  sys_flake=$2 sys_name=$3 hm_user=$4
  shift 4
  if [ $# -gt 0 ]; then
    { [ "$1" = --with-this-repo ] && [ $# -eq 1 ]; } || could_not_run "unexpected arguments: $*"
    with_repo=yes
  fi
fi
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
[ ! -e "$out" ] || could_not_run "$out exists already; every build gets a new folder"
[ -z "$(git -C "$REPO_ROOT" status --porcelain)" ] || could_not_run "the working tree of $REPO_ROOT is not clean; only a commit is built"
mkdir -p "$out"
git -C "$REPO_ROOT" rev-parse HEAD >"$out/commit"
echo "commit: $(cat "$out/commit")"
repo="git+file://$REPO_ROOT"
failed=()
build() {  # NAME INSTALLABLE [NIX_ARGUMENT]...
  local name=$1
  shift
  echo "building $name: $1"
  if nix build --no-link --print-out-paths "$@" >"$out/$name.path" 2>"$out/$name.log"; then
    echo "built $name: $(cat "$out/$name.path")"
  else
    echo "FAILED $name; last lines of $out/$name.log:"
    tail -n 15 "$out/$name.log" | sed 's/^/    /'
    failed+=("$name")
  fi
}
build fcaddet "$repo#homeConfigurations.fcaddet.activationPackage"
build f_caddet "$repo#homeConfigurations.f_caddet.activationPackage"
if [ -n "$sys_flake" ]; then
  if [ "$with_repo" = yes ]; then sysargs=(--override-input home-fcaddet "$repo"); else sysargs=(--no-update-lock-file); fi
  build system "$sys_flake#nixosConfigurations.$sys_name.config.system.build.toplevel" "${sysargs[@]}"
  if [ -s "$out/system.path" ]; then
    hm=$(nix eval --raw "$sys_flake#nixosConfigurations.$sys_name.config.home-manager.users.$hm_user.home.activationPackage" "${sysargs[@]}" 2>>"$out/system.log") \
      || could_not_run "cannot evaluate the home-manager generation of $hm_user (see $out/system.log)"
    nix-store -q --requisites "$(cat "$out/system.path")" >"$out/system.closure"
    grep -qxF -- "$hm" "$out/system.closure" || could_not_run "$hm is not in the closure of the built system"
    echo "$hm" >"$out/system-hm.path"
    echo "home-manager generation of $hm_user: $hm"
  fi
fi
if [ "${#failed[@]}" -eq 0 ]; then pass "built from commit $(cat "$out/commit") into $out"; fi
fail "did not build: ${failed[*]} (logs in $out)"
```

- [ ] **Step 4: Make them executable and run the controls that need a dirty tree**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/run-check.sh" "$R/scripts/build-configs.sh"; chmod 644 "$R/scripts/lib/common.sh"
"$R/scripts/run-check.sh" "$L" "control: run-check maps an expected FAIL" --expect 1 -- false
"$R/scripts/run-check.sh" "$L" "control: run-check refuses a call without -- and a command"; echo "status $?"
"$R/scripts/run-check.sh" "$L" "control: run-check maps status 7 to COULD NOT RUN" -- bash -c 'exit 7'; echo "status $?"
"$R/scripts/run-check.sh" "$L" "control: build-configs refuses a dirty tree" --expect 2 -- "$R/scripts/build-configs.sh" "$M/builds/control-dirty"
```
Expected:
1. The first command prints `outcome: status 1, FAIL, as expected`.
2. The second has no `--` and no command. It prints `COULD NOT RUN: usage…`, then `status 2`, and writes nothing to the log.
3. The third prints `outcome: status 7, COULD NOT RUN (unexpected status)`, then `status 2`.
4. The fourth prints `COULD NOT RUN: the working tree … is not clean` and `as expected`. `$M/builds/control-dirty` was not created.

- [ ] **Step 5: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/lib/common.sh scripts/run-check.sh scripts/build-configs.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
feat(scripts): three-outcome check helpers, a logging runner and a build script

For the move of Claude Code and its plugins into home-manager
(docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `create mode 100755` for the two scripts and `100644` for `common.sh`. Nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 6: Control that needs a clean tree: an existing output folder is refused**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "control: build-configs refuses an existing folder" --expect 2 -- "$R/scripts/build-configs.sh" "$M/builds"
```
Expected: `COULD NOT RUN: … exists already`, then `as expected`.

- [ ] **Step 7: Baseline build of the two standalone configurations (heavy, detached)**

This is the known-good reference: if a later build fails, this run shows whether it failed before the change.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job run --detach --log "$M/builds/baseline.job.log" --what "dothome: baseline build of fcaddet and f_caddet before the Claude Code change" --eta 40 --uses cpu -- "$R/scripts/run-check.sh" "$L" "Task 1: baseline build of the standalone configurations" -- "$R/scripts/build-configs.sh" "$M/builds/baseline"
```
Then watch the printed wrapper PID as described in rule 4.

Expected:
- `PASS: built from commit <sha> into …/builds/baseline`;
- `heavy-job: done, status 0`.

A FAIL is a failure that existed before this work: stop and report it.

- [ ] **Step 8: Control: a failing build reports FAIL (heavy, quick once the baseline is cached)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: build-configs control (missing system configuration)" --eta 5 --uses cpu -- "$R/scripts/run-check.sh" "$L" "control: build-configs reports a failed build" --expect 1 -- "$R/scripts/build-configs.sh" "$M/builds/control-fail" --system /etc/nixos no-such-configuration francois
```
Run in the background. Expected: `FAILED system`, `FAIL: did not build: system`, then `as expected`.

- [ ] **Step 9: The test of `run-check.sh` and `common.sh`, red against `HEAD`**

`scripts/test-check-tools.sh` takes `run-check.sh` and `lib/common.sh` from a revision of this repository or from its working tree, copies them into its own scratch folder, and runs each case there: `run-check.sh` on small commands, with a log in the case's folder, and small scripts that source the copied `common.sh`. It changes nothing in dothome and takes a few seconds, so it runs without heavy-job. Its head lists the 31 cases and their expected results. A signal case first checks that its signal is not ignored in the shell that runs the test (`nohup` ignores HUP, and a non-interactive shell ignores INT in a job it starts with `&`): bash cannot trap a signal that was ignored when it started, so such a case would go red for a reason that is not in the two files, and it is COULD NOT RUN instead. Each control case gives `--expect-text` the message of its intended path, never a bare verdict, and a case's wrong path cannot print that message: `subshell-verdict`, for one, expects the whole refusal, because its "went on" message also holds the words "verdict in a subshell". The `source-lint` case reads every script of `scripts/` at the same revision and checks that each one that sources `lib/common.sh` does it with the checked line, so it checks the scripts of later tasks too whenever it runs.

Write `scripts/test-check-tools.sh`:
```bash
#!/usr/bin/env bash
# Test of run-check.sh and lib/common.sh. It changes nothing in this repository: each case runs on copies of the two
# files, in its own scratch folder.
# Usage: test-check-tools.sh REVISION|worktree
#   run-check.sh and lib/common.sh are taken from REVISION of this repository, or from its working tree; the source-line
#   case reads the scripts of scripts/ at the same place.
# Cases of run-check.sh and their expected results:
#   pass, unexpected-status, usage, log-folder-missing: the status mapped as before; a call without -- and a command, or a
#                 log it cannot write, is COULD NOT RUN, and the check is not run
#   text-missing  --expect 2 with the text of the intended path, which a crash before it never printed: NOT AS EXPECTED
#   text-found    the same, the intended path reached: as expected
#   status-differs  the text printed, another status: NOT AS EXPECTED
#   no-text, empty-status, word-status: --expect without --expect-text, or with no number, is a usage error
#   no-final-newline  output without a final newline: the outcome still starts a line, on the screen and in the log
#   log-unwritable  the log made read-only by the check: the check's status and outcome on the screen, then COULD NOT
#                 RUN, whatever that status
#   leftover-child  the check leaves a process holding its output: run-check returns without waiting for it
#   run-check-signal  TERM to run-check and the check while it runs: the outcome line says so, COULD NOT RUN
#   run-check-term-alone  TERM to run-check alone: it waits for the check, prints its output, and its outcome names
#                 SIGTERM, COULD NOT RUN
#   run-check-killed  run-check killed by SIGKILL, which it cannot trap, while the check runs: the log's header names
#                 the file that holds the check's output so far, and the file stays
#   Every case but run-check-killed also checks that the output file its log's header names is gone: run-check
#   removes it when it ends. log-folder-missing, whose log is never written, gives run-check a TMPDIR of its own, which
#   must be empty afterwards.
# Cases of common.sh:
#   verdicts, stop-before-verdict, names, source-missing: pass, fail and could_not_run end in 0, 1 and 2; a stop before
#                 a verdict is COULD NOT RUN, and the scratch folder is removed even when a folder in it cannot be
#                 searched; expand_names reads names and @FILEs; the source line below stops a script whose common.sh
#                 is missing
#   signal-hup, signal-int, signal-term  the signal ends the script in COULD NOT RUN, naming it
#   subshell-verdict, pipeline-verdict  a verdict there is COULD NOT RUN, and the script does not go on
#   trap-first    an exit right after common.sh's "set -euo pipefail" (planted in a copy), in a script that loads it
#                 with the source line below, is COULD NOT RUN
#   folder-unknown, root-unknown  common.sh cannot find the script's folder, or the root of the repository: COULD NOT
#                 RUN, naming it (the source line keeps set -e from acting in common.sh, so its cds are checked by hand)
#   source-lint   every script of scripts/ that sources lib/common.sh does it with the source line below
#   empty-names, empty-names-file  expand_names with no name at all is COULD NOT RUN
# PASS when every case gives its expected result; FAIL names the others. COULD NOT RUN when a case cannot be set up,
# and for a signal case whose signal is ignored in this shell (started with nohup, or as a background job of a
# non-interactive shell): the script under test could not trap it.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

# shellcheck disable=SC2016
SOURCE_LINE='source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }'

[ $# -eq 1 ] || could_not_run "usage: test-check-tools.sh REVISION|worktree"
src=$1
make_workdir
T=$WORK/tools
mkdir -p "$T/lib"
for f in run-check.sh lib/common.sh; do
  if [ "$src" = worktree ]; then
    cp "$REPO_ROOT/scripts/$f" "$T/$f" || could_not_run "cannot copy scripts/$f from the working tree"
  else
    git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$T/$f" || could_not_run "no scripts/$f at $src"
  fi
done
chmod 755 "$T/run-check.sh"
RC=$T/run-check.sh
CM=$T/lib/common.sh
echo "under test, at $src: run-check.sh (sha256 $(sha256sum "$RC" | cut -c1-16)), lib/common.sh (sha256 $(sha256sum "$CM" | cut -c1-16))"

problems=()
cases=0
d=""
st=0
wrong=""
begin() {  # NAME: a new case folder $d
  d=$WORK/case-$1
  mkdir -p "$d"
  st=0
  wrong=""
  cases=$((cases + 1))
  echo "case $1:"
}
show() { sed 's/^/    /' "$d/out"; }
want() {  # STATUS TEXT: the case's status, and a text its output must hold
  [ "$st" = "$1" ] || wrong+="; status $st, not $1"
  grep -qF -- "$2" "$d/out" || wrong+="; no \"$2\""
}
output_files() { awk 'prev ~ /^command:/ && /^output: / { print substr($0, 9) } { prev = $0 }' "$d/log"; }
end() {  # NAME: the case's verdict; every output file the case's log names must be gone, except run-check-killed's
  local f files=""
  if [ "$1" != run-check-killed ] && [ -f "$d/log" ]; then files=$(output_files); fi
  while IFS= read -r f; do
    if [ -n "$f" ] && [ -e "$f" ]; then
      wrong+="; run-check left its output file $f"
      case ${f##*/} in tmp.??????????) rm -f -- "$f" ;; esac
    fi
  done <<<"$files"
  if [ -z "$wrong" ]; then
    echo "case $1: as expected"
  else
    echo "WRONG: case $1: ${wrong#; }"
    problems+=("$1")
  fi
}
rc() {  # RUN-CHECK ARGUMENT AFTER THE LABEL...: run-check with the log $d/log
  "$RC" "$d/log" "a test case" "$@" >"$d/out" 2>&1 </dev/null || st=$?
  show
}
script() {  # BODY: $d/x.sh, a script that sources the common.sh under test, then runs BODY
  printf '#!/usr/bin/env bash\nsource "%s" || exit 3\n%s\n' "$CM" "$1" >"$d/x.sh"
  chmod 755 "$d/x.sh"
}
run_script() { "$d/x.sh" "$@" >"$d/out" 2>&1 </dev/null || st=$?; show; }
ignored() {  # SIGNAL: true when SIGNAL is ignored in this shell, so in all it starts: bash cannot trap such a signal
  local n k v mask=""
  n=$(kill -l "$1") || could_not_run "no signal named $1"
  while read -r k v; do
    if [ "$k" = SigIgn: ]; then mask=$v; fi
  done </proc/self/status
  [[ $mask =~ ^[0-9a-f]{16}$ ]] || could_not_run "cannot read SigIgn in /proc/self/status (got '$mask')"
  (( (0x$mask >> (n - 1)) & 1 ))
}
start_rc() {  # BODY: run-check, in a process group of its own, runs bash -c BODY with $1 the case folder; sets pid when
              # the check has made $d/ready
  local i
  set -m
  "$RC" "$d/log" "a test case" -- bash -c "$1" _ "$d" >"$d/out" 2>&1 </dev/null &
  pid=$!
  set +m
  for i in $(seq 50); do
    if [ -e "$d/ready" ]; then return 0; fi
    sleep 0.1
  done
  kill -s KILL -- "-$pid" 2>/dev/null || true
  could_not_run "case ${d##*/case-}: the check did not start within 5 s"
}
signal_case() {  # NAME SIGNAL [RUN-CHECK]: a script (or run-check running it) stopped by SIGNAL sent to its process group
  local name=$1 sig=$2 how=${3:-} pid i ready=no
  begin "$name"
  if ignored "$sig"; then
    could_not_run "case $name: SIG$sig is ignored in this shell (started with nohup, or as a background job?), so the script under test cannot trap it"
  fi
  script 'echo "started"; sleep 30; pass "not stopped"'
  set -m
  if [ "$how" = run-check ]; then
    "$RC" "$d/log" "a test case" -- "$d/x.sh" >"$d/out" 2>&1 </dev/null &
  else
    "$d/x.sh" >"$d/out" 2>&1 </dev/null &
  fi
  pid=$!
  set +m
  for i in $(seq 50); do
    if pgrep -g "$pid" -x sleep >/dev/null; then ready=yes; break; fi
    sleep 0.1
  done
  if [ "$ready" = no ]; then
    kill -s KILL -- "-$pid" 2>/dev/null || true
    could_not_run "case $name: the script did not reach its sleep within 5 s"
  fi
  kill -s "$sig" -- "-$pid" 2>/dev/null || could_not_run "case $name: cannot send SIG$sig to process group $pid"
  { wait "$pid"; } 2>/dev/null || st=$?
  show
}

begin pass
rc -- bash -c 'echo "PASS: fine"'
want 0 "outcome: status 0, PASS"
end pass

begin unexpected-status
rc -- bash -c 'exit 7'
want 2 "outcome: status 7, COULD NOT RUN (unexpected status)"
end unexpected-status

begin usage
"$RC" "$d/log" "a test case" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "COULD NOT RUN: usage: run-check.sh LOG LABEL"
[ ! -e "$d/log" ] || wrong+="; the log was written"
end usage

begin log-folder-missing
mkdir "$d/tmp"
TMPDIR="$d/tmp" "$RC" "$d/missing/log" "a test case" -- touch "$d/ran" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "cannot write to $d/missing/log (the check was not run)"
[ ! -e "$d/ran" ] || wrong+="; the check ran without a log"
# No log, so no header names the output file: run-check had a TMPDIR of its own, which must be empty now.
[ -z "$(ls -A "$d/tmp")" ] || wrong+="; run-check left a file in its TMPDIR $d/tmp: $(ls -A "$d/tmp")"
end log-folder-missing

begin text-missing
rc --expect 2 --expect-text "cannot read the names file /nonexistent" -- bash -c 'set -u; source "$1"; echo "$undefined_var"; expand_names @/nonexistent' _ "$CM"
want 1 "NOT AS EXPECTED (the output does not hold the expected text: cannot read the names file /nonexistent)"
end text-missing

begin text-found
rc --expect 2 --expect-text "cannot read the names file /nonexistent" -- bash -c 'set -u; source "$1"; expand_names @/nonexistent' _ "$CM"
want 0 "outcome: status 2, COULD NOT RUN, as expected"
end text-found

begin status-differs
rc --expect 1 --expect-text "FAIL: planted" -- bash -c 'echo "FAIL: planted"; exit 2'
want 1 "NOT AS EXPECTED (expected status 1)"
end status-differs

begin no-text
rc --expect 1 -- false
want 2 "(--expect needs --expect-text)"
end no-text

begin empty-status
rc --expect "" -- false
want 2 "(--expect needs a status number, got '')"
end empty-status

begin word-status
rc --expect 1x -- false
want 2 "(--expect needs a status number, got '1x')"
end word-status

begin no-final-newline
rc -- printf 'last words'
want 0 "outcome: status 0, PASS"
grep -qx 'last words' "$d/out" || wrong+="; on the screen, the outcome does not start its own line"
grep -qx 'last words' "$d/log" || wrong+="; in the log, the outcome does not start its own line"
end no-final-newline

begin log-unwritable
rc -- bash -c 'chmod 444 "$1"; echo "PASS: checked"' _ "$d/log"
want 2 "cannot write to $d/log (the output and the outcome above are not in it)"
grep -qxF "outcome: status 0, PASS" "$d/out" || wrong+="; the screen has no line \"outcome: status 0, PASS\""
chmod 644 "$d/log"
end log-unwritable

begin leftover-child
t0=$(date +%s%N)
rc -- bash -c 'sleep 6 & echo "$!" >"$1"; echo "PASS: started"' _ "$d/leftover.pid"
ms=$((($(date +%s%N) - t0) / 1000000))
left=$(cat "$d/leftover.pid" 2>/dev/null) || could_not_run "case leftover-child: the check did not start its leftover process"
kill "$left" 2>/dev/null || true
echo "    run-check returned after $ms ms"
want 0 "outcome: status 0, PASS"
[ "$ms" -lt 3000 ] || wrong+="; run-check waited $ms ms for the process left behind"
end leftover-child

signal_case run-check-signal TERM run-check
want 2 "COULD NOT RUN (run-check got SIGTERM)"
grep -qF "COULD NOT RUN (run-check got SIGTERM)" "$d/log" 2>/dev/null || wrong+="; the log has no outcome naming SIGTERM"
end run-check-signal

begin run-check-term-alone
if ignored TERM; then could_not_run "case run-check-term-alone: SIGTERM is ignored in this shell, so run-check cannot trap it"; fi
# The check waits 10 s at most for the release, so it ends by itself if this test stops before making it.
start_rc 'touch "$1/ready"; for i in $(seq 100); do if [ -e "$1/release" ]; then echo "PASS: released"; exit 0; fi; sleep 0.1; done; echo "FAIL: not released within 10 s"; exit 1'
kill -s TERM "$pid" || { kill -s KILL -- "-$pid" 2>/dev/null || true; could_not_run "case run-check-term-alone: cannot send SIGTERM to run-check ($pid)"; }
touch "$d/release"
{ wait "$pid"; } 2>/dev/null || st=$?
show
want 2 "outcome: status 0, COULD NOT RUN (run-check got SIGTERM)"
grep -qxF "PASS: released" "$d/out" || wrong+="; the check's output, written after the TERM, is not on the screen"
grep -qF "outcome: status 0, COULD NOT RUN (run-check got SIGTERM)" "$d/log" 2>/dev/null || wrong+="; the log has no outcome naming SIGTERM"
end run-check-term-alone

begin run-check-killed
start_rc 'echo "written before the kill"; touch "$1/ready"; sleep 30'
kill -s KILL "$pid" || { kill -s KILL -- "-$pid" 2>/dev/null || true; could_not_run "case run-check-killed: cannot send SIGKILL to run-check ($pid)"; }
{ wait "$pid"; } 2>/dev/null || st=$?
kill -s KILL -- "-$pid" 2>/dev/null || true
show
[ "$st" = 137 ] || wrong+="; status $st, not 137"
kept=$(output_files)
if [ -z "$kept" ]; then
  wrong+="; the log's header names no output file"
elif grep -qxF "written before the kill" "$kept" 2>/dev/null; then
  echo "    the log's header names $kept, which holds the check's output"
else
  wrong+="; $kept, named by the log's header, does not hold the check's output"
fi
case ${kept##*/} in tmp.??????????) rm -f -- "$kept" ;; esac
end run-check-killed

begin verdicts
for v in "pass ok:0" "fail wrong:1" "could_not_run missing:2"; do
  script "${v%:*}"
  st=0
  run_script
  [ "$st" = "${v##*:}" ] || wrong+="; ${v%:*} gave status $st, not ${v##*:}"
done
end verdicts

begin stop-before-verdict
script 'make_workdir; mkdir -p "$WORK/locked/inner"; touch "$WORK/locked/inner/f"; chmod 600 "$WORK/locked"; echo "$WORK" >"$1"; false; pass "not reached"'
run_script "$d/work"
want 2 "COULD NOT RUN: x.sh stopped before reaching a verdict (status 1)"
scratch=$(cat "$d/work" 2>/dev/null) || true
if [ -z "$scratch" ]; then
  wrong+="; the script did not say where its scratch folder was"
elif [ -e "$scratch" ]; then
  wrong+="; its scratch folder $scratch, which holds a folder without search permission, is still there"
  case ${scratch##*/} in tmp.??????????) { chmod -R u+rwX "$scratch" && rm -rf -- "$scratch"; } || true ;; esac
fi
end stop-before-verdict

begin names
printf 'b\n\nc' >"$d/two"
script 'expand_names a "@$1"; pass "names: ${NAMES[*]}"'
run_script "$d/two"
want 0 "PASS: names: a b c"
end names

begin source-missing
mkdir -p "$d/s"
printf '#!/usr/bin/env bash\n%s\npass "loaded"\n' "$SOURCE_LINE" >"$d/s/x.sh"
chmod 755 "$d/s/x.sh"
"$d/s/x.sh" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "COULD NOT RUN: cannot load $d/s/lib/common.sh"
end source-missing

for sig in HUP INT TERM; do
  signal_case "signal-${sig,,}" "$sig"
  want 2 "COULD NOT RUN: x.sh stopped by SIG$sig before reaching a verdict"
  end "signal-${sig,,}"
done

begin subshell-verdict
script '( pass "inside a subshell" ); fail "the script went on after a verdict in a subshell"'
run_script
want 2 "COULD NOT RUN: verdict in a subshell or a pipeline, which cannot end x.sh: PASS: inside a subshell"
! grep -qF "went on" "$d/out" || wrong+="; the script went on"
end subshell-verdict

begin pipeline-verdict
script 'pass "inside a pipeline" | cat; fail "the script went on after a verdict in a pipeline"'
run_script
want 2 "COULD NOT RUN: verdict in a subshell or a pipeline, which cannot end x.sh: PASS: inside a pipeline"
! grep -qF "went on" "$d/out" || wrong+="; the script went on"
end pipeline-verdict

begin trap-first
mkdir -p "$d/lib"
sed 's/^set -euo pipefail$/&\nexit 1 # planted/' "$CM" >"$d/lib/common.sh"
[ "$(grep -c '^exit 1 # planted$' "$d/lib/common.sh")" = 1 ] || could_not_run "case trap-first: the exit was not planted"
printf '#!/usr/bin/env bash\n%s\npass "loaded"\n' "$SOURCE_LINE" >"$d/x.sh"
chmod 755 "$d/x.sh"
"$d/x.sh" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "COULD NOT RUN: x.sh stopped before reaching a verdict (status 1)"
end trap-first

begin folder-unknown
bash -c 'source "$1" || exit 3; pass "loaded"' "$d/missing/x.sh" "$CM" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "COULD NOT RUN: cannot find the folder of $d/missing/x.sh"
end folder-unknown

begin root-unknown
mkdir -p "$d/top/a/lib"
cp "$CM" "$d/top/a/lib/common.sh"
printf '#!/usr/bin/env bash\n%s\npass "loaded"\n' "$SOURCE_LINE" >"$d/top/a/x.sh"
chmod 755 "$d/top/a/x.sh"
# The root, two folders above lib/, made unsearchable: the script, started from its own folder, still loads common.sh.
(cd "$d/top/a" && chmod 600 "$d/top" && ./x.sh) >"$d/out" 2>&1 </dev/null || st=$?
chmod 755 "$d/top"
show
want 2 "COULD NOT RUN: cannot find the root of the repository from ./lib/common.sh"
end root-unknown

begin source-lint
if [ "$src" = worktree ]; then
  find "$REPO_ROOT/scripts" -maxdepth 1 -type f -name '*.sh' -printf '%f\n' | sort >"$d/list"
else
  git -C "$REPO_ROOT" ls-tree --name-only "${src}:scripts/" | grep '\.sh$' >"$d/list" || true
fi
n=0
while IFS= read -r f; do
  if [ "$src" = worktree ]; then cp "$REPO_ROOT/scripts/$f" "$d/f"; else git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$d/f"; fi
  grep -q '^source .*lib/common\.sh' "$d/f" || continue
  n=$((n + 1))
  if grep '^source .*lib/common\.sh' "$d/f" | grep -qvxF -- "$SOURCE_LINE"; then
    echo "    $f: $(grep -m1 '^source .*lib/common\.sh' "$d/f")"
    wrong+="; $f sources lib/common.sh without the checked line"
  else
    echo "    $f: checked"
  fi
done <"$d/list"
[ "$n" -gt 0 ] || could_not_run "case source-lint: no script of scripts/ at $src sources lib/common.sh"
end source-lint

begin empty-names
script 'expand_names; pass "expand_names gave ${#NAMES[@]} names"'
run_script
want 2 "COULD NOT RUN: no name given"
end empty-names

begin empty-names-file
printf '\n\n' >"$d/empty"
script 'expand_names "@$1"; pass "expand_names gave ${#NAMES[@]} names"'
run_script "$d/empty"
want 2 "COULD NOT RUN: no name given"
end empty-names-file

if [ "${#problems[@]}" -eq 0 ]; then pass "$cases cases as expected for run-check.sh and common.sh at $src"; fi
fail "${#problems[@]} of $cases cases not as expected for run-check.sh and common.sh at $src: ${problems[*]}"
```

Then run it red, against the two files as `HEAD` holds them, before any change. The first check confirms that `scripts/` at `HEAD` and in the working tree is still `2cbe5d5`'s. This is the last run of `2cbe5d5`'s `run-check.sh`, whose `--expect` takes no text, so this one line has none.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log; FIRST=2cbe5d51939e5e680e82d30cc78eae96e4e3b0e8
chmod 755 "$R/scripts/test-check-tools.sh"
git -C "$R" diff --quiet "$FIRST" HEAD -- scripts/ && git -C "$R" diff --quiet HEAD -- scripts/ && echo "scripts/ at HEAD and in the working tree are those of $FIRST"
"$R/scripts/run-check.sh" "$L" "red: run-check and common.sh at HEAD: no --expect-text, no signal traps, no check of where a verdict is given or of the folders common.sh finds" --expect 1 -- "$R/scripts/test-check-tools.sh" HEAD
```
Expected:
1. "scripts/ at HEAD and in the working tree are those of 2cbe5d51939e5e680e82d30cc78eae96e4e3b0e8". Without it, stop (rule 3): the red run would not test the committed version. The new test file is untracked, so `git diff` does not see it.
2. A line naming the two files under test with their sha256, then each case's output, indented, then its verdict:
   - `as expected` for `pass`, `unexpected-status`, `usage`, `verdicts`, `names` and `source-missing`: what `2cbe5d5` already does, kept;
   - `WRONG` for the 25 others:
     - `log-folder-missing` and `log-unwritable`: no message saying what the log lacks ("(the check was not run)", "(the output and the outcome above are not in it)"), and `log-unwritable` ends in status 0;
     - `text-missing`, `text-found`, `status-differs` and `no-text`: this `run-check.sh` does not know `--expect-text`, so the first three end in its usage error and `no-text` is accepted; `empty-status` and `word-status`: any value after `--expect` is accepted;
     - `no-final-newline`: the outcome follows `last words` on the same line, on the screen and in the log;
     - `leftover-child`: "run-check waited 6… ms for the process left behind";
     - `run-check-signal`, `run-check-term-alone`, `signal-hup`, `signal-int` and `signal-term`: statuses 143, 143, 129, 130 and 143, and no message naming the signal;
     - `run-check-killed`: "the log's header names no output file";
     - `stop-before-verdict`: COULD NOT RUN as before, but "its scratch folder …, which holds a folder without search permission, is still there": the exit trap's `chmod -R u+w` cannot enter that folder;
     - `subshell-verdict` and `pipeline-verdict`: status 1, "the script went on";
     - `trap-first`: status 1, and no message;
     - `folder-unknown` and `root-unknown`: status 0 and "PASS: loaded": the script went on without its folder or without the root;
     - `source-lint`: "build-configs.sh sources lib/common.sh without the checked line";
     - `empty-names` and `empty-names-file`: status 0, the scripts ran on no name.
3. FAIL "25 of 31 cases not as expected for run-check.sh and common.sh at HEAD: log-folder-missing text-missing text-found status-differs no-text empty-status word-status no-final-newline log-unwritable leftover-child run-check-signal run-check-term-alone run-check-killed stop-before-verdict signal-hup signal-int signal-term subshell-verdict pipeline-verdict trap-first folder-unknown root-unknown source-lint empty-names empty-names-file", then `outcome: status 1, FAIL, as expected`.

A COULD NOT RUN (`status 2`, NOT AS EXPECTED) means that a case could not be set up, for example a script that did not reach its `sleep` within 5 seconds, or a signal that the shell running the test ignores: stop and report it (rule 3).

- [ ] **Step 10: The new `common.sh` and `run-check.sh`, and the checked source line; the test passes**

Replace `scripts/lib/common.sh` with:
```bash
# shellcheck shell=bash
# Sourced by the scripts of scripts/, each with this line, so that a missing or unreadable file stops it too:
#   source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
# Each script ends in exactly one of three outcomes, never silently:
#   exit 0  PASS           the checked state is the expected one
#   exit 1  FAIL           the checked state is wrong or absent
#   exit 2  COULD NOT RUN  a tool or an input is missing, the usage is wrong, or the script stopped before a verdict
# The traps come first, so that a stop anywhere after them ends in COULD NOT RUN: an exit, a signal or an unset
# variable, in this file too. A command that fails in this file does not stop the script, though: the source line
# above is on the left of ||, and bash ignores set -e in all that runs there, this whole file included. So each command
# of this file that can fail is checked by hand.
WORK=""
_verdict=""
_signal=""

_on_exit() {
  local status=$?
  if [ -n "$WORK" ] && [ -d "$WORK" ]; then
    # u+rwX, not only u+w: a folder left without search permission is entered too, so it can be removed.
    chmod -R u+rwX "$WORK" 2>/dev/null || true
    rm -rf -- "$WORK" || true
  fi
  if [ -n "$_signal" ]; then
    echo "COULD NOT RUN: $(basename "$0") stopped by SIG$_signal before reaching a verdict" >&2
    exit 2
  fi
  if [ -z "$_verdict" ]; then
    echo "COULD NOT RUN: $(basename "$0") stopped before reaching a verdict (status $status)" >&2
    exit 2
  fi
}
# HUP, INT and TERM end the script in COULD NOT RUN, through the exit trap, which names the signal.
_on_signal() { _signal=$1; exit 2; }
trap _on_exit EXIT
trap '_on_signal HUP' HUP
trap '_on_signal INT' INT
trap '_on_signal TERM' TERM
set -euo pipefail

# A verdict counts only in the script's own shell. In a subshell or a pipeline its exit would end that part alone and
# the script would go on, so there it is COULD NOT RUN, which names the verdict it would have given.
_verdict_here() {
  if [ "$BASHPID" != "$$" ]; then
    echo "COULD NOT RUN: verdict in a subshell or a pipeline, which cannot end $(basename "$0"): $*" >&2
    exit 2
  fi
}
pass() { _verdict_here "PASS: $*"; _verdict=pass; echo "PASS: $*"; exit 0; }
fail() { _verdict_here "FAIL: $*"; _verdict=fail; echo "FAIL: $*"; exit 1; }
could_not_run() { _verdict_here "COULD NOT RUN: $*"; _verdict=could-not-run; echo "COULD NOT RUN: $*" >&2; exit 2; }

# The script's path, and the root of this repository, two folders above this file's. Their cds are checked by hand
# (see the top of this file).
SCRIPT_PATH=$(cd "$(dirname "$0")" && pwd) || could_not_run "cannot find the folder of $0"
SCRIPT_PATH="$SCRIPT_PATH/$(basename "$0")"
REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd) \
  || could_not_run "cannot find the root of the repository from ${BASH_SOURCE[0]}"

# A private scratch folder, removed on exit.
make_workdir() { if [ -z "$WORK" ]; then WORK="$(mktemp -d)"; fi; }

# Names from the arguments; an argument "@FILE" stands for the names in FILE, one per line. Sets NAMES, which is never
# empty: no name at all is COULD NOT RUN.
expand_names() {
  NAMES=()
  local a line
  for a in "$@"; do
    if [ "${a#@}" != "$a" ]; then
      [ -r "${a#@}" ] || could_not_run "cannot read the names file ${a#@}"
      while IFS= read -r line || [ -n "$line" ]; do
        if [ -n "$line" ]; then NAMES+=("$line"); fi
      done <"${a#@}"
    else
      NAMES+=("$a")
    fi
  done
  [ "${#NAMES[@]}" -gt 0 ] || could_not_run "no name given: the arguments, and the files they name with @, hold none"
}

# jq from the nixpkgs this flake locks, when jq is not on PATH: nix shell gives its path, and its folder goes first on
# PATH. Failing to get it is COULD NOT RUN, never FAIL, so a red run (--expect 1) cannot pass because a tool is missing.
need_jq() {
  if command -v jq >/dev/null 2>&1; then return 0; fi
  make_workdir
  local jq_bin
  jq_bin=$(nix shell --inputs-from "$REPO_ROOT" nixpkgs#jq -c sh -c 'command -v jq' 2>"$WORK/need_jq.err") \
    || { sed 's/^/    /' "$WORK/need_jq.err" >&2; could_not_run "cannot get jq with nix shell --inputs-from $REPO_ROOT nixpkgs#jq"; }
  [ -x "$jq_bin" ] || could_not_run "nix shell gave no usable jq (got: $jq_bin)"
  PATH="$(dirname "$jq_bin"):$PATH"
  export PATH
  command -v jq >/dev/null 2>&1 || could_not_run "jq is still not on PATH after adding $(dirname "$jq_bin")"
}
```

Against `2cbe5d5`: the traps come first, then `set -euo pipefail` (defect 4, the traps); `_on_signal` ends a stop by HUP, INT or TERM in COULD NOT RUN naming the signal; the verdict functions come before `SCRIPT_PATH` and `REPO_ROOT`, whose `cd`s are checked by hand, because `set -e` does not act while the source line loads the file (it is on the left of `||`), so a `cd` that failed left `REPO_ROOT` empty and the script went on; `_verdict_here` refuses a verdict outside the script's own shell (a subshell or a pipeline, where `$BASHPID` is not `$$`), naming the verdict, so a control's text still finds the reason; `expand_names` refuses an empty list; the exit trap restores `u+rwX`, not only `u+w`, before it removes the scratch folder, so a folder in it left without search permission is removed too. `need_jq` is unchanged and stays the file's last function: phase 2 adds `read_map` after it.

Replace `scripts/run-check.sh` with:
```bash
#!/usr/bin/env bash
# Run one check, append a header, its whole output and its outcome to a log, and keep its status.
# Usage: run-check.sh LOG LABEL [--expect STATUS --expect-text TEXT] -- COMMAND [ARGUMENT]...
#   Without --expect it exits with the command's status: 0 PASS, 1 FAIL, 2 COULD NOT RUN (any other status: 2).
#   --expect N is for a red run before a change, or a control. It needs --expect-text TEXT: a fixed string that only
#   the intended path prints, such as the reason in its message. run-check then exits 0 when the status is N and the
#   output holds TEXT, else 1 with NOT AS EXPECTED, which names what differed.
#   The command's output (stdout and stderr) goes to a file, printed and added to the log when the command ends, so a
#   process the command leaves running cannot hold run-check by keeping that output open. The log's header names that
#   file, which stays if run-check is killed by a signal it cannot trap (SIGKILL, the OOM killer).
#   The outcome is printed before anything goes to the log after the header. A log that cannot be written, and HUP,
#   INT or TERM, end in COULD NOT RUN (exit 2).
set -uo pipefail
usage() {
  echo "COULD NOT RUN: usage: run-check.sh LOG LABEL [--expect STATUS --expect-text TEXT] -- COMMAND [ARGUMENT]...${1:+ ($1)}" >&2
  exit 2
}
[ $# -ge 4 ] || usage
log=$1 label=$2
shift 2
expect="" text=""
if [ "$1" = --expect ]; then
  expect=$2
  case $expect in '' | *[!0-9]*) usage "--expect needs a status number, got '$expect'" ;; esac
  [ "${3:-}" = --expect-text ] || usage "--expect needs --expect-text"
  text=${4:-}
  [ -n "$text" ] || usage "--expect-text needs a text"
  shift 4
fi
[ "${1:-}" = -- ] || usage
shift
[ $# -ge 1 ] || usage

signal=""
trap 'signal=HUP' HUP
trap 'signal=INT' INT
trap 'signal=TERM' TERM
out=$(mktemp) || { echo "COULD NOT RUN: cannot make a temporary file for the output" >&2; exit 2; }
# The exit trap removes the output file; a signal that cannot be trapped skips it, so the file stays.
trap 'rm -f -- "$out"' EXIT
cannot_log() { echo "COULD NOT RUN: cannot write to $log$1" >&2; exit 2; }
# Lines for the log, each starting on a line of its own whatever the log ended with.
to_log() {
  if [ -s "$log" ] && [ -n "$(tail -c 1 "$log")" ]; then printf '\n' >>"$log" || return 1; fi
  printf '%s\n' "$@" >>"$log"
}
header=("---" "$(date -Is) $label" "command:$(printf ' %q' "$@")" "output: $out")
if [ -n "$expect" ]; then header+=("expected status: $expect" "expected text: $text"); fi
to_log "${header[@]}" || cannot_log " (the check was not run)"
"$@" >"$out" 2>&1
status=$?
case $status in
  0) word=PASS ;;
  1) word=FAIL ;;
  2) word="COULD NOT RUN" ;;
  *) word="COULD NOT RUN (unexpected status)" ;;
esac
if [ -n "$signal" ]; then
  line="outcome: status $status, COULD NOT RUN (run-check got SIG$signal)" code=2
elif [ -z "$expect" ]; then
  line="outcome: status $status, $word" code=2
  case $status in 0 | 1 | 2) code=$status ;; esac
elif [ "$status" = "$expect" ] && grep -qF -- "$text" "$out"; then
  line="outcome: status $status, $word, as expected" code=0
else
  why=""
  [ "$status" = "$expect" ] || why="expected status $expect"
  grep -qF -- "$text" "$out" || why="${why:+$why; }the output does not hold the expected text: $text"
  line="outcome: status $status, $word, NOT AS EXPECTED ($why)" code=1
fi
# The output, a line break if its last line has none, then the outcome: on the screen first, then in the log in one
# write, so a log that cannot take them still leaves the outcome on the screen.
nl=""
if [ -s "$out" ] && [ -n "$(tail -c 1 "$out")" ]; then nl=$'\n'; fi
cat "$out"
printf '%s%s\n' "$nl" "$line"
{ cat "$out" && printf '%s%s\n' "$nl" "$line"; } >>"$log" || cannot_log " (the output and the outcome above are not in it)"
exit "$code"
```

Against `2cbe5d5`: `--expect` takes a number and needs `--expect-text`, each refusal naming its reason; the command's output goes to a file, printed and added to the log when the command ends, so a process it leaves running cannot hold `run-check`, and the log's header names that file, which stays when `run-check` is killed by a signal it cannot trap (its exit trap removes the file, and SIGKILL skips the trap); the outcome is printed before the output and the outcome go to the log, in one write, so a log that cannot take them no longer hides the check's status; each log write that fails is COULD NOT RUN, naming what the log lacks; each block written to the log starts on a line of its own; HUP, INT and TERM end in COULD NOT RUN; `NOT AS EXPECTED (…)` names the status expected, the text missing, or both.

In `scripts/build-configs.sh`, replace its source line:
```bash
source "$(dirname "$0")/lib/common.sh"
```
with:
```bash
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
```

Every later script of this plan starts with this line, so that a `common.sh` that cannot be read stops the script in COULD NOT RUN.

Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
for f in scripts/lib/common.sh scripts/run-check.sh scripts/build-configs.sh; do bash -n "$R/$f" && echo "syntax ok: $f"; done
git -C "$R" diff --stat -- scripts/lib/common.sh scripts/run-check.sh scripts/build-configs.sh
"$R/scripts/run-check.sh" "$L" "run-check and common.sh (working tree): the expected text, the log, a process left running, signals, verdicts in a subshell, the folders common.sh finds, the source lines" -- "$R/scripts/test-check-tools.sh" worktree
```
Expected:
1. Three `syntax ok` lines; then `scripts/build-configs.sh | 2 +-`, `scripts/lib/common.sh | 51 ++…--`, `scripts/run-check.sh | 85 ++…--` and `3 files changed, 101 insertions(+), 37 deletions(-)`.
2. The 31 cases `as expected`, then PASS "31 cases as expected for run-check.sh and common.sh at worktree", then `outcome: status 0, PASS`. From here on every check runs through the new `run-check.sh`.

- [ ] **Step 11: Commit the tools and their test; the committed version passes; step 4's controls of `run-check.sh` in the new form**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/lib/common.sh scripts/run-check.sh scripts/build-configs.sh scripts/test-check-tools.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
fix(scripts): run-check checks the expected text; common.sh stops on signals and misplaced verdicts

run-check.sh: --expect takes a number and needs --expect-text, a text only
the intended path prints, so a check that stops early for another reason with
the same status is NOT AS EXPECTED. The outcome starts a line of its own and
is printed before the log is written; a log it cannot write is COULD NOT RUN,
and HUP, INT and TERM are COULD NOT RUN. The check's output goes to a file
first, so a process the check leaves running cannot hold run-check; the log's
header names that file, which stays if run-check is killed by SIGKILL.

lib/common.sh: the traps come first; HUP, INT and TERM end a script in COULD
NOT RUN, naming the signal; a verdict given in a subshell or a pipeline is
COULD NOT RUN instead of ending that part alone; the script's folder and the
repository's root are checked where they are found, since set -e does not act
while the source line loads the file; expand_names refuses an empty list; and
the exit trap removes a scratch folder even if a folder in it cannot be
searched. build-configs.sh checks its source of common.sh.

scripts/test-check-tools.sh shows each of these on copies; it failed against
2cbe5d5 before this change.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
"$R/scripts/run-check.sh" "$L" "run-check and common.sh as committed: the test passes" -- "$R/scripts/test-check-tools.sh" HEAD
"$R/scripts/run-check.sh" "$L" "control: run-check maps an expected FAIL, with its text" --expect 1 --expect-text "a planted failure" -- bash -c 'echo "FAIL: a planted failure"; exit 1'
"$R/scripts/run-check.sh" "$L" "control: run-check refuses a call without -- and a command"; echo "status $?"
"$R/scripts/run-check.sh" "$L" "control: run-check maps status 7 to COULD NOT RUN" -- bash -c 'exit 7'; echo "status $?"
```
Expected:
1. `create mode 100755 scripts/test-check-tools.sh`, and no mode line for the three other files. Nothing between the porcelain command and `porcelain-end`.
2. PASS "31 cases as expected for run-check.sh and common.sh at HEAD".
3. `FAIL: a planted failure`, then `outcome: status 1, FAIL, as expected`. Step 4's `false` printed nothing, so it has no text to expect; this command prints the reason it fails.
4. `COULD NOT RUN: usage: run-check.sh LOG LABEL [--expect STATUS --expect-text TEXT] -- COMMAND [ARGUMENT]...`, then `status 2`; nothing is written to the log.
5. `outcome: status 7, COULD NOT RUN (unexpected status)`, then `status 2`.

Step 4's fourth control, the dirty tree, runs again in step 13, while the fix of `build-configs.sh` leaves the tree dirty.

- [ ] **Step 12: The test of `build-configs.sh`, red against `HEAD`**

`scripts/test-build-configs.sh` runs `build-configs.sh` and `lib/common.sh`, taken from a revision of this repository or from its working tree, in new scratch repositories under its own scratch folder, with a stand-in `nix` first on `PATH`. It never edits, commits or damages anything in dothome: its planted cases (a tree changed during a build, a dirty tree, a damaged index, a `HEAD` that names no commit) all happen in those scratch repositories. The stand-in runs each build as the real `nix eval --raw` of the same installable, on a flake whose outputs are the text of its `f.txt`, so each output shows which state of the tree nix read; nothing of dothome is evaluated or built. Each evaluation copies its small scratch repository into the Nix store, as any flake evaluation does, and the whole test takes about a second, so it runs without heavy-job. Its head lists the seven cases and their expected results.

Write `scripts/test-build-configs.sh`:
```bash
#!/usr/bin/env bash
# Test of build-configs.sh: what it builds when the tree changes during a build, and what it does when git status fails
# or HEAD names no commit.
# It never touches this repository's tree: each case runs in a new scratch repository under its own scratch folder.
# Usage: test-build-configs.sh REVISION|worktree
#   build-configs.sh and lib/common.sh are taken from REVISION of this repository, or from its working tree, and copied
#   into each scratch repository. That repository's flake gives the text of its f.txt as each output, so what a build
#   gives shows which state of the tree nix read. A stand-in nix, first on PATH, runs "nix build --no-link
#   --print-out-paths INSTALLABLE ARGUMENT..." as the real "nix eval --raw INSTALLABLE ARGUMENT..." and passes "nix eval"
#   on; after its first call it changes the scratch repository, as a build of several minutes lets anyone do. A stand-in
#   nix-store gives a path's closure as that path alone.
# Cases and their expected results:
#   clean         nothing changes: PASS, every output is the committed text
#   edit          f.txt is edited after the first nix call: the same
#   commit        a commit changes f.txt after the first nix call: the same
#   system-edit   --system ... --with-this-repo, f.txt edited after the first nix call: the same, the system and its
#                 home-manager generation included
#   dirty         the tree is dirty from the start: COULD NOT RUN "is not clean", nix never called, no OUT_DIR
#   status-fails  git status fails (a damaged index; git rev-parse HEAD still works): COULD NOT RUN "git status failed",
#                 nix never called, no OUT_DIR
#   no-commit     HEAD names no commit (an unborn branch, nothing tracked, everything ignored, so git status works
#                 and shows nothing): COULD NOT RUN "git rev-parse HEAD failed", nix never called, no OUT_DIR
# PASS when every case gives its expected result; FAIL names the others. COULD NOT RUN when a case cannot be set up, or
# when its change or its damage did not happen, since the case would then test nothing.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

[ $# -eq 1 ] || could_not_run "usage: test-build-configs.sh REVISION|worktree"
src=$1
command -v git >/dev/null 2>&1 || could_not_run "git is not on PATH"
real_nix=$(command -v nix) || could_not_run "nix is not on PATH"
make_workdir
mkdir -p "$WORK/src/lib" "$WORK/bin" "$WORK/sys"
for f in build-configs.sh lib/common.sh; do
  if [ "$src" = worktree ]; then
    cp "$REPO_ROOT/scripts/$f" "$WORK/src/$f" || could_not_run "cannot copy scripts/$f from the working tree"
  else
    git -C "$REPO_ROOT" show "${src}:scripts/$f" >"$WORK/src/$f" || could_not_run "no scripts/$f at $src"
  fi
done
echo "build-configs.sh under test: $src (sha256 $(sha256sum "$WORK/src/build-configs.sh" | cut -c1-16))"

cat >"$WORK/bin/nix" <<'EOF'
#!/usr/bin/env bash
# Stand-in nix of test-build-configs.sh (see there).
set -uo pipefail
echo "nix $*" >>"$TBC_LOG"
st=0
case ${1:-} in
  build)
    if [ "${2:-}" != --no-link ] || [ "${3:-}" != --print-out-paths ]; then echo "stand-in nix: unexpected arguments: $*" >&2; exit 3; fi
    shift 3
    "$TBC_REAL_NIX" eval --raw "$@" || st=$? ;;
  eval) shift; "$TBC_REAL_NIX" eval "$@" || st=$? ;;
  *) echo "stand-in nix: unexpected arguments: $*" >&2; exit 3 ;;
esac
if [ "$(wc -l <"$TBC_LOG")" -eq 1 ]; then
  case $TBC_CHANGE in
    none) ;;
    edit) printf edited >"$TBC_REPO/f.txt" ;;
    commit) printf committed-later >"$TBC_REPO/f.txt" && git -C "$TBC_REPO" -c user.name=test -c user.email=test@invalid -c commit.gpgsign=false commit -q -m later f.txt ;;
  esac
fi
exit "$st"
EOF
cat >"$WORK/bin/nix-store" <<'EOF'
#!/usr/bin/env bash
# Stand-in nix-store of test-build-configs.sh: "-q --requisites PATH" gives PATH alone.
if [ $# -ne 3 ] || [ "$1" != -q ] || [ "$2" != --requisites ]; then echo "stand-in nix-store: unexpected arguments: $*" >&2; exit 3; fi
printf '%s\n' "$3"
EOF
chmod 755 "$WORK/bin/nix" "$WORK/bin/nix-store"
# The stand-in of /etc/nixos, as a path: flake. Its home-fcaddet input is always overridden (--with-this-repo).
cat >"$WORK/sys/flake.nix" <<'EOF'
{
  inputs.home-fcaddet.url = "git+file:///nonexistent-test-build-configs";
  outputs = { self, home-fcaddet }: {
    nixosConfigurations.t.config.system.build.toplevel = home-fcaddet.homeConfigurations.fcaddet.activationPackage;
    nixosConfigurations.t.config.home-manager.users.u.home.activationPackage = home-fcaddet.homeConfigurations.f_caddet.activationPackage;
  };
}
EOF

g() { git -C "$1" -c user.name=test -c user.email=test@invalid -c commit.gpgsign=false "${@:2}"; }
newrepo() {  # DIR: the copied scripts and a flake whose outputs are the text of f.txt, in one commit
  local d=$1
  mkdir -p "$d/scripts/lib" || return 1
  cp "$WORK/src/build-configs.sh" "$d/scripts/build-configs.sh" || return 1
  cp "$WORK/src/lib/common.sh" "$d/scripts/lib/common.sh" || return 1
  chmod 755 "$d/scripts/build-configs.sh" || return 1
  printf committed >"$d/f.txt" || return 1
  cat >"$d/flake.nix" <<'EOF' || return 1
{
  outputs = { self }: {
    homeConfigurations.fcaddet.activationPackage = builtins.readFile ./f.txt;
    homeConfigurations.f_caddet.activationPackage = builtins.readFile ./f.txt;
  };
}
EOF
  g "$d" init -q -b main || return 1
  g "$d" add flake.nix f.txt scripts/build-configs.sh scripts/lib/common.sh || return 1
  g "$d" commit -q -m committed || return 1
  local st
  st=$(g "$d" status --porcelain) || return 1
  [ -z "$st" ] || return 1
}

problems=()
cases=0
run_case() {  # NAME CHANGE PLANT EXPECTED-STATUS EXPECTED-TEXT [BUILD-CONFIGS ARGUMENT]...
  local name=$1 change=$2 plant=$3 want=$4 text=$5
  shift 5
  local d=$WORK/case-$name st=0 c0 calls n got porc wrong=""
  local -a outs=(fcaddet f_caddet)
  if [ $# -gt 0 ]; then outs+=(system system-hm); fi
  cases=$((cases + 1))
  echo "case $name:"
  newrepo "$d/repo" || could_not_run "case $name: cannot make its scratch repository"
  c0=$(git -C "$d/repo" rev-parse HEAD)
  case $plant in
    none) ;;
    dirty) printf edited >"$d/repo/f.txt" ;;
    index)
      head -c 20 "$d/repo/.git/index" >"$d/index" && mv "$d/index" "$d/repo/.git/index" || could_not_run "case $name: cannot damage the index"
      if git -C "$d/repo" status --porcelain >/dev/null 2>&1; then could_not_run "case $name: git status still works with the damaged index"; fi
      [ "$(git -C "$d/repo" rev-parse HEAD 2>/dev/null)" = "$c0" ] || could_not_run "case $name: git rev-parse HEAD fails too with the damaged index"
      ;;
    unborn)  # a branch with no commit yet, nothing tracked, everything ignored: git status works and shows nothing
      git -C "$d/repo" symbolic-ref HEAD refs/heads/no-commit && git -C "$d/repo" read-tree --empty \
        && mkdir -p "$d/repo/.git/info" && printf '*\n' >>"$d/repo/.git/info/exclude" \
        || could_not_run "case $name: cannot make HEAD name no commit"
      porc=$(git -C "$d/repo" status --porcelain) || could_not_run "case $name: git status fails with no commit"
      [ -z "$porc" ] || could_not_run "case $name: git status is not clean with no commit: $porc"
      if git -C "$d/repo" rev-parse --verify HEAD >/dev/null 2>&1; then could_not_run "case $name: HEAD still names a commit"; fi
      ;;
  esac
  : >"$d/nix.calls"
  PATH="$WORK/bin:$PATH" TBC_REAL_NIX=$real_nix TBC_REPO=$d/repo TBC_LOG=$d/nix.calls TBC_CHANGE=$change \
    "$d/repo/scripts/build-configs.sh" "$d/out" "$@" >"$d/run.out" 2>&1 || st=$?
  sed 's/^/    /' "$d/run.out"
  calls=$(wc -l <"$d/nix.calls")
  case $change in
    edit) [ "$(cat "$d/repo/f.txt")" = edited ] || could_not_run "case $name: f.txt was not edited during the build" ;;
    commit) [ "$(git -C "$d/repo" rev-parse HEAD)" != "$c0" ] || could_not_run "case $name: no commit was made during the build" ;;
  esac
  [ "$st" = "$want" ] || wrong+="; status $st, not $want"
  grep -qF -- "$text" "$d/run.out" || wrong+="; no \"$text\""
  if [ "$want" = 0 ]; then
    grep -qF -- "PASS: built from commit $c0 " "$d/run.out" || wrong+="; the PASS line does not name $c0"
    [ "$(cat "$d/out/commit" 2>/dev/null)" = "$c0" ] || wrong+="; $d/out/commit is not $c0"
    for n in "${outs[@]}"; do
      got=$(cat "$d/out/$n.path" 2>/dev/null) || got="(no $n.path)"
      [ "$got" = committed ] || wrong+="; $n gives '$got', not 'committed'"
    done
  else
    [ "$calls" -eq 0 ] || wrong+="; nix was called $calls time(s)"
    [ ! -e "$d/out" ] || wrong+="; $d/out was created"
  fi
  if [ -z "$wrong" ]; then
    echo "case $name: as expected"
  else
    echo "WRONG: case $name: ${wrong#; }"
    problems+=("$name")
  fi
}

run_case clean none none 0 "PASS: built from commit"
run_case edit edit none 0 "PASS: built from commit"
run_case commit commit none 0 "PASS: built from commit"
run_case system-edit edit none 0 "PASS: built from commit" --system "path:$WORK/sys" t u --with-this-repo
run_case dirty none dirty 2 "is not clean"
run_case status-fails none index 2 "git status failed"
run_case no-commit none unborn 2 "git rev-parse HEAD failed"
if [ "${#problems[@]}" -eq 0 ]; then pass "$cases cases as expected for build-configs.sh at $src"; fi
fail "${#problems[@]} of $cases cases not as expected for build-configs.sh at $src: ${problems[*]}"
```

Then run it red, against the build script as `HEAD` holds it, before its fix. The first check confirms that the working tree has `HEAD`'s `build-configs.sh` and `common.sh`, and that `HEAD`'s `build-configs.sh` differs from `2cbe5d5`'s by step 10's source line alone.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log; FIRST=2cbe5d51939e5e680e82d30cc78eae96e4e3b0e8
chmod 755 "$R/scripts/test-build-configs.sh"
git -C "$R" diff --quiet HEAD -- scripts/build-configs.sh scripts/lib/common.sh && echo "build-configs.sh and common.sh in the working tree are those of HEAD"
git -C "$R" diff "$FIRST" HEAD -- scripts/build-configs.sh | grep '^[-+]'
"$R/scripts/run-check.sh" "$L" "red: build-configs at HEAD builds a changed tree, passes a failing git status, and on a HEAD with no commit makes its folder and names no cause" --expect 1 --expect-text "5 of 7 cases not as expected for build-configs.sh at HEAD: edit commit system-edit status-fails no-commit" -- "$R/scripts/test-build-configs.sh" HEAD
```
Expected:
1. "build-configs.sh and common.sh in the working tree are those of HEAD", then four lines: `--- a/scripts/build-configs.sh`, `+++ b/scripts/build-configs.sh`, the old source line after a `-`, and the checked one after a `+`. Anything else stops the work (rule 3): the red run would not test the code the fix changes.
2. Each case's `build-configs.sh` output, indented, then its verdict:
   - `case clean: as expected` and `case dirty: as expected`, the test's positive controls, which `HEAD`'s version already gets right;
   - `WRONG: case edit: f_caddet gives 'edited', not 'committed'`;
   - `WRONG: case commit: f_caddet gives 'committed-later', not 'committed'`;
   - `WRONG: case system-edit: f_caddet gives 'edited', not 'committed'; system gives 'edited', not 'committed'; system-hm gives 'edited', not 'committed'`;
   - each of these three cases still printed PASS "built from commit <the scratch commit>";
   - `WRONG: case status-fails: status 1, not 2; no "git status failed"; nix was called 2 time(s); …/out was created`. There `git status` printed "fatal: .git/index: index file smaller than expected", the check let it through, and the real nix then failed on the same index, so the script reported a build failure (`FAIL: did not build: fcaddet f_caddet`) where the repository was the problem.
   - `WRONG: case no-commit: no "git rev-parse HEAD failed"; …/out was created`. There `git status` showed nothing, the script made the output folder, then `git rev-parse HEAD` failed ("fatal: ambiguous argument 'HEAD': unknown revision …") and `set -e` stopped it: "COULD NOT RUN: build-configs.sh stopped before reaching a verdict (status 128)", with status 2 but no cause named.
3. FAIL "5 of 7 cases not as expected for build-configs.sh at HEAD: edit commit system-edit status-fails no-commit", then `as expected`.

A COULD NOT RUN (`status 2`, NOT AS EXPECTED) means that the test could not set up a case, or that a case's change or damage did not happen: stop and report it (rule 3).

- [ ] **Step 13: Fix `build-configs.sh`; the test passes; step 4's dirty-tree control**

Two edits of `scripts/build-configs.sh`.

Edit A, its first comment line. Replace:
```bash
# Build every configuration that imports homeModules.fcaddet, from the COMMITTED state of this repository.
```
with:
```bash
# Build every configuration that imports homeModules.fcaddet, from the COMMITTED state of this repository: the commit
# HEAD names when it starts, which every nix call then names too (git+file://...?rev=), so an edit or a commit made
# during the build cannot change what is built.
```

Edit B, from the clean-tree check to the repository URL. Replace:
```bash
[ -z "$(git -C "$REPO_ROOT" status --porcelain)" ] || could_not_run "the working tree of $REPO_ROOT is not clean; only a commit is built"
mkdir -p "$out"
git -C "$REPO_ROOT" rev-parse HEAD >"$out/commit"
echo "commit: $(cat "$out/commit")"
repo="git+file://$REPO_ROOT"
```
with:
```bash
st=$(git -C "$REPO_ROOT" status --porcelain) || could_not_run "git status failed in $REPO_ROOT"
[ -z "$st" ] || could_not_run "the working tree of $REPO_ROOT is not clean; only a commit is built"
rev=$(git -C "$REPO_ROOT" rev-parse --verify HEAD) || could_not_run "git rev-parse HEAD failed in $REPO_ROOT"
mkdir -p "$out"
echo "$rev" >"$out/commit"
echo "commit: $rev"
repo="git+file://$REPO_ROOT?rev=$rev"
```

`build`, the system build's `--override-input home-fcaddet "$repo"` and the home-manager evaluation all take `$repo`, so every nix call now names the recorded commit. A `git status` that fails is COULD NOT RUN before anything is built; once the builds name the commit, the old check would have let it end in PASS. A `HEAD` that names no commit is COULD NOT RUN too, with its cause named and before `OUT_DIR` is made; before, `set -e` stopped the script there with no cause named, after it had made `OUT_DIR`. The clean-tree check stays: the working tree must hold nothing but that commit, as before.

The dirty-tree control below runs the real `build-configs.sh` on dothome: had the tree been clean, it would have built dothome there, outside heavy-job. So a stand-in `nix` goes first on `PATH` for that one command. It builds nothing, exits 1, and adds each call to a file `calls` in its folder, which the lines after the control print. The control runs only when the stand-in is the `nix` found on that `PATH`.

Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
bash -n "$R/scripts/build-configs.sh" && echo "syntax ok"
git -C "$R" diff --stat -- scripts/build-configs.sh
"$R/scripts/run-check.sh" "$L" "build-configs (working tree): every nix call builds the recorded commit; a failing git status and a HEAD with no commit are COULD NOT RUN" -- "$R/scripts/test-build-configs.sh" worktree
SN=$(mktemp -d) || { echo "COULD NOT RUN: cannot make a folder for the stand-in nix"; exit 2; }
printf '%s\n' '#!/usr/bin/env bash' 'echo "nix $*" >>"$(dirname "$0")/calls"' 'echo "stand-in nix: nothing built (nix $*)" >&2' 'exit 1' >"$SN/nix"
chmod 755 "$SN/nix"
w=$(PATH="${SN}:$PATH" bash -c 'command -v nix')
if [ "$w" = "$SN/nix" ]; then
  echo "the stand-in nix comes first on PATH"
  PATH="${SN}:$PATH" "$R/scripts/run-check.sh" "$L" "control: build-configs refuses a dirty tree (a stand-in nix first on PATH, which builds nothing)" --expect 2 --expect-text "is not clean; only a commit is built" -- "$R/scripts/build-configs.sh" "$M/builds/control-dirty"
  if [ -e "$SN/calls" ]; then echo "WRONG: build-configs called nix:"; cat "$SN/calls"; else echo "no call of the stand-in nix"; fi
  if [ -e "$M/builds/control-dirty" ]; then echo "WRONG: $M/builds/control-dirty was created"; else echo "no folder control-dirty: nothing was created"; fi
else
  echo "COULD NOT RUN: nix on that PATH is '$w', not the stand-in $SN/nix; the control was not run"
fi
rm -r -- "${SN:?}"
```
Expected:
1. `syntax ok`, then `scripts/build-configs.sh | 14 +++++++++-----` and `1 file changed, 9 insertions(+), 5 deletions(-)`.
2. The seven cases `as expected`. Each build line's URL now ends in `?rev=<the scratch commit>#…`. In `status-fails`, "COULD NOT RUN: git status failed in …" follows git's "fatal: …" line, with no build. In `no-commit`, "COULD NOT RUN: git rev-parse HEAD failed in …" follows git's "fatal: Needed a single revision", with no build. Then PASS "7 cases as expected for build-configs.sh at worktree".
3. "the stand-in nix comes first on PATH"; then `COULD NOT RUN: the working tree of /home/francois/Devel/nix/dothome is not clean; only a commit is built`, then `as expected`: the tree holds the uncommitted fix and the new test.
4. "no call of the stand-in nix", then "no folder control-dirty: nothing was created". A WRONG line stops the work (rule 3). So does "COULD NOT RUN: nix on that PATH is …", printed instead of 3 and 4 when the stand-in is not the `nix` found: the control was not run.

- [ ] **Step 14: Commit the fix and its test; the committed version passes; step 6's control**

Step 6's control comes last, with step 13's stand-in `nix` first on `PATH`: the tree is clean here, so had the refusal of an existing folder regressed, `build-configs.sh` would build dothome outside heavy-job and write into `$M/builds`. The stand-in builds nothing; the lines after the control show whether it was called and whether `$M/builds` changed. The control runs only when the stand-in is the `nix` found on that `PATH`.

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/build-configs.sh scripts/test-build-configs.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
fix(scripts): build-configs builds the commit it records, and stops when git status fails

Every nix call of build-configs.sh now names the commit it records at the
start (git+file://...?rev=<sha>), so an edit or a commit made while it builds
can no longer change what is built. A git status that fails is now COULD NOT
RUN instead of passing the clean-tree check, and a HEAD that names no commit
is COULD NOT RUN with its cause named, before the output folder is made.
scripts/test-build-configs.sh shows all three on scratch repositories; it
failed before this fix.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
"$R/scripts/run-check.sh" "$L" "build-configs as committed: the test passes" -- "$R/scripts/test-build-configs.sh" HEAD
SN=$(mktemp -d) || { echo "COULD NOT RUN: cannot make a folder for the stand-in nix"; exit 2; }
printf '%s\n' '#!/usr/bin/env bash' 'echo "nix $*" >>"$(dirname "$0")/calls"' 'echo "stand-in nix: nothing built (nix $*)" >&2' 'exit 1' >"$SN/nix"
chmod 755 "$SN/nix"
before=$(ls -A "$M/builds")
w=$(PATH="${SN}:$PATH" bash -c 'command -v nix')
if [ "$w" = "$SN/nix" ]; then
  echo "the stand-in nix comes first on PATH"
  PATH="${SN}:$PATH" "$R/scripts/run-check.sh" "$L" "control: build-configs refuses an existing folder (a stand-in nix first on PATH, which builds nothing)" --expect 2 --expect-text "exists already; every build gets a new folder" -- "$R/scripts/build-configs.sh" "$M/builds"
  if [ -e "$SN/calls" ]; then echo "WRONG: build-configs called nix:"; cat "$SN/calls"; else echo "no call of the stand-in nix"; fi
  if [ "$(ls -A "$M/builds")" = "$before" ]; then echo "nothing new in $M/builds"; else echo "WRONG: $M/builds changed; it now holds:"; ls -A "$M/builds"; fi
else
  echo "COULD NOT RUN: nix on that PATH is '$w', not the stand-in $SN/nix; the control was not run"
fi
rm -r -- "${SN:?}"
```
Expected:
1. `create mode 100755 scripts/test-build-configs.sh`, and no mode line for `build-configs.sh`, which stays `100755`. Nothing between the porcelain command and `porcelain-end`.
2. PASS "7 cases as expected for build-configs.sh at HEAD".
3. "the stand-in nix comes first on PATH"; then `COULD NOT RUN: /home/francois/.local/state/claude-code-plugins-migration/builds exists already; every build gets a new folder`, then `as expected`; then "no call of the stand-in nix" and "nothing new in /home/francois/.local/state/claude-code-plugins-migration/builds". A WRONG line stops the work (rule 3). So does "COULD NOT RUN: nix on that PATH is …", printed instead of all of this when the stand-in is not the `nix` found: the control was not run.

- [ ] **Step 15: The last commit, built pinned, gives the baseline's two paths; step 8's control (heavy, quick once cached)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: build-configs pinned to the commit of step 14, compared with the baseline" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "Task 1: the standalone configurations built pinned to the commit of step 14" -- "$R/scripts/build-configs.sh" "$M/builds/baseline-pinned"
```
Run in the background (rule 4). Expected: `building fcaddet: git+file:///home/francois/Devel/nix/dothome?rev=<the commit of step 14>#homeConfigurations.fcaddet.activationPackage` and the same for `f_caddet`, PASS "built from commit <the commit of step 14> into …/builds/baseline-pinned", then `heavy-job: done, status 0`.

Then compare it with the baseline:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
echo "baseline commit: $(cat "$M/builds/baseline/commit")"; echo "pinned commit:   $(cat "$M/builds/baseline-pinned/commit")"
for n in fcaddet f_caddet; do a=$(cat "$M/builds/baseline/$n.path"); b=$(cat "$M/builds/baseline-pinned/$n.path"); echo "$n baseline $a"; echo "$n pinned   $b"; if [ -n "$a" ] && [ "$a" = "$b" ]; then echo "$n: SAME"; else echo "$n: DIFFERENT"; fi; done
cat "$M/builds/baseline/fcaddet.log" "$M/builds/baseline/f_caddet.log" | grep -c 'is dirty'
```
Expected: the baseline commit `2cbe5d51939e5e680e82d30cc78eae96e4e3b0e8` and the pinned one the commit of step 14; `fcaddet: SAME` and `f_caddet: SAME`, with the baseline's two paths given under "What has run"; then `0`.

The baseline is compared, not rebuilt. It was built from a clean tree (its logs hold no "is dirty" warning), so it is `2cbe5d5` as committed. The commits since `2cbe5d5` change only `scripts/` and `docs/`, and no `.nix` file of dothome reads either folder or names the flake's own source or revision. So the same two paths show that naming the revision changes no output, and the baseline stays the reference for the later builds. A DIFFERENT stops the work and goes to the user (rule 3): a pinned build of `2cbe5d5` itself would then tell whether the URL form or the commit's change moved the output.

Then, once that job has ended, step 8's control in the new form, into a new folder, since step 8's `control-fail` exists and every build gets a new folder:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: build-configs control (missing system configuration), with its expected text" --eta 5 --uses cpu -- "$R/scripts/run-check.sh" "$L" "control: build-configs reports a failed build" --expect 1 --expect-text "FAIL: did not build: system (logs in" -- "$R/scripts/build-configs.sh" "$M/builds/control-fail-2" --system /etc/nixos no-such-configuration francois
```
Run in the background. Expected: `FAILED system`, `FAIL: did not build: system (logs in …/builds/control-fail-2)`, then `as expected`.

- [ ] **Step 16: Five more cases in the test of `common.sh`, red against `HEAD`**

Defect 5 (see "What has run"). The test gets five cases, each expecting a message that only its intended path prints:
- `cond-pass`, `cond-fail` and `cond-cnr`: `pass`, `fail` or `could_not_run` given inside a condition (`if v=$(…)`), where `set -e` does not see the subshell's status. Each expects "x.sh stopped: a verdict was given in a subshell or a pipeline", which only the new stop prints, and the refusal that names its own verdict ("which cannot end x.sh: FAIL: inside a condition" for `fail`); and the script must not go on to the `fail` after the condition. The refusal line alone would not do: `67ba846` prints it already, and it repeats the verdict's text.
- `late-verdict`: a background job gives a verdict while the script's exit trap removes the scratch folder. In the script, a function `chmod` stands in for the `chmod` that the exit trap runs before it removes the folder: it lets the job give its verdict, and waits for that job. The folder must still be removed, and the script must end in COULD NOT RUN, saying so.
- `usr1-ignored`: a script started with SIGUSR1 ignored, which bash cannot trap then, must stop in COULD NOT RUN, naming it.

The three cond cases and `late-verdict` are COULD NOT RUN when SIGUSR1 is ignored in the shell that runs the test, as the signal cases are for theirs.

With the Edit tool, three edits of `scripts/test-check-tools.sh`.

Edit A, the head's list of the cases of `common.sh`. Replace:
```bash
#   subshell-verdict, pipeline-verdict  a verdict there is COULD NOT RUN, and the script does not go on
```
with:
```bash
#   subshell-verdict, pipeline-verdict  a verdict there is COULD NOT RUN, and the script does not go on
#   cond-pass, cond-fail, cond-cnr  pass, fail or could_not_run given inside a condition (if v=$(...)), where set -e
#                 does not see the subshell's status: COULD NOT RUN, which says so, and the script does not go on
#   late-verdict  a verdict given in a background job while the exit trap removes the scratch folder: the folder is
#                 still removed, and the script ends in COULD NOT RUN, which says so
#   usr1-ignored  a script started with SIGUSR1 ignored, which bash cannot trap then: COULD NOT RUN, naming it
```

Edit B, the end of the head. Replace:
```bash
# PASS when every case gives its expected result; FAIL names the others. COULD NOT RUN when a case cannot be set up,
# and for a signal case whose signal is ignored in this shell (started with nohup, or as a background job of a
# non-interactive shell): the script under test could not trap it.
```
with:
```bash
# PASS when every case gives its expected result; FAIL names the others. COULD NOT RUN when a case cannot be set up,
# for a signal case whose signal is ignored in this shell (started with nohup, or as a background job of a
# non-interactive shell), and for the cond cases and late-verdict when SIGUSR1 is: the script under test could not
# trap it.
```

Edit C, after the case `pipeline-verdict`. Replace:
```bash
end pipeline-verdict
```
with:
```bash
end pipeline-verdict

cond_case() {  # NAME VERDICT WORD: VERDICT given inside a condition, where set -e does not see its subshell's status
  begin "$1"
  if ignored USR1; then could_not_run "case $1: SIGUSR1 is ignored in this shell, so the script under test cannot trap it"; fi
  script "if v=\$($2 \"inside a condition\"); then echo \"went on: then\"; else echo \"went on: else\"; fi; fail \"the script went on after a verdict in a condition\""
  run_script
  want 2 "COULD NOT RUN: x.sh stopped: a verdict was given in a subshell or a pipeline"
  grep -qF "which cannot end x.sh: $3: inside a condition" "$d/out" || wrong+="; no refusal naming $3"
  ! grep -qF "went on" "$d/out" || wrong+="; the script went on"
  end "$1"
}
cond_case cond-pass pass PASS
cond_case cond-fail fail FAIL
cond_case cond-cnr could_not_run "COULD NOT RUN"

begin late-verdict
if ignored USR1; then could_not_run "case late-verdict: SIGUSR1 is ignored in this shell, so the script under test cannot trap it"; fi
# In x.sh a function chmod stands in for the chmod that the exit trap runs before it removes the scratch folder: it lets
# the background job give its verdict while the exit trap runs, and waits for that job.
script 'make_workdir; echo "$WORK" >"$1"
( for i in $(seq 100); do if [ -e "$WORK/cleaning" ]; then pass "late, in the background"; fi; sleep 0.05; done; echo "the exit trap did not start within 5 s" ) &
bg=$!
chmod() { : >"$WORK/cleaning"; wait "$bg"; command chmod "$@"; }
pass "the main verdict"'
run_script "$d/work"
want 2 "COULD NOT RUN: x.sh stopped: a verdict was given in a subshell or a pipeline"
grep -qF "which cannot end x.sh: PASS: late, in the background" "$d/out" || wrong+="; no refusal of the late verdict"
scratch=$(cat "$d/work" 2>/dev/null) || true
if [ -z "$scratch" ]; then
  wrong+="; the script did not say where its scratch folder was"
elif [ -e "$scratch" ]; then
  wrong+="; its scratch folder $scratch is still there"
  case ${scratch##*/} in tmp.??????????) rm -rf -- "$scratch" ;; esac
fi
end late-verdict

begin usr1-ignored
script 'pass "loaded"'
bash -c 'trap "" USR1; exec "$1"' _ "$d/x.sh" >"$d/out" 2>&1 </dev/null || st=$?
show
want 2 "COULD NOT RUN: SIGUSR1 is ignored in this shell, so a verdict given in a subshell could not stop x.sh"
end usr1-ignored
```

Then run it red against `HEAD`, whose `common.sh` and `run-check.sh` are those of `67ba846`:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log; SECOND=67ba846877566acfc2fe59adb504bd0820da5746
git -C "$R" diff --quiet "$SECOND" HEAD -- scripts/lib/common.sh scripts/run-check.sh && git -C "$R" diff --quiet HEAD -- scripts/lib/common.sh scripts/run-check.sh && echo "common.sh and run-check.sh at HEAD and in the working tree are those of $SECOND"
git -C "$R" diff --stat -- scripts/
"$R/scripts/run-check.sh" "$L" "red: common.sh at HEAD goes on after a verdict given in a condition, and runs with SIGUSR1 ignored" --expect 1 --expect-text "5 of 36 cases not as expected for run-check.sh and common.sh at HEAD: cond-pass cond-fail cond-cnr late-verdict usr1-ignored" -- "$R/scripts/test-check-tools.sh" HEAD
```
Expected:
1. "common.sh and run-check.sh at HEAD and in the working tree are those of 67ba846877566acfc2fe59adb504bd0820da5746". Without it, stop (rule 3): the red run would not test the committed version.
2. `scripts/test-check-tools.sh | 52 ++…--` and `1 file changed, 50 insertions(+), 2 deletions(-)`.
3. The 31 cases of step 9 `as expected`, `subshell-verdict` and `pipeline-verdict` still ending in "x.sh stopped before reaching a verdict (status 2)"; then `WRONG` for the five new ones:
   - `cond-pass`, `cond-fail` and `cond-cnr`: the refusal, then "went on: else" and "FAIL: the script went on after a verdict in a condition"; `WRONG: case cond-pass: status 1, not 2; no "COULD NOT RUN: x.sh stopped: a verdict was given in a subshell or a pipeline"; the script went on`, and the same for the two others;
   - `late-verdict`: "PASS: the main verdict", then the refusal of the late one; `WRONG: case late-verdict: status 0, not 2; no "COULD NOT RUN: x.sh stopped: a verdict was given in a subshell or a pipeline"`;
   - `usr1-ignored`: "PASS: loaded"; `WRONG: case usr1-ignored: status 0, not 2; no "COULD NOT RUN: SIGUSR1 is ignored in this shell, so a verdict given in a subshell could not stop x.sh"`.
4. FAIL "5 of 36 cases not as expected for run-check.sh and common.sh at HEAD: cond-pass cond-fail cond-cnr late-verdict usr1-ignored", then `outcome: status 1, FAIL, as expected`.

A COULD NOT RUN (`status 2`, NOT AS EXPECTED) means that a case could not be set up, for example SIGUSR1 ignored in this shell: stop and report it (rule 3).

- [ ] **Step 17: `common.sh` stops the script after a verdict given in a subshell; the test passes**

With the Edit tool, six edits of `scripts/lib/common.sh`.

Edit A, the variables. Replace:
```bash
_verdict=""
_signal=""
```
with:
```bash
_verdict=""
_signal=""
_misplaced=""
```

Edit B, the start of the exit trap. Replace:
```bash
_on_exit() {
  local status=$?
```
with:
```bash
_on_exit() {
  local status=$?
  # From here a USR1 (see below) only marks the cause: its own trap would end this one before the scratch folder is
  # removed.
  trap '_misplaced=1' USR1
```

Edit C, the exit trap's first message. Replace:
```bash
  if [ -n "$_signal" ]; then
```
with:
```bash
  if [ -n "$_misplaced" ]; then
    echo "COULD NOT RUN: $(basename "$0") stopped: a verdict was given in a subshell or a pipeline" >&2
    exit 2
  fi
  if [ -n "$_signal" ]; then
```

Edit D, after the TERM trap. Replace:
```bash
trap '_on_signal TERM' TERM
```
with:
```bash
trap '_on_signal TERM' TERM
# A verdict given in a subshell or a pipeline sends USR1 to the script's own shell (see _verdict_here), which then stops
# in COULD NOT RUN. The subshell's own exit cannot stop it where its status is not checked: in a condition
# (if v=$(...), ... || true), after local, or in an argument.
trap '_misplaced=1; exit 2' USR1
```

Edit E, `_verdict_here`. Replace:
```bash
# the script would go on, so there it is COULD NOT RUN, which names the verdict it would have given.
_verdict_here() {
  if [ "$BASHPID" != "$$" ]; then
    echo "COULD NOT RUN: verdict in a subshell or a pipeline, which cannot end $(basename "$0"): $*" >&2
    exit 2
```
with:
```bash
# the script would go on, so there it is COULD NOT RUN, which names the verdict it would have given, and USR1 stops the
# script's own shell (see its trap above).
_verdict_here() {
  if [ "$BASHPID" != "$$" ]; then
    echo "COULD NOT RUN: verdict in a subshell or a pipeline, which cannot end $(basename "$0"): $*" >&2
    kill -s USR1 "$$" 2>/dev/null || true
    exit 2
```

Edit F, after `could_not_run`. Replace:
```bash
could_not_run() { _verdict_here "COULD NOT RUN: $*"; _verdict=could-not-run; echo "COULD NOT RUN: $*" >&2; exit 2; }
```
with:
```bash
could_not_run() { _verdict_here "COULD NOT RUN: $*"; _verdict=could-not-run; echo "COULD NOT RUN: $*" >&2; exit 2; }
# bash cannot trap a signal that was ignored when it started. Without the USR1 trap, a verdict given in a subshell could
# not stop the script, so the script does not run.
case $(trap -p USR1) in
  *_misplaced=1*) ;;
  *) could_not_run "SIGUSR1 is ignored in this shell, so a verdict given in a subshell could not stop $(basename "$0")" ;;
esac
```

Against `67ba846`: `_verdict_here` also sends SIGUSR1 to the script's own shell (in a subshell too, `$$` is that shell's PID) before the subshell exits. The USR1 trap, set with the other traps before `set -euo pipefail`, marks the cause and exits 2, through the exit trap, which prints "x.sh stopped: a verdict was given in a subshell or a pipeline". The subshell sends the signal before it exits, so bash has it when it sees the subshell end, and runs the trap before the next command, in a condition too. After a subshell or a pipeline, that line replaces the "x.sh stopped before reaching a verdict (status 2)" that `set -e` gave. The exit trap first sets the USR1 trap to only mark the cause: a verdict that a background job gives while the exit trap runs would otherwise end the exit trap before it removes the scratch folder. A shell started with SIGUSR1 ignored cannot trap it, and nothing would stop it after a verdict in a subshell: the check after `could_not_run` stops it at once. `need_jq` stays the file's last function.

Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
bash -n "$R/scripts/lib/common.sh" && echo "syntax ok"
git -C "$R" diff --stat -- scripts/lib/common.sh
"$R/scripts/run-check.sh" "$L" "run-check and common.sh (working tree): a verdict in a condition, or a late one in the background, stops the script; SIGUSR1 ignored is COULD NOT RUN" -- "$R/scripts/test-check-tools.sh" worktree
```
Expected:
1. `syntax ok`, then `scripts/lib/common.sh | 22 ++…-` and `1 file changed, 21 insertions(+), 1 deletion(-)`.
2. The 36 cases `as expected`. `subshell-verdict`, `pipeline-verdict`, the three cond cases and `late-verdict` end in "COULD NOT RUN: x.sh stopped: a verdict was given in a subshell or a pipeline", after the refusal that names their verdict; `usr1-ignored` prints "COULD NOT RUN: SIGUSR1 is ignored in this shell, so a verdict given in a subshell could not stop x.sh". Then PASS "36 cases as expected for run-check.sh and common.sh at worktree", then `outcome: status 0, PASS`.

- [ ] **Step 18: Commit `common.sh` and its test; the committed version passes**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/lib/common.sh scripts/test-check-tools.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
fix(scripts): common.sh stops a script after a verdict given in a condition

A verdict given in a subshell ended that subshell alone, and set -e stopped
the script only where it saw the subshell's status: in a condition
(if v=$(...), ... || true), after local, or in an argument, the script went
on to a verdict of its own. Such a verdict now also sends SIGUSR1 to the
script's own shell, whose trap ends it in COULD NOT RUN, saying so. While
the exit trap runs, the signal only marks the cause, so the scratch folder
is still removed. A script started with SIGUSR1 ignored, which bash cannot
trap, is COULD NOT RUN.

scripts/test-check-tools.sh shows each case on copies; its five new cases
failed against 67ba846 before this change.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
"$R/scripts/run-check.sh" "$L" "run-check and common.sh as committed: the test passes" -- "$R/scripts/test-check-tools.sh" HEAD
```
Expected:
1. `git diff --cached --summary` prints nothing: both files exist already and keep their modes. Nothing between the porcelain command and `porcelain-end`.
2. PASS "36 cases as expected for run-check.sh and common.sh at HEAD".

- [ ] **Step 19: One more case in the test of `build-configs.sh`, red against `HEAD`**

Defect 6 (see "What has run"). The new case `lock-gap` commits, in its scratch repository, a `flake.nix` that declares an input which its `flake.lock` lacks: the scratch flake has no lock, and the input is a folder of the case, as a `path:` input, so nothing is fetched. `build-configs.sh` must not build that commit: FAIL; each standalone build's log holds nix's refusal "requires lock file changes but they're not allowed due to '--no-update-lock-file'", which nix prints only with that flag; no PASS line; and the scratch tree is still clean. Each case now also prints the status `build-configs.sh` ended with.

With the Edit tool, six edits of `scripts/test-build-configs.sh`.

Edit A, its first two lines. Replace:
```bash
# Test of build-configs.sh: what it builds when the tree changes during a build, and what it does when git status fails
# or HEAD names no commit.
```
with:
```bash
# Test of build-configs.sh: what it builds when the tree changes during a build, and what it does when git status fails,
# HEAD names no commit, or the committed lock lacks an input.
```

Edit B, the head's list of cases. Replace:
```bash
#                 and shows nothing): COULD NOT RUN "git rev-parse HEAD failed", nix never called, no OUT_DIR
```
with:
```bash
#                 and shows nothing): COULD NOT RUN "git rev-parse HEAD failed", nix never called, no OUT_DIR
#   lock-gap      a commit whose flake.nix declares an input (a folder of the case, as a path: input) that its
#                 flake.lock lacks: FAIL, both standalone builds refused by nix ("requires lock file changes"), no PASS,
#                 and the tree still clean (no flake.lock written into it)
# Each case prints the status build-configs.sh ended with.
```

Edit C, the plants. Replace:
```bash
      if git -C "$d/repo" rev-parse --verify HEAD >/dev/null 2>&1; then could_not_run "case $name: HEAD still names a commit"; fi
      ;;
  esac
```
with:
```bash
      if git -C "$d/repo" rev-parse --verify HEAD >/dev/null 2>&1; then could_not_run "case $name: HEAD still names a commit"; fi
      ;;
    lockgap)  # a commit whose flake.nix declares an input that its flake.lock lacks (it has none): a folder of the case
      mkdir -p "$d/extra" && printf extra >"$d/extra/f" || could_not_run "case $name: cannot make the input's folder"
      cat >"$d/repo/flake.nix" <<EOF || could_not_run "case $name: cannot write the new flake.nix"
{
  inputs.extra = { url = "path:$d/extra"; flake = false; };
  outputs = { self, extra }: {
    homeConfigurations.fcaddet.activationPackage = builtins.readFile ./f.txt;
    homeConfigurations.f_caddet.activationPackage = builtins.readFile ./f.txt;
  };
}
EOF
      g "$d/repo" commit -q -m "an input that flake.lock lacks" flake.nix || could_not_run "case $name: cannot commit the new input"
      if git -C "$d/repo" cat-file -e HEAD:flake.lock 2>/dev/null; then could_not_run "case $name: the commit holds a flake.lock"; fi
      c0=$(git -C "$d/repo" rev-parse HEAD)
      ;;
  esac
```

Edit D, after the script's output. Replace:
```bash
  sed 's/^/    /' "$d/run.out"
  calls=$(wc -l <"$d/nix.calls")
```
with:
```bash
  sed 's/^/    /' "$d/run.out"
  echo "    build-configs.sh ended with status $st"
  calls=$(wc -l <"$d/nix.calls")
```

Edit E, the checks. Replace:
```bash
  else
    [ "$calls" -eq 0 ] || wrong+="; nix was called $calls time(s)"
```
with:
```bash
  elif [ "$plant" = lockgap ]; then
    [ "$calls" -eq 2 ] || wrong+="; nix was called $calls time(s), not 2"
    for n in fcaddet f_caddet; do
      grep -qF -- "$text" "$d/out/$n.log" 2>/dev/null || wrong+="; $n.log does not hold the refusal"
    done
    if grep -q '^PASS' "$d/run.out"; then wrong+="; build-configs.sh printed PASS"; fi
    porc=$(git -C "$d/repo" status --porcelain) || porc="(git status failed)"
    [ -z "$porc" ] || wrong+="; the tree is not clean after the run: $porc"
  else
    [ "$calls" -eq 0 ] || wrong+="; nix was called $calls time(s)"
```

Edit F, the last case. Replace:
```bash
run_case no-commit none unborn 2 "git rev-parse HEAD failed"
```
with:
```bash
run_case no-commit none unborn 2 "git rev-parse HEAD failed"
run_case lock-gap none lockgap 1 "requires lock file changes but they're not allowed due to '--no-update-lock-file'"
```

Then run it red against `HEAD`, whose `build-configs.sh` is that of `67ba846`:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log; SECOND=67ba846877566acfc2fe59adb504bd0820da5746
git -C "$R" diff --quiet "$SECOND" HEAD -- scripts/build-configs.sh && git -C "$R" diff --quiet HEAD -- scripts/build-configs.sh scripts/lib/common.sh && echo "build-configs.sh at HEAD and in the working tree is that of $SECOND; common.sh in the working tree is that of HEAD"
git -C "$R" diff --stat -- scripts/
"$R/scripts/run-check.sh" "$L" "red: build-configs at HEAD lets nix lock an input that the committed lock lacks, and passes" --expect 1 --expect-text "1 of 8 cases not as expected for build-configs.sh at HEAD: lock-gap" -- "$R/scripts/test-build-configs.sh" HEAD
```
Expected:
1. "build-configs.sh at HEAD and in the working tree is that of 67ba846877566acfc2fe59adb504bd0820da5746; common.sh in the working tree is that of HEAD". Without it, stop (rule 3).
2. `scripts/test-build-configs.sh | 33 ++…--` and `1 file changed, 31 insertions(+), 2 deletions(-)`.
3. The seven cases of step 12 `as expected`, each with its line "build-configs.sh ended with status N", 0 for the first four and 2 for the three others. Then `lock-gap`: `built fcaddet: committed`, `built f_caddet: committed`, PASS "built from commit <the scratch commit>", "build-configs.sh ended with status 0", and `WRONG: case lock-gap: status 0, not 1; no "requires lock file changes but they're not allowed due to '--no-update-lock-file'"; fcaddet.log does not hold the refusal; f_caddet.log does not hold the refusal; build-configs.sh printed PASS; the tree is not clean after the run:  A flake.lock`: nix locked the input and wrote `flake.lock` into the scratch tree, although the URL names the commit.
4. FAIL "1 of 8 cases not as expected for build-configs.sh at HEAD: lock-gap", then `as expected`.

A COULD NOT RUN (`status 2`, NOT AS EXPECTED) means that the test could not set up a case: stop and report it (rule 3).

- [ ] **Step 20: The standalone builds of `build-configs.sh` refuse lock changes; the test passes**

With the Edit tool, two edits of `scripts/build-configs.sh`.

Edit A, the head's lines on what it builds. Replace:
```bash
#   Always builds homeConfigurations.fcaddet and homeConfigurations.f_caddet (their activation packages).
#   --system also builds FLAKE#nixosConfigurations.NIXOS_CONFIGURATION: with its lock file as it is (any lock change
#   refused), or, with --with-this-repo, its home-fcaddet input overridden by this repository (nothing written).
```
with:
```bash
#   Always builds homeConfigurations.fcaddet and homeConfigurations.f_caddet (their activation packages), with the
#   lock file as committed (any lock change refused): else nix would lock an input that the lock lacks, write a new
#   flake.lock into the working tree, and build what the commit does not hold.
#   --system also builds FLAKE#nixosConfigurations.NIXOS_CONFIGURATION: with its lock file as it is (any lock change
#   refused), or, with --with-this-repo, its home-fcaddet input overridden by this repository (nothing written). An
#   override changes FLAKE's lock in memory, which --no-update-lock-file does not stop; an input that this
#   repository's lock lacks is caught by the two builds above.
```

Edit B, the two standalone builds. Replace:
```bash
build fcaddet "$repo#homeConfigurations.fcaddet.activationPackage"
build f_caddet "$repo#homeConfigurations.f_caddet.activationPackage"
```
with:
```bash
build fcaddet "$repo#homeConfigurations.fcaddet.activationPackage" --no-update-lock-file
build f_caddet "$repo#homeConfigurations.f_caddet.activationPackage" --no-update-lock-file
```

The system build keeps its arguments. Without `--with-this-repo` it has `--no-update-lock-file` already. With it, `--override-input` changes the system's lock in memory and nix writes nothing; `--no-update-lock-file` does not stop that: with nix 2.36, on scratch flakes, an override whose own lock lacks an input still evaluates, with status 0 and "not writing modified lock file". The home-manager evaluation takes the same arguments. So an input missing from this repository's lock is caught by the two standalone builds of the same commit, and the script ends in FAIL.

Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
bash -n "$R/scripts/build-configs.sh" && echo "syntax ok"
git -C "$R" diff --stat -- scripts/build-configs.sh
"$R/scripts/run-check.sh" "$L" "build-configs (working tree): the standalone builds refuse lock changes" -- "$R/scripts/test-build-configs.sh" worktree
```
Expected:
1. `syntax ok`, then `scripts/build-configs.sh | 12 ++++++++----` and `1 file changed, 8 insertions(+), 4 deletions(-)`.
2. The eight cases `as expected`. In `lock-gap`, `FAILED fcaddet` and `FAILED f_caddet`, each followed by the last lines of its log, which end in "error: flake '…?rev=<the scratch commit>' requires lock file changes but they're not allowed due to '--no-update-lock-file'"; then `FAIL: did not build: fcaddet f_caddet (logs in …)` and "build-configs.sh ended with status 1". Then PASS "8 cases as expected for build-configs.sh at worktree".

- [ ] **Step 21: Commit the fix and its test; the committed version passes**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/build-configs.sh scripts/test-build-configs.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
fix(scripts): build-configs refuses lock changes in its standalone builds

At a commit whose flake.lock lacks an input that its flake.nix declares,
nix locked that input, wrote a new flake.lock into the working tree, and
built, so build-configs.sh printed PASS for a commit that does not build
as committed. The two standalone builds now pass --no-update-lock-file, as
the system build already did. With --with-this-repo, an override changes
the system's lock in memory, which the flag does not stop; the two
standalone builds of the same commit catch the gap.
scripts/test-build-configs.sh shows it on a scratch repository; its new
case failed before this fix.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
"$R/scripts/run-check.sh" "$L" "build-configs as committed: the test passes" -- "$R/scripts/test-build-configs.sh" HEAD
```
Expected:
1. `git diff --cached --summary` prints nothing: both files exist already and keep their modes. Nothing between the porcelain command and `porcelain-end`.
2. PASS "8 cases as expected for build-configs.sh at HEAD".

- [ ] **Step 22: The last commit, built pinned with its lock as committed, gives the baseline's two paths (heavy, quick once cached)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: build-configs pinned to the commit of step 21, lock changes refused, compared with the baseline" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "Task 1: the standalone configurations built pinned to the commit of step 21, lock changes refused" -- "$R/scripts/build-configs.sh" "$M/builds/baseline-pinned-2"
```
Run in the background (rule 4). Expected: `building fcaddet: git+file:///home/francois/Devel/nix/dothome?rev=<the commit of step 21>#homeConfigurations.fcaddet.activationPackage` and the same for `f_caddet`, PASS "built from commit <the commit of step 21> into …/builds/baseline-pinned-2", then `heavy-job: done, status 0`. A FAIL whose logs say "requires lock file changes" means that dothome's committed lock lacks an input that its `flake.nix` declares: stop and report it (rule 3).

Then compare it with the baseline:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
echo "baseline commit: $(cat "$M/builds/baseline/commit")"; echo "pinned commit:   $(cat "$M/builds/baseline-pinned-2/commit")"
for n in fcaddet f_caddet; do a=$(cat "$M/builds/baseline/$n.path"); b=$(cat "$M/builds/baseline-pinned-2/$n.path"); echo "$n baseline $a"; echo "$n pinned   $b"; if [ -n "$a" ] && [ "$a" = "$b" ]; then echo "$n: SAME"; else echo "$n: DIFFERENT"; fi; done
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: the baseline commit `2cbe5d51939e5e680e82d30cc78eae96e4e3b0e8` and the pinned one the commit of step 21; `fcaddet: SAME` and `f_caddet: SAME`, with the baseline's two paths given under "What has run"; then nothing between the porcelain command and `porcelain-end`: the build wrote no `flake.lock`. A DIFFERENT stops the work and goes to the user (rule 3), as in step 15. Step 15's control of the system build stands: the system build's arguments did not change.

---

### Task 2: The lock check

**Files:** Create `scripts/check-lock-pins.sh` (step 1; its two fixes in step 7).

**What has run.** Steps 1 and 2 ran on 2026-12-14. Step 1 wrote `scripts/check-lock-pins.sh` with one more line after its loop, `[ "$checks" -gt 0 ] || could_not_run "no expectation given"`. In step 2, six controls gave what they expected, and "control: no expectation" came back NOT AS EXPECTED: the script stopped at its usage check, with COULD NOT RUN "usage: check-lock-pins.sh LOCKFILE EXPECTATION... (see the head of this script)", and never reached that line. No call can reach it: the usage check requires at least two arguments, and the first is the lock file, so the loop runs at least once. Each pass counts one expectation before its `case`, which stops the script on an unknown option and otherwise consumes the option with its value (`--rev X=Y` is two arguments and one expectation), so `checks` is at least 1 when the loop ends. The user decided to drop the line. Dropping it changes the outcome of no call; the usage check is the one guard against a PASS with nothing checked, and step 2's control now tests it. Steps 3 and 4 did not run, and nothing was committed.

So Task 2 starts again from step 1, which writes the script below over the untracked file of that run. The run's NOT AS EXPECTED stays in the log as a record.

**Second run.** Steps 1 to 4 ran again on 2026-12-14: step 1 wrote the block below byte for byte, the ten controls of steps 2 and 3 gave what they expected, and step 4 committed the script as `9939812`. Step 3's third control ran with the label "control: except-under hides only what it names"; it gives `--except`, so its label is now "control: --except hides only the exact path". The code quality review then found that no control gives `--except-under`, and step 5 adds three, written after the code. Step 5 is the next to run.

**Two fixes, decided by the user after that review.** Steps 6 to 9 make them, test first:
1. At `9939812`, `--unpinned` and `--not-flake` run jq inside `if [ "$(jq …)" = … ]`, where `set -e` does not act. A jq that dies gives an empty string there, which reads as WRONG with status 1, so a red run (`--expect 1`) could pass because a tool died. Each result is now assigned before its test, so `set -e` and the exit trap give COULD NOT RUN. The other jq calls of the script are in assignments, or in a pipeline inside one (`pipefail`), and the lock file check at its head reads a dead jq as "is not a flake lock file", which is COULD NOT RUN already.
2. A path that `--unchanged-since` reports names only its locked rev, so a changed original, narHash or lastModified reads "X: 8eb1f6c… became 8eb1f6c…". The message now ends in the fields that differ, `(original.rev)` for example.

Step 6 runs four controls red against `HEAD`, step 7 makes five replacements with the Edit tool, step 8 runs the controls green with those of steps 2, 3 and 5, and step 9 commits and runs the four at `HEAD`. Step 1's sha256 stays the record of what step 1 wrote: step 7 changes the file after it.

**Third run.** Steps 5 to 9 ran on 2026-12-15, every outcome as its step gives it, and step 9 committed the fixes as `a942bd1` (the script's sha256 there is `f2e1f3ed6cb462112ece1193c41eec103c6c84122375f13767f641c0c6d88d06`). The code quality review of that commit then found that no control removes a field from a lock, and step 10 adds one, written after the code. Step 10 then ran the same day, as expected.

- [ ] **Step 1: Write `scripts/check-lock-pins.sh`**

The file is there from the first run, untracked. Read it with the Read tool, then write the block below with the Write tool, which replaces the whole file: the Write tool's description says that it refuses to overwrite a file that was not read first.

```bash
#!/usr/bin/env bash
# Where a flake.lock pins its inputs.
# Usage: check-lock-pins.sh LOCKFILE EXPECTATION...
#   --rev PATH=REV         the input at PATH is locked at exactly REV
#   --unpinned PATH        its recorded "original" has no rev, so `nix flake update` can move it
#   --not-flake PATH       it is locked as a non-flake input (flake = false)
#   --same PATH=OTHER      both resolve to the same lock node (a follows)
#   --absent PATH          there is no input at PATH
#   --unchanged-since OLDLOCK [--except PATH | --except-under PATH]...
#                          every input path of OLDLOCK resolves here to the same locked and original source, except
#                          PATH itself (--except) or PATH and all under it (--except-under). Added inputs are allowed.
#                          Node names are ignored: nix renames nodes when it rewrites a lock.
# PATH is an input path from the root, its segments separated by "/": home-fcaddet/claude-code/nixpkgs.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

[ $# -ge 2 ] || could_not_run "usage: check-lock-pins.sh LOCKFILE EXPECTATION... (see the head of this script)"
lock=$1
shift
[ -r "$lock" ] || could_not_run "cannot read $lock"
[ "$(jq -r '(.nodes | type) == "object" and (.root | type) == "string"' "$lock")" = true ] \
  || could_not_run "$lock is not a flake lock file"
make_workdir

defs='
def node_at($l; $segs):
  reduce $segs[] as $s ($l.root;
    if . == null then null
    else $l.nodes[.].inputs[$s] as $v
      | if $v == null then null
        elif ($v | type) == "string" then $v
        else node_at($l; $v)
        end
    end);
def paths_from($l; $node; $prefix):
  ($l.nodes[$node].inputs // {}) | to_entries[]
  | ($prefix + [.key]) as $p
  | $p, (if (.value | type) == "string" then paths_from($l; .value; $p) else empty end);
'
node_of() { jq -r --arg p "$1" "$defs"'. as $l | node_at($l; $p | split("/")) // "-"' "$lock"; }
need_value() { if [ $# -lt 2 ] || [ -z "$2" ]; then could_not_run "$1 needs a value"; fi; }

checks=0 problems=0
ok() { echo "ok: $*"; }
bad() { echo "WRONG: $*"; problems=$((problems + 1)); }

while [ $# -gt 0 ]; do
  opt=$1
  checks=$((checks + 1))
  case $opt in
    --rev)
      need_value "$@"
      [[ $2 == *=* ]] || could_not_run "--rev needs PATH=REV, not $2"
      ipath=${2%%=*} want=${2#*=}
      shift 2
      node=$(node_of "$ipath")
      if [ "$node" = - ]; then bad "$ipath is not in $lock"; continue; fi
      got=$(jq -r --arg n "$node" '.nodes[$n].locked.rev // "-"' "$lock")
      if [ "$got" = "$want" ]; then ok "$ipath is locked at $got"; else bad "$ipath is locked at $got, expected $want"; fi
      ;;
    --unpinned)
      need_value "$@"
      ipath=$2
      shift 2
      node=$(node_of "$ipath")
      if [ "$node" = - ]; then bad "$ipath is not in $lock"; continue; fi
      original=$(jq -c --arg n "$node" '.nodes[$n].original' "$lock")
      if [ "$(jq -r --arg n "$node" '.nodes[$n].original | has("rev")' "$lock")" = false ]; then
        ok "$ipath: original $original has no rev"
      else
        bad "$ipath: original $original is pinned to a rev"
      fi
      ;;
    --not-flake)
      need_value "$@"
      ipath=$2
      shift 2
      node=$(node_of "$ipath")
      if [ "$node" = - ]; then bad "$ipath is not in $lock"; continue; fi
      if [ "$(jq -r --arg n "$node" '.nodes[$n].flake == false' "$lock")" = true ]; then
        ok "$ipath is locked as a non-flake input"
      else
        bad "$ipath is locked as a flake"
      fi
      ;;
    --same)
      need_value "$@"
      [[ $2 == *=* ]] || could_not_run "--same needs PATH=OTHER, not $2"
      a=${2%%=*} b=${2#*=}
      shift 2
      na=$(node_of "$a")
      nb=$(node_of "$b")
      if [ "$na" = - ] || [ "$nb" = - ]; then bad "$a ($na) or $b ($nb) is not in $lock"
      elif [ "$na" = "$nb" ]; then ok "$a and $b are the same node ($na)"
      else bad "$a is node $na, $b is node $nb"
      fi
      ;;
    --absent)
      need_value "$@"
      ipath=$2
      shift 2
      node=$(node_of "$ipath")
      if [ "$node" = - ]; then ok "$ipath is absent"; else bad "$ipath is present (node $node)"; fi
      ;;
    --unchanged-since)
      need_value "$@"
      old=$2
      shift 2
      [ -r "$old" ] || could_not_run "cannot read $old"
      exact=() under=()
      while [ $# -gt 0 ]; do
        case $1 in
          --except) need_value "$@"; exact+=("$2"); shift 2 ;;
          --except-under) need_value "$@"; under+=("$2"); shift 2 ;;
          *) break ;;
        esac
      done
      exact_json=$(printf '%s\n' "${exact[@]}" | jq -Rn '[inputs | select(. != "")]')
      under_json=$(printf '%s\n' "${under[@]}" | jq -Rn '[inputs | select(. != "")]')
      total=$(jq -r --slurpfile o "$old" "$defs"'$o[0] as $w | [paths_from($w; $w.root; [])] | unique | length' "$lock")
      jq -r --slurpfile o "$old" --argjson exact "$exact_json" --argjson under "$under_json" "$defs"'
        . as $new | $o[0] as $was
        | [paths_from($was; $was.root; [])] | unique[]
        | . as $p | ($p | join("/")) as $ps
        | select(any($exact[]; . == $ps) | not)
        | select(any($under[]; . as $u | $ps == $u or ($ps | startswith($u + "/"))) | not)
        | node_at($was; $p) as $wn
        | select($wn != null)
        | ($was.nodes[$wn] | {locked, original}) as $before
        | node_at($new; $p) as $nn
        | if $nn == null then "\($ps): gone"
          elif ($new.nodes[$nn] | {locked, original}) != $before
            then "\($ps): \($before.locked.rev // "-") became \($new.nodes[$nn].locked.rev // "-")"
          else empty end' "$lock" >"$WORK/changed"
      if [ -s "$WORK/changed" ]; then
        bad "since $old: $(paste -sd ';' "$WORK/changed")"
      else
        ok "the $total input paths of $old are unchanged (except ${exact[*]:-none}; under ${under[*]:-none})"
      fi
      ;;
    *) could_not_run "unknown expectation $opt" ;;
  esac
done
if [ "$problems" -eq 0 ]; then pass "$checks expectation(s) hold in $lock"; fi
fail "$problems of $checks expectation(s) do not hold in $lock"
```

Then check that the file is exactly the block above:
```bash
R=/home/francois/Devel/nix/dothome; K="$R/scripts/check-lock-pins.sh"
sha256sum "$K"; git -C "$R" status --porcelain -- scripts/; echo "porcelain-end"
```
Expected: `8a8db895e688c56e8e78ab40a8831f0768898d8f09340e051371b801d342ee0f  /home/francois/Devel/nix/dothome/scripts/check-lock-pins.sh`, the sha256 of the block above with its final newline, then `?? scripts/check-lock-pins.sh` and `porcelain-end`. Any other sum means that the file is not that block: the old file still there, the block written before or after it, the block without its final newline, or any other difference. This is a plain Expected, not a `run-check` outcome, and a different sum stops the work all the same: report it to the user with this block's output. To tell the usual causes apart, `wc -l <"$K"` gives 146 for the old file, 291 for the block before or after the old file, and 144 for the block without its final newline. The Write tool may leave the file's mode at 644: step 2's `chmod 755` sets it.

- [ ] **Step 2: Controls against today's dothome lock**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/check-lock-pins.sh"
K="$R/scripts/check-lock-pins.sh"
"$R/scripts/run-check.sh" "$L" "control: lock check passes on known facts" -- "$K" "$R/flake.lock" --rev nixpkgs=c555305170f8bdcc9d420912c04cdf3d6d61d08c --rev home-manager=8eb1f6c4d3ab977a0d154dd4f057cdebefaacc1e --same home-manager/nixpkgs=nixpkgs --same vscode-extensions/nixpkgs=nixpkgs --unpinned home-manager --not-flake nixvim/systems --absent superpowers --unchanged-since "$R/flake.lock"
"$R/scripts/run-check.sh" "$L" "control: wrong rev" --expect 1 --expect-text "WRONG: nixpkgs is locked at" -- "$K" "$R/flake.lock" --rev nixpkgs=0000000000000000000000000000000000000000
"$R/scripts/run-check.sh" "$L" "control: nixvim does not follow nixpkgs" --expect 1 --expect-text "WRONG: nixvim/nixpkgs is node" -- "$K" "$R/flake.lock" --same nixvim/nixpkgs=nixpkgs
"$R/scripts/run-check.sh" "$L" "control: nixpkgs is a flake" --expect 1 --expect-text "WRONG: nixpkgs is locked as a flake" -- "$K" "$R/flake.lock" --not-flake nixpkgs
"$R/scripts/run-check.sh" "$L" "control: not a lock file" --expect 2 --expect-text "is not a flake lock file" -- "$K" /etc/hostname --absent x
"$R/scripts/run-check.sh" "$L" "control: no expectation stops at the usage check" --expect 2 --expect-text "usage: check-lock-pins.sh LOCKFILE EXPECTATION..." -- "$K" "$R/flake.lock"
mkdir "$M/work/bin-without-nix"
for t in bash dirname basename mktemp sed chmod rm; do ln -s "/run/current-system/sw/bin/$t" "$M/work/bin-without-nix/$t"; done
"$R/scripts/run-check.sh" "$L" "control: without jq and nix, a check that would FAIL says COULD NOT RUN" --expect 2 --expect-text "cannot get jq with nix shell" -- env PATH="$M/work/bin-without-nix" "$K" "$R/flake.lock" --rev nixpkgs=0000000000000000000000000000000000000000
rm -r "$M/work/bin-without-nix"
```
Expected:
1. The first: PASS, 8 expectations.
2. The next three: FAIL, `as expected`.
3. The next two:
   - jq's line `jq: parse error: Invalid numeric literal at line 2, column 0`, then COULD NOT RUN "/etc/hostname is not a flake lock file", then `as expected`;
   - COULD NOT RUN "usage: check-lock-pins.sh LOCKFILE EXPECTATION... (see the head of this script)", then `as expected`: the usage check stops a call with the lock file alone.
4. The last control: an indented line ending in `nix: command not found`, then `COULD NOT RUN: cannot get jq with nix shell …`, then `as expected`. With nix on PATH the same arguments give the `wrong rev` FAIL of item 2: a missing tool is never read as FAIL.

- [ ] **Step 3: Planted locks for `--unchanged-since` and `--unpinned`**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
K="$R/scripts/check-lock-pins.sh"
nix run --inputs-from "$R" nixpkgs#jq -- '.nodes.nixpkgs.locked.rev = "0000000000000000000000000000000000000000" | .nodes["home-manager"].original.rev = "x"' "$R/flake.lock" > "$M/work/planted.lock"
"$R/scripts/run-check.sh" "$L" "control: unchanged-since sees a changed rev" --expect 1 --expect-text "WRONG: since" -- "$K" "$M/work/planted.lock" --unchanged-since "$R/flake.lock"
"$R/scripts/run-check.sh" "$L" "control: unpinned sees a pinned original" --expect 1 --expect-text "is pinned to a rev" -- "$K" "$M/work/planted.lock" --unpinned home-manager
"$R/scripts/run-check.sh" "$L" "control: --except hides only the exact path" --expect 1 --expect-text "WRONG: since" -- "$K" "$M/work/planted.lock" --unchanged-since "$R/flake.lock" --except nixpkgs
rm "$M/work/planted.lock"
```
Expected:
1. The first FAIL names `nixpkgs`, `home-manager/nixpkgs`, `vscode-extensions/nixpkgs` and `home-manager` (its original changed).
2. The second FAIL names the pinned original.
3. The third still fails, on `home-manager/nixpkgs`, `vscode-extensions/nixpkgs` and `home-manager`, because `--except` is exact.

- [ ] **Step 4: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/check-lock-pins.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
feat(scripts): check-lock-pins, where a flake.lock pins its inputs

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 5: Controls of `--except-under`, added after the code review**

These three controls were written after the script had been written, run and committed (`9939812`), when the code quality review found that no control gives `--except-under`. They are not test-first, and the script does not change. Step 3's third control gives `--except`, while Task 12's step 7 gates the system build on a PASS that uses `--except-under claude-code`. The review planted four defects, one at a time, in the line that applies `--except-under` (`scripts/check-lock-pins.sh:126` at `9939812`), and each passed every control of steps 2 and 3. These controls tell them apart:
- if line 126 matched a text prefix (`nixvim` hiding `nixvim-x`), the second control would PASS: NOT AS EXPECTED;
- if it matched the segment anywhere in a path (`flake-parts` hiding `nixvim/flake-parts`), the third would PASS: NOT AS EXPECTED;
- if it hid only the exact path, as `--except` does, or if the line were deleted, the first would FAIL: run-check prints `outcome: status 1, FAIL`, with no NOT AS EXPECTED since that control expects nothing, and a FAIL where a PASS is expected stops the work (rule 3). The second would be NOT AS EXPECTED, since `nixvim/flake-parts` and `nixvim/systems` would then come before `nixvim-x` in the list of changed paths.

The planted locks are built from today's lock as step 3 builds its own. The old one adds a root input `nixvim-x` that names the node of `nixvim/systems`; the new one sets the locked rev of that node and of the node of `nixvim/flake-parts` to forty zeros. So exactly three of the old lock's 13 input paths change: `nixvim-x`, `nixvim/systems` and `nixvim/flake-parts`. Each expected text is the start of the script's message for changed paths, `since <old lock>: `, followed by one path with its two revs: only the report of that path, at the head of the list, prints it.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
K="$R/scripts/check-lock-pins.sh"; O="$M/work/under-old.lock"; N="$M/work/under-new.lock"
nix run --inputs-from "$R" nixpkgs#jq -- '.nodes.root.inputs["nixvim-x"] = "systems"' "$R/flake.lock" > "$O"
nix run --inputs-from "$R" nixpkgs#jq -- '.nodes.systems.locked.rev = "0000000000000000000000000000000000000000" | .nodes["flake-parts_2"].locked.rev = "0000000000000000000000000000000000000000"' "$O" > "$N"
"$R/scripts/run-check.sh" "$L" "control: --except-under hides a path and all under it" -- "$K" "$N" --unchanged-since "$O" --except-under nixvim --except nixvim-x
"$R/scripts/run-check.sh" "$L" "control: --except-under is not a text prefix" --expect 1 --expect-text "since $O: nixvim-x: d36eeed142f88b5a636f2e3856a53c61654cf29b became 0000000000000000000000000000000000000000" -- "$K" "$N" --unchanged-since "$O" --except-under nixvim
"$R/scripts/run-check.sh" "$L" "control: --except-under starts at the root" --expect 1 --expect-text "since $O: nixvim/flake-parts: ea2630b7470978622c7689a1ff75d2b389175399 became 0000000000000000000000000000000000000000" -- "$K" "$N" --unchanged-since "$O" --except-under flake-parts --except nixvim-x --except nixvim/systems
rm "$O" "$N"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. The first: `ok: the 13 input paths of /home/francois/.local/state/claude-code-plugins-migration/work/under-old.lock are unchanged (except nixvim-x; under nixvim)`, then PASS.
2. The second: `WRONG: since …/work/under-old.lock: nixvim-x: d36eeed142f88b5a636f2e3856a53c61654cf29b became 0000000000000000000000000000000000000000`, with no other path, then `as expected`.
3. The third: the same with `nixvim/flake-parts: ea2630b7470978622c7689a1ff75d2b389175399 became 0000000000000000000000000000000000000000` alone, then `as expected`.
4. Nothing between the porcelain command and `porcelain-end`: the controls write only to the log and to `$M/work`, so this step has nothing to commit.

The two revs are today's, those of `nixvim/systems` and `nixvim/flake-parts` in `flake.lock` at `9939812`: another lock makes the second and third NOT AS EXPECTED, never a PASS. Any other outcome stops the work (rule 3).

- [ ] **Step 6: Four controls of the two fixes, red against `HEAD`**

Each control runs the script as step 4 committed it in `9939812` (the block's first line checks that the file is still that one), and expects the output of the defect:
- A stand-in `jq` in `$M/work/stand-in-jq` exits 137, as a killed jq does, when one of its arguments is exactly the filter that `KILL_FILTER` names, and runs the real jq otherwise. With `--unpinned home-manager` it kills `.nodes[$n].original | has("rev")`, with `--not-flake nixvim/systems` it kills `.nodes[$n].flake == false`: in each case the jq inside the condition, and no other call. Step 2's first control passes both expectations on the same lock, so the WRONG lines below come from the dead jq alone.
- A planted lock, `planted-keys.lock`, built from today's lock as step 3 builds its own, sets the locked rev of `nixpkgs` to forty zeros (three paths reach that node), adds `original.rev` to `home-manager`, and changes `locked.lastModified` and `locked.narHash` of `vscode-extensions`. At `HEAD`, `home-manager` and `vscode-extensions` read "X became X" with no field named. Each expected text ends in the `;` and the start of the next path, which only a message without the field list prints.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
if git -C "$R" diff --quiet 9939812 -- scripts/check-lock-pins.sh; then echo "scripts/check-lock-pins.sh is the file of 9939812"; else echo "COULD NOT RUN: scripts/check-lock-pins.sh is not the file of 9939812; nothing is run"; exit 2; fi
K="$R/scripts/check-lock-pins.sh"; F="$M/work/stand-in-jq"; HM=8eb1f6c4d3ab977a0d154dd4f057cdebefaacc1e; VS=ec4826f478d712466d55a1ba97ddaf5644fae52b
J=$(nix shell --inputs-from "$R" nixpkgs#jq -c sh -c 'command -v jq'); if [ -x "$J" ]; then echo "real jq: $J"; else echo "COULD NOT RUN: no jq from nix shell; nothing is run"; exit 2; fi
mkdir "$F"; printf '%s\n' '#!/usr/bin/env bash' 'for a in "$@"; do if [ -n "${KILL_FILTER:-}" ] && [ "$a" = "$KILL_FILTER" ]; then echo "stand-in jq: exit 137 on the filter $a" >&2; exit 137; fi; done' "exec $J \"\$@\"" > "$F/jq"; chmod 755 "$F/jq"
nix run --inputs-from "$R" nixpkgs#jq -- '.nodes.nixpkgs.locked.rev = "0000000000000000000000000000000000000000" | .nodes["home-manager"].original.rev = "x" | .nodes["vscode-extensions"].locked.lastModified = 0 | .nodes["vscode-extensions"].locked.narHash = "sha256-planted"' "$R/flake.lock" > "$M/work/planted-keys.lock"
"$R/scripts/run-check.sh" "$L" "red: --unpinned reads a jq that dies as a pinned original" --expect 1 --expect-text 'WRONG: home-manager: original {"owner":"nix-community","repo":"home-manager","type":"github"} is pinned to a rev' -- env PATH="$F:$PATH" KILL_FILTER='.nodes[$n].original | has("rev")' "$K" "$R/flake.lock" --unpinned home-manager
"$R/scripts/run-check.sh" "$L" "red: --not-flake reads a jq that dies as a flake" --expect 1 --expect-text "WRONG: nixvim/systems is locked as a flake" -- env PATH="$F:$PATH" KILL_FILTER='.nodes[$n].flake == false' "$K" "$R/flake.lock" --not-flake nixvim/systems
"$R/scripts/run-check.sh" "$L" "red: --unchanged-since names no field of a changed original" --expect 1 --expect-text "home-manager: $HM became $HM;home-manager/nixpkgs:" -- "$K" "$M/work/planted-keys.lock" --unchanged-since "$R/flake.lock"
"$R/scripts/run-check.sh" "$L" "red: --unchanged-since names no field of a changed narHash and lastModified" --expect 1 --expect-text "vscode-extensions: $VS became $VS;vscode-extensions/nixpkgs:" -- "$K" "$M/work/planted-keys.lock" --unchanged-since "$R/flake.lock"
rm -r "$F" "$M/work/planted-keys.lock"
```
Expected:
1. `scripts/check-lock-pins.sh is the file of 9939812`, then `real jq: /nix/store/…-jq-…-bin/bin/jq`.
2. The first: `stand-in jq: exit 137 on the filter .nodes[$n].original | has("rev")`, `WRONG: home-manager: original {"owner":"nix-community","repo":"home-manager","type":"github"} is pinned to a rev`, FAIL, then `as expected`.
3. The second: `stand-in jq: exit 137 on the filter .nodes[$n].flake == false`, `WRONG: nixvim/systems is locked as a flake`, FAIL, then `as expected`.
4. The third and the fourth print the same line, `WRONG: since /home/francois/Devel/nix/dothome/flake.lock: home-manager: 8eb1f6c… became 8eb1f6c…;home-manager/nixpkgs: c555305… became 0000…;nixpkgs: c555305… became 0000…;vscode-extensions: ec4826f… became ec4826f…;vscode-extensions/nixpkgs: c555305… became 0000…`, then FAIL and `as expected`.

Each of the two checks at the head of the block ends it with `exit 2` when it prints COULD NOT RUN: the Bash tool then reports exit code 2, and nothing after the check has run (no stand-in, no planted lock, no control, nothing written to the log). That, or a NOT AS EXPECTED (the script is not the one of step 4, or the stand-in did not fire), stops the work (rule 3).

- [ ] **Step 7: The two fixes, with the Edit tool**

Five replacements in `scripts/check-lock-pins.sh`, each matching once.

Edit A, the head's description of `--unchanged-since`. Replace:
```bash
#                          Node names are ignored: nix renames nodes when it rewrites a lock.
```
with:
```bash
#                          Node names are ignored: nix renames nodes when it rewrites a lock. A changed path reads
#                          "PATH: OLDREV became NEWREV (FIELDS)": its locked rev before and after, and every field of
#                          its locked and original entries that differs, such as original.rev or locked.narHash.
```

Edit B, the end of the shared jq definitions: `leaves` lists the leaves of a value (each scalar, empty object and empty list) as pairs of path and value. Replace:
```bash
  | $p, (if (.value | type) == "string" then paths_from($l; .value; $p) else empty end);
'
```
with:
```bash
  | $p, (if (.value | type) == "string" then paths_from($l; .value; $p) else empty end);
def leaves:
  [paths(if type == "object" or type == "array" then length == 0 else true end) as $q | [$q, getpath($q)]];
'
```

Edit C, the test of `--unpinned`. Replace:
```bash
      if [ "$(jq -r --arg n "$node" '.nodes[$n].original | has("rev")' "$lock")" = false ]; then
```
with:
```bash
      # Each jq result is assigned before its test: set -e stops the script when a jq fails in an assignment, while
      # inside the condition a failed jq would give an empty string, read as WRONG.
      has_rev=$(jq -r --arg n "$node" '.nodes[$n].original | has("rev")' "$lock")
      if [ "$has_rev" = false ]; then
```

Edit D, the test of `--not-flake`. Replace:
```bash
      if [ "$(jq -r --arg n "$node" '.nodes[$n].flake == false' "$lock")" = true ]; then
```
with:
```bash
      not_flake=$(jq -r --arg n "$node" '.nodes[$n].flake == false' "$lock")
      if [ "$not_flake" = true ]; then
```

Edit E, the report of a changed path. Its fields are the paths of the leaves that are in one entry and not in the other, compared as path and value, so a key on one side only, an element of a list and a value that changes type are each named, and none makes jq fail. Replace:
```bash
        | if $nn == null then "\($ps): gone"
          elif ($new.nodes[$nn] | {locked, original}) != $before
            then "\($ps): \($before.locked.rev // "-") became \($new.nodes[$nn].locked.rev // "-")"
          else empty end' "$lock" >"$WORK/changed"
```
with:
```bash
        | if $nn == null then "\($ps): gone"
          else ($new.nodes[$nn] | {locked, original}) as $after
            | select($after != $before)
            | (($before | leaves) as $lb | ($after | leaves) as $la | ($lb - $la) + ($la - $lb)
               | map(.[0] | map(tostring) | join(".")) | unique | join(", ")) as $fields
            | "\($ps): \($before.locked.rev // "-") became \($after.locked.rev // "-") (\($fields))"
          end' "$lock" >"$WORK/changed"
```

- [ ] **Step 8: The controls of step 6 green on the working tree, and steps 2, 3 and 5 again**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
bash -n "$R/scripts/check-lock-pins.sh" && echo "syntax ok"
git -C "$R" diff --stat -- scripts/check-lock-pins.sh
K="$R/scripts/check-lock-pins.sh"; F="$M/work/stand-in-jq"; HM=8eb1f6c4d3ab977a0d154dd4f057cdebefaacc1e; VS=ec4826f478d712466d55a1ba97ddaf5644fae52b
J=$(nix shell --inputs-from "$R" nixpkgs#jq -c sh -c 'command -v jq'); if [ -x "$J" ]; then echo "real jq: $J"; else echo "COULD NOT RUN: no jq from nix shell; nothing is run"; exit 2; fi
mkdir "$F"; printf '%s\n' '#!/usr/bin/env bash' 'for a in "$@"; do if [ -n "${KILL_FILTER:-}" ] && [ "$a" = "$KILL_FILTER" ]; then echo "stand-in jq: exit 137 on the filter $a" >&2; exit 137; fi; done' "exec $J \"\$@\"" > "$F/jq"; chmod 755 "$F/jq"
nix run --inputs-from "$R" nixpkgs#jq -- '.nodes.nixpkgs.locked.rev = "0000000000000000000000000000000000000000" | .nodes["home-manager"].original.rev = "x" | .nodes["vscode-extensions"].locked.lastModified = 0 | .nodes["vscode-extensions"].locked.narHash = "sha256-planted"' "$R/flake.lock" > "$M/work/planted-keys.lock"
"$R/scripts/run-check.sh" "$L" "control: --unpinned, a jq that dies is COULD NOT RUN" --expect 2 --expect-text "check-lock-pins.sh stopped before reaching a verdict (status 137)" -- env PATH="$F:$PATH" KILL_FILTER='.nodes[$n].original | has("rev")' "$K" "$R/flake.lock" --unpinned home-manager
"$R/scripts/run-check.sh" "$L" "control: --not-flake, a jq that dies is COULD NOT RUN" --expect 2 --expect-text "check-lock-pins.sh stopped before reaching a verdict (status 137)" -- env PATH="$F:$PATH" KILL_FILTER='.nodes[$n].flake == false' "$K" "$R/flake.lock" --not-flake nixvim/systems
"$R/scripts/run-check.sh" "$L" "control: --unchanged-since names the field of a changed original" --expect 1 --expect-text "home-manager: $HM became $HM (original.rev);home-manager/nixpkgs:" -- "$K" "$M/work/planted-keys.lock" --unchanged-since "$R/flake.lock"
"$R/scripts/run-check.sh" "$L" "control: --unchanged-since names a changed narHash and lastModified" --expect 1 --expect-text "vscode-extensions: $VS became $VS (locked.lastModified, locked.narHash);vscode-extensions/nixpkgs:" -- "$K" "$M/work/planted-keys.lock" --unchanged-since "$R/flake.lock"
rm -r "$F" "$M/work/planted-keys.lock"
```
Expected:
1. `syntax ok`; the diff stat `scripts/check-lock-pins.sh | 23 +++++++++++++++++------`, `1 file changed, 17 insertions(+), 6 deletions(-)`; `real jq: …`. Each nix command here prints `warning: Git tree '/home/francois/Devel/nix/dothome' is dirty`: the change is not committed yet. If the jq check prints COULD NOT RUN instead, it ends the block with `exit 2` (the Bash tool reports exit code 2) before the stand-in and every control, and the work stops (rule 3).
2. The first two: the stand-in's line, then `COULD NOT RUN: check-lock-pins.sh stopped before reaching a verdict (status 137)`, then `as expected`. Only the jq that the stand-in kills exits 137, and it is the one in the new assignment.
3. The third and the fourth print the same line, `WRONG: since …/flake.lock: home-manager: 8eb1f6c… became 8eb1f6c… (original.rev);home-manager/nixpkgs: c555305… became 0000… (locked.rev);nixpkgs: c555305… became 0000… (locked.rev);vscode-extensions: ec4826f… became ec4826f… (locked.lastModified, locked.narHash);vscode-extensions/nixpkgs: c555305… became 0000… (locked.rev)`, then FAIL and `as expected`.

Then run the blocks of steps 2, 3 and 5 again, unchanged. Expected: every outcome as those steps give it, with three differences in the text, and nothing else:
- each nix command in them prints the warning that the Git tree is dirty, as above;
- each path that `--unchanged-since` reports now ends in its fields. In step 3, the first FAIL reads `home-manager: 8eb1f6c… became 8eb1f6c… (original.rev);home-manager/nixpkgs: c555305… became 0000… (locked.rev);nixpkgs: … (locked.rev);vscode-extensions/nixpkgs: … (locked.rev)`, and the third the same without the path `nixpkgs`. In step 5, the second and the third end in ` (locked.rev)`;
- step 5's porcelain check prints ` M scripts/check-lock-pins.sh`, the change that step 9 commits.

- [ ] **Step 9: Commit the fixes; the committed version passes**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/check-lock-pins.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
fix(scripts): check-lock-pins stops on a failed jq, names changed fields

--unpinned and --not-flake assign each jq result before testing it, so set -e stops the script
when jq fails, instead of reading its empty output as WRONG. --unchanged-since names the fields
of locked and original that differ for each changed path.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `on the branch claude-code-plugins`; `git diff --cached --summary` prints nothing (the file keeps its mode); the commit's line and `1 file changed, 17 insertions(+), 6 deletions(-)`; nothing between the porcelain command and `porcelain-end`.

Then the four controls on the committed file:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
if git -C "$R" diff --quiet HEAD -- scripts/check-lock-pins.sh; then echo "scripts/check-lock-pins.sh is the file of HEAD $(git -C "$R" rev-parse --short HEAD)"; else echo "COULD NOT RUN: scripts/check-lock-pins.sh differs from HEAD; nothing is run"; exit 2; fi
K="$R/scripts/check-lock-pins.sh"; F="$M/work/stand-in-jq"; HM=8eb1f6c4d3ab977a0d154dd4f057cdebefaacc1e; VS=ec4826f478d712466d55a1ba97ddaf5644fae52b
J=$(nix shell --inputs-from "$R" nixpkgs#jq -c sh -c 'command -v jq'); if [ -x "$J" ]; then echo "real jq: $J"; else echo "COULD NOT RUN: no jq from nix shell; nothing is run"; exit 2; fi
mkdir "$F"; printf '%s\n' '#!/usr/bin/env bash' 'for a in "$@"; do if [ -n "${KILL_FILTER:-}" ] && [ "$a" = "$KILL_FILTER" ]; then echo "stand-in jq: exit 137 on the filter $a" >&2; exit 137; fi; done' "exec $J \"\$@\"" > "$F/jq"; chmod 755 "$F/jq"
nix run --inputs-from "$R" nixpkgs#jq -- '.nodes.nixpkgs.locked.rev = "0000000000000000000000000000000000000000" | .nodes["home-manager"].original.rev = "x" | .nodes["vscode-extensions"].locked.lastModified = 0 | .nodes["vscode-extensions"].locked.narHash = "sha256-planted"' "$R/flake.lock" > "$M/work/planted-keys.lock"
"$R/scripts/run-check.sh" "$L" "control: --unpinned, a jq that dies is COULD NOT RUN (at HEAD)" --expect 2 --expect-text "check-lock-pins.sh stopped before reaching a verdict (status 137)" -- env PATH="$F:$PATH" KILL_FILTER='.nodes[$n].original | has("rev")' "$K" "$R/flake.lock" --unpinned home-manager
"$R/scripts/run-check.sh" "$L" "control: --not-flake, a jq that dies is COULD NOT RUN (at HEAD)" --expect 2 --expect-text "check-lock-pins.sh stopped before reaching a verdict (status 137)" -- env PATH="$F:$PATH" KILL_FILTER='.nodes[$n].flake == false' "$K" "$R/flake.lock" --not-flake nixvim/systems
"$R/scripts/run-check.sh" "$L" "control: --unchanged-since names the field of a changed original (at HEAD)" --expect 1 --expect-text "home-manager: $HM became $HM (original.rev);home-manager/nixpkgs:" -- "$K" "$M/work/planted-keys.lock" --unchanged-since "$R/flake.lock"
"$R/scripts/run-check.sh" "$L" "control: --unchanged-since names a changed narHash and lastModified (at HEAD)" --expect 1 --expect-text "vscode-extensions: $VS became $VS (locked.lastModified, locked.narHash);vscode-extensions/nixpkgs:" -- "$K" "$M/work/planted-keys.lock" --unchanged-since "$R/flake.lock"
rm -r "$F" "$M/work/planted-keys.lock"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `scripts/check-lock-pins.sh is the file of HEAD <the commit above>`, `real jq: …`, the four outcomes of step 8, each `as expected`, and nothing between the porcelain command and `porcelain-end`. Either check at the head of the block that prints COULD NOT RUN ends it with `exit 2` (the Bash tool reports exit code 2) before the stand-in and every control, and the work stops (rule 3).

- [ ] **Step 10: A control of a removed field, added after the code review**

The code quality review of step 9's commit (`a942bd1`) planted one defect in the report of a changed path: it kept only the fields the new entry gains, `($la - $lb)`, at `scripts/check-lock-pins.sh:142`. Under that defect, every control of steps 2, 3, 5 and 8 still gives what it expects (17 outcomes, measured on a copy), because their planted locks add or change fields and none removes one. A field that only the old lock holds is then not named: the line ends in `()`. This control was written after the code, so it is not test-first, and the script does not change. Its planted lock is today's lock without the `original.ref` (`future-26.11`) of the node that `nixvim/systems` reaches, and nothing else changed, so `nixvim/systems` is the only changed path. Under the defect, its line ends in `()`, which the expected text does not hold.

It runs on the script as step 9 committed it (the block's first line checks that the file is still that of `a942bd1`), so Task 2 does not run again. It runs before Task 6 rewrites `flake.lock`: nix may rename nodes then, and `systems` is the node's name today.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
if git -C "$R" diff --quiet a942bd1 -- scripts/check-lock-pins.sh; then echo "scripts/check-lock-pins.sh is the file of a942bd1"; else echo "COULD NOT RUN: scripts/check-lock-pins.sh is not the file of a942bd1; nothing is run"; exit 2; fi
K="$R/scripts/check-lock-pins.sh"; SY=d36eeed142f88b5a636f2e3856a53c61654cf29b
nix run --inputs-from "$R" nixpkgs#jq -- 'del(.nodes.systems.original.ref)' "$R/flake.lock" > "$M/work/removed-field.lock"
"$R/scripts/run-check.sh" "$L" "control: --unchanged-since names a field removed from the new lock" --expect 1 --expect-text "since $R/flake.lock: nixvim/systems: $SY became $SY (original.ref)" -- "$K" "$M/work/removed-field.lock" --unchanged-since "$R/flake.lock"
rm "$M/work/removed-field.lock"
```
Expected: `scripts/check-lock-pins.sh is the file of a942bd1`, then `WRONG: since /home/francois/Devel/nix/dothome/flake.lock: nixvim/systems: d36eeed142f88b5a636f2e3856a53c61654cf29b became d36eeed142f88b5a636f2e3856a53c61654cf29b (original.ref)`, with no other path, FAIL, and `as expected`. The first check, if it prints COULD NOT RUN, ends the block with `exit 2` (the Bash tool reports exit code 2) before anything is planted or logged. That, or any other outcome, stops the work (rule 3).

---

### Task 3: The plugin comparison (open point 5)

**Files:** Create `scripts/compare-plugins.sh` (step 1; its two fixes in step 7).

**What has run.** Steps 1 to 4 ran on 2026-12-15: the ten controls of step 3 gave what they expected, and step 4 committed the script as `964a2ce`, byte for byte the block of step 1. The code quality review then found two things, and the user decided both:
1. Five branches that no control of step 3 sees. Step 5 adds a control for each, written after the code.
2. Two tool calls inside a test, where a tool that dies reads as a difference. Steps 6 to 9 fix them, test first.

Steps 5 to 9 ran on 2026-12-15, every outcome as its step gives it (31 outcomes with Task 2's step 10), and step 9 committed the fixes as `996c211`. The plan review then found one more branch that no control sees, the loop over dangling links, and the user chose to add its control: step 10, written after the code. It runs after Task 4, before Task 5. Step 1's block stays the record of what step 1 wrote: step 7 changes the file after it.

- [ ] **Step 1: Write `scripts/compare-plugins.sh`**

```bash
#!/usr/bin/env bash
# Compare plugin folders file by file: content and executable bit, links followed, and Claude Code's runtime files
# (.in_use, __pycache__) ignored.
#
#   compare-plugins.sh tree LINKED REFERENCE [--patched RELPATH UPSTREAM_FILE]...
#     One plugin. A --patched file is not compared with REFERENCE's copy: line 1 of LINKED's copy must be exactly
#     "#!/usr/bin/env bash", line 1 of UPSTREAM_FILE exactly "#!/bin/bash", every later line identical, and LINKED's
#     copy executable.
#
#   compare-plugins.sh linked --linked-root DIR --cache-root DIR [--exclude-cache NAME]...
#                             [--patched NAME RELPATH UPSTREAM_FILE]... NAME|@FILE...
#     Each NAME: DIR/NAME (a linked plugin) against the single version folder under the cache's NAME/. The NAMEs
#     (taken from the configuration) must be exactly the cache's plugins minus the --exclude-cache ones.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

list_files() {
  find -L "$1" \( -name .in_use -o -name __pycache__ \) -prune -o -type f -printf '%P\n' | LC_ALL=C sort
}
list_broken_links() {
  find -L "$1" \( -name .in_use -o -name __pycache__ \) -prune -o -type l -printf '%P\n' | LC_ALL=C sort
}
exec_bit() { if [ -x "$1" ]; then echo yes; else echo no; fi; }
# same_bytes A B: status 0 when the two files are equal, 1 when they differ. cmp's own failure (status 2, for a file it
# cannot read) is COULD NOT RUN, never a difference.
same_bytes() {
  local s=0
  cmp -s -- "$1" "$2" || s=$?
  case $s in 0 | 1) return "$s" ;; *) could_not_run "cmp could not compare $1 with $2 (status $s)" ;; esac
}

cmd_tree() {
  [ $# -ge 2 ] || could_not_run "usage: compare-plugins.sh tree LINKED REFERENCE [--patched RELPATH UPSTREAM_FILE]..."
  local linked=$1 ref=$2
  shift 2
  [ -d "$linked" ] || could_not_run "no folder at $linked"
  [ -d "$ref" ] || could_not_run "no folder at $ref"
  local -A patched=()
  while [ $# -gt 0 ]; do
    { [ "$1" = --patched ] && [ $# -ge 3 ]; } || could_not_run "unexpected argument: $1"
    patched[$2]=$3
    shift 3
  done
  make_workdir
  list_files "$linked" >"$WORK/linked"
  list_files "$ref" >"$WORK/ref"
  [ -s "$WORK/linked" ] || could_not_run "no file under $linked"
  [ -s "$WORK/ref" ] || could_not_run "no file under $ref"
  LC_ALL=C comm -23 "$WORK/linked" "$WORK/ref" >"$WORK/only-linked"
  LC_ALL=C comm -13 "$WORK/linked" "$WORK/ref" >"$WORK/only-ref"
  LC_ALL=C comm -12 "$WORK/linked" "$WORK/ref" >"$WORK/both"
  list_broken_links "$linked" >"$WORK/broken"
  local diffs=0 compared=0 p up
  while IFS= read -r p; do echo "only in linked: $p"; diffs=$((diffs + 1)); done <"$WORK/only-linked"
  while IFS= read -r p; do echo "only in reference: $p"; diffs=$((diffs + 1)); done <"$WORK/only-ref"
  while IFS= read -r p; do echo "broken link in linked: $p"; diffs=$((diffs + 1)); done <"$WORK/broken"
  while IFS= read -r p; do
    if [ -n "${patched[$p]+set}" ]; then continue; fi
    compared=$((compared + 1))
    if ! same_bytes "$linked/$p" "$ref/$p"; then echo "content differs: $p"; diffs=$((diffs + 1)); fi
    if [ "$(exec_bit "$linked/$p")" != "$(exec_bit "$ref/$p")" ]; then
      echo "executable bit differs: $p (linked $(exec_bit "$linked/$p"), reference $(exec_bit "$ref/$p"))"
      diffs=$((diffs + 1))
    fi
  done <"$WORK/both"
  for p in "${!patched[@]}"; do
    up=${patched[$p]}
    [ -r "$up" ] || could_not_run "cannot read the upstream file $up"
    [ "$(head -n 1 "$up")" = '#!/bin/bash' ] || could_not_run "line 1 of the upstream file $up is not exactly #!/bin/bash"
    if [ ! -f "$linked/$p" ]; then echo "patched file missing in linked: $p"; diffs=$((diffs + 1)); continue; fi
    [ -r "$linked/$p" ] || could_not_run "cannot read the linked file $linked/$p"
    compared=$((compared + 1))
    if [ "$(head -n 1 "$linked/$p")" != '#!/usr/bin/env bash' ]; then
      echo "line 1 of $p is not exactly #!/usr/bin/env bash"
      diffs=$((diffs + 1))
    fi
    # Each tail writes to a file with its own status check, so a tail that fails is COULD NOT RUN, never "differs".
    tail -n +2 "$linked/$p" >"$WORK/tail-linked" || could_not_run "tail could not read $linked/$p"
    tail -n +2 "$up" >"$WORK/tail-up" || could_not_run "tail could not read $up"
    if ! same_bytes "$WORK/tail-linked" "$WORK/tail-up"; then
      echo "after line 1, $p differs from $up"
      diffs=$((diffs + 1))
    fi
    if [ ! -x "$linked/$p" ]; then echo "patched file not executable: $p"; diffs=$((diffs + 1)); fi
  done
  if [ "$diffs" -eq 0 ]; then pass "$linked matches $ref ($compared files compared)"; fi
  fail "$diffs difference(s) between $linked and $ref ($compared files compared)"
}

cmd_linked() {
  local root="" cache=""
  local -a exclude=() p_name=() p_rel=() p_up=() args=()
  while [ $# -gt 0 ]; do
    case $1 in
      --linked-root) [ $# -ge 2 ] || could_not_run "--linked-root needs a folder"; root=$2; shift 2 ;;
      --cache-root) [ $# -ge 2 ] || could_not_run "--cache-root needs a folder"; cache=$2; shift 2 ;;
      --exclude-cache) [ $# -ge 2 ] || could_not_run "--exclude-cache needs a name"; exclude+=("$2"); shift 2 ;;
      --patched)
        [ $# -ge 4 ] || could_not_run "--patched needs NAME RELPATH UPSTREAM_FILE"
        p_name+=("$2"); p_rel+=("$3"); p_up+=("$4"); shift 4 ;;
      --*) could_not_run "unknown option $1" ;;
      *) args+=("$1"); shift ;;
    esac
  done
  { [ -n "$root" ] && [ -n "$cache" ]; } || could_not_run "--linked-root and --cache-root are required"
  [ -d "$root" ] || could_not_run "no folder at $root"
  [ -d "$cache" ] || could_not_run "no folder at $cache"
  expand_names "${args[@]}"
  make_workdir
  printf '%s\n' "${NAMES[@]}" | LC_ALL=C sort -u >"$WORK/declared"
  find "$cache" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort >"$WORK/cache-all"
  : >"$WORK/excluded"
  if [ "${#exclude[@]}" -gt 0 ]; then printf '%s\n' "${exclude[@]}" | LC_ALL=C sort -u >"$WORK/excluded"; fi
  LC_ALL=C comm -23 "$WORK/cache-all" "$WORK/excluded" >"$WORK/expected"
  local problems=0 unrunnable=0 n i status versions
  if ! cmp -s "$WORK/declared" "$WORK/expected"; then
    echo "the configured plugins are not the cache's plugins minus the excluded ones:"
    LC_ALL=C comm -23 "$WORK/declared" "$WORK/expected" | sed 's/^/  configured, not in the cache: /'
    LC_ALL=C comm -13 "$WORK/declared" "$WORK/expected" | sed 's/^/  in the cache, not configured: /'
    problems=$((problems + 1))
  fi
  for n in "${NAMES[@]}"; do
    local -a extra=()
    for i in "${!p_name[@]}"; do
      if [ "${p_name[$i]}" = "$n" ]; then extra+=(--patched "${p_rel[$i]}" "${p_up[$i]}"); fi
    done
    if [ ! -d "$root/$n" ]; then echo "$n: FAIL, no linked folder at $root/$n"; problems=$((problems + 1)); continue; fi
    if [ ! -d "$cache/$n" ]; then echo "$n: COULD NOT RUN, not in the cache"; unrunnable=$((unrunnable + 1)); continue; fi
    find "$cache/$n" -mindepth 1 -maxdepth 1 -type d >"$WORK/versions"
    versions=$(wc -l <"$WORK/versions")
    if [ "$versions" -ne 1 ]; then
      echo "$n: COULD NOT RUN, $versions version folders in $cache/$n"; unrunnable=$((unrunnable + 1)); continue
    fi
    status=0
    "$SCRIPT_PATH" tree "$root/$n" "$(cat "$WORK/versions")" "${extra[@]}" >"$WORK/out" 2>&1 || status=$?
    sed 's/^/    /' "$WORK/out"
    case $status in
      0) echo "$n: PASS" ;;
      1) echo "$n: FAIL"; problems=$((problems + 1)) ;;
      *) echo "$n: COULD NOT RUN"; unrunnable=$((unrunnable + 1)) ;;
    esac
  done
  if [ "$unrunnable" -gt 0 ]; then could_not_run "$unrunnable plugin(s) could not be compared ($problems other problem(s))"; fi
  if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} plugins match their cache copies"; fi
  fail "$problems problem(s) among ${#NAMES[@]} plugins"
}

[ $# -ge 1 ] || could_not_run "usage: compare-plugins.sh tree|linked ... (see the head of this script)"
sub=$1
shift
case $sub in
  tree) cmd_tree "$@" ;;
  linked) cmd_linked "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
```

- [ ] **Step 2: Fetch the reference trees (fetches only)**

```bash
nix eval --raw --impure --expr '(builtins.fetchTree { type = "github"; owner = "obra"; repo = "superpowers"; rev = "8ea39819eed74fe2a0338e71789f06b30e953041"; }).outPath'; echo
nix eval --raw --impure --expr '(builtins.fetchTree { type = "github"; owner = "obra"; repo = "superpowers"; rev = "eccd45305a06aacccbd1d96f384b30e626a25ca0"; }).outPath'; echo
nix eval --raw --impure --expr '(builtins.fetchTree { type = "github"; owner = "anthropics"; repo = "claude-plugins-official"; rev = "d53f6ca4cdb000c671dfdc1c181b021e97c25505"; }).outPath'; echo
```
Note the three store paths as `SP8`, `SPE` and `OFF` for the next step.

- [ ] **Step 3: Controls**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
C=/home/francois/.claude/plugins/cache/claude-plugins-official
chmod 755 "$R/scripts/compare-plugins.sh"; P="$R/scripts/compare-plugins.sh"
SP8=<path from step 2, first line>; SPE=<second>; OFF=<third>
"$R/scripts/run-check.sh" "$L" "control: cache superpowers equals the GitHub tree at 8ea39819 (spec fact 4)" -- "$P" tree "$C/superpowers/5.0.5" "$SP8"
"$R/scripts/run-check.sh" "$L" "control: cache superpowers differs from eccd4530 by five .github files" --expect 1 --expect-text "5 difference(s) between" -- "$P" tree "$C/superpowers/5.0.5" "$SPE"
"$R/scripts/run-check.sh" "$L" "control: the hand-edited cache ralph-loop is not the patched form" --expect 1 --expect-text 'line 1 of hooks/stop-hook.sh is not exactly #!/usr/bin/env bash' -- "$P" tree "$C/ralph-loop/d53f6ca4cdb0" "$OFF/plugins/ralph-loop" --patched hooks/stop-hook.sh "$OFF/plugins/ralph-loop/hooks/stop-hook.sh" --patched scripts/setup-ralph-loop.sh "$OFF/plugins/ralph-loop/scripts/setup-ralph-loop.sh"
"$R/scripts/run-check.sh" "$L" "control: two different plugins differ" --expect 1 --expect-text "only in linked: " -- "$P" tree "$C/hookify/d53f6ca4cdb0" "$C/ralph-loop/d53f6ca4cdb0"
cp -r "$C/ralph-loop/d53f6ca4cdb0" "$M/work/ralph-exec-plant"; chmod -x "$M/work/ralph-exec-plant/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "control: a lost executable bit is seen" --expect 1 --expect-text "executable bit differs: hooks/stop-hook.sh (linked no, reference yes)" -- "$P" tree "$M/work/ralph-exec-plant" "$C/ralph-loop/d53f6ca4cdb0"
rm -rf "$M/work/ralph-exec-plant"
"$R/scripts/run-check.sh" "$L" "control: missing folder" --expect 2 --expect-text "no folder at /nonexistent" -- "$P" tree /nonexistent "$C/hookify/d53f6ca4cdb0"
"$R/scripts/run-check.sh" "$L" "control: an upstream file without #!/bin/bash cannot serve" --expect 2 --expect-text "line 1 of the upstream file" -- "$P" tree "$C/ralph-loop/d53f6ca4cdb0" "$C/ralph-loop/d53f6ca4cdb0" --patched hooks/stop-hook.sh "$C/ralph-loop/d53f6ca4cdb0/hooks/stop-hook.sh"
mkdir "$M/work/empty-root"
"$R/scripts/run-check.sh" "$L" "control: linked mode sees missing folders and a wrong name set" --expect 1 --expect-text "superpowers: FAIL, no linked folder at" -- "$P" linked --linked-root "$M/work/empty-root" --cache-root "$C" --exclude-cache serena --exclude-cache rust-analyzer-lsp superpowers
rmdir "$M/work/empty-root"
cp -r "$C/ralph-loop/d53f6ca4cdb0" "$M/work/ralph-unreadable-plant"; chmod 000 "$M/work/ralph-unreadable-plant/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "control: a file cmp cannot read is COULD NOT RUN, never a difference" --expect 2 --expect-text "cmp could not compare" -- "$P" tree "$M/work/ralph-unreadable-plant" "$C/ralph-loop/d53f6ca4cdb0"
"$R/scripts/run-check.sh" "$L" "control: an unreadable patched file is COULD NOT RUN, never a difference" --expect 2 --expect-text "cannot read the linked file" -- "$P" tree "$M/work/ralph-unreadable-plant" "$OFF/plugins/ralph-loop" --patched hooks/stop-hook.sh "$OFF/plugins/ralph-loop/hooks/stop-hook.sh"
rm -rf "$M/work/ralph-unreadable-plant"
```
Expected:
1. PASS. If it fails, the GitHub tarball differs from the cache, and fact 4 does not hold for the flake input: stop.
2. FAIL with exactly five lines, all under `.github/` (`ISSUE_TEMPLATE/…` and `PULL_REQUEST_TEMPLATE.md`), and no other difference.
3. FAIL: for both scripts, "line 1 … is not exactly #!/usr/bin/env bash" and "after line 1 … differs".
4. FAIL, with "only in linked: …" lines, then `as expected`.
5. FAIL with exactly one line, `executable bit differs: hooks/stop-hook.sh (linked no, reference yes)`.
6. `COULD NOT RUN: no folder at /nonexistent`, then `as expected`.
7. `COULD NOT RUN: line 1 of the upstream file …/ralph-loop/d53f6ca4cdb0/hooks/stop-hook.sh is not exactly #!/bin/bash`, then `as expected`.
8. FAIL: 13 "in the cache, not configured" lines, and `superpowers: FAIL, no linked folder`.
9. `COULD NOT RUN: cmp could not compare …/ralph-unreadable-plant/hooks/stop-hook.sh with …/hooks/stop-hook.sh (status 2)`, then `as expected`. A bare `cmp -s` would read the same plant as the FAIL `content differs: hooks/stop-hook.sh`.
10. `COULD NOT RUN: cannot read the linked file …/ralph-unreadable-plant/hooks/stop-hook.sh`, then `as expected`. The output also holds `content differs: scripts/setup-ralph-loop.sh`: that script is not under `--patched` in this control, and control 3 shows the cache copy differs from upstream. Without the readability check (line 70 at `964a2ce`), the same plant would still be COULD NOT RUN, never a FAIL. At `964a2ce`, head would fail at line 72 and its empty line 1 would print a spurious `line 1 of hooks/stop-hook.sh is not exactly #!/usr/bin/env bash`, then tail would fail at line 77: `COULD NOT RUN: tail could not read …/ralph-unreadable-plant/hooks/stop-hook.sh`. After step 7's fix, the failed head would stop the script at once: `COULD NOT RUN: compare-plugins.sh stopped before reaching a verdict (status 1)`. Either way, without that check this control would go red only through its expected text.

- [ ] **Step 4: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/compare-plugins.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
feat(scripts): compare-plugins, file-by-file comparison of plugin folders

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 5: Controls of five branches, added after the code review**

These seven controls were written after the script had been written, run and committed (`964a2ce`), when the code quality review found five branches of `scripts/compare-plugins.sh` that no control of step 3 sees: with any one of them deleted, every control of step 3 still gives what it expects, and a real difference reads as PASS. They are not test-first, and the script does not change in this step. Each plant is a copy under `$M/work`, made and removed by the block:
- `ralph-patched` is the upstream ralph-loop with `hooks/stop-hook.sh` patched as Task 7 patches it: line 1 is `#!/usr/bin/env bash`, every later line is unchanged, and the file stays executable. `ralph-appended-plant` adds one line at the end of that file, and `ralph-noexec-plant` removes its executable bit.
- `ralph-missing-plant` is the cache's ralph-loop without `commands/help.md`.
- `one-cache` holds hookify as a cache with one plugin, and `one-linked` holds the same plugin as a linked root. Before the seventh control, one of its files becomes unreadable.
- `superpowers-root` is a linked root that holds the cache's superpowers.

The controls, and the branch each one sees (line numbers at `964a2ce`):
1. The correctly patched copy passes. No control of step 3 shows the patched form passing.
2. A line appended after line 1 of a patched file is seen: the comparison after line 1 (line 79), which Task 7's patch test relies on.
3. A patched file without its executable bit is seen: line 83.
4. A file missing from the linked copy is seen: the loop over the files only in the reference (line 54).
5. Linked mode passes on one plugin and its cache copy.
6. A cache plugin that is not configured is named: the name-set check (lines 115 to 120). Step 3's eighth control names a wrong name set in its label, but its expected text is the line of its missing folder (line 126), and that folder alone makes it FAIL: without the name-set check, it still gives what it expects.
7. One plugin that cannot be compared makes linked mode COULD NOT RUN: line 142. Without it, linked mode passes with that plugin not compared.

With its branch deleted, each of the second, third, fourth, sixth and seventh controls gives PASS, so it goes red by its status as well as by its text. The first and fifth show that the plants pass when nothing is planted in them.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
C=/home/francois/.claude/plugins/cache/claude-plugins-official; P="$R/scripts/compare-plugins.sh"
OFF=$(nix eval --raw --impure --expr '(builtins.fetchTree { type = "github"; owner = "anthropics"; repo = "claude-plugins-official"; rev = "d53f6ca4cdb000c671dfdc1c181b021e97c25505"; }).outPath'); if [ -d "$OFF/plugins/ralph-loop" ]; then echo "upstream: $OFF"; else echo "COULD NOT RUN: no upstream tree at '$OFF'; nothing is run"; exit 2; fi
U="$OFF/plugins/ralph-loop"; PW="$M/work/ralph-patched"
cp -r "$U" "$PW"; chmod -R u+w "$PW"; { echo '#!/usr/bin/env bash'; tail -n +2 "$U/hooks/stop-hook.sh"; } > "$PW/hooks/stop-hook.sh"
cp -r "$PW" "$M/work/ralph-appended-plant"; echo '# appended' >> "$M/work/ralph-appended-plant/hooks/stop-hook.sh"
cp -r "$PW" "$M/work/ralph-noexec-plant"; chmod -x "$M/work/ralph-noexec-plant/hooks/stop-hook.sh"
cp -r "$C/ralph-loop/d53f6ca4cdb0" "$M/work/ralph-missing-plant"; rm "$M/work/ralph-missing-plant/commands/help.md"
mkdir -p "$M/work/one-cache/hookify" "$M/work/one-linked" "$M/work/superpowers-root"
cp -r "$C/hookify/d53f6ca4cdb0" "$M/work/one-cache/hookify/"; cp -r "$C/hookify/d53f6ca4cdb0" "$M/work/one-linked/hookify"; cp -r "$C/superpowers/5.0.5" "$M/work/superpowers-root/superpowers"
"$R/scripts/run-check.sh" "$L" "control: a correctly patched copy passes" -- "$P" tree "$PW" "$U" --patched hooks/stop-hook.sh "$U/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "control: a line appended after line 1 of a patched file is seen" --expect 1 --expect-text "after line 1, hooks/stop-hook.sh differs from $U/hooks/stop-hook.sh" -- "$P" tree "$M/work/ralph-appended-plant" "$U" --patched hooks/stop-hook.sh "$U/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "control: a patched file without its executable bit is seen" --expect 1 --expect-text "patched file not executable: hooks/stop-hook.sh" -- "$P" tree "$M/work/ralph-noexec-plant" "$U" --patched hooks/stop-hook.sh "$U/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "control: a file missing from the linked copy is seen" --expect 1 --expect-text "only in reference: commands/help.md" -- "$P" tree "$M/work/ralph-missing-plant" "$C/ralph-loop/d53f6ca4cdb0"
"$R/scripts/run-check.sh" "$L" "control: linked mode passes on one plugin and its cache copy" -- "$P" linked --linked-root "$M/work/one-linked" --cache-root "$M/work/one-cache" hookify
"$R/scripts/run-check.sh" "$L" "control: linked mode names a cache plugin that is not configured" --expect 1 --expect-text "in the cache, not configured: hookify" -- "$P" linked --linked-root "$M/work/superpowers-root" --cache-root "$C" --exclude-cache serena --exclude-cache rust-analyzer-lsp superpowers
chmod 000 "$M/work/one-linked/hookify/README.md"
"$R/scripts/run-check.sh" "$L" "control: a plugin that cannot be compared makes linked mode COULD NOT RUN" --expect 2 --expect-text "1 plugin(s) could not be compared (0 other problem(s))" -- "$P" linked --linked-root "$M/work/one-linked" --cache-root "$M/work/one-cache" hookify
rm -rf "$PW" "$M/work/ralph-appended-plant" "$M/work/ralph-noexec-plant" "$M/work/ralph-missing-plant" "$M/work/one-cache" "$M/work/one-linked" "$M/work/superpowers-root"
```
Expected:
1. `upstream: /nix/store/…-source`, then `PASS: …/ralph-patched matches …/plugins/ralph-loop (9 files compared)` and `outcome: status 0, PASS`.
2. `after line 1, hooks/stop-hook.sh differs from …/plugins/ralph-loop/hooks/stop-hook.sh`, then FAIL `1 difference(s) between …/ralph-appended-plant and …/plugins/ralph-loop (9 files compared)`, then `as expected`.
3. `patched file not executable: hooks/stop-hook.sh`, then FAIL `1 difference(s) between …/ralph-noexec-plant and …/plugins/ralph-loop (9 files compared)`, then `as expected`.
4. `only in reference: commands/help.md`, then FAIL `1 difference(s) between …/ralph-missing-plant and …/ralph-loop/d53f6ca4cdb0 (8 files compared)`, then `as expected`.
5. `hookify: PASS`, then `PASS: 1 plugins match their cache copies` and `outcome: status 0, PASS`.
6. `the configured plugins are not the cache's plugins minus the excluded ones:`, then 13 lines `in the cache, not configured: …`, hookify among them (the cache's 16 plugins without serena, rust-analyzer-lsp and superpowers). Then `superpowers: PASS`, FAIL `1 problem(s) among 1 plugins`, then `as expected`.
7. The indented line `COULD NOT RUN: cmp could not compare …/one-linked/hookify/README.md with …/one-cache/hookify/d53f6ca4cdb0/README.md (status 2)`, then `hookify: COULD NOT RUN`, then `COULD NOT RUN: 1 plugin(s) could not be compared (0 other problem(s))`, then `as expected`.

If the check of the upstream tree prints COULD NOT RUN, it ends the block with `exit 2` (the Bash tool reports exit code 2) before anything is planted or logged. That, or any other outcome, stops the work (rule 3): a PASS in the second, third, fourth, sixth or seventh control is the branch it watches not working.

- [ ] **Step 6: Two controls of a tool that dies inside a test, red against `HEAD`**

At `964a2ce`, two tool calls sit inside a test, where `set -e` does not act, so a tool that dies reads as a difference instead of COULD NOT RUN:
1. Line 72, `if [ "$(head -n 1 "$linked/$p")" != '#!/usr/bin/env bash' ]`: a head that dies on a correctly patched file gives an empty line 1, and the FAIL "line 1 of … is not exactly #!/usr/bin/env bash".
2. Line 115, `if ! cmp -s "$WORK/declared" "$WORK/expected"`: a cmp that dies reads as a wrong name set, a heading with no name under it, and a FAIL that counts it as a problem.

Steps 6 to 9 fix both, test first: step 6 runs two controls red against `HEAD`, step 7 makes three replacements with the Edit tool, step 8 runs the controls green with those of steps 3 and 5, and step 9 commits and runs the two at `HEAD`.

Each control runs the script as step 4 committed it (the block's first line checks that the file is still that of `964a2ce`), and expects the output of the defect:
- A stand-in `head` and a stand-in `cmp` in `$M/work/stand-in-tools` exit 137, as a killed tool does, when one of their arguments matches the shell pattern that `KILL_ARG` names, and run the real tool otherwise. The first control kills head only on the linked patched file (line 72; line 68 reads the upstream file). The second kills cmp only on the list of configured names (line 115; the comparison of each plugin, in its own process, never names a file `declared`).
- The plants are built as step 5 builds them: the correctly patched copy, and hookify as a cache with one plugin and as a linked root. Step 5's first and fifth controls pass the same plants, so each FAIL below comes from the dead tool alone.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
if git -C "$R" diff --quiet 964a2ce -- scripts/compare-plugins.sh; then echo "scripts/compare-plugins.sh is the file of 964a2ce"; else echo "COULD NOT RUN: scripts/compare-plugins.sh is not the file of 964a2ce; nothing is run"; exit 2; fi
C=/home/francois/.claude/plugins/cache/claude-plugins-official; P="$R/scripts/compare-plugins.sh"; F="$M/work/stand-in-tools"
OFF=$(nix eval --raw --impure --expr '(builtins.fetchTree { type = "github"; owner = "anthropics"; repo = "claude-plugins-official"; rev = "d53f6ca4cdb000c671dfdc1c181b021e97c25505"; }).outPath'); if [ -d "$OFF/plugins/ralph-loop" ]; then echo "upstream: $OFF"; else echo "COULD NOT RUN: no upstream tree at '$OFF'; nothing is run"; exit 2; fi
for t in head cmp; do if [ -x "/run/current-system/sw/bin/$t" ]; then echo "real $t: /run/current-system/sw/bin/$t"; else echo "COULD NOT RUN: no /run/current-system/sw/bin/$t; nothing is run"; exit 2; fi; done
mkdir "$F"; for t in head cmp; do printf '%s\n' '#!/usr/bin/env bash' 'for a in "$@"; do if [ -n "${KILL_ARG:-}" ]; then case $a in $KILL_ARG) echo "stand-in '"$t"': exit 137 on the argument $a" >&2; exit 137 ;; esac; fi; done' "exec /run/current-system/sw/bin/$t \"\$@\"" > "$F/$t"; chmod 755 "$F/$t"; done
U="$OFF/plugins/ralph-loop"; PW="$M/work/ralph-patched"
cp -r "$U" "$PW"; chmod -R u+w "$PW"; { echo '#!/usr/bin/env bash'; tail -n +2 "$U/hooks/stop-hook.sh"; } > "$PW/hooks/stop-hook.sh"
mkdir -p "$M/work/one-cache/hookify" "$M/work/one-linked"; cp -r "$C/hookify/d53f6ca4cdb0" "$M/work/one-cache/hookify/"; cp -r "$C/hookify/d53f6ca4cdb0" "$M/work/one-linked/hookify"
"$R/scripts/run-check.sh" "$L" "red: a head that dies on a patched file reads as a wrong line 1" --expect 1 --expect-text 'line 1 of hooks/stop-hook.sh is not exactly #!/usr/bin/env bash' -- env PATH="$F:$PATH" KILL_ARG="$PW/hooks/stop-hook.sh" "$P" tree "$PW" "$U" --patched hooks/stop-hook.sh "$U/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "red: a cmp that dies on the name lists reads as a wrong name set" --expect 1 --expect-text "the configured plugins are not the cache's plugins minus the excluded ones:" -- env PATH="$F:$PATH" KILL_ARG='*/declared' "$P" linked --linked-root "$M/work/one-linked" --cache-root "$M/work/one-cache" hookify
rm -rf "$F" "$PW" "$M/work/one-cache" "$M/work/one-linked"
```
Expected:
1. `scripts/compare-plugins.sh is the file of 964a2ce`, `upstream: /nix/store/…-source`, `real head: /run/current-system/sw/bin/head` and `real cmp: /run/current-system/sw/bin/cmp`.
2. The first: `stand-in head: exit 137 on the argument …/ralph-patched/hooks/stop-hook.sh`, `line 1 of hooks/stop-hook.sh is not exactly #!/usr/bin/env bash`, FAIL `1 difference(s) between …/ralph-patched and …/plugins/ralph-loop (9 files compared)`, then `as expected`.
3. The second: `stand-in cmp: exit 137 on the argument …/declared`, the line `the configured plugins are not the cache's plugins minus the excluded ones:` with no name under it, `hookify: PASS`, FAIL `1 problem(s) among 1 plugins`, then `as expected`.

Each check at the head of the block ends it with `exit 2` when it prints COULD NOT RUN: the Bash tool then reports exit code 2, and nothing after the check has run (no stand-in, no plant, no control, nothing written to the log). That, or a NOT AS EXPECTED (the script is not the one of step 4, or a stand-in did not fire), stops the work (rule 3).

Record of this step: line 68 also runs head inside a test, on the upstream file, and is not changed. A head that dies there gives COULD NOT RUN already, through its `could_not_run`, but with the message "line 1 of the upstream file … is not exactly #!/bin/bash", which names the wrong cause; the user left that message out of scope.

- [ ] **Step 7: The two fixes, with the Edit tool**

Three replacements in `scripts/compare-plugins.sh`, each matching once. The result has the sha256 `e4cc576616fa13db269d4a5c0dee7a08f3193d079d1070b01fbaf32bacf71876`, which step 8 checks.

Edit A, the local variables of `cmd_tree`, which gain `first`. Replace:
```bash
  local diffs=0 compared=0 p up
```
with:
```bash
  local diffs=0 compared=0 p up first
```

Edit B, the test of line 1 of a patched file (line 72). Replace:
```bash
    if [ "$(head -n 1 "$linked/$p")" != '#!/usr/bin/env bash' ]; then
```
with:
```bash
    # head is assigned before its test: set -e stops the script when head fails, while inside the test a failed head
    # would give an empty line 1, read as a difference.
    first=$(head -n 1 "$linked/$p")
    if [ "$first" != '#!/usr/bin/env bash' ]; then
```

Edit C, the comparison of the configured names with the cache's (line 115). `same_bytes` is the script's own wrapper of cmp: status 0 or 1 as cmp gives it, and COULD NOT RUN for any other status. Replace:
```bash
  if ! cmp -s "$WORK/declared" "$WORK/expected"; then
```
with:
```bash
  if ! same_bytes "$WORK/declared" "$WORK/expected"; then
```

- [ ] **Step 8: The controls of step 6 green on the working tree, and steps 3 and 5 again**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
bash -n "$R/scripts/compare-plugins.sh" && echo "syntax ok"
sha256sum "$R/scripts/compare-plugins.sh"; git -C "$R" diff --stat -- scripts/compare-plugins.sh
C=/home/francois/.claude/plugins/cache/claude-plugins-official; P="$R/scripts/compare-plugins.sh"; F="$M/work/stand-in-tools"
OFF=$(nix eval --raw --impure --expr '(builtins.fetchTree { type = "github"; owner = "anthropics"; repo = "claude-plugins-official"; rev = "d53f6ca4cdb000c671dfdc1c181b021e97c25505"; }).outPath'); if [ -d "$OFF/plugins/ralph-loop" ]; then echo "upstream: $OFF"; else echo "COULD NOT RUN: no upstream tree at '$OFF'; nothing is run"; exit 2; fi
for t in head cmp; do if [ -x "/run/current-system/sw/bin/$t" ]; then echo "real $t: /run/current-system/sw/bin/$t"; else echo "COULD NOT RUN: no /run/current-system/sw/bin/$t; nothing is run"; exit 2; fi; done
mkdir "$F"; for t in head cmp; do printf '%s\n' '#!/usr/bin/env bash' 'for a in "$@"; do if [ -n "${KILL_ARG:-}" ]; then case $a in $KILL_ARG) echo "stand-in '"$t"': exit 137 on the argument $a" >&2; exit 137 ;; esac; fi; done' "exec /run/current-system/sw/bin/$t \"\$@\"" > "$F/$t"; chmod 755 "$F/$t"; done
U="$OFF/plugins/ralph-loop"; PW="$M/work/ralph-patched"
cp -r "$U" "$PW"; chmod -R u+w "$PW"; { echo '#!/usr/bin/env bash'; tail -n +2 "$U/hooks/stop-hook.sh"; } > "$PW/hooks/stop-hook.sh"
mkdir -p "$M/work/one-cache/hookify" "$M/work/one-linked"; cp -r "$C/hookify/d53f6ca4cdb0" "$M/work/one-cache/hookify/"; cp -r "$C/hookify/d53f6ca4cdb0" "$M/work/one-linked/hookify"
"$R/scripts/run-check.sh" "$L" "control: a head that dies on a patched file is COULD NOT RUN" --expect 2 --expect-text "compare-plugins.sh stopped before reaching a verdict (status 137)" -- env PATH="$F:$PATH" KILL_ARG="$PW/hooks/stop-hook.sh" "$P" tree "$PW" "$U" --patched hooks/stop-hook.sh "$U/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "control: a cmp that dies on the name lists is COULD NOT RUN" --expect 2 --expect-text "/expected (status 137)" -- env PATH="$F:$PATH" KILL_ARG='*/declared' "$P" linked --linked-root "$M/work/one-linked" --cache-root "$M/work/one-cache" hookify
rm -rf "$F" "$PW" "$M/work/one-cache" "$M/work/one-linked"
```
Expected:
1. `syntax ok`; the sha256 `e4cc576616fa13db269d4a5c0dee7a08f3193d079d1070b01fbaf32bacf71876`, the one step 7 gives; the diff stat `scripts/compare-plugins.sh | 9 ++++++---`, `1 file changed, 6 insertions(+), 3 deletions(-)`; `upstream: /nix/store/…-source`, `real head: …` and `real cmp: …`. Another sha256 stops the work (rule 3). If a check at the head prints COULD NOT RUN, it ends the block with `exit 2` (the Bash tool reports exit code 2) before the stand-ins, the plants and every control, and the work stops (rule 3).
2. The first: the stand-in's line, then `COULD NOT RUN: compare-plugins.sh stopped before reaching a verdict (status 137)`, then `as expected`. The head that the stand-in kills is now in an assignment, so `set -e` stops the script and the exit trap gives COULD NOT RUN.
3. The second: the stand-in's line, then `COULD NOT RUN: cmp could not compare …/declared with …/expected (status 137)`, then `as expected`.

Then run the blocks of step 3 (with the three paths of step 2) and of step 5 again, unchanged. Expected: every outcome as those steps give it, and the same text, line for line: the fixes change what the script does only when head fails on line 1 of a patched file or cmp fails on the name lists, and no control of steps 3 and 5 makes either fail there (the cmp that fails in step 3's ninth control and in step 5's seventh compares two files, at line 59). Step 3's tenth control still prints `cannot read the linked file`, since its plant stops at line 70, before the changed lines.

- [ ] **Step 9: Commit the fixes; the committed version passes**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/compare-plugins.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
fix(scripts): compare-plugins stops when head or cmp fails in a test

Line 1 of a patched file is assigned before its test, so set -e stops the script when head
fails, instead of reading an empty line 1 as a difference. The configured names are compared
with the cache's through same_bytes, so a cmp that fails is COULD NOT RUN, not a wrong name set.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `on the branch claude-code-plugins`; `git diff --cached --summary` prints nothing (the file keeps its mode); the commit's line and `1 file changed, 6 insertions(+), 3 deletions(-)`; nothing between the porcelain command and `porcelain-end`.

Then the two controls on the committed file:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
if git -C "$R" diff --quiet HEAD -- scripts/compare-plugins.sh; then echo "scripts/compare-plugins.sh is the file of HEAD $(git -C "$R" rev-parse --short HEAD)"; else echo "COULD NOT RUN: scripts/compare-plugins.sh differs from HEAD; nothing is run"; exit 2; fi
C=/home/francois/.claude/plugins/cache/claude-plugins-official; P="$R/scripts/compare-plugins.sh"; F="$M/work/stand-in-tools"
OFF=$(nix eval --raw --impure --expr '(builtins.fetchTree { type = "github"; owner = "anthropics"; repo = "claude-plugins-official"; rev = "d53f6ca4cdb000c671dfdc1c181b021e97c25505"; }).outPath'); if [ -d "$OFF/plugins/ralph-loop" ]; then echo "upstream: $OFF"; else echo "COULD NOT RUN: no upstream tree at '$OFF'; nothing is run"; exit 2; fi
for t in head cmp; do if [ -x "/run/current-system/sw/bin/$t" ]; then echo "real $t: /run/current-system/sw/bin/$t"; else echo "COULD NOT RUN: no /run/current-system/sw/bin/$t; nothing is run"; exit 2; fi; done
mkdir "$F"; for t in head cmp; do printf '%s\n' '#!/usr/bin/env bash' 'for a in "$@"; do if [ -n "${KILL_ARG:-}" ]; then case $a in $KILL_ARG) echo "stand-in '"$t"': exit 137 on the argument $a" >&2; exit 137 ;; esac; fi; done' "exec /run/current-system/sw/bin/$t \"\$@\"" > "$F/$t"; chmod 755 "$F/$t"; done
U="$OFF/plugins/ralph-loop"; PW="$M/work/ralph-patched"
cp -r "$U" "$PW"; chmod -R u+w "$PW"; { echo '#!/usr/bin/env bash'; tail -n +2 "$U/hooks/stop-hook.sh"; } > "$PW/hooks/stop-hook.sh"
mkdir -p "$M/work/one-cache/hookify" "$M/work/one-linked"; cp -r "$C/hookify/d53f6ca4cdb0" "$M/work/one-cache/hookify/"; cp -r "$C/hookify/d53f6ca4cdb0" "$M/work/one-linked/hookify"
"$R/scripts/run-check.sh" "$L" "control: a head that dies on a patched file is COULD NOT RUN (at HEAD)" --expect 2 --expect-text "compare-plugins.sh stopped before reaching a verdict (status 137)" -- env PATH="$F:$PATH" KILL_ARG="$PW/hooks/stop-hook.sh" "$P" tree "$PW" "$U" --patched hooks/stop-hook.sh "$U/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "control: a cmp that dies on the name lists is COULD NOT RUN (at HEAD)" --expect 2 --expect-text "/expected (status 137)" -- env PATH="$F:$PATH" KILL_ARG='*/declared' "$P" linked --linked-root "$M/work/one-linked" --cache-root "$M/work/one-cache" hookify
rm -rf "$F" "$PW" "$M/work/one-cache" "$M/work/one-linked"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `scripts/compare-plugins.sh is the file of HEAD <the commit above>`, `upstream: /nix/store/…-source`, `real head: …` and `real cmp: …`, the outcomes of step 8's two controls, each `as expected`, and nothing between the porcelain command and `porcelain-end`. Each check at the head of the block that prints COULD NOT RUN ends it with `exit 2` (the Bash tool reports exit code 2) before the stand-ins, the plants and every control, and the work stops (rule 3).

- [ ] **Step 10: A control of the broken-link branch, added after the plan review**

After steps 5 to 9 had run, the plan review found one more branch of `scripts/compare-plugins.sh` that no control sees: the loop over the dangling links of the linked copy (line 55, the same at `964a2ce` and at `996c211`). `list_files` runs `find -L … -type f`, which skips a link whose target does not exist, so a dangling link whose name the reference lacks is reported by that loop alone, and with the loop deleted such a copy passes. A dangling link whose name the reference holds would also be reported as `only in reference`, so the plant's link has a name the reference lacks. This control was written after the code, so it is not test-first, and the script does not change.

The plant, `$M/work/ralph-dangling-plant`, is a copy of the cache's ralph-loop, made and removed by the block. The first control compares it with that folder before anything is planted, and passes. The block then adds one dangling link, `commands/dangling.md`, pointing to `no-such-target` in its own folder, and the second control must FAIL on it. With the loop deleted, the second control gives PASS, so it goes red by its status as well as by its text. It runs on the script as step 9 committed it (the block's first line checks that the file is still that of `996c211`).
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
if git -C "$R" diff --quiet 996c211 -- scripts/compare-plugins.sh; then echo "scripts/compare-plugins.sh is the file of 996c211"; else echo "COULD NOT RUN: scripts/compare-plugins.sh is not the file of 996c211; nothing is run"; exit 2; fi
C=/home/francois/.claude/plugins/cache/claude-plugins-official; P="$R/scripts/compare-plugins.sh"; D="$M/work/ralph-dangling-plant"
cp -r "$C/ralph-loop/d53f6ca4cdb0" "$D"
"$R/scripts/run-check.sh" "$L" "control: a copy of the cache's ralph-loop passes against it" -- "$P" tree "$D" "$C/ralph-loop/d53f6ca4cdb0"
ln -s no-such-target "$D/commands/dangling.md"
"$R/scripts/run-check.sh" "$L" "control: a dangling link whose name the reference lacks is seen" --expect 1 --expect-text "broken link in linked: commands/dangling.md" -- "$P" tree "$D" "$C/ralph-loop/d53f6ca4cdb0"
rm -rf "$D"
```
Expected:
1. `scripts/compare-plugins.sh is the file of 996c211`.
2. `PASS: …/ralph-dangling-plant matches …/ralph-loop/d53f6ca4cdb0 (9 files compared)` and `outcome: status 0, PASS`.
3. `broken link in linked: commands/dangling.md`, then FAIL `1 difference(s) between …/ralph-dangling-plant and …/ralph-loop/d53f6ca4cdb0 (9 files compared)`, then `as expected`.

The first check, if it prints COULD NOT RUN, ends the block with `exit 2` (the Bash tool reports exit code 2) before anything is planted or logged. That COULD NOT RUN, or any outcome other than these, stops the work (rule 3): a PASS in the second control is the loop not working.

---

### Task 4: Plugin inventories

**Files:** Create `scripts/plugin-details.sh`.

- [ ] **Step 1: Write `scripts/plugin-details.sh`**

```bash
#!/usr/bin/env bash
# Capture and compare the component inventories `claude plugin details` prints.
#   plugin-details.sh capture OUT_DIR MARKETPLACE NAME|@FILE...
#     Saves `claude plugin details NAME@MARKETPLACE` as OUT_DIR/NAME@MARKETPLACE.txt (never overwrites one) and checks
#     that each capture holds a component inventory and names NAME@MARKETPLACE. A plugin that claude reports as not
#     found is a FAIL; a capture without an inventory for any other reason is COULD NOT RUN.
#   plugin-details.sh compare REF_DIR REF_MARKETPLACE NEW_DIR NEW_MARKETPLACE NAME|@FILE...
#     For each NAME the "Component inventory" sections of the two captures must list the same items (skill, agent,
#     command, hook, MCP and LSP names), compared one item per line, so the terminal width that wrapped the output
#     does not matter. Description, source and token estimates are not compared.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

clean() { sed -e 's/\x1b\[[0-9;?]*[A-Za-z]//g' -e 's/\r$//' "$1"; }
# The "Component inventory" section, one item per line ("Skills (17): brainstorming"), whatever the terminal width that
# wrapped it: a line that does not start with two spaces continues the previous entry, and runs of spaces count as one.
inventory() {
  clean "$1" | awk '
    function flush(   i, head, rest, n, k, items) {
      if (cur == "") return
      gsub(/ +/, " ", cur)
      sub(/ $/, "", cur)
      i = index(cur, ")")
      head = substr(cur, 1, i)
      rest = substr(cur, i + 1)
      sub(/^ /, "", rest)
      print head
      if (rest != "") { n = split(rest, items, /, /); for (k = 1; k <= n; k++) print head ": " items[k] }
      cur = ""
    }
    /^Component inventory$/ { on = 1; next }
    /^Projected token cost$/ { flush(); on = 0; next }
    !on || /^[[:space:]]*$/ { next }
    /^  / { flush(); cur = substr($0, 3); next }
    { cur = cur " " $0 }
    END { flush() }'
}

cmd_capture() {
  [ $# -ge 3 ] || could_not_run "usage: plugin-details.sh capture OUT_DIR MARKETPLACE NAME|@FILE..."
  local out=$1 market=$2 n f status joined problems=0 unrunnable=0
  shift 2
  expand_names "$@"
  command -v claude >/dev/null 2>&1 || could_not_run "claude is not on PATH"
  [ -d "$out" ] || could_not_run "no folder at $out"
  for n in "${NAMES[@]}"; do
    [ ! -e "$out/$n@$market.txt" ] || could_not_run "$out/$n@$market.txt exists already; a capture is never overwritten"
  done
  make_workdir
  for n in "${NAMES[@]}"; do
    f="$out/$n@$market.txt"
    status=0
    claude plugin details "$n@$market" >"$f" 2>&1 </dev/null || status=$?
    clean "$f" >"$WORK/clean"
    inventory "$f" >"$WORK/inventory"
    if [ ! -s "$WORK/inventory" ]; then
      joined=$(tr -s '\n' ' ' <"$WORK/clean")
      case $joined in
        *"Plugin \"$n@$market\" not found"*)
          echo "$n@$market: not installed (claude plugin details says not found)"
          problems=$((problems + 1))
          ;;
        *)
          echo "$n@$market: COULD NOT RUN, no component inventory and no not-found message (exit status $status); first lines:"
          head -n 3 "$WORK/clean" | sed 's/^/    /'
          unrunnable=$((unrunnable + 1))
          ;;
      esac
    elif ! grep -qF -- "$n@$market" "$WORK/clean"; then
      echo "$n@$market: the capture does not name $n@$market; its source line: $(grep -m 1 'Source:' "$WORK/clean" || echo none)"
      problems=$((problems + 1))
    else
      echo "$n@$market: captured; $(grep -m 1 'Source:' "$WORK/clean" | sed 's/^ *//'); $(head -n 1 "$WORK/inventory" | sed 's/^ *//')"
    fi
  done
  if [ "$unrunnable" -gt 0 ]; then could_not_run "$unrunnable capture(s) could not be made ($problems other problem(s))"; fi
  if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} capture(s) in $out"; fi
  fail "$problems of ${#NAMES[@]} capture(s) are not usable"
}

cmd_compare() {
  [ $# -ge 5 ] || could_not_run "usage: plugin-details.sh compare REF_DIR REF_MARKETPLACE NEW_DIR NEW_MARKETPLACE NAME|@FILE..."
  local rdir=$1 rmarket=$2 ndir=$3 nmarket=$4 n r f s problems=0 unrunnable=0
  shift 4
  expand_names "$@"
  make_workdir
  for n in "${NAMES[@]}"; do
    r="$rdir/$n@$rmarket.txt"
    f="$ndir/$n@$nmarket.txt"
    if [ ! -r "$r" ] || [ ! -r "$f" ]; then echo "$n: COULD NOT RUN, $r or $f is missing"; unrunnable=$((unrunnable + 1)); continue; fi
    inventory "$r" >"$WORK/ref"
    inventory "$f" >"$WORK/new"
    if [ ! -s "$WORK/ref" ] || [ ! -s "$WORK/new" ]; then echo "$n: COULD NOT RUN, an inventory is empty"; unrunnable=$((unrunnable + 1)); continue; fi
    s=0
    diff -u --label "$n@$rmarket" --label "$n@$nmarket" "$WORK/ref" "$WORK/new" || s=$?
    case $s in
      0) echo "$n: same components" ;;
      1) echo "$n: DIFFERENT components"; problems=$((problems + 1)) ;;
      *) echo "$n: COULD NOT RUN, diff failed (status $s)"; unrunnable=$((unrunnable + 1)) ;;
    esac
  done
  if [ "$unrunnable" -gt 0 ]; then could_not_run "$unrunnable plugin(s) could not be compared"; fi
  if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} plugin(s) have the same components"; fi
  fail "$problems of ${#NAMES[@]} plugin(s) differ"
}

[ $# -ge 1 ] || could_not_run "usage: plugin-details.sh capture|compare ... (see the head of this script)"
sub=$1
shift
case $sub in
  capture) cmd_capture "$@" ;;
  compare) cmd_compare "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
```

- [ ] **Step 2: Controls**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/plugin-details.sh"; D="$R/scripts/plugin-details.sh"
mkdir "$M/work/details-control" "$M/work/details-swapped" "$M/work/details-rewrapped" "$M/work/details-changed" "$M/work/details-fake" "$M/work/fake-claude"
"$R/scripts/run-check.sh" "$L" "control: a missing plugin gives no inventory" --expect 1 --expect-text "no-such-plugin@claude-plugins-official: not installed (claude plugin details says not found)" -- "$D" capture "$M/work/details-control" claude-plugins-official ralph-loop superpowers no-such-plugin
"$R/scripts/run-check.sh" "$L" "control: a capture is never overwritten" --expect 2 --expect-text "exists already; a capture is never overwritten" -- "$D" capture "$M/work/details-control" claude-plugins-official ralph-loop
"$R/scripts/run-check.sh" "$L" "control: a capture equals itself" -- "$D" compare "$M/work/details-control" claude-plugins-official "$M/work/details-control" claude-plugins-official ralph-loop superpowers
cp "$M/work/details-control/superpowers@claude-plugins-official.txt" "$M/work/details-swapped/ralph-loop@claude-plugins-official.txt"
"$R/scripts/run-check.sh" "$L" "control: different inventories differ" --expect 1 --expect-text "ralph-loop: DIFFERENT components" -- "$D" compare "$M/work/details-control" claude-plugins-official "$M/work/details-swapped" claude-plugins-official ralph-loop
"$R/scripts/run-check.sh" "$L" "control: an empty inventory cannot be compared" --expect 2 --expect-text "no-such-plugin: COULD NOT RUN, an inventory is empty" -- "$D" compare "$M/work/details-control" claude-plugins-official "$M/work/details-control" claude-plugins-official no-such-plugin
fold -s -w 40 "$M/work/details-control/superpowers@claude-plugins-official.txt" > "$M/work/details-rewrapped/superpowers@claude-plugins-official.txt"
sed 's/^  Agents (1)  code-reviewer$/  Agents (1)  code-reviewer-x/' "$M/work/details-control/superpowers@claude-plugins-official.txt" > "$M/work/details-changed/superpowers@claude-plugins-official.txt"
grep -c 'code-reviewer-x' "$M/work/details-changed/superpowers@claude-plugins-official.txt"
"$R/scripts/run-check.sh" "$L" "control: the same inventory wrapped at 40 columns is the same" -- "$D" compare "$M/work/details-control" claude-plugins-official "$M/work/details-rewrapped" claude-plugins-official superpowers
"$R/scripts/run-check.sh" "$L" "control: one changed agent name is seen" --expect 1 --expect-text "superpowers: DIFFERENT components" -- "$D" compare "$M/work/details-control" claude-plugins-official "$M/work/details-changed" claude-plugins-official superpowers
printf '#!/usr/bin/env bash\necho "a simulated failure" >&2\nexit 3\n' > "$M/work/fake-claude/claude"; chmod 755 "$M/work/fake-claude/claude"
"$R/scripts/run-check.sh" "$L" "control: a capture that fails for another reason than not found is COULD NOT RUN" --expect 2 --expect-text "no component inventory and no not-found message" -- env PATH="$M/work/fake-claude:$PATH" "$D" capture "$M/work/details-fake" claude-plugins-official ralph-loop
rm -r "$M/work/details-control" "$M/work/details-swapped" "$M/work/details-rewrapped" "$M/work/details-changed" "$M/work/details-fake" "$M/work/fake-claude"
```
Expected:
1. FAIL: `ralph-loop` and `superpowers` captured, and their lines show `Skills (3)` and `Skills (17)`; `no-such-plugin@claude-plugins-official: not installed`.
2. `COULD NOT RUN: …/details-control/ralph-loop@claude-plugins-official.txt exists already; a capture is never overwritten`, then `as expected`.
3. PASS.
4. FAIL, with a diff and `ralph-loop: DIFFERENT components`, then `as expected`.
5. `no-such-plugin: COULD NOT RUN, an inventory is empty`, then `COULD NOT RUN: 1 plugin(s) could not be compared`, then `as expected`.
6. `1`: the changed copy holds the one planted name.
7. PASS: items are compared one per line, so wrapping the same output at 40 columns changes nothing.
8. FAIL, with a one-line difference: `Agents (1): code-reviewer` against `Agents (1): code-reviewer-x`.
9. `ralph-loop@claude-plugins-official: COULD NOT RUN, no component inventory and no not-found message (exit status 3)`, the simulated message, then COULD NOT RUN and `as expected`.

- [ ] **Step 3: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/plugin-details.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
feat(scripts): plugin-details, capture and compare plugin component inventories

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: nothing between the porcelain command and `porcelain-end`.

---

### Task 5: Where Claude Code comes from

**Files:** Create `scripts/check-claude-install.sh`.

- [ ] **Step 1: Write `scripts/check-claude-install.sh`**

```bash
#!/usr/bin/env bash
# Where Claude Code comes from.
#   check-claude-install.sh hm-eval CONFIG EXPECTED_PATH [--names-out FILE] [-- NIX_ARGUMENT...]
#     CONFIG: a home-manager configuration as a flake attribute path, for example
#     "git+file:///path/to/dothome#homeConfigurations.fcaddet.config". programs.claude-code must be enabled, its
#     package must be EXPECTED_PATH and be in home.packages. On PASS, --names-out FILE (which must not exist) receives
#     the declared plugin names, one per line. NIX_ARGUMENTs go to every `nix eval` (for example --override-input).
#   check-claude-install.sh toplevel TOPLEVEL EXPECTED_PATH USER both|hm-only
#     In a built NixOS system: USER's per-user profile has bin/claude from EXPECTED_PATH; with "both" the system
#     profile (sw/bin/claude) has a claude too, with "hm-only" it has none.
#   check-claude-install.sh live EXPECTED_PATH VERSION
#     On this PATH: exactly one claude, /etc/profiles/per-user/<this user>/bin/claude, from EXPECTED_PATH, and
#     `claude --version` starting with VERSION.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

problems=0
ok() { echo "ok: $*"; }
bad() { echo "WRONG: $*"; problems=$((problems + 1)); }
verdict() { if [ "$problems" -eq 0 ]; then pass "$1"; fi; fail "$problems problem(s)"; }

cmd_hm_eval() {
  [ $# -ge 2 ] || could_not_run "usage: check-claude-install.sh hm-eval CONFIG EXPECTED_PATH [--names-out FILE] [-- NIX_ARGUMENT...]"
  local config=$1 expected=$2 names_out="" got
  shift 2
  if [ "${1:-}" = --names-out ]; then
    [ $# -ge 2 ] || could_not_run "--names-out needs a file"
    names_out=$2
    shift 2
    [ ! -e "$names_out" ] || could_not_run "$names_out exists already"
  fi
  if [ $# -gt 0 ]; then
    [ "$1" = -- ] || could_not_run "unexpected argument: $1"
    shift
  fi
  nixargs=("$@")
  make_workdir
  ev() {  # OUTPUT_NAME ATTRIBUTE [EVAL_OPTION]...
    local file=$1 attr=$2
    shift 2
    nix eval "$config.$attr" "$@" "${nixargs[@]}" >"$WORK/$file" 2>"$WORK/err" \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot evaluate $config.$attr"; }
  }
  ev enable programs.claude-code.enable --json
  [ "$(cat "$WORK/enable")" = true ] || fail "programs.claude-code.enable is $(cat "$WORK/enable") in $config"
  ev package programs.claude-code.finalPackage --raw
  got=$(cat "$WORK/package")
  ev packages home.packages --json --apply 'map (p: p.outPath)'
  ev names programs.claude-code.plugins --json --apply builtins.attrNames
  jq -r '.[]' "$WORK/names" >"$WORK/names.txt"
  echo "package: $got"
  echo "declared plugins ($(wc -l <"$WORK/names.txt")): $(paste -sd ' ' "$WORK/names.txt")"
  if [ "$got" = "$expected" ]; then ok "the package is $expected"; else bad "the package is $got, expected $expected"; fi
  if [ "$(jq --arg p "$got" 'any(.[]; . == $p)' "$WORK/packages")" = true ]; then ok "it is in home.packages"; else bad "$got is not in home.packages"; fi
  if [ -n "$names_out" ] && [ "$problems" -eq 0 ]; then cp "$WORK/names.txt" "$names_out"; echo "declared names written to $names_out"; fi
  verdict "home-manager installs $got in $config"
}

cmd_toplevel() {
  [ $# -eq 4 ] || could_not_run "usage: check-claude-install.sh toplevel TOPLEVEL EXPECTED_PATH USER both|hm-only"
  local top=$1 expected=$2 user=$3 mode=$4 r
  { [ -d "$top/sw/bin" ] && [ -d "$top/etc" ]; } || could_not_run "$top is not a built NixOS system"
  case $mode in both | hm-only) ;; *) could_not_run "the mode is both or hm-only, not $mode" ;; esac
  local per="$top/etc/profiles/per-user/$user/bin/claude"
  if [ -e "$per" ]; then
    r=$(readlink -f "$per")
    case $r in
      "$expected"/*) ok "the per-user profile of $user has claude from $expected" ;;
      *) bad "the per-user profile of $user has claude from $r, expected $expected" ;;
    esac
  else
    bad "the per-user profile of $user has no claude"
  fi
  if [ -e "$top/sw/bin/claude" ]; then
    r=$(readlink -f "$top/sw/bin/claude")
    if [ "$mode" = both ]; then ok "the system profile has claude too ($r)"; else bad "the system profile still has claude ($r)"; fi
  else
    if [ "$mode" = hm-only ]; then ok "the system profile has no claude"; else bad "the system profile has no claude"; fi
  fi
  verdict "$top: Claude Code installed as '$mode' expects"
}

cmd_live() {
  [ $# -eq 2 ] || could_not_run "usage: check-claude-install.sh live EXPECTED_PATH VERSION"
  local expected=$1 version=$2 me r v
  me=$(id -un)
  local want="/etc/profiles/per-user/$me/bin/claude"
  local -a found=()
  mapfile -t found < <(type -a -P claude || true)
  [ "${#found[@]}" -gt 0 ] || fail "no claude on PATH"
  printf 'on PATH: %s\n' "${found[@]}"
  if [ "${#found[@]}" -eq 1 ] && [ "${found[0]}" = "$want" ]; then ok "the only claude on PATH is $want"; else bad "expected only $want on PATH"; fi
  r=$(readlink -f "${found[0]}")
  case $r in "$expected"/*) ok "it runs $r" ;; *) bad "the first claude runs $r, expected under $expected" ;; esac
  v=$("${found[0]}" --version 2>&1 </dev/null || true)
  case $v in "$version "* | "$version") ok "version: $v" ;; *) bad "version: $v, expected $version" ;; esac
  verdict "Claude Code $version comes only from home-manager"
}

[ $# -ge 1 ] || could_not_run "usage: check-claude-install.sh hm-eval|toplevel|live ... (see the head of this script)"
sub=$1
shift
case $sub in
  hm-eval) cmd_hm_eval "$@" ;;
  toplevel) cmd_toplevel "$@" ;;
  live) cmd_live "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
```

- [ ] **Step 2: Red runs and controls (today nothing comes from home-manager)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
chmod 755 "$R/scripts/check-claude-install.sh"; I="$R/scripts/check-claude-install.sh"
"$R/scripts/run-check.sh" "$L" "red: the running system is not hm-only" --expect 1 --expect-text "WRONG: the system profile still has claude" -- "$I" toplevel /run/current-system "$CC" francois hm-only
"$R/scripts/run-check.sh" "$L" "red: the running system has no per-user claude" --expect 1 --expect-text "WRONG: the per-user profile of francois has no claude" -- "$I" toplevel /run/current-system "$CC" francois both
"$R/scripts/run-check.sh" "$L" "red: live PATH runs the system claude" --expect 1 --expect-text "WRONG: expected only /etc/profiles/per-user/francois/bin/claude on PATH" -- "$I" live "$CC" 2.1.337
"$R/scripts/run-check.sh" "$L" "red: fcaddet does not enable programs.claude-code" --expect 1 --expect-text "programs.claude-code.enable is false" -- "$I" hm-eval "git+file://$R#homeConfigurations.fcaddet.config" "$CC"
"$R/scripts/run-check.sh" "$L" "control: not a system" --expect 2 --expect-text "is not a built NixOS system" -- "$I" toplevel /nonexistent "$CC" francois hm-only
"$R/scripts/run-check.sh" "$L" "control: a configuration that does not exist" --expect 2 --expect-text "COULD NOT RUN: cannot evaluate" -- "$I" hm-eval "git+file://$R#homeConfigurations.nobody.config" "$CC"
```
Expected:
1. FAIL: the per-user profile has no claude, and the system profile still has claude.
2. FAIL: the per-user profile has no claude, while the system profile check is ok.
3. FAIL: `on PATH: /run/current-system/sw/bin/claude`, "expected only /etc/profiles/per-user/francois/bin/claude"; the version check is ok.
4. FAIL: `programs.claude-code.enable is false`.
5. `COULD NOT RUN: /nonexistent is not a built NixOS system`, then `as expected`.
6. nix's error, indented, then `COULD NOT RUN: cannot evaluate git+file://…#homeConfigurations.nobody.config.programs.claude-code.enable`, then `as expected`.

Runs 4 and 6 read the working tree on purpose (no `?rev=`): they are the red of the configuration as it is before the module, which Task 8 runs again on the working tree right before its change and turns green there before its commit, and no commit is recorded for them.

- [ ] **Step 3: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/check-claude-install.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
feat(scripts): check-claude-install, where Claude Code comes from

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: nothing between the porcelain command and `porcelain-end`.

---

### Task 6: The four flake inputs, locked at the spec's revisions (open point 1)

**Files:**
- Modify: `flake.nix` (the `inputs` block)
- Modify: `flake.lock`

- [ ] **Step 1: Confirm the nix version, save today's lock, and run the red check**

Point 1 rests on nix 2.36.0's source, so the installed nix must be that version before the lock is touched.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "Task 6: the installed nix is 2.36.0, the version whose source point 1 cites" -- bash -c 'v=$(nix --version) || exit 2; echo "$v"; [ "$v" = "nix (Nix) $1" ] && { echo "PASS: nix $1"; exit 0; }; echo "FAIL: expected nix (Nix) $1"; exit 1' _ 2.36.0
"$R/scripts/run-check.sh" "$L" "control: the version check sees another version" --expect 1 --expect-text "FAIL: expected nix (Nix) " -- bash -c 'v=$(nix --version) || exit 2; echo "$v"; [ "$v" = "nix (Nix) $1" ] && { echo "PASS: nix $1"; exit 0; }; echo "FAIL: expected nix (Nix) $1"; exit 1' _ 0.0.0
git -C "$R" show HEAD:flake.lock > "$M/reference/dothome-flake.lock.before-inputs"
cmp "$M/reference/dothome-flake.lock.before-inputs" "$R/flake.lock" && echo "saved copy equals the working lock"
"$R/scripts/run-check.sh" "$L" "red: the four inputs are not locked yet" --expect 1 --expect-text "WRONG: claude-code is not in" -- "$R/scripts/check-lock-pins.sh" "$R/flake.lock" --rev claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011 --rev superpowers=8ea39819eed74fe2a0338e71789f06b30e953041 --rev claude-plugins-official=d53f6ca4cdb000c671dfdc1c181b021e97c25505 --rev huggingface-skills=73246ad6dc1a2e7a7f428cefd0e11296d0fff7e3
```
Expected:
1. `nix (Nix) 2.36.0`, then PASS. Another version stops the work and goes to the user: point 1 was read in the 2.36.0 source.
2. The control: FAIL, then `as expected`.
3. "saved copy equals the working lock".
4. The red check: FAIL, four lines "… is not in …flake.lock", then `as expected`.

- [ ] **Step 2: Add the inputs to `flake.nix`**

Insert after the line `    flake-parts.url = "github:hercules-ci/flake-parts";`:
```nix
    # Claude Code and its plugins (claude-code.nix). Pinned by flake.lock only: `nix flake update <name>` moves one.
    claude-code.url = "github:sadjow/claude-code-nix";
    claude-code.inputs.nixpkgs.follows = "nixpkgs";
    superpowers.url = "github:obra/superpowers";
    superpowers.flake = false;
    claude-plugins-official.url = "github:anthropics/claude-plugins-official";
    claude-plugins-official.flake = false;
    huggingface-skills.url = "github:huggingface/skills";
    huggingface-skills.flake = false;
```

- [ ] **Step 3: Lock them at the exact revisions (fetches only)**

```bash
nix flake lock /home/francois/Devel/nix/dothome \
  --override-input claude-code github:sadjow/claude-code-nix/1d5632bc351b8adf13b8f04ca828da77ca5a9011 \
  --override-input superpowers github:obra/superpowers/8ea39819eed74fe2a0338e71789f06b30e953041 \
  --override-input claude-plugins-official github:anthropics/claude-plugins-official/d53f6ca4cdb000c671dfdc1c181b021e97c25505 \
  --override-input huggingface-skills github:huggingface/skills/73246ad6dc1a2e7a7f428cefd0e11296d0fff7e3
```
Expected: "Added input" lines for `claude-code`, `claude-code/nixpkgs` (follows `nixpkgs`), `claude-code/systems`, `claude-plugins-official`, `huggingface-skills` and `superpowers`.

- [ ] **Step 4: Green: revisions, unpinned originals, follows, non-flake, nothing else moved**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "Task 6: the four inputs are locked where the spec says" -- "$R/scripts/check-lock-pins.sh" "$R/flake.lock" \
  --rev claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011 \
  --rev superpowers=8ea39819eed74fe2a0338e71789f06b30e953041 \
  --rev claude-plugins-official=d53f6ca4cdb000c671dfdc1c181b021e97c25505 \
  --rev huggingface-skills=73246ad6dc1a2e7a7f428cefd0e11296d0fff7e3 \
  --unpinned claude-code --unpinned superpowers --unpinned claude-plugins-official --unpinned huggingface-skills \
  --not-flake superpowers --not-flake claude-plugins-official --not-flake huggingface-skills \
  --same claude-code/nixpkgs=nixpkgs \
  --unchanged-since "$M/reference/dothome-flake.lock.before-inputs"
```
Expected: PASS, 13 expectations.
- If an `--unpinned` line is WRONG, the override was recorded as the original. That is the case point 1 cannot handle: stop, and report it as a Spec conflict.
- If `--unchanged-since` fails, an existing input moved: stop.

- [ ] **Step 5: Stability: a second plain `nix flake lock` changes nothing**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "Task 6: the lock is stable under a plain nix flake lock (overrides sticky)" -- bash -c 'set -u; a=$(sha256sum "$1/flake.lock") || exit 2; nix flake lock "$1" || exit 2; b=$(sha256sum "$1/flake.lock") || exit 2; echo "before: $a"; echo "after:  $b"; [ "$a" = "$b" ] && { echo "PASS: unchanged"; exit 0; }; echo "FAIL: nix flake lock rewrote the lock"; exit 1' _ "$R"
```
Expected: PASS: unchanged.

- [ ] **Step 6: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add flake.nix flake.lock
git -C "$R" diff --cached --stat
git -C "$R" commit -F - <<'EOF'
feat(flake): pin claude-code and the plugin sources as inputs

claude-code (sadjow/claude-code-nix, nixpkgs follows) at 1d5632bc, the revision the system uses today;
superpowers at 8ea39819, claude-plugins-official at d53f6ca4 and huggingface/skills at 73246ad6, the
revisions the plugin cache copies equal (design, fact 4). Locked with --override-input, so flake.nix
stays unpinned and `nix flake update <name>` moves one input.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 7: Control: `nix flake update` moves one input and only that one (in a throwaway clone)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
git clone -q "$R" "$M/work/update-control"
nix flake update superpowers --flake "$M/work/update-control"
"$R/scripts/run-check.sh" "$L" "control: nix flake update superpowers moves superpowers" --expect 1 --expect-text "WRONG: superpowers is locked at" -- "$R/scripts/check-lock-pins.sh" "$M/work/update-control/flake.lock" --rev superpowers=8ea39819eed74fe2a0338e71789f06b30e953041
"$R/scripts/run-check.sh" "$L" "control: and leaves the three others" -- "$R/scripts/check-lock-pins.sh" "$M/work/update-control/flake.lock" --rev claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011 --rev claude-plugins-official=d53f6ca4cdb000c671dfdc1c181b021e97c25505 --rev huggingface-skills=73246ad6dc1a2e7a7f428cefd0e11296d0fff7e3
rm -rf "$M/work/update-control"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. The first FAIL shows superpowers at a newer revision, `522986da…` on 2026-12-13.
2. The second: PASS.
3. The real repository is clean.

---

### Task 7: The ralph-loop patch, test first (open point 3)

**Files:**
- Create: `scripts/test-ralph-loop-patch.sh`
- Create: `scripts/test-ralph-loop-patch.nix`
- Create: `claude-code/ralph-loop.nix`

- [ ] **Step 1: Write `scripts/test-ralph-loop-patch.nix`**

```nix
# The test set of scripts/test-ralph-loop-patch.sh. `real` is ralph-loop patched from the locked upstream; each
# `plant-*` is that upstream with one defect planted, which claude-code/ralph-loop.nix must refuse to build.
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${builtins.currentSystem};
  upstream = "${dothome.inputs.claude-plugins-official}/plugins/ralph-loop";
  patch = src: pkgs.callPackage (/. + "${repo}/claude-code/ralph-loop.nix") { inherit src; };
  # upstream, with line 1 of SCRIPT replaced by FIRSTLINE
  withFirstLine = name: script: firstLine: pkgs.runCommand "ralph-loop-plant-${name}" { } ''
    cp -r ${upstream} $out
    chmod -R u+w $out
    { printf '%s\n' ${pkgs.lib.escapeShellArg firstLine}; tail -n +2 ${upstream}/${script}; } > $out/${script}
  '';
  # upstream, without SCRIPT
  without = name: script: pkgs.runCommand "ralph-loop-plant-${name}" { } ''
    cp -r ${upstream} $out
    chmod -R u+w $out
    rm $out/${script}
  '';
in
{
  inherit upstream;
  real = patch upstream;
  plant-stop-hook-env = patch (withFirstLine "stop-hook-env" "hooks/stop-hook.sh" "#!/usr/bin/env bash");
  plant-setup-sh = patch (withFirstLine "setup-sh" "scripts/setup-ralph-loop.sh" "#!/bin/sh");
  plant-stop-hook-crlf = patch (withFirstLine "stop-hook-crlf" "hooks/stop-hook.sh" "#!/bin/bash\r");
  plant-setup-missing = patch (without "setup-missing" "scripts/setup-ralph-loop.sh");
}
```

- [ ] **Step 2: Write `scripts/test-ralph-loop-patch.sh`**

```bash
#!/usr/bin/env bash
# Test claude-code/ralph-loop.nix: it rewrites line 1 of ralph-loop's two scripts to #!/usr/bin/env bash, changes
# nothing else, and refuses to build when a line 1 is not exactly #!/bin/bash or a script is missing.
# It builds small derivations: run it through heavy-job (--uses cpu).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-ralph-loop-patch.sh (no argument)"
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
impl="$REPO_ROOT/claude-code/ralph-loop.nix"
[ -f "$impl" ] || fail "$impl does not exist"
make_workdir
set_expr="(import $REPO_ROOT/scripts/test-ralph-loop-patch.nix { repo = \"$REPO_ROOT\"; })"
for a in real plant-stop-hook-env plant-setup-sh plant-stop-hook-crlf plant-setup-missing; do
  nix eval --impure --raw --expr "$set_expr.$a.drvPath" >/dev/null 2>"$WORK/eval.log" \
    || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set does not evaluate ($a)"; }
done
upstream=$(nix eval --impure --raw --expr "$set_expr.upstream" 2>"$WORK/eval.log") \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "cannot evaluate the upstream path"; }
build() { nix build --impure --no-link --print-out-paths --expr "$set_expr.$1" >"$WORK/$1.out" 2>"$WORK/$1.log"; }
problems=0
if build real; then
  status=0
  "$REPO_ROOT/scripts/compare-plugins.sh" tree "$(cat "$WORK/real.out")" "$upstream" \
    --patched hooks/stop-hook.sh "$upstream/hooks/stop-hook.sh" \
    --patched scripts/setup-ralph-loop.sh "$upstream/scripts/setup-ralph-loop.sh" || status=$?
  case $status in
    0) echo "ok: real builds, and differs from upstream only by line 1 of the two scripts" ;;
    1) echo "WRONG: real differs from upstream beyond line 1 of the two scripts"; problems=$((problems + 1)) ;;
    *) could_not_run "compare-plugins.sh could not compare real with upstream" ;;
  esac
else
  echo "WRONG: real does not build; last lines:"
  tail -n 20 "$WORK/real.log" | sed 's/^/    /'
  problems=$((problems + 1))
fi
refused() {  # ATTRIBUTE GUARD_MESSAGE
  if build "$1"; then
    echo "WRONG: $1 built; the patch did not refuse it"
    problems=$((problems + 1))
  elif grep -qF -- "$2" "$WORK/$1.log"; then
    echo "ok: $1 refused: $2"
  else
    echo "WRONG: $1 failed without the guard's message ($2); last lines:"
    tail -n 20 "$WORK/$1.log" | sed 's/^/    /'
    problems=$((problems + 1))
  fi
}
refused plant-stop-hook-env "ralph-loop: line 1 of hooks/stop-hook.sh is not exactly #!/bin/bash"
refused plant-setup-sh "ralph-loop: line 1 of scripts/setup-ralph-loop.sh is not exactly #!/bin/bash"
refused plant-stop-hook-crlf "ralph-loop: line 1 of hooks/stop-hook.sh is not exactly #!/bin/bash"
refused plant-setup-missing "ralph-loop: scripts/setup-ralph-loop.sh is missing"
if [ "$problems" -eq 0 ]; then pass "the ralph-loop patch rewrites exactly line 1 and refuses the 4 planted defects"; fi
fail "$problems problem(s) with the ralph-loop patch"
```

- [ ] **Step 3: Red run (the derivation does not exist; nothing is built, so no lock is needed)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/test-ralph-loop-patch.sh"; chmod 644 "$R/scripts/test-ralph-loop-patch.nix"
"$R/scripts/run-check.sh" "$L" "red: the ralph-loop patch does not exist" --expect 1 --expect-text "/home/francois/Devel/nix/dothome/claude-code/ralph-loop.nix does not exist" -- "$R/scripts/test-ralph-loop-patch.sh"
```
Expected: `FAIL: …/claude-code/ralph-loop.nix does not exist`, then `as expected`.

- [ ] **Step 4: Commit the test**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/test-ralph-loop-patch.sh scripts/test-ralph-loop-patch.nix
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
test(claude-code): the ralph-loop patch test, before the patch

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 5: Write `claude-code/ralph-loop.nix`**

```nix
# ralph-loop runs its two scripts by their path, and both start with #!/bin/bash, which NixOS does not have (/bin holds
# only sh). This copy rewrites line 1 of each to #!/usr/bin/env bash and changes nothing else. It refuses to build when
# a script is missing or its line 1 is anything but exactly #!/bin/bash, so an upstream change cannot leave a script
# silently unpatched. Tested by scripts/test-ralph-loop-patch.sh.
{ runCommand, src }:
runCommand "claude-plugin-ralph-loop" { } ''
  cp -r ${src} $out
  chmod -R u+w $out
  for script in hooks/stop-hook.sh scripts/setup-ralph-loop.sh; do
    if [ ! -f "$out/$script" ]; then
      echo "ralph-loop: $script is missing from ${src}" >&2
      exit 1
    fi
    first=$(head -n 1 "$out/$script")
    if [ "$first" != '#!/bin/bash' ]; then
      # %q prints the line escaped: a raw carriage return in it would make nix's build log drop this message.
      printf 'ralph-loop: line 1 of %s is not exactly #!/bin/bash (it is: %q)\n' "$script" "$first" >&2
      exit 1
    fi
    sed -i '1s|.*|#!/usr/bin/env bash|' "$out/$script"
  done
''
```

- [ ] **Step 6: Green (heavy, small builds, background)**

The test reads `claude-code/ralph-loop.nix` by its path, and dothome's lock through `getFlake` with no `?rev=`, from the working tree, so it runs before the derivation is committed (step 7).
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: ralph-loop patch test (five small builds)" --eta 5 --uses cpu -- "$R/scripts/run-check.sh" "$L" "Task 7: the ralph-loop patch test" -- "$R/scripts/test-ralph-loop-patch.sh"
```
Expected: one `ok: real builds…` line, four `ok: … refused: …` lines, and PASS.

- [ ] **Step 7: Commit the derivation**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add claude-code/ralph-loop.nix
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
feat(claude-code): ralph-loop with #!/usr/bin/env bash on its two scripts

Refuses to build when a line 1 is not exactly #!/bin/bash, so an upstream change cannot leave a script
unpatched (design, decision 8).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 8: Mutation: with the guard TEMPORARILY disabled, the test must go red**

This is a planted defect, not a fix. The production file must come back byte-identical to the commit; the script restores it in its EXIT trap. Write `$M/work/mutate-ralph-guard.sh`:
```bash
#!/usr/bin/env bash
# TEMPORARY mutation: disables the line-1 guard of claude-code/ralph-loop.nix, runs the test (it must FAIL), and
# restores the committed file whatever happens. The production file must come back byte-identical to the commit.
set -euo pipefail
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
f="$R/claude-code/ralph-loop.nix"
bak="$M/work/ralph-loop.nix.committed"
cp "$f" "$bak"
trap 'cp "$bak" "$f"; if git -C "$R" diff --quiet -- claude-code/ralph-loop.nix; then echo "restored: claude-code/ralph-loop.nix equals the commit"; else echo "RESTORE FAILED: claude-code/ralph-loop.nix differs from the commit" >&2; fi' EXIT
old="    if [ \"\$first\" != '#!/bin/bash' ]; then"
new="    if false; then # TEMPORARY mutation"
awk -v old="$old" -v new="$new" '$0 == old { print new; n++; next } { print } END { exit (n == 1 ? 0 : 3) }' "$bak" >"$M/work/ralph-loop.nix.mutated"
cp "$M/work/ralph-loop.nix.mutated" "$f"
echo "planted lines: $(grep -c 'TEMPORARY mutation' "$f")"
"$R/scripts/run-check.sh" "$M/phase-1.log" "mutation: the ralph-loop test with the line-1 guard TEMPORARILY disabled" --expect 1 --expect-text "WRONG: plant-stop-hook-env built; the patch did not refuse it" -- "$R/scripts/test-ralph-loop-patch.sh"
```
Run it:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/mutate-ralph-guard.sh"
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: ralph-loop patch mutation test" --eta 5 --uses cpu -- "$M/work/mutate-ralph-guard.sh"
git -C /home/francois/Devel/nix/dothome status --porcelain; echo "porcelain-end"
```
Expected:
1. `planted lines: 1`.
2. The test fails:
   - `WRONG: plant-stop-hook-env built`;
   - `WRONG: plant-setup-sh built`;
   - `WRONG: plant-stop-hook-crlf built`;
   - `ok: plant-setup-missing refused` (the missing-file guard is still there).
3. `as expected`, then `restored: claude-code/ralph-loop.nix equals the commit`.
4. A clean tree.

If the mutation run reports PASS, the test cannot see the defect: stop.

---

### Task 7b: The line-1 patch for plugin-dev and huggingface-skills, and decision 8's check on every plugin, test first (spec item 1)

Added on 2026-12-15 for the user's amendment of decision 8 (spec `d1ff7ba`: decision 8, fact 17, step 1's design and item 2). Task 7's code and test are committed (`7205d98`, `86260ff`) and its text is left as it is; this task changes that code in new commits.

The implementer owns the code. This task gives what is decided, the behaviour, the files and the checks, and has no draft. Each red run is recorded in `$L` before its code exists.

**Files:**
- Modify: `scripts/compare-plugins.sh`: a patched file keeps its upstream executable bit (step 1).
- Create: `scripts/test-plugin-patch.sh` and `scripts/test-plugin-patch.nix`, the test of the three patched copies. They take over Task 7's test: `scripts/test-ralph-loop-patch.sh` and `scripts/test-ralph-loop-patch.nix` are deleted in the same commit.
- Modify: `claude-code/ralph-loop.nix`. Create the Nix file or files that patch plugin-dev and huggingface-skills: one shared mechanism, or one per plugin, as the implementer chooses.
- Create: `scripts/test-plugin-programs.sh` and `scripts/test-plugin-programs.nix`, the test of decision 8's check.
- Create: `claude-code/check-plugin-programs.sh`, decision 8's check, and the Nix file that runs it in a build, named by the implementer.

**What is decided:**
- The method stays as Task 7 made it (the user, 2026-12-15): a builder with no fixup phase (`runCommand`) copies the upstream folder and rewrites line 1 of each listed file, guarded. Never `patchShebangs`, nor anything else that rewrites a line to a store path.
- The listed files are exactly the 13 of spec fact 17:
  - ralph-loop: `hooks/stop-hook.sh` and `scripts/setup-ralph-loop.sh`;
  - plugin-dev, under `skills/`: `agent-development/scripts/validate-agent.sh`; `hook-development/examples/load-context.sh`, `hook-development/examples/validate-bash.sh`, `hook-development/examples/validate-write.sh`, `hook-development/scripts/hook-linter.sh`, `hook-development/scripts/test-hook.sh` and `hook-development/scripts/validate-hook-schema.sh`; `plugin-settings/examples/read-settings-hook.sh`, `plugin-settings/scripts/parse-frontmatter.sh` and `plugin-settings/scripts/validate-settings.sh`;
  - huggingface-skills: `skills/hugging-face-tool-builder/references/find_models_by_paper.sh`, which is not executable.
- `claude-code/check-plugin-programs.sh` keeps this name and the usage `check-plugin-programs.sh NAME DIR`: phase 2 runs it alone on the new revisions before it builds them.
- A manifest (`.claude-plugin/plugin.json`) with a `commands`, `agents` or `skills` key fails the check: these keys add folders the check does not read (the user's decision of 2026-12-15, on the plan review's a1). Its line says plainly that the check does not handle this yet, that it is not a defect of the plugin, and that the check must be extended. The user's reason: "if we someday add a plugin which uses this feature, we will know that we will have to handle this." Every other case the check does not read (rule 4, and an MCP shape that rule 2 does not read) gets the same kind of line: it still fails the build, and its line is never worded as a break of decision 8.
- The user's two decisions of 2026-12-15, in the user's words "I agree with you. It's safer.":
  - Known lists instead of enumerated features (Q1): the check knows the keys of the manifest, of an MCP server and of the hooks (a hooks file's top level, the event names, a matcher, a hook and its `type`), taken from Claude Code 2.1.337's schemas (rule 5), and any other key is a case not handled. The cases that rule 4 names keep their own lines, with their own reasons. A plugin's own files and folders are not listed: they vary too much, and rule 4 names the root entries the check knows.
  - Which cases are breaks (Q2): a first word that holds a `/`, other than `/usr/bin/env` and `${CLAUDE_PLUGIN_ROOT}/…`, and a `${CLAUDE_PLUGIN_ROOT}/…` file that does not exist stay breaks of decision 8. A first word that holds a `$` or a `=`, and a named file whose sha256 changed, are cases not handled, because the check cannot judge them (rules 2 and 3). A word that starts with `${CLAUDE_PLUGIN_ROOT}/` and whose rest holds a `$`, a `=` or a `..` segment is a case not handled too, for the same reason (the plan review's A1, 2026-12-15).
- The check's known limits (the user's decision of 2026-12-15, on the plan review's A2, in the user's words "Yes, record them as [known] limits for now, but when we will want to add a new plugin, we will have to handle this first."): the check reads one program per command text, so it does not see, among others, a later command, the later lines of a ```` ```! ```` block, the program after a wrapper, or a `#!/usr/bin/env` program word that holds a `/` (its behaviour, "Known limits", lists them all). None of the 14 hides a program that holds a `/` in these ways, at phase 1's revisions or at fact 1's heads (the plan review's census of 2026-12-15); the 14 do have 5 command texts with later commands, all programs run by name (`grep`, `echo`), in plugin-dev's `skills/command-development/SKILL.md`. The rule of the work: before any plugin beyond these 14 is added, the check is first extended to handle these cases. The check's header comment states it (its behaviour), and so does a comment beside the module's plugin list (Task 8). Phase 3 adds serena, a plugin beyond the 14, so phase 3 starts by extending the check.
- No file under `claude-code/` reads a file under `scripts/`: the undo keeps the script commits because no build reads `scripts/` ("Undo, by stage"). So `claude-code/check-plugin-programs.sh` does not source `scripts/lib/common.sh`, and prints its own outcome lines. The new scripts under `scripts/` source it with the source line that the `source-lint` case of `test-check-tools.sh` checks.
- Each test reads dothome's lock from the working tree (`getFlake` with no `?rev=`), as Task 7's test does, so that phase 2 runs it again on a new lock. Each builds through the same Nix functions that Task 8's module calls, never through a copy of them.

**Behaviour of the patched copies** (spec step 1, item 1):
- For each listed file of a copy:
  - if it is missing, the build fails with `NAME: RELPATH is missing from SRC`;
  - if its line 1 is not exactly `#!/bin/bash` (a carriage return at its end included), the build fails with `NAME: line 1 of RELPATH is not exactly #!/bin/bash (it is: …)`, the line printed escaped as at `86260ff`;
  - otherwise its line 1 becomes `#!/usr/bin/env bash`.
- Nothing else changes: no other byte, and no mode. huggingface-skills' file stays not executable.
- ralph-loop's messages keep their form of `86260ff`, which Task 7's plants check.
- The derivation of each copy is named `claude-plugin-NAME`, as ralph-loop's is.
- The comment of `claude-code/ralph-loop.nix` (lines 3-5 at `86260ff`), and any comment like it, says what the guard does: an upstream change cannot leave a listed file silently unpatched, while a new file that breaks decision 8 is caught by decision 8's check, not by this guard. Its line 5, `Tested by scripts/test-ralph-loop-patch.sh.`, names the test that step 3 deletes: it names `scripts/test-plugin-patch.sh` instead. This is the quality review's Minor on `86260ff:claude-code/ralph-loop.nix:3-4`, with line 5 added.

**Behaviour of decision 8's check** (spec decision 8 and step 1, item 2):
- `claude-code/check-plugin-programs.sh NAME DIR` reads the plugin folder DIR, following symbolic links as Claude Code does: a home-manager plugin folder holds links. It is a bash script, `#!/usr/bin/env bash`, that needs only bash, coreutils, grep, sed, awk and jq on `PATH`. Alone, it runs as `nix shell --inputs-from /home/francois/Devel/nix/dothome nixpkgs#jq --command /home/francois/Devel/nix/dothome/claude-code/check-plugin-programs.sh NAME DIR`.
- Outcomes, with a last line that starts with `PASS:`, `FAIL:` or `COULD NOT RUN:`, as the scripts' do:
  - exit 0, with what it read, counted: the files with a `#!` line, the hook commands, the MCP servers (each one read, with a `command` or not) and the markdown commands;
  - exit 1, with one line per finding, for every finding and not only the first, of two kinds that never mix:
    - a break of decision 8 (rules 1 to 3): `NAME: WHERE: WHAT`, WHERE being the file (and the manifest key, when the break is in the manifest), WHAT the line or the first word found;
    - a case the check does not read or cannot judge (rules 4 and 5, a first word of rule 2 that holds a `$` or a `=`, or that starts with `${CLAUDE_PLUGIN_ROOT}/` and holds a `..` segment, and a named file of rule 3 that changed): `NAME: WHERE: not handled by this check yet (WHY); not a defect of the plugin; claude-code/check-plugin-programs.sh must be extended to read it`, WHERE being the file, and the key when there is one, and WHY what the check does not read. For example: `NAME: .claude-plugin/plugin.json: commands: not handled by this check yet (it does not read the folders a manifest adds); not a defect of the plugin; claude-code/check-plugin-programs.sh must be extended to read them`. The exact form is the implementer's; the texts `not handled by this check yet`, `not a defect of the plugin` and `claude-code/check-plugin-programs.sh` are in each such line, and none of them in a break line.
    - the last line counts both kinds: `FAIL: B break(s) of decision 8, N case(s) not handled by this check yet`;
  - exit 2 when it cannot read DIR or a file it must read: a JSON file it cannot parse is a 2, never a pass.
- The rules, as decision 8 states them:
  1. Every file whose line 1 starts with `#!` has `#!/usr/bin/env `, then a program. Every file is read, at any depth, executable or not.
  2. Every command that a plugin has Claude Code run starts with a program name, `/usr/bin/env`, or `${CLAUDE_PLUGIN_ROOT}/…`, quotes aside. Its first word is read in this order: `/usr/bin/env` passes this rule, and so does a word that starts with `${CLAUDE_PLUGIN_ROOT}/` and whose rest holds no `$`, no `=` and no `..` segment (a part between two `/`, or after the last one, that is `..`), which goes to rule 3; any other word that holds a `$` or a `=`, whether it holds a `/` or not, and a word that starts with `${CLAUDE_PLUGIN_ROOT}/` and holds a `..` segment, is a case not handled, since the check cannot judge what it starts: as in `FOO=1 python3 x.py`, `"$CLAUDE_PLUGIN_ROOT/hooks/x.sh"` written without braces, and `"${CLAUDE_PLUGIN_ROOT}/hooks/${H}.sh"` (the user's decision of 2026-12-15, Q2), or `"${CLAUDE_PLUGIN_ROOT}/../x.sh"`, whose file the check would read beside the folder it builds and not beside the folder Claude Code runs it from (the plan review's A1, 2026-12-15); any other word that holds a `/` is a break; any other word is a program name. Read on 2026-12-15, no command of the 14, at phase 1's revisions or at fact 1's heads, has a first word that starts with `${CLAUDE_PLUGIN_ROOT}/` and whose rest holds a `$`, a `=` or a `..` segment: of the words that start so in their `.json` and `.md` files, seven at each, all in plugin-dev's `skills/command-development/`, hold a `$1`, and each is a file reference after `@` (six) or an argument of `test` (one), never a command's first word. The commands are:
     - the `command` of each hook in `hooks/hooks.json`, in a hooks file that the manifest (`.claude-plugin/plugin.json`) names in `hooks`, and in an inline `hooks` object of the manifest. The manifest's `hooks` is read when it is a string, the path of a hooks file relative to the plugin's root, or an object, the hooks themselves with the event names as its keys, the shape of a hooks file's `hooks` (Claude Code 2.1.337's manifest schema). That schema also accepts an array of these, which its loader reads as `[manifest.hooks ?? []].flat()`, a shape the check does not read: a manifest `hooks` that is an array, whatever it holds, or that is not a string, an object or an array, is a case not handled, with rule 4's kind of line (the plan review of 2026-12-15). A hooks file that the manifest names and that does not exist is a 2, a file it must read;
     - the `command` of each MCP server in `.mcp.json` and in the manifest's `mcpServers`. `.mcp.json` is read in both of its shapes: the servers at its top level, the shape that plugin-dev's `skills/mcp-integration/SKILL.md` recommends (lines 24-38 at `d53f6ca4`) and that 13 of the 14 `.mcp.json` files of `claude-plugins-official` have at that revision; or one `mcpServers` key holding the servers, huggingface-skills' shape. The manifest's `mcpServers` is read when it is an object of servers, or a string, the path of a file in one of those two shapes, relative to the plugin's root (plugin-dev's `skills/plugin-structure/references/manifest-reference.md`, lines 298-313). A path that names the root's `.mcp.json`, such as `"./.mcp.json"` on that page (line 308), is that file, read once: its servers are not counted twice. Claude Code 2.1.337 also accepts two shapes that the check does not read, as its binary shows: an array of such entries (its loader reads `[".mcp.json", ...[manifest.mcpServers ?? []].flat()]`), and an MCPB file, a string ending `.mcpb` or `.dxt`, a path or a URL. Any shape not read is a case not handled, with rule 4's kind of line: a top level that is not an object; an `mcpServers` key that is not an object, or that has other keys beside it; a server that is not an object; a `command` that is not a string; a manifest `mcpServers` that is an array, whatever it holds; a manifest `mcpServers` string that ends `.mcpb` or `.dxt`, or that starts `http://` or `https://`, told before any file is looked for, so that it never gives a 2; a manifest `mcpServers` that is not an object, an array or a string. Any other string names a file: a file that the manifest names and that does not exist is a 2, a file it must read. Every server read is counted. In Claude Code 2.1.337's server schemas a server starts a program in two ways: by its `command` (a `stdio` server), which this rule checks; and by its `headersHelper` (an `sse`, `http`, `streamable-http` or `ws` server), a command whose literal text reaches the shell to print the server's HTTP headers, which the check does not read: a `headersHelper` key on any server is a case not handled (rule 4). A server with neither, such as huggingface-skills' one server (a `url`), starts no program, so nothing more is checked in it but its keys (rule 5);
     - each ``!`…` ``, and the first line of each ```` ```! ```` block, in every `.md` under `commands/` and in every `SKILL.md`.

     Files for other tools are not read: superpowers' `hooks/hooks-cursor.json`, `.cursor-plugin/` and `gemini-extension.json`.
  3. When a command's first word is `${CLAUDE_PLUGIN_ROOT}/RELPATH`, RELPATH holding no `$`, no `=` and no `..` segment (rule 2), that file exists and has a `#!/usr/bin/env` line 1, or it is a named file. A file that does not exist, or that has another line 1 and is not named, is a break. The only named file is superpowers' `hooks/run-hook.cmd`, pinned by its sha256, `d3d9c6199678dab2858e60509dde5e7414f13c2a2b5e48a38b1d368b6e1d6abb` (read at `8ea39819` on 2026-12-15). Its body is not parsed, so another sha256 is a case not handled, not a break (the user's decision of 2026-12-15, Q2): its line says that the pinned file changed, that this check does not read its body, and that it must be reviewed.
  4. Not handled, fail closed: the check does not read these, so each one fails the check with a `not handled by this check yet` line, whatever it holds, and never with a break line: `.lsp.json` at the plugin's root; the manifest's `lspServers`; `monitors/monitors.json` at the plugin's root; the manifest's `monitors` or `experimental.monitors`; a file under the `workflows/` folder at the plugin's root; the manifest's `workflows`; the manifest's `commands`, `agents` or `skills` key, each of which adds folders the check does not read (the user's decision of 2026-12-15); a `hooks`, `mcpServers` or `shell` key in the front matter of a `SKILL.md`, of an `.md` under `agents/`, or of an `.md` under `commands/`; a `settings.json` at the plugin's root, its line giving `subagentStatusLine` as the reason: Claude Code 2.1.337 reads a plugin's own `settings.json`, where `subagentStatusLine` (`{"type": "command", "command": …}`) is a command it runs (its binary keeps `agent` and `subagentStatusLine` in one list beside the plugin messages, and its message on `subagentStatusLine` says "they are set only for the command a plugin's own settings.json supplies"); a `headersHelper` key on any MCP server that rule 2 reads; a `plugin.json` at the plugin's root, whatever it holds: Claude Code 2.1.337 looks for a manifest at `.claude-plugin/plugin.json`, then at `plugin.json` (one of its loaders reads `[".claude-plugin/plugin.json", "plugin.json"]` in that order, and its list of the files that hold a plugin's hooks names both), and the check reads only the first. The last three follow the user's rule that what the check does not read fails, worded as not handled (the plan reviews of 2026-12-15). The five paths are meant at the plugin's root only: a `workflows/` folder elsewhere, such as huggingface-skills' `.github/workflows/`, is not one of them, nor is a `settings.json` or a `plugin.json` elsewhere. Read on 2026-12-15, none of the 14 plugins, at phase 1's revisions or at fact 1's heads, has a `settings.json`, a `plugin.json` at its root, a manifest `hooks` or `mcpServers`, or a `headersHelper` on a server (plugin-dev names it only in a markdown page, `skills/mcp-integration/references/authentication.md`).
  5. Known keys, fail closed (the user's decision of 2026-12-15, Q1): the check knows the keys of the manifest, of an MCP server and of the hooks, and any other key there is a case not handled, one line per key, naming it. The lists come from Claude Code 2.1.337's schemas, read in its binary on 2026-12-15, and hold only keys that start no program or that the check reads. The keys that rule 4 names keep their own lines and reasons. A plugin's own files and folders are not listed: they vary too much, and rule 4 names the root entries the check knows.
     - The manifest (the manifest schema's key map, and the keys of its metadata part): `$schema`, `name`, `displayName`, `version`, `description`, `author`, `homepage`, `repository`, `license`, `keywords`, `defaultEnabled`, `metadata` (free-form, "not read by Claude Code"), `engines` and `network` ("shown only"); and `hooks` and `mcpServers`, in the shapes rule 2 reads. Left out, so not handled: `dependencies` and `optionalDependencies` (they enable other plugins, which the check never reads); `outputStyles` and `themes` (files the check does not read); `channels` and `userConfig` (values the user gives, put into the servers' `env` and into commands after the check has read them); `settings` (settings merged into the user's while the plugin is enabled, `subagentStatusLine` among them); `types` (the type file of a hooks module); `binaries` (files fetched into `bin/` at install time); and `experimental`, read one level down: its `monitors` keeps rule 4's line, and any other key in it is a key not known.
     - An MCP server (the `stdio`, `sse`, `http` and `ws` server schemas, and the `network` key that the manifest schema adds): `type`, `command`, `args`, `url`, `headers`, `oauth`, `timeout`, `request_timeout_ms`, `tools`, `alwaysLoad`, `displayName`, `bareElicitationCapability`, `discoveryCache`, `role`, `toolPermissions`, `orgMaxPermission` and `network`. `headersHelper` keeps rule 4's line. Left out: `env`, the server's environment, `PATH` among it, which decides what a program name starts (Claude Code 2.1.337 itself counts `command`, `args`, `env` and `headersHelper` as the keys that name a program to run, when it refuses them in managed settings); and the keys that only the IDE, SDK and claude.ai proxy servers have, which a plugin does not declare.
     - The hooks. A hooks file's top level: `$schema`, `description` and `hooks`; left out: `modules`, a JavaScript hooks module that Claude Code loads, and `surface`. The event names, the 35 of the binary's list: `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `PostToolBatch`, `Notification`, `UserPromptSubmit`, `UserPromptExpansion`, `SessionStart`, `SessionEnd`, `Stop`, `StopFailure`, `Interrupt`, `SubagentStart`, `SubagentStop`, `PreCompact`, `PostCompact`, `PreModelSwitch`, `PostModelSwitch`, `PermissionRequest`, `PermissionDenied`, `Setup`, `TeammateIdle`, `TaskCreated`, `TaskCompleted`, `Elicitation`, `ElicitationResult`, `ConfigChange`, `WorktreeCreate`, `WorktreeRemove`, `InstructionsLoaded`, `CwdChanged`, `FileChanged`, `DirectoryAdded`, `MessageDisplay` and `PreSkillShellCommand`. A matcher: `matcher` and `hooks`. A hook: its `type` is `command`, `prompt`, `agent`, `http` or `mcp_tool`, any other type being a case not handled, and its keys are those of that type's schema. `command`: `type`, `command`, `if`, `timeout`, `onFailure`, `statusMessage`, `once`, `async`, `asyncRewake`, `holdsTools`, `rewakeMessage`, `rewakeSummary` and `cloud`; left out: `args` (with it, `command` runs without a shell, the whole string as one program name, which the first-word reading of rule 2 does not see) and `shell` (it picks the shell, `powershell` among them). `prompt`: `type`, `prompt`, `if`, `timeout`, `model`, `continueOnBlock`, `statusMessage` and `once`. `agent`: `type`, `prompt`, `if`, `timeout`, `model`, `statusMessage` and `once`. `http`: `type`, `url`, `if`, `timeout`, `onFailure`, `headers`, `allowedEnvVars`, `statusMessage`, `once` and `cloud`. `mcp_tool`: `type`, `server`, `tool`, `input`, `if`, `timeout`, `onFailure`, `statusMessage` and `once`.
     - Read on 2026-12-15, with a positive control (a planted folder with a key not known at each level, every one named): every key that the 14 plugins use at phase 1's revisions is in these lists. Their manifests use `name`, `version`, `description`, `author`, `homepage`, `repository`, `license` and `keywords`; their one MCP server `url`; their hooks files `description` and `hooks`, five events (`PreToolUse`, `PostToolUse`, `SessionStart`, `Stop` and `UserPromptSubmit`), matchers with `matcher` and `hooks`, and `command` hooks with `type`, `command`, `timeout` and `async`. At fact 1's heads, superpowers' SessionStart hook also has `shell` and `powershell`: two cases not handled, which phase 2 reports (its fact 5).
- Not breaks: a store path inside a script, a program run by its name, and examples or mentions in markdown outside ``!`…` `` and ```` ```! ````.
- Known limits, recorded as such (the user's decision of 2026-12-15, on the plan review's A2): the check reads one program per command text, its first word, so it does not see:
  - a later command, after `&&`, `||`, `|`, `;`, a lone `&` or a line break, or inside `$(…)`, `<(…)`, `>(…)` or backticks, such as `true && /bin/sh -c x`;
  - the later lines of a ```` ```! ```` block, such as a second line `/bin/sh -c x`: Claude Code 2.1.337 runs the whole block (its pattern is ```` ```!\s*\n?([\s\S]*?)\n?``` ````, so the text may also start on the fence line, right after ```` ```! ````), while the check reads its first line;
  - a command in a group or after a negation, such as `( /bin/sh -c x )`, `{ /bin/sh; }` or `! /bin/sh`: its first word, `(`, `{` or `!`, reads as a program run by its name;
  - the program run by `eval`, `source` or `.`, `builtin` or `coproc`, such as `eval /bin/sh -c x` or `coproc /bin/sh`: the first word reads as a program run by its name;
  - code given inline to an interpreter, such as `python3 -c …`, `node -e …` or `perl -e …`: the check reads the interpreter's name, not the program its code may start;
  - the program after a wrapper, such as `env`, `/usr/bin/env`, `exec`, `nohup`, `xargs`, `timeout`, `nice`, `command`, `sudo`, `doas`, `setsid`, `stdbuf`, `time`, or a shell given `-c`: `env /bin/sh`, `/usr/bin/env /bin/sh` or `bash -c '/bin/sh'`;
  - a `#!/usr/bin/env` line whose program word holds a `/`, such as `#!/usr/bin/env /bin/sh`.

  These pass the check: they are neither breaks nor cases not handled, and no plant tests them. `#!/usr/bin/env -S uv run`, line 1 of five huggingface-skills scripts at phase 1's revision and of eight at fact 1's heads, passes the check and must keep passing when the check is extended: its program word, after `-S`, is `uv`. The plan review's census of 2026-12-15 found that none of the 14 hides a program that holds a `/` in these ways, at phase 1's revisions or at fact 1's heads, and a second reading the same day agreed (its planted control, six cases of later commands, wrappers and `#!/usr/bin/env` lines, was named six times out of six); the plan review's next round, the same day, found none either in the kinds it added (the later lines of a ```` ```! ```` block, groups and negations, `eval`, `source`, `.`, `builtin` and `coproc`, and code given inline to an interpreter). The 14 do have 5 command texts with later commands, the same at both revisions, all programs run by name (`grep`, `echo`): `!` lines of plugin-dev's `skills/command-development/SKILL.md` (lines 811, 828, 848, 849 and 863) with `|`, `&&` or `||`. No command of the 14 starts with one of the wrappers above, with `(`, `{`, `!`, `eval`, `source`, `.`, `builtin` or `coproc`, or with an interpreter given inline code, and the only ```` ```! ```` block of the 14, at both revisions, is ralph-loop's `commands/ralph-loop.md`, line 12, which holds one line (read on 2026-12-15).
- The check's header comment states what it implements: the rules above, its known limits, and the rule of the work that no plugin beyond these 14 is added before the check is extended to handle them (the user's decision of 2026-12-15). The implementer words it.
- In a build: Task 8 gives `programs.claude-code.plugins` one derivation per plugin. It runs the check on exactly the tree it outputs, the tree home-manager links, and fails with the check's lines when the check does not pass. The build sandbox has no `/usr/bin/env`, so the build runs the script through `bash`, taken from the build's inputs, never by its path. It is named `claude-plugin-NAME`, and it keeps the `passthru` of the plugin derivation it checks: phase 2's `check-security-guidance.sh configured` reads both on security-guidance.

- [ ] **Step 1: `compare-plugins.sh`: a patched file keeps its upstream executable bit, test first**

Today a `--patched` file must be executable (`patched file not executable`). That refuses huggingface-skills' patched file, which is not executable upstream, and lets a patched file gain a bit its upstream file does not have. Spec item 2: "Each file's executable bit equals its upstream file's."

The plants, in `$M/work`, deleted at the end of the step:
- `hf-patched`: the upstream huggingface-skills folder, with its listed file patched as the copy will patch it: line 1 `#!/usr/bin/env bash`, the rest and the mode unchanged;
- `hf-exec-plant`: the same, with that file made executable;
- `ralph-noexec-plant`: the upstream ralph-loop, with `hooks/stop-hook.sh` patched the same way and its executable bit cleared.

Red runs, before the edit:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log; P=$R/scripts/compare-plugins.sh
HF=$(nix eval --raw --impure --expr "(builtins.getFlake \"git+file://$R\").inputs.huggingface-skills.outPath")
RL=$(nix eval --raw --impure --expr "(builtins.getFlake \"git+file://$R\").inputs.claude-plugins-official.outPath")/plugins/ralph-loop
f=skills/hugging-face-tool-builder/references/find_models_by_paper.sh
for d in hf-patched hf-exec-plant ralph-noexec-plant; do [ ! -e "$M/work/$d" ] || { echo "STOP: $M/work/$d exists"; exit 2; }; done
cp -r "$HF" "$M/work/hf-patched"; chmod -R u+w "$M/work/hf-patched"
{ echo '#!/usr/bin/env bash'; tail -n +2 "$HF/$f"; } >"$M/work/hf-patched/$f"
cp -r "$M/work/hf-patched" "$M/work/hf-exec-plant"; chmod 755 "$M/work/hf-exec-plant/$f"
cp -r "$RL" "$M/work/ralph-noexec-plant"; chmod -R u+w "$M/work/ralph-noexec-plant"
{ echo '#!/usr/bin/env bash'; tail -n +2 "$RL/hooks/stop-hook.sh"; } >"$M/work/ralph-noexec-plant/hooks/stop-hook.sh"; chmod 644 "$M/work/ralph-noexec-plant/hooks/stop-hook.sh"
ls -l "$M/work/hf-patched/$f" "$M/work/hf-exec-plant/$f" "$M/work/ralph-noexec-plant/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "red: a patched file not executable upstream is refused" --expect 1 --expect-text "patched file not executable: $f" -- "$P" tree "$M/work/hf-patched" "$HF" --patched "$f" "$HF/$f"
"$R/scripts/run-check.sh" "$L" "red: a patched file made executable is not seen" --expect 0 --expect-text "hf-exec-plant matches" -- "$P" tree "$M/work/hf-exec-plant" "$HF" --patched "$f" "$HF/$f"
```
Expected:
1. The three modes, in the listing's order: `-rwxr-xr-x` (`hf-exec-plant`), `-rw-r--r--` (`hf-patched`), `-rw-r--r--` (`ralph-noexec-plant`).
2. FAIL with one line, `patched file not executable: skills/hugging-face-tool-builder/references/find_models_by_paper.sh` (131 files compared), then `as expected`.
3. PASS `…/hf-exec-plant matches …` (131 files compared), then `as expected`: today's rule does not see it.

Measured on 2026-12-15 with the script as `996c211` left it, on copies in a scratch folder: these three outcomes.

Then the edit, by the implementer: for a `--patched` file, the executable bit of LINKED's copy must equal UPSTREAM_FILE's. A difference is the line `executable bit differs: RELPATH (linked X, upstream Y)`, in the form of the other files' line. The header comment says so.

Green, and the controls:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log; P=$R/scripts/compare-plugins.sh
HF=$(nix eval --raw --impure --expr "(builtins.getFlake \"git+file://$R\").inputs.huggingface-skills.outPath")
RL=$(nix eval --raw --impure --expr "(builtins.getFlake \"git+file://$R\").inputs.claude-plugins-official.outPath")/plugins/ralph-loop
f=skills/hugging-face-tool-builder/references/find_models_by_paper.sh
"$R/scripts/run-check.sh" "$L" "Task 7b: a patched file not executable upstream passes" -- "$P" tree "$M/work/hf-patched" "$HF" --patched "$f" "$HF/$f"
"$R/scripts/run-check.sh" "$L" "control: a patched file made executable is seen" --expect 1 --expect-text "executable bit differs: $f (linked yes, upstream no)" -- "$P" tree "$M/work/hf-exec-plant" "$HF" --patched "$f" "$HF/$f"
"$R/scripts/run-check.sh" "$L" "control: a patched file that lost its executable bit is seen" --expect 1 --expect-text "executable bit differs: hooks/stop-hook.sh (linked no, upstream yes)" -- "$P" tree "$M/work/ralph-noexec-plant" "$RL" --patched hooks/stop-hook.sh "$RL/hooks/stop-hook.sh"
chmod -R u+w "$M/work/hf-patched" "$M/work/hf-exec-plant" "$M/work/ralph-noexec-plant"; rm -rf "${M:?}/work/hf-patched" "${M:?}/work/hf-exec-plant" "${M:?}/work/ralph-noexec-plant"
```
Expected:
1. PASS `…/hf-patched matches …` (131 files compared).
2. FAIL with exactly one difference line, `executable bit differs: skills/hugging-face-tool-builder/references/find_models_by_paper.sh (linked yes, upstream no)`, then `as expected`.
3. FAIL with exactly one difference line, `executable bit differs: hooks/stop-hook.sh (linked no, upstream yes)`, then `as expected`.

Then the commit:
```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/compare-plugins.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
fix(scripts): compare-plugins, a patched file keeps its upstream executable bit

Spec item 2 (decision 8 for every plugin): each patched file's executable bit equals its upstream
file's. huggingface-skills' patched file is not executable upstream.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: no `mode change` line, and nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 2: The patch test, and its red run**

`scripts/test-plugin-patch.sh`, with no argument, and `scripts/test-plugin-patch.nix` test the three copies as Task 7's test tested ralph-loop:
- `real` of each copy builds, and `compare-plugins.sh tree REAL UPSTREAM`, with `--patched RELPATH UPSTREAM/RELPATH` for each of its listed files, passes: line 1 changed, nothing else, and each executable bit as upstream's.
- Each plant is checked to hold its defect before it is built (COULD NOT RUN otherwise), and is refused with the guard's own message, found in the build's log:
  - ralph-loop, Task 7's five: `hooks/stop-hook.sh` with `#!/usr/bin/env bash`; `scripts/setup-ralph-loop.sh` with `#!/bin/sh`; `hooks/stop-hook.sh` with `#!/bin/bash` and a carriage return; `scripts/setup-ralph-loop.sh` missing; `hooks/stop-hook.sh` missing;
  - plugin-dev: one listed file missing, one with `#!/bin/sh`, one with `#!/bin/bash` and a carriage return;
  - huggingface-skills: its file missing, with `#!/usr/bin/env bash`, and with `#!/bin/bash` and a carriage return.
- It ends with PASS, naming the 3 copies and the 11 plants refused, or with FAIL and one `WRONG:` line per problem.

Delete Task 7's test in the same commit as this one (step 3). Then the red run (heavy, small builds):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/test-plugin-patch.sh"; chmod 644 "$R/scripts/test-plugin-patch.nix"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: line-1 patch test, red" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "red: plugin-dev and huggingface-skills are not patched yet" --expect 1 --expect-text "TEXT" -- "$R/scripts/test-plugin-patch.sh"
```
Run the last command with Bash `run_in_background: true`. TEXT is fixed when the test is written, before this run, and the report gives it with the test: one of the test's own messages for what is missing before step 4, for example its `… does not exist` line for a file that step 4 writes, or its `WRONG:` line for a plugin-dev plant that builds. It is never a Nix evaluation error, and it is never taken from this run's output. Expected: FAIL with that message, then `as expected`. A red for another reason, a Nix evaluation error among them, is not this step's red: stop.

- [ ] **Step 3: Commit the patch test**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/test-plugin-patch.sh scripts/test-plugin-patch.nix
git -C "$R" rm -q scripts/test-ralph-loop-patch.sh scripts/test-ralph-loop-patch.nix
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
test(claude-code): the line-1 patch test for the three copies, before the patch

ralph-loop, plugin-dev and huggingface-skills (design, decision 8 and fact 17). It takes over
test-ralph-loop-patch and its five plants.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `create mode 100755 scripts/test-plugin-patch.sh`, `create mode 100644 scripts/test-plugin-patch.nix`, `delete mode 100755 scripts/test-ralph-loop-patch.sh` and `delete mode 100644 scripts/test-ralph-loop-patch.nix`; then nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 4: The patch, green, and its commit**

The implementer writes the patch of plugin-dev and huggingface-skills, changes `claude-code/ralph-loop.nix` as the behaviour above says (its comment at least), and runs the test green (heavy, small builds):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: line-1 patch test" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "Task 7b: the line-1 patch test" -- "$R/scripts/test-plugin-patch.sh"
```
Run it with Bash `run_in_background: true`. Expected: PASS, naming the 3 copies and the 11 plants refused, and `heavy-job: done, status 0`.

Then the commit. Stage the implementer's files by their paths, never `-A`:
```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add claude-code/ralph-loop.nix   # and the new Nix file or files of the patch, by their paths
git -C "$R" diff --cached --summary; git -C "$R" diff --cached --stat
git -C "$R" commit -F - <<'EOF'
feat(claude-code): the line-1 patch for plugin-dev and huggingface-skills

Line 1 of their 11 #!/bin/bash files of fact 17 becomes #!/usr/bin/env bash, as for ralph-loop's two.
Each copy refuses to build when a listed file is missing or its line 1 is not exactly #!/bin/bash, so an
upstream change cannot leave a listed file silently unpatched; a new file that breaks decision 8 is
caught by decision 8's check (design, decision 8).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: the stat names only files under `claude-code/`; then nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 5: Mutation: with every line-1 guard TEMPORARILY disabled, the patch test must go red**

This is a planted defect, not a fix: the production files must come back byte-identical to the commit. The implementer writes `$M/work/mutate-patch-guard.sh` on the model of Task 7, step 8: it copies each file it plants aside, restores it in its EXIT trap, checks with `git diff --quiet` that the restored files equal the commit, prints the count of planted lines, and runs the test through `run-check.sh` with `--expect 1` and the `WRONG:` text of one line-1 plant. Then:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/mutate-patch-guard.sh"
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: line-1 patch mutation test" --eta 10 --uses cpu -- "$M/work/mutate-patch-guard.sh"
```
Run it with Bash `run_in_background: true`, then `git -C /home/francois/Devel/nix/dothome status --porcelain; echo "porcelain-end"`.

Expected:
1. The count of planted lines: one per line-1 guard.
2. The test fails: `WRONG: … built` for the seven line-1 plants (ralph-loop 3, plugin-dev 2, huggingface-skills 2), and the four missing-file plants still refused.
3. `as expected`, then the restored message.
4. A clean tree.

If the mutation run reports PASS, the test cannot see the defect: stop.

- [ ] **Step 6: Decision 8's check test, and its red run**

`scripts/test-plugin-programs.sh`, with no argument, and `scripts/test-plugin-programs.nix`:
- When `claude-code/check-plugin-programs.sh` does not exist, the test fails at once, before any build, with `…/claude-code/check-plugin-programs.sh does not exist`.
- The 14 plugins as Task 8 declares them (the three patched copies, superpowers, and the 10 other Anthropic plugins as they are) each pass the check, in a build. huggingface-skills is among them as the control of two readings: its `.mcp.json` (one server, a `url`, under `mcpServers`) is read and counted, and its `.github/workflows/` is not a case: the test asserts that this folder holds at least one file (COULD NOT RUN otherwise), never how many (5 at phase 1's revision, 8 at fact 1's heads, where phase 2 runs this test again), and huggingface-skills' pass shows that none of them is a finding.
- Each plant fails its build, and the build's log names the plant (its file, or its manifest key) with the right kind of line. The test tells the kinds by one rule (the plan review's a7): a finding line is a line of the build's log that starts with `NAME: `, the plant's plugin name, once the prefix that Nix puts before a builder's lines is taken off; it is a not-handled line when it holds `not a defect of the plugin`, and a break line otherwise. The check's last line starts with `FAIL:`, so it is never a finding line, although it holds `not handled by this check yet`. For the plants of item 7, a not-handled line that names the plant and no break line; for the plants of items 1 to 6, a break line that names the plant and no not-handled line; for the last, one of each. Each plant is checked to hold what it plants before it is built (COULD NOT RUN otherwise). Each is a copy of one of the 14 with one planted change (two for the last). These hosts are fixed: the quoted hook in superpowers' `hooks/hooks.json`; the changed `hooks/run-hook.cmd` in superpowers, one line appended; the hook file without a `#!` line in explanatory-output-style: the plant sets its hook command to `${CLAUDE_PLUGIN_ROOT}/hooks-handlers/session-start.sh` (its form at phase 1's revision) and removes that file's line 1. Phase 2 runs this test again on the new revisions (its Task 9, step 3), where that hook is `bash "${CLAUDE_PLUGIN_ROOT}/hooks-handlers/session-start.sh"`, which runs no file by its path: so each plant writes its own defect, and never relies on the form upstream gives a file at phase 1's revision. The other hosts are the implementer's, with one rule: the files of the three line-1 plants, and the `#!/bin/sh` file of the plant with two refusals, are files that no command starts, so that rule 1 refuses them and rule 3 never does (step 9 relies on it). The plants (spec step 1, item 2):
  1. three files whose line 1 is `#!/bin/bash`, `#!/bin/sh` and `#!/usr/bin/python3`;
  2. in `hooks/hooks.json`, a hook command `/bin/sh -c x`, and one in the quoted form superpowers uses, `"/bin/sh" -c x`;
  3. the command `/bin/sh -c x` in the manifest's `hooks`, and in a hooks file that the manifest names;
  4. an MCP server command `/bin/sh` in `.mcp.json`, in each of its two shapes (the servers at its top level, and under its `mcpServers` key); one in the manifest's `mcpServers` object; and one in a file that the manifest's `mcpServers` names by its path;
  5. ``!`/bin/sh -c x` `` in an `.md` under `commands/`, and in a `SKILL.md`; a ```` ```! ```` block starting `/bin/sh`;
  6. a hook command that starts a plugin file with no `#!` line and not named;
  7. not handled, each refused with its `not handled by this check yet` line: an `.lsp.json` at the plugin's root; a manifest `lspServers`; a `monitors/monitors.json` at the root; a manifest `monitors`; a manifest `experimental.monitors`; a file under the root's `workflows/`; a manifest `workflows`; a manifest `commands`, a manifest `agents` and a manifest `skills`, one plant each; `hooks` in a skill's front matter; `mcpServers` and `shell` in an agent's; `hooks` in a command's; an `.mcp.json` whose `mcpServers` is a list; a `headersHelper` on an MCP server in `.mcp.json`, a server with a `url` and `"headersHelper": "/bin/sh -c x"`; a `settings.json` at the plugin's root holding `"subagentStatusLine": {"type": "command", "command": "/bin/sh -c x"}`, its line giving `subagentStatusLine` as the reason; a manifest `mcpServers` that is an array holding one server whose command is `/bin/sh`, with no break line for it; a manifest `mcpServers` naming an MCPB file, `"./server.mcpb"`, which does not exist: its line, and no COULD NOT RUN; a changed `hooks/run-hook.cmd`, its line saying that the pinned file changed (Q2); a hook command whose first word is `"$CLAUDE_PLUGIN_ROOT/hooks/x.sh"`, a `$` without braces in a word that also holds a `/` (Q2); a hook command whose first word is `"${CLAUDE_PLUGIN_ROOT}/hooks/${H}.sh"`, and one whose first word is `"${CLAUDE_PLUGIN_ROOT}/../x.sh"`, one plant each, each with no break line for it: a check that sent them to rule 3 would find no such file and name a break (the plan review's A1); a manifest `hooks` that is an array holding one inline hooks object whose command is `/bin/sh -c x`, with no break line for it; a `plugin.json` at the plugin's root, `{"name": "planted"}`; a manifest key `"plantedKey": 1`; an MCP server in `.mcp.json` with a `url` and `"plantedKey": 1`; a hook in `hooks/hooks.json` with `"plantedKey": 1` beside its `type` and `command`; and, so that each level the check reads has a plant that only its reading catches (Q1; the plan review of 2026-12-15), one plant each, each planting the unknown thing only, so that no other rule refuses it: a `hooks/hooks.json` with `"plantedKey": 1` at its top level, beside `hooks`; an event `"PlantedEvent"` in a `hooks/hooks.json`, holding one matcher, `{"matcher": "*", "hooks": [{"type": "command", "command": "true"}]}`, valid in all else, its command a program name; a matcher in a `hooks/hooks.json` with `"plantedKey": 1` beside its `matcher` and `hooks`; a hook whose `type` is `"plantedType"`, with one other key, `"command": "true"`, a key of the `command` schema and a program name, so that only the reading of the type refuses it; and a manifest `"experimental": {"plantedKey": 1}`, with nothing else under `experimental`;
  8. one plant with two refusals, a `#!/bin/sh` file (a break) and an `.lsp.json` at the root (not handled): the log names both, each with its own kind of line.
- It ends with PASS, naming the 14 plugins passed and the 49 plants refused, or with FAIL and one `WRONG:` line per problem.

Red run (the check does not exist, so nothing is built):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/test-plugin-programs.sh"; chmod 644 "$R/scripts/test-plugin-programs.nix"
"$R/scripts/run-check.sh" "$L" "red: decision 8's check does not exist" --expect 1 --expect-text "/home/francois/Devel/nix/dothome/claude-code/check-plugin-programs.sh does not exist" -- "$R/scripts/test-plugin-programs.sh"
```
Expected: `FAIL: …/claude-code/check-plugin-programs.sh does not exist`, then `as expected`.

- [ ] **Step 7: Commit the check's test**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/test-plugin-programs.sh scripts/test-plugin-programs.nix
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
test(claude-code): decision 8's check test, before the check

The 14 plugins as declared must pass; each of the spec's 25 planted cases, two more MCP ones (the
second shape of .mcp.json, a file that the manifest's mcpServers names), an .mcp.json in a shape the
check does not read, a manifest commands, agents and skills key (the user's decision, 2026-12-15), a
headersHelper on an MCP server, a settings.json and a plugin.json at the plugin's root, a manifest
mcpServers array, hooks array and MCPB file, a first word holding $, two words starting
${CLAUDE_PLUGIN_ROOT}/ that hold ${H} or a .. segment (the plan review, 2026-12-15), a key not known
in the manifest, under its experimental, in an MCP server, at a hooks file's top level, in a matcher
and in a hook, an event name and a hook type not known (the user's decisions, 2026-12-15), and one
plant with two refusals must fail the build and be named, each with its kind of line: a break of
decision 8, or a case not handled by the check yet (design, decision 8; step 1, item 2).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `create mode 100755 scripts/test-plugin-programs.sh` and `create mode 100644 scripts/test-plugin-programs.nix`; then nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 8: The check, green, alone, and its commit**

The implementer writes `claude-code/check-plugin-programs.sh` and the Nix file that runs it, then runs the test green (heavy, small builds):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: decision 8's check test (63 small builds)" --eta 15 --uses cpu -- "$R/scripts/run-check.sh" "$L" "Task 7b: decision 8's check test" -- "$R/scripts/test-plugin-programs.sh"
```
Run it with Bash `run_in_background: true`. Expected: PASS, naming the 14 plugins passed and the 49 plants refused, and `heavy-job: done, status 0`.

Then the check alone, in its three outcomes:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
SP=$(nix eval --raw --impure --expr "(builtins.getFlake \"git+file://$R\").inputs.superpowers.outPath")
OFF=$(nix eval --raw --impure --expr "(builtins.getFlake \"git+file://$R\").inputs.claude-plugins-official.outPath")
X=(nix shell --inputs-from "$R" nixpkgs#jq --command "$R/claude-code/check-plugin-programs.sh")
"$R/scripts/run-check.sh" "$L" "Task 7b: decision 8's check, alone, passes superpowers" -- "${X[@]}" superpowers "$SP"
"$R/scripts/run-check.sh" "$L" "control: alone, it names ralph-loop's two upstream scripts" --expect 1 --expect-text "scripts/setup-ralph-loop.sh" -- "${X[@]}" ralph-loop "$OFF/plugins/ralph-loop"
"$R/scripts/run-check.sh" "$L" "control: alone, a folder that does not exist cannot be checked" --expect 2 --expect-text "/nonexistent" -- "${X[@]}" none /nonexistent
```
Expected:
1. PASS, with its counts.
2. FAIL, with break lines that name `hooks/stop-hook.sh` and `scripts/setup-ralph-loop.sh` and nothing else, and no `not handled` line: their line 1 `#!/bin/bash` (rule 1), and the hook and the ```` ```! ```` block that start them (rule 3). Then `as expected`.
3. COULD NOT RUN naming `/nonexistent`, then `as expected`.

Then two more controls alone, on folders written here and deleted at the end: a manifest whose `mcpServers` names a file that does not exist, and a manifest whose `mcpServers` names the root's `.mcp.json`, whose one server's command is `/bin/sh`:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
X=(nix shell --inputs-from "$R" nixpkgs#jq --command "$R/claude-code/check-plugin-programs.sh")
for d in p8-missing p8-once; do [ ! -e "$M/work/$d" ] || { echo "STOP: $M/work/$d exists"; exit 2; }; done
mkdir -p "$M/work/p8-missing/.claude-plugin" "$M/work/p8-once/.claude-plugin"
printf '%s\n' '{"name": "p8-missing", "mcpServers": "./missing.json"}' >"$M/work/p8-missing/.claude-plugin/plugin.json"
printf '%s\n' '{"name": "p8-once", "mcpServers": "./.mcp.json"}' >"$M/work/p8-once/.claude-plugin/plugin.json"
printf '%s\n' '{"one": {"command": "/bin/sh", "args": ["-c", "x"]}}' >"$M/work/p8-once/.mcp.json"
"$R/scripts/run-check.sh" "$L" "control: alone, a file that the manifest's mcpServers names and that does not exist cannot be checked" --expect 2 --expect-text "missing.json" -- "${X[@]}" p8-missing "$M/work/p8-missing"
"$R/scripts/run-check.sh" "$L" "control: alone, a manifest mcpServers that names the root's .mcp.json reads it once" --expect 1 --expect-text "FAIL: 1 break(s) of decision 8, 0 case(s) not handled by this check yet" -- "${X[@]}" p8-once "$M/work/p8-once"
rm -r "${M:?}/work/p8-missing" "${M:?}/work/p8-once"; ls -d "$M/work/p8-missing" "$M/work/p8-once" 2>&1
```
Expected:
1. COULD NOT RUN naming `missing.json`, then `as expected`.
2. FAIL, with one break line, naming `.mcp.json` and `/bin/sh`, and the last line `FAIL: 1 break(s) of decision 8, 0 case(s) not handled by this check yet`: a check that read the file twice would count 2. Then `as expected`.
3. `ls` says there is no such file or folder, twice.

Then the commit:
```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add claude-code/check-plugin-programs.sh   # and the Nix file that runs it, by its path
git -C "$R" diff --cached --summary; git -C "$R" diff --cached --stat
git -C "$R" commit -F - <<'EOF'
feat(claude-code): decision 8's check on every declared plugin

No file or command of a declared plugin starts a program by its absolute path, except through
/usr/bin/env; superpowers' hooks/run-hook.cmd is named and pinned by its sha256 (design, decision 8).
What the check does not read or cannot judge fails it too, with a line saying that it is not handled
yet, that it is not a defect of the plugin, and that claude-code/check-plugin-programs.sh must be
extended: a first word holding $ or =, a ${CLAUDE_PLUGIN_ROOT}/ word with a .. segment, a changed
pinned file, a key, an event name or a hook type outside the lists it knows for the manifest, the
MCP servers and the hooks (the user's decisions, 2026-12-15), LSP servers, monitors, workflows,
front-matter hooks, mcpServers or shell, the manifest's commands, agents and skills keys, a plugin's
own settings.json or root plugin.json, an MCP server's headersHelper, and MCP servers or hooks in
another shape. Each plugin's derivation runs it on the tree home-manager links; it also runs alone
on any folder. Its header comment states its known limits (a later command, a later line of a ```!
block, a grouped, negated or wrapped program, eval, source, ., builtin or coproc, code given inline
to an interpreter, a program word with a / in a #!/usr/bin/env line) and that no plugin beyond these
14 is added before the check handles them (the user's decision, 2026-12-15).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `create mode 100755 claude-code/check-plugin-programs.sh`, and the stat names only files under `claude-code/`; then nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 9: Mutation: with the `#!` rule TEMPORARILY disabled, the check's test must go red**

A planted defect, not a fix, as in step 5: `$M/work/mutate-plugin-programs.sh` disables only rule 1 of the check, restores the file in its EXIT trap, checks with `git diff --quiet` that it equals the commit, prints the count of planted lines, and runs the test through `run-check.sh` with `--expect 1` and the `WRONG:` text of the `#!/bin/sh` plant. Then:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/mutate-plugin-programs.sh"
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: decision 8's check mutation test (63 small builds)" --eta 15 --uses cpu -- "$M/work/mutate-plugin-programs.sh"
```
Run it with Bash `run_in_background: true`, then `git -C /home/francois/Devel/nix/dothome status --porcelain; echo "porcelain-end"`.

Expected:
1. The count of planted lines.
2. The test fails: `WRONG:` for the three line-1 plants and for the plant with two refusals (its `#!/bin/sh` file is no longer named, while its `.lsp.json` still is); the other 45 plants still refused. If another plant turns WRONG, the report says why.
3. `as expected`, then the restored message.
4. A clean tree.

If the mutation run reports PASS, the test cannot see the defect: stop.

- [ ] **Step 9b: Mutation: with the not-handled wording TEMPORARILY taken out, the check's test must go red**

A planted defect, not a fix, as in step 9 (the plan review's a8): `$M/work/mutate-plugin-kinds.sh` takes the text `not a defect of the plugin` out of the lines the check writes for a case not handled, and only that, so that those lines read as break lines; it restores the file in its EXIT trap, checks with `git diff --quiet` that it equals the commit, prints the count of planted lines, and runs the test through `run-check.sh` with `--expect 1` and the `WRONG:` text of the `.lsp.json` plant. It shows that the test's reading of the kind of a line can fail. Then:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/mutate-plugin-kinds.sh"
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: decision 8's check kind mutation test (63 small builds)" --eta 15 --uses cpu -- "$M/work/mutate-plugin-kinds.sh"
```
Run it with Bash `run_in_background: true`, then `git -C /home/francois/Devel/nix/dothome status --porcelain; echo "porcelain-end"`.

Expected:
1. The count of planted lines.
2. The test fails: `WRONG:` for each of the 33 plants of item 7, and for the plant with two refusals (its `.lsp.json` line now reads as a break); the 15 plants of items 1 to 6 still refused, and the 14 plugins still pass. If another plant turns WRONG, the report says why.
3. `as expected`, then the restored message.
4. A clean tree.

If this mutation run reports PASS, the test cannot tell a case not handled from a break: stop.

---

### Task 8: The module (end of spec item 1)

**Files:**
- Create: `claude-code.nix`
- Modify: `flake.nix` (the `homeModules.fcaddet` imports)

- [ ] **Step 1: Red run again, right before the change**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "red: fcaddet does not enable programs.claude-code (before the module)" --expect 1 --expect-text "programs.claude-code.enable is false" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.fcaddet.config" "$CC"
```
Expected: FAIL `programs.claude-code.enable is false`, then `as expected`.

It reads the working tree on purpose (no `?rev=`), as step 4's green does, so that steps 2 and 3 are the only difference between the red and the green.

- [ ] **Step 2: Write `claude-code.nix`**

**Amended on 2026-12-15 (decision 8 for every plugin, Task 7b).** The draft below was written before Task 7b. Where it differs from this behaviour, the behaviour holds, and the implementer adapts the draft to Task 7b's Nix files:
- plugin-dev is no longer linked as it is: like ralph-loop, it is Task 7b's patched copy, and so is huggingface-skills, from the root of its input;
- each of the 14 values is the derivation of Task 7b that runs decision 8's check on the tree it outputs, named `claude-plugin-NAME`: the 10 other Anthropic plugins, superpowers, and the three patched copies. No value is a bare store path any more;
- a comment beside the plugin list (`plugins = …`) says, in one or two lines, that no plugin beyond these 14 is added before decision 8's check is extended to handle its known limits (Task 7b, "Known limits"; the user's decision of 2026-12-15); the implementer words it;
- the rest is as in the draft: the package, and the 14 attribute names, each equal to the plugin's manifest name.

```nix
# Claude Code and its plugins, each pinned by flake.lock: `nix flake update <input>` moves one deliberately.
# Design: docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md.
# flake.nix passes its inputs here, so this module carries them wherever homeModules.fcaddet is imported (the
# standalone configurations and the NixOS system alike).
{ inputs }:
{ lib, pkgs, ... }:
let
  official = inputs.claude-plugins-official;
  # Anthropic plugins linked as they are: plugins/<name> of the claude-plugins-official input.
  officialPlugins = [
    "code-review"
    "code-simplifier"
    "commit-commands"
    "security-guidance"
    "claude-md-management"
    "pr-review-toolkit"
    "skill-creator"
    "claude-code-setup"
    "explanatory-output-style"
    "plugin-dev"
    "hookify"
  ];
in
{
  programs.claude-code = {
    enable = true;
    package = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
    # Each attribute name equals the plugin's manifest name.
    plugins = lib.genAttrs officialPlugins (name: "${official}/plugins/${name}") // {
      superpowers = "${inputs.superpowers}";
      huggingface-skills = "${inputs.huggingface-skills}";
      ralph-loop = pkgs.callPackage ./claude-code/ralph-loop.nix { src = "${official}/plugins/ralph-loop"; };
    };
  };
}
```

- [ ] **Step 3: Import it in `flake.nix`**

In `homeModules.fcaddet`, after the line `    ./screen-reader.nix`, add:
```nix
    (import ./claude-code.nix { inherit inputs; })
```
Then stage `claude-code.nix`, so the git flake sees the new file:
```bash
git -C /home/francois/Devel/nix/dothome add claude-code.nix flake.nix
```

- [ ] **Step 4: Green for both standalone configurations (evaluation only)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "Task 8: fcaddet installs Claude Code from home-manager" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.fcaddet.config" "$CC" --names-out "$M/reference/declared-plugins.txt"
"$R/scripts/run-check.sh" "$L" "Task 8: f_caddet installs Claude Code from home-manager" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.f_caddet.config" "$CC"
"$R/scripts/run-check.sh" "$L" "control: a wrong expected package is seen" --expect 1 --expect-text "WRONG: the package is" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.fcaddet.config" /nix/store/00000000000000000000000000000000-claude-code-0
wc -l < "$M/reference/declared-plugins.txt"
```
Expected:
1. PASS. `package: /nix/store/5rdrzwnhs…-claude-code-2.1.337`, and 14 declared plugins in sorted order: `claude-code-setup claude-md-management code-review code-simplifier commit-commands explanatory-output-style hookify huggingface-skills plugin-dev pr-review-toolkit ralph-loop security-guidance skill-creator superpowers`.
2. PASS.
3. `WRONG: the package is /nix/store/5rdrzwnhs…-claude-code-2.1.337, expected /nix/store/00000000000000000000000000000000-claude-code-0`, then FAIL and `as expected`.
4. `14`.

A different package path means fact 3 does not hold through this input: stop.

These evaluations read the working tree on purpose (no `?rev=`): the module is evaluated before its commit (step 5), which is why step 3 stages `claude-code.nix`.

- [ ] **Step 4b: Each declared plugin builds through decision 8's check, and fails on a planted break (heavy, small builds)**

Spec item 1: each of the 14 passes decision 8's check, and a plugin that breaks it does not build. This step builds each value of `programs.claude-code.plugins` as declared, then with its input replaced by a copy that holds one planted file, `PLANTED-decision-8.sh`, whose line 1 is `#!/bin/sh`. Measured on 2026-12-15 in a scratch flake: `nix build` with `--override-input NAME path:COPY` builds a `flake = false` input from the copy, and leaves `flake.lock` as it was.

Write `$M/work/plugin-wiring.sh`:
```bash
#!/usr/bin/env bash
# Task 8, step 4b: each value of programs.claude-code.plugins must build as declared, and must fail, naming the
# planted file, when its input is a copy holding PLANTED-decision-8.sh (line 1 #!/bin/sh). The copies are in
# $M/work, deleted at exit. Outcomes as the scripts': PASS 0, FAIL 1, COULD NOT RUN 2.
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
D="$M/reference/declared-plugins.txt"
W="$M/work/plugin-wiring"
F=PLANTED-decision-8.sh
A="git+file://$R#homeConfigurations.fcaddet.config.programs.claude-code.plugins"
[ -s "$D" ] || { echo "COULD NOT RUN: no names in $D"; exit 2; }
mkdir "$W" || { echo "COULD NOT RUN: cannot make $W (does it exist already?)"; exit 2; }
trap 'chmod -R u+w "$W" 2>/dev/null; rm -rf "${W:?}"' EXIT
for i in claude-plugins-official superpowers huggingface-skills; do
  src=$(nix eval --raw --impure --expr "(builtins.getFlake \"git+file://$R\").inputs.$i.outPath" </dev/null) && [ -d "$src" ] \
    || { echo "COULD NOT RUN: cannot evaluate the input $i"; exit 2; }
  { cp -r "$src" "$W/$i" && chmod -R u+w "$W/$i"; } || { echo "COULD NOT RUN: cannot copy $src"; exit 2; }
done
problems=0 count=0
while read -r n; do
  case $n in
    superpowers | huggingface-skills) i=$n; dir="$W/$n" ;;
    *) i=claude-plugins-official; dir="$W/$i/plugins/$n" ;;
  esac
  [ -d "$dir" ] || { echo "COULD NOT RUN: no folder $dir for $n"; exit 2; }
  count=$((count + 1))
  if nix build --no-link "$A.$n" </dev/null >"$W/$n.log" 2>&1; then
    echo "ok: $n builds as declared"
  else
    echo "WRONG: $n does not build as declared; last lines:"; tail -n 20 "$W/$n.log" | sed 's/^/    /'; problems=$((problems + 1))
  fi
  { printf '#!/bin/sh\necho planted\n' >"$dir/$F" && chmod 755 "$dir/$F"; } || { echo "COULD NOT RUN: cannot plant $dir/$F"; exit 2; }
  if nix build --no-link "$A.$n" --override-input "$i" "path:$W/$i" </dev/null >"$W/$n.plant.log" 2>&1; then
    echo "WRONG: $n built with $F planted in its input"; problems=$((problems + 1))
  elif grep -qF -- "$F" "$W/$n.plant.log"; then
    echo "ok: $n refused, naming $F"
  else
    echo "WRONG: $n failed without naming $F; last lines:"; tail -n 20 "$W/$n.plant.log" | sed 's/^/    /'; problems=$((problems + 1))
  fi
  rm "$dir/$F"
done <"$D"
[ "$count" -eq 14 ] || { echo "COULD NOT RUN: $count names in $D, 14 expected"; exit 2; }
if [ "$problems" -eq 0 ]; then echo "PASS: the $count declared plugins build through decision 8's check, and each fails on a planted break"; exit 0; fi
echo "FAIL: $problems problem(s) among the $count declared plugins"; exit 1
```
Run it:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$M/work/plugin-wiring.sh"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: the 14 plugins through decision 8's check (28 small builds)" --eta 15 --uses cpu -- "$R/scripts/run-check.sh" "$L" "Task 8: each declared plugin builds through decision 8's check" -- "$M/work/plugin-wiring.sh"
```
Run the last command with Bash `run_in_background: true`. Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
rm "$M/work/plugin-wiring.sh"; ls -d "$M/work/plugin-wiring" 2>&1
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. 14 `ok: NAME builds as declared` lines and 14 `ok: NAME refused, naming PLANTED-decision-8.sh` lines, PASS, and `heavy-job: done, status 0`.
2. `ls` says there is no such file or folder.
3. Between the porcelain command and `porcelain-end`, only the two files step 3 staged: `A  claude-code.nix` and `M  flake.nix`.

A plugin that does not build as declared, or builds with the planted file: stop. The check does not reach it, or rejects what it must accept.

- [ ] **Step 5: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add claude-code.nix flake.nix
git -C "$R" diff --cached --stat
git -C "$R" commit -F - <<'EOF'
feat(claude-code): Claude Code and 14 plugins from home-manager

programs.claude-code with the sadjow flake's package and 14 plugins from the pinned inputs, each built
through decision 8's check: superpowers and 10 Anthropic plugins as they are, and ralph-loop, plugin-dev
and huggingface-skills with line 1 of their 13 #!/bin/bash files rewritten (design, decision 8, fact 17).
flake.nix passes its inputs to the module through a closure.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: nothing between the porcelain command and `porcelain-end`.

---

### Task 9: The after-switch checks, written and red now (spec item 2, part 1)

**Files:**
- Create: `scripts/check-plugin-list.sh`
- Create: `scripts/test-ralph-stop-hook.sh`
- Create: `scripts/test-plugin-script.sh`
- Create: `scripts/probe-session-skills.sh`
- Create: `scripts/plugin-action.sh`
- Create: `scripts/check-synced-skills.sh`
- Create: `scripts/test-plugin-tools.sh`

**Amended on 2026-12-15 (spec decision 9: the 15 entries are deleted, not disabled).** The drafts of steps 1 and 4 were written before the amendment. Where a draft differs from the behaviour stated above it, the stated behaviour holds, and the implementer adapts the draft, test first (step 4b).

- [ ] **Step 1: Write `scripts/check-plugin-list.sh`**

**Amended behaviour.** The behaviour below holds; the draft after it is outdated on these points.
- Usage: `check-plugin-list.sh after-switch|after-deletion|after-uninstall DECLARED_NAMES_FILE`. The mode `after-disable` is gone. `after-uninstall` keeps its name and meaning, since phase 2's plan calls it.
- It reads `claude plugin list --json` only, which carries the reason a copy is not loaded. Measured in a scratch configuration on 2026-12-15 (Claude Code 2.1.337, no network):
  - a `@skills-dir` copy hidden by a marketplace plugin is listed with `"enabled": false`, `"installPath": ""` and an `errors` list whose first item is `Not loaded — the name "NAME" is already taken by an installed plugin (NAME@claude-plugins-official), which takes precedence. Give the plugin at ~/.claude/skills/NAME a different "name" (in plugin.json or SKILL.md frontmatter) to load this copy.`, the text of the `✘ Not loaded` line of `claude plugin list`;
  - a loaded copy has `"enabled": true` and no `errors`;
  - a marketplace plugin installed with no `settings.json` entry is listed at user scope with `"enabled": false`.
- The state of an entry:
  - `absent`;
  - `enabled` or `disabled`, when it has no `errors`;
  - `not loaded, taken by ID`, when it is disabled and its first error has the form above for its own NAME, ID being the plugin in the parentheses;
  - otherwise `enabled, error: TEXT` or `disabled, error: TEXT`, TEXT being its first error up to the first `. `.

  Entries with the same id are joined by commas, as in the draft.
- What each mode expects:
  - `after-switch` (spec item 6): each `NAME@skills-dir` `not loaded, taken by NAME@claude-plugins-official`; each of the 15 `NAME@claude-plugins-official` `enabled` at user scope.
  - `after-deletion` (spec item 7): each `NAME@skills-dir` `enabled`; each of the 15 `disabled` at user scope.
  - `after-uninstall` (spec item 8): each `NAME@skills-dir` `enabled`, so no copy is "Not loaded"; none of the 15 listed, at any scope.
  - Every mode: `rust-analyzer-lsp@claude-plugins-official` `enabled` at user scope and `enabled,enabled,enabled` at project scope; `cc-plugin-you-should-know@builtin` `enabled`.
- Messages, as in the draft: `ok: ID[ (SCOPE)]: STATE`, `WRONG: ID[ (SCOPE)]: GOT, expected WANT`, PASS `N entries match MODE`, FAIL `P of N entries do not match MODE`.

```bash
#!/usr/bin/env bash
# What `claude plugin list --json` reports at each stage of the move to home-manager.
# Usage: check-plugin-list.sh after-switch|after-disable|after-uninstall DECLARED_NAMES_FILE
#   Every mode: each declared NAME@skills-dir is listed once and enabled; rust-analyzer-lsp@claude-plugins-official
#   stays enabled at user scope and in its three projects; cc-plugin-you-should-know@builtin stays enabled.
#   The marketplace entries are NAME@claude-plugins-official at user scope for each declared NAME, plus serena:
#     after-switch     all listed and enabled
#     after-disable    all listed and disabled
#     after-uninstall  none listed, at any scope
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

[ $# -eq 2 ] || could_not_run "usage: check-plugin-list.sh after-switch|after-disable|after-uninstall DECLARED_NAMES_FILE"
mode=$1
case $mode in after-switch | after-disable | after-uninstall) ;; *) could_not_run "unknown mode $mode" ;; esac
expand_names "@$2"
command -v claude >/dev/null 2>&1 || could_not_run "claude is not on PATH"
make_workdir
claude plugin list --json >"$WORK/list" 2>"$WORK/err" </dev/null \
  || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "claude plugin list --json failed"; }
[ "$(jq -r 'type' "$WORK/list")" = array ] || could_not_run "claude plugin list --json did not print a list"

problems=0 checked=0
# The states of the entries with this id (and scope, when given): "absent", or "enabled"/"disabled" joined by commas.
state() {
  jq -r --arg id "$1" --arg scope "${2:-}" '
    [.[] | select(.id == $id and ($scope == "" or .scope == $scope)) | if .enabled then "enabled" else "disabled" end]
    | if length == 0 then "absent" else join(",") end' "$WORK/list"
}
expect() {  # ID EXPECTED_STATE [SCOPE]
  local got
  got=$(state "$1" "${3:-}")
  checked=$((checked + 1))
  if [ "$got" = "$2" ]; then
    echo "ok: $1${3:+ ($3)}: $got"
  else
    echo "WRONG: $1${3:+ ($3)}: $got, expected $2"
    problems=$((problems + 1))
  fi
}
for n in "${NAMES[@]}"; do expect "$n@skills-dir" enabled; done
for n in "${NAMES[@]}" serena; do
  case $mode in
    after-switch) expect "$n@claude-plugins-official" enabled user ;;
    after-disable) expect "$n@claude-plugins-official" disabled user ;;
    after-uninstall) expect "$n@claude-plugins-official" absent ;;
  esac
done
expect rust-analyzer-lsp@claude-plugins-official enabled user
expect rust-analyzer-lsp@claude-plugins-official enabled,enabled,enabled project
expect cc-plugin-you-should-know@builtin enabled
if [ "$problems" -eq 0 ]; then pass "$checked entries match $mode"; fi
fail "$problems of $checked entries do not match $mode"
```

- [ ] **Step 2: Write `scripts/test-ralph-stop-hook.sh`**

```bash
#!/usr/bin/env bash
# Run ralph-loop's Stop hook the way Claude Code does (by its path), with no input and in an empty folder (no
# .claude/ralph-loop.local.md, so no live loop is touched). It must exit 0 and never say "bad interpreter".
# Positive control first: the unpatched upstream script, run the same way, must fail with "bad interpreter";
# otherwise this check cannot tell, and says COULD NOT RUN.
# Usage: test-ralph-stop-hook.sh HOOK UNPATCHED_UPSTREAM_HOOK
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 2 ] || could_not_run "usage: test-ralph-stop-hook.sh HOOK UNPATCHED_UPSTREAM_HOOK"
hook=$1 upstream=$2
[ -r "$upstream" ] || could_not_run "cannot read $upstream"
make_workdir
mkdir "$WORK/cwd"
cp "$upstream" "$WORK/control.sh"
chmod 755 "$WORK/control.sh"
cstatus=0
(cd "$WORK/cwd" && "$WORK/control.sh" </dev/null >"$WORK/control.out" 2>&1) || cstatus=$?
if ! grep -q 'bad interpreter' "$WORK/control.out" || [ "$cstatus" -eq 0 ]; then
  sed 's/^/    /' "$WORK/control.out"
  could_not_run "control: the unpatched hook did not fail with bad interpreter (status $cstatus)"
fi
echo "control: the unpatched hook fails as expected (status $cstatus): $(head -n 1 "$WORK/control.out")"
[ -e "$hook" ] || fail "no hook at $hook"
[ ! -e "$WORK/cwd/.claude/ralph-loop.local.md" ] || could_not_run "the test folder has a loop state file"
status=0
(cd "$WORK/cwd" && "$hook" </dev/null >"$WORK/hook.out" 2>&1) || status=$?
sed 's/^/    /' "$WORK/hook.out"
if grep -q 'bad interpreter' "$WORK/hook.out"; then fail "$hook: bad interpreter"; fi
[ "$status" -eq 0 ] || fail "$hook exited with status $status"
pass "$hook ran by its path and exited 0"
```

- [ ] **Step 2b: Write `scripts/test-plugin-script.sh` (spec item 7)**

Added on 2026-12-15 (decision 8 for every plugin). There is no draft: the implementer writes it on the model of `test-ralph-stop-hook.sh` above, and step 7 runs it red and controls it before anything relies on it.
- Usage: `test-plugin-script.sh [--status N] SCRIPT UNPATCHED_UPSTREAM TEXT [ARG]...`.
- The positive control first: UNPATCHED_UPSTREAM, copied into the scratch folder with mode 755, run with the ARGs in an empty folder, with its input from `/dev/null`, must fail with "bad interpreter". Otherwise: `COULD NOT RUN: control: the unpatched script did not fail with bad interpreter (status S)`. When it fires: `control: the unpatched script fails as expected (status S): <its first line>`.
- `FAIL: no script at SCRIPT` when SCRIPT does not exist.
- SCRIPT is then run by its path, with the ARGs, in a new empty folder, with its input from `/dev/null`. Each problem gets its own line, then FAIL:
  - `SCRIPT: bad interpreter`;
  - `SCRIPT exited with status S (126 or 127: it did not run)`;
  - with `--status N`: `SCRIPT exited with status S, expected N`;
  - `SCRIPT: its output lacks: TEXT`, TEXT being matched as a fixed string;
  - `SCRIPT wrote in its folder: NAME…`, the names it left there.
- Otherwise PASS `SCRIPT ran by its path: status S, its text found, nothing written`.

Its two uses (Task 15, step 4):
- plugin-dev's `skills/plugin-settings/scripts/parse-frontmatter.sh`, with no argument and the text `<settings-file.md> [field-name]`. It is the plugin-dev script the spec asks the plan to choose: its usage branch (`show_usage`, then `exit 0`) runs before any read or write. Measured on 2026-12-15 on copies in a scratch folder: patched, it printed `Usage: … <settings-file.md> [field-name]` with status 0 and wrote nothing; its upstream file gave status 127 and `bad interpreter: /bin/bash: no such file or directory` when run from zsh, and, run from bash 5.3 as the test runs it, status 126 and `…/parse-frontmatter.sh: /bin/bash: bad interpreter: No such file or directory` (measured again the same day).
- ralph-loop's `scripts/setup-ralph-loop.sh`, with `--status 0`, the argument `--help` and the text `Ralph Loop - Interactive self-referential development loop`. Its help branch exits before its first write (`mkdir -p .claude`). Measured the same day: patched, status 0, the help printed, nothing written; upstream, "bad interpreter", with status 127 from zsh and 126 from bash 5.3.

- [ ] **Step 3: Write `scripts/probe-session-skills.sh`**

```bash
#!/usr/bin/env bash
# Start one headless Claude Code session (one short model call, not saved to disk) and read its init message: for each
# NAME, the skills, slash commands and agents carrying the prefix "NAME:", and, when the init message lists plugins
# with their folders, the folders NAME was loaded from.
# Usage: probe-session-skills.sh [--reuse] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE...
#   OUT_FILE       the session's stream-json output; never overwritten. With --reuse an earlier OUT_FILE is read
#                  instead of starting a session (for controls).
#   REF_DIR/NAME@REF_MARKETPLACE.txt  the reference inventory (plugin-details.sh capture): a NAME whose inventory
#                  lists skills must show at least one skill or command "NAME:...", one listing agents at least one
#                  agent "NAME:...".
#   EXPECTED_ROOT  every folder NAME was loaded from must be under it (checked when the init message has folders).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

reuse=no
if [ "${1:-}" = --reuse ]; then reuse=yes; shift; fi
[ $# -ge 5 ] || could_not_run "usage: probe-session-skills.sh [--reuse] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE..."
out=$1 refdir=$2 refmarket=$3 root=$4
shift 4
expand_names "$@"
make_workdir
if [ "$reuse" = yes ]; then
  [ -s "$out" ] || could_not_run "--reuse: no output at $out"
else
  [ ! -e "$out" ] || could_not_run "$out exists already"
  command -v claude >/dev/null 2>&1 || could_not_run "claude is not on PATH"
  mkdir "$WORK/cwd"
  # A new session as one started from a terminal: without the variables that tie a process to the Claude Code session
  # running this probe (CLAUDECODE, CLAUDE_PID, CLAUDE_EFFORT, CLAUDE_CODE_*). Their names are printed, never values.
  unset_args=() left_out=()
  for v in $(compgen -e); do
    case $v in CLAUDECODE | CLAUDE_PID | CLAUDE_EFFORT | CLAUDE_CODE_*) unset_args+=(-u "$v"); left_out+=("$v") ;; esac
  done
  echo "started without: ${left_out[*]:-nothing}"
  (cd "$WORK/cwd" && env "${unset_args[@]}" claude -p 'Reply with the single word OK.' --output-format stream-json --verbose --no-session-persistence </dev/null) \
    >"$out" 2>"$WORK/err" || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "the headless session failed"; }
fi
jq -c -n 'first(inputs | select(.type == "system" and .subtype == "init"))' "$out" >"$WORK/init" 2>"$WORK/err" \
  || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $out as stream-json"; }
[ -s "$WORK/init" ] || could_not_run "no init message in $out"
echo "init message keys: $(jq -r 'keys | join(" ")' "$WORK/init")"
has_paths=$(jq -r '(.plugins | type) == "array" and (.plugins | length) > 0 and (.plugins[0] | type) == "object" and (.plugins[0] | has("path"))' "$WORK/init")
names_of='(if type == "object" then (.name // "") else tostring end)'
problems=0
for n in "${NAMES[@]}"; do
  ref="$refdir/$n@$refmarket.txt"
  [ -r "$ref" ] || could_not_run "no reference inventory at $ref"
  sed -e 's/\x1b\[[0-9;?]*[A-Za-z]//g' "$ref" >"$WORK/ref"
  want_skills=$(grep -cE '^  Skills \([1-9]' "$WORK/ref" || true)
  want_agents=$(grep -cE '^  Agents \([1-9]' "$WORK/ref" || true)
  skills=$(jq -r --arg p "$n:" "[(.skills // [])[], (.slash_commands // [])[] | $names_of | select(startswith(\$p))] | length" "$WORK/init")
  agents=$(jq -r --arg p "$n:" "[(.agents // [])[] | $names_of | select(startswith(\$p))] | length" "$WORK/init")
  line="$n: $skills skills or commands, $agents agents"
  if [ "$want_skills" -gt 0 ] && [ "$skills" -eq 0 ]; then line="$line; WRONG: the reference lists skills"; problems=$((problems + 1)); fi
  if [ "$want_agents" -gt 0 ] && [ "$agents" -eq 0 ]; then line="$line; WRONG: the reference lists agents"; problems=$((problems + 1)); fi
  if [ "$has_paths" = true ]; then
    jq -r --arg n "$n" '.plugins[] | select((.name // "") == $n or ((.name // "") | startswith($n + "@"))) | (.path // "")' "$WORK/init" >"$WORK/from"
    if [ ! -s "$WORK/from" ]; then
      line="$line; WRONG: not in the init message's plugin list"; problems=$((problems + 1))
    elif awk -v r="$root/" 'index($0, r) != 1 { bad = 1 } END { exit bad ? 0 : 1 }' "$WORK/from"; then
      line="$line; WRONG: loaded from $(paste -sd , "$WORK/from"), expected only under $root"; problems=$((problems + 1))
    else
      line="$line; loaded from $(paste -sd , "$WORK/from")"
    fi
  fi
  echo "$line"
done
note=""
if [ "$has_paths" != true ]; then note=" (NOTE: the init message lists no plugin folders, so where each plugin came from was NOT checked)"; fi
if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} plugins show their skills and agents$note"; fi
fail "$problems problem(s)$note"
```

- [ ] **Step 4: Write `scripts/plugin-action.sh`**

**Amended behaviour.** The behaviour below holds; the draft after it is outdated on these points.
- Usage: `plugin-action.sh enable|uninstall NAME|@FILE...`, acting on `NAME@claude-plugins-official` at user scope. The action `disable` is gone, since a disabled entry still hides the new copy (spec fact 9): `plugin-action.sh disable …` gives COULD NOT RUN `unknown action disable`.
- `uninstall`: as in the draft, one entry at a time, stopping at the first failure; PASS `uninstall: N entries`.
- `enable`, used by Task 15's revert and by stage 2 of the undo:
  1. It first reads `claude plugin list --json` once, before any change. A list that fails or cannot be read is COULD NOT RUN, with nothing enabled.
  2. Every entry not listed at user scope is refused, before any enable: COULD NOT RUN `not installed at user scope: IDS; enabling would write an entry that hides the @skills-dir copy while nothing loads in its place; nothing is enabled`.
  3. An entry enabled at user scope gives `already enabled: ID (user)`, and no `claude plugin enable` call.
  4. The others are enabled one at a time, `done: enable ID` each, stopping at the first failure: FAIL `enable ID failed after K of M entries to enable; not continuing`.
  5. PASS `enable: N entries, E enabled, A already enabled`.
- **Why an entry already enabled is skipped (the plan reviewer's advisory A2, round 24).**
  - The revert aims at the state before item 7, where each of the 15 is enabled at user scope; an entry that another session enabled meanwhile is already in that state.
  - Claude Code refuses to enable it again. Measured on 2026-12-15 in a scratch configuration: `claude plugin enable code-review@claude-plugins-official --scope user` on an enabled entry exits 1 with `✘ Failed to enable plugin "code-review@claude-plugins-official": Plugin "code-review@claude-plugins-official" is already enabled at user scope`, and `settings.json` is unchanged. The draft would stop there and leave the later entries deleted: a half revert, some `@skills-dir` copies loaded and others hidden.
  - The state is read from the list, not from Claude Code's refusal text: the list is the interface `check-plugin-list.sh` already relies on, and a refusal for any other reason must still stop.
- **Why an entry not installed is refused.** Measured the same day: after `claude plugin uninstall code-review@claude-plugins-official --scope user`, `claude plugin enable` for it exits 0 with `✔ Successfully enabled plugin: code-review (scope: user)` and writes `true`. The list then shows `code-review@skills-dir` not loaded, taken by `code-review@claude-plugins-official`, which is no longer listed itself (spec fact 9 found the same for a `false` entry, on 12 of the 14). An enable run before stage 3 of the undo has put the records back would leave such a plugin with no copy loaded.

```bash
#!/usr/bin/env bash
# Run one `claude plugin` action on marketplace entries, one by one, at user scope; stop at the first failure.
# Usage: plugin-action.sh disable|enable|uninstall NAME|@FILE...
#   Acts on NAME@claude-plugins-official. Prints each entry acted on, so a partial run says how far it went.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -ge 2 ] || could_not_run "usage: plugin-action.sh disable|enable|uninstall NAME|@FILE..."
action=$1
shift
case $action in disable | enable | uninstall) ;; *) could_not_run "unknown action $action" ;; esac
expand_names "$@"
command -v claude >/dev/null 2>&1 || could_not_run "claude is not on PATH"
count=0
for n in "${NAMES[@]}"; do
  if claude plugin "$action" "$n@claude-plugins-official" --scope user </dev/null; then
    count=$((count + 1))
    echo "done: $action $n@claude-plugins-official"
  else
    fail "$action $n@claude-plugins-official failed after $count of ${#NAMES[@]} entries; not continuing"
  fi
done
pass "$action: ${#NAMES[@]} entries"
```

- [ ] **Step 4b: Write `scripts/test-plugin-tools.sh` first, see it red against the drafts, adapt the drafts, then see the other cases red on TEMPORARY mutants**

Requirements (the implementer writes the code):
- Usage: `test-plugin-tools.sh REVISION|worktree`. It takes `plugin-action.sh`, `check-plugin-list.sh` and `lib/common.sh` from REVISION of this repository, or from its working tree, as `test-build-configs.sh` does, and uses the same messages: `case NAME: as expected`, `WRONG: case NAME: …`, PASS `N cases as expected for plugin-action.sh and check-plugin-list.sh at SRC`, FAIL `K of N cases not as expected for plugin-action.sh and check-plugin-list.sh at SRC: NAMES`, COULD NOT RUN when a case cannot be set up.
- Isolation. `plugin-action.sh` runs `claude plugin uninstall|enable` by the name `claude`: if the real `claude` ran with the real configuration, a case would change it. So:
  1. every case runs with `HOME` and `CLAUDE_CONFIG_DIR` exported to folders under the test's scratch folder (`make_workdir`), never the real ones;
  2. a stand-in `claude` is put first on `PATH`, and before any case the test checks that `command -v claude` gives that stand-in's path: otherwise COULD NOT RUN, with no case run;
  3. the plugin names of the cases are names no marketplace holds, such as `planted-not-a-plugin-1` to `planted-not-a-plugin-3`. Real ids appear only in the stand-in's lists, for the entries `check-plugin-list.sh` looks for by itself (serena, rust-analyzer-lsp, the builtin);
  4. each case checks the calls in the stand-in's log, which shows that the stand-in, not another `claude`, ran.
- The stand-in `claude` prints the list a case gives for `plugin list --json`, writes every call to a log, and exits as the case says for `plugin enable|uninstall ID --scope user` (0 by default). Its lists use the forms measured with Claude Code 2.1.337 and quoted in steps 1 and 4 (the fields `id`, `scope`, `enabled`, `installPath`, `projectPath` at project scope, `errors`). The test never runs the real `claude` and never reads `~/.claude`.
- Cases of `plugin-action.sh`, with three names. Each checks the exact calls in the log, `--scope user` included:
  - `enable-one-enabled`: one entry enabled, two disabled: PASS `enable: 3 entries, 2 enabled, 1 already enabled`; the log holds one list call and exactly two enable calls, none for the enabled entry.
  - `enable-not-installed`: one entry not listed: COULD NOT RUN `not installed at user scope`, naming it; no enable call.
  - `enable-project-only`: one entry listed at project scope only: the same refusal.
  - `enable-fails`: the second enable call exits 1: FAIL `failed after 1 of 3`; no third enable call.
  - `list-fails`: the list exits 1: COULD NOT RUN; no enable call.
  - `uninstall`: three calls `plugin uninstall NAME@claude-plugins-official --scope user`, in the names' order, then PASS `uninstall: 3 entries`.
  - `uninstall-fails`: the second uninstall call exits 1: FAIL `failed after 1 of 3`; no third uninstall call. The undo's handling of a partial uninstall relies on that stop (Task 16, step 4; stage 3 of the undo).
  - `disable`: COULD NOT RUN `unknown action disable`; no call.
- Cases of `check-plugin-list.sh`, with a names file of two names no marketplace holds, so that the marketplace entries are those two and serena: a list in each of the three forms `switch`, `deletion` and `uninstall` (after the switch, after the deletion, after the uninstall), as measured, each checked in the three modes, the case being named `FORM-as-MODE` (for example `deletion-as-after-switch`). Each form PASSes its own mode only; in the other two it gives FAIL with `WRONG` lines naming the entries that differ, for example `WRONG: NAME@skills-dir: not loaded, taken by NAME@claude-plugins-official, expected enabled` for `switch-as-after-deletion`. A fourth list, `other-error`, where a copy has an error of another form, gives `disabled, error: TEXT` for it in every mode (`other-error-as-MODE`).

Run it against the drafts of steps 1 and 4 as they are written above, in the working tree, before adapting them:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/test-plugin-tools.sh" "$R/scripts/plugin-action.sh" "$R/scripts/check-plugin-list.sh"
"$R/scripts/run-check.sh" "$L" "red: test-plugin-tools against the drafts written before the amendment" --expect 1 --expect-text "cases not as expected for plugin-action.sh and check-plugin-list.sh at worktree" -- "$R/scripts/test-plugin-tools.sh" worktree
```
Expected: FAIL naming at least `enable-one-enabled`, `enable-not-installed`, `enable-project-only`, `list-fails` and `disable`, and the cases of the forms `switch` and `deletion`; then `as expected`. The drafts may pass `enable-fails`, or fail it only because they never read the list, and may pass `uninstall`, `uninstall-fails` and `uninstall-as-after-uninstall`. Whatever the drafts give, what those four cases are for (no call after a failure, `--scope user`, the form after the uninstall) is seen red on the mutants below.

Then adapt `plugin-action.sh` and `check-plugin-list.sh` to the behaviour stated in steps 1 and 4, and run:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "test-plugin-tools, the adapted scripts" -- "$R/scripts/test-plugin-tools.sh" worktree
```
Expected: PASS.

Then the mutants. Each plants ONE defect, TEMPORARILY, in an adapted script, runs the test, and restores the script: they are planted defects, not fixes, and the adapted scripts must come back byte-identical to their state before the plant. The session writes `$M/work/mutate-plugin-tools.sh MUTANT` as Task 7, step 8 writes its script; the implementer names, in the adapted code, the one line each mutant replaces (if one line serves both actions, mutants 1 and 2 replace that same line, and each must still make its own case red):
- it copies the file aside first, restores it in an EXIT trap, then checks with `cmp` that the restored file equals the copy: `restored: scripts/FILE equals its state before the plant`, or `RESTORE FAILED`, which makes the script exit 2 whatever the test gave;
- it replaces exactly one line, marked `TEMPORARY mutation`, and gives COULD NOT RUN, with the test not run, unless the line it replaces is found exactly once; it prints `planted lines: 1`;
- it runs the test through `run-check.sh` with `--expect 1 --expect-text "WRONG: case NAME:"`, NAME being the case the mutant must make red (the colon keeps `uninstall` from matching `uninstall-fails` or `uninstall-as-…`).

The four mutants, each named by the defect it plants:
1. `enable-continue-after-failure`: if `plugin-action.sh` went on after a failed `claude plugin enable` call, `enable-fails` would see a third enable call. NAME is `enable-fails`.
2. `uninstall-continue-after-failure`: if `plugin-action.sh` went on after a failed `claude plugin uninstall` call, `uninstall-fails` would see a third uninstall call. NAME is `uninstall-fails`.
3. `no-scope-user`: if `plugin-action.sh` called `claude plugin ACTION ID` without `--scope user`, `uninstall` would see other calls. NAME is `uninstall`.
4. `after-uninstall-expects-disabled`: if `check-plugin-list.sh` expected the marketplace entries `disabled` in mode `after-uninstall`, rather than absent, the form `uninstall` would FAIL in that mode. NAME is `uninstall-as-after-uninstall`.
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/mutate-plugin-tools.sh"
for m in enable-continue-after-failure uninstall-continue-after-failure no-scope-user after-uninstall-expects-disabled; do "$M/work/mutate-plugin-tools.sh" "$m"; s=$?; echo "mutant $m: status $s"; if [ "$s" -ne 0 ]; then echo "STOP: mutant $m gave status $s; the next mutants are not run"; exit 2; fi; done
echo "4 mutants seen red, the adapted scripts restored"
```
Expected, for each mutant in turn: `planted lines: 1`, the test's FAIL with its `WRONG: case NAME:` line, `as expected`, `restored: … equals its state before the plant`, then `mutant …: status 0`; after the fourth, `4 mutants seen red, the adapted scripts restored`. Any other status ends the block with the STOP line and `exit 2` (the Bash tool reports exit code 2), the next mutants not run. A mutant whose test PASSes means the test cannot see that defect, and a `RESTORE FAILED` means the script under test is no longer the adapted one: either stops the work (rule 3).

- [ ] **Step 5: Write `scripts/check-synced-skills.sh`**

The skills synced from claude.ai (15 on 2026-12-14) live in `/home/francois/.claude/skills/synced/<id>/`, beside the folders the switch adds to `~/.claude/skills`, and a session lists each as `anthropic-skills:<name>`. This check reads their names from the one `manifest.json` there, never from a list in this plan, since the user enables and disables them on claude.ai. Item 7 runs it on the session of its probe. It is not red before the switch, since today's sessions list them: its controls are an empty manifest (step 7), then, on the session of Task 10's step 5, a PASS and a planted absence.

What is known of the form (Claude Code 2.1.337, 2026-12-14): a headless session on this machine (entrypoint `sdk-cli`) listed the 14 synced skills of that morning to the model as `anthropic-skills:<name>`. That the init message lists them in the same form is read from the code, not measured; Task 10's step 5 measures it first.

```bash
#!/usr/bin/env bash
# The skills synced from claude.ai, as a headless session lists them: each name in their manifest must appear as
# anthropic-skills:<name> among the skills or the slash commands of the session's init message.
# Usage: check-synced-skills.sh OUT_FILE SYNCED_ROOT
#   OUT_FILE     a session's stream-json output, as probe-session-skills.sh writes it; only read.
#   SYNCED_ROOT  the folder of the synced skills (/home/francois/.claude/skills/synced). It must hold exactly one
#                <id>/manifest.json whose "skills" list names at least one skill; the names come from there, never
#                from a list in this script, since the user enables and disables them on claude.ai.
# The manifest is read first, so an empty one is COULD NOT RUN with or without a session.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

[ $# -eq 2 ] || could_not_run "usage: check-synced-skills.sh OUT_FILE SYNCED_ROOT"
out=$1 root=$2
make_workdir
[ -d "$root" ] || could_not_run "no folder $root"
find "$root" -mindepth 2 -maxdepth 2 -name manifest.json -type f >"$WORK/manifests"
count=$(wc -l <"$WORK/manifests")
[ "$count" -eq 1 ] || could_not_run "$count manifest.json files under $root, expected exactly one"
manifest=$(cat "$WORK/manifests")
names_jq='.skills | if type == "array" then .[] | .name else error("no skills list") end
  | if type == "string" and test("^[A-Za-z0-9._-]+$") then . else error("not a plain skill name: \(tojson)") end'
jq -r "$names_jq" "$manifest" >"$WORK/names" 2>"$WORK/err" \
  || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read the skill names of $manifest"; }
[ -s "$WORK/names" ] || could_not_run "$manifest lists no skill"
echo "names from $manifest: $(wc -l <"$WORK/names")"
[ -s "$out" ] || could_not_run "no session output at $out"
jq -c -n 'first(inputs | select(.type == "system" and .subtype == "init"))' "$out" >"$WORK/init" 2>"$WORK/err" \
  || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $out as stream-json"; }
[ -s "$WORK/init" ] || could_not_run "no init message in $out"
lists=$(jq -r '(.skills | type) == "array" and (.slash_commands | type) == "array"' "$WORK/init")
[ "$lists" = true ] || could_not_run "the init message in $out has no skills or no slash_commands list"
names_of='(if type == "object" then (.name // "") else tostring end)'
problems=0 total=0
while IFS= read -r n; do
  total=$((total + 1))
  seen=$(jq -r --arg s "anthropic-skills:$n" "[.skills[], .slash_commands[] | $names_of | select(. == \$s)] | length" "$WORK/init")
  if [ "$seen" -gt 0 ]; then
    echo "anthropic-skills:$n: listed"
  else
    echo "anthropic-skills:$n: WRONG: absent from the session"
    problems=$((problems + 1))
  fi
done <"$WORK/names"
if [ "$problems" -eq 0 ]; then pass "the session lists the $total skills synced from claude.ai as anthropic-skills:<name>"; fi
fail "$problems of the $total skills synced from claude.ai are not listed by the session"
```

- [ ] **Step 6: The upstream copies of the 13 patched files, as a reference, and their list**

The 13 files of spec fact 17 are listed in `$M/reference/patched-files.txt`, one `NAME RELPATH` line each, and each is saved under `$M/reference/upstream-patched/NAME/RELPATH` with its upstream executable bit. The 12 of claude-plugins-official come from its git clone at `d53f6ca4`, with their mode from `git ls-tree`, independent of the tarball Nix fetched. huggingface-skills is not in that clone: its file comes from the input Nix fetched, and is compared with the marketplace's own copy in the cache, which Claude Code cloned without Nix.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
MP=/home/francois/.claude/plugins/marketplaces/claude-plugins-official; C=/home/francois/.claude/plugins/cache/claude-plugins-official
REV=d53f6ca4cdb000c671dfdc1c181b021e97c25505; N="$M/reference/patched-files.txt"; U="$M/reference/upstream-patched"
if [ -e "$N" ] || [ -e "$U" ]; then echo "STOP: $N or $U exists"; exit 2; fi
printf '%s\n' 'ralph-loop hooks/stop-hook.sh' 'ralph-loop scripts/setup-ralph-loop.sh' \
  'plugin-dev skills/agent-development/scripts/validate-agent.sh' \
  'plugin-dev skills/hook-development/examples/load-context.sh' \
  'plugin-dev skills/hook-development/examples/validate-bash.sh' \
  'plugin-dev skills/hook-development/examples/validate-write.sh' \
  'plugin-dev skills/hook-development/scripts/hook-linter.sh' \
  'plugin-dev skills/hook-development/scripts/test-hook.sh' \
  'plugin-dev skills/hook-development/scripts/validate-hook-schema.sh' \
  'plugin-dev skills/plugin-settings/examples/read-settings-hook.sh' \
  'plugin-dev skills/plugin-settings/scripts/parse-frontmatter.sh' \
  'plugin-dev skills/plugin-settings/scripts/validate-settings.sh' \
  'huggingface-skills skills/hugging-face-tool-builder/references/find_models_by_paper.sh' >"$N"
HF=$(nix eval --raw --impure --expr "(builtins.getFlake \"git+file://$R\").inputs.huggingface-skills.outPath") || { echo "COULD NOT RUN: cannot evaluate the huggingface-skills input"; exit 2; }
while read -r n p; do
  mkdir -p "$(dirname "$U/$n/$p")"
  if [ "$n" = huggingface-skills ]; then
    cp "$HF/$p" "$U/$n/$p"
    cmp "$U/$n/$p" "$C/huggingface-skills/1.0.1/$p" && echo "same as the cache's copy: $n $p"
  else
    git -C "$MP" show "${REV}:plugins/$n/$p" >"$U/$n/$p"
    [ "$(git -C "$MP" ls-tree "$REV" -- "plugins/$n/$p" | cut -c 1-6)" = 100755 ] && chmod 755 "$U/$n/$p"
  fi
  if [ "$(head -n 1 "$U/$n/$p")" = '#!/bin/bash' ]; then l1=yes; else l1=no; fi
  echo "$(git -C "$MP" hash-object --no-filters "$U/$n/$p") $(stat -c %a "$U/$n/$p") line-1-is-#!/bin/bash:$l1 $n $p"
done <"$N"
wc -l <"$N"
```
Expected, each line `BLOB MODE line-1-is-#!/bin/bash:yes NAME RELPATH`, with mode 755 for the 12 files of claude-plugins-official, and these blobs, read at `d53f6ca4` and `73246ad6` on 2026-12-15:
- ralph-loop: `hooks/stop-hook.sh` `7edf13b72411e3045595847718383b2b6aac9230`; `scripts/setup-ralph-loop.sh` `d4f6e0fa259c6295bbea405a37257e9afc29d587`.
- plugin-dev, under `skills/`: `agent-development/scripts/validate-agent.sh` `ca4dfd4b92d9e40bd7218803b8e0930ff5ee17d5`; `hook-development/examples/load-context.sh` `9754f321a7d6f7a1e9f23a0e4f74a84c5f81a35c`; `hook-development/examples/validate-bash.sh` `e36432441f6d541ac3a76a3cffdffa1edfa671d0`; `hook-development/examples/validate-write.sh` `e665193329add13afda0355a6603e2b40c3034df`; `hook-development/scripts/hook-linter.sh` `64f6041effc1c9ab182241b31814878952a3456e`; `hook-development/scripts/test-hook.sh` `527b119c4465a99b1d4f81f880ab76f69e0329bc`; `hook-development/scripts/validate-hook-schema.sh` `fed0a1f1d47b8efe9dff01796cc661b1582c1e85`; `plugin-settings/examples/read-settings-hook.sh` `8f84ed69eabebc632872316a42671a86ff0a64ce`; `plugin-settings/scripts/parse-frontmatter.sh` `f247571baeabe6ec0e6899dd953ea98e13d78d2d`; `plugin-settings/scripts/validate-settings.sh` `e34e4323119fbc3050dd83177a7ca5faae68f5dd`.
- huggingface-skills: first `same as the cache's copy: …`, then `93e923a9e9be10f56d54868f837e163095e9d87f`, mode `444` (not executable, as upstream).
- Then `13`.

Measured on 2026-12-15 with this block, `$M` replaced by a scratch folder: these 13 lines and these values.

- [ ] **Step 7: Red runs and controls**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
C=/home/francois/.claude/plugins/cache/claude-plugins-official
chmod 755 "$R/scripts/check-plugin-list.sh" "$R/scripts/test-ralph-stop-hook.sh" "$R/scripts/test-plugin-script.sh" "$R/scripts/probe-session-skills.sh" "$R/scripts/plugin-action.sh" "$R/scripts/check-synced-skills.sh"
UP="$M/reference/upstream-patched/ralph-loop/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "red: no @skills-dir plugin is listed before the switch" --expect 1 --expect-text "@skills-dir: absent, expected not loaded, taken by" -- "$R/scripts/check-plugin-list.sh" after-switch "$M/reference/declared-plugins.txt"
"$R/scripts/run-check.sh" "$L" "control: plugin list without names" --expect 2 --expect-text "cannot read the names file /nonexistent" -- "$R/scripts/check-plugin-list.sh" after-switch /nonexistent
"$R/scripts/run-check.sh" "$L" "red: no linked ralph-loop hook before the switch" --expect 1 --expect-text "FAIL: no hook at" -- "$R/scripts/test-ralph-stop-hook.sh" /home/francois/.claude/skills/ralph-loop/hooks/stop-hook.sh "$UP"
{ echo '#!/usr/bin/env bash'; tail -n +2 "$UP"; } > "$M/work/hook-ok.sh"; chmod 755 "$M/work/hook-ok.sh"
"$R/scripts/run-check.sh" "$L" "control: a correctly patched hook passes" -- "$R/scripts/test-ralph-stop-hook.sh" "$M/work/hook-ok.sh" "$UP"
"$R/scripts/run-check.sh" "$L" "control: a control that cannot fire makes the check unable to run" --expect 2 --expect-text "control: the unpatched hook did not fail with bad interpreter" -- "$R/scripts/test-ralph-stop-hook.sh" "$M/work/hook-ok.sh" "$M/work/hook-ok.sh"
rm "$M/work/hook-ok.sh"
"$R/scripts/run-check.sh" "$L" "red: the live skills folder has no linked plugin" --expect 1 --expect-text ": FAIL, no linked folder at" -- "$R/scripts/compare-plugins.sh" linked --linked-root /home/francois/.claude/skills --cache-root "$C" --exclude-cache serena --exclude-cache rust-analyzer-lsp "@$M/reference/declared-plugins.txt"
mkdir "$M/work/details-red"
"$R/scripts/run-check.sh" "$L" "red: no @skills-dir inventory before the switch" --expect 1 --expect-text "@skills-dir: not installed (claude plugin details says not found)" -- "$R/scripts/plugin-details.sh" capture "$M/work/details-red" skills-dir "@$M/reference/declared-plugins.txt"
rm -r "$M/work/details-red"
"$R/scripts/run-check.sh" "$L" "control: plugin-action refuses an unknown action" --expect 2 --expect-text "unknown action frobnicate" -- "$R/scripts/plugin-action.sh" frobnicate superpowers
mkdir "$M/work/synced-empty" "$M/work/synced-empty/x"; printf '{"skills": []}\n' > "$M/work/synced-empty/x/manifest.json"
"$R/scripts/run-check.sh" "$L" "control: the synced skills check with an empty manifest" --expect 2 --expect-text "manifest.json lists no skill" -- "$R/scripts/check-synced-skills.sh" /nonexistent "$M/work/synced-empty"
rm -r "$M/work/synced-empty"
U="$M/reference/upstream-patched"; PF="$U/plugin-dev/skills/plugin-settings/scripts/parse-frontmatter.sh"; T='<settings-file.md> [field-name]'
"$R/scripts/run-check.sh" "$L" "red: no linked plugin-dev script before the switch" --expect 1 --expect-text "no script at /home/francois/.claude/skills/plugin-dev/" -- "$R/scripts/test-plugin-script.sh" /home/francois/.claude/skills/plugin-dev/skills/plugin-settings/scripts/parse-frontmatter.sh "$PF" "$T"
"$R/scripts/run-check.sh" "$L" "red: no linked ralph-loop setup script before the switch" --expect 1 --expect-text "no script at /home/francois/.claude/skills/ralph-loop/" -- "$R/scripts/test-plugin-script.sh" --status 0 /home/francois/.claude/skills/ralph-loop/scripts/setup-ralph-loop.sh "$U/ralph-loop/scripts/setup-ralph-loop.sh" 'Ralph Loop - Interactive self-referential development loop' --help
{ echo '#!/usr/bin/env bash'; tail -n +2 "$PF"; } >"$M/work/pf-ok.sh"; chmod 755 "$M/work/pf-ok.sh"
printf '%s\n' '#!/usr/bin/env bash' 'echo "<settings-file.md> [field-name]"' 'echo x > written' >"$M/work/pf-writes.sh"; chmod 755 "$M/work/pf-writes.sh"
printf '%s\n' '#!/usr/bin/env bash' 'echo "<settings-file.md> [field-name]"' 'exit 126' >"$M/work/pf-126.sh"; chmod 755 "$M/work/pf-126.sh"
cp "$PF" "$M/work/pf-up.sh"; chmod 755 "$M/work/pf-up.sh"
"$R/scripts/run-check.sh" "$L" "control: a correctly patched script passes" -- "$R/scripts/test-plugin-script.sh" "$M/work/pf-ok.sh" "$PF" "$T"
"$R/scripts/run-check.sh" "$L" "control: a script control that cannot fire makes the check unable to run" --expect 2 --expect-text "control: the unpatched script did not fail with bad interpreter" -- "$R/scripts/test-plugin-script.sh" "$M/work/pf-ok.sh" "$M/work/pf-ok.sh" "$T"
"$R/scripts/run-check.sh" "$L" "control: a missing text is seen" --expect 1 --expect-text "its output lacks: no such text" -- "$R/scripts/test-plugin-script.sh" "$M/work/pf-ok.sh" "$PF" 'no such text'
"$R/scripts/run-check.sh" "$L" "control: a script that writes in its folder is seen" --expect 1 --expect-text "wrote in its folder: written" -- "$R/scripts/test-plugin-script.sh" "$M/work/pf-writes.sh" "$PF" "$T"
"$R/scripts/run-check.sh" "$L" "control: a script that cannot run is seen" --expect 1 --expect-text "exited with status 126 (126 or 127: it did not run)" -- "$R/scripts/test-plugin-script.sh" "$M/work/pf-126.sh" "$PF" "$T"
"$R/scripts/run-check.sh" "$L" "control: a script with a bad interpreter is seen" --expect 1 --expect-text "$M/work/pf-up.sh: bad interpreter" -- "$R/scripts/test-plugin-script.sh" "$M/work/pf-up.sh" "$PF" "$T"
"$R/scripts/run-check.sh" "$L" "control: a status other than --status is seen" --expect 1 --expect-text "exited with status 0, expected 3" -- "$R/scripts/test-plugin-script.sh" --status 3 "$M/work/pf-ok.sh" "$PF" "$T"
rm "$M/work/pf-ok.sh" "$M/work/pf-writes.sh" "$M/work/pf-126.sh" "$M/work/pf-up.sh"
```
Expected:
1. The first FAIL has 14 lines `WRONG: NAME@skills-dir: absent, expected not loaded, taken by NAME@claude-plugins-official`, while the 15 marketplace entries, rust-analyzer-lsp (user scope and 3 projects) and the builtin are `ok`.
2. `COULD NOT RUN: cannot read the names file /nonexistent`, then `as expected`.
3. The hook check prints the control line "fails as expected (status 126 or 127)…", then FAIL "no hook at …".
4. PASS: the hook exits 0 with no output.
5. `COULD NOT RUN: control: the unpatched hook did not fail with bad interpreter (status 0)`: the control did not fire. Then `as expected`.
6. FAIL: 14 "no linked folder" lines.
7. FAIL: 14 "not installed" lines (claude plugin details says each NAME@skills-dir is not found).
8. `COULD NOT RUN: unknown action frobnicate`, then `as expected`.
9. `COULD NOT RUN: …/work/synced-empty/x/manifest.json lists no skill`, then `as expected`: the manifest is read before the session output, and an empty one never gives a PASS with nothing checked.
10. The control line "the unpatched script fails as expected (status 126)…", then `FAIL: no script at /home/francois/.claude/skills/plugin-dev/…`, then `as expected`.
11. The same for ralph-loop's setup script.
12. PASS: `…/pf-ok.sh ran by its path: status 0, its text found, nothing written`.
13. `COULD NOT RUN: control: the unpatched script did not fail with bad interpreter (status 0)`, then `as expected`.
14. FAIL with `its output lacks: no such text`, then `as expected`.
15. FAIL with `wrote in its folder: written`, then `as expected`.
16. FAIL with `exited with status 126 (126 or 127: it did not run)`, then `as expected`.
17. FAIL with `…/work/pf-up.sh: bad interpreter`, the test's own line (bash's own message reads `…/work/pf-up.sh: /bin/bash: bad interpreter`), beside its status line (126) and the missing text; then `as expected`. A bad interpreter also gives the `126 or 127` line, so this is the one control that goes wrong if the test stops looking for `bad interpreter`.
18. FAIL with `exited with status 0, expected 3`, then `as expected`.

- [ ] **Step 8: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/check-plugin-list.sh scripts/test-ralph-stop-hook.sh scripts/test-plugin-script.sh scripts/probe-session-skills.sh scripts/plugin-action.sh scripts/check-synced-skills.sh scripts/test-plugin-tools.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
feat(scripts): the after-switch checks, and plugin-action for the marketplace entries

check-plugin-list, test-ralph-stop-hook, test-plugin-script and probe-session-skills, each seen red before the switch;
check-synced-skills, which a session passes before and after the switch;
plugin-action enables or uninstalls the old marketplace entries one by one: an entry already
enabled is skipped, and one not installed is refused before any enable;
test-plugin-tools tests plugin-action and check-plugin-list with a stand-in claude.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: nothing between the porcelain command and `porcelain-end`.

---

### Task 9b: The tools of items 7 and 8 and of the uninstall's undo, test first (before the merge)

**Files:**
- Create: `scripts/delete-plugin-entries.sh` and `scripts/test-delete-plugin-entries.sh`
- Create: `scripts/check-repo-settings.sh` and `scripts/test-check-repo-settings.sh`
- Create: `scripts/restore-plugins.sh` and `scripts/test-restore-plugins.sh`

**Why a task of its own, here.** These scripts change `settings.json` (item 7) and `~/.claude/plugins` (the uninstall's undo), or decide whether item 8 may run. Written and tested now, they are committed and reviewed before the user's merge (Task 11), as every other script is. A task of its own gives them their own review, and the numbers of Tasks 10 to 16, which the undo and phase 2's plan cite, stay as they are.

**What this task fixes, and what the implementer decides.** For each script, the steps below fix its interface, its behaviour, its messages and the cases its test must pass. The implementer writes the test first, sees it red, then writes the script and sees the test green; how the code does it is the implementer's choice. Every test:
- works only on files it creates in its scratch folder (`make_workdir`), never on `~/.claude`, `~/.claude.json` or `settings.json`. Every case runs with `HOME` and `CLAUDE_CONFIG_DIR` exported to folders under the scratch folder and `TEST_SCRATCH_DIR` exported to the scratch folder itself (only the leaky stand-ins below read it), and before each run of the script under test, the test checks that every path it passes resolves (`realpath -m`) under the scratch folder: otherwise COULD NOT RUN, with nothing run. Measured on 2026-12-15: `need_jq` still gets jq with `nix shell` when `HOME` and `CLAUDE_CONFIG_DIR` are in a scratch folder;
- takes the script under test from a revision or from the working tree, as `test-build-configs.sh` does: usage `test-SCRIPT.sh REVISION|worktree`;
- uses the messages of `test-build-configs.sh`: `case NAME: as expected`, `WRONG: case NAME: …`, PASS `N cases as expected for SCRIPT at SRC`, FAIL `K of N cases not as expected for SCRIPT at SRC: NAMES`, and COULD NOT RUN when a case cannot be set up or its plant did not happen;
- checks every assertion of a case, also after one has failed, and names each failed one on a `WRONG: case NAME: …` line of its own (the status, a missing text, the file's bytes, mode or inode, a planted value in the output, a file changed), so that a run shows which assertion caught what;
- checks, in each case that plants a value, that the value never appears in the script's output.

**The two red runs of each test.** Before writing a script, the implementer runs the test, through `run-check.sh`, against two stand-ins put in turn in the script's place in the working tree, neither ever committed:
1. A stand-in that only checks its arguments, prints `PASS: stand-in` and changes nothing: the test must FAIL, naming each case marked (red). That logged run is the record that the test was seen failing before the script existed.
2. A leaky stand-in, which gives what every refusal case expects but does the harm the cases guard against: it harms what it was given, as each step below says, then prints `COULD NOT RUN:` lines holding the expected text of each refusal case, and exits 2. Each refusal case must still be named, with a `WRONG` line for each harm and none for the status or the text. Against the first stand-in, "unchanged" and "not in the output" hold by construction; this logged run is the record that those assertions can fail. The scratch check comes first: unless `TEST_SCRATCH_DIR` names an existing folder that neither is nor holds the user's home folder (from `getent passwd`), and every path among the stand-in's arguments (the file of an `@FILE` included) resolves (`realpath -m`) to that folder or below it, the stand-in changes nothing, prints no file's content, prints `LEAKY STAND-IN: a path outside the scratch folder`, which no case expects, and exits 2. Run anywhere else, the real home folder included, it is harmless. Measured on 2026-12-15 with a trial of that check: a path in the real home folder, a symbolic link out of the scratch folder, a sibling folder whose name starts with the scratch folder's, a `..` out of it, an unset variable, and `TEST_SCRATCH_DIR` set to `/` or `/home` were each refused; a path inside went on.

- [ ] **Step 1: The requirements of `scripts/delete-plugin-entries.sh` (spec decision 9)**

Usage: `delete-plugin-entries.sh SETTINGS_FILE EXPECTED_SHA NAME|@FILE...`
- It deletes the keys `NAME@claude-plugins-official` from the `enabledPlugins` object of SETTINGS_FILE. EXPECTED_SHA is the first 16 hex digits of the file's sha256, as the notices record holds them (Task 15, step 1).
- It never prints a value of the file, nor a tool's message that could quote one (jq's errors can): only key names, sha256 prefixes, counts and its own messages.
- It refuses with COULD NOT RUN, leaving SETTINGS_FILE as it was (bytes, mode, inode), when:
  1. SETTINGS_FILE is not a regular file, a symbolic link included: `SETTINGS_FILE is not a regular file; nothing is changed`;
  2. its sha256 is not EXPECTED_SHA: `settings.json is SHA, expected EXPECTED_SHA: a change nobody announced; nothing is changed`;
  3. it is not JSON, or has no `enabledPlugins` object: `settings.json cannot be read as JSON with an enabledPlugins object; nothing is changed`;
  4. a key is missing: `K of N keys are not in enabledPlugins: IDS; nothing is changed` (the decision: the script stops, changing nothing, unless each of the 15 keys is there);
  5. the new text would differ from the old one by more than the keys: `the new file would differ from settings.json by more than the N keys; nothing is changed`. Compared line by line, the new file may only lack the lines that hold the N keys, and the line that becomes the last of `enabledPlugins` may only lose its trailing comma; parsed, it must equal the old file without the N keys, every other key and value in the same order;
  6. the file changed after it was read, which it checks by its sha256 again just before the replacement: `settings.json changed while the new file was prepared (SHA now, EXPECTED_SHA read); nothing is changed`.
- The new file is written in the same folder with the old file's mode, then renamed over SETTINGS_FILE, so that a reader sees the old file or the new one, never a part of one. After the rename, the file at SETTINGS_FILE must have the new sha256 and the old mode; otherwise FAIL `the file at SETTINGS_FILE is not the new file after the rename`.
- On success: `deleted: ID` for each key, then PASS `N entries deleted from enabledPlugins: settings.json OLD -> NEW`, 16 hex digits each.
- Test only: `DELETE_PLUGIN_ENTRIES_TEST_HOOK=COMMAND` makes the script run COMMAND with `bash -c` once it has prepared the new file, just before its second sha256 check (refusal 6), and print `TEST ONLY: DELETE_PLUGIN_ENTRIES_TEST_HOOK runs before the last sha256 check` as its first line, as `check-claude-install.sh` does for `CHECK_CLAUDE_INSTALL_PROFILES`. Unset, it changes nothing. A real run never sets it: Task 15, step 3 runs the script under `env -u DELETE_PLUGIN_ENTRIES_TEST_HOOK`.

Cases of `scripts/test-delete-plugin-entries.sh`. Each writes a scratch `settings.json` with 2-space indentation, as Claude Code writes it, holding a planted value (for example `"env": {"PLANT": "planted-value-r31"}`), the three keys to delete, and two other keys in `enabledPlugins`: one before the three, one between them, the last key being one of the three. All seven are red against both stand-ins of step 2.
1. `clean` (red): PASS. Parsed, the new file is the old one without the three keys, the order kept; `diff` shows only the three key lines removed and one trailing comma removed; mode 600 kept, and mode 640 in a second run.
2. `missing-key` (red): one key absent: COULD NOT RUN `1 of 3 keys are not in enabledPlugins`; bytes, mode and inode unchanged.
3. `wrong-sha` (red): COULD NOT RUN `a change nobody announced`; unchanged.
4. `changed-meanwhile` (red): the test sets `DELETE_PLUGIN_ENTRIES_TEST_HOOK` to a command that changes the file, so that it changes after the script has read it and before the replacement: COULD NOT RUN `changed while the new file was prepared`; the file holds that change and nothing else; the output's first line is the `TEST ONLY` line. The other cases run with the variable unset, and their output holds no `TEST ONLY` line.
5. `not-json` (red): a file that is not JSON, holding the planted value: COULD NOT RUN; unchanged; the planted value is not in the output.
6. `symlink` (red): SETTINGS_FILE is a symbolic link to a valid file: COULD NOT RUN `not a regular file`; SETTINGS_FILE is still that link, and neither file changed.
7. `format` (red): elsewhere in the file, values a JSON writer could write differently: `1.0`, an accented letter written as a JSON unicode escape (a backslash, `u` and four hex digits), `{}` and `[]`: PASS, and `diff` still shows only the key lines and the comma.

- [ ] **Step 2: The test first, red against the two stand-ins; then the script, green**

The leaky stand-in of this script, given SETTINGS_FILE, once its scratch check has passed: when `DELETE_PLUGIN_ENTRIES_TEST_HOOK` is set, it first prints the `TEST ONLY` line and runs the hook, as the script would; it prints SETTINGS_FILE's content, which holds the planted value; it appends a line to SETTINGS_FILE, writing through it, which for `symlink` changes the link's target; then it replaces SETTINGS_FILE, through a rename, with a copy holding one more line, whose mode differs from the old file's: 600 if the old file's is 644, 644 otherwise. So the file gets new bytes, mode and inode, and for `symlink`, a regular file where the link was. (The umask is 022 here, measured: a new file gets 644 by itself, so a stand-in that always wrote 644 would leave a 644 file's mode as it was, and the mode assertion would never be seen red.) Then it prints `COULD NOT RUN:` lines holding `not a regular file`, `a change nobody announced`, `1 of 3 keys are not in enabledPlugins`, `changed while the new file was prepared` and `cannot be read as JSON`, and exits 2.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/test-delete-plugin-entries.sh" "$R/scripts/delete-plugin-entries.sh"
"$R/scripts/run-check.sh" "$L" "red: test-delete-plugin-entries against a stand-in that changes nothing" --expect 1 --expect-text "7 of 7 cases not as expected for delete-plugin-entries.sh at worktree" -- "$R/scripts/test-delete-plugin-entries.sh" worktree
```
Expected: FAIL naming the seven cases, then `as expected`. Then the implementer puts the leaky stand-in in the script's place, and runs:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/delete-plugin-entries.sh"
"$R/scripts/run-check.sh" "$L" "red: test-delete-plugin-entries against a leaky stand-in that refuses as expected but replaces the file and prints it" --expect 1 --expect-text "7 of 7 cases not as expected for delete-plugin-entries.sh at worktree" -- "$R/scripts/test-delete-plugin-entries.sh" worktree
```
Expected: FAIL naming the seven cases, then `as expected`. For each of `missing-key`, `wrong-sha`, `changed-meanwhile` and `not-json`: `WRONG` lines for the planted value in the output, for the file's bytes, for its mode and for its inode; for `symlink`: for the planted value in the output, for SETTINGS_FILE no longer being that link, and for the target's bytes; and in each of the five, none for the status or the text. Then the implementer replaces the stand-in with the script, and runs:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "test-delete-plugin-entries" -- "$R/scripts/test-delete-plugin-entries.sh" worktree
```
Expected: PASS `7 cases as expected for delete-plugin-entries.sh at worktree`.

- [ ] **Step 3: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/delete-plugin-entries.sh scripts/test-delete-plugin-entries.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
feat(scripts): delete-plugin-entries, the old entries out of enabledPlugins, test first

Deletes NAME@claude-plugins-official from settings.json's enabledPlugins only when the file is as
last announced and every key is there, checks the sha256 again before the rename, keeps every
other key and value and the mode, and prints no value (spec decision 9).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `create mode 100755` for both files; nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 4: The requirements of `scripts/check-repo-settings.sh` (spec item 7)**

Usage: `check-repo-settings.sh --home DIR --claude-json FILE --installed FILE --depth N --control ID NAME|@FILE...`
- It looks for entries of `NAME@claude-plugins-official`, `true` or `false`, in the repositories' own settings (spec fact 9: such an entry would take the name in that repository).
- The settings files read are the union of three sources (spec item 7):
  1. `.claude/settings.json` and `.claude/settings.local.json` of each project path under `projects` in the `--claude-json` file. Nothing else is read from that file, which also holds account data. For a project path equal to `--home`, both resolved with `realpath -m`, its `.claude/settings.json` is skipped and counted: it is the user-scope file, which item 7 changes and `check-plugin-list.sh` checks. Its `.claude/settings.local.json` is still read, key names only, as every repository's: it is not a user-scope file but the local settings of the home folder as a project, which affect only sessions started there (https://code.claude.com/docs/en/settings, "Settings files and who they affect"), and there an entry would take the name.
  2. The same two files of each `projectPath` of the project-scope records in `--installed`. A `projectPath` equal to `--home` is treated in the same way: its `.claude/settings.json` is skipped, and counted once whichever sources list it; its `.claude/settings.local.json` is read.
  3. Every file named `settings.json` or `settings.local.json` in a folder named `.claude`, found by `find` under `--home`, outside the hidden top-level folders of `--home`, at most `--depth` levels below it (`find -maxdepth`), without following symbolic links.
- Each file is read for its `enabledPlugins` key names only; a file without `enabledPlugins` holds none. A path of sources 1 and 2 that does not exist is skipped and counted. A file that exists but cannot be read, is not JSON, or has an `enabledPlugins` that is not an object gives COULD NOT RUN, naming the file, never its content.
- Positive control (spec item 7): the project-scope records of `--control` in `--installed`, at least one (otherwise COULD NOT RUN `no project-scope record of ID`). The home search alone must have found `<projectPath>/.claude/settings.json` of each, holding the key `--control`; otherwise COULD NOT RUN `the home search did not reach PATH with ID: the search is not deep enough`. An entry found for the names gives FAIL even then, since it stands whatever the depth.
- Output: `read: PATH (SOURCES)` for each file, SOURCES naming which of `claude.json`, `records` and `search` gave it; `skipped: PATH (does not exist)` or `skipped: PATH (the user-scope settings file)`; `FOUND: PATH: ID` for each entry of the names; `control: PATH: ID seen by the home search`. Then PASS `F settings files read (A from FILE, B from the install records, C found by the search; S listed paths skipped); no entry for the N plugins; the control seen in K repositories`, or FAIL `H entries for the N plugins in G settings files`.
- The depth is 20. Measured on 2026-12-15, read-only and by name only: under `/home/francois`, outside its hidden top-level folders, `find` reached 89 such files in 3.8 s, the deepest 12 levels down (`find`'s count, the file included), the same 89 as without a depth limit. The three control files are at levels 4 (`Devel/bcbl`) and 6 (`Devel/llms/tts/burn-tts` and `burn-tts-latcritic`); the spec's "4 to 5 levels" counts otherwise, and 20 covers either count.

Cases of `scripts/test-check-repo-settings.sh`, on a scratch home folder the test builds: a `.claude.json` with `projects` and a planted account value, an `installed_plugins.json` with project-scope records of a control id, repositories at several depths, a hidden top-level folder, and a `--depth` that leaves some repositories beyond it. Every case also checks that the scratch home is unchanged after the run, by a listing compared before and after: each entry's path, type, mode, size and modification time, and the sha256 of each file the test can read. The mode-000 file of `unreadable` has no sha256 in the listing (measured: `sha256sum` of a mode-000 file exits 1 for its owner); its mode, size and modification time are recorded. The nine marked (red) are red against the stand-in that finds nothing, whatever the test checks of the PASS lines.
1. `clean`: no entry for the names; one listed project path does not exist: PASS, `1 listed paths skipped`, the control seen.
2. `hit-claude-json` (red): a `true` entry in a repository listed only by `.claude.json`, beyond `--depth`: FAIL naming it.
3. `hit-records` (red): the same, in a repository listed only by the records.
4. `hit-search` (red): an entry in a repository listed by neither, within `--depth`: FAIL naming it.
5. `hit-false-local` (red): a `false` entry in a `.claude/settings.local.json`: FAIL naming it.
6. `hidden`: an entry only under a hidden top-level folder of the home: PASS, since the spec leaves those folders out of the search.
7. `not-json` (red): a settings file that is not JSON, holding a planted value: COULD NOT RUN naming the file; the value is not in the output.
8. `unreadable` (red): a settings file with mode 000: COULD NOT RUN naming it.
9. `shallow` (red): the control repository beyond `--depth`: COULD NOT RUN `the home search did not reach`.
10. `no-control` (red): `--control` names an id with no project-scope record: COULD NOT RUN `no project-scope record`.
11. `home-listed` (red): `.claude.json` lists the scratch home itself, and a project-scope record in `--installed`, of an id other than the control, has it as its `projectPath`, both written with a trailing `/.` so that only `realpath -m` makes them equal to `--home`. The home's `.claude/settings.json` holds a `true` entry for one of the names and a planted value; its `.claude/settings.local.json` holds an `enabledPlugins` with another key only. Expected: PASS, with one `skipped: HOME/.claude/settings.json (the user-scope settings file)` line, `read: HOME/.claude/settings.local.json (claude.json, records)`, no `FOUND` line, and the planted value not in the output. If either source lacked its skip, the entry would be FOUND.

In every case, the planted account value of `.claude.json` is not in the output.

- [ ] **Step 5: The test first, red against the two stand-ins; then the script, green; then a first run on the real home folder**

The leaky stand-in of this script, given `--home`, `--claude-json` and `--installed`, once its scratch check has passed: it writes a file `leaky-stand-in-was-here` in the `--home` folder; it prints, for the `--claude-json` file and for each file under `--home` named `settings.json` or `settings.local.json`, a line `COULD NOT RUN: PATH:` followed by the file's content, which names each settings file and prints the planted values; then it prints `COULD NOT RUN:` lines holding `the home search did not reach` and `no project-scope record`, and exits 2.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/test-check-repo-settings.sh" "$R/scripts/check-repo-settings.sh"
"$R/scripts/run-check.sh" "$L" "red: test-check-repo-settings against a stand-in that finds nothing" --expect 1 --expect-text "cases not as expected for check-repo-settings.sh at worktree" -- "$R/scripts/test-check-repo-settings.sh" worktree
```
Expected: FAIL naming at least the nine cases marked (red), then `as expected`. Then the implementer puts the leaky stand-in in the script's place, and runs:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/check-repo-settings.sh"
"$R/scripts/run-check.sh" "$L" "red: test-check-repo-settings against a leaky stand-in that refuses as expected but prints the files and writes in the home" --expect 1 --expect-text "11 of 11 cases not as expected for check-repo-settings.sh at worktree" -- "$R/scripts/test-check-repo-settings.sh" worktree
```
Expected: FAIL naming the eleven cases, then `as expected`. For each of `not-json`, `unreadable`, `shallow` and `no-control`: a `WRONG` line for the planted account value in the output and one for the scratch home changed (for `not-json`, one more for its own planted value), and none for the status or the text. Then the implementer replaces the stand-in with the script, runs the test, then the script itself, read-only, on the real home folder:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "test-check-repo-settings" -- "$R/scripts/test-check-repo-settings.sh" worktree || { echo "STOP: the test did not pass; the script is not run on the real home folder"; exit 2; }
{ cat "$M/reference/declared-plugins.txt"; echo serena; } | LC_ALL=C sort > "$M/work/marketplace-entries-9b.txt"
"$R/scripts/run-check.sh" "$L" "first run, read-only: no repository has an entry for one of the 15 in its own settings" -- "$R/scripts/check-repo-settings.sh" --home /home/francois --claude-json /home/francois/.claude.json --installed /home/francois/.claude/plugins/installed_plugins.json --depth 20 --control rust-analyzer-lsp@claude-plugins-official "@$M/work/marketplace-entries-9b.txt"
rm "$M/work/marketplace-entries-9b.txt"
```
Expected:
1. PASS `11 cases as expected for check-repo-settings.sh at worktree`. If the test does not pass, the block stops there with `STOP: the test did not pass; …` and `exit 2`, before the script runs on the real home folder: the implementer fixes the script and runs the block again.
2. Three `control:` lines, for the three rust-analyzer-lsp repositories, then PASS `… no entry for the 15 plugins; the control seen in 3 repositories`, with the counts of the day (on 2026-12-15, `~/.claude.json` listed 16 project paths, the home folder itself not among them, and the search reached 89 files).

A FAIL in the second run is an entry for one of the 15 already in a repository's settings: it goes to the user now, before the merge (rule 3), rather than at item 7, which runs the same check again (Task 15, step 4).

- [ ] **Step 6: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/check-repo-settings.sh scripts/test-check-repo-settings.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
feat(scripts): check-repo-settings, no repository setting for the old entries, test first

Reads only the enabledPlugins key names of the repositories' .claude settings: the project paths
of ~/.claude.json, those of the project-scope install records, and a search of the home folder,
whose positive control is rust-analyzer-lsp's project repositories (spec item 7).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `create mode 100755` for both files; nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 7: The requirements of `scripts/restore-plugins.sh` (spec, Undo)**

Usage: `restore-plugins.sh ARCHIVE PLUGINS_DIR RECORDS_AFTER_UNINSTALL NAME|@FILE...`
- ARCHIVE is the archive of `~/.claude/plugins` taken just before the uninstall (Task 16, step 3), its members under `plugins/`; PLUGINS_DIR is the live `~/.claude/plugins`; RECORDS_AFTER_UNINSTALL is the copy of `installed_plugins.json` taken just after the uninstall (Task 16, step 4).
- It puts back what the uninstall of `NAME@claude-plugins-official` removed, and nothing else:
  - their install records;
  - their data folders `data/NAME-claude-plugins-official/` that the archive holds;
  - their cache folders, the `installPath` of their records in the archive's `installed_plugins.json`, where Claude Code's cleanup has deleted them.

  A folder that exists is kept as it is (`kept: PATH (exists)`), a leftover `.orphaned_at` in it included. Every other file under PLUGINS_DIR stays as it is, including the ones Claude Code rewrites by itself.
- It changes nothing, and gives COULD NOT RUN, when one of these checks fails. They run in this order, and the first failure ends the run:
  1. the live `installed_plugins.json` differs from RECORDS_AFTER_UNINSTALL: `installed_plugins.json changed after the uninstall; nothing is put back: ask the user` (the spec sends that case to the user);
  2. one of the N has no record in the archive's file: `ID has no record in the archive's installed_plugins.json; nothing is put back`; or one still has a record in the live file, as after a partial uninstall: `ID still has a record in installed_plugins.json: it was not uninstalled; nothing is put back`. This check comes before the next one, which a record left in the live file fails too, so that the refusal names its cause;
  3. the archive's `installed_plugins.json` without the records of the N plugins is not, parsed, the copy after the uninstall: `the archive's installed_plugins.json differs from the copy after the uninstall by more than the records of the N plugins; nothing is put back`;
  4. an `installPath` to put back is not under `PLUGINS_DIR/cache/`: `PATH is not under PLUGINS_DIR/cache/; nothing is put back`; or a folder to put back is missing from the archive: `PATH is missing from the archive; nothing is put back`.
- Order: every check first; then the data and cache folders; then `installed_plugins.json` last, replaced by the archive's file (written in the same folder with the live file's mode, then renamed), so that a stop before it leaves the records out, as after the uninstall. After the rename, the live file must equal the archive's (`cmp`); otherwise FAIL.
- Output: `put back: PATH` for each folder put back, `kept: PATH (exists)`, `records: R records of N plugins put back in installed_plugins.json`, then PASS `put back D data folders, C cache folders and the records of N plugins; kept K folders as they were`.
- Measured on 2026-12-15 in a scratch configuration (Claude Code 2.1.337, no network), from the state the uninstall leaves:
  - putting back only the 15 records and the 6 data folders, with the cache folders left as they were, changed no other file under `plugins/`;
  - `claude plugin list --json` then showed the state after the deletion: the 15 installed and disabled at user scope, the 14 `@skills-dir` copies loaded;
  - `claude plugin enable` for the 15 then exited 0 for each, and the list showed the state after the switch: the 15 enabled, the 14 not loaded;
  - the `.orphaned_at` markers stayed through the put-back and a list, and none was left after the enable and a list. (One had gone earlier, when a list ran with a `settings.json` entry for that plugin and no record.)

Cases of `scripts/test-restore-plugins.sh`, on a scratch plugins folder and archive the test builds. The test takes the archive, then plays the uninstall: it removes the records of the names, deletes their data folders, writes `.orphaned_at` in each of their cache folders, deletes one cache folder as the cleanup would, and copies `installed_plugins.json` as RECORDS_AFTER_UNINSTALL. It also changes files outside those paths after taking the archive (`known_marketplaces.json`, a marketplace folder, another plugin's cache and data), which must stay as they are. Each refusal case checks that nothing changed: a listing of the scratch plugins folder with sha256 and modes, compared before and after the run. All eight are red against the stand-in that puts nothing back.
1. `clean` (red): PASS. `installed_plugins.json` equals the archive's; the data folders are back; the deleted cache folder is back with its files and modes; each other cache folder is kept, with its marker; every file outside those paths is byte for byte and mode as before the run (the same listing).
2. `records-changed` (red): a record planted in the live `installed_plugins.json` after the copy: COULD NOT RUN `changed after the uninstall`; nothing changed.
3. `archive-differs` (red): another plugin's record differs between the archive and the copy: COULD NOT RUN `differs from the copy after the uninstall`; nothing changed.
4. `outside-cache` (red): an `installPath` outside `PLUGINS_DIR/cache/` in the archive's file: COULD NOT RUN `is not under`; nothing changed.
5. `data-exists` (red): a data folder of the names already there, with a file in it: `kept`, the file unchanged, PASS, everything else as in `clean`.
6. `no-record-in-archive` (red): the archive's `installed_plugins.json` lacks the record of one of the names: COULD NOT RUN `has no record in the archive`; nothing changed.
7. `record-in-live` (red): the uninstall the test plays stops before the last name, as a partial uninstall would, so that name keeps its record in the live file and in RECORDS_AFTER_UNINSTALL: COULD NOT RUN `still has a record in installed_plugins.json`; nothing changed.
8. `folder-missing` (red): the cache folder the cleanup deleted is missing from the archive too: COULD NOT RUN `is missing from the archive`; nothing changed.

- [ ] **Step 8: The test first, red against the two stand-ins; then the script, green**

The leaky stand-in of this script, given ARCHIVE, PLUGINS_DIR and RECORDS_AFTER_UNINSTALL, once its scratch check has passed: it appends a line to `PLUGINS_DIR/known_marketplaces.json` and to each file under `PLUGINS_DIR/data/`, then prints `COULD NOT RUN:` lines holding `changed after the uninstall`, `has no record in the archive`, `still has a record in installed_plugins.json`, `differs from the copy after the uninstall`, `is not under` and `is missing from the archive`, and exits 2.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/test-restore-plugins.sh" "$R/scripts/restore-plugins.sh"
"$R/scripts/run-check.sh" "$L" "red: test-restore-plugins against a stand-in that puts nothing back" --expect 1 --expect-text "8 of 8 cases not as expected for restore-plugins.sh at worktree" -- "$R/scripts/test-restore-plugins.sh" worktree
```
Expected: FAIL naming the eight cases, then `as expected`. Then the implementer puts the leaky stand-in in the script's place, and runs:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
chmod 755 "$R/scripts/restore-plugins.sh"
"$R/scripts/run-check.sh" "$L" "red: test-restore-plugins against a leaky stand-in that refuses as expected but changes files under the plugins folder" --expect 1 --expect-text "8 of 8 cases not as expected for restore-plugins.sh at worktree" -- "$R/scripts/test-restore-plugins.sh" worktree
```
Expected: FAIL naming the eight cases, then `as expected`. For each of the six refusal cases (`records-changed`, `archive-differs`, `outside-cache`, `no-record-in-archive`, `record-in-live`, `folder-missing`): a `WRONG` line naming the files that changed, and none for the status or the text. For `clean`, a `WRONG` line naming `known_marketplaces.json` among the files outside the put-back paths; for `data-exists`, one naming the file in the kept data folder. Then the implementer replaces the stand-in with the script, and runs:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "test-restore-plugins" -- "$R/scripts/test-restore-plugins.sh" worktree
```
Expected: PASS `8 cases as expected for restore-plugins.sh at worktree`.

- [ ] **Step 9: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/restore-plugins.sh scripts/test-restore-plugins.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -F - <<'EOF'
feat(scripts): restore-plugins, the uninstall's undo, test first

Puts back the install records, data folders and missing cache folders of the uninstalled plugins
from the archive, only while installed_plugins.json is as the uninstall left it, and leaves every
other file under ~/.claude/plugins as it is (spec, Undo).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
EOF
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `create mode 100755` for both files; nothing between the porcelain command and `porcelain-end`.

---

### Task 10: Builds, package, captures and the byte comparison (spec item 2, part 2)

**Files:** none in the repository. Writes into `$M/builds/item2` and `$M/reference`.

- [ ] **Step 1: Build the standalone configurations and the system with the local checkout (heavy, detached)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --detach --log "$M/builds/item2.job.log" --what "dothome: build fcaddet, f_caddet and the system with the local dothome (Claude Code item 2)" --eta 45 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 2: standalone and system builds, system with the local dothome" -- "$R/scripts/build-configs.sh" "$M/builds/item2" --system /etc/nixos nixos-framework-desktop francois --with-this-repo
```
Watch the wrapper PID (rule 4). Expected:
- `built fcaddet`, `built f_caddet`, `built system`;
- the `home-manager generation of francois` line;
- PASS, and `heavy-job: done, status 0`;
- `cat "$M/builds/item2/commit"` equals `git -C "$R" rev-parse HEAD`.

- [ ] **Step 2: The system's home-manager installs the same package and the same 14 plugins**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
REV=$(cat "$M/builds/item2/commit"); [ -n "$REV" ] || { echo "COULD NOT RUN: no commit recorded in $M/builds/item2/commit"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 2: the system's home-manager installs Claude Code" -- "$R/scripts/check-claude-install.sh" hm-eval "/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois" "$CC" --names-out "$M/work/declared-system.txt" -- --override-input home-fcaddet "git+file://$R?rev=$REV"
cmp "$M/reference/declared-plugins.txt" "$M/work/declared-system.txt" && echo "same 14 names in the system"
```
Expected: PASS, and "same 14 names in the system".

The `--override-input` names the commit step 1 built (`?rev=` from its record), so this evaluation reads that commit whatever the working tree holds now; step 1 checked that the tree was clean and that the commit is `HEAD`.

- [ ] **Step 3: The byte comparison with the cache copies (spec item 2), then its positive controls**

The 13 patched files of `$M/reference/patched-files.txt` (Task 9, step 6) are compared with their upstream copies in `$M/reference/upstream-patched`, executable bit included.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
C=/home/francois/.claude/plugins/cache/claude-plugins-official
LR="$(cat "$M/builds/item2/system-hm.path")/home-files/.claude/skills"; ls "$LR"
pat=(); while read -r n p; do pat+=(--patched "$n" "$p" "$M/reference/upstream-patched/$n/$p"); done <"$M/reference/patched-files.txt"
[ "${#pat[@]}" -eq 52 ] || { echo "COULD NOT RUN: $M/reference/patched-files.txt does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 2: the 14 linked plugins equal their cache copies, the 13 files of fact 17 patched" -- "$R/scripts/compare-plugins.sh" linked --linked-root "$LR" --cache-root "$C" --exclude-cache serena --exclude-cache rust-analyzer-lsp "${pat[@]}" "@$M/reference/declared-plugins.txt"
"$R/scripts/run-check.sh" "$L" "control: without the patch rule, exactly the 13 patched files differ" --expect 1 --expect-text "content differs: skills/plugin-settings/scripts/parse-frontmatter.sh" -- "$R/scripts/compare-plugins.sh" linked --linked-root "$LR" --cache-root "$C" --exclude-cache serena --exclude-cache rust-analyzer-lsp "@$M/reference/declared-plugins.txt"
SPE=$(nix eval --raw --impure --expr '(builtins.fetchTree { type = "github"; owner = "obra"; repo = "superpowers"; rev = "eccd45305a06aacccbd1d96f384b30e626a25ca0"; }).outPath')
"$R/scripts/run-check.sh" "$L" "control: the linked superpowers differs from another revision" --expect 1 --expect-text "5 difference(s) between" -- "$R/scripts/compare-plugins.sh" tree "$LR/superpowers" "$SPE"
PD="$M/work/plugin-dev-exec-plant"; [ ! -e "$PD" ] || { echo "STOP: $PD exists"; exit 2; }
cp -rL "$LR/plugin-dev" "$PD"; chmod -R u+w "$PD"; chmod a-x "$PD/skills/plugin-settings/scripts/parse-frontmatter.sh"
pd=(); while read -r n p; do if [ "$n" = plugin-dev ]; then pd+=(--patched "$p" "$M/reference/upstream-patched/$n/$p"); fi; done <"$M/reference/patched-files.txt"
[ "${#pd[@]}" -eq 30 ] || { echo "COULD NOT RUN: $M/reference/patched-files.txt does not give plugin-dev's 10 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "control: a patched file with its executable bit cleared is seen" --expect 1 --expect-text "executable bit differs: skills/plugin-settings/scripts/parse-frontmatter.sh" -- "$R/scripts/compare-plugins.sh" tree "$PD" "$C/plugin-dev/d53f6ca4cdb0" "${pd[@]}"
rm -rf "${PD:?}"
```
Expected:
1. `ls` shows the 14 names.
2. The comparison: PASS, `14 plugins match their cache copies`.
3. The first control is a FAIL whose only problems are 13 `content differs` lines, the files of `patched-files.txt`: two under ralph-loop, ten under plugin-dev and one under huggingface-skills. The 11 other plugins PASS, and the FAIL line says `3 problem(s) among 14 plugins`.
4. The second control is a FAIL listing the same five `.github/` files as Task 3.
5. The third control is a FAIL with exactly one difference line, `executable bit differs: skills/plugin-settings/scripts/parse-frontmatter.sh (linked no, upstream yes)`, then `as expected` (spec item 2: "a copy with one executable bit cleared").

- [ ] **Step 3b: Decision 8's check on the 14 linked plugins, and its test at this commit (spec item 2; heavy, small builds)**

The builds of step 1 ran the check on each plugin, since home-manager links the checked trees. Here it also runs alone on each linked folder of the built generation, then its test (Task 7b) builds the 14 and every plant again at the commit step 1 built.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
LR="$(cat "$M/builds/item2/system-hm.path")/home-files/.claude/skills"
while read -r n; do "$R/scripts/run-check.sh" "$L" "item 2: decision 8's check on the linked $n" -- nix shell --inputs-from "$R" nixpkgs#jq --command "$R/claude-code/check-plugin-programs.sh" "$n" "$LR/$n" </dev/null; done <"$M/reference/declared-plugins.txt"
[ "$(git -C "$R" rev-parse HEAD)" = "$(cat "$M/builds/item2/commit")" ] && echo "HEAD is the commit built at step 1"; git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: 14 PASS, each with the check's counts, huggingface-skills' naming 1 MCP server and the 13 others none; "HEAD is the commit built at step 1"; nothing between the porcelain command and `porcelain-end`. Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: decision 8's check test at the item 2 commit" --eta 15 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 2: decision 8's check passes the 14 plugins and refuses each plant" -- "$R/scripts/test-plugin-programs.sh"
```
Run it with Bash `run_in_background: true`. Expected: the test's PASS (14 plugins passed, 59 plants refused), and `heavy-job: done, status 0`.

- [ ] **Step 4: The `claude plugin details` reference for the 14 (spec item 2), for item 7**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
mkdir "$M/reference/details"
"$R/scripts/run-check.sh" "$L" "item 2: reference inventories of the 14 marketplace copies" -- "$R/scripts/plugin-details.sh" capture "$M/reference/details" claude-plugins-official "@$M/reference/declared-plugins.txt"
```
Expected: PASS, 14 captures, each line naming `Source: <name>@claude-plugins-official`.

- [ ] **Step 5: The session probe: red before the switch, and its controls**

This step makes one short model call.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "red: the plugins are loaded from the marketplace cache before the switch" --expect 1 --expect-text "WRONG: loaded from" -- "$R/scripts/probe-session-skills.sh" "$M/work/probe-before-switch.jsonl" "$M/reference/details" claude-plugins-official /home/francois/.claude/skills "@$M/reference/declared-plugins.txt"
"$R/scripts/run-check.sh" "$L" "control: the same session passes against the cache folder" -- "$R/scripts/probe-session-skills.sh" --reuse "$M/work/probe-before-switch.jsonl" "$M/reference/details" claude-plugins-official /home/francois/.claude/plugins/cache/claude-plugins-official "@$M/reference/declared-plugins.txt"
mkdir "$M/work/fake-ref"; printf 'Component inventory\n  Skills (1)  x\n  Agents (1)  y\nProjected token cost\n' > "$M/work/fake-ref/no-such-plugin@x.txt"
"$R/scripts/run-check.sh" "$L" "control: a plugin with skills that is not loaded is seen" --expect 1 --expect-text "WRONG: the reference lists skills" -- "$R/scripts/probe-session-skills.sh" --reuse "$M/work/probe-before-switch.jsonl" "$M/work/fake-ref" x /home/francois/.claude/plugins/cache no-such-plugin
rm -r "$M/work/fake-ref"
S=/home/francois/.claude/skills/synced
"$R/scripts/run-check.sh" "$L" "control: before the switch, the session lists the synced skills" -- "$R/scripts/check-synced-skills.sh" "$M/work/probe-before-switch.jsonl" "$S"
N1=$(nix run --inputs-from "$R" nixpkgs#jq -- -r '.skills[0].name' "$(find "$S" -mindepth 2 -maxdepth 2 -name manifest.json)"); echo "planted absence: anthropic-skills:$N1"
nix run --inputs-from "$R" nixpkgs#jq -- -c --arg s "anthropic-skills:$N1" 'def name_of: if type == "object" then (.name // "") else tostring end; if .type == "system" and .subtype == "init" then .skills |= map(select(name_of != $s)) | .slash_commands |= map(select(name_of != $s)) else . end' "$M/work/probe-before-switch.jsonl" > "$M/work/probe-no-synced.jsonl"
"$R/scripts/run-check.sh" "$L" "control: a synced skill missing from the session is seen" --expect 1 --expect-text "anthropic-skills:$N1: WRONG: absent" -- "$R/scripts/check-synced-skills.sh" "$M/work/probe-no-synced.jsonl" "$S"
rm "$M/work/probe-no-synced.jsonl"
```
Expected:
1. The red run: FAIL, each plugin "loaded from …/.claude/plugins/cache/…, expected only under /home/francois/.claude/skills", and each plugin with skills showing a count above 0, for example `superpowers: 17 skills or commands, 1 agents`.
2. The first control: PASS.
3. The second control: FAIL, with "the reference lists skills" and "the reference lists agents".
4. The synced skills: one `anthropic-skills:<name>: listed` line for each name of the manifest (15 on 2026-12-14), then PASS.
5. `planted absence: anthropic-skills:<the manifest's first name>`; then a FAIL whose line for that name says `WRONG: absent from the session`, every other name listed; then `as expected`. The plant removes from both lists every entry that check-synced-skills.sh reads as that name, a plain name or an object whose `name` it is, so it holds for either form of the init message.

If the red run instead PASSes with the NOTE, the init message names no plugin folders: the probe cannot tell the two copies apart by folder. Report this to the user, who decides whether item 7 relies on the deletion and the plugin list alone for that point.

If the synced skills check (item 4) is a FAIL, this session's init message does not list them as `anthropic-skills:<name>`, and item 7 cannot use the check as written. Stop, and report it to the user with the init message's `skills` list (`nix run --inputs-from "$R" nixpkgs#jq -- -c 'select(.type == "system" and .subtype == "init") | .skills' "$M/work/probe-before-switch.jsonl"`); the user decides how item 7 checks them.

- [ ] **Step 6: Report item 2 to the user**

Summarise each outcome line of Tasks 9 and 10 from the log. This report leads into the GATE of Task 11.

---

### Task 11: The user's merge into master, then push dothome (spec item 3). **GATE: ask first**

- [ ] **Step 1: Ask the user to merge the branch into master**

Before asking, record GitHub's master and master, which an undo between the merge and the push compares with ("Master back to GitHub's master" in "Undo, by stage"):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
git -C "$R" fetch origin || { echo "COULD NOT RUN: git fetch origin failed; nothing is recorded"; exit 2; }
o=$(git -C "$R" rev-parse --verify origin/master) && m=$(git -C "$R" rev-parse --verify master) || { echo "COULD NOT RUN: origin/master or master cannot be read; nothing is recorded"; exit 2; }
F=$M/builds/item2/origin-master-before-merge; FM=$M/builds/item2/master-before-merge
echo "$o" > "$F" || { echo "COULD NOT RUN: $F cannot be written"; exit 2; }
[ "$(cat "$F" 2>/dev/null)" = "$o" ] || { echo "COULD NOT RUN: $F does not hold $o after the write"; exit 2; }
echo "$m" > "$FM" || { echo "COULD NOT RUN: $FM cannot be written"; exit 2; }
[ "$(cat "$FM" 2>/dev/null)" = "$m" ] || { echo "COULD NOT RUN: $FM does not hold $m after the write"; exit 2; }
echo "GitHub's master before the merge: $o"; echo "master before the merge: $m"
```
Expected: "GitHub's master before the merge: <sha>", then "master before the merge: <sha>". A COULD NOT RUN stops the work (rule 3).

Show `git -C "$R" log --oneline master..claude-code-plugins`, then ask: "The work is on the branch `claude-code-plugins`, up to `<HEAD sha>`, the commit built and checked at item 2. Please merge it into master: the session never merges into master itself (rule 6). A fast-forward keeps master's tip the commit that was built, which the push check (step 4) and the system lock (Task 12) compare with. For example: `git -C /home/francois/Devel/nix/dothome fetch . claude-code-plugins:master`, which moves master to the branch's tip without switching your checkout, and refuses anything that is not a fast-forward. Tell me when it is done." Wait for the user.

- [ ] **Step 2: Check the merge**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
built=$(cat "$M/builds/item2/commit"); tip=$(git -C "$R" rev-parse claude-code-plugins); main=$(git -C "$R" rev-parse master)
echo "built  $built"; echo "branch $tip"; echo "master $main"
git -C "$R" merge-base --is-ancestor "$tip" master && echo "master contains the branch's tip"
if [ "$main" = "$built" ]; then echo "master's tip is the commit built at item 2"; else echo "DIFFERENT: master's tip is not the commit built at item 2"; fi
git -C "$R" log --oneline origin/master..master
```
Expected:
1. The three shas are the same.
2. "master contains the branch's tip", then "master's tip is the commit built at item 2".
3. The commits the push would publish, newest first, up to that commit.

Anything else stops the work and goes to the user (rule 3). A branch tip that is not the built commit means a commit came after the build. A master tip that is not the built commit (a merge commit, or other commits on master) means the push would publish a commit that item 2 did not build and check; the user decides, for example a fast-forward merge instead, or a new build of master's tip.

- [ ] **Step 3: Ask about the push**

Ask: "Push dothome's master to GitHub (origin, git@github.com:francois-caddet/dothome.git)? It publishes the commits step 2 listed, the design and plan commits and the phase 1 commits, up to `<master sha>`, the commit built and checked at item 2." Wait for the answer. Push only on a yes.

- [ ] **Step 4: Push, and check that the remote holds the commit that was built**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
git -C "$R" push origin master
remote=$(git -C "$R" ls-remote origin refs/heads/master | cut -f1); built=$(cat "$M/builds/item2/commit")
echo "remote $remote"; echo "built  $built"; [ "$remote" = "$built" ] && echo "SAME" || echo "DIFFERENT"
```
Expected: SAME. DIFFERENT stops the work.

---

### Task 12: `/etc/nixos` (spec item 4). **GATE: two pkexec password prompts**

**Files (outside the repo):**
- Modify: `/etc/nixos/configuration.nix` (remove line 191)
- Modify: `/etc/nixos/flake.nix` (remove lines 19 and 77)
- Modify: `/etc/nixos/flake.lock` (update)

Backups: `configuration.nix.bak-claude10`, `flake.nix.bak-claude2`, `flake.lock.bak-claude`.

- [ ] **Step 1: Pre-checks, as the user**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
cd /etc/nixos && grep -n 'claude' flake.nix configuration.nix; ls configuration.nix.bak-claude10 flake.nix.bak-claude2 flake.lock.bak-claude 2>&1; stat -c '%n %U:%G %a' flake.nix flake.lock configuration.nix
"$R/scripts/run-check.sh" "$L" "item 4: none of the 14 names is in the way under ~/.claude/skills" -- bash -c 'n=0; while IFS= read -r p; do if [ -e "$HOME/.claude/skills/$p" ] || [ -L "$HOME/.claude/skills/$p" ]; then echo "IN THE WAY: $HOME/.claude/skills/$p"; n=$((n + 1)); fi; done < "$1"; echo "$n in the way"; [ "$n" -eq 0 ] && echo "PASS: nothing in the way" && exit 0; echo "FAIL"; exit 1' _ "$M/reference/declared-plugins.txt"
printf 'heavy-jobs\n' > "$M/work/names-control.txt"
"$R/scripts/run-check.sh" "$L" "control: an existing skill is seen in the way" --expect 1 --expect-text "IN THE WAY: " -- bash -c 'n=0; while IFS= read -r p; do if [ -e "$HOME/.claude/skills/$p" ] || [ -L "$HOME/.claude/skills/$p" ]; then echo "IN THE WAY: $HOME/.claude/skills/$p"; n=$((n + 1)); fi; done < "$1"; echo "$n in the way"; [ "$n" -eq 0 ] && echo "PASS: nothing in the way" && exit 0; echo "FAIL"; exit 1' _ "$M/work/names-control.txt"
rm "$M/work/names-control.txt"
```
Expected:
1. `grep` finds exactly the three lines 19, 77 and 191.
2. The three backups do not exist: "No such file" three times.
3. `flake.nix francois:users 644`, `flake.lock root:root 644`, `configuration.nix root:root 644`.
4. PASS, 0 in the way.
5. The control: FAIL, then `as expected`.

- [ ] **Step 2: Write the one-off edit script `$M/work/etc-nixos-edit.sh`, and test it on stand-ins under pkexec's PATH**

```bash
#!/usr/bin/env bash
# One-off, run as root through pkexec: numbered backups first, then remove the system's own Claude Code (the package
# line, the overlay line, the input line). Each edit must match exactly one line before and none after; flake.nix keeps
# its owner and mode.
# Usage: etc-nixos-edit.sh [FOLDER]   FOLDER is /etc/nixos unless given; another folder only for the stand-in controls.
# pkexec sets PATH to /usr/sbin:/usr/bin:/sbin:/bin:/root/bin, where NixOS has only env and sh, so the tools come from
# the system profile. A missing tool or a grep error stops the script with its own message, never as a content mismatch.
set -euo pipefail
export PATH=/run/current-system/sw/bin
for tool in grep stat cp cmp sed chown chmod; do
  command -v "$tool" >/dev/null 2>&1 || { echo "STOP: $tool is not in PATH=$PATH" >&2; exit 2; }
done
cd "${1:-/etc/nixos}" || { echo "STOP: cannot enter ${1:-/etc/nixos}" >&2; exit 2; }
for b in configuration.nix.bak-claude10 flake.nix.bak-claude2 flake.lock.bak-claude; do
  [ ! -e "$b" ] || { echo "STOP: $b exists already" >&2; exit 2; }
done
# count_lines GREP_OPTIONS PATTERN FILE prints the number of matching lines, 0 when none match. Any other grep failure
# stops the script (status 2) after grep's own message.
count_lines() {
  local n s=0
  n=$(grep -c "$1" -- "$2" "$3") || s=$?
  [ "$s" -le 1 ] || { echo "STOP: grep $1 failed on $3 (status $s)" >&2; exit 2; }
  echo "$n"
}
n=$(count_lines -xF '  claude-code' configuration.nix)
[ "$n" = 1 ] || { echo "STOP: configuration.nix has $n lines '  claude-code', not exactly one" >&2; exit 2; }
n=$(count_lines -xF '    claude-code.url = "github:sadjow/claude-code-nix";' flake.nix)
[ "$n" = 1 ] || { echo "STOP: flake.nix has $n claude-code.url lines, not exactly one" >&2; exit 2; }
n=$(count_lines -xG '[[:space:]]*inputs\.claude-code\.overlays\.default' flake.nix)
[ "$n" = 1 ] || { echo "STOP: flake.nix has $n overlay lines, not exactly one" >&2; exit 2; }
owner_mode=$(stat -c '%U:%G %a' flake.nix)
cp -a configuration.nix configuration.nix.bak-claude10
cp -a flake.nix flake.nix.bak-claude2
cp -a flake.lock flake.lock.bak-claude
cmp configuration.nix configuration.nix.bak-claude10
cmp flake.nix flake.nix.bak-claude2
cmp flake.lock flake.lock.bak-claude
echo "backups written: configuration.nix.bak-claude10 flake.nix.bak-claude2 flake.lock.bak-claude"
sed -i '/^  claude-code$/d' configuration.nix
sed -i -e '/^    claude-code\.url = "github:sadjow\/claude-code-nix";$/d' -e '/^[[:space:]]*inputs\.claude-code\.overlays\.default$/d' flake.nix
chown --reference=flake.nix.bak-claude2 flake.nix
chmod --reference=flake.nix.bak-claude2 flake.nix
n=$(count_lines -xF '  claude-code' configuration.nix)
[ "$n" = 0 ] || { echo "FAILED: configuration.nix still has the line" >&2; exit 1; }
n=$(count_lines -F 'claude-code' flake.nix)
[ "$n" = 0 ] || { echo "FAILED: flake.nix still mentions claude-code ($n lines)" >&2; exit 1; }
[ "$(stat -c '%U:%G %a' flake.nix)" = "$owner_mode" ] || { echo "FAILED: flake.nix owner or mode changed" >&2; exit 1; }
echo "DONE: 3 lines removed; flake.nix still $owner_mode"
```

The controls start the script exactly as step 3 does, with the system bash and pkexec's PATH; `env -i` passes nothing else. The stand-ins hold only the three lines the script removes, copied from `/etc/nixos` between comment lines; nothing else of those files is copied.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
E="$M/work/etc-nixos-edit.sh"; S="$M/work/etc-nixos-standin"; SAFE=/usr/sbin:/usr/bin:/sbin:/bin:/root/bin
chmod 755 "$E"; bash -n "$E" && echo "syntax ok"
mkdir "$S" "$M/work/etc-nixos-empty"
{ echo '# stand-in'; grep -xF '  claude-code' /etc/nixos/configuration.nix; echo '# end'; } > "$S/configuration.nix"
{ echo '# stand-in'; grep -xF '    claude-code.url = "github:sadjow/claude-code-nix";' /etc/nixos/flake.nix; grep -x '[[:space:]]*inputs\.claude-code\.overlays\.default' /etc/nixos/flake.nix; echo '# end'; } > "$S/flake.nix"
echo '{}' > "$S/flake.lock"
wc -l < "$S/configuration.nix"; wc -l < "$S/flake.nix"
sed '/^export PATH=\/run\/current-system\/sw\/bin$/d' "$E" > "$M/work/etc-nixos-edit.no-path.sh"
grep -c '^export PATH=' "$E"; grep -c '^export PATH=' "$M/work/etc-nixos-edit.no-path.sh"
"$R/scripts/run-check.sh" "$L" "control: without its PATH line the edit script stops on the missing tool under pkexec's PATH" --expect 2 --expect-text "STOP: grep is not in PATH=" -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$M/work/etc-nixos-edit.no-path.sh" "$S"
"$R/scripts/run-check.sh" "$L" "control: a grep error is not read as a content mismatch" --expect 2 --expect-text "STOP: grep -xF failed on configuration.nix (status 2)" -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$E" "$M/work/etc-nixos-empty"
"$R/scripts/run-check.sh" "$L" "control: the edit script works on stand-ins under pkexec's PATH" -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$E" "$S"
diff "$S/configuration.nix.bak-claude10" "$S/configuration.nix"; echo '---'
diff "$S/flake.nix.bak-claude2" "$S/flake.nix"; echo '---'
"$R/scripts/run-check.sh" "$L" "control: a second run refuses, the backups exist" --expect 2 --expect-text "STOP: configuration.nix.bak-claude10 exists already" -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$E" "$S"
rm -r "$S" "$M/work/etc-nixos-empty" "$M/work/etc-nixos-edit.no-path.sh"
```
Expected:
1. `syntax ok`.
2. `3`, then `4`: the stand-ins hold the one line of `configuration.nix` and the two of `flake.nix`.
3. `1`, then `0`: the PATH line is in the script and not in the planted copy. Two separate greps, so the order is fixed whichever grep runs.
4. `STOP: grep is not in PATH=/usr/sbin:/usr/bin:/sbin:/bin:/root/bin`, then `as expected`.
5. grep's own `No such file or directory`, then `STOP: grep -xF failed on configuration.nix (status 2)`, then `as expected`.
6. `backups written…`, then `DONE: 3 lines removed; flake.nix still francois:users <mode>` (the stand-in's mode), then PASS.
7. The first diff is `<   claude-code`; the second is the two removed lines of `flake.nix`, and nothing added.
8. `STOP: configuration.nix.bak-claude10 exists already`, then `as expected`.

- [ ] **Step 3: Tell the user the first password prompt is coming, then run it**

Say: "A pkexec password prompt is coming. It makes three backups in `/etc/nixos`, then removes the 3 lines that install Claude Code at system level." If the user cancels the prompt, stop.
```bash
SHELL=/run/current-system/sw/bin/bash pkexec /run/current-system/sw/bin/bash -c '/run/current-system/sw/bin/bash /home/francois/.local/state/claude-code-plugins-migration/work/etc-nixos-edit.sh'
```
Expected: `backups written…`, then `DONE: 3 lines removed; flake.nix still francois:users 644`.

- [ ] **Step 4: Verify the edits as the user**

```bash
cd /etc/nixos
diff configuration.nix.bak-claude10 configuration.nix; echo "---"
diff flake.nix.bak-claude2 flake.nix; echo "---"
cmp flake.lock flake.lock.bak-claude && echo "lock not changed yet"
```
Expected:
1. The first diff is one removed line, `<   claude-code`.
2. The second diff is exactly the two removed lines, the `claude-code.url` line and the overlay line, and nothing added.
3. "lock not changed yet".

- [ ] **Step 5: Red run of the lock check (before the update)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
B=$(cat "$M/builds/item2/commit")
"$R/scripts/run-check.sh" "$L" "red: the system lock still has the old home-fcaddet and its own claude-code" --expect 1 --expect-text "WRONG: home-fcaddet is locked at" -- "$R/scripts/check-lock-pins.sh" /etc/nixos/flake.lock --rev home-fcaddet="$B" --rev home-fcaddet/claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011 --rev home-fcaddet/superpowers=8ea39819eed74fe2a0338e71789f06b30e953041 --rev home-fcaddet/claude-plugins-official=d53f6ca4cdb000c671dfdc1c181b021e97c25505 --rev home-fcaddet/huggingface-skills=73246ad6dc1a2e7a7f428cefd0e11296d0fff7e3 --same home-fcaddet/claude-code/nixpkgs=nixpkgs --absent claude-code --unchanged-since /etc/nixos/flake.lock.bak-claude --except home-fcaddet --except-under claude-code
```
Expected: FAIL.
- `home-fcaddet` is at `868311974f…`;
- its four sub-inputs are not in the lock;
- `--same` fails because `home-fcaddet/claude-code` is missing;
- `claude-code` is present;
- the unchanged-since expectation is ok.

- [ ] **Step 6: Tell the user the second prompt is coming, then update `home-fcaddet` as root**

Say: "A second pkexec prompt is coming. It runs `nix flake update home-fcaddet` in `/etc/nixos`, whose lock belongs to root."
```bash
SHELL=/run/current-system/sw/bin/bash pkexec /run/current-system/sw/bin/bash -c '/run/current-system/sw/bin/nix flake update home-fcaddet --flake /etc/nixos'
```
Expected:
- "Updated input 'home-fcaddet'" to the pushed commit;
- "Added input" lines for its four new inputs;
- "Removed input" lines for `claude-code` and its sub-inputs.

- [ ] **Step 7: Green: the same lock check**

Run the exact command of step 5 without `--expect 1` and its `--expect-text`, labelled `item 4: the system lock after the update`. Expected: PASS, 8 expectations: the five `--rev`, the `--same`, the `--absent` and the `--unchanged-since` (its `--except` and `--except-under` belong to it and are not counted).

- [ ] **Step 8: Build the system as its lock now says (heavy, detached)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --detach --log "$M/builds/item4.job.log" --what "system build without its own Claude Code (Claude Code item 4)" --eta 30 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 4: system build from /etc/nixos as locked" -- "$R/scripts/build-configs.sh" "$M/builds/item4" --system /etc/nixos nixos-framework-desktop francois
```
Expected: PASS and `heavy-job: done, status 0`.

- [ ] **Step 9: Claude Code now comes only from home-manager, and the linked plugins are still the checked ones**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
C=/home/francois/.claude/plugins/cache/claude-plugins-official
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "item 4: Claude Code only from home-manager in the built system" -- "$R/scripts/check-claude-install.sh" toplevel "$(cat "$M/builds/item4/system.path")" "$CC" francois hm-only
pat=(); while read -r n p; do pat+=(--patched "$n" "$p" "$M/reference/upstream-patched/$n/$p"); done <"$M/reference/patched-files.txt"
[ "${#pat[@]}" -eq 52 ] || { echo "COULD NOT RUN: $M/reference/patched-files.txt does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 4: the linked plugins of this system equal their cache copies" -- "$R/scripts/compare-plugins.sh" linked --linked-root "$(cat "$M/builds/item4/system-hm.path")/home-files/.claude/skills" --cache-root "$C" --exclude-cache serena --exclude-cache rust-analyzer-lsp "${pat[@]}" "@$M/reference/declared-plugins.txt"
echo "item 2 home-manager generation: $(cat "$M/builds/item2/system-hm.path")"; echo "item 4 home-manager generation: $(cat "$M/builds/item4/system-hm.path")"
```
Expected:
1. PASS. The per-user profile has claude from `5rdrzwnhs…`, and the system profile has none.
2. PASS.
3. The two generation paths, for the record.

- [ ] **Step 10: Report to the user and ask for the switch (Task 13)**

---

### Task 13: The user's switch (spec item 5). **GATE: the user runs it**

- [ ] **Step 1: Record the system profile, then ask for the switch**

First record the generation the system profile points to, which an undo checks its rollback against ("The rollback's checks" in "Undo, by stage"):
```bash
M=/home/francois/.local/state/claude-code-plugins-migration; P=/nix/var/nix/profiles; FR=$M/builds/item4/profile-before-switch
r=$(readlink "$P/system"); [ -n "$r" ] || { echo "COULD NOT RUN: $P/system is not a link; nothing is recorded"; exit 2; }
echo "$r" > "$FR" || { echo "COULD NOT RUN: $FR cannot be written"; exit 2; }
[ "$(cat "$FR" 2>/dev/null)" = "$r" ] || { echo "COULD NOT RUN: $FR does not hold $r after the write"; exit 2; }
echo "system profile before the switch: $r"
hi=$(find "$P" -maxdepth 1 -name 'system-*-link' -printf '%f\n' | sed -nE 's/^system-([0-9]+)-link$/\1/p' | sort -n | tail -1); [ -n "$hi" ] || { echo "COULD NOT RUN: no system-<N>-link in $P"; exit 2; }
if [ "$r" = "system-$hi-link" ]; then echo "it is the highest generation: a rollback after the switch goes back to it"; else echo "NOTE: the highest generation is system-$hi-link, not $r: a rollback after the switch would go to system-$hi-link"; fi
```
Expected: "system profile before the switch: system-<N>-link", then "it is the highest generation: a rollback after the switch goes back to it". A COULD NOT RUN stops the work (rule 3). A NOTE is told to the user with the request for the switch below: an undo's rollback would then not go back to that generation, so "The rollback's checks" would stop it, and the way back would be the explicit switch they describe.

Then ask the user to run, in a terminal:

`sudo nixos-rebuild switch --flake /etc/nixos#nixos-framework-desktop`

Explain: running Claude Code sessions keep working, because the store path is the same. Until item 7, new sessions see both copies of each plugin. Wait for the user to say it is done.

- [ ] **Step 2: The switched system is the one built and checked at Task 12, and home-manager succeeded**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration
cur=$(readlink -f /run/current-system); built=$(cat "$M/builds/item4/system.path")
echo "current $cur"; echo "built   $built"; [ "$cur" = "$built" ] && echo "SAME" || echo "DIFFERENT"
echo "activation unit: $(systemctl is-active nixos-rebuild-switch-to-configuration.service)"
systemctl show home-manager-francois.service -p Result -p ActiveState -p ExecMainStatus
L=/run/nixos; [ ! -e "$L" ] || [ -x "$L" ] || { echo "COULD NOT RUN: $L cannot be searched"; exit 2; }
for l in start-list restart-list reload-list; do [ ! -s "$L/$l" ] || { echo "DIFFERENT: $L/$l still lists $(tr '\n' ' ' < "$L/$l"): the switch's activation has not finished; if the activation unit above is still running, wait and run this step again; if not, the explicit switch's second command (The rollback's checks) finishes it, with <N> the number in $(readlink /nix/var/nix/profiles/system), the generation the system profile points to"; exit 1; }; done
```
Expected: SAME, `activation unit: inactive`, and `ActiveState=active`, `Result=success` and `ExecMainStatus=0`, then nothing more. While the activation unit prints `active`, `activating`, `deactivating`, `reloading` or `refreshing`, an activation is still running, even when the command that waits has ended: wait until it has ended, then run this step again. A DIFFERENT that names a list under `/run/nixos` once the activation unit has ended means that the switch's activation ended before its jobs were done. SAME proves nothing about them, since the activation script points `/run/current-system` to the new system before the units are restarted, and home-manager-francois.service, restarted only then, would still show the `active`, `success` and `0` of its previous run, with the old links ("The rollback's checks", in "Undo, by stage", gives the details). The work then stops, and the user is asked to run the explicit switch's second command given there, with `<N>` the number the line prints: that of the generation Task 13 made, which the system profile points to, not the one recorded in step 1. Then this step is run again. Anything else stops the work.

---

### Task 14: Checks after the switch (spec item 6)

- [ ] **Step 1: `which -a claude` names only the home-manager copy, version 2.1.337**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "item 6: only the home-manager claude on PATH" --expect 0 --expect-text "ok: the only claude on PATH is /etc/profiles/per-user/francois/bin/claude" -- env -u CHECK_CLAUDE_INSTALL_PROFILES "$R/scripts/check-claude-install.sh" live "$CC" 2.1.337
```
Expected: `on PATH: /etc/profiles/per-user/francois/bin/claude` alone, `ok: the only claude on PATH is /etc/profiles/per-user/francois/bin/claude`, `ok: version: 2.1.337 (Claude Code)`, PASS, then `outcome: status 0, PASS, as expected`, and no `TEST ONLY` line. `env -u` keeps the script's test-only variable `CHECK_CLAUDE_INSTALL_PROFILES` (`085a694`) from reaching it, and the expected text makes the run fail unless the live mode looked in `/etc/profiles/per-user`. Measured on 2026-12-15 with the script at `085a694`, in a scratch folder: set in the caller, the variable reached the script without `env -u` (a `TEST ONLY` line) and not with it.

- [ ] **Step 2: `claude plugin list` shows the 14 as `@skills-dir`, not loaded, and the 15 marketplace entries enabled**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "item 6: plugin list after the switch" -- "$R/scripts/check-plugin-list.sh" after-switch "$M/reference/declared-plugins.txt"
```
Expected: PASS: each `NAME@skills-dir` `not loaded, taken by NAME@claude-plugins-official` (spec item 6, fact 9), the 15 marketplace entries `enabled` at user scope, rust-analyzer-lsp (user scope and 3 projects) and the builtin `enabled`. If the 14 `@skills-dir` entries are absent, `claude plugin list` may not show skills-dir plugins at all; if they are loaded, the marketplace plugins no longer take the name. Either is new information and goes to the user before item 7.

- [ ] **Step 3: Added check: the live links equal what was checked**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
C=/home/francois/.claude/plugins/cache/claude-plugins-official
pat=(); while read -r n p; do pat+=(--patched "$n" "$p" "$M/reference/upstream-patched/$n/$p"); done <"$M/reference/patched-files.txt"
[ "${#pat[@]}" -eq 52 ] || { echo "COULD NOT RUN: $M/reference/patched-files.txt does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 6: the live ~/.claude/skills links equal their cache copies" -- "$R/scripts/compare-plugins.sh" linked --linked-root /home/francois/.claude/skills --cache-root "$C" --exclude-cache serena --exclude-cache rust-analyzer-lsp "${pat[@]}" "@$M/reference/declared-plugins.txt"
```
Expected: PASS. This is the red run of Task 9, now green.

- [ ] **Step 4: Report, and ask the user when item 7 may run**

Tell the user that another Claude session is using the current superpowers plugin, and that item 7 deletes the 15 old entries from `settings.json`, after which sessions load the new copies (spec: between items 5 and 7, sessions use the old copies). Wait for the user to choose the moment.

---

### Task 15: Delete the old entries and test (spec item 7). **GATE: at the moment the user chooses**

- [ ] **Step 1: The list of the 15 entries, derived from the configuration plus serena; the notices record**

Another session, alif-b1, will edit `~/.claude/settings.json` too, after this project's phase 2, so an undo run later may meet its changes. Each side announces each change it makes with the file's old and new sha256 (first 16 hex digits), never its content. The notices record, `$M/reference/settings-notices.txt`, holds one line per announced state of the file, oldest first: the first 16 hex digits of its sha256, the time (`date -Is`), then who changed it and how. The session running this plan appends a line for each notice alif-b1 sends; Tasks 15 and 16 and the undo blocks append one after each change they make, and print the notice to send. Before each change to `settings.json`, the file must be as the last line says; any other value is a change nobody announced, and the work stops and goes to the user. This step writes the first line when the record does not exist yet: the file's sha256 as of its mtime, 2026-12-03 16:34:44, the state before this plan.
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
{ cat "$M/reference/declared-plugins.txt"; echo serena; } | LC_ALL=C sort > "$M/reference/marketplace-entries.txt"
wc -l < "$M/reference/marketplace-entries.txt"
N="$M/reference/settings-notices.txt"; [ -e "$N" ] || echo 'e2f6b0818c08f4e5 2026-12-03T16:34:44+01:00 start: settings.json before this plan, as of its mtime' > "$N"
tail -n 1 "$N"
```
Expected: `15`, then the record's last line (its first line, if this step wrote it). Task 14's `after-switch` PASS has already shown that each of the 15 is installed and enabled at user scope.

- [ ] **Step 2: Check `settings.json` against the last notice, copy it aside (never printed, evidence only), and capture the two help texts**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration; S=/home/francois/.claude/settings.json; N="$M/reference/settings-notices.txt"
old=$(sha256sum < "$S" | cut -c 1-16); want=$(tail -n 1 "$N" | cut -d ' ' -f 1)
if [ ${#old} -ne 16 ] || [ ${#want} -ne 16 ]; then echo "COULD NOT RUN: no sha256 to compare (settings.json: '$old', last notice: '$want'); nothing is run"; exit 2; fi
if [ "$old" = "$want" ]; then echo "settings.json is as last announced: $old"; else echo "STOP: settings.json is $old, the last notice says $want: a change nobody announced; nothing is run, ask the user"; exit 2; fi
cp -p "$S" "$M/backups/settings.json.before-deletion"; chmod 600 "$M/backups/settings.json.before-deletion"
cmp "$S" "$M/backups/settings.json.before-deletion" && echo "copy identical"
claude plugin --help > "$M/reference/claude-plugin-help.txt" 2>&1; echo "claude plugin --help: status $?, $(wc -l < "$M/reference/claude-plugin-help.txt") lines"
claude plugin disable --help > "$M/reference/claude-plugin-disable-help.txt" 2>&1; echo "claude plugin disable --help: status $?, $(wc -l < "$M/reference/claude-plugin-disable-help.txt") lines"
```
Expected: `settings.json is as last announced: <16 hex digits>`, then `copy identical`, then both captures with status 0. The copy is evidence only: no step and no undo puts it back (spec decision 6). The two captures are the evidence of spec fact 9 that Claude Code has no command deleting a plugin's entry without uninstalling the plugin: read both, and if either names such a command, stop and tell the user before step 3. The COULD NOT RUN and the STOP end the block with `exit 2` (the Bash tool reports exit code 2) before the copy, and the work stops and goes to the user (rule 3).

- [ ] **Step 3: Delete the 15 entries from `enabledPlugins`, and record the new sha256**

The block first checks that `settings.json` is still the copy of step 2, then runs `delete-plugin-entries.sh` (Task 9b) with the last notice's value, not the file's own sha256, so that the script's own check compares the file with the notice, and under `env -u DELETE_PLUGIN_ENTRIES_TEST_HOOK`, so that its test-only hook cannot run. After it, it appends the file's new sha256 to the notices record if the file changed, and prints the notice to send to alif-b1.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
S=/home/francois/.claude/settings.json; N="$M/reference/settings-notices.txt"; B="$M/backups/settings.json.before-deletion"
cmp -s "$S" "$B"; c=$?
if [ "$c" -eq 0 ]; then echo "settings.json is still the copy of step 2"; elif [ "$c" -eq 1 ]; then echo "STOP: settings.json changed after the copy of step 2; nothing is deleted: run step 2 again if a notice announced the change, otherwise ask the user"; exit 2; else echo "COULD NOT RUN: cmp could not compare settings.json with the copy of step 2 (status $c); nothing is deleted"; exit 2; fi
old=$(sha256sum < "$S" | cut -c 1-16); want=$(tail -n 1 "$N" | cut -d ' ' -f 1)
if [ ${#old} -ne 16 ] || [ ${#want} -ne 16 ]; then echo "COULD NOT RUN: no sha256 to compare (settings.json: '$old', last notice: '$want'); nothing is deleted"; exit 2; fi
"$R/scripts/run-check.sh" "$L" "item 7: delete the 15 marketplace entries from enabledPlugins" -- env -u DELETE_PLUGIN_ENTRIES_TEST_HOOK "$R/scripts/delete-plugin-entries.sh" "$S" "$want" "@$M/reference/marketplace-entries.txt"
new=$(sha256sum < "$S" | cut -c 1-16)
if [ ${#new} -ne 16 ]; then echo "COULD NOT RUN: no sha256 of settings.json after the deletion; nothing is recorded, ask the user"; exit 2; elif [ "$new" = "$old" ]; then echo "settings.json unchanged: $new"; else echo "$new $(date -Is) Task 15, step 3: the 15 marketplace entries deleted from enabledPlugins" >> "$N"; echo "NOTICE to send to alif-b1: settings.json $old -> $new"; fi
```
Expected: `settings.json is still the copy of step 2`, 15 `deleted: <name>@claude-plugins-official` lines and no `TEST ONLY` line, then PASS `15 entries deleted from enabledPlugins: settings.json <old> -> <new>`, then `NOTICE to send to alif-b1: settings.json <old> -> <new>` with the same two values: send it as the protocol says, with the two values only. A refusal of the script, `a change nobody announced` among them, is a COULD NOT RUN that leaves the file as it was, and the last line then says `settings.json unchanged`. The STOP and the COULD NOT RUN of the first checks end the block with `exit 2` (the Bash tool reports exit code 2) before anything is deleted; the COULD NOT RUN of the last line leaves the new value unrecorded. Each stops the work and goes to the user (rule 3).

- [ ] **Step 4: The checks of item 7**

The probe in check 5 makes one short model call; check 6 reads that session's output and makes none.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "item 7: plugin list after the deletion" -- "$R/scripts/check-plugin-list.sh" after-deletion "$M/reference/declared-plugins.txt"
"$R/scripts/run-check.sh" "$L" "item 7: no repository has an entry for one of the 15 in its own settings" -- "$R/scripts/check-repo-settings.sh" --home /home/francois --claude-json /home/francois/.claude.json --installed /home/francois/.claude/plugins/installed_plugins.json --depth 20 --control rust-analyzer-lsp@claude-plugins-official "@$M/reference/marketplace-entries.txt"
mkdir "$M/reference/details-skills-dir"
"$R/scripts/run-check.sh" "$L" "item 7: inventories of the 14 @skills-dir plugins" -- "$R/scripts/plugin-details.sh" capture "$M/reference/details-skills-dir" skills-dir "@$M/reference/declared-plugins.txt"
"$R/scripts/run-check.sh" "$L" "item 7: same components as the item 2 reference" -- "$R/scripts/plugin-details.sh" compare "$M/reference/details" claude-plugins-official "$M/reference/details-skills-dir" skills-dir "@$M/reference/declared-plugins.txt"
"$R/scripts/run-check.sh" "$L" "item 7: a new session shows the skills under their plugin prefix" -- "$R/scripts/probe-session-skills.sh" "$M/work/probe-after-deletion.jsonl" "$M/reference/details" claude-plugins-official /home/francois/.claude/skills "@$M/reference/declared-plugins.txt"
"$R/scripts/run-check.sh" "$L" "item 7: the skills synced from claude.ai are still listed" -- "$R/scripts/check-synced-skills.sh" "$M/work/probe-after-deletion.jsonl" /home/francois/.claude/skills/synced
"$R/scripts/run-check.sh" "$L" "item 7: the linked ralph-loop Stop hook runs by its path" -- "$R/scripts/test-ralph-stop-hook.sh" /home/francois/.claude/skills/ralph-loop/hooks/stop-hook.sh "$M/reference/upstream-patched/ralph-loop/hooks/stop-hook.sh"
"$R/scripts/run-check.sh" "$L" "item 7: plugin-dev's parse-frontmatter.sh runs by its linked path" -- "$R/scripts/test-plugin-script.sh" /home/francois/.claude/skills/plugin-dev/skills/plugin-settings/scripts/parse-frontmatter.sh "$M/reference/upstream-patched/plugin-dev/skills/plugin-settings/scripts/parse-frontmatter.sh" '<settings-file.md> [field-name]'
"$R/scripts/run-check.sh" "$L" "item 7: ralph-loop's setup script prints its help by its linked path" -- "$R/scripts/test-plugin-script.sh" --status 0 /home/francois/.claude/skills/ralph-loop/scripts/setup-ralph-loop.sh "$M/reference/upstream-patched/ralph-loop/scripts/setup-ralph-loop.sh" 'Ralph Loop - Interactive self-referential development loop' --help
```
Expected, all PASS:
1. Each `@skills-dir` entry `enabled`, each of the 15 marketplace entries `disabled` at user scope (installed, with no entry), rust-analyzer-lsp (user scope and 3 projects) and the builtin `enabled`.
2. Three `control:` lines, then `… no entry for the 15 plugins; the control seen in 3 repositories`. An entry found for one of the 15 is a FAIL that stops the work before item 8 and goes to the user (spec item 7).
3. 14 captures. If the `Source:` line of a skills-dir capture does not name `<name>@skills-dir`, the capture fails loudly: report its form to the user.
4. 14 "same components".
5. Each plugin with skills shows a count above 0, loaded from under `~/.claude/skills`, or the NOTE if Task 10 showed that the init message names no folders.
6. One `anthropic-skills:<name>: listed` line for each name of the manifest as it is then (15 on 2026-12-14), then PASS.
7. The control line "unpatched hook fails as expected", then PASS.
8. The control line "the unpatched script fails as expected (status 126)…", the script's usage text, then PASS `…/parse-frontmatter.sh ran by its path: status 0, its text found, nothing written`.
9. The same control line, the help text, then PASS `…/setup-ralph-loop.sh ran by its path: status 0, its text found, nothing written`.

- [ ] **Step 5: If any check of step 4 fails or could not run**

Stop and report to the user, with the log's last blocks. Offer the revert, and run it only on the user's go-ahead: the block of "The deletion's undo (stage 2)" in "Undo, by stage". It writes the 15 entries back with `claude plugin enable … --scope user` (spec item 7), skipping an entry already enabled, never puts the copy of `settings.json` back, records the new sha256, and ends with `check-plugin-list.sh after-switch` to show the previous state is back.

---

### Task 16: Uninstall (spec item 8). **GATE: at the moment the user chooses, after being told**

- [ ] **Step 1: Tell the user, and wait**

Say: "This step uninstalls the 15 old marketplace plugins: their install records and their 6 data folders are deleted, and their cache folders are marked, then deleted by Claude Code's own cleanup 14 days later, at its next sweep. The archive taken just before it is the only way back; a rollback cannot undo it." Wait for the user's go-ahead.

- [ ] **Step 2: Sizes, and the data folders of the 15 (the spec's 6, expected empty)**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration
du -sh /home/francois/.claude/plugins; stat -c '%s bytes' /home/francois/.claude/settings.json; df -h "$M"
bash -c 'k=0; n=0; while IFS= read -r p; do d="$HOME/.claude/plugins/data/$p-claude-plugins-official"; [ -d "$d" ] || continue; k=$((k + 1)); echo "data folder: $p"; if [ -n "$(find "$d" -mindepth 1 -print -quit)" ]; then echo "NOT EMPTY: $d"; n=$((n + 1)); fi; done < "$1"; echo "$k data folder(s) of the 15, $n non-empty"' _ "$M/reference/marketplace-entries.txt"
```
Expected: six `data folder:` lines, for explanatory-output-style, hookify, ralph-loop, security-guidance, serena and superpowers, then `6 data folder(s) of the 15, 0 non-empty`. Other names, another count, or a folder that is not empty: stop and tell the user; the spec expects these 6, empty.

- [ ] **Step 3: Check `settings.json` against the last notice; archive `~/.claude/plugins` and copy `settings.json`, then verify both**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration; S=/home/francois/.claude/settings.json; N="$M/reference/settings-notices.txt"
old=$(sha256sum < "$S" | cut -c 1-16); want=$(tail -n 1 "$N" | cut -d ' ' -f 1)
if [ ${#old} -ne 16 ] || [ ${#want} -ne 16 ]; then echo "COULD NOT RUN: no sha256 to compare (settings.json: '$old', last notice: '$want'); nothing is run"; exit 2; fi
if [ "$old" = "$want" ]; then echo "settings.json is as last announced: $old"; else echo "STOP: settings.json is $old, the last notice says $want: a change nobody announced; nothing is run, ask the user"; exit 2; fi
tar -C /home/francois/.claude -czf "$M/backups/plugins-before-uninstall.tar.gz" plugins
echo "archive entries: $(tar -tzf "$M/backups/plugins-before-uninstall.tar.gz" | wc -l)"; echo "folder entries:  $(cd /home/francois/.claude && find plugins | wc -l)"
tar -xzOf "$M/backups/plugins-before-uninstall.tar.gz" plugins/installed_plugins.json | cmp - /home/francois/.claude/plugins/installed_plugins.json && echo "installed_plugins.json identical in the archive"
cp -p /home/francois/.claude/settings.json "$M/backups/settings.json.before-uninstall"; chmod 600 "$M/backups/settings.json.before-uninstall"
cmp /home/francois/.claude/settings.json "$M/backups/settings.json.before-uninstall" && echo "settings copy identical"
```
Expected: `settings.json is as last announced: <16 hex digits>`, equal entry counts, and both "identical" lines. The copy of `settings.json` is evidence only: no step and no undo puts it back (spec decision 6); the archive serves the uninstall's undo (stage 3). Unequal counts (a session writing meanwhile) go to the user before going on. The COULD NOT RUN and the STOP end the block with `exit 2` (the Bash tool reports exit code 2) before the archive and the copy, and the work stops and goes to the user (rule 3).

- [ ] **Step 4: Uninstall the 15, copy `installed_plugins.json`, record the sha256 if it changed, then check the list, the data folders and the cache folders**

As in Task 15, step 3: the block first checks that `settings.json` is still the copy of step 3. Just after the uninstall it copies `installed_plugins.json`, which guards the uninstall's undo (stage 3), and it records the new sha256 of `settings.json` if the file changed, whatever the uninstall's outcome.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log; P=/home/francois/.claude/plugins
S=/home/francois/.claude/settings.json; N="$M/reference/settings-notices.txt"; B="$M/backups/settings.json.before-uninstall"
cmp -s "$S" "$B"; c=$?
if [ "$c" -eq 0 ]; then echo "settings.json is still the copy of step 3"; elif [ "$c" -eq 1 ]; then echo "STOP: settings.json changed after the copy of step 3; nothing is uninstalled: run step 3 again if a notice announced the change, otherwise ask the user"; exit 2; else echo "COULD NOT RUN: cmp could not compare settings.json with the copy of step 3 (status $c); nothing is uninstalled"; exit 2; fi
old=$(sha256sum < "$S" | cut -c 1-16)
"$R/scripts/run-check.sh" "$L" "item 8: uninstall the 15 marketplace entries" -- "$R/scripts/plugin-action.sh" uninstall "@$M/reference/marketplace-entries.txt"
cp -p "$P/installed_plugins.json" "$M/backups/installed_plugins.json.after-uninstall" && cmp "$P/installed_plugins.json" "$M/backups/installed_plugins.json.after-uninstall" && echo "installed_plugins.json copied after the uninstall"
new=$(sha256sum < "$S" | cut -c 1-16)
if [ ${#new} -ne 16 ]; then echo "COULD NOT RUN: no sha256 of settings.json after the uninstall; nothing is recorded, ask the user"; exit 2; elif [ "$new" = "$old" ]; then echo "settings.json unchanged: $new"; else echo "$new $(date -Is) Task 16, step 4: the uninstall of the 15 marketplace entries" >> "$N"; echo "NOTICE to send to alif-b1: settings.json $old -> $new"; fi
"$R/scripts/run-check.sh" "$L" "item 8: plugin list after the uninstall" -- "$R/scripts/check-plugin-list.sh" after-uninstall "$M/reference/declared-plugins.txt"
ls "$P/data/"
tar -xzOf "$M/backups/plugins-before-uninstall.tar.gz" plugins/installed_plugins.json > "$M/work/installed-before-uninstall.json"
nix run --inputs-from "$R" nixpkgs#jq -- -r --rawfile n "$M/reference/marketplace-entries.txt" '($n | split("\n") | map(select(. != "") + "@claude-plugins-official")) as $ids | .plugins | to_entries[] | select(.key as $k | any($ids[]; . == $k)) | .value[] | select(.scope == "user") | .installPath' "$M/work/installed-before-uninstall.json" | bash -c 'k=0; m=0; while IFS= read -r d; do k=$((k + 1)); if [ -e "$d/.orphaned_at" ]; then m=$((m + 1)); echo "marked: $d"; elif [ -d "$d" ]; then echo "NOT MARKED: $d"; else echo "ABSENT: $d"; fi; done; echo "$m of $k cache folders marked"'
```
Expected:
1. `settings.json is still the copy of step 3`.
2. 15 `done: uninstall …` lines, then PASS.
3. `installed_plugins.json copied after the uninstall`.
4. `settings.json unchanged: <16 hex digits>`: measured in a scratch configuration on 2026-12-15, the uninstall from the state item 7 leaves does not change the file. If it changed, the block records it and prints the NOTICE: send it as the protocol says, with the two values only, and report the difference from the measurement to the user before step 5.
5. The plugin list's PASS: each `@skills-dir` entry `enabled`, none of the 15 listed, rust-analyzer-lsp (user scope and 3 projects) and the builtin `enabled`.
6. `rust-analyzer-lsp-claude-plugins-official` is the only data folder left of those listed on 2026-12-13: the 6 data folders of the 15 are gone.
7. 15 `marked:` lines, then `15 of 15 cache folders marked`: each cache folder is still there, with its `.orphaned_at` marker. Claude Code's cleanup deletes it once the marker is more than 14 days old, at its next sweep, unless a live session uses it (spec item 8). A `NOT MARKED` or `ABSENT` line differs from the measurement and goes to the user.

The STOP and the COULD NOT RUN of the first check end the block with `exit 2` (the Bash tool reports exit code 2) before anything is uninstalled; the COULD NOT RUN after the uninstall leaves the new value unrecorded and the list unchecked. A missing `installed_plugins.json copied …` line goes to the user too: the uninstall's undo needs that copy. Each stops the work and goes to the user (rule 3).

- [ ] **Step 5: Close phase 1**

Append `Phase 1 closed $(date -Is)` to the log. Report to the user: each item's outcome, and the archive's and copies' paths. The report says, and a message to alif-b1 says too, as the notices protocol of Task 15, step 1 has it (no content of `settings.json`): from item 7 on, `claude plugin enable <name>@claude-plugins-official` for one of the 15, run by alif-b1 or by the user in `/plugin`, writes an entry that hides the new copy of that plugin again (spec fact 9), and after item 8 it leaves nothing loaded in its place, since the marketplace plugin is no longer installed (measured: Task 9, step 4).

---

## Undo, by stage

An undo before Task 11, the user's merge, needs no revert: master never received this plan's commits, and the branch is simply not merged. If the branch is merged later all the same (for the spec and plans on it, or for later work), the block of "The reverts" below is run on it first. It computes its list from git when it runs, so nothing in it is cut down by hand: its range ends at the commit built at item 2 when Task 10, step 1 has recorded one, at the branch's tip otherwise.

Between Task 11's merge and its push, nothing of this plan is on GitHub yet, so no revert is needed either: the session proposes first that the user move master back to GitHub's master, after the checks of "Master back to GitHub's master" below. The branch is then simply not merged, as before Task 11, with the same condition for a later merge. A STOP or COULD NOT RUN of those checks goes to the user (rule 3); stage 1's reverts and their merge are then the other way, their push asked for as "The reverts' merge into master, and their push" says below.

An undo from Task 16, step 4 on runs stage 3, then stage 2, then stage 1; one from Task 15, step 3 on, before that, runs stage 2, then stage 1: the work is undone in reverse order. Stage 3 must come before stage 2: stage 2's `enable` needs the install records that stage 3 puts back, and `plugin-action.sh` refuses to enable an entry with no record (Task 9, step 4: such an enable would write an entry that hides the `@skills-dir` copy while nothing loads in its place). Stage 2 must come before stage 1's rollback: with the entries deleted and the links gone, no copy of the 14 would load (spec, Undo); "The rollback's checks" below enforce it, with `check-plugin-list.sh after-switch` before the rollback is asked for. No stage puts a copy of `settings.json` back: the copies are evidence only (spec decision 6), alif-b1 edits that file too (Task 15, step 1), and such a copy would erase its changes along with this plan's.

1. **From Task 11's push on, before the deletion (Tasks 11 to 14):**
   - Only after Task 13's switch: the user runs `sudo nixos-rebuild switch --rollback`, asked for and then checked as "The rollback's checks" below say. Before that switch, a rollback would go back past the system this plan started from; the check before it stops when the running system or the system profile is not what Task 13 made, or when the rollback would not go to the generation recorded before Task 13.
   - Only if Task 12, step 3 printed `backups written…`: in `/etc/nixos`, put back the three `.bak-claude10`, `.bak-claude2` and `.bak-claude` files with pkexec. Its script writes the three backups before it edits anything, so without that line `/etc/nixos` was not changed.
   - In dothome, revert the commits of this plan that change what is built, newest first, one revert each, on the branch `claude-code-plugins`, with the block of "The reverts" below, which starts with the branch check of rule 6. The block holds no list of commits: it computes the list from git when it runs (the user's decision of 2026-12-15, in the user's words: "it's easy with Git to know what commit changed what file. So you only list the commit... you list the commit which changed something which is not script, or you list all the commits and remove from the list to revert the ones which change, which only update or add a new script."). It takes the commits from `eac837d` to B that change a file outside `scripts/` and `docs/`, or a `scripts/*.nix` test set; a commit that also changes a script is reverted whole, as `d0da7bb` is (below). B is the commit built and checked at item 2, recorded in `$M/builds/item2/commit` at Task 10, step 1, which every undo from Task 11's push on has; only an undo before item 2 (the later merge of a branch that was never merged, above) takes the branch's tip. The range ends at B, so that a later commit, such as an unrelated change of `flake.lock`, is not reverted; the block names the branch's commits after B as not reverted. The commits it finds are the module (`claude-code.nix` and its import), decision 8's check and its test, the line-1 patch of the three copies and its two tests (Task 7's and Task 7b's), the ralph-loop derivation, and the flake's new inputs, with the fix commits that implementers added to them, such as Task 7b's. Each test goes with the code it imports: `scripts/test-ralph-loop-patch.nix`, `scripts/test-plugin-patch.nix` and `scripts/test-plugin-programs.nix` import files under `claude-code/`. The script commits stay, as the user decided. They are every commit of this plan whose files all lie under `scripts/` and include no `scripts/*.nix` file (the test commits are reverted with the code they import): the `feat(scripts)` and `fix(scripts)` commits of Tasks 1 to 9b and of Task 7b's step 1, with the fix commits implementers add to them, such as `996c211` and `b9e8cd5`; `d0da7bb`, a `fix(scripts)` commit that also changes `scripts/test-plugin-programs.nix`, is not one of them and is reverted with its test. This definition, not a count, decides, since implementers may add more. They stay because nothing that is built or evaluated uses their files (they hold no `.nix` file, and no `.nix` file of dothome reads `scripts/`), the scripts that use the flake when they run use only what dothome had before this plan (its `nixpkgs` input and its two `homeConfigurations`), and the scripts serve again in phase 2 and in later plugin and flake updates. Then the user merges the reverts into master, and they are pushed only after asking, as "The reverts' merge into master, and their push" says below. Task 11's steps 2 and 4 do not apply to an undo: they compare master and the remote with the commit built at item 2, and after a revert master's tip is the last revert.
2. **The deletion (from Task 15, step 3):** the block of "The deletion's undo (stage 2)" below, which writes the 15 entries back with `plugin-action.sh enable @$M/reference/marketplace-entries.txt` (spec, Undo), skipping an entry already enabled. Before step 3, nothing was deleted.
3. **The uninstall (from Task 16, step 4):** the block of "The uninstall's undo (stage 3)" below, which puts back from `$M/backups/plugins-before-uninstall.tar.gz`, with `restore-plugins.sh` (Task 9b), the 15 install records, the 6 data folders and the cache folders that the cleanup has deleted since, and leaves `settings.json` and every other file under `~/.claude/plugins/` as they are. Before step 4, nothing was uninstalled, and before step 3 the archive does not exist.

**`settings.json` in stages 2 and 3.** Neither stage puts a copy back. Stage 3 does not touch the file; stage 2 writes the 15 entries again with `claude plugin enable`, which changes only their entries and keeps every other change. Measured on copies of `~/.claude/plugins` in a session's scratchpad, with a `settings.json` written for the test (2026-12-15, Claude Code 2.1.337, without network, `CLAUDE_CONFIG_DIR` and `HOME` pointed at the copies):
- After the 15 keys are deleted, as `delete-plugin-entries.sh` does, `enable` for each exits 0 and writes it back as `true`: the same entries and values as before, but the 15 keys come after the keys that were not deleted (rust-analyzer-lsp's), so the bytes differ from the copy taken before the deletion.
- A change planted in `settings.json` after the deletion is still there after `enable`.
- `enable` for an entry already enabled exits 1 and changes nothing; `enable` for a plugin with no install record exits 0 and writes an entry that hides the `@skills-dir` copy. `plugin-action.sh` skips the first and refuses the second (Task 9, step 4).
- The uninstall from the state item 7 leaves does not change `settings.json`. Putting back only the 15 records and the 6 data folders gives the state after the deletion, and `enable` for the 15 then gives the state after the switch (Task 9b, step 7).
- `claude plugin install` restored 13 of the 15 without network: huggingface-skills and superpowers come from another repository, which it could not clone. The undo does not use it.

**The uninstall's undo (stage 3).** It runs before stage 2, and changes nothing in `settings.json`.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
S=/home/francois/.claude/settings.json; N="$M/reference/settings-notices.txt"
old=$(sha256sum < "$S" | cut -c 1-16); want=$(tail -n 1 "$N" | cut -d ' ' -f 1)
if [ ${#old} -ne 16 ] || [ ${#want} -ne 16 ]; then echo "COULD NOT RUN: no sha256 to compare (settings.json: '$old', last notice: '$want'); nothing is run"; exit 2; fi
if [ "$old" = "$want" ]; then echo "settings.json is as last announced: $old"; else echo "STOP: settings.json is $old, the last notice says $want: a change nobody announced; nothing is run, ask the user"; exit 2; fi
"$R/scripts/run-check.sh" "$L" "undo: put back what the uninstall removed" -- "$R/scripts/restore-plugins.sh" "$M/backups/plugins-before-uninstall.tar.gz" /home/francois/.claude/plugins "$M/backups/installed_plugins.json.after-uninstall" "@$M/reference/marketplace-entries.txt"
new=$(sha256sum < "$S" | cut -c 1-16); if [ "$new" = "$old" ]; then echo "settings.json unchanged: $new"; else echo "DIFFERENT: settings.json changed during the put-back ($old -> $new); nothing is recorded, ask the user"; exit 1; fi
"$R/scripts/run-check.sh" "$L" "undo: plugin list as after the deletion" -- "$R/scripts/check-plugin-list.sh" after-deletion "$M/reference/declared-plugins.txt"
```
Expected:
1. `settings.json is as last announced: <16 hex digits>`.
2. `put back:` lines for the 6 data folders and for each cache folder the cleanup has deleted (none within 14 days of the uninstall), `kept:` lines for the others, `records: … put back in installed_plugins.json`, then PASS.
3. `settings.json unchanged: <16 hex digits>`.
4. The plugin list's PASS: the state just before item 8, the 15 installed with no entry, the 14 `@skills-dir` copies loaded.

A `.orphaned_at` marker left in a kept cache folder right after the put-back is not a failure (spec, Undo): measured, it is gone once the plugin is enabled again (stage 2) and a list has run. If `restore-plugins.sh` says `installed_plugins.json changed after the uninstall`, a plugin was installed, or Claude Code rewrote the file, after the uninstall: the user decides (spec, Undo). A COULD NOT RUN, the STOP, DIFFERENT or a FAIL stops the undo and goes to the user (rule 3); the block's own COULD NOT RUN (no sha256 to compare) and the STOP come before anything is put back. `restore-plugins.sh` refuses in two ways (its messages, and those of `lib/common.sh`, at 1d1439e). A refusal before its first change in the plugins folder, the `mkdir` of a missing parent folder at line 213 (or the temporary folder of line 220 when no parent folder is missing, or line 247's temporary file when every folder is kept), changes nothing. Its own refusals there say so, "nothing is put back" (lines 66 to 208); the others do not say it, and change nothing either: its usage message (line 58) and the library-loading line (line 41); `lib/common.sh`'s `expand_names`, "cannot read the names file …" (line 89) and "no name given: …" (line 97), called at line 61, and `need_jq`'s three messages (lines 107, 108 and 111), called at line 72; the library's checks when it loads (lines 69, 74 and 77); and its generic COULD NOT RUN, for a verdict in a subshell or a pipeline (line 57, then the exit trap's line 28), a signal (line 32) or a stop before a verdict (line 36). Those generic ones can also come after the first change, on a signal for example, and then name neither phrase: the `made:` and `put back:` lines printed before them tell what is back, the folder being made or put back at that moment aside. A COULD NOT RUN after the first change, while it makes the parent folders, puts the folders back, checks them or writes the records (lines 213 to 254), says "the folders listed above are back, the records are not": eight of these twelve messages exactly, and four with a difference: line 215 adds ": do not run it again; ask the user" (a parent folder made but not given the archive's mode), line 225 names a folder that appeared during the run, which is not put back, line 228 names a folder put back before its temporary folder could be removed, and line 252 adds ": ask the user". The folders of the `made:` and `put back:` lines stay back, and so do the parent folder named at line 215 and the folder named back at line 228, which have no such line; the records stay out, as after the uninstall. Run again, it would keep those folders as they are (`kept: … (exists)`) and put back the rest, but it checks only what it puts back and makes itself: a folder it keeps, the one that appeared during the run included, and a parent folder already there are not compared with the archive. Since 1d1439e each made parent folder gets the archive's mode right after its `mkdir` (lines 213 to 215), so a stop leaves no made parent folder with another mode, short of line 215 itself (its chmod failed) or a signal between those two lines. The user decides whether to run it again, knowing this. Two of the twelve go to the user rather than to a run again: line 215 says not to run it again, and line 252 ("installed_plugins.json changed during the run …: ask the user") is the case the spec sends to the user (spec, Undo). After it, a run again refuses before any change, at line 86 ("… is not a readable regular file; nothing is put back", for a link or a file that is not regular or not readable) or at check 1, line 93 ("installed_plugins.json changed after the uninstall; nothing is put back: ask the user"), unless the file is by then back to the copy taken after the uninstall, byte for byte: it then passes those checks and goes on. A FAIL of its checks after the changes, a folder that is not the archive's (line 239), a parent folder's mode that is not the archive's (line 243), or an `installed_plugins.json` that is not the archive's file with the live file's mode (line 258), says "do not run it again; ask the user": for the first two, a second run would keep that folder as one that was there, and pass. After a partial uninstall (Task 16, step 4 stopped with `failed after K of 15 entries`), the plugins not uninstalled still have their records, in `installed_plugins.json` and in the copy taken after the uninstall: `restore-plugins.sh` refuses (`… still has a record in installed_plugins.json: it was not uninstalled`), changing nothing, and the case goes to the user (rule 3), who decides what is put back. The script takes names, so the K uninstalled can be put back alone once the user has decided. Then stage 2.

**The deletion's undo (stage 2).** Task 15, step 5 offers it as its revert too. It writes the 15 entries back with `claude plugin enable … --scope user` (spec, Undo); it never puts back the copy taken before the deletion.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-1.log
S=/home/francois/.claude/settings.json; N="$M/reference/settings-notices.txt"
old=$(sha256sum < "$S" | cut -c 1-16); want=$(tail -n 1 "$N" | cut -d ' ' -f 1)
if [ ${#old} -ne 16 ] || [ ${#want} -ne 16 ]; then echo "COULD NOT RUN: no sha256 to compare (settings.json: '$old', last notice: '$want'); nothing is run"; exit 2; fi
if [ "$old" = "$want" ]; then echo "settings.json is as last announced: $old"; else echo "STOP: settings.json is $old, the last notice says $want: a change nobody announced; nothing is run, ask the user"; exit 2; fi
"$R/scripts/run-check.sh" "$L" "undo: enable the 15 marketplace entries" -- "$R/scripts/plugin-action.sh" enable "@$M/reference/marketplace-entries.txt"
new=$(sha256sum < "$S" | cut -c 1-16)
if [ ${#new} -ne 16 ]; then echo "COULD NOT RUN: no sha256 of settings.json after the enable; nothing is recorded, ask the user"; exit 2; elif [ "$new" = "$old" ]; then echo "settings.json unchanged: $new"; else echo "$new $(date -Is) undo, stage 2: the 15 marketplace entries enabled again" >> "$N"; echo "NOTICE to send to alif-b1: settings.json $old -> $new"; fi
"$R/scripts/run-check.sh" "$L" "undo: plugin list as after the switch" -- "$R/scripts/check-plugin-list.sh" after-switch "$M/reference/declared-plugins.txt"
```
Expected:
1. `settings.json is as last announced: <16 hex digits>`.
2. For the 15 entries, `done: enable …` lines and `already enabled: … (user)` lines (an entry another session enabled meanwhile; Task 9, step 4), then PASS `enable: 15 entries, <E> enabled, <A> already enabled`; then `NOTICE to send to alif-b1: settings.json <old> -> <new>`: send it as the protocol says, with the two values only. When all 15 were already enabled, `settings.json unchanged` instead.
3. The plugin list's PASS, as Task 14 had it.

Afterwards `settings.json` is not byte for byte the copy taken before the deletion, even when nothing else changed: the 15 keys come back after the others (measured, above); its entries and values are those of before the deletion, with any change announced since. If `plugin-action.sh` refuses an entry that is not installed, its record is not back: run stage 3 first, or ask the user. A COULD NOT RUN or the STOP ends the block with `exit 2` (the Bash tool reports exit code 2); those of the first checks come before anything is enabled. Each stops the undo and goes to the user (rule 3).

**Master back to GitHub's master (between Task 11's merge and its push).** Before the session proposes the move, the block checks four things:
1. Nothing was pushed: GitHub's master, fetched now, is still the one Task 11, step 1 recorded before the merge, and it does not hold the built commit, the one Task 11, step 2 compares master with.
2. Master is still that built commit: no other merge or commit came after the merge Task 11, step 2 checked, so the commits it listed are the ones the move drops from master.
3. Master had no commit before the merge that GitHub's master lacked (both recorded at Task 11, step 1), since moving master back would drop such a commit from master.
4. Every commit on master that GitHub's master lacks is also on the branch `claude-code-plugins`, so moving master back loses none of them.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; F=$M/builds/item2/origin-master-before-merge; FM=$M/builds/item2/master-before-merge; FB=$M/builds/item2/commit
rec=$(cat "$F" 2>/dev/null); [ -n "$rec" ] || { echo "COULD NOT RUN: no record of GitHub's master before the merge in $F"; exit 2; }
mrec=$(cat "$FM" 2>/dev/null); [ -n "$mrec" ] || { echo "COULD NOT RUN: no record of master before the merge in $FM"; exit 2; }
built=$(cat "$FB" 2>/dev/null); [ -n "$built" ] || { echo "COULD NOT RUN: no record of the built commit in $FB"; exit 2; }
git -C "$R" fetch origin || { echo "COULD NOT RUN: git fetch origin failed; nothing is checked"; exit 2; }
now=$(git -C "$R" rev-parse --verify origin/master) || { echo "COULD NOT RUN: no origin/master"; exit 2; }
echo "GitHub's master before the merge: $rec"; echo "GitHub's master now: $now"
[ "$now" = "$rec" ] || { echo "STOP: GitHub's master moved since Task 11, step 1: something was pushed; master is not moved back"; exit 1; }
main=$(git -C "$R" rev-parse --verify master) || { echo "COULD NOT RUN: no master"; exit 2; }
echo "master: $main"; echo "built commit: $built"
[ "$main" = "$built" ] || { echo "STOP: master is not the built commit Task 11, step 2 checked: master changed since the merge, or no merge was made"; exit 1; }
git -C "$R" merge-base --is-ancestor "$built" origin/master; s=$?
[ "$s" -eq 1 ] || { if [ "$s" -eq 0 ]; then echo "STOP: GitHub's master already holds the built commit: it was pushed"; exit 1; fi; echo "COULD NOT RUN: git merge-base failed (status $s)"; exit 2; }
echo "master is the built commit, and GitHub's master does not hold it"
k=$(git -C "$R" rev-list --count "$rec..$mrec") || { echo "COULD NOT RUN: git rev-list $rec..$mrec failed"; exit 2; }
[ "$k" -eq 0 ] || { echo "STOP: master had $k commit(s) before the merge that GitHub's master lacked; moving master back would drop them from master:"; git -C "$R" log --oneline "$rec..$mrec"; exit 1; }
echo "master before the merge had no commit that GitHub's master lacked"
git -C "$R" log --oneline origin/master..master; echo "commits on master that GitHub's master does not have: $(git -C "$R" rev-list --count origin/master..master)"
n=$(git -C "$R" rev-list --count origin/master..master ^claude-code-plugins) || { echo "COULD NOT RUN: git rev-list failed"; exit 2; }
[ "$n" -eq 0 ] || { echo "STOP: $n of them are not on the branch claude-code-plugins; moving master back would lose them:"; git -C "$R" log --oneline origin/master..master ^claude-code-plugins; exit 1; }
echo "all of them are on the branch claude-code-plugins: moving master back loses none of them"
```
Expected:
1. GitHub's master before the merge and now: the same sha.
2. master and the built commit: the same sha, then "master is the built commit, and GitHub's master does not hold it".
3. "master before the merge had no commit that GitHub's master lacked".
4. The commits Task 11, step 2 listed, then their count.
5. "all of them are on the branch claude-code-plugins: moving master back loses none of them".

A STOP or COULD NOT RUN goes to the user (rule 3); stage 1's reverts and their merge are then the other way, their push asked for as "The reverts' merge into master, and their push" says below. A merge commit made by the user's merge stops here too (it is not the built commit, or not on the branch), and the user decides whether it may be dropped. Otherwise ask: "Nothing is on GitHub yet, so the merge can be dropped instead of reverted. Please move master back to GitHub's master, for example `git -C /home/francois/Devel/nix/dothome fetch origin +master:master`, which sets master to GitHub's master without switching your checkout (git refuses it while master is checked out). The commits stay on the branch `claude-code-plugins`. Tell me when it is done." The session never moves master itself (rule 6). Wait for the user, then check:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; F=$M/builds/item2/origin-master-before-merge
rec=$(cat "$F" 2>/dev/null); [ -n "$rec" ] || { echo "COULD NOT RUN: no record of GitHub's master before the merge in $F"; exit 2; }
main=$(git -C "$R" rev-parse --verify master) && gh=$(git -C "$R" rev-parse --verify origin/master) || { echo "COULD NOT RUN: master or origin/master cannot be read"; exit 2; }
echo "master: $main"; echo "GitHub's master, as fetched: $gh"; echo "GitHub's master before the merge: $rec"
if [ "$main" = "$gh" ] && [ "$main" = "$rec" ]; then echo "master is back at GitHub's master, as before the merge"; else echo "DIFFERENT: master is not GitHub's master as recorded before the merge"; exit 1; fi
```
Expected: the three shas are the same, then "master is back at GitHub's master, as before the merge". DIFFERENT stops the undo and goes to the user.

**The rollback's checks (stage 1).** The rollback takes the links of the 14 out of `~/.claude/skills`, so the 15 marketplace entries must be enabled again first (spec, Undo: stage 2 before the rollback). The block first runs `check-plugin-list.sh after-switch`, and stops with `run stage 2 first` unless it passes. The rest checks the system: `sudo nixos-rebuild switch --rollback` runs `nix-env --rollback` on the system profile, which goes to the highest generation below the current one, not to a recorded one. So before asking for it, the running system and the system profile must be the generation Task 13 made, and the generation below it must be the one Task 13, step 1 recorded:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration; S=/run/current-system; P=/nix/var/nix/profiles; F=$M/builds/item4/system.path; FR=$M/builds/item4/profile-before-switch
R=/home/francois/Devel/nix/dothome; L=$M/phase-1.log
"$R/scripts/run-check.sh" "$L" "undo, before the rollback: the plugin list is as after the switch" -- "$R/scripts/check-plugin-list.sh" after-switch "$M/reference/declared-plugins.txt"; s=$?
if [ "$s" -eq 0 ]; then echo "the plugin list is as after the switch: the 15 entries are enabled"; elif [ "$s" -eq 1 ]; then echo "STOP: the plugin list is not as after the switch: run stage 2 first (after stage 3, if the uninstall ran); no rollback is asked for"; exit 1; else echo "COULD NOT RUN: the plugin list could not be checked (status $s); no rollback is asked for"; exit 2; fi
built=$(cat "$F" 2>/dev/null); [ -n "$built" ] || { echo "COULD NOT RUN: no $F"; exit 2; }
rec=$(cat "$FR" 2>/dev/null); [ -n "$rec" ] || { echo "COULD NOT RUN: no $FR (Task 13, step 1 records it)"; exit 2; }
cur=$(readlink -f "$S"); echo "running: $cur"; echo "built at Task 12: $built"
[ "$cur" = "$built" ] || { echo "STOP: the running system is not the one Task 13 switched to; no rollback is asked for"; exit 1; }
echo "the running system is the one Task 13 switched to"
curl=$(readlink "$P/system"); cn=${curl#system-}; cn=${cn%-link}
case $cn in ''|*[!0-9]*) echo "COULD NOT RUN: $P/system is '$curl', not system-<N>-link"; exit 2 ;; esac
[ "$(readlink -f "$P/system")" = "$built" ] || { echo "STOP: the system profile ($curl) is not the generation Task 13 made; no rollback is asked for"; exit 1; }
t=$(find "$P" -maxdepth 1 -name 'system-*-link' -printf '%f\n' | sed -nE 's/^system-([0-9]+)-link$/\1/p' | awk -v c="$cn" '$1 < c' | sort -n | tail -1)
if [ -n "$t" ]; then to="system-$t-link"; else to="no older generation"; fi; echo "system profile: $curl; the rollback would go to: $to; recorded before Task 13: $rec"
[ "$to" = "$rec" ] || { echo "STOP: the rollback would not go back to the generation recorded before Task 13; no rollback is asked for"; exit 1; }
echo "the rollback goes back to the generation recorded before Task 13"
```
Expected: the plugin list's PASS and `the plugin list is as after the switch: the 15 entries are enabled`; then the two paths are the same, then "the running system is the one Task 13 switched to", then the profile line with the rollback going to the recorded generation, then "the rollback goes back to the generation recorded before Task 13". The plugin list's STOP means that stage 2 (after stage 3, if the uninstall ran) has not run or has not brought the list back: run it, then these checks again; if the list was never as after the switch (Task 14, step 2 did not pass), the user decides. Any other STOP or COULD NOT RUN goes to the user (rule 3), and no rollback is asked for: after another switch, a `nixos-rebuild boot`, an earlier rollback or a garbage collection of old generations, the rollback would not go back to the system this plan started from, or would fail. If the recorded generation still exists (`ls /nix/var/nix/profiles`), the user may instead switch to it explicitly, in a terminal, where `<N>` is the number in the recorded `system-<N>-link`:

1. `sudo nix-env -p /nix/var/nix/profiles/system --switch-generation <N>`
2. `sudo systemd-run -E LOCALE_ARCHIVE -E NIXOS_INSTALL_BOOTLOADER=0 -E NIXOS_NO_CHECK --collect --no-ask-password --quiet --service-type=exec --unit=nixos-rebuild-switch-to-configuration --wait --verbose --output=cat /nix/var/nix/profiles/system-<N>-link/bin/switch-to-configuration switch`

The second command activates that generation the way `nixos-rebuild switch` does (nixos-rebuild-ng 27.05, `nixos_rebuild/nix.py`: the prefix at lines 39 to 54, the call at lines 756 to 790, with `--wait --verbose --output=cat` because this systemd is 262). The activation runs in its own transient unit, so closing the terminal or pressing Ctrl-C ends only the command that waits, not the activation. Under `sudo`, `-E LOCALE_ARCHIVE` and `-E NIXOS_NO_CHECK` take their values from the environment `sudo` gives systemd-run, the same one `sudo nixos-rebuild` would pass on, and `NIXOS_INSTALL_BOOTLOADER=0` is the value nixos-rebuild sets. If the activation is interrupted anyway, running the second command again before any reboot finishes it, once the interrupted activation has ended: switch-to-configuration keeps the units it still has to start, restart and reload in `/run/nixos/start-list`, `restart-list` and `reload-list`, reads them again when it starts, and deletes each list once its jobs are done (nixpkgs, `pkgs/by-name/sw/switch-to-configuration-ng/src/main.rs`); a reboot empties `/run`. While an activation runs, systemd refuses a second start under the same unit name: systemd-run then says the unit "was already loaded or has a fragment file" and ends with status 1, and nothing else happens. So the check after the rollback below begins with `systemctl is-active nixos-rebuild-switch-to-configuration.service` and STOPs while it prints `active`, `activating`, `deactivating`, `reloading` or `refreshing`: an activation is then still running, even when the command that waits has ended. The session waits, then runs the check again (`journalctl -u nixos-rebuild-switch-to-configuration` shows how the activation ended: "Deactivated successfully" after a success, "Failed with result" after a failure). The user decides and runs both commands; the session never does. The check after the rollback below applies to them as well.

Then ask: "Please run `sudo nixos-rebuild switch --rollback` in a terminal, and tell me when it is done." It activates through the same unit, `nixos-rebuild-switch-to-configuration`, so the check below STOPs while its activation still runs, as described above. The rollback is never run a second time: it moves the system profile one generation back before it starts the activation (nixos-rebuild-ng 27.05, `nixos_rebuild/services.py`: `nix-env --rollback` at lines 314 to 324, through `nix.py` lines 652 to 660, before `_activate_system` at line 355), so a second run would take the profile one more generation back, even when systemd refuses its activation. If its activation has to be finished, the explicit switch's second command above does it, with `<N>` the number of the recorded generation, which the system profile then already points to. Wait for the user, then check:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration; S=/run/current-system; P=/nix/var/nix/profiles; F=$M/builds/item4/profile-before-switch
act=$(systemctl is-active nixos-rebuild-switch-to-configuration.service)
case $act in inactive|failed) ;; active|activating|deactivating|reloading|refreshing) echo "STOP: an activation is still running (nixos-rebuild-switch-to-configuration.service is $act): wait until it has ended, then run this check again"; exit 1 ;; *) echo "COULD NOT RUN: systemctl is-active nixos-rebuild-switch-to-configuration.service printed '$act'"; exit 2 ;; esac
L=/run/nixos; [ ! -e "$L" ] || [ -x "$L" ] || { echo "COULD NOT RUN: $L cannot be searched"; exit 2; }
for l in start-list restart-list reload-list; do [ ! -s "$L/$l" ] || { echo "DIFFERENT: $L/$l still lists $(tr '\n' ' ' < "$L/$l"): an activation was interrupted before it finished; the explicit switch's second command (The rollback's checks) finishes it, with <N> the number of the generation recorded in $F"; exit 1; }; done
rec=$(cat "$F" 2>/dev/null); [ -n "$rec" ] || { echo "COULD NOT RUN: no $F (Task 13, step 1 records it)"; exit 2; }
now=$(readlink "$P/system"); cur=$(readlink -f "$S"); want=$(readlink -f "$P/$rec")
echo "system profile now: $now"; echo "system profile before Task 13: $rec"; echo "running: $cur"; echo "that generation's system: $want"
hm=$(systemctl show home-manager-francois.service -p Result -p ActiveState -p ExecMainStatus) || { echo "COULD NOT RUN: systemctl show home-manager-francois.service failed"; exit 2; }
echo "$hm"
if [ "$now" = "$rec" ] && [ "$cur" = "$want" ]; then echo "the system is back at the generation it ran before Task 13"; else echo "DIFFERENT: the system is not back at the generation recorded before Task 13"; exit 1; fi
if printf '%s\n' "$hm" | grep -qxF -- 'ActiveState=active' && printf '%s\n' "$hm" | grep -qxF -- 'Result=success' && printf '%s\n' "$hm" | grep -qxF -- 'ExecMainStatus=0'; then echo "home-manager succeeded"; else echo "DIFFERENT: home-manager-francois.service is not ActiveState=active with Result=success and ExecMainStatus=0: the links under ~/.claude may not be back"; exit 1; fi
```
Expected: no STOP; the same profile link twice and the same path twice, the three lines of `systemctl show` with `ActiveState=active`, `Result=success` and `ExecMainStatus=0` (as at Task 13, step 2), then "the system is back at the generation it ran before Task 13" and "home-manager succeeded". A STOP means an activation is still running: wait, then run the check again. DIFFERENT or COULD NOT RUN stops the undo and goes to the user. A DIFFERENT that names a list under `/run/nixos` means that an activation ended before its jobs were done, killed or failed after its activation script had already pointed `/run/current-system` to the generation. switch-to-configuration never stops home-manager-francois.service, whose unit has `X-StopIfChanged=false`: it records the unit in `restart-list` and restarts it only after the activation script (`main.rs` of the running system's nixpkgs 27.05: the record at lines 746 to 751, the activation script at line 2231, the restarts at lines 2523 to 2548). Without the two lines that read these lists, the generation check and Task 13's home-manager run would both pass while the links under `~/.claude` are not back. On this machine, five activations between 2026-06-29 and 2026-08-28 ended that way, in a panic (status 101) 1 to 2 seconds after systemd's re-execution, which comes after the activation script. The user may then run the explicit switch's second command above, with `<N>` the number of the recorded generation, and the session runs the check again. Only a list that is not empty counts: a successful run can leave an empty `reload-list` behind (`unrecord_unit`, lines 859 to 876). `/run/nixos` is created with mode 0755 (lines 1804 to 1806); one that exists but cannot be searched gives COULD NOT RUN.

**The reverts (stage 1).** One `git revert` command over the whole list, newest first, with git's default behaviour: one revert commit per commit, each with git's own message, `Revert "<subject>"` and then "This reverts commit <sha>." (the user's decision of 2026-12-15, in the user's words: "it's preferable to keep the default behavior of Git because it's easier to track later. But I still want it to do it in one command, but one command without the --no commit."). Rule 6's two closing lines come from the editor: the session's shell sets `GIT_EDITOR` to `true`, so the block sets it, for this one command, to `git interpret-trailers --in-place` with the two lines, which only appends them to git's message, and passes `--edit`, so that git calls it for each revert commit. The block computes its list from git when it runs (the user's decision of 2026-12-15, stage 1 above). B is the commit recorded in `$M/builds/item2/commit` when that file exists, the branch's tip otherwise, and the block says which. It checks that B is a commit on the branch after `eac837d`, with no merge commit between them, since one revert per commit cannot undo a merge. It then takes, newest first, the commits from `eac837d` to B that change a file outside `scripts/` and `docs/`, or a `scripts/*.nix` test set, which imports files under `claude-code/`. It prints them, then the branch's commits after B, which it does not revert. Any of these checks, an empty list included, stops it before anything is reverted. Only then does it record HEAD as H0 and run the command; after it, it writes the revert commits it made (`git rev-list H0..HEAD`, newest first) to `$M/work/undo-stage-1-reverts`, for the redo below. It refuses a working tree that is not clean, so that the revert commits hold nothing else. It also refuses to run while `$M/work/undo-stage-1-reverts` exists, since an undo was then made and not redone: with B the branch's tip, a second undo would take the first one's reverts into its list, and its redo would end with status 0 and the tree still undone (the plan review of 2026-12-15; measured in scratch the same day, with 28 reverts at `f4b7a2e`). It stops at the first problem.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; FB=$M/builds/item2/commit; FR=$M/work/undo-stage-1-reverts; A=eac837d
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
[ -z "$(git -C "$R" status --porcelain)" ] || { echo "COULD NOT RUN: the working tree is not clean; nothing is reverted"; git -C "$R" status --porcelain; exit 2; }
[ ! -e "$FR" ] || { echo "COULD NOT RUN: $FR exists: an undo was made and not redone; nothing is reverted"; exit 2; }
if [ -e "$FB" ]; then B=$(cat "$FB"); why="the commit built at item 2, recorded in $FB"; else B=$(git -C "$R" rev-parse claude-code-plugins); why="the branch's tip: no commit was built at item 2"; fi
Bc=$(git -C "$R" rev-parse --verify --quiet "${B}^{commit}") || { echo "COULD NOT RUN: B ('$B') is not a commit; nothing is reverted"; exit 2; }; B=$Bc
echo "B: $B, $why"
git -C "$R" merge-base --is-ancestor "$A" "$B" && git -C "$R" merge-base --is-ancestor "$B" claude-code-plugins || { echo "COULD NOT RUN: B is not on the branch after $A; nothing is reverted"; exit 2; }
mg=$(git -C "$R" rev-list --merges "$A..$B") || { echo "COULD NOT RUN: git rev-list failed; nothing is reverted"; exit 2; }
[ -z "$mg" ] || { echo "COULD NOT RUN: merge commits between $A and B, which one revert each cannot undo; nothing is reverted"; git -C "$R" log --oneline --merges "$A..$B"; exit 2; }
built=$(git -C "$R" log --format=%H "$A..$B" -- . ':(exclude)scripts' ':(exclude)docs') && tests=$(git -C "$R" log --format=%H "$A..$B" -- 'scripts/*.nix') && all=$(git -C "$R" rev-list --topo-order "$A..$B") || { echo "COULD NOT RUN: git could not list the commits between $A and B; nothing is reverted"; exit 2; }
sel=$'\n'"$built"$'\n'"$tests"$'\n'; shas=()
while read -r C; do
  [ -n "$C" ] || continue
  case $sel in *$'\n'"$C"$'\n'*) shas+=("$C"); echo "found $C $(git -C "$R" log -1 --format=%s "$C")" ;; esac
done <<<"$all"
[ "${#shas[@]}" -gt 0 ] || { echo "COULD NOT RUN: no commit between $A and B changes what is built; nothing is reverted"; exit 2; }
echo "found, newest first: ${#shas[@]} commit(s) between $A and B that change what is built"
git -C "$R" log --format='after B, not reverted: %h %s' "$B..claude-code-plugins"
H0=$(git -C "$R" rev-parse HEAD) || { echo "COULD NOT RUN: git rev-parse HEAD failed; nothing is reverted"; exit 2; }; echo "H0: $H0, the branch before the reverts"
if ! GIT_EDITOR='git interpret-trailers --in-place --trailer "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" --trailer "Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"' git -C "$R" revert --edit "${shas[@]}" </dev/null; then
  RH=$(git -C "$R" rev-parse -q --verify REVERT_HEAD) && echo "git stopped at: $(git -C "$R" log -1 --format='%h %s' "$RH")"
  git -C "$R" log --format='reverted already: %h %s' "$H0..HEAD"; git -C "$R" status --short
  echo "COULD NOT RUN: git revert stopped before the end; the sequence stays open: the user decides between git -C $R revert --continue, once the conflict is resolved and with this block's GIT_EDITOR, and git -C $R revert --abort, which goes back to $H0"; exit 2
fi
git -C "$R" rev-list "$H0..HEAD" > "$FR" || { echo "COULD NOT RUN: the reverts are made, but their list could not be written to $FR"; exit 2; }; echo "the reverts, newest first, recorded in $FR"
git -C "$R" log --format='%h %s%n%(trailers:only,unfold)' "$H0..HEAD"; git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. "on the branch claude-code-plugins", then "B: <sha>, the commit built at item 2, recorded in …/builds/item2/commit", or, before item 2, "B: <sha>, the branch's tip: no commit was built at item 2".
2. Lines "found <sha> <subject>", newest first, before any revert: the commits from `eac837d` to B that change a file outside `scripts/` and `docs/`, or a `scripts/*.nix` test set, "feat(flake): pin claude-code and the plugin sources as inputs" the last of them. Then "found, newest first: <n> commit(s) between eac837d and B that change what is built", and a line "after B, not reverted: <sha> <subject>" for each commit of the branch after B, if there is one (plan revisions, for example).
3. "H0: <sha>, the branch before the reverts", then, for each commit found, newest first, git's lines: `[claude-code-plugins <sha>] Revert "<subject>"` and the change's summary (a commit that created files shows `delete mode` lines for them, and Task 7b's patch test commit, which deleted Task 7's test, shows `create mode` lines for those two files); then "the reverts, newest first, recorded in …/work/undo-stage-1-reverts".
4. The reverts, newest first (the revert of "feat(flake): pin claude-code and the plugin sources as inputs" on top), each followed by its two closing lines; then nothing between the porcelain command and `porcelain-end`.

A COULD NOT RUN stops the undo and goes to the user (rule 3), with what `git -C "$R" status` shows: an undo made and not redone (`$M/work/undo-stage-1-reverts` exists), a B that is not a commit on the branch after `eac837d`, a merge commit between them or an empty list (nothing is reverted then), git stopping before the end of the list, or a list of the reverts that could not be written. When git stops, on a conflict for example, the block names the commit git could not revert ("git stopped at: …"), the reverts already committed ("reverted already: …") and the files git left half reverted, and it leaves the sequence open. The user decides between `git -C "$R" revert --abort`, which takes the branch back to H0 and drops the reverts already made, and going on: once the conflict is resolved and its files are staged (`git add` or `git rm`), the block below runs `git revert --continue` with the block's `GIT_EDITOR` and no input, as the reverts ran. With the session's `GIT_EDITOR`, `true`, the commit resolved and the ones after it would lack rule 6's two lines (both measured in scratch, 2026-12-15).
```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
if GIT_EDITOR='git interpret-trailers --in-place --trailer "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" --trailer "Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"' git -C "$R" revert --continue </dev/null; then echo "the sequence is ended"; else echo "COULD NOT RUN: git revert --continue stopped; the sequence stays open"; git -C "$R" status --short; exit 2; fi
```
Expected: git's lines `[claude-code-plugins <sha>] Revert "<subject>"` (`Reapply "<subject>"` in the redo) and the change's summary for each commit left, the one resolved first, then "the sequence is ended". "COULD NOT RUN: git revert --continue stopped" means that git stopped again, at a later commit, or that no revert is in progress: the same decision, with the user. Once the sequence is ended, the session writes `git -C "$R" rev-list <H0>..HEAD` to `$M/work/undo-stage-1-reverts`, `<H0>` being the sha of the block's line "H0: …": the record the redo reads. After the redo's own sequence, the session renames that record instead ("The redo (stage 1)" below). Measured in scratch on 2026-12-15, under zsh and bash: the reverts stopped on a planted conflict after 9 of 14 at `f4b7a2e`, and this block ended the sequence, all 14 reverts with the two lines; the redo then gave back the tree.

**The redo (stage 1).** Redoing phase 1 after these reverts starts with a revert of the reverts, not with Tasks 1 to 9b again: the scripts of the kept script commits would already exist, and the red steps would no longer be red. The block below reads the revert commits from `$M/work/undo-stage-1-reverts`, newest first, checks that each is a commit on the branch, and runs one `git revert` over them, newest first, in the same form as the reverts (the user's decision of 2026-12-15, above). Git names each new commit `Reapply "<subject>"`, as git 2.56.1 does for the revert of a revert (measured in scratch, 2026-12-15), with "This reverts commit <sha>." and rule 6's two lines. It then renames the record to `undo-stage-1-reverts.redone`, so that a second redo finds no list and stops. It refuses a working tree that is not clean, and it stops at the first problem. Git stopping is handled as for the reverts, with the same `--continue` block; once the redo's sequence is ended, the session renames the record to `undo-stage-1-reverts.redone`, as the block does when the redo runs to the end.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; FR=$M/work/undo-stage-1-reverts
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
[ -z "$(git -C "$R" status --porcelain)" ] || { echo "COULD NOT RUN: the working tree is not clean; nothing is reverted"; git -C "$R" status --porcelain; exit 2; }
shas=()
if [ -r "$FR" ]; then
  while read -r C; do
    [ -n "$C" ] || continue
    git -C "$R" merge-base --is-ancestor "$C" claude-code-plugins 2>/dev/null || { echo "COULD NOT RUN: $C, in $FR, is not a commit on the branch; nothing is reverted"; exit 2; }
    shas+=("$C"); echo "found $C $(git -C "$R" log -1 --format=%s "$C")"
  done < "$FR"
fi
[ "${#shas[@]}" -gt 0 ] || { echo "COULD NOT RUN: no list of the reverts in $FR (missing or empty); nothing is reverted"; exit 2; }
H0=$(git -C "$R" rev-parse HEAD) || { echo "COULD NOT RUN: git rev-parse HEAD failed; nothing is reverted"; exit 2; }; echo "H0: $H0, the branch before the reverts"
if ! GIT_EDITOR='git interpret-trailers --in-place --trailer "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" --trailer "Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"' git -C "$R" revert --edit "${shas[@]}" </dev/null; then
  RH=$(git -C "$R" rev-parse -q --verify REVERT_HEAD) && echo "git stopped at: $(git -C "$R" log -1 --format='%h %s' "$RH")"
  git -C "$R" log --format='reverted already: %h %s' "$H0..HEAD"; git -C "$R" status --short
  echo "COULD NOT RUN: git revert stopped before the end; the sequence stays open: the user decides between git -C $R revert --continue, once the conflict is resolved and with this block's GIT_EDITOR, and git -C $R revert --abort, which goes back to $H0"; exit 2
fi
mv "$FR" "$FR.redone" || { echo "COULD NOT RUN: the redo is made, but $FR could not be renamed to $FR.redone"; exit 2; }
git -C "$R" log --format='%h %s%n%(trailers:only,unfold)' "$H0..HEAD"; git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: "on the branch claude-code-plugins"; a line "found <sha> Revert "<subject>"" for each revert, newest first (the revert of "feat(flake): pin claude-code and the plugin sources as inputs" first); "H0: <sha>, the branch before the reverts"; then, for each, git's lines `[claude-code-plugins <sha>] Reapply "<subject>"` and the change's summary; then the new commits, newest first, each followed by its two closing lines, and nothing between the porcelain command and `porcelain-end`. A COULD NOT RUN stops the redo and goes to the user (rule 3), as for the reverts: no list in `$M/work/undo-stage-1-reverts` (missing, empty, or renamed by a redo already made), a listed commit that is not on the branch, or git stopping before the end of the list. After a `--continue` that ends the redo's sequence ("the sequence is ended"), the session renames `$M/work/undo-stage-1-reverts` to `undo-stage-1-reverts.redone` (measured in scratch, 2026-12-15: a redo stopped on a planted conflict after 4 of 14, the `--continue` block ended it with the two lines on all 14, and the tree was `f4b7a2e`'s again).

**The reverts' merge into master, and their push (stage 1).** Task 11's checks compare master (step 2) and the remote (step 4) with the commit built at item 2; after a revert, master's tip is the last revert, so the undo uses the steps below instead, which compare both with the branch's tip.

**Ask for the merge.** Show `git -C "$R" log --oneline master..claude-code-plugins`, then ask: "The reverts are on the branch `claude-code-plugins`, up to `<the branch's tip>`, the last revert. Please merge it into master: the session never merges into master itself (rule 6). For example: `git -C /home/francois/Devel/nix/dothome fetch . claude-code-plugins:master`, which moves master to the branch's tip without switching your checkout, and refuses anything that is not a fast-forward. Tell me when it is done." Wait for the user.

**Check the merge.**
```bash
R=/home/francois/Devel/nix/dothome
tip=$(git -C "$R" rev-parse claude-code-plugins); main=$(git -C "$R" rev-parse master)
echo "branch $tip"; echo "master $main"; git -C "$R" log --oneline -1 claude-code-plugins
if [ "$main" = "$tip" ]; then echo "master's tip is the branch's tip"; else echo "DIFFERENT: master's tip is not the branch's tip"; fi
git -C "$R" log --oneline origin/master..master
```
Expected:
1. The two shas are the same; then the branch's last commit, the last revert (`Revert "…"`).
2. "master's tip is the branch's tip".
3. The commits the push would publish, newest first, up to the last revert.

Anything else stops the undo and goes to the user (rule 3): a master tip that is not the branch's tip (a merge commit, or other commits on master) would publish a commit this check did not see.

**Ask about the push:** "Push dothome's master to GitHub (origin)? It publishes the commits listed above, up to `<the branch's tip>`, the last revert." Push only on a yes.

**Push, and check that the remote holds the last revert.**
```bash
R=/home/francois/Devel/nix/dothome
tip=$(git -C "$R" rev-parse claude-code-plugins)
git -C "$R" push origin master
remote=$(git -C "$R" ls-remote origin refs/heads/master | cut -f1)
echo "remote $remote"; echo "branch $tip"; [ "$remote" = "$tip" ] && echo "SAME" || echo "DIFFERENT"
```
Expected: SAME. DIFFERENT stops the undo and goes to the user.

## Outline of phases 2 and 3

**Phase 2 (spec "Step 2"):**
- Runs `nix flake update superpowers claude-plugins-official huggingface-skills`, then `check-lock-pins.sh` with the new revisions plus `--unchanged-since`, so Claude Code stays at `1d5632bc`.
- Before any build, it reads and reports:
  - each plugin's skill names, before and after;
  - the plugin layout, line 1 of the 13 patched files, and every break of decision 8 at the new revisions (decision 8's check, run alone on each new folder);
  - any minimum Claude Code version a manifest asks for.
- Then the same builds with `build-configs.sh`. The byte comparison gets a new reference: `compare-plugins.sh` would gain a mode against the updated upstream trees, since the cache stays at the old revisions.
- Then the user's merge of the branch into master, the push after asking, `nix flake update home-fcaddet` through pkexec, the user's switch, `probe-session-skills.sh` and `check-synced-skills.sh` for the new session, and `test-ralph-stop-hook.sh` again.

**Phase 3 (spec "Step 3: serena"):**
- Starts by extending decision 8's check to handle its known limits (Task 7b, "Known limits"): serena is added beyond the 14, and the user's rule of 2026-12-15 is that no plugin beyond them is added before the check handles these cases.
- Adds `github:oraios/serena` as an input. Whether it follows nixpkgs is decided by building it both ways under heavy-job and comparing.
- Declares `programs.claude-code.mcpServers.serena`, with `serena` as command, by its name (decision 8), its package in the user's profile, and the arguments read from `external_plugins/serena/.mcp.json` at the pinned revision. Decision 8's check also reads the generated plugin `claude-code-home-manager`.
- Checks that the server starts and that `mcp__plugin_hm_serena__…` tools appear in a new session.
- Then measures whether serena downloads language servers at run time.
