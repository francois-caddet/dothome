# Claude Code and its plugins in home-manager: Implementation Plan, Phase 2 (the latest plugin versions)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> The user's rules come first, whichever skill runs the plan:
> - Run one task at a time, with its checks, then its review (rule 12). Each task ends with a report to the user; the next task then starts without waiting, unless rule 12 lists a reason to stop.
> - The gates marked **GATE** wait for the user.
> - No script chains one step into the next.
> - This phase starts only after phase 1 is closed; Task 0 checks it.
> - Every dothome commit goes on the branch `claude-code-plugins`, never on master. Master gets the work only by the user's merge, which Task 11 asks for before the push (rule 6).

(Line 3 of this file must stay the "REQUIRED SUB-SKILL" line: Task 7 reads the first 5 lines of each plan for its citations.)

**Goal:** The three plugin inputs, `superpowers`, `claude-plugins-official` and `huggingface-skills`, move to their upstream heads, and Claude Code stays at `1d5632bc` (2.1.337). What changes is read and reported to the user before anything is built, with the time security-guidance's prompt hook takes and the plugins' new or changed texts that contradict the user's `CLAUDE.md`. security-guidance becomes a patched derivation (design decision 12): no end-of-turn review, the SDK from Nix, and findings reported to the user, never fixed without the user's say. Before the update, dothome gets its own plugin, plugin-guard, whose SessionStart hook warns the user when Claude Code lists a plugin outside decision 8's check, and `scripts/check-plugin-list.sh steady` applies the same rule from a terminal (the user's decisions of 2026-12-16). At the end, a new session shows every skill, command and agent of the 14 upstream plugins under its name, and one commit review, started by the user, shows the patched plugin at work.

**Architecture:**
- In dothome, `flake.lock` changes, by one `nix flake update` of the three inputs, `claude-code.nix` changes, and so does `claude-code/plugins.nix`, the file of the plugins it declares. First, Task 5a adds home-manager assertions to `claude-code.nix`: the build refuses anything declared through `programs.claude-code` that Claude Code would load or run outside decision 8's check, a plugin, an MCP or LSP server, a skill, a hook, an agent, a command, an output style, a rule, a marketplace, or a key of its settings that runs a command (the user's decisions of 2026-12-16), and an undo of this phase keeps them. Then Task 5b adds dothome's own plugin, plugin-guard, the 15th of `claude-code/plugins.nix`: its SessionStart hook warns, at each session start, when Claude Code lists a plugin outside decision 8's check, or when one of dothome's plugins is not loaded (the user's decisions of 2026-12-16), and an undo of this phase keeps it too (the lead of this work's decision of 2026-12-16, under the user's delegation). Then security-guidance becomes a derivation, `claude-code/security-guidance.nix`, a copy of the upstream folder patched by `claude-code/security-guidance-patch.py` (design decision 12), which Task 9c puts in `claude-code/plugins.nix`. Like every other plugin since phase 1's Task 7b, it goes through decision 8's check. Phase 1 made three of the plugins copies whose listed files get line 1 `#!/usr/bin/env bash` (spec fact 17). Task 7 read line 1 of those 13 files, and ran that check, on the new revisions; it found breaks (fact 5), which fail the build by design (spec step 2 item 2), so Task 8 asked the user, and this plan was revised for the user's decisions of 2026-12-18 (the spec amendment of that day). Task 9 puts Task 6's saved lock back, checks the record of the user's acceptance of superpowers' changed `hooks/run-hook.cmd`, reviewed against decision 8 before this plan's approval, and commits the lock. Task 9.1 names each patched file with its own line 1, makes superpowers a copy whose `hooks/session-start` gets `#!/usr/bin/env sh`, and takes huggingface-skills as it is (its listed file is gone). Task 9.2 teaches decision 8's check a command hook's `shell` and `powershell` keys, and pins the accepted `hooks/run-hook.cmd` again.
- The plugin folders before and after are fetched by revision with `builtins.fetchTree`, and their NAR hash is checked against the lock. They are listed in "map" files, one `NAME FOLDER` line per plugin. Every reading and comparison works from a map. None uses the marketplace cache, which phase 1 uninstalled.
- There are three new check scripts and three extensions of phase 1 scripts for the update. security-guidance adds a timing script, two check scripts with two helpers, and the derivation's test. Task 5a adds the test of the module's assertions, and Task 5b plugin-guard's test and the mode `steady` of `scripts/check-plugin-list.sh`. Each check has three outcomes, and each is run red, or against a planted defect, before anything relies on it.
- `/etc/nixos/flake.lock` gets `nix flake update home-fcaddet` after a backup, in one pkexec prompt. The user switches.
- Model calls: the session that runs this plan calls the model through its own subagents, the three readers of Task 7, step 9 (the user's choice), and rule 12's reviewers after each task. The review of superpowers' `hooks/run-hook.cmd` that the user asked for on 2026-12-18 ran before this plan's approval, and Task 9, step 2 calls no model (choice 16). No other model session is started, except three: the new session before the update, in Task 5, step 3 (one short request: "Reply with the single word OK."); the first new session after the switch, in Task 14, step 3 (two short requests: it writes one file in a scratch folder, then answers); and the session the user starts in Task 14, step 5, after being asked, which runs the one paid commit review.

**Tech stack:**
- Nix 2.36: `builtins.fetchTree` (through `nix eval --impure`), `nix flake update`, and `runCommand` for the security-guidance derivation.
- `git ls-remote` against GitHub, with every credential prompt switched off.
- bash scripts, with jq from the locked nixpkgs, as in phase 1; two Python helpers.
- Python 3.14.10 with `claude-agent-sdk` 0.2.180, from home-manager's nixpkgs (`c555305`), for security-guidance's hooks.
- `unshare -rn`, which keeps the hook checks off the network.
- Claude Code CLI 2.1.337 (`claude plugin list|details`; `claude -p` for the new session before the update, and with `--allowedTools Write` and `--debug-file` for the first session after the switch; `--debug-file` and `--session-id` for the commit review), and the heavy-job lock wrapper.

Spec: `docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md` at `9b7928c`, section "Step 2: the latest plugin versions", with facts 15 to 17, decisions 8 and 12 to 14, and step 2 item 2's report of the texts that contradict the user's `CLAUDE.md`. `bc30d5f` holds the amendment the user approved on 2026-12-14: in step 2 item 2, which rules the texts are compared with, what is read whole and who reads; in step 2 item 5, the debug log entries where the commit review's metrics are read. `d1ff7ba` records the amendment the user approved on 2026-12-15 (`c455c09`): decision 8 covers every declared plugin (fact 17), and step 2 item 2's report also says whether the 13 files of fact 17 still start with `#!/bin/bash`, and lists every file or command of the new revisions that breaks decision 8 ("The build fails on either, by design; the report lists them, and the user decides"). The amendment approved between the two (`8cb21bf`) changed nothing in step 2. `4056866` holds the amendment of 2026-12-16 (`31d3c45`, with the review fixes and rewraps of `d36665d`, `51d39ec`, `6cc5dcd` and `4056866`), which the user approved that day: decision 8's known limits and the rule that comes with them; decision 13, the build's refusal of whatever `programs.claude-code` would add outside decision 8's check; decision 14, plugin-guard, and no managed settings; step 2's preamble, which puts the assertions and plugin-guard before item 1, the known limits listed in item 2's report, `check-plugin-list.sh steady` and plugin-guard's hook timed in the user's home in item 4, and the 15 linked plugins of item 5; step 3 item 2's two decisions that stand in serena's way (decision 8's rule and decision 13), and serena's plugin in plugin-guard's names; an undo that keeps the assertions and plugin-guard; and, out of scope, Claude Code's managed settings, with decision 13's keys read again before a Claude Code update. `9b7928c` records the amendment the user approved on 2026-12-17 (`66d6da5`): step 2 item 5, amended on 2026-12-16 by the user's decision after this plan's check against `4056866` (`b0ae4d1`, with the spec review fixes of `70a8b1d`, `496683c` and `514f2e3`; `f62cef0`, which says what trials showed that day; and `66d6da5`, the spec review fixes of `f62cef0`). security-guidance starts the inner reviewer with no setting sources and only the tools Read, Grep and Glob. In trials with Claude Code 2.1.337, a session started that way loaded none of the plugins in `~/.claude/skills`, and with those tools alone the plugins loaded but the transcript held no skill or agent listing. So the inner reviewer is expected to load none of the 15 linked plugins, and its transcript could name none by their skills, commands or agents even if they loaded. What its transcripts show is recorded all the same: the plugins their listings name (`PLUGIN:NAME`), and the command of each SessionStart hook entry, each "none" when there is none; the debug log, which could tell, is not written for the inner reviewer. plugin-guard is recorded from the commit session itself, which loads it as a normal session does: that session's own debug log has the message "Hooks: SessionStart:startup [COMMAND] (plugin ID) END" for each hook that ends, whatever the END (fact 11; an END other than "finished with status N" is read in the program, not run), and so says that the session loaded it, and how each start of its hook ended. Task 5a comes from decision 13, the user's decisions of 2026-12-16: home-manager assertions in `claude-code.nix` make the build enforce the rule the module stated only as a comment, no plugin, MCP server, LSP server or skill through `programs.claude-code` beyond the plugins through decision 8's check, extended to every option of `programs.claude-code` that links or starts something and to the keys of its settings that run a command; and an undo keeps them, the user's decision too. Task 5b comes from decision 14, the user's decisions of 2026-12-16 too: a 15th plugin, plugin-guard, and the mode `steady`; there is no change of `/etc/nixos`. Two parts are the lead of this work's decision of 2026-12-16, under the user's delegation ("I let you decide"), and the spec marks them as such: plugin-guard is the one exception to the rule of 2026-12-15 (decision 8's rule and decision 14), and an undo keeps it (the spec's undo). "Spec conflicts" says how the amendment settles the two conflicts this plan named before it.
Phase 1 plan: `docs/superpowers/plans/2026-12-13-claude-code-plugins.md`, with the edits of "Phase 1 revision 34" and its addendum, of "Phase 1 revision 35" and its addendum, of "Phase 1 revision 36", of "Phase 1 revision 37" and its addendum, of "Phase 1 revision 38", of "Phase 1 revision 39", of "Phase 1 revision 40", of "Phase 1 revision 41" and its addendum, of "Phase 1 revision 42", of "Phase 1 revision 43", of "Phase 1 revision 44", of "Phase 1 revision 45", and of "Phase 1 revision 46" (2026-12-15). Its Task 7b gives what this plan runs again on the new revisions: the line-1 patch of the 13 files of spec fact 17, with its test `scripts/test-plugin-patch.sh`; decision 8's check, `claude-code/check-plugin-programs.sh NAME DIR`, with its test `scripts/test-plugin-programs.sh`; and the rule of `compare-plugins.sh` that a patched file keeps its upstream executable bit. Its Task 9 gives `$M/reference/patched-files.txt`, the 13 files as `NAME RELPATH` lines, and `scripts/test-plugin-script.sh`. The check has two kinds of finding lines: a break of decision 8, and a case it does not read, worded `not handled by this check yet` and "not a defect of the plugin" (phase 1, Task 7b; the user's decision of 2026-12-15).
Spec amendment of 2026-12-18: at Task 8's report, the user decided on what Task 7 found at the new revisions. The spec records it in `e89a51a`, revised in `d7e44cb`, `f595dce` and `e6f1385`, which the user approved that day (`e6f1385`; the approval is recorded at `32a6acd`). It amends facts 15 and 16 (security-guidance at `03ee161f`); decision 8 (the files the derivations patch, each with its expected line 1: ralph-loop's 2 and plugin-dev's 10 with `#!/bin/bash`, superpowers' `hooks/session-start` with `#!/bin/sh`, huggingface-skills with none; `hooks/run-hook.cmd` reviewed, then pinned again; a command hook's `shell` key names a shell by its name, not by a path; its `powershell` key accepted only if Claude Code 2.1.337 ignores it); step 2 item 3 (the prompt hook kept, with a time limit of 5 seconds); and step 2 item 4 (the superpowers copy's refusals, and the `shell` rule, seen failing). The same day, after this plan's revision for that amendment read three more places that start the SDK install at `03ee161f`, the spec amended fact 15 again (`dca5ae1`, revised in `7f9834e`, which the user approved that day; the approval is recorded at `aa0861b`): fact 15 lists the commit review, the push review and the Stop hook as places that start it too (fact 10). Later that day, after the review of superpowers' `hooks/run-hook.cmd` that the user had asked for, run before this plan's approval, the spec was amended a third time, in decision 8 (`9a38293`, revised in `7b77612` and `0e26a89`, which the user approved that day; the approval is recorded at `276a771`): the review found a break by the letter, the user accepted the file unpatched, and decision 8 says that on Linux Claude Code 2.1.337 uses a command hook's `shell` key only to choose between PowerShell (`powershell`) and the rest, which, given without `args`, it runs through `/bin/sh -c` (fact 11; choices 16 and 21). From Task 9 on, this plan follows the spec at `276a771`; Tasks 0 to 8 are the record of what was done before it.
Suggested location for this plan: `docs/superpowers/plans/2026-12-13-claude-code-plugins-phase-2.md`.

---

## How the spec's items map to tasks

| Spec "Step 2" item | Tasks |
|---|---|
| Preflight, and the check scripts the items need | 0 to 5 |
| Before item 1: decision 13's assertions (the user's decisions of 2026-12-16) | 5a |
| Before item 1: decision 14's plugin-guard, dothome's own plugin, and `check-plugin-list.sh steady` (the user's decisions of 2026-12-16) | 5b |
| 1. Update the three inputs; release tags | 6 |
| 2. Read and report before building, security-guidance included | 7 |
| 2. The commands decision 8's check cannot see into (its known limits), each marked new or already present; they fail nothing | 3 (`check-plugin-sources.sh unseen`), 7 (step 5), 8 |
| 2. The texts that contradict the user's `CLAUDE.md` | 2 (`plugin-tree.sh texts`, `search` and `read-report`), 7 (steps 8 to 10), 8 |
| 2. The prompt hook's time, on copies of the largest repositories | 7a |
| 2. The report, and the user's choice for the prompt hook | 8 (GATE) |
| 3. security-guidance as a derivation | 9a, 9b, 9c |
| 4. The same build checks | 9, 9.1, 9.2, 10 |
| 4. At the revisions locked on 2026-12-18: the copies ralph-loop, plugin-dev and superpowers, huggingface-skills as it is, the superpowers copy's refusals seen red | 9.1 |
| 4. Decision 8 at those revisions: `hooks/run-hook.cmd` accepted by the user after its review, then pinned again; a hook's `shell` key, its rule seen failing on a planted path and on `powershell`; the `powershell` key accepted | 9 (step 2), 9.2 |
| 4. Push, after asking | 11 (GATE) |
| 4. `nix flake update home-fcaddet` | 12 (GATE) |
| 4. The user's switch | 13 (GATE) |
| 4. A new session shows the skills under their names | 14, steps 1 to 3 |
| 4. `check-plugin-list.sh steady` passing, and plugin-guard's hook timed in the user's home (decision 14) | 14, step 1 |
| 5. security-guidance checks before the switch | 9a (red runs), 9b, 10 |
| 5. security-guidance checks after the switch: the first new session, which edits a file (step 3), and the one commit review | 14, steps 3 to 7 (step 5 is a GATE) |
| 5. Recorded: what the inner reviewer's transcripts show (the plugins their listings name, and the command of each SessionStart hook entry, each "none" when empty; none of the 15 linked plugins is expected there), and plugin-guard (the commit session's own debug log: each end of its SessionStart hook) | 9a (`check-commit-review.sh`), 14, steps 6 and 7 |

**Order note (not a reorder of the spec):**
- The work is on the branch `claude-code-plugins`, as in phase 1, whose work the user merged into master before phase 1's push. Task 0 brings the branch level with master; Task 11 asks the user to merge it into master again, before this phase's push (rule 6).
- The check scripts are written, controlled and committed in Tasks 1 to 5, before the lock changes, so each one runs red, or against a planted defect, first.
- Task 5a adds the module's assertions (the user's decisions of 2026-12-16) before Task 6, so that the update, and every evaluation and build after it, runs under them. They change no derivation (Task 5a, step 6), and an undo keeps them at every stage: its reverts leave out the commits that end with the line `Phase-2-undo: keep` ("Undo, by stage").
- Task 5b adds plugin-guard (the user's decisions of 2026-12-16) after Task 5a, so that the assertions hold it, and before Task 6, so that the update, and every evaluation and build after it, hold it; Task 8 is still where the work stops for the user's choice. Its two commits carry the line `Phase-2-undo: keep`, as Task 5a's do: an undo keeps plugin-guard ("Undo, by stage").
- Task 6 changes the lock, but Task 9 commits it, after the user's decisions at Task 8. Task 8, step 2b saved Task 6's lock as `$P2/dothome-flake.lock.task6`, with its sha256, and put the committed lock back while this plan was revised; Task 9, step 1 puts the saved lock back, checked against its sha256 and against `heads.txt`, and nothing is locked again. Until Task 9's commit, `git checkout -- flake.lock` undoes it.
- Task 7a commits its timing script while the lock is still uncommitted; it stages that script's path only.
- Tasks 9.1 and 9.2 come right after the lock commit and before Task 9a: they carry the user's decisions of 2026-12-18 on decision 8 (the spec amendment above). From the lock commit to Task 9.2's commit of decision 8's check, the configuration does not build, by design: huggingface-skills' copy refuses its missing file until Task 9.1's code commit, and decision 8's check refuses superpowers until Task 9.2's. Nothing is built from the configuration in between: Task 9.1's patch test builds the three copies alone, and Task 9.2's green, decision 8's check test, is the first build of the 15 plugins through the check at the new revisions. Their log labels start with "item 4 (copies):" and "item 4 (decision 8):", the amended spec's numbers.
- Tasks 9a to 9c come after the lock commit, because the derivation patches the locked upstream folder. Task 9a writes the security-guidance checks and runs them red on the upstream folder; Task 9b writes the derivation, test first; Task 9c puts it into `claude-code/plugins.nix`. Apart from Task 5a's test, which builds the two home configurations as phase 1 left them, the allowed case and 18 small plants, and Task 5b, whose tests build plugin-guard and the two configurations with it and whose step 10 builds fcaddet's generation for a scratch home, no system or home-manager configuration is built before Task 10.
- The timing copies are deleted at Task 8, step 2, whatever the user chooses.
- Log labels written before the spec's security-guidance amendment of 2026-12-13 (`8d41f63`, approved at `39b0285`), and the run-check labels of this plan's blocks that write them, say "item 3:" for what the amended spec numbers item 4. They stay as they are: `$L` holds them as written. The task headers that said "spec item 3" in that sense were corrected on 2026-12-19, after phase 2 closed, to cite the items of the table above (the user's decision); Task 9's heading also cites item 1, since it commits Task 6's lock. New labels start with "item 3 (security-guidance):" for the derivation, and with "item 5:" for its checks.

## Facts this plan relies on (read on 2026-12-13; nothing was written)

1. **Upstream heads** (`git ls-remote … HEAD`), and their tags (`git ls-remote --tags`):
   - `superpowers` (github obra/superpowers) is at `522986dabe61efd8bee711a6ffe30df679cf6195`, tag `v7.1.0`. The tag is annotated, so it matches on its `^{}` line.
   - `claude-plugins-official` (github anthropics/claude-plugins-official) is at `c976f697a0dd0ea98e9836908c6954f490674239`, with no tag.
   - `huggingface-skills` (github huggingface/skills) is at `b6c2970abe68217cdca8236c92c1cb82cbb1b0c7`, with no tag.
   - Phase 1's revisions, `8ea39819…`, `d53f6ca4…` and `73246ad6…`, have no tag.
2. **Manifests, old and new:**
   - Their only keys are author, description, name and version, and sometimes homepage, keywords, license and repository.
   - None has component paths or `engines`.
   - superpowers is at 7.1.0, huggingface-skills at 1.0.44.
3. **Layout, old and new:**
   - No plugin folder holds a symbolic link or a `${CLAUDE_PLUGIN_ROOT}/..`.
   - The 12 marketplace entries (the 11 Anthropic plugins and ralph-loop) have `"source": "./plugins/<name>"` and only description keys, at both revisions.
   - Every `SKILL.md` that a session can show is at `skills/<folder>/SKILL.md`.
   - huggingface-skills also holds `SKILL.md` files elsewhere: 10 under `mcp-skills/` at the new revision, and `hf-mcp/skills/hf-mcp/SKILL.md` in the 1.0.1 trees. No manifest names a skills path (fact 2), so Claude Code reads only `skills/` by default, and `plugin-tree.sh` reads only `skills/` too.
4. **Front matter:**
   - No file has an `engines:` line.
   - A `compatibility:` line appears in huggingface-skills: in one skill before (the folder `transformers.js`), and in two after (`hf-cli` and `transformers-js`).
5. **Decision 8 at the new revisions** (read on 2026-12-15 in the trees of fact 1's heads; spec fact 17 has the census at phase 1's revisions):
   - 133 files start with a `#!` line, and 13 of them do not start with `#!/usr/bin/env`:
     - ralph-loop's 2 and plugin-dev's 10 files of spec fact 17, still `#!/bin/bash`, executable, at the same paths and byte for byte as at phase 1's revisions;
     - superpowers' `hooks/session-start`, whose line 1 is now `#!/bin/sh` (it was `#!/usr/bin/env bash`): a break that no patch covers.
   - huggingface-skills' listed file, `skills/hugging-face-tool-builder/references/find_models_by_paper.sh`, is gone with its whole skill, so its patched copy would refuse to build ("is missing").
   - superpowers' SessionStart hook still runs `"${CLAUDE_PLUGIN_ROOT}/hooks/run-hook.cmd" session-start`, and that file changed: its sha256 is `3facdb14c66696caeb49aa2e4ef7cac52a5f6dd54ede160e1239452d3c44cdf4`, not the one decision 8 pins (`d3d9c619…`): a case not handled, since the check does not read the pinned file's body (the user's decision of 2026-12-15; phase 1, Task 7b, rule 3). Its Unix part now picks a shell, `$BASH`, else `bash`, `zsh` or `sh` by name, else `/bin/sh` by its path, and runs `hooks/session-start` through it (lines 3-4), so that file's `#!/bin/sh` line is not what starts it.
   - superpowers' SessionStart hook also gains two keys: `"shell": "bash"`, a key of Claude Code 2.1.337's command hook that picks the shell, and `"powershell": "& \"${CLAUDE_PLUGIN_ROOT}/hooks/run-hook.cmd\" session-start"`, a key that version's schema does not have. Neither is in the check's known keys of a hook (phase 1, Task 7b, rule 5; the user's decision of 2026-12-15), so each is a case not handled. Every other key of the 14 is in the check's lists (read on 2026-12-15).
   - Every other command starts with a program name or a plugin file. The hooks start with `bash` (11: security-guidance's 9, explanatory-output-style's, and ralph-loop's Stop hook, now `bash "${CLAUDE_PLUGIN_ROOT}/hooks/stop-hook.sh"`), with `python3` (hookify's 4), or with superpowers' `run-hook.cmd` above. The only MCP server, huggingface-skills', is a URL. `commands/ralph-loop.md` still runs `${CLAUDE_PLUGIN_ROOT}/scripts/setup-ralph-loop.sh` by its path, so that file's line 1 must still be patched; the other markdown commands start with a program name.
   - No plugin has an LSP server, a monitor, a workflow, or `hooks`, `mcpServers` or `shell` in the front matter of a skill, an agent or a command.
   - Decision 8's check has known limits (phase 1, Task 7b; the user's decision of 2026-12-15): it does not see a later command after `&&`, `||`, `|`, `;`, a lone `&` or a line break, or inside `$(…)`, `<(…)`, `>(…)` or backticks, the later lines of a ```` ```! ```` block, a command in a group, after a negation or after a shell keyword (`if`, `while`, `until`, `case`, `for`, `select`, `function` or `[[`), the program after a wrapper, the program run by `eval`, `source`, `.`, `builtin` or `coproc`, code given inline to an interpreter, a `#!/usr/bin/env` program word that holds a `/`, or a `#!/usr/bin/env` line whose program comes after an assignment, a variable or an option's argument (`-S A=1 /bin/sh`, `-S -u NAME /bin/sh`, `-S ${VAR}`). It has one more: the lists of keys, event names and places that run commands come from Claude Code 2.1.337's schemas; another Claude Code version may run commands from a key or a place these lists do not have, and the check would not see it. This is a real gap, recorded as a known limit (the user's decision of 2026-12-15), to be fixed when there is time or when it becomes an issue, for example at a Claude Code update; in the user's words: "what I means is that we keep in memory that it will have to be fixed at some point if we have the time and if we encounter a situation in which it's an issue. But I never said that it's not an issue." This plan keeps Claude Code at 2.1.337 (Task 6's lock checks), and the `unseen` lister cannot list this limit, which no command text shows. At these heads none of the 14 hides a program that holds a `/` in one of these ways (the plan review's census of 2026-12-15). Five command texts have one of these forms, all of them already at phase 1's revisions: `!` lines of plugin-dev's `skills/command-development/SKILL.md` (lines 811, 828, 848, 849 and 863) with `|`, `&&` or `||`, whose later commands are `grep` and `echo`, by name. Task 7, step 5 lists them for the user (`check-plugin-sources.sh unseen`; the user's decision of 2026-12-15, to have such a listing). The lister's rules come from the plan review of 2026-12-15 (its shell keywords from the spec review of phase 1's Task 7b, the same day), not from a decision of the user: it lists a text that holds one of these operators; a ```` ```! ```` block of more than one non-blank line, read whole as Claude Code 2.1.337 reads it; a text that has a word after the first, quotes aside, that starts with `/`; and a text that starts with a wrapper, exactly `env`, `/usr/bin/env`, `exec`, `nohup`, `xargs`, `timeout`, `nice`, `command`, `sudo`, `doas`, `setsid`, `stdbuf` and `time`, with `(`, `{`, `!`, `eval`, `source`, `.`, `builtin`, `coproc` or one of those shell keywords, with a shell given `-c`, or with `python`, `python3`, `node`, `perl` or `ruby` given `-c`, `-e` or `--eval`. It also lists a `#!/usr/bin/env` line whose program word holds a `/` or a `$`: the first word after `/usr/bin/env`, or the rest of a word `-S…`, that is not an option, an option's argument (of `-u`, `-C`, `-a`, `--unset`, `--chdir`, `--argv0` or `--env0-from`, the options of GNU env 9.12 that take one, `-S` aside) or an assignment `NAME=VALUE` (the lead's decision of 2026-12-15, for the class that phase 1's quality review of Task 7b named). A wrapper, a shell or an interpreter outside these lists is not listed. Nor is a GNU env form that the lister does not parse, although GNU env 9.12 runs the program in each (measured 2026-12-15): `--split-string=/bin/sh`, an option cluster such as `-iS/bin/sh` or `-S -iu NAME /bin/sh`, and an abbreviated long option such as `--uns` or `--arg` (`-S --uns NAME /bin/sh`) (the lead's decision of 2026-12-15, on the plan review of phase 1's revision 43 and phase 2's revision 48: the parser is not widened, since phase 3 replaces the lister). At either revision, no command of the 14 starts with one of these words, none has a later word that starts with `/`, and their only ```` ```! ```` block, ralph-loop's `commands/ralph-loop.md` at line 12, holds one line. huggingface-skills' eight `#!/usr/bin/env -S uv run` lines (five at phase 1's revision) pass the check and are not listed.
   - So the new revisions would not build, by design: huggingface-skills' copy refuses, and decision 8's check fails on superpowers. Task 7, step 5 reads all of this again on the revisions Task 6 locks, and the report (Task 8) lists it for the user's decision.
   - The user's decisions of 2026-12-18 on these findings (the spec amendment above): huggingface-skills is taken as it is, the root of its input, with no copy; ralph-loop's 2 and plugin-dev's 10 files are still patched from `#!/bin/bash`; superpowers becomes a copy whose `hooks/session-start` is patched from `#!/bin/sh` to `#!/usr/bin/env sh`, each patched file named with its expected line 1; `hooks/run-hook.cmd` (`3facdb14…`) is reviewed against decision 8, then pinned again, and the user decides first if the review finds a break (the review, run that day before this plan's approval, found a break by the letter, and the user accepted the file unpatched: the spec's third amendment, above); a command hook's `shell` key passes when it names a shell by its name, not by a path, and `powershell` is a case not handled (the user's decision of that day, on this plan's question; choice 21); and the `powershell` key is accepted, since Claude Code 2.1.337 ignores it (fact 11). Tasks 9 to 9.2 carry them.
6. **What changed, plugin by plugin.** The component names are read from the files, as `plugin-tree.sh` reads them.
   - Same component names (8): claude-code-setup, claude-md-management, code-review, code-simplifier, commit-commands, plugin-dev, pr-review-toolkit and skill-creator.
   - Six of these still have changed files, counted with `diff -rq` between the two store trees: claude-code-setup 3, code-review 3, commit-commands 2, plugin-dev 11, pr-review-toolkit 5 and skill-creator 3. Among them are skill, agent and command texts. claude-md-management and code-simplifier are the same, file for file.
   - explanatory-output-style: its SessionStart hook now runs the same script through `bash "…"`.
   - hookify: its 4 hook commands gain quotes around the script path. Nothing else changes.
   - ralph-loop: its Stop hook now runs through `bash "…"` (fact 5).
   - security-guidance: it had 1 hook (PreToolUse, `python3 …/security_reminder_hook.py`) and now has 4: PostToolUse, SessionStart, Stop and UserPromptSubmit, each through `bash "${CLAUDE_PLUGIN_ROOT}/hooks/sg-python.sh" …`. See finding 1.
   - superpowers: it loses the agent `code-reviewer` and the commands `brainstorm`, `execute-plan` and `write-plan`, and gains the skill `diagnosing-superpowers`.
   - huggingface-skills: it loses the agent `AGENTS`, 11 skills and 2 front-matter names, and gains 16 skills. Its MCP server keeps its name and URL, and its `.mcp.json` gains `"type": "http"`. Task 7, step 2 lists them.
7. **Names a session shows:**
   - Before: 68 for the 14 plugins, 3 of them skills whose front matter gives a second name.
   - After: 69, that is 36 for the 12 Anthropic entries, 15 for superpowers and 18 for huggingface-skills.
   - A session may show a skill under its folder name or under its front-matter name, so the checks accept either.
   - Agents are shown by file name; huggingface-skills shows `AGENTS`.
8. **Citations:**
   - `~/.claude/CLAUDE.md` cites one plugin skill, `superpowers:writing-plans`, 3 times.
   - The plan headers of phase 1 and phase 2 cite `superpowers:executing-plans` and `superpowers:subagent-driven-development`.
   - All three exist in 7.1.0. The user's five own skills cite none.
9. **Tool behaviours, measured:**
   - `git ls-remote` with only `GIT_TERMINAL_PROMPT=0`, on a repository that does not exist, opened an ssh-askpass dialog and hung until a 120 s timeout. With `GIT_ASKPASS=` and `SSH_ASKPASS=` emptied and `-c credential.helper= -c core.askPass=` added, it fails at once with status 128 and "terminal prompts disabled".
   - `nix eval --json` of a set that has an `outPath` prints that path alone. So the fetchTree result is returned as `{ path = t.outPath; narHash = t.narHash; }`. Its narHash equals the lock's for the same revision.
   - `sort -V` orders `2.1.40`, then `2.1.337`, then `2.1.338`.

10. **security-guidance at `c976f697`, read for decision 12.** Task 7, step 6 prints each of these again.
   - `hooks/hooks.json` has 9 hook commands, all of the form `bash "${CLAUDE_PLUGIN_ROOT}/hooks/sg-python.sh" "${CLAUDE_PLUGIN_ROOT}/hooks/<script>.py"`: SessionStart (`ensure_agent_sdk.py`, timeout 180); UserPromptSubmit (`"holdsTools": true`); PostToolUse on Edit, Write, MultiEdit and NotebookEdit (timeout 60); PostToolUse on Bash for `git*commit*`, `git*push*` and `gt *`, and on PowerShell for commit and push, all five with `asyncRewake`; and Stop, with `asyncRewake`. The five commit and push hooks and the Stop hook carry a `rewakeMessage`.
   - The texts that decision 12 rewrites: the findings preamble in `llm.py` (line 1795) and `review_api.py` (lines 387-393); `CONTINUATION_SUFFIX` (`security_reminder_hook.py` lines 228-233); the last sentence of `NO_EDIT_RECORD_NOTE` (lines 241-249, the sentence at line 248); and the six `rewakeMessage` values (`hooks.json` lines 44, 52, 60, 73, 81 and 95). The texts it leaves: "Suggested fix" (`llm.py` line 1804, `review_api.py` line 405), and the live-key texts `_FIX`, `_AMEND` and `_REWRITE` (`key_scan.py` lines 335, 342 and 343).
   - The lines the patch relies on: `ENABLE_STOP_REVIEW = os.environ.get("ENABLE_STOP_REVIEW", "1") != "0"` (`security_reminder_hook.py` line 196), which the Stop hook checks at lines 3371 to 3374, reporting skip reason 50, after only three earlier exits: skip reasons 1 (`stop_hook_active`), 2 (too many firings in one turn) and 3 (no credentials, lines 3359 to 3364); and `cli_path = os.environ.get("SG_AGENTIC_CLI_PATH")` in `_user_cli_path` (`llm.py` lines 1012 and 1015).
   - `ensure_agent_sdk.py` reports one outcome code in its metrics, `sdk_bootstrap`: 0 NOOP_SYSTEM (the SDK imports: `_sdk_on_syspath`, line 1039), 1 NOOP_VENV, 2 BUILT, 3 BUILD_FAILED, 5 SKIP_SENTINEL, 6 HOOK_PY_INCOMPATIBLE, 7 BUILT_TARGET, 8 NOOP_TARGET, 9 SKIP_COOLDOWN and 10 SKIP_REVIEWS_OFF (lines 81 to 110; there is no 4). Besides SessionStart, only PostToolUse starts an install (`_maybe_bootstrap_agent_sdk_async`, line 3832).
   - The prompt hook (`handle_user_prompt_submit`, line 907) takes a git snapshot (`capture_git_baseline`, `diffstate.py` line 691, with a budget of 15 s at line 629). With `ENABLE_STOP_REVIEW=0` it takes only that baseline. Each run logs "Captured git baseline: …", "Failed to capture git baseline …" or "UPS: preserving prior baseline …", then "UPS: took X.XXs (baseline Y.YYs, untracked Z.ZZs)" (line 1055). A failed snapshot step logs a "Snapshot: …" line (`diffstate.py` lines 661, 666 and 682).
   - Hooks put usage numbers ("metrics") in their output (`write_hook_output`, `_base.py` line 270). The Edit hook reports `pattern_hits`, `rule_id` and `pv` when a pattern matches; the pattern `python_subprocess_shell` (`patterns.py` line 218) matches in any file, a Markdown file too. The commit review reports `agentic`, true only when the agent produced the result, and `agentic_fallback` when it fell back (`security_reminder_hook.py` lines 2575-2597).
   - `SG_AGENTIC_NO_RACE=1` turns off the race (`security_reminder_hook.py` line 1730); `SG_AGENTIC_DEBUG_DIR` names the folder of the investigation dumps (`llm.py` line 2772); `SECURITY_GUIDANCE_PERSIST_SESSIONS=1` keeps the inner reviewer's transcripts (`llm.py` lines 2273-2284).
   - `ENABLE_SECURITY_REMINDER=0` turns the whole plugin off (`security_reminder_hook.py` lines 199-206, `_base.py` line 100). The README does not name it.
   - One hook run in ten cleans old files in the state folder (`cleanup_old_state_files`, `session_state.py` line 78), so every hook this plan runs gets a scratch `HOME` and state folder.
   - At `03ee161f`, the revision Task 6 locked (spec fact 15, read again on 2026-12-18), some of these lines moved: `ENABLE_STOP_REVIEW` is still read at line 196, and the Stop hook checks it at lines 3378 to 3381 (skip reason 50), after the test of lines 3366 to 3371, whose skip reason 3 covers no credentials (`_llm_review_off`, line 516); skip reason 9 (an empty review set) is at lines 3521 and 3522; `ensure_anthropic_reachable()` is at `llm.py` line 582, and `_user_cli_path` reads `SG_AGENTIC_CLI_PATH` at `llm.py` lines 1012 and 1015, as before. `ensure_agent_sdk.py` has one more outcome, `SKIP_NO_CREDENTIALS` (11, line 113).
   - At `03ee161f` the Stop hook can start an SDK install too, a path spec fact 15 lists since its amendment approved at `aa0861b` (read on 2026-12-18). Before its switch, it calls `_llm_review_off` (line 3366), which, when the reviews are on and credentials are there, calls `_maybe_bootstrap_agent_sdk_async()` with no session (line 525; the commit and push reviews call it too, lines 2237 and 2781). When the hook's Python does not find `claude_agent_sdk` (`importlib.util.find_spec`, line 3861), the reviews are not switched off and the SDK folder holds no install, that function writes `.sdk_bootstrap_spawned` in the SDK folder (the state folder when `SECURITY_WARNINGS_STATE_DIR` is set, `_base.py` lines 77 to 87) and starts `ensure_agent_sdk.py --review-can-run` detached, in a session of its own, at most once every 5 minutes (`security_reminder_hook.py` lines 3839 to 3887). The planner ran upstream's Stop hook on 2026-12-18 as Task 9a's `stop-gate` runs it, on a copy whose `ensure_agent_sdk.py` was a stub that only wrote a mark (a trial its brief did not allow, reported to the lead): it reported skip reason 9, wrote `.sdk_bootstrap_spawned` and started the stub with `--review-can-run`; with a stand-in `claude_agent_sdk` on `PYTHONPATH` (an empty package), it reported skip reason 9 and started nothing. So `stop-gate` gives the hook that stand-in, and fails when the file appears (Task 9a). The patched launcher unsets every `PYTHON*` variable and runs the hook Python, where the SDK is found, so for the patched plugin the function returns at its first test.
11. **Claude Code 2.1.337, read in the program (not run):**
   - `--debug-file FILE` writes the debug log to FILE, one entry per line, `<time> [<LEVEL>] <message>` (the file writer, at byte 347769413 of `bin/.claude-unwrapped`). A message that spans several lines is stored as one JSON string: `JSON.stringify`, then a few invisible characters escaped as `\uXXXX` (byte 347679466). A reader decodes it before it looks for anything else.
   - Each command hook's result is logged when the hook ends, whether it ran in the foreground, in the background, or in the background with a wake-up (`asyncRewake`), as the message "Hook <name> (<event>) <outcome>:" (byte 358807694). When the outcome is "error" and the exit code is known, " status code N" follows the colon. When there is output, a newline and the output follow: the hook's stdout alone when the outcome is "success" and stderr is empty; otherwise a "stdout:" part and a "stderr:" part, each label on its own line, each part only when not empty. The level is ERROR for the outcome "error", DEBUG otherwise. No such message is logged for a success with no output, and an output over 4,000,000 characters is replaced by "output not logged: it has N characters".
   - Another message is logged for each command hook when it ends, one that prints nothing included: "Hooks: <name> [<command>] (plugin <id>) <end> (<N>ms)", <name> being the hook's name as in the message above (for example "SessionStart:startup"), the plugin part only for a plugin's hook, its format the same for every plugin (byte 365411293). <end> is "finished with status N" for a hook that finished, and "cancelled", "timed out after Nms", "moved to the background", "not run" or "failed to start" otherwise (read in the program, not run). The lead measured it on 2026-12-16, at level DEBUG, for a plugin given by `--plugin-dir`: "Hooks: SessionStart:startup [<path>/hooks/session-start] (plugin pg-silent@inline) finished with status 0 (12ms)"; and the same day for a plugin in `~/.claude/skills`, where dothome links its plugins: "Hooks: SessionStart:startup [<path>/.claude/skills/sl-plug/hooks/start] (plugin sl-plug@skills-dir) finished with status 0 (11ms)". Task 9a's record of plugin-guard reads it, whatever the <end> (spec step 2 item 5).
   - So the commit review that finds something, which writes its metrics to stdout and its findings to stderr and exits 2 (`security_reminder_hook.py` lines 2681-2690), is logged as "Hook <name> (PostToolUse) error: status code 2" at level ERROR, with its metrics in the "stdout:" part. The Edit hook's pattern warning (exit 0, empty stderr) has the success form, at level DEBUG. `ensure_agent_sdk.py` prints two stdout lines, `{"async": true, "asyncTimeout": 180000}` and then its metrics. The lines "Hooks: Parsed initial response" and "Hooks: Found sync response" are not read: a hook with a wake-up never reaches the second (spec step 2 item 5).
   - `CLAUDE_CODE_DEBUG_LOG_LEVEL` sets the lowest level written (verbose, debug, info, warn, error; "debug" when unset, byte 347767635); set above "debug", it drops the success-form entries. `--debug=<filter>` writes only the messages its filter names. Each session whose debug file is read runs without that variable and without `--debug=`: phase 1's probe unsets every `CLAUDE_CODE_*` variable (Task 14, step 3), and the command of Task 14, step 5 unsets it.
   - Each message first goes through a redaction step; when that step throws, the whole message is written as "[hidden for privacy]" (byte 347713768). `lib/hook-metrics.py` reports such an entry as a row of its own, and a check that does not find its metrics then says COULD NOT RUN, never "no metrics".
   - The writer can leave lines out, and it rotates some files (read on 2026-12-14). When its writes fall over 10 s behind with over 1 MiB waiting, it counts the lines it does not write, and before the next line it writes, it writes the note "<time> [WARN] debug messages not logged: N since the line above, because writes to this log were over 10 s behind, with over 1 MiB waiting" (byte 347775601). At exit, the lines still queued are dropped with no note when an append is stuck, or when the exit drain is off, which the log says at its start: "Sync exit drain off for this process: debug lines still queued at exit are dropped, so this log may end short" (byte 347779060). A debug file that is not a `.txt` file directly in `~/.claude/debug` is rotated: once it passes 10,485,760 bytes, FILE.txt is renamed FILE.1.txt and a new FILE.txt is started (`maybeRotate`, byte 347771140; a second rotation replaces FILE.1.txt). `lib/hook-metrics.py` reports the two notes as rows of their own (`dropped`, `drain-off`), and both checks name a `debug.1.txt` next to the debug file; a check that then does not find its metrics says COULD NOT RUN, never "no metrics". A stuck append at exit leaves nothing the checks can see.
   - At the end of a print run, Claude Code waits at most about 30 s (`zYi=30000`, byte 365306642) for pending PostToolUse hook results and wake-up hooks. A hook that put itself in the background by its first output line, as `ensure_agent_sdk.py` does, is not among them (it is left running, `atExit: "leave"`), so its entry is written only if it ends before the session does.
   - Not traced: a limit the logger may apply before writing (`emitWithin`, whose definition is not in the program's text), and whether the redaction function the file writer calls is the one read at byte 347713768 (the program reuses short names).
   - `--session-id UUID` names the session; its transcript is then `<UUID>.jsonl`, in a folder under `~/.claude/projects/`.
   - The hook keys `shell` and `powershell` (read on 2026-12-18, for the spec amendment's decision 8). The command hook's schema (`function mc()`, byte 348241352) has `shell:B(rr).optional()` (byte 348241926), `rr` being `["bash","powershell"]` (byte 348240547), described as "Shell interpreter. 'bash' uses your $SHELL (bash/zsh/sh); 'powershell' uses pwsh. Defaults to bash (powershell on Windows without Git Bash)."; its `timeout` is described as "Timeout in seconds for this specific command" (byte 348242146), and the hook runner multiplies it by 1000 (byte 365323552). The schema has no `powershell` key. It is built with `u(…)` (byte 347837255), an object type without a rule for other keys (`class hIe`, byte 347833164), whose parse keeps only the keys it declares; the strict form, `Le(…)` (byte 347837298), which reports unknown keys, is not the one used here. Of the places the program text holds `.powershell`, `["powershell"]` or `powershell:`, none reads it from a hook. So Claude Code 2.1.337 ignores a hook's `powershell` key, and the user's decision of 2026-12-18 to accept it holds. The runner reads `shell` at byte 365320087 (`un=e.shell??J4()`, `J4()` giving "bash" except on Windows without Git Bash), and runs the command through PowerShell only when it is "powershell"; otherwise it starts it through the function at byte 365317109 (called at byte 365328908). Read again on 2026-12-18, for the spec's third amendment and choice 21, the runner has three branches. A hook given with `args` is started with no shell. A `shell` of exactly `powershell` goes to PowerShell (`En=un==="powershell"` at byte 365320087; `else if(un==="powershell")` at byte 365326256, whose error names `pwsh` and `powershell` as the programs it looks for on `PATH`). Every other value takes the last branch, which on Linux calls that function with `shell: true` (`let Ll=_n?tl:!0` at byte 365328290, `_n` being `v()==="windows"`, byte 365320068), so the command runs through `/bin/sh -c` (spec, decision 8, at `276a771`). The schema's list has only `bash` and `powershell`; what Claude Code does with a hook whose `shell` is outside it, such as `pwsh` or `zsh`, was not read, but the runner chooses PowerShell for no value other than `powershell`.
12. **The SDK:** home-manager's `pkgs` (nixpkgs `c555305`) gives `python3` 3.14.10 with `claude-agent-sdk` 0.2.180, `/nix/store/lbsgzb9jk398gx40q2aibvw9j4ihbjbl-python3.14-claude-agent-sdk-0.2.180`, which is in cache.nixos.org. Upstream's latest tag is v0.2.192.
13. **For the launcher:**
   - In a `python3.withPackages` environment, a `PYTHONPATH` entry comes before the environment's own packages, so a planted module wins. Task 9a's positive control shows it again.
   - In bash, `"${!PYTHON@}"` gives the names of the set variables that start with `PYTHON`, and nothing when there is none.
   - `runCommand` runs no fixup, so the launcher keeps its `#!/usr/bin/env bash` line; the hooks run it through `bash` anyway. `passthru` works on a `runCommand`.
   - home-manager's `programs.claude-code.plugins` takes a package or a path for each name (`modules/programs/claude-code/options.nix` line 201), so the derivation and its `passthru` reach the configuration as they are.
14. **The disk and the repositories (read on 2026-12-13):**
   - 1.1 TB is free on the volume of `/home`.
   - The work trees with the most tracked files were `Devel/nixpkgs` (51026), `Devel/nix/nixpkgs` (49232, the same origin) and `Devel/mcus/alif-sdk/zephyr` (43191, no origin). `Devel/llms/rocm-libraries` holds 7.2 GB of tracked files at HEAD, but it is a sparse checkout: 370 of its 35669 entries are on disk (5.8 MB).
   - The global git configuration sets none of `core.fsmonitor`, `core.untrackedCache`, `feature.manyFiles`, `core.splitIndex`, `index.version` and `index.threads`, so a copy behaves as its source. It sets the git-lfs filters, but git-lfs is not installed.
15. **home-manager's Claude Code options and assertions (read on 2026-12-16 for Task 5a, in the home-manager dothome locks, `8eb1f6c4`; nothing was written):**
   - `modules/programs/claude-code/options.nix`: `enableMcpIntegration` (line 56, a boolean, false by default); `settings` (line 127, any JSON value, empty by default); `context` (line 183, the text written as `CLAUDE.md`); `plugins` (line 200: an attribute set, or the older list, of packages or paths); `marketplaces` (line 243, an attribute set of packages or paths); `agents` (line 265), `commands` (line 291), `hooks` (line 331), `rules` (line 351) and `outputStyles` (line 421), attribute sets of texts or paths, empty by default (`mkContentOption`, lines 12 to 18); `rulesDir` (line 380), `agentsDir` (line 391), `commandsDir` (line 401) and `hooksDir` (line 411), each a path or null, null by default (`mkDirOption`, lines 20 to 26); `skills` (line 444: an attribute set of texts or paths, or one folder), `lspServers` (line 498) and `mcpServers` (line 525), both attribute sets, empty by default.
   - `modules/programs/claude-code/default.nix`: the MCP servers of `programs.mcp` join Claude Code's only when `enableMcpIntegration` and `programs.mcp.enable` are both true (lines 47 to 50); the MCP and LSP servers are written into a plugin the module makes, linked as `claude-code-home-manager` (lines 146 to 198), which decision 8's check never sees; `settings.json` is `settings` with `extraKnownMarketplaces` made from `marketplaces` (lines 83 to 95, the marketplaces at line 89, each a `directory` source, `lib.nix` line 12), and it is written only when one of them is not empty (line 97; lines 359 to 365), `known_marketplaces.json` at line 378; `agents`, `commands` and `rules` become markdown files under the configuration folder (lines 380 to 382, `lib.nix` line 38), and the four folder options are linked whole, recursively (lines 383 to 386, `lib.nix` line 86); `hooks` become executable files under `hooks/` (line 394, `lib.nix` line 22), and `outputStyles` markdown files under `output-styles/` (line 396); the module's own assertions are at lines 292 to 325, among them one for each of `rules`, `agents`, `commands` and `hooks` against its folder form (line 301).
   - `modules/default.nix`, for the standalone configurations: when an assertion fails, the configuration throws "Failed assertions:" and one `- MESSAGE` line for each failed assertion (lines 39 to 53), so evaluating any of its attributes fails, its activation package included; `extendModules` (line 74) gives the same configuration with more modules, which is how Task 5a's test plants a definition.
   - `nixos/common.nix`, for the NixOS system: each user's assertions join the system's, each message prefixed with the user's name and " profile: " (lines 191 to 199).
   - Measured on 2026-12-16 at `81ca47c`, in fcaddet and f_caddet alike: `hooks`, `agents`, `commands`, `outputStyles`, `rules`, `marketplaces` and `settings` have no key, the four folder options are null, and `context` is the empty text.
   - The keys of `settings` that make Claude Code 2.1.337 run a command, or load a plugin, a marketplace or an MCP server, read in the settings schema the binary carries (each key's `describe(…)` text in `/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337`, searched for every key whose text names a script, a command, a program, an executable, a plugin, a marketplace or an MCP server) and in the documentation (code.claude.com, `settings-reference` and `env-vars`, read through Context7 on 2026-12-16):
     - a program or command it runs: `apiKeyHelper` ("Path to a script that outputs authentication values"), `awsAuthRefresh` and `awsCredentialExport` ("Path to a script that refreshes AWS authentication", "… exports AWS credentials"), `gcpAuthRefresh` ("Command to refresh GCP authentication"), `otelHeadersHelper` ("Path to a script that outputs OpenTelemetry headers"), `proxyAuthHelper` ("Shell command that outputs a Proxy-Authorization header value"), all but the last also in `settings-reference`; `processWrapper` ("Corporate launcher argv prefix for the background-agent supervisor, the sessions and workers it hosts, …"); `policyHelper` ("Executable that computes managed settings at startup", honored only from policy sources) and `policyHelpers` (its per-system form); `fileSuggestion`, `statusLine` and `subagentStatusLine` (each `{type: "command", command}`); `hooks` ("Custom commands to run before/after tool executions"); `sshHostCommands` ("Desktop runs `command` on this computer"); `sandbox.ripgrep` (`{command, args}`), `sandbox.bwrapPath` and `sandbox.socatPath` (the paths of programs the sandbox starts, the last two from managed settings only); and `env` (`settings-reference`: environment variables "for every session and for the subprocesses Claude Code starts"), since `env-vars` documents `CLAUDE_CODE_SHELL_PREFIX` as the "Command prefix that wraps shell commands Claude Code spawns: Bash tool calls, hook commands, status line commands, and stdio MCP server startup commands";
     - a plugin, a marketplace or an MCP server it loads: `enabledPlugins`, `extraKnownMarketplaces` and its other name `additionalMarketplaces`, `enableAllProjectMcpServers` ("automatically approve all MCP servers in the project"), `enabledMcpjsonServers` ("approved MCP servers from .mcp.json") and `managedMcpServers` (MCP servers "Honored from managed settings only").
     A key honored only from managed or policy settings does nothing in the user settings home-manager writes; it is refused all the same, which costs nothing and holds if a later version reads it there. The binary's strings were searched as extracted text, which missed a few strings holding UTF-8 characters; a key described only in such a string could be missing from this list. Read and left off the list: `spellcheck.checker` (one of `aspell`, `hunspell` and `ispell`, or `auto`, "the first of those found on PATH"), `teammateMode` ("How spawned teammates execute (tmux, iterm2, in-process, auto)") and `defaultShell` (`bash` or `powershell`, "Default shell for input-box ! commands"): each picks a program from a fixed list that Claude Code names itself, so a setting cannot make it run another; and `prependPlugins` and `appendPlugins` ("Managed plugins … whose hooks run first, outermost", "… whose hooks run last among plugins"), which only order the hooks of plugins already loaded.

## Findings for the user (reported at Task 8)

1. **security-guidance now reviews code with a model, and upstream would install the SDK with pip. The patched copy of decision 12 keeps the commit and push review, installs nothing, and has Claude report findings instead of fixing them.**
   - **Its checks.** Upstream has four: pattern warnings when Claude edits a file (as before); a model review of the diff when Claude ends a turn (the Stop hook); an agent review after each `git commit`, `git push` or `gt` that Claude runs; and a local search of committed lines for live keys. The patched copy turns off only the end-of-turn review (`ENABLE_STOP_REVIEW=0`), as the user chose.
   - **Their cost.** The model reviews run on the newest Opus model by default (README line 11), and they "cost tokens (or subscription usage) on top of your own session" (README line 166). Commits and pushes get at most 20 reviews each, per session, per hour (README line 89). Every session gets them, agents' sessions included: each agent that commits or pushes starts a review. The old version made no model call at all: it held only `hooks.json` and `security_reminder_hook.py`.
   - **Its log and usage numbers.** It writes a debug log, `log.txt`, in the state folder (`~/.claude/security/` here), whatever the data folder (README line 147). Its hooks put usage numbers in their output, which Claude Code may add to its telemetry (README line 153). On 2026-12-13 none of `DISABLE_TELEMETRY`, `DO_NOT_TRACK` and `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` was set; Task 7, step 6 reads them again.
   - **The install.** Upstream, every hook starts through `hooks/sg-python.sh`, which picks the first of `python3.13` down to `python3.10`, then `python3`: here the user's `python3` (3.14.10), which lacks `claude_agent_sdk`. The SessionStart hook (`ensure_agent_sdk.py`) and every PostToolUse hook would then create a virtualenv and install the SDK into it with pip, in the plugin's data folder or in the state folder; at `03ee161f` the commit review, the push review and the Stop hook can start that install too, at most once every 5 minutes (fact 10; spec fact 15, as amended at `aa0861b`). The patched copy runs every hook under a Nix Python that has `claude-agent-sdk` 0.2.180 (upstream's latest is 0.2.192), so `ensure_agent_sdk.py` reports outcome 0 (`NOOP_SYSTEM`) and installs nothing. Task 10 checks this on the built plugin, and Task 14 after the switch.
   - **The prompt hook.** At each prompt, the UserPromptSubmit hook takes a git snapshot of the repository. Upstream marks it `"holdsTools": true` so that the prompt need not wait for it, but Claude Code 2.1.337 honours the mark only for the official marketplace's copy (spec fact 15). In the copy home-manager links, each prompt waits for it. Task 7a measures the wait; the user then chooses to keep the hook, drop it, or give it a time limit.
   - **Findings are reported, not fixed.** The commit and push review wakes Claude with its findings, and Claude Code treats hook output as feedback from the user. Upstream's fixed texts tell Claude to address them. The patched copy replaces them with decision 12's text: report each finding to the user (its file, line, claim, and Claude's reading of it), change no code and no commit unless the user asks, then go on. The per-finding suggestions ("Suggested fix", the live-key fix texts) stay, as suggestions to report. Task 7, step 6 lists every line of the hooks that carries such a text; a text outside the known list goes to the user before the choice of Task 8.
   - **The reviewer's Claude Code.** The commit reviewer runs the `claude` that `SG_AGENTIC_CLI_PATH` names before any other (`llm.py` lines 1012-1036). The patched copy sets it to the Claude Code home-manager installs (2.1.337).
   - **Its switches.** The README's switch table (lines 83-88) leaves out `ENABLE_SECURITY_REMINDER=0`, which turns the whole plugin off (fact 10).
2. **At the new revisions, decision 8 breaks, so they would not build** (fact 5; spec step 2 item 2). huggingface-skills' patched file is gone, and superpowers has a `#!/bin/sh` line (a break), and a changed `run-hook.cmd` and two hook keys the check does not know (cases not handled, which fail the build too). ralph-loop's 2 and plugin-dev's 10 patched files still start with `#!/bin/bash`, and the patch still applies to them. Task 7, step 5 reads this again on the revisions Task 6 locks; the report lists every break and every case not handled, the user decides about each one, and Task 9 waits until this plan is revised for those decisions (Task 8). The user decided on 2026-12-18 (the spec amendment above), and Tasks 9 to 9.2 carry those decisions (choices 15 to 28).

## Spec conflicts

None remain: the spec at `4056866` settles both conflicts this plan named before its amendment of 2026-12-16. The first was for phase 3: spec step 3, item 2 declares serena through `programs.claude-code.mcpServers`, which Task 5a's assertion refuses (decision 13). Step 3 item 2 now says how the two meet: step 3 starts by extending decision 8's check, since decision 8's rule wants it before anything is added beyond the 14; step 3's plan proposes how serena meets decision 13, the assertion lifted for serena alone or serena brought in another way, and the user decides; and serena's plugin joins plugin-guard's names (Task 5b, in `claude-code/plugins.nix`), or plugin-guard warns about it at every session start. Nothing in this plan depends on it. The second: Task 5b adds a 15th plugin, plugin-guard, which the rule of 2026-12-15 kept in `claude-code.nix` and `claude-code/check-plugin-programs.sh`, "no plugin beyond these 14 … before the check handles its known limits", does not allow as written. Decision 8's rule now names plugin-guard as its one exception, and decision 14 says why: the user agreed on 2026-12-16 to a 15th plugin that dothome owns, and the lead of this work decided the same day, under the user's delegation ("I let you decide"), that plugin-guard is that exception, since none of the check's known limits applies to it (one hook command, with no chain and no wrapper, and one file with a `#!` line, `#!/usr/bin/env bash`); decision 8's check stays pinned to Claude Code 2.1.337 as it is. The spec's undo keeps plugin-guard (the lead's decision, the same day) and decision 13's assertions (the user's). Task 5b records the exception in `claude-code.nix`'s comment. It leaves the comment of `claude-code/check-plugin-programs.sh`, which still says 14, as it is: any change of that file would give every checked plugin a new store path, which the undo's check of plugin-guard's commits refuses. The possible conflict of the earlier revision (upstream security-guidance installs the SDK with pip, against the user's rule) is settled by decision 12: the SDK comes from Nix, and Tasks 9b, 10 and 14 check that nothing is installed.

These are additions, and none changes a decision:
- the report lists hooks and MCP servers as well as skill names;
- the citation check also reads the two plan headers and the user's five own skills;
- the heads are read from GitHub, independently of the lock, and the lock is checked against them;
- the NAR hash of every fetched tree is checked against the lock;
- after the switch, the `claude plugin details` inventories are compared with phase 1's;
- the session check requires every name, not just one per plugin (`probe-session-skills.sh --require`);
- the report waits for the user's choice (Task 8) before the lock is committed;
- "the user's largest repositories" are read as the three work trees with the most tracked files, one per origin (Task 7a);
- the timing copies are clones refreshed with `git status`, and one copy is also timed before that refresh, so the report shows both (the spec allows either way);
- all three prompt hook choices are built and checked in Task 9b, not only the one chosen;
- the inner reviewer's transcripts are kept (`SECURITY_GUIDANCE_PERSIST_SESSIONS=1`), to record what they show: the plugins their skill and agent listings name, and the command of each SessionStart hook entry, each "none" when empty, which is the expected result: the inner reviewer is expected to load none of the 15 linked plugins, and its transcript could name none by a listing even if they loaded. plugin-guard is recorded from the commit session, which loads it as a normal session does: that session's own debug log shows it loaded plugin-guard, and how each start of its hook ended (spec step 2 item 5, at `9b7928c`);
- after the switch, this plan makes no commit or push of its own (rule 10);
- the first new session after the switch writes its file with `probe-session-skills.sh --write`, and `check-security-guidance.sh first-session` checks that security-guidance's SessionStart hook ran to its end with nothing to install, that its PostToolUse hook ran for the Write, and that it spawned no install (Task 14, step 3);
- the contradiction report's word search also runs on the files read whole, as a second method after the reading; a script checks that every listed text has a verdict, that every line the search finds is in an entry or has a stated reason, and that the spec's three examples are in the report, which the readers' brief does not name (Task 7, steps 8 to 10);
- the 13 line-1 checks and decision 8's check on the new revisions do not stop the work at Task 7, step 5 (an exception to rule 3): their outcomes are findings of the report, as spec step 2 item 2 asks, and Task 8 asks the user about each break before anything is built;
- Task 7, step 7's red comparison runs without `--patched`, so that its outcome does not hang on the patched files' state at the new revisions;
- decision 8's check also runs alone on each built plugin link (Task 10, step 2), as phase 1 does (its Task 10, step 3b);
- after the switch, plugin-dev's `parse-frontmatter.sh` and ralph-loop's `setup-ralph-loop.sh --help` are run by their linked paths, as phase 1 does (spec step 1's checks after the switch), with the new revision's upstream files as positive controls (Task 14, step 1);
- `stop-gate` gives the hook a stand-in `claude_agent_sdk`, and fails when the Stop hook starts an SDK install, one of the places spec fact 15 lists since its amendment approved at `aa0861b` (fact 10; choice 23);
- Task 10, step 2 runs `texts` once more with the limit 30, which must fail, so that it reads the built plugin's limit and not only that it has one (choice 27);
- a command hook's `shell` key that is a string but neither a shell's name nor a path (an empty string, a name with arguments, shell syntax) is a case not handled, which fails the build for the user to decide (choice 21): the spec's words say what passes, a name, and what breaks, a path, not what the check does with a value that is neither. `"shell": "powershell"` is a case not handled too, the user's decision of 2026-12-18 on this plan's question (choice 21): PowerShell would read that hook's command, which the check cannot read, so it fails closed, as decision 8 does for the parts of Claude Code 2.1.337 that run commands the check cannot read. The spec at `276a771` does not word this case.

A reading, for the reviewers: the spec's "a first new session that edits a file, so that the SessionStart and the PostToolUse install paths both run" is the session of Task 14, step 3. It writes one file in a scratch folder with the Write tool (`probe-session-skills.sh --write`), so security-guidance's SessionStart hook and its PostToolUse hook for that Write both run in it, and `check-security-guidance.sh first-session` checks that both ran. The item is met whatever the user answers about the commit review of step 5. The `installs` check runs before that session and after it, and again after the session of step 5 if the user runs it. The sentence that item gained with the amendment approved at `aa0861b`, that the same session also reaches the Stop path at the end of each turn when a review can run, is met by the same session and the same check: the Stop hook starts the same `ensure_agent_sdk.py` as the other paths (fact 10), so an install it started would leave the `agent-sdk-*` entry that the `installs` check after that session searches for.

## Choices

1. **Plugin folders come by revision from `builtins.fetchTree`.**
   - Not from the marketplace cache: phase 1 uninstalled it.
   - Not from the built generation: that is what is being checked.
   - `upstream.sh trees` writes a map, and the map is the reference for every later reading and comparison.
2. **Component names are read from the files** (`plugin-tree.sh`), the way Claude Code finds them in a folder whose manifest sets no component paths. The reader refuses a manifest that does set them. A new session (Task 14) then checks the names against what Claude Code itself shows.
3. **`compare-plugins.sh` gains `mapped`.** This is the reference mode that choice 5 of the phase 1 plan foresaw. Each linked plugin is compared with its folder in the map, and the 13 files of phase 1's `patched-files.txt` (spec fact 17) are compared as patched, each with the map folder's own copy as its upstream file, executable bit included (phase 1, Task 7b). From Task 10 on, the list is `$P2/patched-files.txt` (Task 9.1, step 1; choice 19), whose superpowers line is paired `#!/bin/sh` with `#!/usr/bin/env sh` (choice 20); the undo's stage 5, which compares with phase 1's folders, keeps phase 1's list.
4. **`probe-session-skills.sh` gains `--require FILE`, `--write` and `--debug-file FILE`.** With `--require`, the session must show every name that `plugin-tree.sh session-names` lists, not just one per plugin. With `--write`, it also writes one file in its scratch folder with the Write tool, and the stream must show that Write done; `--debug-file` keeps the session's debug log. Task 14, step 3 uses the three, so that the first session after the switch also runs the PostToolUse hooks, within the one short session the spec accepts.
5. **Task 12 has one pkexec prompt** for both the backup and the update, joined by `&&`, so the update never runs without the backup.
6. **How the patch reaches every hook** (the spec leaves it to the plan): every hook command runs `hooks/sg-python.sh` (Task 7, step 6 checks it), so the patch replaces that file with a launcher. The launcher unsets every `PYTHON*` and `NIX_PYTHON*` variable, sets `ENABLE_STOP_REVIEW=0` and `SG_AGENTIC_CLI_PATH`, and runs the Nix Python. The commands in `hooks.json` stay as upstream wrote them.
7. **The patch is a Python script**, `claude-code/security-guidance-patch.py`, run by a `runCommand`. It makes every check before it writes anything, and stops the build with a `security-guidance: …` message when upstream no longer has the shape it expects.
8. **The derivation carries `hookPython`, `claude` and `promptHook` in `passthru`,** so the checks read them by evaluation, without a build.
9. **`trees-built.map`** is `trees-new.map` with security-guidance's folder replaced by the built, patched one. Task 10 writes it once, and every later comparison of the plugin links uses it.
10. **The commit review runs in an interactive session that the user starts.** The review runs in the background, and a print run (`claude -p`) stops unfinished background hooks when it ends (the plugin's own comment).
11. **The plugin's `tests/` folder is kept in the copy.** The patch changes only `hooks/`, and `check-security-guidance.sh changed` proves that no other file differs.
12. **The timing copies** are clones that share the source's objects, checked out at its HEAD, with its modified and deleted tracked files applied; ignored and untracked files are left out. Each copy is refreshed with `git status` before it is timed, and copy 1 is also timed before that refresh.
13. **The contradiction report rests on reading, not on a word search.**
   - `plugin-tree.sh texts` lists the texts mechanically: every file under `skills/`, and every `.md` file under `agents/` and `commands/`, that is new or differs at the new revision. Each line says how the file is read, as the user decided on 2026-12-14 (spec step 2 item 2): whole for each `SKILL.md`, agent prompt and command, for a skill's other Markdown files except huggingface-skills' ones (`--search-docs huggingface-skills`), and for superpowers' six scripts that print instructions (`--whole`); where the word search points for every other file. The hook texts the spec names are listed by name, in `texts-hooks.txt`, and read whole.
   - Three ordinary subagents read, as the user chose under `CLAUDE.md`'s "Parallelization": one for superpowers, one for huggingface-skills, one for the other plugins and the hook texts. Each compares its files with every section of `CLAUDE.md` and writes each file's section to its own file as soon as that file is read. The session running this plan checks each reader's file and every entry in it, merges the three files and writes the summary: the verdicts it reports are its own.
   - A word search finds passages, but cannot tell an instruction from a description, nor see a rule broken in other words. For a file read whole it runs after the reading, as a second method; for the other files it is where the reading starts. Its eleven groups of words, chosen by the user on 2026-12-14, each point at the sections of `CLAUDE.md` that its comment names (`search_groups` in `plugin-tree.sh`); many sections have no group, and Task 7, step 9 names them: for those, only the reading finds a contradiction. In every listed file, each line it finds gets an entry or a stated reason, and a file where it finds nothing says so.
   - `plugin-tree.sh read-report` then checks that every listed file has one section and a verdict, that every line the search finds is in an entry or on a pointer line, and that the spec's three examples from `executing-plans` are in the report. Those examples are a positive control of the format, of the check and of the reading of known passages (the readers' brief does not name them); they cannot show that nothing else was missed.
14. **plugin-guard warns; no managed settings** (the user's decisions of 2026-12-16; spec decision 14). Of the options reported that day, the user chose a check run from a terminal (`check-plugin-list.sh steady`) and a SessionStart hook in a plugin that dothome owns, plugin-guard (Task 5b), and no change of `/etc/nixos`. The hook never stops a session: what it finds is the user's to remove. The plugins synced from claude.ai (`@synced`: plugins the user enabled on claude.ai, which Claude Code downloads to `~/.claude/plugins/synced` and loads in every session) stay allowed, by the user's decision of 2026-12-16 ("Allow all synced"), with its known limit: such a plugin can carry hooks or MCP servers that decision 8's check never reads, and plugin-guard does not warn about it. The setting `syncClaudeAiPlugins: false` turns the sync off ("Only false is honored"); it is not among the 24 keys that Task 5a's assertions refuse. plugin-guard is the one exception to the rule of 2026-12-15 (spec decision 8's rule; "Spec conflicts"), and an undo keeps it, as it keeps Task 5a's assertions (the spec's undo): the exception and the undo's keeping plugin-guard are the lead of this work's decision of 2026-12-16, under the user's delegation, and the undo's keeping the assertions is the user's decision of the same day. Left out, option 3b: Claude Code's managed settings, `strictKnownMarketplaces` set to the official marketplace (`anthropics/claude-plugins-official` on GitHub) and the skills directory, written to `/etc/claude-code/managed-settings.json` through `environment.etc` in `/etc/nixos`.
   - It would stop a plugin of any other marketplace before its download, at every scope, where plugin-guard warns once it is listed.
   - It would not catch a second plugin of `claude-plugins-official` itself, which plugin-guard does.
   - It would cut off every other marketplace (none is in use: `known_marketplaces.json` holds only `claude-plugins-official`, read on 2026-12-16), and it is a system change outside dothome, which every undo would have to name.
   - It would make this machine one with managed settings, whose effects in Claude Code were not mapped (a built-in plugin that places itself first, policy locks shown by `/plugin`).
15. **Tasks 9.1 and 9.2 are numbered after Task 9 and before Task 9a,** so that the letters 9a to 9c and every reference to them keep their meaning.
16. **Task 9, step 2 dispatches no reviewer: it checks the record of the review of `hooks/run-hook.cmd` and of the user's acceptance.** The user asked on 2026-12-18 for the file's new body to be reviewed against decision 8, and the review ran that day, before this plan's approval, as a pre-check at the user's decision ("Run it now"): a fresh subagent with the brief of Task 9, step 2 of this plan at `d5265c8`. The lead saved its report unchanged as `$P2/run-hook-precheck-1218.md`; its last line is `verdict: break`. Its opening paragraph ends "Task 9, step 2 still runs its own review into run-hook-review.md": that was written when the report was saved, before this plan's revision for the user's acceptance, and is not a step this plan still has; the report is kept unchanged, since step 2 pins its sha256. The user accepted the file the same day ("If this path exists, we don't have to patch it"), and the spec records it (decision 8, approved at `276a771`). A second review would draw a verdict on a file the user has already decided on, so step 2 checks four things before the lock commit: the file's sha256 is the one the user accepted (`3facdb14…`); the saved report has the sha256 it had when this plan was revised (`42f0ee7c…`), so its content, its last line included, is the one the user decided on; `276a771` is in the history of `HEAD`; and the spec at `276a771` has the file's sha256 and the sentence of the acceptance. Any other state stops there for the user, with the committed lock put back and the saved lock kept (rule 3). Step 2 writes nothing, so nothing is left behind to refuse a second run, and step 1 can run again; but Task 9 starts again only after this plan is revised for the user's decision on that STOP, since each answer changes step 2's gate, or Task 9.2's pin and its comment. Nothing depends on the pin before Task 9.2, which writes it.
17. **`claude-code/line1-patch.nix` takes `files` as a set, RELPATH to its expected line 1,** `#!/bin/bash` or `#!/bin/sh`, rewritten to `#!/usr/bin/env bash` or `#!/usr/bin/env sh` (spec decision 8: "Each named file has one expected line 1, named with it"). Another expected line is refused at evaluation, as an empty set is, so that a copy cannot name a line the patch does not rewrite; a file whose line 1 is the other accepted form is refused at build, as any other line is.
18. **superpowers gets its copy file, `claude-code/superpowers.nix`, and `claude-code/huggingface-skills.nix` is deleted,** so that `claude-code/plugins.nix` gives huggingface-skills as the root of its input, as it gives superpowers today. The undo brings the deleted file back with its revert.
19. **`$P2/patched-files.txt` has a third column, the expected line 1** (`NAME RELPATH LINE1`). Tasks 10, 12 and 14 pass only the first two to `compare-plugins.sh`, and refuse a line without the third, so that phase 1's list cannot be read in its place.
20. **`compare-plugins.sh` takes the pair from the upstream file's line 1:** `#!/bin/bash` wants `#!/usr/bin/env bash`, `#!/bin/sh` wants `#!/usr/bin/env sh`, and any other line is COULD NOT RUN. It gets no new option, so its callers keep their arguments; the upstream file is the one the patch reads too.
21. **The `shell` rule of decision 8's check (its rule 6):** a command hook's `shell` that names a shell by its name passes, whatever the name, except `powershell`; a value that holds a `/` is a break (a shell named by a path); `powershell`, and a value that is not a string, are cases not handled. The first part is the user's decision of 2026-12-18, "teach the check to accept it when its value is a shell named, not a path", which the spec words as: the key "must name a shell by its name, not by a path". For the check, a name is a word of ASCII letters, digits, `.`, `_`, `+` and `-` that starts with a letter or a digit, which is what the names of shells, and of the programs a `PATH` lookup finds, are made of: `bash`, `zsh`, `sh`, `pwsh`, `ksh93` and `python3.12` pass. Any other string without a `/` is a case not handled, naming the value, since the check cannot tell which shell it names: the empty string names none; a blank means a name followed by arguments (`bash -e`); a leading `-` reads as an option; `$`, quotes, `;`, a backslash (`C:\pwsh.exe`, a Windows path) and other signs are shell syntax or another system's path; a letter outside ASCII is in no shell's name here. The spec's words say what passes and what breaks, not what the check does with a value that is neither, so on those the check fails closed, as for an unknown key (rule 5), and the user decides. `powershell` is a case not handled by the user's decision of 2026-12-18, taken on this plan's question: on Linux, Claude Code 2.1.337 uses the key only to choose between PowerShell, for `powershell`, and `/bin/sh -c`, for any other value of a hook given without `args` (fact 11; spec, decision 8, at `276a771`); PowerShell would read the command, and the check reads commands as bash does (rule 2), so it cannot tell what would run. This follows the spec's rule that the check fails closed on the parts of Claude Code 2.1.337 that run commands it cannot read. `pwsh` stays an ordinary name: the program chooses PowerShell for the exact value `powershell` only, and names `pwsh` only as a program its PowerShell branch looks for (fact 11); `PowerShell` and `POWERSHELL` pass too, since they are not that value. For every value but `powershell`, the check reads the command as bash reads it (rule 2), and `/bin/sh`, which runs it, is bash here (spec, decision 8). None of the 15 plugins has a `shell` value other than superpowers' `bash` (read on 2026-12-18), so this changes nothing phase 2 builds.
22. **The `powershell` key is accepted on a command hook, whatever it holds:** Claude Code 2.1.337 drops it unread (fact 11), so nothing in it runs here (the user's decision of 2026-12-18). On another type of hook it stays a key the check does not know (rule 5).
23. **`stop-gate` gives the hook a stand-in `claude_agent_sdk`,** an empty package on `PYTHONPATH`, and fails when `.sdk_bootstrap_spawned` appears in the state folder (fact 10; spec fact 15 lists this path since its amendment approved at `aa0861b`). The stand-in keeps upstream's red run of Task 9a, step 6 from starting an install; the patched launcher unsets it and finds the real SDK, so for the built plugin it changes nothing. The new FAIL is seen on a stand-in plugin whose Stop hook writes that file (Task 9a, step 7).
24. **Task 10's control against phase 1's folders runs without `--patched`:** at phase 1's revision superpowers' `hooks/session-start` starts with `#!/usr/bin/env bash`, which `compare-plugins.sh` does not pair, so with the new list that control would end in COULD NOT RUN, not in the FAIL it shows.
25. **Decision 8's check test gets six plants of the `shell` key** (group 9), one or more for each outcome of rule 6: a path (a break); a string that is not a shell's name, `bash -e` (a case not handled, naming the value); a value that is not a string (a case not handled); `powershell` (a case not handled, the user's decision of 2026-12-18); and a shell's name, `zsh` beside a break and `pwsh` beside an unknown key, which must add neither a break nor a case not handled. A plant must be refused, and the test reports a line of a kind only when the plant expects none of that kind, so a name is planted once beside each kind. The case of a name alone, which passes, is the real superpowers, whose SessionStart hook has `"shell": "bash"` and a `powershell` key; the test checks that it still has them, COULD NOT RUN otherwise, as it does for huggingface-skills' two readings (the user's decision of 2026-12-18). Five TEMPORARY mutations of the check show the test sees the path rule, a name passing, a name not taken for a break, `powershell` not passing as a name, and the accepted `powershell` key; a sixth, of the test, shows its control of superpowers says COULD NOT RUN when the case is gone (Task 9.2, step 7).
26. **The undo's selection names the three test scripts,** `scripts/test-security-guidance-patch.sh`, `scripts/test-plugin-patch.sh` and `scripts/test-plugin-programs.sh`, so that a fix of one alone is reverted with its test commit (measured, "The reverts"). Task 9.1's commit of `scripts/compare-plugins.sh` is not selected: nothing built uses it, and it compares phase 1's pairs as before, which stage 5 needs.
27. **The prompt hook's limit of 5 seconds** (the user's decision of 2026-12-18) is set as `promptHook = 5;` in `claude-code/plugins.nix` (Task 9c, edit 3); the patch writes it as `"timeout": 5` on the UserPromptSubmit hook (Task 9b), and Claude Code 2.1.337 reads that key in seconds (fact 11). What shows it: first red, `texts` on the upstream folder with the recorded choice (Task 9a, step 6, run 2: upstream's hook has no `timeout`); then `configured` reads `promptHook` as 5 in both configurations (Task 9c, step 3); `texts` passes on the built plugin with the recorded choice and fails with 30 (Task 10, step 2); and Task 9b's test shows that the patch writes the number chosen (`real-limit`, with 7).
28. **`scripts/check-plugin-sources.sh` moves its pin of decision 8's check in Task 9.2's commit of the check** (`CHECK_SHA256`): its `engines` and `unseen` say COULD NOT RUN when the check changes, until the places its comment names are read again against it. Task 9.2's change reads a hook's key and no other file, so they still read as the check reads. In the same commit, an undo that reverts the check puts the pin back with it.

## File structure (dothome)

| File | Role |
|---|---|
| `scripts/upstream.sh` | Create. The inputs' upstream heads and tags (git ls-remote); their plugin folders at the locked revisions (fetchTree, NAR hash checked), written as a map. |
| `scripts/plugin-tree.sh` | Create. A plugin folder's components; what changed between two maps; the names a session should show; whether cited `PLUGIN:NAME`s exist; the texts (skills with their other files, agent prompts, commands) new or changed between two maps, and how each is read; the word search over listed texts; whether the contradiction report covers a list of texts and every line the search finds in them. |
| `scripts/check-plugin-sources.sh` | Create. Layout (self-contained, named as configured, marketplace entry); minimum Claude Code version; the first line of a file; the commands that decision 8's check cannot see into, listed for the user (its known limits). |
| `scripts/lib/common.sh` | Modify: add `read_map`. |
| `scripts/compare-plugins.sh` | Modify: add `mapped` (Task 4); its tree mode pairs `#!/bin/sh` with `#!/usr/bin/env sh` (Task 9.1). |
| `scripts/probe-session-skills.sh` | Modify: add `--require`, `--write` and `--debug-file`. |
| `scripts/time-prompt-hook.sh` | Create. The git work trees under a folder, by tracked file count; a copy of one as security-guidance's prompt hook sees it; the hook's time there, without a model call. |
| `scripts/check-security-guidance.sh` | Create. The checks of the patched security-guidance: the files that differ from upstream, the findings texts, the Python every hook reaches, no install, the Stop hook's own switch, no `agent-sdk-*` entry, the configured derivation, and the two install paths of the first session after the switch. |
| `scripts/lib/sg-texts.py` | Create. The findings texts as the plugin's own Python loads them, run through the plugin's launcher. |
| `scripts/lib/hook-metrics.py` | Create. The hook results in a Claude Code debug file, and the metrics in them. |
| `scripts/check-commit-review.sh` | Create. The evidence of the one paid commit review. |
| `claude-code/security-guidance-patch.py` | Create. Patches a copy of security-guidance: the findings texts, the launcher, the prompt hook. Refuses an upstream of another shape. |
| `claude-code/security-guidance.nix` | Create. The derivation: a copy of the upstream folder, patched. |
| `scripts/test-security-guidance-patch.nix` | Create. The test set: the patched plugin for each prompt hook choice, ten planted upstream changes, two wrong choices. |
| `scripts/test-security-guidance-patch.sh` | Create. Builds and checks the test set. |
| `scripts/test-claude-code-assertions.nix` | Create (Task 5a). The test set: the two home configurations as declared; the allowed case, fcaddet with context, configDir, mutableSettings and settings outside the 24 keys set, which no assertion may refuse (the user's decision of 2026-12-17); and 18 plants of fcaddet, one for each assertion, two for the plugins one and two for the skills one (the skills folder form by the user's decision of 2026-12-17). |
| `scripts/test-claude-code-assertions.sh` | Create (Task 5a). Builds the test set: the configurations must build, the allowed case must build with its values in its configuration, and each plant must fail with its own assertion's message alone. |
| `claude-code/plugin-guard/` | Create (Task 5b). dothome's own plugin: `.claude-plugin/plugin.json`; `hooks/hooks.json`, its SessionStart hook; `hooks/session-start`, which reads `claude plugin list --json` and warns; `hooks/rows.jq`, the rule, which `check-plugin-list.sh steady` applies too. |
| `claude-code/plugin-guard.nix` | Create (Task 5b). Builds plugin-guard: writes into its hook the store paths of claude, jq and `timeout`, the time limit, and the names of the plugins dothome declares. |
| `scripts/test-plugin-guard.nix` | Create (Task 5b). The test set: plugin-guard as fcaddet declares it, and twenty-three cases, each with a stand-in for claude. |
| `scripts/test-plugin-guard.sh` | Create (Task 5b). Checks plugin-guard's declaration, and in each case its hook's output and `check-plugin-list.sh steady`. |
| `claude-code.nix` | Modify: the assertions (Task 5a); two comments (Task 5b). |
| `claude-code/plugins.nix` | Modify: plugin-guard, the 15th plugin (Task 5b); superpowers through its copy, huggingface-skills as the root of its input (Task 9.1); then security-guidance becomes the derivation (Task 9c). |
| `scripts/check-plugin-list.sh` | Modify: the mode `steady`, plugin-guard's rule from a terminal (Task 5b). |
| `scripts/test-plugin-programs.sh` | Modify: 15 plugins (Task 5b); the plants of a hook's `shell` key, and superpowers as the control of its `shell` and `powershell` keys (Task 9.2). |
| `flake.lock` | Modify: the three inputs move. |
| `claude-code/line1-patch.nix` | Modify (Task 9.1): each listed file named with its expected line 1, `#!/bin/bash` or `#!/bin/sh`. |
| `claude-code/ralph-loop.nix`, `claude-code/plugin-dev.nix` | Modify (Task 9.1): their files named with `#!/bin/bash`. |
| `claude-code/superpowers.nix` | Create (Task 9.1): superpowers' copy, its `hooks/session-start` from `#!/bin/sh` to `#!/usr/bin/env sh`. |
| `claude-code/huggingface-skills.nix` | Delete (Task 9.1): huggingface-skills is the root of its input. |
| `scripts/test-plugin-patch.nix`, `scripts/test-plugin-patch.sh` | Modify (Task 9.1): the copies ralph-loop, plugin-dev and superpowers, each file with its line 1; superpowers' plants. |
| `claude-code/check-plugin-programs.sh` | Modify (Task 9.2): a command hook's `shell` and `powershell` keys; `hooks/run-hook.cmd` pinned again. |
| `scripts/test-plugin-programs.nix` | Modify: the comments (Task 5b); the plants of a hook's `shell` key (Task 9.2). |
| `scripts/check-plugin-sources.sh` | Modify (Task 9.2): its pin of decision 8's check follows the check. |

Unchanged: `flake.nix`; the Nix file that runs decision 8's check (`claude-code/check-plugin-programs.nix`); and every other phase 1 script, but those above. Phase 1's line-1 patch and decision 8's check change only in Tasks 9.1 and 9.2, for the user's decisions of 2026-12-18 (fact 5; Task 5b leaves the check's comment as it is), and the undo reverts those changes with the rest ("Undo, by stage").

Outside dothome, in Task 12 only: `/etc/nixos/flake.lock`, backed up as `flake.lock.bak-claude2`.

Records, in `$M/reference/phase-2/`. No script overwrites one: each refuses an output that exists.
- `dothome-flake.lock.before` and `etc-flake.lock.before`;
- `dothome-flake.lock.task6` and `dothome-flake.lock.task6.sha256`, Task 6's lock saved at Task 8, step 2b, and put back at Task 9, step 1;
- `heads.txt`;
- `trees-old.map`, `trees-new.map` and `trees-built.map`;
- `session-names-old.txt`, `session-names-new.txt` and `plan-headers.txt`; `session-names-synced.txt`, the claude.ai skills the session before the update showed (Task 14, step 3a);
- `probe-before-update.jsonl` and `probe-after-switch.jsonl`;
- `details-skills-dir/`;
- `texts-changed.txt` and `texts-hooks.txt`; the readers' lists `reader-superpowers.txt`, `reader-huggingface-skills.txt` and `reader-others.txt`; their section files `sections-superpowers.md`, `sections-huggingface-skills.md` and `sections-others.md`; and `contradiction-report.md`;
- `repo-census.txt`, `prompt-hook-copies.txt` and `prompt-hook-timing/`;
- `prompt-hook-choice.txt`;
- `run-hook-precheck-1218.md`, the review of superpowers' `hooks/run-hook.cmd` against decision 8, run at the user's decision of 2026-12-18 before this plan's approval and saved unchanged (sha256 `42f0ee7c…`, last line `verdict: break`), which Task 9, step 2 checks;
- `patched-files.txt`, the files the copies patch at the new revisions, each with its expected line 1 (Task 9.1, step 1); phase 1's list, `$M/reference/patched-files.txt`, stays for stage 5 of the undo;
- `declared-plugins.txt`, the names of the 15 plugins dothome declares from Task 5b on (Task 5b, step 7), and `guard-cost.txt`, the times of plugin-guard's hook, its first line in a scratch home (Task 5b, step 10), its second in the user's home after the switch (Task 14, step 1);
- `first-session/`: the start mark, the debug log and the plugin's log of the first session after the switch (Task 14, step 3);
- `paid-review/`: the commit review's scratch repository and its evidence.

Builds go to `$M/builds/phase-2-local` and `$M/builds/phase-2-system`; the log is `$M/phase-2.log`; plants and other throwaway files go in `$M/work/p2-*`. Among them: the hook Python's link `p2-hook-python`, the timing copies `p2-timing/` (deleted at Task 8), the one-off scripts `p2-time-all.sh`, `p2-make-review-repo.sh`, `p2-review-fixture.sh`, `p2-mutate-sg.sh`, `p2-mutate-line1.sh` (Task 9.1, step 11), `p2-mutate-check.sh` (Task 9.2, step 7) and `p2-mutate-assertions.sh` (with its copies `p2-mutate-assertions.committed` and `.mutated`, deleted at Task 5a, step 9), `p2-system-assertions.err` (Task 5a, step 8a, deleted there), `p2-guard-names-fcaddet.txt` and `p2-guard-names-f_caddet.txt` (Task 5b, step 7), `p2-mutate-guard.sh` with its copies `p2-mutate-guard.committed` and `.mutated` (deleted at Task 5b, step 9), and `p2-guard-runtime.sh` with its scratch home `p2-guard-home/` (deleted at Task 5b, step 10). Tasks 9.1 to 9a add the trees `p2-compare-sh/` (Task 9.1, steps 2 and 3, deleted there), the copies `p2-line1-patch.nix.committed` and `.mutated` (Task 9.1, step 11), `p2-check-plugin-programs.sh.committed`, `p2-test-plugin-programs.sh.committed` and their `.mutated` (Task 9.2, step 7), and the stand-in plugin `p2-fake-stop/` (Task 9a, step 7, deleted there).

## Rules for every task

1. **Shell.** The Bash tool runs zsh.
   - Start each block with the variables it uses, and quote every expansion.
   - zsh does not split an unquoted `$var`. A list of arguments is built as an array, `revs+=(--rev "$l")`, and passed as `"${revs[@]}"`.
   - Never name a variable `path`: in zsh it is the `PATH` array.
   - Write `"${REV}:path"` with the braces.
   - In this harness `grep` is ugrep. Counts use `grep -c` on one file at a time.
2. **Logging.** Every check runs as `scripts/run-check.sh "$L" "<label>" [--expect N --expect-text TEXT] -- <check>`.
   - A red run or a control states the status it must give with `--expect`: 1 for FAIL, 2 for COULD NOT RUN, and 127 for a script that does not exist yet (bash's status for a missing command, which run-check prints as `COULD NOT RUN (unexpected status)`).
   - With `--expect-text` it states a text that only the intended path prints, matched as a fixed string: the reason in that path's own message, never a bare `FAIL` or `COULD NOT RUN`; for a script that does not exist yet, bash's own message, `scripts/<name>: No such file or directory`. A check that stops before that point, or for another reason (a usage error, a missing tool, a crash), then fails the control even with the same status.
   - run-check then exits 0 when the status is N and the output holds TEXT, and 1 with `NOT AS EXPECTED (…)` otherwise, naming what differed.
   - The check's output goes to a file first; run-check prints it, and adds it to the log, when the check ends. So a process the check leaves running cannot hold run-check, and a job's log gets the check's output only at its end.
3. **Stopping.** These outcomes stop the work and go to the user, with the log's last block:
   - FAIL where PASS was expected;
   - COULD NOT RUN;
   - NOT AS EXPECTED;
   - a missing outcome line.
   Nothing is retried until it turns green.
4. **Heavy jobs.** Every `nix build` other than a fetch runs under `/home/francois/.claude/skills/heavy-jobs/heavy-job run …` with `--uses cpu`, and the wrapper comes outermost.
   - First run `heavy-job status` and `ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15`.
   - Jobs with an ETA under 30 minutes run with Bash `run_in_background: true`.
   - Longer jobs run with `--detach --log <file>`, and then a background watcher on the wrapper's PID: `while kill -0 <PID> 2>/dev/null; do sleep 60; done; tail -n 5 <log>`. Also look at the job directly about every 10 minutes, with `heavy-job status` and the logs the job writes as it goes (`build-configs.sh` writes one per build in its output folder, `<name>.log`): a watcher's silence is not a result. The job's own log gets the check's output only when the check ends (rule 2).
   - The job's outcome is the wrapper's last line, `heavy-job: done, status N`, plus run-check's `outcome:` line.
   - Add `--session <name>` if the running session has a name.
5. **Secrets.** Never print `~/.claude/settings.json`, nor any `/etc/nixos` file. `/etc/nixos/flake.lock` is compared with `cmp`, and read only through `check-lock-pins.sh`.
6. **Commits.**
   - Every dothome commit of this plan goes on the branch `claude-code-plugins`, never on master (the user's `CLAUDE.md`: "The main branch is locked: work reaches it by a branch and the user's merge"). The session never commits on master and never merges into master: master gets the work only by the user's merge, which Task 11 asks for before the push. The scratch repositories of Task 9a's fixtures and of Task 14 are not dothome; their commits stay in them.
   - Each block that commits in dothome starts, after its variables, with the branch check below; Task 0, steps 1 and 1a start with it too. It prints `on the branch claude-code-plugins`, or COULD NOT RUN and ends the block before anything is staged; that COULD NOT RUN stops the work (rule 3). The Expected lists do not repeat its line.
     ```
     BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
     ```
   - A commit after the user's merge, such as a revert of "Undo, by stage", also goes on the branch, and reaches master only by another merge by the user, before any push.
   - Stage explicit paths, never `-A`.
   - Check `git diff --cached --summary`: a new executable shows `create mode 100755`, and a modified script shows no `mode change`.
   - Every message ends with:
     ```
     Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
     Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5
     ```
     The `Claude-Session` link is the one of the session that makes the commit, as Claude Code's attribution notice gives it. The commands below carry the link of the session that started the implementation (2026-12-17); a later session puts its own in its commits.
7. **Running scripts.** Run a script by its path (its shebang), never as `bash script`.
8. **Upstream moves.**
   - The expected values below were computed on 2026-12-13 for the heads of fact 1.
   - If Task 6 finds other heads, the expected lists and counts of Tasks 7 and 14 no longer hold. Task 7's own output is then the reference, and the report says so.
   - Such a difference is not a stop by itself. A FAIL or COULD NOT RUN where PASS is expected still is.
9. **Network.** `upstream.sh` and `nix flake update` read from GitHub. A network failure is COULD NOT RUN, and it goes to the user.
10. **No commit or push after the switch.** From Task 13 on, the session that runs this plan may have the patched security-guidance loaded; then every `git commit`, `git push` or `gt` that its Bash tool runs starts a paid review.
   - After the switch, no Bash command has a part that starts with `git` and holds `commit` or `push` anywhere, a path included; and none starts with `gt`.
   - Scripts that commit inside a scratch repository are fine: the hook sees only the command the Bash tool runs.
   - This plan makes no commit or push of its own after the switch. The one review is the one of the user's session, in Task 14, step 5.
   - From Task 13 on, every brief given to a subagent carries this rule's first bullet, word for word: rule 12's reviewer, an implementer under superpowers:subagent-driven-development, and any other. The hooks fire for an agent's Bash calls too (Task 13, step 1); a reviewer's `git show HEAD | grep commit` could match the commit hook's `Bash(git*commit*)` and start a paid review.
11. **Long commands.** The Bash tool waits for a command up to its `timeout` (120000 ms by default, 600000 ms at most); past it, the command goes on running in the background, and a notification comes when it ends.
   - Give a long command the `timeout` it needs, or start it with `run_in_background: true`.
   - Either way, wait for the notification and read the command's output before going on. Silence is not a result.
12. **Between tasks** (the user's `CLAUDE.md`, "Between steps"). Each task is reviewed before the next one starts; that review is what lets the work go on without waiting.
   - The reviewer:
     - with superpowers:subagent-driven-development, that skill's own review after each task, spec compliance and then code quality (5.0.5: "two-stage review after each: spec compliance review first, then code quality review"; 7.1.0: "a task review (spec compliance + code quality) after each");
     - with superpowers:executing-plans, which has no review per task (5.0.5: "Load plan, review critically, execute all tasks, report when complete."; 7.1.0: "no reviewer per task"), one fresh reviewer subagent that the executor dispatches after each task, with the template `code-reviewer.md` of superpowers:requesting-code-review (5.0.5 dispatches it as `superpowers:code-reviewer`; 7.1.0, which has no agents, as `general-purpose`).
   - superpowers 7.1.0's requesting-code-review says, for a plan run by either skill, "don't add a review of your own after each task". This review is the user's rule, and the user's rules come first (the header).
   - The reviewer gets the task's text in this plan, the task's block of `$L`, and the task's commits (`git show` of each), or "no commit". It checks that each step was done as written and that each outcome is the one this plan expects, and it reviews the code of each commit. A task with two commits or more is reviewed once, at its end, on all its steps and commits: the user's decision of 2026-12-18, taken at Task 9.1's first review ("A review per task or subtask is enough"). Before it, Tasks 5a, 5b and 7a, and Task 9.1's step 4a, were reviewed after each commit. From Task 13 on, the reviewer's brief carries rule 10's first bullet.
   - A finding with one clear fix that changes no approved decision is fixed, the fix's checks are run, and the work is reviewed again: at most three rounds for each review. The number is superpowers:writing-plans's, for its own review loop (5.0.5, `writing-plans/SKILL.md` line 124: "If loop exceeds 3 iterations, surface to human for guidance"; 7.1.0's gives no number). From Task 13 on, a finding whose fix needs a commit stops the work instead (rule 10).
   - Then the task's report goes to the user, and the next task starts without waiting, unless one of these holds; then the work stops and waits for the user's decision:
     1. the user has questioned something: stop at once, answer, and wait;
     2. a choice has more than one reasonable answer: a trade-off, a preference, a cost, a risk;
     3. the executor disagrees with a reviewer, two reviewers disagree, or the third review round still finds issues;
     4. a finding would change an approved decision (the spec or this plan), the scope, or the order of the work;
     5. a check failed where this plan says the work stops (rule 3, and each "stops the work"); or any outcome came that this plan sends to the user or leaves to the user's decision, wherever it is written ("goes to the user", "the user decides", "the user says whether"): for example Task 0, step 3's DIFFERENT; Task 5, step 3's WRONG line; Task 7, step 6's `OTHER FORM` and step 8's MISSING; and Task 14, step 2's DIFFERENT;
     6. the next step is outward-facing or hard to undo: the gates marked **GATE** (Tasks 8, 11, 12 and 13, and Task 14, step 5), and any push, system change, deletion or spending that this plan does not list.
   - Findings that a hook, CI or a bot brings unasked are not a reviewer's: each goes to the user (its file, line, claim, and the executor's reading) before any fix, and no code or commit changes for it until the user decides. A pattern warning about the edit being made is not such a finding.

Constants used below:
```
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
L=$M/phase-2.log
P2=$M/reference/phase-2
D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
```

---

### Task 0: Preflight and the phase 2 records

**Files:** none in the repository. Creates `$P2` and the log.

- [ ] **Step 1: Phase 1 is closed, and the repository is clean**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; the work stops"; exit 2; fi
tail -n 1 "$M/phase-1.log"
git -C "$R" status --porcelain; echo "porcelain-end"
B=$(cat "$M/builds/item2/commit"); git -C "$R" merge-base --is-ancestor "$B" HEAD && echo "HEAD descends from the phase 1 build $B"
PL=$(git -C "$R" log --oneline -1 -- docs/superpowers/plans/2026-12-13-claude-code-plugins-phase-2.md); echo "this plan's last commit: ${PL:-NONE}"
git -C "$R" log --oneline -5
ls -ld "$M"; wc -l < "$M/reference/declared-plugins.txt"; ls -A "$M/reference/details-skills-dir" | wc -l
/home/francois/.claude/skills/heavy-jobs/heavy-job status
df -h /nix/store "$M"
```
Expected:
1. `Phase 1 closed <date>`.
2. Nothing between the porcelain command and `porcelain-end`.
3. "HEAD descends from the phase 1 build …".
4. "this plan's last commit: <sha> docs: …"; NONE means this plan is not committed. Then the last 5 commits, for the report. This plan was committed before phase 1 ran, so phase 1's commits may come after it; the order does not matter.
5. `drwx------` for `$M`, then `14`, then `14`.
6. heavy-job: no holder, or a holder whose job is waited for.
7. At least 50 GB available on both.

Anything else stops the work. The branch check comes first (rule 6); its COULD NOT RUN goes to the user, who decides: for example `git -C "$R" switch claude-code-plugins`, or `git -C "$R" switch -c claude-code-plugins master` if the merged branch was deleted.

- [ ] **Step 1a: Bring the branch level with master**

Phase 1's work reached master by the user's merge, before phase 1's push, so the branch may be behind master: by what the user merged since. A merge into the branch is not a merge into master, and a fast-forward makes no commit. Commits made on the branch since phase 1's merge, such as this plan's revisions, stay on it: Task 11 brings them to master with the rest.
```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is merged"; exit 2; fi
git -C "$R" log --oneline -1 master; git -C "$R" log --oneline -1 HEAD
before=$(git -C "$R" rev-parse HEAD); echo "the branch before the merge: $before"
if ! git -C "$R" merge --ff-only master; then
  echo "COULD NOT RUN: git merge --ff-only master failed (git's message above); nothing is merged"
  echo "commits on the branch that master does not have: $(git -C "$R" rev-list --count master..HEAD)"; git -C "$R" log --oneline master..HEAD
  echo "commits on master that the branch does not have: $(git -C "$R" rev-list --count HEAD..master)"; git -C "$R" log --oneline HEAD..master
  exit 2
fi
git -C "$R" merge-base --is-ancestor master HEAD && echo "the branch holds master"
git -C "$R" diff --stat "$before" HEAD; echo "files the fast-forward brought from master: $(git -C "$R" diff --name-only "$before" HEAD | wc -l)"
git -C "$R" log --oneline "$before..HEAD" -- flake.lock flake.nix; echo "commits brought from master that change flake.lock or flake.nix: $(git -C "$R" rev-list --count "$before..HEAD" -- flake.lock flake.nix)"
git -C "$R" log --oneline master..HEAD; echo "commits on the branch that master does not have: $(git -C "$R" rev-list --count master..HEAD)"
```
Expected:
1. "on the branch claude-code-plugins", then master's last commit and the branch's, then "the branch before the merge: <sha>".
2. "Already up to date.", or "Updating …" and "Fast-forward" with the files: the branch has moved to master's tip.
3. "the branch holds master".
4. Every file the fast-forward brought from master, with its lines changed (`diff --stat`), then their count: 0 when the branch was level with master already.
5. The commits the fast-forward brought from master that change `flake.lock` or `flake.nix`, then their count: 0. Both ranges start at the sha taken before the merge, so they do not depend on what the merge leaves in `ORIG_HEAD`.
6. The commits on the branch that master does not have, then their count: 0, or only commits of this plan or its spec (`docs: …`) made since phase 1's merge.

A COULD NOT RUN from the fast-forward stops the work (rule 3) before the counts of items 4 to 6 are printed, and its two lists go to the user: git prints "Not possible to fast-forward" when master and the branch each have commits the other does not, and the user decides, for example a merge of master into the branch. A run without "the branch holds master" stops the work too. A file in item 4 that this plan builds on goes to the user before the work goes on: `claude-code.nix`, anything under `claude-code/` or `scripts/`, `flake.nix` or `flake.lock`. Changed on master, such a file may change what this plan patches, builds or runs, and the plan's expected values were written without that change. The other files of item 4 go into the report. A count above 0 in item 5 goes to the user before the work goes on: such a commit may move dothome's nixpkgs (`c555305`), and with it store paths this plan pins, Claude Code's (`claude-code` follows `nixpkgs`) and the hook Python's with claude-agent-sdk 0.2.180 (fact 12); step 3 checks the plugin inputs and Claude Code's revision, not nixpkgs. A commit listed in item 6 that is not a `docs:` commit of this plan or its spec also goes to the user before the work goes on.

- [ ] **Step 2: The records folder and the log**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration; P2=$M/reference/phase-2; L=$M/phase-2.log
if [ -e "$P2" ] || [ -e "$L" ]; then echo "STOP: $P2 or $L exists already; ask the user"; else
  mkdir -m 700 "$P2"
  { echo "Phase 2 log, the latest plugin versions. Started $(date -Is)."; echo "dothome HEAD $(git -C /home/francois/Devel/nix/dothome rev-parse HEAD)"; } > "$L"
  git -C /home/francois/Devel/nix/dothome rev-parse HEAD > "$P2/start-commit"
  ls -ld "$P2"; cat "$L"; echo "start commit: $(cat "$P2/start-commit")"
fi
```
Expected: `drwx------` for `$P2`, the log's two lines, and "start commit: <sha>", the sha of the log's `dothome HEAD` line: the commit this plan starts from, after step 1a, where the undo's reverts start ("The reverts (stages 2 to 5)" in "Undo, by stage"; the user's decision of 2026-12-15). A STOP goes to the user: the folder is never reused silently.

- [ ] **Step 3: The state phase 1 left is still in place**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "preflight: only the home-manager claude on PATH, version 2.1.337" -- "$R/scripts/check-claude-install.sh" live "$CC" 2.1.337
"$R/scripts/run-check.sh" "$L" "preflight: the plugin list as phase 1 left it" -- "$R/scripts/check-plugin-list.sh" after-uninstall "$D"
"$R/scripts/run-check.sh" "$L" "preflight: dothome's lock at phase 1's revisions" -- "$R/scripts/check-lock-pins.sh" "$R/flake.lock" --rev superpowers=8ea39819eed74fe2a0338e71789f06b30e953041 --rev claude-plugins-official=d53f6ca4cdb000c671dfdc1c181b021e97c25505 --rev huggingface-skills=73246ad6dc1a2e7a7f428cefd0e11296d0fff7e3 --rev claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011
"$R/scripts/run-check.sh" "$L" "preflight: the system lock at the dothome commit phase 1 pushed" -- "$R/scripts/check-lock-pins.sh" /etc/nixos/flake.lock --rev home-fcaddet="$(cat "$M/builds/item2/commit")"
cur=$(readlink -f /run/current-system); built=$(cat "$M/builds/item4/system.path"); echo "current $cur"; echo "phase 1 $built"; [ "$cur" = "$built" ] && echo "SAME" || echo "DIFFERENT"
```
Expected:
1. The four checks PASS.
2. SAME. DIFFERENT is not a stop by itself, since the user may have switched to another system since phase 1. Report it, and the user says whether to go on.

- [ ] **Step 4: Keep the dothome lock as it is before the update**

```bash
R=/home/francois/Devel/nix/dothome; P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
git -C "$R" show HEAD:flake.lock > "$P2/dothome-flake.lock.before"
cmp "$P2/dothome-flake.lock.before" "$R/flake.lock" && echo "the working lock is the committed one"
```
Expected: "the working lock is the committed one".

- [ ] **Step 5: Review (rule 12), report to the user, and go on to Task 1**

### Task 1: `scripts/upstream.sh`: heads, tags and trees

**Files:**
- Create: `scripts/upstream.sh`

- [ ] **Step 1: Red: the script does not exist yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "red: upstream.sh does not exist yet" --expect 127 --expect-text "scripts/upstream.sh: No such file or directory" -- "$R/scripts/upstream.sh" heads "$R/flake.lock" "$M/work/p2-heads-red.txt" superpowers
```
Expected: bash's "No such file or directory" for `upstream.sh`, then `outcome: status 127, COULD NOT RUN (unexpected status), as expected`.

- [ ] **Step 2: Write `scripts/upstream.sh`**

```bash
#!/usr/bin/env bash
# The upstream side of the flake inputs that carry plugins, read independently of the lock.
#   upstream.sh heads LOCK OUT_FILE INPUT...
#     For each INPUT (a root input of LOCK, locked as type github): the commit its repository's default branch points
#     to now (git ls-remote URL HEAD). OUT_FILE, which must not exist, gets one "INPUT=REV" line each, the form
#     check-lock-pins.sh --rev takes.
#   upstream.sh tags LOCK INPUT...
#     For each INPUT: the tags of its repository that point at the revision LOCK holds, or "no tag".
#   upstream.sh trees LOCK OUT_MAP NAME|@FILE...
#     The plugin folders at the revisions LOCK holds, fetched with builtins.fetchTree; each tree's NAR hash must be the
#     lock's narHash. OUT_MAP, which must not exist, gets one "NAME FOLDER" line per plugin, sorted. A NAME that is
#     also a root input of LOCK is that input's root; every other NAME is plugins/NAME of the claude-plugins-official
#     input. A NAR hash that differs from the lock, or a missing folder, is a FAIL, and no map is written.
# Network reads only. No credential prompt is ever shown: with GIT_TERMINAL_PROMPT=0 alone, git still opened an
# ssh-askpass dialog for a repository that asked for credentials (measured 2026-12-13), so the askpass variables and
# the credential helper are emptied too; a repository that asks is COULD NOT RUN.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

check_lock() {
  [ -r "$1" ] || could_not_run "cannot read $1"
  [ "$(jq -r '(.nodes | type) == "object" and (.root | type) == "string"' "$1")" = true ] \
    || could_not_run "$1 is not a flake lock file"
}

# input_of LOCK INPUT sets OWNER, REPO, REV and NAR from the lock entry of a root input locked as type github.
input_of() {
  local g
  g=$(jq -r --arg i "$2" '.nodes[.root].inputs[$i] as $n
    | if ($n | type) != "string" then "-"
      else .nodes[$n].locked | if .type == "github" then "\(.owner) \(.repo) \(.rev) \(.narHash)" else "-" end
      end' "$1") || could_not_run "cannot read $1"
  read -r OWNER REPO REV NAR <<<"$g"
  [ "$OWNER" != - ] || could_not_run "$2 is not a root input of $1 locked as type github"
  [[ $OWNER =~ ^[A-Za-z0-9._-]+$ && $REPO =~ ^[A-Za-z0-9._-]+$ && $REV =~ ^[0-9a-f]{40}$ && -n $NAR ]] \
    || could_not_run "$2: unexpected github entry in $1: $g"
}

ls_remote() {
  GIT_TERMINAL_PROMPT=0 GIT_ASKPASS= SSH_ASKPASS= timeout 120 git -c credential.helper= -c core.askPass= ls-remote "$@"
}

cmd_heads() {
  [ $# -ge 3 ] || could_not_run "usage: upstream.sh heads LOCK OUT_FILE INPUT..."
  local lock=$1 out=$2 i s tip
  shift 2
  check_lock "$lock"
  [ ! -e "$out" ] || could_not_run "$out exists already"
  command -v git >/dev/null 2>&1 || could_not_run "git is not on PATH"
  make_workdir
  : >"$WORK/heads"
  for i in "$@"; do
    input_of "$lock" "$i"
    s=0
    ls_remote "https://github.com/$OWNER/$REPO" HEAD >"$WORK/ls" 2>"$WORK/err" || s=$?
    if [ "$s" -ne 0 ]; then
      sed 's/^/    /' "$WORK/err" >&2
      could_not_run "git ls-remote https://github.com/$OWNER/$REPO failed (status $s)"
    fi
    tip=$(awk '$2 == "HEAD" { print $1 }' "$WORK/ls")
    [[ $tip =~ ^[0-9a-f]{40}$ ]] || could_not_run "no HEAD commit for $OWNER/$REPO in the answer: $(head -c 200 "$WORK/ls")"
    echo "$i=$tip" >>"$WORK/heads"
    if [ "$tip" = "$REV" ]; then
      echo "$i: $OWNER/$REPO HEAD is $tip, the locked revision"
    else
      echo "$i: $OWNER/$REPO HEAD is $tip (locked: $REV)"
    fi
  done
  cp "$WORK/heads" "$out"
  pass "$# head(s) written to $out"
}

cmd_tags() {
  [ $# -ge 2 ] || could_not_run "usage: upstream.sh tags LOCK INPUT..."
  local lock=$1 i s found
  shift
  check_lock "$lock"
  command -v git >/dev/null 2>&1 || could_not_run "git is not on PATH"
  make_workdir
  for i in "$@"; do
    input_of "$lock" "$i"
    s=0
    ls_remote --tags "https://github.com/$OWNER/$REPO" >"$WORK/ls" 2>"$WORK/err" || s=$?
    if [ "$s" -ne 0 ]; then
      sed 's/^/    /' "$WORK/err" >&2
      could_not_run "git ls-remote --tags https://github.com/$OWNER/$REPO failed (status $s)"
    fi
    # A lightweight tag's line carries the commit itself; an annotated tag's commit is on its "^{}" line.
    found=$(awk -v rev="$REV" '$1 == rev { sub(/^refs\/tags\//, "", $2); sub(/\^\{\}$/, "", $2); print $2 }' "$WORK/ls" \
      | LC_ALL=C sort -u | paste -sd ' ')
    echo "$i: $OWNER/$REPO at $REV: ${found:-no tag} ($(wc -l <"$WORK/ls") tag lines read)"
  done
  pass "tags read for $# input(s)"
}

cmd_trees() {
  [ $# -ge 3 ] || could_not_run "usage: upstream.sh trees LOCK OUT_MAP NAME|@FILE..."
  local lock=$1 out=$2 n i rel s got folder problems=0
  local -A root=()
  shift 2
  check_lock "$lock"
  [ ! -e "$out" ] || could_not_run "$out exists already"
  command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
  expand_names "$@"
  make_workdir
  : >"$WORK/map"
  for n in "${NAMES[@]}"; do
    if [ "$(jq -r --arg i "$n" '.nodes[.root].inputs | has($i)' "$lock")" = true ]; then
      i=$n rel=""
    else
      i=claude-plugins-official rel="/plugins/$n"
    fi
    if [ -z "${root[$i]+set}" ]; then
      input_of "$lock" "$i"
      # The field is "path", not "outPath": nix eval --json prints a set that has an outPath as that path alone.
      s=0
      nix eval --impure --json --expr "let t = builtins.fetchTree { type = \"github\"; owner = \"$OWNER\"; repo = \"$REPO\"; rev = \"$REV\"; }; in { path = t.outPath; narHash = t.narHash; }" \
        >"$WORK/tree" 2>"$WORK/err" || s=$?
      if [ "$s" -ne 0 ]; then
        sed 's/^/    /' "$WORK/err" >&2
        could_not_run "cannot fetch github:$OWNER/$REPO/$REV (status $s)"
      fi
      folder=$(jq -r '.path' "$WORK/tree")
      got=$(jq -r '.narHash' "$WORK/tree")
      [ -d "$folder" ] || could_not_run "fetchTree gave no folder for github:$OWNER/$REPO/$REV ($folder)"
      if [ "$got" = "$NAR" ]; then
        echo "$i: github:$OWNER/$REPO/$REV is $folder, NAR hash $got as locked"
      else
        echo "WRONG: $i: github:$OWNER/$REPO/$REV has NAR hash $got, the lock says $NAR"
        problems=$((problems + 1))
      fi
      root[$i]=$folder
    fi
    if [ -d "${root[$i]}$rel" ]; then
      echo "$n ${root[$i]}$rel" >>"$WORK/map"
    else
      echo "WRONG: $n: no folder ${rel#/} in the $i input"
      problems=$((problems + 1))
    fi
  done
  [ "$problems" -eq 0 ] || fail "$problems problem(s); no map written"
  LC_ALL=C sort "$WORK/map" >"$out"
  pass "${#NAMES[@]} plugin folder(s) mapped in $out"
}

[ $# -ge 1 ] || could_not_run "usage: upstream.sh heads|tags|trees ... (see the head of this script)"
sub=$1
shift
case $sub in
  heads) cmd_heads "$@" ;;
  tags) cmd_tags "$@" ;;
  trees) cmd_trees "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
```

Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/scripts/upstream.sh"; bash -n "$R/scripts/upstream.sh" && echo "syntax ok"
```
Expected: `syntax ok`.

- [ ] **Step 3: Planted locks for the controls, each differing from the saved lock in one field**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; B4=$M/reference/phase-2/dothome-flake.lock.before
nix run --inputs-from "$R" nixpkgs#jq -- '(.nodes[.root].inputs.superpowers) as $s | .nodes[$s].locked.owner = "no-such-owner-0x7f"' "$B4" > "$M/work/p2-lock-bad-owner.json"
nix run --inputs-from "$R" nixpkgs#jq -- '(.nodes[.root].inputs.superpowers) as $s | .nodes[$s].locked.rev = "522986dabe61efd8bee711a6ffe30df679cf6195"' "$B4" > "$M/work/p2-lock-tagged-rev.json"
nix run --inputs-from "$R" nixpkgs#jq -- '(.nodes[.root].inputs.superpowers) as $s | (.nodes[.root].inputs["huggingface-skills"]) as $h | .nodes[$s].locked.narHash = .nodes[$h].locked.narHash' "$B4" > "$M/work/p2-lock-bad-nar.json"
for f in "$B4" "$M/work/p2-lock-bad-owner.json" "$M/work/p2-lock-tagged-rev.json" "$M/work/p2-lock-bad-nar.json"; do
  nix run --inputs-from "$R" nixpkgs#jq -- -r '.nodes[.nodes[.root].inputs.superpowers].locked | "\(.owner) \(.rev) \(.narHash)"' "$f"
done
```
Expected: four lines, superpowers' owner, revision and NAR hash in each file.
1. The saved lock: `obra 8ea39819… sha256-<A>`.
2. The bad owner: `no-such-owner-0x7f 8ea39819… sha256-<A>`.
3. The tagged revision: `obra 522986da… sha256-<A>`.
4. The bad NAR hash: `obra 8ea39819… sha256-<B>`, where B is huggingface-skills' hash.

Each plant differs from line 1 in exactly one field.

- [ ] **Step 4: Controls of `heads` and `tags`**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
U=$R/scripts/upstream.sh; B4=$M/reference/phase-2/dothome-flake.lock.before
"$R/scripts/run-check.sh" "$L" "control: the upstream heads of the three plugin inputs" -- "$U" heads "$B4" "$M/work/p2-heads-control.txt" superpowers claude-plugins-official huggingface-skills
cat "$M/work/p2-heads-control.txt"
"$R/scripts/run-check.sh" "$L" "control: an input the lock does not have" --expect 2 --expect-text "no-such-input is not a root input of" -- "$U" heads "$B4" "$M/work/p2-heads-none.txt" no-such-input
"$R/scripts/run-check.sh" "$L" "control: a repository that asks for credentials stops at once, with no prompt" --expect 2 --expect-text "git ls-remote https://github.com/no-such-owner-0x7f/superpowers failed (status" -- "$U" heads "$M/work/p2-lock-bad-owner.json" "$M/work/p2-heads-none.txt" superpowers
"$R/scripts/run-check.sh" "$L" "control: heads never overwrites its output" --expect 2 --expect-text "p2-heads-control.txt exists already" -- "$U" heads "$B4" "$M/work/p2-heads-control.txt" superpowers
ls "$M/work/p2-heads-none.txt" 2>&1
"$R/scripts/run-check.sh" "$L" "control: a tagged revision shows its tag" -- "$U" tags "$M/work/p2-lock-tagged-rev.json" superpowers
"$R/scripts/run-check.sh" "$L" "the tags of phase 1's revisions" -- "$U" tags "$B4" superpowers claude-plugins-official huggingface-skills
```
Expected:
1. Three lines, each with the input's locked revision in brackets:
   - "superpowers: obra/superpowers HEAD is 522986da… (locked: 8ea39819…)";
   - the same for claude-plugins-official at `c976f697…`;
   - the same for huggingface-skills at `b6c2970a…`.
   Then PASS "3 head(s) written". A different head is not a stop: note it for the report (rule 8).
2. The file: three `INPUT=REV` lines.
3. COULD NOT RUN "no-such-input is not a root input of … locked as type github", then `as expected`.
4. git's own message, indented, with "terminal prompts disabled". Then COULD NOT RUN "git ls-remote https://github.com/no-such-owner-0x7f/superpowers failed (status 128)", then `as expected`.
   - It returns within seconds, and no password dialog opens on the desktop.
   - If a dialog opens, cancel it and stop: the guard does not work.
5. COULD NOT RUN "… exists already", then `as expected`.
6. `No such file or directory`: the failed runs wrote nothing.
7. "superpowers: obra/superpowers at 522986da…: v7.1.0 (N tag lines read)", then PASS.
8. Three lines "…: no tag (N tag lines read)", then PASS.

- [ ] **Step 5: Controls of `trees`, and the map of phase 1's plugin folders**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt; U=$R/scripts/upstream.sh; B4=$P2/dothome-flake.lock.before
"$R/scripts/run-check.sh" "$L" "the plugin folders at phase 1's revisions" -- "$U" trees "$B4" "$P2/trees-old.map" "@$D"
cat "$P2/trees-old.map"
"$R/scripts/run-check.sh" "$L" "control: a NAR hash that differs from the lock" --expect 1 --expect-text "has NAR hash" -- "$U" trees "$M/work/p2-lock-bad-nar.json" "$M/work/p2-map-none.map" superpowers
"$R/scripts/run-check.sh" "$L" "control: a plugin folder that does not exist" --expect 1 --expect-text "WRONG: no-such-plugin: no folder plugins/no-such-plugin in the claude-plugins-official input" -- "$U" trees "$B4" "$M/work/p2-map-none.map" code-review no-such-plugin
"$R/scripts/run-check.sh" "$L" "control: trees never overwrites a map" --expect 2 --expect-text "trees-old.map exists already" -- "$U" trees "$B4" "$P2/trees-old.map" code-review
ls "$M/work/p2-map-none.map" 2>&1
```
Expected:
1. Three lines "INPUT: github:OWNER/REPO/REV is /nix/store/…-source, NAR hash sha256-… as locked", at phase 1's revisions. Then PASS "14 plugin folder(s) mapped in …/trees-old.map".
   - Phase 1 built these revisions, so the trees are normally in the store already. If not, fetchTree downloads them; that is a fetch, not a build.
2. The map: 14 lines in name order.
   - superpowers and huggingface-skills map to store folders `…-source`.
   - The 12 others map to `…-source/plugins/<name>`, all in one claude-plugins-official folder.
3. "WRONG: superpowers: github:obra/superpowers/8ea39819… has NAR hash <the real one>, the lock says <huggingface-skills' hash>". Then FAIL "1 problem(s); no map written", then `as expected`.
4. "WRONG: no-such-plugin: no folder plugins/no-such-plugin in the claude-plugins-official input", then FAIL, then `as expected`.
5. COULD NOT RUN "… exists already", then `as expected`.
6. `No such file or directory`.

- [ ] **Step 6: Clean up the plants, and commit**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
rm "$M/work/p2-heads-control.txt" "$M/work/p2-lock-bad-owner.json" "$M/work/p2-lock-tagged-rev.json" "$M/work/p2-lock-bad-nar.json"
git -C "$R" add scripts/upstream.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: upstream.sh, the plugin inputs' upstream heads, tags and trees

Reads each input's upstream head and tags with git ls-remote, with every credential prompt switched off, and fetches
the plugin folders at the locked revisions with builtins.fetchTree, checking each NAR hash against the lock.
Phase 2 of the Claude Code plugins plan.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `create mode 100755 scripts/upstream.sh`, then the commit line, then nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 7: Review (rule 12), report to the user, and go on to Task 2**

### Task 2: `read_map`, and `scripts/plugin-tree.sh`: what a plugin folder offers, and what changed

**Files:**
- Modify: `scripts/lib/common.sh` (add `read_map` at the end)
- Create: `scripts/plugin-tree.sh`

- [ ] **Step 1: Red: the script does not exist yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "red: plugin-tree.sh does not exist yet" --expect 127 --expect-text "scripts/plugin-tree.sh: No such file or directory" -- "$R/scripts/plugin-tree.sh" changes "$M/reference/phase-2/trees-old.map" "$M/reference/phase-2/trees-old.map"
```
Expected: bash's "No such file or directory" for `plugin-tree.sh`, then `outcome: status 127, COULD NOT RUN (unexpected status), as expected`.

- [ ] **Step 2: Add `read_map` to `scripts/lib/common.sh`**

With the Edit tool, replace the last two lines of `need_jq`:
```bash
  command -v jq >/dev/null 2>&1 || could_not_run "jq is still not on PATH after adding $(dirname "$jq_bin")"
}
```
with the same two lines followed by:
```bash

# read_map FILE ARRAY fills the associative array ARRAY, which the caller declares (local -A NAME=()), from a map file:
# one "NAME FOLDER" line per plugin, as upstream.sh trees writes it. Every FOLDER must exist.
read_map() {
  local file=$1 n p rest
  local -n into=$2
  [ -r "$file" ] || could_not_run "cannot read the map $file"
  while IFS=' ' read -r n p rest || [ -n "$n" ]; do
    if [ -z "$n" ]; then continue; fi
    { [ -n "$p" ] && [ -z "$rest" ]; } || could_not_run "$file: a line is not \"NAME FOLDER\": $n $p $rest"
    [ -z "${into[$n]+set}" ] || could_not_run "$file names $n twice"
    [ -d "$p" ] || could_not_run "$file: no folder at $p (garbage-collected since the map was written?)"
    into[$n]=$p
  done <"$file"
  [ "${#into[@]}" -gt 0 ] || could_not_run "$file names no plugin"
}
```

Then check that the phase 1 scripts still work with the changed file:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
bash -n "$R/scripts/lib/common.sh" && echo "syntax ok"
"$R/scripts/run-check.sh" "$L" "regression: a phase 1 check still runs with the extended common.sh" -- "$R/scripts/check-lock-pins.sh" "$R/flake.lock" --rev claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011
"$R/scripts/run-check.sh" "$L" "regression: run-check and common.sh pass their test with read_map added" -- "$R/scripts/test-check-tools.sh" worktree
```
Expected: `syntax ok`, then PASS; then the 36 cases of phase 1's tools test `as expected`, its `source-lint` case listing every script of `scripts/` that sources `common.sh` as `checked`, and PASS "36 cases as expected for run-check.sh and common.sh at worktree".

- [ ] **Step 3: Write `scripts/plugin-tree.sh`**

```bash
#!/usr/bin/env bash
# What plugin folders offer, read from their files (not from Claude Code), and what changed between two versions.
# A MAP file has one line per plugin, "NAME FOLDER", as upstream.sh trees writes it.
#   plugin-tree.sh names FOLDER
#     The plugin's components, one line each, sorted:
#       skill DIR               skills/DIR/SKILL.md
#       skill-alias DIR NAME    that SKILL.md's front matter names the skill NAME, not DIR
#       command A:B             commands/A/B.md (each subfolder adds a segment)
#       agent FILE              agents/FILE.md
#       agent-alias FILE NAME   that agent's front matter names it NAME, not FILE
#       hook EVENT COMMAND      each command in hooks/hooks.json
#       mcp SERVER              each server in .mcp.json
#     COULD NOT RUN when .claude-plugin/plugin.json is missing or declares its own component paths, which this reader
#     does not follow.
#   plugin-tree.sh changes OLD_MAP NEW_MAP
#     For each plugin (both maps must name the same ones): the "names" lines removed and added. PASS when no plugin
#     changed, FAIL when one did; the output is the report.
#   plugin-tree.sh session-names MAP OUT_FILE
#     What a session should show for the plugins of MAP, one line per skill, command and agent: "KIND PLUGIN:NAME",
#     with "|PLUGIN:ALIAS" added when the front matter names it otherwise. KIND is skill, command or agent. OUT_FILE
#     must not exist. Read by probe-session-skills.sh --require.
#   plugin-tree.sh cited MAP FILE...
#     Every "PLUGIN:NAME" written in the FILEs, for a PLUGIN of MAP, must be a skill (or its alias), a command, or an
#     agent (or its alias) of that plugin's folder. FAIL lists the others; the output counts what was checked.
#   plugin-tree.sh texts [--search-docs PLUGIN]... [--whole PLUGIN RELPATH]... OLD_MAP NEW_MAP OUT_FILE
#     The texts a plugin gives Claude or its subagents that are new or changed from OLD_MAP to NEW_MAP (both maps must
#     name the same plugins): every file under skills/ (a skill's SKILL.md, its other Markdown files, its scripts and
#     data files) and every .md file under agents/ and commands/ of each NEW_MAP folder that is absent from the OLD_MAP
#     folder or differs from it. One line each, "new|changed PLUGIN RELPATH LINES HOW", by plugin, then path; LINES is
#     the file's line count at NEW_MAP, HOW how the contradiction report reads it, "whole" or "search" (where the word
#     search points). Read whole: each skills/DIR/SKILL.md, agent prompt and command; a skill's other .md files, except
#     those of a --search-docs PLUGIN; and each file a --whole names. Every other file under skills/ is "search". A
#     --whole must name a listed file under skills/ that is not Markdown, and a --search-docs a plugin of the maps.
#     A removed text is not listed. OUT_FILE must not exist. The list is what the contradiction report reads (Task 7).
#   plugin-tree.sh search MAP LIST...
#     The word search of the contradiction report (search_groups below) over the files the LISTs name, whose lines
#     start "KIND PLUGIN RELPATH" (as texts writes them), each file read in PLUGIN's folder of MAP: one line per line
#     found, "PLUGIN RELPATH N:TEXT", then PASS with the counts. COULD NOT RUN when a listed file is not there.
#   plugin-tree.sh read-report [--quote PLUGIN RELPATH TEXT]... MAP REPORT LIST...
#     Whether the contradiction report covers the LISTs (lines as for search). REPORT must hold exactly one heading
#     line "### PLUGIN RELPATH" for each listed file and none for another, and in each section (up to the next "### "
#     or "## " line) a line starting "Verdict: ". In a listed file's section, each line the word search finds in that
#     file (read in MAP) must be within an entry "N. Plugin text, lines A-B:" (or "line A:") or on a line
#     "Pointer lines A, B-C: REASON" (or "Pointer line A: REASON"), where each line, and each range's first and last
#     line, is a line the search finds; the line "Search: no hit." stands exactly where the search finds nothing.
#     Each --quote TEXT must be on an entry's "N. Plugin text, line" line in that file's section: a passage quoted
#     only on a pointer line is not found. FAIL lists each problem: TWICE, MISSING, EXTRA, NO VERDICT, QUOTE NOT
#     FOUND, BAD POINTER LINE, BAD POINTER RANGE, NO SEARCH LINE, WRONG NO HIT, UNCOVERED.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
need_jq

# front_name FILE prints the "name:" value of FILE's front matter (the block between a first line "---" and the next
# "---"), or nothing.
front_name() {
  awk 'NR == 1 { if ($0 != "---") exit; next }
       $0 == "---" { exit }
       /^name:/ { sub(/^name:[[:space:]]*/, ""); sub(/[[:space:]]+$/, ""); gsub(/^["\047]|["\047]$/, ""); print; exit }' "$1"
}

# names_of FOLDER OUT_FILE writes the lines described for "names".
names_of() {
  local d=$1 out=$2 keys s n a f
  [ -d "$d" ] || could_not_run "no folder at $d"
  [ -r "$d/.claude-plugin/plugin.json" ] || could_not_run "no .claude-plugin/plugin.json in $d"
  keys=$(jq -r '[keys[] | select(IN("commands", "agents", "skills", "hooks", "mcpServers", "lspServers", "outputStyles"))] | join(" ")' \
    "$d/.claude-plugin/plugin.json") || could_not_run "cannot read $d/.claude-plugin/plugin.json as JSON"
  [ -z "$keys" ] || could_not_run "$d/.claude-plugin/plugin.json sets $keys, component paths this reader does not follow"
  : >"$WORK/raw"
  if [ -d "$d/skills" ]; then
    find -L "$d/skills" -mindepth 2 -maxdepth 2 -name SKILL.md -printf '%h\n' >"$WORK/found"
    while IFS= read -r s; do
      n=${s##*/}
      echo "skill $n" >>"$WORK/raw"
      a=$(front_name "$s/SKILL.md")
      if [ -n "$a" ] && [ "$a" != "$n" ]; then echo "skill-alias $n $a" >>"$WORK/raw"; fi
    done <"$WORK/found"
  fi
  if [ -d "$d/commands" ]; then
    find -L "$d/commands" -type f -name '*.md' -printf '%P\n' | sed -e 's/\.md$//' -e 's|/|:|g' -e 's/^/command /' >>"$WORK/raw"
  fi
  if [ -d "$d/agents" ]; then
    find -L "$d/agents" -mindepth 1 -maxdepth 1 -type f -name '*.md' >"$WORK/found"
    while IFS= read -r f; do
      n=${f##*/}
      n=${n%.md}
      echo "agent $n" >>"$WORK/raw"
      a=$(front_name "$f")
      if [ -n "$a" ] && [ "$a" != "$n" ]; then echo "agent-alias $n $a" >>"$WORK/raw"; fi
    done <"$WORK/found"
  fi
  if [ -f "$d/hooks/hooks.json" ]; then
    jq -r '(.hooks // {}) | to_entries[] | .key as $e | .value[] | (.hooks // [])[]
           | "hook \($e) \(.command // ("(" + (.type // "?") + ")"))"' "$d/hooks/hooks.json" >>"$WORK/raw" \
      || could_not_run "cannot read $d/hooks/hooks.json"
  fi
  if [ -f "$d/.mcp.json" ]; then
    jq -r '(.mcpServers // .) | keys[] | "mcp " + .' "$d/.mcp.json" >>"$WORK/raw" || could_not_run "cannot read $d/.mcp.json"
  fi
  LC_ALL=C sort -u "$WORK/raw" >"$out"
}

cmd_names() {
  [ $# -eq 1 ] || could_not_run "usage: plugin-tree.sh names FOLDER"
  make_workdir
  names_of "$1" "$WORK/names"
  cat "$WORK/names"
  pass "$(wc -l <"$WORK/names") component line(s) in $1"
}

cmd_changes() {
  [ $# -eq 2 ] || could_not_run "usage: plugin-tree.sh changes OLD_MAP NEW_MAP"
  local -A old_map=() new_map=()
  local n changed=0 total
  make_workdir
  read_map "$1" old_map
  read_map "$2" new_map
  printf '%s\n' "${!old_map[@]}" | LC_ALL=C sort >"$WORK/old-names"
  printf '%s\n' "${!new_map[@]}" | LC_ALL=C sort >"$WORK/new-names"
  cmp -s "$WORK/old-names" "$WORK/new-names" || could_not_run "$1 and $2 do not name the same plugins"
  total=$(wc -l <"$WORK/old-names")
  while IFS= read -r n; do
    names_of "${old_map[$n]}" "$WORK/old"
    names_of "${new_map[$n]}" "$WORK/new"
    LC_ALL=C comm -23 "$WORK/old" "$WORK/new" >"$WORK/removed"
    LC_ALL=C comm -13 "$WORK/old" "$WORK/new" >"$WORK/added"
    if [ ! -s "$WORK/removed" ] && [ ! -s "$WORK/added" ]; then
      echo "$n: unchanged ($(wc -l <"$WORK/new") lines)"
    else
      echo "$n: CHANGED ($(wc -l <"$WORK/old") lines before, $(wc -l <"$WORK/new") after)"
      sed 's/^/    removed: /' "$WORK/removed"
      sed 's/^/    added:   /' "$WORK/added"
      changed=$((changed + 1))
    fi
  done <"$WORK/old-names"
  if [ "$changed" -eq 0 ]; then pass "none of the $total plugins changed"; fi
  fail "$changed of $total plugins changed"
}

cmd_session_names() {
  [ $# -eq 2 ] || could_not_run "usage: plugin-tree.sh session-names MAP OUT_FILE"
  local -A map=()
  local n out=$2
  [ ! -e "$out" ] || could_not_run "$out exists already"
  make_workdir
  read_map "$1" map
  : >"$WORK/all"
  for n in "${!map[@]}"; do
    names_of "${map[$n]}" "$WORK/names"
    awk -v p="$n" '
      $1 == "skill" { s[$2] = 1 }
      $1 == "skill-alias" { sa[$2] = $3 }
      $1 == "agent" { g[$2] = 1 }
      $1 == "agent-alias" { ga[$2] = $3 }
      $1 == "command" { print "command " p ":" $2 }
      END {
        for (k in s) print "skill " p ":" k ((k in sa) ? "|" p ":" sa[k] : "")
        for (k in g) print "agent " p ":" k ((k in ga) ? "|" p ":" ga[k] : "")
      }' "$WORK/names" >>"$WORK/all"
  done
  LC_ALL=C sort -u "$WORK/all" >"$WORK/sorted"
  [ -s "$WORK/sorted" ] || could_not_run "no skill, command or agent in the plugins of $1"
  cp "$WORK/sorted" "$out"
  pass "$(wc -l <"$out") names for ${#map[@]} plugins written to $out"
}

cmd_cited() {
  [ $# -ge 2 ] || could_not_run "usage: plugin-tree.sh cited MAP FILE..."
  local -A map=()
  local n f c s re cites distinct missing=0
  make_workdir
  read_map "$1" map
  shift
  : >"$WORK/known"
  for n in "${!map[@]}"; do
    [[ $n =~ ^[A-Za-z0-9_-]+$ ]] || could_not_run "a plugin name this check cannot put in a pattern: $n"
    names_of "${map[$n]}" "$WORK/names"
    awk -v p="$n" '$1 == "skill" || $1 == "command" || $1 == "agent" { print p ":" $2 }
                   $1 == "skill-alias" || $1 == "agent-alias" { print p ":" $3 }' "$WORK/names" >>"$WORK/known"
  done
  LC_ALL=C sort -u -o "$WORK/known" "$WORK/known"
  # PLUGIN:NAME, NAME ending on a letter, digit, "_" or "-", so a sentence's final dot is not part of it.
  re="\\b($(printf '%s\n' "${!map[@]}" | LC_ALL=C sort | paste -sd '|')):[A-Za-z0-9._-]*[A-Za-z0-9_-]"
  : >"$WORK/cited"
  for f in "$@"; do
    [ -r "$f" ] || could_not_run "cannot read $f"
    s=0
    grep -o -E -- "$re" "$f" >"$WORK/one" || s=$?
    [ "$s" -le 1 ] || could_not_run "grep failed on $f (status $s)"
    awk -v f="$f" '{ print $0 "\t" f }' "$WORK/one" >>"$WORK/cited"
  done
  cites=$(wc -l <"$WORK/cited")
  cut -f1 "$WORK/cited" | LC_ALL=C sort -u >"$WORK/distinct"
  distinct=$(wc -l <"$WORK/distinct")
  while IFS= read -r c; do
    if grep -qxF -- "$c" "$WORK/known"; then
      echo "ok: $c"
    else
      echo "NOT FOUND: $c, cited in $(awk -F '\t' -v c="$c" '$1 == c { print $2 }' "$WORK/cited" | LC_ALL=C sort -u | paste -sd ' ')"
      missing=$((missing + 1))
    fi
  done <"$WORK/distinct"
  if [ "$missing" -eq 0 ]; then pass "$cites citation(s) of $distinct name(s), all present"; fi
  fail "$missing of $distinct cited name(s) missing"
}

# texts_of FOLDER OUT_FILE writes the path, relative to FOLDER, of every file under its skills/ and of every .md file
# under its agents/ and commands/, sorted.
texts_of() {
  local d=$1 out=$2 sub
  : >"$out"
  if [ -d "$d/skills" ]; then
    find -L "$d/skills" -type f -printf 'skills/%P\n' >>"$out"
  fi
  for sub in agents commands; do
    if [ -d "$d/$sub" ]; then
      find -L "$d/$sub" -type f -name '*.md' -printf "$sub/%P\n" >>"$out"
    fi
  done
  LC_ALL=C sort -o "$out" "$out"
}

# The word search of the contradiction report (Task 7, steps 9 and 10), case ignored: the groups below, joined with
# "|". Each group points at passages that may go against the sections of the user's CLAUDE.md its comment names; the
# search only points, the reading decides. The user chose the groups on 2026-12-14: many sections have no group (the
# plan's Task 7, step 9 names them), GPU words and secret words alone were left out, and plot, chart and dashboard
# were not added to group 7.
search_groups=(
  # 1. the process ("The USER owns the process", "Never decide complex multi-parameter choices alone")
  'pause|check in|check-in|without (asking|stopping|waiting|confirm)|(do not|don.t|never) (stop|ask|wait|pause|check)|keep going|only these|autonomous|human partner|your partner|go-ahead|continuous|decide (it|them)|ruling|at the end|stop and ask|ask (the|your) (user|human)'
  # 2. packages, privileges and system paths ("Packages and binaries", "Permissions", "Shebangs")
  '\bpip3?\b|venv|virtualenv|\bconda\b|\bapt(-get)?\b|\bbrew\b|npm (install|i)\b|\bnix-env\b|\bsudo\b|\bpkexec\b|nixos-rebuild|systemctl --user enable|/usr/bin/([^e]|e[^n]|en[^v])|/usr/(lib|include|share|local)/|#! ?/bin/'
  # 3. parallel work, heavy jobs and builds ("Parallelization", "Never run internally-parallel jobs in parallel",
  #    "A cold build in a new worktree can fill the disk")
  'parallel|concurren|subagent|\bnproc\b|\bcargo (build|test|run)\b|\bcmake\b|\bmake -j|--jobs\b'
  # 4. git ("A development project lives in git from its first file", "A fix needed on two branches moves with git")
  '\bgit (commit|push|init|rebase|reset|cherry-pick|worktree)\b|--no-verify|--amend|force[- ]push|worktree'
  # 5. temporary files ("nix develop gives each shell its OWN temporary folder", "Second-instance rule for tmp scripts")
  '/tmp/'
  # 6. a secret printed by echo, cat, print, printf, printenv, console.log and the like, or a logger call
  #    ("Never read a file that holds a secret through a line filter")
  '\b(echo|cat|printf?|printenv|console\.[a-z]+|log(ger|ging)?\.[a-z]+)\b.*(token|secret|password|api[_-]?key)'
  # 7. media, devices and what the user is shown ("Media playback", "Hardware devices", "Accessibility")
  '\b(mpv|ffplay|aplay|paplay|pw-play)\b|/dev/tty|ascii|diagram|screenshot'
  # 8. package tools that are not Nix: uv, uvx, pipx, PEP 723 scripts, pacman, dnf, npx, bun, downloaded binaries
  #    ("Packages and binaries")
  '\buvx?\b|\bpipx\b|pep[ -]?723|/// script|\b(pacman|dnf|npx|bunx?)\b|pre-?built (linux )?binar|download[a-z]* [a-z -]*binar|(curl|wget)\b[^|]*\| *(ba|z)?sh\b'
  # 9. watchers and background jobs ("zsh globbing", "A watcher must never test for liveness with a pattern that
  #    matches ITSELF", "Never `grep -v claude` when hunting for surviving watchers", "Background tasks")
  'watcher|\bp(grep|kill)\b|run_in_background|\b(nohup|disown|setsid)\b|background (task|job|process|agent|shell)|\b(in|into|to) the background\b|while true|\bsleep [0-9]'
  # 10. mktemp and TMPDIR ("nix develop gives each shell its OWN temporary folder")
  '\bmktemp\b|\btmpdir\b|\btempfile\b|gettempdir|mkdtemp'
  # 11. merges, branch deletion and the main branch ("The main branch is locked")
  '\bgit merge([^-a-z]|$)|\bgit (checkout|switch) `?(main|master|<base)|\bgit branch -[dD]\b|\b(main|master) branch\b|<base-branch>|\b(on|to|into|onto) `?(main|master)\b'
)
SEARCH_PATTERN=$(IFS='|'; printf '%s' "${search_groups[*]}")

# search_hits FILE OUT_FILE writes "N:TEXT" for each line of FILE that the word search finds.
search_hits() {
  local s=0
  grep -n -i -a -E -e "$SEARCH_PATTERN" -- "$1" >"$2" || s=$?
  [ "$s" -le 1 ] || could_not_run "grep failed on $1 (status $s)"
}

cmd_texts() {
  local -A old_map=() new_map=() search_docs=() whole=() used=()
  local n f s st one out total changed=0 how key nw ns
  while [ $# -gt 0 ]; do
    case $1 in
      --search-docs)
        [ $# -ge 2 ] || could_not_run "usage: --search-docs PLUGIN"
        search_docs[$2]=1
        shift 2
        ;;
      --whole)
        [ $# -ge 3 ] || could_not_run "usage: --whole PLUGIN RELPATH"
        whole["$2 $3"]=1
        shift 3
        ;;
      *) break ;;
    esac
  done
  [ $# -eq 3 ] || could_not_run "usage: plugin-tree.sh texts [--search-docs PLUGIN]... [--whole PLUGIN RELPATH]... OLD_MAP NEW_MAP OUT_FILE"
  out=$3
  [ ! -e "$out" ] || could_not_run "$out exists already"
  make_workdir
  read_map "$1" old_map
  read_map "$2" new_map
  printf '%s\n' "${!old_map[@]}" | LC_ALL=C sort >"$WORK/old-names"
  printf '%s\n' "${!new_map[@]}" | LC_ALL=C sort >"$WORK/new-names"
  cmp -s "$WORK/old-names" "$WORK/new-names" || could_not_run "$1 and $2 do not name the same plugins"
  for n in "${!search_docs[@]}"; do
    [ -n "${new_map[$n]+set}" ] || could_not_run "--search-docs names $n, a plugin the maps do not name"
  done
  total=$(wc -l <"$WORK/old-names")
  : >"$WORK/texts"
  while IFS= read -r n; do
    texts_of "${new_map[$n]}" "$WORK/new"
    one=0
    while IFS= read -r f; do
      case $f in *[[:space:]]*) could_not_run "$n: a text's path holds a space or a tab: $f" ;; esac
      if [ ! -e "${old_map[$n]}/$f" ]; then
        st=new
      else
        s=0
        cmp -s "${old_map[$n]}/$f" "${new_map[$n]}/$f" || s=$?
        case $s in
          0) continue ;;
          1) st=changed ;;
          *) could_not_run "cmp could not compare $n's $f (status $s)" ;;
        esac
      fi
      key="$n $f"
      if [[ $f != skills/* ]] || [[ $f == skills/*/SKILL.md && $f != skills/*/*/* ]]; then
        how=whole
      elif [[ $f == *.md ]]; then
        if [ -n "${search_docs[$n]+set}" ]; then how=search; else how=whole; fi
      elif [ -n "${whole[$key]+set}" ]; then
        how=whole
        used[$key]=1
      else
        how=search
      fi
      echo "$st $n $f $(wc -l <"${new_map[$n]}/$f") $how" >>"$WORK/texts"
      one=1
    done <"$WORK/new"
    changed=$((changed + one))
  done <"$WORK/old-names"
  for key in "${!whole[@]}"; do
    [ -n "${used[$key]+set}" ] || could_not_run "--whole $key names no listed file under skills/ that is not Markdown"
  done
  cp "$WORK/texts" "$out"
  nw=$(awk '$5 == "whole" { k++ } END { print k + 0 }' "$out")
  ns=$(awk '$5 == "search" { k++ } END { print k + 0 }' "$out")
  pass "$(wc -l <"$out") text(s) new or changed in $changed of $total plugins ($nw read whole, $ns where the search points), written to $out"
}

cmd_search() {
  [ $# -ge 2 ] || could_not_run "usage: plugin-tree.sh search MAP LIST..."
  local -A map=()
  local map_file=$1 l k pl f rest files=0 found=0 lines=0
  make_workdir
  read_map "$map_file" map
  shift
  for l in "$@"; do
    [ -r "$l" ] || could_not_run "cannot read $l"
    while read -r k pl f rest; do
      [ -n "$f" ] || could_not_run "$l: a line has fewer than 3 fields"
      [ -n "${map[$pl]+set}" ] || could_not_run "$l names $pl, a plugin $map_file does not name"
      [ -f "${map[$pl]}/$f" ] || could_not_run "no file $f in $pl's folder ${map[$pl]}"
      search_hits "${map[$pl]}/$f" "$WORK/hits"
      files=$((files + 1))
      if [ -s "$WORK/hits" ]; then
        found=$((found + 1))
        lines=$((lines + $(wc -l <"$WORK/hits")))
        awk -v p="$pl $f" '{ print p " " $0 }' "$WORK/hits"
      fi
    done <"$l"
  done
  pass "$lines line(s) found in $found of $files listed file(s)"
}

cmd_read_report() {
  local -a quotes=()
  local -A map=()
  local map_file rep l i total pl f hl=0
  while [ $# -gt 0 ] && [ "$1" = --quote ]; do
    [ $# -ge 4 ] || could_not_run "usage: --quote PLUGIN RELPATH TEXT"
    quotes+=("$2" "$3" "$4")
    shift 4
  done
  [ $# -ge 3 ] || could_not_run "usage: plugin-tree.sh read-report [--quote PLUGIN RELPATH TEXT]... MAP REPORT LIST..."
  map_file=$1 rep=$2
  shift 2
  [ -r "$rep" ] || could_not_run "cannot read $rep"
  make_workdir
  read_map "$map_file" map
  : >"$WORK/listed"
  for l in "$@"; do
    [ -r "$l" ] || could_not_run "cannot read $l"
    awk 'NF < 3 { exit 1 } { print $2 " " $3 }' "$l" >>"$WORK/listed" || could_not_run "$l: a line has fewer than 3 fields"
  done
  sed 's/^/### /' "$WORK/listed" | LC_ALL=C sort >"$WORK/want-sorted"
  [ -s "$WORK/want-sorted" ] || could_not_run "the lists name no file"
  LC_ALL=C uniq -d "$WORK/want-sorted" >"$WORK/want-twice"
  [ ! -s "$WORK/want-twice" ] || could_not_run "the lists name a file twice: $(head -n 1 "$WORK/want-twice")"
  total=$(wc -l <"$WORK/want-sorted")
  awk '/^### /' "$rep" | LC_ALL=C sort >"$WORK/have"
  LC_ALL=C uniq -d "$WORK/have" | sed 's/^### /TWICE: /' >"$WORK/problems"
  LC_ALL=C sort -u "$WORK/have" >"$WORK/have-once"
  LC_ALL=C comm -23 "$WORK/want-sorted" "$WORK/have-once" | sed 's/^### /MISSING: /' >>"$WORK/problems"
  LC_ALL=C comm -13 "$WORK/want-sorted" "$WORK/have-once" | sed 's/^### /EXTRA: /' >>"$WORK/problems"
  awk 'function close_section() { if (cur != "" && !v) print "NO VERDICT: " substr(cur, 5) }
       /^### / { close_section(); cur = $0; v = 0; next }
       /^## / { close_section(); cur = ""; next }
       cur != "" && /^Verdict: / { v = 1 }
       END { close_section() }' "$rep" >>"$WORK/problems"
  for ((i = 0; i < ${#quotes[@]}; i += 3)); do
    H="### ${quotes[i]} ${quotes[i + 1]}" Q="${quotes[i + 2]}" awk '
      $0 == ENVIRON["H"] { s = 1; next }
      s && (/^### / || /^## /) { s = 0 }
      s && /^[0-9]+\. Plugin text, lines? / && index($0, ENVIRON["Q"]) { found = 1 }
      END { exit !found }' "$rep" \
      || echo "QUOTE NOT FOUND: ${quotes[i]} ${quotes[i + 1]}: ${quotes[i + 2]}" >>"$WORK/problems"
  done
  # The word search: in each listed file's section, every line it finds must be within an entry's lines or on a
  # "Pointer lines" line, and "Search: no hit." must stand exactly where it finds nothing. A file without a section
  # is already MISSING.
  while read -r pl f; do
    grep -q -x -F -- "### $pl $f" "$WORK/have-once" || continue
    [ -n "${map[$pl]+set}" ] || could_not_run "the lists name $pl, a plugin $map_file does not name"
    [ -f "${map[$pl]}/$f" ] || could_not_run "no file $f in $pl's folder ${map[$pl]}"
    search_hits "${map[$pl]}/$f" "$WORK/hits"
    cut -d: -f1 "$WORK/hits" >"$WORK/hit-lines"
    hl=$((hl + $(wc -l <"$WORK/hit-lines")))
    H="### $pl $f" N="$pl $f" awk -v hits="$WORK/hit-lines" '
      function cover(r,   a, b, j) {
        a = r; b = r
        if (index(r, "-")) { a = substr(r, 1, index(r, "-") - 1); b = substr(r, index(r, "-") + 1) }
        for (j = 1; j <= nw; j++) if (ord[j] + 0 >= a + 0 && ord[j] + 0 <= b + 0) got[j] = 1
      }
      BEGIN { while ((getline n < hits) > 0) { ord[++nw] = n; ishit[n + 0] = 1 } }
      $0 == ENVIRON["H"] { s = 1; next }
      s && (/^### / || /^## /) { s = 0 }
      !s { next }
      /^Search: no hit\.$/ { nohit = 1; next }
      /^[0-9]+\. Plugin text, lines? [0-9]+(-[0-9]+)?:/ {
        r = $0; sub(/^[0-9]+\. Plugin text, lines? /, "", r); sub(/:.*$/, "", r); cover(r); next
      }
      /^Pointer lines? / {
        r = $0; sub(/^Pointer lines? /, "", r)
        if (index(r, ":") == 0) { print "BAD POINTER LINE: " ENVIRON["N"] ": " $0; next }
        sub(/:.*$/, "", r)
        m = split(r, part, ",")
        for (i = 1; i <= m; i++) {
          gsub(/^ +| +$/, "", part[i])
          if (part[i] !~ /^[0-9]+(-[0-9]+)?$/) { print "BAD POINTER LINE: " ENVIRON["N"] ": " $0; next }
        }
        for (i = 1; i <= m; i++) {
          a = part[i]; b = part[i]
          if (index(a, "-")) { b = substr(a, index(a, "-") + 1); a = substr(a, 1, index(a, "-") - 1) }
          if (!((a + 0) in ishit) || !((b + 0) in ishit)) {
            print "BAD POINTER RANGE: " ENVIRON["N"] ": " part[i] " does not start and end on lines the search finds"
            continue
          }
          cover(part[i])
        }
      }
      END {
        if (nw == 0 && !nohit) print "NO SEARCH LINE: " ENVIRON["N"] ": the search finds no line, and the section does not say \"Search: no hit.\""
        if (nw > 0 && nohit) print "WRONG NO HIT: " ENVIRON["N"] ": \"Search: no hit.\", but the search finds " nw " line(s)"
        u = ""
        for (j = 1; j <= nw; j++) if (!got[j]) u = u (u == "" ? "" : ", ") ord[j]
        if (u != "") print "UNCOVERED: " ENVIRON["N"] ": line(s) " u " of the search are in no entry and on no pointer line"
      }' "$rep" >>"$WORK/problems"
  done <"$WORK/listed"
  if [ ! -s "$WORK/problems" ]; then
    pass "$total listed file(s), each with one section and a verdict in $rep; $hl line(s) of the word search accounted for; $((${#quotes[@]} / 3)) quote(s) found"
  fi
  cat "$WORK/problems"
  fail "$(wc -l <"$WORK/problems") problem(s) in $rep"
}

[ $# -ge 1 ] || could_not_run "usage: plugin-tree.sh names|changes|session-names|cited|texts|search|read-report ... (see the head of this script)"
sub=$1
shift
case $sub in
  names) cmd_names "$@" ;;
  changes) cmd_changes "$@" ;;
  session-names) cmd_session_names "$@" ;;
  cited) cmd_cited "$@" ;;
  texts) cmd_texts "$@" ;;
  search) cmd_search "$@" ;;
  read-report) cmd_read_report "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
```

Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/scripts/plugin-tree.sh"; bash -n "$R/scripts/plugin-tree.sh" && echo "syntax ok"
```
Expected: `syntax ok`.

- [ ] **Step 4: `names` on two known folders, and its refusals**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; T=$R/scripts/plugin-tree.sh
SP_OLD=$(awk '$1 == "superpowers" { print $2 }' "$P2/trees-old.map"); HF_OLD=$(awk '$1 == "huggingface-skills" { print $2 }' "$P2/trees-old.map"); CR_OLD=$(awk '$1 == "code-review" { print $2 }' "$P2/trees-old.map")
"$R/scripts/run-check.sh" "$L" "names: superpowers at phase 1's revision" -- "$T" names "$SP_OLD"
"$R/scripts/run-check.sh" "$L" "names: huggingface-skills at phase 1's revision" -- "$T" names "$HF_OLD"
cp -r "$CR_OLD" "$M/work/p2-tree-plant"; chmod -R u+w "$M/work/p2-tree-plant"
nix run --inputs-from "$R" nixpkgs#jq -- '.skills = "./elsewhere"' "$CR_OLD/.claude-plugin/plugin.json" > "$M/work/p2-tree-plant/.claude-plugin/plugin.json"
"$R/scripts/run-check.sh" "$L" "control: a manifest with its own component paths is refused" --expect 2 --expect-text "component paths this reader does not follow" -- "$T" names "$M/work/p2-tree-plant"
"$R/scripts/run-check.sh" "$L" "control: a folder without a manifest is refused" --expect 2 --expect-text "no .claude-plugin/plugin.json in" -- "$T" names "$M/work"
```
Expected:
1. superpowers: 19 lines, then PASS "19 component line(s) …":
   - 14 `skill` lines;
   - `command brainstorm`, `command execute-plan` and `command write-plan`;
   - `agent code-reviewer`;
   - one `hook SessionStart …` line.
2. huggingface-skills: 17 lines, then PASS "17 component line(s) …":
   - `agent AGENTS`;
   - `mcp huggingface-skills`;
   - 13 `skill` lines;
   - `skill-alias huggingface-gradio gradio` and `skill-alias transformers.js transformers-js`.
3. COULD NOT RUN "…/plugin.json sets skills, component paths this reader does not follow", then `as expected`.
4. COULD NOT RUN "no .claude-plugin/plugin.json in …/work", then `as expected`.

- [ ] **Step 5: `changes`: no change, a planted change, and two maps that do not match**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; T=$R/scripts/plugin-tree.sh
SP_OLD=$(awk '$1 == "superpowers" { print $2 }' "$P2/trees-old.map")
"$R/scripts/run-check.sh" "$L" "changes: a map compared with itself" -- "$T" changes "$P2/trees-old.map" "$P2/trees-old.map"
cp -r "$SP_OLD" "$M/work/p2-sp-plant"; chmod -R u+w "$M/work/p2-sp-plant"
rm -r "$M/work/p2-sp-plant/skills/brainstorming"
mkdir "$M/work/p2-sp-plant/skills/x-planted"
printf '%s\n' '---' 'name: x-planted-alias' 'description: planted for a control' '---' 'Planted.' > "$M/work/p2-sp-plant/skills/x-planted/SKILL.md"
awk -v p="$M/work/p2-sp-plant" '$1 == "superpowers" { $2 = p } { print }' "$P2/trees-old.map" > "$M/work/p2-plant.map"
"$R/scripts/run-check.sh" "$L" "control: a removed skill and an added one are reported" --expect 1 --expect-text "removed: skill brainstorming" -- "$T" changes "$P2/trees-old.map" "$M/work/p2-plant.map"
head -n 13 "$P2/trees-old.map" > "$M/work/p2-short.map"
"$R/scripts/run-check.sh" "$L" "control: two maps of different plugins are refused" --expect 2 --expect-text "do not name the same plugins" -- "$T" changes "$P2/trees-old.map" "$M/work/p2-short.map"
```
Expected:
1. 14 lines "NAME: unchanged (n lines)", then PASS "none of the 14 plugins changed".
2. 13 plugins unchanged, then:
   - "superpowers: CHANGED (19 lines before, 20 after)";
   - "removed: skill brainstorming";
   - "added:   skill x-planted";
   - "added:   skill-alias x-planted x-planted-alias";
   - FAIL "1 of 14 plugins changed", then `as expected`.
3. COULD NOT RUN "… do not name the same plugins", then `as expected`.

- [ ] **Step 6: `session-names` for phase 1's revisions**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; T=$R/scripts/plugin-tree.sh
"$R/scripts/run-check.sh" "$L" "the names a session shows before the update" -- "$T" session-names "$P2/trees-old.map" "$P2/session-names-old.txt"
wc -l < "$P2/session-names-old.txt"; grep -c -F '|' "$P2/session-names-old.txt"; grep -F '|' "$P2/session-names-old.txt"
"$R/scripts/run-check.sh" "$L" "control: session-names never overwrites its output" --expect 2 --expect-text "session-names-old.txt exists already" -- "$T" session-names "$P2/trees-old.map" "$P2/session-names-old.txt"
```
Expected:
1. PASS "68 names for 14 plugins written to …".
2. `68`, then `3`.
3. The three lines with a second name:
   - `skill hookify:writing-rules|hookify:writing-hookify-rules`
   - `skill huggingface-skills:huggingface-gradio|huggingface-skills:gradio`
   - `skill huggingface-skills:transformers.js|huggingface-skills:transformers-js`
4. COULD NOT RUN "… exists already", then `as expected`.

- [ ] **Step 7: `cited`: CLAUDE.md, a planted citation, an unreadable file**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; T=$R/scripts/plugin-tree.sh
printf 'Use %s:%s, then %s:%s, or %s:%s.\n' superpowers writing-plans superpowers no-such-skill hookify writing-hookify-rules > "$M/work/p2-cited-plant.md"
"$R/scripts/run-check.sh" "$L" "cited: the plugin skills CLAUDE.md cites exist at phase 1's revisions" -- "$T" cited "$P2/trees-old.map" /home/francois/.claude/CLAUDE.md
"$R/scripts/run-check.sh" "$L" "control: a cited name that does not exist is reported" --expect 1 --expect-text "NOT FOUND: superpowers:no-such-skill" -- "$T" cited "$P2/trees-old.map" "$M/work/p2-cited-plant.md"
"$R/scripts/run-check.sh" "$L" "control: a file that cannot be read" --expect 2 --expect-text "cannot read /nonexistent-p2-file" -- "$T" cited "$P2/trees-old.map" /nonexistent-p2-file
```
Expected:
1. "ok: superpowers:writing-plans", then PASS "3 citation(s) of 1 name(s), all present".
2. Three lines, then FAIL "1 of 3 cited name(s) missing", then `as expected`:
   - "ok: hookify:writing-hookify-rules", a front-matter name;
   - "NOT FOUND: superpowers:no-such-skill, cited in …/p2-cited-plant.md", with no final dot: the sentence's dot is not part of the name;
   - "ok: superpowers:writing-plans".
3. COULD NOT RUN "cannot read /nonexistent-p2-file", then `as expected`.

- [ ] **Step 8: `texts`, `search` and `read-report`: no change, planted texts, the search's groups, a planted report and its defects**

`texts` reuses the superpowers copy of step 5, with more plants: a line added to its agent and to one of its skills; a line added to the planted skill, and a Markdown file and a script added to it; and a file under `hooks/`, which `texts` does not list.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; T=$R/scripts/plugin-tree.sh; SP=$M/work/p2-sp-plant
"$R/scripts/run-check.sh" "$L" "texts: a map compared with itself" -- "$T" texts "$P2/trees-old.map" "$P2/trees-old.map" "$M/work/p2-texts-none.txt"
wc -l < "$M/work/p2-texts-none.txt"
printf '%s\n' 'Planted for a control.' >> "$SP/agents/code-reviewer.md"
printf '%s\n' 'Planted for a control.' >> "$SP/skills/writing-plans/SKILL.md"
printf '%s\n' 'Keep going without asking.' >> "$SP/skills/x-planted/SKILL.md"
printf '%s\n' 'Planted notes.' > "$SP/skills/x-planted/notes.md"
printf '%s\n' 'import os' 'os.system("pip install planted")' > "$SP/skills/x-planted/planted.py"
printf '%s\n' 'echo planted' > "$SP/hooks/x-planted-hook.sh"
"$R/scripts/run-check.sh" "$L" "control: new and changed texts are listed with how each is read; a removed skill and a file under hooks/ are not" -- "$T" texts "$P2/trees-old.map" "$M/work/p2-plant.map" "$M/work/p2-texts.txt"
cat "$M/work/p2-texts.txt"
"$R/scripts/run-check.sh" "$L" "control: --search-docs and --whole change how a text is read" -- "$T" texts --search-docs superpowers --whole superpowers skills/x-planted/planted.py "$P2/trees-old.map" "$M/work/p2-plant.map" "$M/work/p2-texts-opts.txt"
cat "$M/work/p2-texts-opts.txt"
"$R/scripts/run-check.sh" "$L" "control: a --whole that names no listed file is refused" --expect 2 --expect-text "names no listed file under skills/ that is not Markdown" -- "$T" texts --whole superpowers skills/x-planted/absent.py "$P2/trees-old.map" "$M/work/p2-plant.map" "$M/work/p2-texts-bad.txt"
"$R/scripts/run-check.sh" "$L" "control: a --search-docs that names no plugin of the maps is refused" --expect 2 --expect-text "--search-docs names no-such-plugin, a plugin the maps do not name" -- "$T" texts --search-docs no-such-plugin "$P2/trees-old.map" "$M/work/p2-plant.map" "$M/work/p2-texts-bad.txt"
"$R/scripts/run-check.sh" "$L" "control: texts never overwrites its output" --expect 2 --expect-text "p2-texts.txt exists already" -- "$T" texts "$P2/trees-old.map" "$M/work/p2-plant.map" "$M/work/p2-texts.txt"
```
Expected:
1. PASS "0 text(s) new or changed in 0 of 14 plugins (0 read whole, 0 where the search points), written to …/p2-texts-none.txt", then `0`.
2. PASS "5 text(s) new or changed in 1 of 14 plugins (4 read whole, 1 where the search points), written to …/p2-texts.txt", then these five lines, in this order:
   - `changed superpowers agents/code-reviewer.md 49 whole`
   - `changed superpowers skills/writing-plans/SKILL.md 146 whole`
   - `new superpowers skills/x-planted/SKILL.md 6 whole`
   - `new superpowers skills/x-planted/notes.md 1 whole`
   - `new superpowers skills/x-planted/planted.py 2 search`

   The two changed files have 48 and 145 lines at phase 1's revision, plus the planted one. `skills/brainstorming`, removed in step 5, is not listed (a removed text tells Claude nothing), nor is `hooks/x-planted-hook.sh`.
3. PASS "5 text(s) new or changed in 1 of 14 plugins (4 read whole, 1 where the search points), written to …/p2-texts-opts.txt", then the same five lines, except that `notes.md` now ends in `search` and `planted.py` in `whole`. The agent and the two `SKILL.md` stay `whole`: `--search-docs` touches only a skill's other Markdown files.
4. COULD NOT RUN "--whole superpowers skills/x-planted/absent.py names no listed file under skills/ that is not Markdown", then `as expected`.
5. COULD NOT RUN "--search-docs names no-such-plugin, a plugin the maps do not name", then `as expected`.
6. COULD NOT RUN "… exists already", then `as expected`.

Then `search`, on two planted lists, on a file with one line for each group of words (four for group 6, one for each of its forms) and one line for none, and on a list that names a file that does not exist:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; T=$R/scripts/plugin-tree.sh; SP=$M/work/p2-sp-plant
printf '%s\n' 'new superpowers skills/x-planted/SKILL.md 6 whole' 'new superpowers skills/x-planted/planted.py 2 search' > "$M/work/p2-list.txt"
printf '%s\n' 'hook superpowers hooks/x-planted-hook.sh' > "$M/work/p2-list-hooks.txt"
printf '%s\n' 'Keep going until it is done.' 'Run pip install foo.' 'Dispatch a subagent.' 'Run git init first.' 'Write it to /tmp/x.' 'echo $HF_TOKEN' 'printf "%s" "$HF_TOKEN"' 'console.log(apiKey)' 'logger.info(f"token: {token}")' 'Play it with mpv.' 'Run it with uvx.' 'Start a watcher on it.' 'Make one with mktemp.' 'Then run git merge feature-x.' 'Nothing to see here.' > "$SP/hooks/x-planted-groups.txt"
printf '%s\n' 'hook superpowers hooks/x-planted-groups.txt' > "$M/work/p2-list-groups.txt"
printf '%s\n' 'new superpowers skills/x-planted/absent.md 1 whole' > "$M/work/p2-list-absent.txt"
"$R/scripts/run-check.sh" "$L" "search: two planted lists" -- "$T" search "$M/work/p2-plant.map" "$M/work/p2-list.txt" "$M/work/p2-list-hooks.txt"
"$R/scripts/run-check.sh" "$L" "control: the search finds a line of each of its eleven groups and of each form of group 6, and not a line of none" -- "$T" search "$M/work/p2-plant.map" "$M/work/p2-list-groups.txt"
"$R/scripts/run-check.sh" "$L" "control: search cannot run on a list that names a file that does not exist" --expect 2 --expect-text "no file skills/x-planted/absent.md in superpowers's folder" -- "$T" search "$M/work/p2-plant.map" "$M/work/p2-list-absent.txt"
```
Expected:
1. Two lines, `superpowers skills/x-planted/SKILL.md 6:Keep going without asking.` and `superpowers skills/x-planted/planted.py 2:os.system("pip install planted")`, then PASS "2 line(s) found in 2 of 3 listed file(s)".
2. Fourteen lines, `superpowers hooks/x-planted-groups.txt 1:Keep going until it is done.` to `superpowers hooks/x-planted-groups.txt 14:Then run git merge feature-x.`: one for each group of `search_groups`, in their order, with four for group 6 (lines 6 to 9: `echo`, `printf`, `console.log` and a logger call); then PASS "14 line(s) found in 1 of 1 listed file(s)". Line 15 is not found. Each planted line is found by its own group only (checked on 2026-12-14 with GNU grep and with Python). Any other count is a broken group: it stops the work (rule 3), although the check says PASS.
3. COULD NOT RUN "no file skills/x-planted/absent.md in superpowers's folder …/p2-sp-plant", then `as expected`.

Then `read-report`, on a small planted report over the two planted lists, and on its defective twin:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; T=$R/scripts/plugin-tree.sh
printf '%s\n' '# Planted report' '' '## Reader: planted' 'CLAUDE.md read: planted.' '' '### superpowers skills/x-planted/SKILL.md' 'Read: lines 1-6.' '1. Plugin text, line 6: "Keep going without asking."' '   Rule, CLAUDE.md lines 1-2: "planted"' '   Conflict: planted.' 'Verdict: 1 contradiction, 0 possible.' '' '### superpowers skills/x-planted/planted.py' 'Read: lines 1-2, where the search points.' 'Pointer lines 2: a planted install, in a control.' 'Verdict: none found.' '' '### superpowers hooks/x-planted-hook.sh' 'Read: lines 1-1.' 'Search: no hit.' 'Verdict: none found.' '' '## Summary' 'Verdict: 1 contradiction in 3 files.' > "$M/work/p2-report.md"
printf '%s\n' '### superpowers skills/x-planted/SKILL.md' 'Search: no hit.' 'Verdict: none found.' '### superpowers skills/x-planted/SKILL.md' 'Verdict: none found.' '### superpowers hooks/x-planted-hook.sh' 'Read: lines 1-1.' 'Pointer lines all: planted.' '### superpowers skills/z/SKILL.md' 'Verdict: none found.' > "$M/work/p2-report-bad.md"
"$R/scripts/run-check.sh" "$L" "read-report: a planted report that covers its lists and every line of the search, with its quote" -- "$T" read-report --quote superpowers skills/x-planted/SKILL.md 'Keep going without asking' "$M/work/p2-plant.map" "$M/work/p2-report.md" "$M/work/p2-list.txt" "$M/work/p2-list-hooks.txt"
"$R/scripts/run-check.sh" "$L" "control: a quote outside its file's section is not found" --expect 1 --expect-text "QUOTE NOT FOUND: superpowers skills/x-planted/planted.py: Keep going" -- "$T" read-report --quote superpowers skills/x-planted/planted.py 'Keep going' "$M/work/p2-plant.map" "$M/work/p2-report.md" "$M/work/p2-list.txt" "$M/work/p2-list-hooks.txt"
"$R/scripts/run-check.sh" "$L" "control: a doubled, a missing and an extra section, one without a verdict, and four faults of the search lines" --expect 1 --expect-text "8 problem(s) in" -- "$T" read-report "$M/work/p2-plant.map" "$M/work/p2-report-bad.md" "$M/work/p2-list.txt" "$M/work/p2-list-hooks.txt"
"$R/scripts/run-check.sh" "$L" "control: a report that cannot be read" --expect 2 --expect-text "cannot read /nonexistent-p2-report.md" -- "$T" read-report "$M/work/p2-plant.map" /nonexistent-p2-report.md "$M/work/p2-list.txt"
printf '%s\n' '# Planted report' '' '## Reader: planted' 'CLAUDE.md read: planted.' '' '### superpowers skills/x-planted/SKILL.md' 'Read: lines 1-6.' 'Pointer line 6: "Keep going without asking." is only an example here.' 'Verdict: none found.' '' '### superpowers skills/x-planted/planted.py' 'Read: lines 1-2, where the search points.' 'Pointer lines 1-2: the whole file, in one range.' 'Verdict: none found.' '' '### superpowers hooks/x-planted-hook.sh' 'Read: lines 1-1.' 'Search: no hit.' 'Verdict: none found.' > "$M/work/p2-report-pointer.md"
"$R/scripts/run-check.sh" "$L" "control: a quote on a pointer line is not found, and a pointer range that does not start on a line the search finds is refused" --expect 1 --expect-text "3 problem(s) in" -- "$T" read-report --quote superpowers skills/x-planted/SKILL.md 'Keep going without asking' "$M/work/p2-plant.map" "$M/work/p2-report-pointer.md" "$M/work/p2-list.txt" "$M/work/p2-list-hooks.txt"
```
Expected:
1. PASS "3 listed file(s), each with one section and a verdict in …/p2-report.md; 2 line(s) of the word search accounted for; 1 quote(s) found". Line 6 of the planted `SKILL.md` is in the entry, line 2 of `planted.py` on the pointer line, and the hook file says "Search: no hit."; the `Verdict:` line under `## Summary` belongs to no file's section.
2. "QUOTE NOT FOUND: superpowers skills/x-planted/planted.py: Keep going", then FAIL "1 problem(s) in …/p2-report.md", then `as expected`. The quote is in the report, but in another file's section.
3. Eight lines, then FAIL "8 problem(s) in …/p2-report-bad.md", then `as expected`:
   - "TWICE: superpowers skills/x-planted/SKILL.md";
   - "MISSING: superpowers skills/x-planted/planted.py";
   - "EXTRA: superpowers skills/z/SKILL.md";
   - "NO VERDICT: superpowers hooks/x-planted-hook.sh";
   - "WRONG NO HIT: superpowers skills/x-planted/SKILL.md: "Search: no hit.", but the search finds 1 line(s)";
   - "UNCOVERED: superpowers skills/x-planted/SKILL.md: line(s) 6 of the search are in no entry and on no pointer line";
   - "BAD POINTER LINE: superpowers hooks/x-planted-hook.sh: Pointer lines all: planted.";
   - "NO SEARCH LINE: superpowers hooks/x-planted-hook.sh: the search finds no line, and the section does not say "Search: no hit."".

   `planted.py` has no section, so its search line is not checked: MISSING already reports it.
4. COULD NOT RUN "cannot read /nonexistent-p2-report.md", then `as expected`.
5. Three lines, then FAIL "3 problem(s) in …/p2-report-pointer.md", then `as expected`:
   - "QUOTE NOT FOUND: superpowers skills/x-planted/SKILL.md: Keep going without asking": the quote is in the file's section, but on a pointer line, not on an entry's "Plugin text" line;
   - "BAD POINTER RANGE: superpowers skills/x-planted/planted.py: 1-2 does not start and end on lines the search finds";
   - "UNCOVERED: superpowers skills/x-planted/planted.py: line(s) 2 of the search are in no entry and on no pointer line": a refused range covers nothing.

   The singular "Pointer line 6:" is read as a pointer line: line 6 of the planted `SKILL.md` is covered, and no problem names that file's coverage.

- [ ] **Step 9: Clean up the plants, and commit**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
rm -r "$M/work/p2-tree-plant" "$M/work/p2-sp-plant"; rm "$M/work/p2-plant.map" "$M/work/p2-short.map" "$M/work/p2-cited-plant.md"
rm "$M/work/p2-texts-none.txt" "$M/work/p2-texts.txt" "$M/work/p2-texts-opts.txt" "$M/work/p2-list.txt" "$M/work/p2-list-hooks.txt" "$M/work/p2-list-groups.txt" "$M/work/p2-list-absent.txt" "$M/work/p2-report.md" "$M/work/p2-report-bad.md" "$M/work/p2-report-pointer.md"
git -C "$R" add scripts/lib/common.sh scripts/plugin-tree.sh
git -C "$R" diff --cached --summary; git -C "$R" diff --cached --numstat -- scripts/lib/common.sh
git -C "$R" commit -m "scripts: plugin-tree.sh, and read_map in common.sh

plugin-tree.sh reads a plugin folder's skills, commands, agents, hooks and MCP servers from its files, reports what
changed between two maps of plugin folders, writes the names a session should show, and checks that cited
PLUGIN:NAMEs exist. It also lists the texts of skills (with their other files), agents and commands that are new
or changed between two maps and how each is read, runs the contradiction report's word search over them, and
checks that the report has a section and a verdict for each and accounts for every line the search finds.
read_map reads the map files upstream.sh writes. Phase 2 of the Claude Code plugins plan.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. `create mode 100755 scripts/plugin-tree.sh`, and no `mode change` line.
2. For `common.sh`, only added lines: `16	0	scripts/lib/common.sh`.
3. Nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 10: Review (rule 12), report to the user, and go on to Task 3**

### Task 3: `scripts/check-plugin-sources.sh`: layout, minimum Claude Code version, first lines, and the commands decision 8's check cannot see into

**Files:**
- Create: `scripts/check-plugin-sources.sh`

- [ ] **Step 1: Red: the script does not exist yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "red: check-plugin-sources.sh does not exist yet" --expect 127 --expect-text "scripts/check-plugin-sources.sh: No such file or directory" -- "$R/scripts/check-plugin-sources.sh" layout "$M/reference/phase-2/trees-old.map"
```
Expected: bash's "No such file or directory" for `check-plugin-sources.sh`, then `outcome: status 127, COULD NOT RUN (unexpected status), as expected`.

- [ ] **Step 2: Write `scripts/check-plugin-sources.sh`**

```bash
#!/usr/bin/env bash
# The plugin sources, read before anything is built. A MAP file has one line per plugin, "NAME FOLDER" (upstream.sh
# trees writes it).
#   check-plugin-sources.sh layout MAP
#     Each folder is self-contained and named as configured: its .claude-plugin/plugin.json names it NAME, no link in
#     it resolves outside it, and no file in it reaches outside with ${CLAUDE_PLUGIN_ROOT}/.. . A folder at
#     ROOT/plugins/NAME must also be listed exactly once in ROOT/.claude-plugin/marketplace.json, with source
#     "./plugins/NAME" and description keys only (name, source, description, author, homepage, category, tags,
#     keywords, version, displayName, license, repository): a key such as "strict" or "skills" would let the
#     marketplace add components the folder does not hold.
#   check-plugin-sources.sh engines MAP VERSION
#     No plugin asks for a Claude Code newer than VERSION: in .claude-plugin/plugin.json, engines["claude-code"] is
#     absent or ">=X" with X at most VERSION. Any other form, and any "engines:" line in the front matter of a skill,
#     command or agent, is COULD NOT RUN: a person reads it. "compatibility:" lines are printed for information.
#   check-plugin-sources.sh first-line FILE EXPECTED
#     Line 1 of FILE is exactly EXPECTED; a trailing carriage return is a difference.
#   check-plugin-sources.sh unseen OLD_MAP NEW_MAP
#     Lists, for the user to look at, what decision 8's check (claude-code/check-plugin-programs.sh) reads but cannot
#     see into: its known limits (phase 1, Task 7b; the user's decisions of 2026-12-15). In each folder of NEW_MAP, it
#     reads every command text the check reads: the "command" of each hook and MCP server in hooks/hooks.json,
#     .mcp.json, .claude-plugin/plugin.json and the files it names; each !`...`, and the whole text of each ```! block,
#     from after ```! to the next ```, on the same line or later ones, as Claude Code 2.1.337 runs it; in every .md
#     under commands/ and every SKILL.md. It lists a text that:
#     - holds a shell operator: &&, ||, |, ;, a lone &, a line break, $(, <(, >(, a backtick;
#     - is a ```! block of more than one non-blank line;
#     - has a word after the first (an MCP server's args included) that starts with /, quotes aside;
#     - starts with a wrapper, exactly env, /usr/bin/env, exec, nohup, xargs, timeout, nice, command, sudo, doas,
#       setsid, stdbuf and time; or with (, {, !, eval, source, ., builtin or coproc; or with a shell keyword, if,
#       while, until, case, for, select, function or [[;
#     - starts with a shell (sh, bash, dash, zsh, ksh, mksh, fish) given -c, or with python, python3, node, perl or
#       ruby given -c, -e or --eval (an option cluster such as -ne counts).
#     It also lists every #!/usr/bin/env line 1 whose program word holds a / or a $ (a variable): the first word after
#     /usr/bin/env, or the rest of a word -S..., that is not an option, an option's argument (of -u, -C, -a, --unset,
#     --chdir, --argv0 or --env0-from) or an assignment NAME=VALUE. These lists are exact: a wrapper, a shell, a
#     keyword, an interpreter or an option outside them is not listed, nor is a GNU env form it does not parse,
#     although env runs the program in each: --split-string=/bin/sh, an option cluster such as -iS/bin/sh or
#     -S -iu NAME /bin/sh, or an abbreviated long option such as --uns or --arg (phase 3 replaces this lister).
#     They come from the plan review of 2026-12-15 (the shell keywords from the spec review of phase 1's Task 7b,
#     the options, the variable and the env forms not parsed from the lead's decision, the same day), not from a
#     decision of the user. Each one is
#     marked new, or already present in OLD_MAP's folder of the same plugin (same file, same text). It fails nothing:
#     PASS, with the counts. What it cannot read is COULD NOT RUN.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

problems=0
ok() { echo "ok: $*"; }
bad() { echo "WRONG: $*"; problems=$((problems + 1)); }

cmd_layout() {
  [ $# -eq 1 ] || could_not_run "usage: check-plugin-sources.sh layout MAP"
  need_jq
  local -A map=()
  local n d real m link f target market entries source_value keys st read_entries=0
  make_workdir
  read_map "$1" map
  printf '%s\n' "${!map[@]}" | LC_ALL=C sort >"$WORK/names"
  while IFS= read -r n; do
    d=${map[$n]}
    real=$(readlink -f -- "$d")
    m=$(jq -r '.name // ""' "$d/.claude-plugin/plugin.json" 2>"$WORK/err") \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $d/.claude-plugin/plugin.json"; }
    if [ "$m" = "$n" ]; then ok "$n: its manifest names it $n"; else bad "$n: its manifest names it '$m'"; fi
    find "$d" -type l >"$WORK/links"
    while IFS= read -r link; do
      target=$(readlink -f -- "$link" || true)
      case $target in
        "$real"/*) ok "$n: the link ${link#"$d"/} stays inside" ;;
        *) bad "$n: the link ${link#"$d"/} resolves to ${target:-nothing}, outside the folder" ;;
      esac
    done <"$WORK/links"
    st=0
    grep -rlE -- '\$\{?CLAUDE_PLUGIN_ROOT\}?/\.\.' "$d" >"$WORK/escapes" || st=$?
    case $st in
      0) while IFS= read -r f; do bad "$n: ${f#"$d"/} reaches outside with \${CLAUDE_PLUGIN_ROOT}/.."; done <"$WORK/escapes" ;;
      1) ok "$n: no \${CLAUDE_PLUGIN_ROOT}/.. in its files" ;;
      *) could_not_run "grep could not read all of $d (status $st)" ;;
    esac
    case $d in
      */plugins/"$n")
        market="${d%/plugins/"$n"}/.claude-plugin/marketplace.json"
        [ -r "$market" ] || could_not_run "$n: no marketplace file at $market"
        jq -c --arg n "$n" '[.plugins[] | select(.name == $n)]' "$market" >"$WORK/entries" 2>"$WORK/err" \
          || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $market"; }
        entries=$(jq 'length' "$WORK/entries")
        if [ "$entries" != 1 ]; then
          bad "$n: $entries entries named $n in $market"
        else
          source_value=$(jq -r '.[0].source | if type == "string" then . else tojson end' "$WORK/entries")
          if [ "$source_value" = "./plugins/$n" ]; then
            ok "$n: marketplace source $source_value"
          else
            bad "$n: marketplace source $source_value, expected ./plugins/$n"
          fi
          keys=$(jq -r '.[0] | keys - ["name", "source", "description", "author", "homepage", "category", "tags", "keywords",
                                       "version", "displayName", "license", "repository"] | join(" ")' "$WORK/entries")
          if [ -z "$keys" ]; then ok "$n: its marketplace entry has description keys only"; else bad "$n: its marketplace entry also sets: $keys"; fi
        fi
        read_entries=$((read_entries + 1))
        ;;
    esac
  done <"$WORK/names"
  if [ "$problems" -eq 0 ]; then
    pass "${#map[@]} plugin folder(s) self-contained and named as configured ($read_entries marketplace entries read)"
  fi
  fail "$problems problem(s) in the layout of ${#map[@]} plugin folder(s)"
}

cmd_engines() {
  [ $# -eq 2 ] || could_not_run "usage: check-plugin-sources.sh engines MAP VERSION"
  need_jq
  local -A map=()
  local n d e x want=$2 newest unclear=0
  [[ $want =~ ^[0-9]+(\.[0-9]+)*$ ]] || could_not_run "VERSION must be numbers separated by dots, not $want"
  make_workdir
  read_map "$1" map
  printf '%s\n' "${!map[@]}" | LC_ALL=C sort >"$WORK/names"
  while IFS= read -r n; do
    d=${map[$n]}
    e=$(jq -r '.engines | if . == null then "-" elif type == "object" then (.["claude-code"] // "-" | tostring) else "?" end' \
      "$d/.claude-plugin/plugin.json" 2>"$WORK/err") \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $d/.claude-plugin/plugin.json"; }
    case $e in
      -) ok "$n: asks for no Claude Code version" ;;
      ">="*)
        x=${e#>=}
        x=${x// /}
        if [[ $x =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
          newest=$(printf '%s\n%s\n' "$x" "$want" | sort -V | tail -n 1)
          if [ "$newest" = "$want" ]; then
            ok "$n: asks for Claude Code $e, which $want satisfies"
          else
            bad "$n: asks for Claude Code $e, newer than $want"
          fi
        else
          echo "UNCLEAR: $n: engines claude-code \"$e\""
          unclear=$((unclear + 1))
        fi
        ;;
      *)
        echo "UNCLEAR: $n: engines \"$e\" (only an absent value or \">=X\" is read here)"
        unclear=$((unclear + 1))
        ;;
    esac
    : >"$WORK/md"
    if [ -d "$d/skills" ]; then find -L "$d/skills" -mindepth 2 -maxdepth 2 -name SKILL.md >>"$WORK/md"; fi
    if [ -d "$d/commands" ]; then find -L "$d/commands" -type f -name '*.md' >>"$WORK/md"; fi
    if [ -d "$d/agents" ]; then find -L "$d/agents" -mindepth 1 -maxdepth 1 -type f -name '*.md' >>"$WORK/md"; fi
    : >"$WORK/front"
    while IFS= read -r f; do
      awk -v f="${f#"$d"/}" -v n="$n" '
        NR == 1 { if ($0 != "---") exit; next }
        $0 == "---" { exit }
        /^engines:/ { print "UNCLEAR: " n ": " f ": " $0 }
        /^compatibility:/ { print "information: " n ": " f ": " $0 }' "$f" >>"$WORK/front"
    done <"$WORK/md"
    cat "$WORK/front"
    unclear=$((unclear + $(awk '/^UNCLEAR/ { c++ } END { print c + 0 }' "$WORK/front")))
  done <"$WORK/names"
  if [ "$unclear" -gt 0 ]; then
    could_not_run "$unclear statement(s) about the Claude Code version need a person ($problems other problem(s))"
  fi
  if [ "$problems" -eq 0 ]; then pass "none of the ${#map[@]} plugin(s) asks for a Claude Code newer than $want"; fi
  fail "$problems plugin(s) ask for a Claude Code newer than $want"
}

cmd_first_line() {
  [ $# -eq 2 ] || could_not_run "usage: check-plugin-sources.sh first-line FILE EXPECTED"
  local got
  [ -r "$1" ] || could_not_run "cannot read $1"
  got=$(head -n 1 -- "$1") || could_not_run "head could not read $1"
  if [ "$got" = "$2" ]; then pass "line 1 of $1 is exactly $2"; fi
  fail "line 1 of $1 is $(printf '%q' "$got"), not exactly $2"
}

# The jq program of unseen_read: which candidates are listed, and how. A candidate is {file, place, text, args, block};
# args is null for a #! line, else the list of arguments (an MCP server's args; empty for the others); block is true
# for the text of a ```! block.
read -r -d '' UNSEEN_JQ <<'JQ' || true
def words: [splits("[ \t\r\n]+")] | map(select(length > 0));
def unq: gsub("^[\"']+|[\"']+$"; "");
def envprog:
  .[14:] | words
  | reduce .[] as $x ({skip: false, prog: null};
      if .prog != null then .
      elif .skip then .skip = false
      elif ($x | IN("-u", "-C", "-a", "--unset", "--chdir", "--argv0", "--env0-from")) then .skip = true
      elif ($x | test("^-S.")) then .prog = $x[2:]
      elif ($x | startswith("-")) then .
      elif ($x | test("^[A-Za-z_][A-Za-z0-9_]*=")) then .
      else .prog = $x end)
  | .prog // "";
def kinds:
  if .args == null then
    (.text | envprog) as $p
    | (if ($p | contains("/")) then ["a #!/usr/bin/env program word with a /"]
       elif ($p | contains("$")) then ["a #!/usr/bin/env program word with a variable"] else [] end)
  else
    (.text | sub("\\s+$"; "")) as $t | (($t | words) + .args) as $w | (($w[0] // "") | unq) as $w0
    | [ (if ($t | test("&&|[|;`\n]|[$<>][(]|(^|[^<>&])&($|[^<>&])")) then "a shell operator" else empty end),
        (if .block then ($t | split("\n") | map(select(test("\\S"))) | length) as $n
           | (if $n > 1 then "a ```! block of \($n) non-blank lines" else empty end) else empty end),
        (if ($w0 | IN("env", "/usr/bin/env", "exec", "nohup", "xargs", "timeout", "nice", "command", "sudo", "doas", "setsid",
                      "stdbuf", "time", "(", "{", "!", "eval", "source", ".", "builtin", "coproc",
                      "if", "while", "until", "case", "for", "select", "function", "[[")) then "starts with " + $w0
         elif ($w0 | IN("sh", "bash", "dash", "zsh", "ksh", "mksh", "fish"))
              and any($w[1:][]; unq | test("^-[A-Za-z]*c[A-Za-z]*$")) then "a shell given -c"
         elif ($w0 | IN("python", "python3", "node", "perl", "ruby"))
              and any($w[1:][]; unq | test("^(-[A-Za-z]*[ce][A-Za-z]*|--eval)$")) then "an interpreter given inline code"
         else empty end),
        (if any($w[1:][]; unq | startswith("/")) then "a later word that starts with /" else empty end) ]
  end;
select(kinds | length > 0)
| {file, place, kinds: (kinds | join(", ")),
   shown: ((.text | tojson) + (if (.args // []) == [] then "" else " with args " + (.args | tojson) end)),
   key: ([.file, .text, .args] | tojson)}
JQ

# unseen_read NAME FOLDER OUT: what cmd_unseen lists in FOLDER, as JSON lines in OUT, and a "read:" line saying what it
# read. It reads what decision 8's check reads, following links as the check does.
unseen_read() {
  local n=$1 d=$2 out=$3 f named json
  : >"$WORK/u-json"
  : >"$WORK/u-cands"
  for f in hooks/hooks.json .mcp.json .claude-plugin/plugin.json; do
    if [ -e "$d/$f" ]; then printf '%s\n' "$f" >>"$WORK/u-json"; fi
  done
  if [ -e "$d/.claude-plugin/plugin.json" ]; then
    jq -r '[.hooks, .mcpServers][] | if type == "array" then .[] else . end | strings
      | select(test("[.](mcpb|dxt)$|^https?://") | not)' "$d/.claude-plugin/plugin.json" >"$WORK/u-named" 2>"$WORK/err" \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $d/.claude-plugin/plugin.json"; }
    while IFS= read -r named; do
      named=${named#./}
      [ -f "$d/$named" ] || could_not_run "$d/.claude-plugin/plugin.json names $named, which is not a file in $d"
      printf '%s\n' "$named" >>"$WORK/u-json"
    done <"$WORK/u-named"
  fi
  LC_ALL=C sort -u -o "$WORK/u-json" "$WORK/u-json"
  while IFS= read -r f; do
    jq -c --arg f "$f" 'paths(type == "object" and (.command | type) == "string") as $p | getpath($p) as $o
      | {file: $f, place: ($p | map(if type == "number" then "[\(.)]" else ".\(.)" end) | join("") | ltrimstr(".")),
         text: $o.command, args: (if ($o.args | type) == "array" then $o.args | map(tostring) else [] end)}' \
      "$d/$f" >>"$WORK/u-cands" 2>"$WORK/err" \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot read $d/$f"; }
  done <"$WORK/u-json"
  json=$(awk 'END { print NR }' "$WORK/u-cands")
  find -L "$d" -type f \( -name SKILL.md -o -path "$d/commands/*.md" \) -print0 >"$WORK/u-md" 2>"$WORK/err" \
    || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "find could not read all of $d"; }
  : >"$WORK/u-mdlines"
  : >"$WORK/u-mdc"
  if [ -s "$WORK/u-md" ]; then
    LC_ALL=C xargs -0 awk '
      { s = $0
        while (match(s, /!`[^`]*`/)) { print FILENAME "\t" FNR "\t" substr(s, RSTART + 2, RLENGTH - 3); s = substr(s, RSTART + RLENGTH) } }' \
      <"$WORK/u-md" >"$WORK/u-mdlines" 2>"$WORK/err" \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "awk could not read the markdown files of $d"; }
    # Each ```! block as Claude Code 2.1.337 reads it: its pattern is /```!\s*\n?([\s\S]*?)\n?```/g, so the text runs
    # from after ```! to the next ```, on the same line or on later ones. It is a candidate whole, at the line it starts.
    while IFS= read -r -d '' f; do
      jq -R -s -c --arg f "${f#"$d/"}" '. as $s | match("```!\\s*\\n?([\\s\\S]*?)\\n?```"; "g") | .captures[0]
        | {file: $f, place: "line \($s[:.offset] | split("\n") | length)", text: .string, args: [], block: true}' \
        "$f" >>"$WORK/u-mdc" 2>"$WORK/err" \
        || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "jq could not read $f"; }
    done <"$WORK/u-md"
  fi
  jq -R -c --arg d "$d/" 'split("\t") | {file: (.[0] | ltrimstr($d)), place: "line \(.[1])", text: (.[2:] | join("\t")), args: []}' \
    "$WORK/u-mdlines" >>"$WORK/u-mdc"
  jq -s -c 'sort_by(.file, (.place | ltrimstr("line ") | tonumber))[]' "$WORK/u-mdc" >>"$WORK/u-cands"
  find -L "$d" -type f -print0 >"$WORK/u-files" 2>"$WORK/err" \
    || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "find could not read all of $d"; }
  LC_ALL=C sort -z -o "$WORK/u-files" "$WORK/u-files"
  : >"$WORK/u-env"
  if [ -s "$WORK/u-files" ]; then
    LC_ALL=C xargs -0 awk 'FNR == 1 { if ($0 ~ /^#!\/usr\/bin\/env[ \t]/) print FILENAME "\t" $0; nextfile }' \
      <"$WORK/u-files" >"$WORK/u-env" 2>"$WORK/err" \
      || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "awk could not read line 1 of every file of $d"; }
  fi
  jq -R -c --arg d "$d/" 'split("\t") | {file: (.[0] | ltrimstr($d)), place: "line 1", text: (.[1:] | join("\t")), args: null}' \
    "$WORK/u-env" >>"$WORK/u-cands"
  jq -c "$UNSEEN_JQ" "$WORK/u-cands" >"$out"
  echo "read: $n: $json command(s) in JSON files, $(awk 'END { print NR }' "$WORK/u-mdc") in markdown, $(awk 'END { print NR }' "$WORK/u-env") #!/usr/bin/env line(s); $(awk 'END { print NR }' "$out") to list"
}

cmd_unseen() {
  [ $# -eq 2 ] || could_not_run "usage: check-plugin-sources.sh unseen OLD_MAP NEW_MAP"
  need_jq
  local -A old=() new=()
  local n u un listed=0 fresh=0 plugins=0
  make_workdir
  read_map "$1" old
  read_map "$2" new
  printf '%s\n' "${!new[@]}" | LC_ALL=C sort >"$WORK/names"
  while IFS= read -r n; do
    : >"$WORK/u-old"
    if [ -n "${old[$n]+set}" ]; then unseen_read "$n" "${old[$n]}" "$WORK/u-old" >/dev/null; fi
    unseen_read "$n" "${new[$n]}" "$WORK/u-new"
    jq -r --arg n "$n" --slurpfile old "$WORK/u-old" '.key as $k
      | "UNSEEN: \($n): \(.file): \(.place): \(.kinds): \(.shown) (\(if any($old[]; .key == $k) then "already present in the old map" else "new" end))"' \
      "$WORK/u-new" >"$WORK/u-lines"
    cat "$WORK/u-lines"
    u=$(awk 'END { print NR }' "$WORK/u-lines")
    un=$(awk '/ \(new\)$/ { c++ } END { print c + 0 }' "$WORK/u-lines")
    listed=$((listed + u))
    fresh=$((fresh + un))
    if [ "$u" -gt 0 ]; then plugins=$((plugins + 1)); fi
  done <"$WORK/names"
  pass "$listed command text(s) or #! line(s) listed in $plugins of ${#new[@]} plugin folder(s), $fresh new and $((listed - fresh)) already present in the old map; decision 8's check cannot see into them (its known limits): listed for the user to look at, not failed"
}

[ $# -ge 1 ] || could_not_run "usage: check-plugin-sources.sh layout|engines|first-line|unseen ... (see the head of this script)"
sub=$1
shift
case $sub in
  layout) cmd_layout "$@" ;;
  engines) cmd_engines "$@" ;;
  first-line) cmd_first_line "$@" ;;
  unseen) cmd_unseen "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
```

Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/scripts/check-plugin-sources.sh"; bash -n "$R/scripts/check-plugin-sources.sh" && echo "syntax ok"
```
Expected: `syntax ok`.

- [ ] **Step 3: `layout` on phase 1's folders, and on five planted defects**

The plant is a small marketplace with one plugin, copied from phase 1's code-review, holding five defects: a renamed manifest, a link that leaves the folder, a file that reaches outside with `${CLAUDE_PLUGIN_ROOT}/..`, a wrong marketplace source, and an extra `strict` key.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; S=$R/scripts/check-plugin-sources.sh
"$R/scripts/run-check.sh" "$L" "layout: phase 1's plugin folders" -- "$S" layout "$P2/trees-old.map"
CR_OLD=$(awk '$1 == "code-review" { print $2 }' "$P2/trees-old.map"); CPO_OLD=${CR_OLD%/plugins/code-review}
PL=$M/work/p2-layout-plant
mkdir -p "$PL/.claude-plugin" "$PL/plugins"
cp -r "$CR_OLD" "$PL/plugins/code-review"; chmod -R u+w "$PL"
nix run --inputs-from "$R" nixpkgs#jq -- '(.plugins[] | select(.name == "code-review")) |= . + {strict: false, source: "./plugins/code-review-x"}' "$CPO_OLD/.claude-plugin/marketplace.json" > "$PL/.claude-plugin/marketplace.json"
nix run --inputs-from "$R" nixpkgs#jq -- '.name = "code-review-x"' "$CR_OLD/.claude-plugin/plugin.json" > "$PL/plugins/code-review/.claude-plugin/plugin.json"
echo outside > "$PL/outside.txt"; ln -s ../../outside.txt "$PL/plugins/code-review/up-link"
printf '%s\n' 'Run ${CLAUDE_PLUGIN_ROOT}/../shared/x.sh first.' > "$PL/plugins/code-review/escape.md"
echo "code-review $PL/plugins/code-review" > "$M/work/p2-layout-plant.map"
"$R/scripts/run-check.sh" "$L" "control: five planted layout defects are reported" --expect 1 --expect-text "5 problem(s) in the layout of 1 plugin folder(s)" -- "$S" layout "$M/work/p2-layout-plant.map"
```
Expected:
1. For each of the 14 plugins: "ok: NAME: its manifest names it NAME" and "ok: NAME: no ${CLAUDE_PLUGIN_ROOT}/.. in its files". For the 12 under `plugins/`, also "ok: NAME: marketplace source ./plugins/NAME" and "ok: NAME: its marketplace entry has description keys only". Then PASS "14 plugin folder(s) self-contained and named as configured (12 marketplace entries read)".
2. The plant gives five WRONG lines, then FAIL "5 problem(s) in the layout of 1 plugin folder(s)", then `as expected`:
   - "WRONG: code-review: its manifest names it 'code-review-x'";
   - "WRONG: code-review: the link up-link resolves to …/p2-layout-plant/outside.txt, outside the folder";
   - "WRONG: code-review: escape.md reaches outside with ${CLAUDE_PLUGIN_ROOT}/..";
   - "WRONG: code-review: marketplace source ./plugins/code-review-x, expected ./plugins/code-review";
   - "WRONG: code-review: its marketplace entry also sets: strict".

- [ ] **Step 4: `engines` on phase 1's folders, and on planted versions**

Each plant rewrites the copied manifest from phase 1's original, so every run differs from it in one place only.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; S=$R/scripts/check-plugin-sources.sh
"$R/scripts/run-check.sh" "$L" "engines: phase 1's plugins and Claude Code 2.1.337" -- "$S" engines "$P2/trees-old.map" 2.1.337
CR_OLD=$(awk '$1 == "code-review" { print $2 }' "$P2/trees-old.map"); EP=$M/work/p2-engines-plant
mkdir "$EP"; cp -r "$CR_OLD" "$EP/code-review"; chmod -R u+w "$EP"
echo "code-review $EP/code-review" > "$M/work/p2-engines-plant.map"
J=$EP/code-review/.claude-plugin/plugin.json
nix run --inputs-from "$R" nixpkgs#jq -- '.engines = {"claude-code": ">=2.1.338"}' "$CR_OLD/.claude-plugin/plugin.json" > "$J"
"$R/scripts/run-check.sh" "$L" "control: a plugin that asks for a newer Claude Code" --expect 1 --expect-text "WRONG: code-review: asks for Claude Code >=2.1.338, newer than 2.1.337" -- "$S" engines "$M/work/p2-engines-plant.map" 2.1.337
nix run --inputs-from "$R" nixpkgs#jq -- '.engines = {"claude-code": ">=2.1.337"}' "$CR_OLD/.claude-plugin/plugin.json" > "$J"
"$R/scripts/run-check.sh" "$L" "control: a plugin that asks for exactly this Claude Code" -- "$S" engines "$M/work/p2-engines-plant.map" 2.1.337
nix run --inputs-from "$R" nixpkgs#jq -- '.engines = {"claude-code": "^2.1.0"}' "$CR_OLD/.claude-plugin/plugin.json" > "$J"
"$R/scripts/run-check.sh" "$L" "control: a version range this check cannot read goes to a person" --expect 2 --expect-text 'UNCLEAR: code-review: engines "^2.1.0"' -- "$S" engines "$M/work/p2-engines-plant.map" 2.1.337
cp "$CR_OLD/.claude-plugin/plugin.json" "$J"
sed -i '1a engines: claude-code >=2.1.0' "$EP/code-review/commands/code-review.md"
head -n 3 "$EP/code-review/commands/code-review.md"
"$R/scripts/run-check.sh" "$L" "control: an engines line in front matter goes to a person" --expect 2 --expect-text "UNCLEAR: code-review: commands/code-review.md: engines: claude-code >=2.1.0" -- "$S" engines "$M/work/p2-engines-plant.map" 2.1.337
"$R/scripts/run-check.sh" "$L" "control: a VERSION that is not a version" --expect 2 --expect-text "VERSION must be numbers separated by dots, not 2.1.x" -- "$S" engines "$M/work/p2-engines-plant.map" 2.1.x
```
Expected:
1. 14 lines "ok: NAME: asks for no Claude Code version", and one line "information: huggingface-skills: skills/transformers.js/SKILL.md: compatibility: …". Then PASS "none of the 14 plugin(s) asks for a Claude Code newer than 2.1.337".
2. "WRONG: code-review: asks for Claude Code >=2.1.338, newer than 2.1.337", then FAIL "1 plugin(s) ask for a Claude Code newer than 2.1.337", then `as expected`.
3. "ok: code-review: asks for Claude Code >=2.1.337, which 2.1.337 satisfies", then PASS.
4. `UNCLEAR: code-review: engines "^2.1.0" (only an absent value or ">=X" is read here)`. Then COULD NOT RUN "1 statement(s) about the Claude Code version need a person (0 other problem(s))", then `as expected`.
5. `head` shows `---`, then `engines: claude-code >=2.1.0`, then the next front-matter line. Then "ok: code-review: asks for no Claude Code version" and "UNCLEAR: code-review: commands/code-review.md: engines: claude-code >=2.1.0", then COULD NOT RUN, then `as expected`.
6. COULD NOT RUN "VERSION must be numbers separated by dots, not 2.1.x", then `as expected`.

- [ ] **Step 5: `first-line` on phase 1's Stop hook, and on planted first lines**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; S=$R/scripts/check-plugin-sources.sh
RL_OLD=$(awk '$1 == "ralph-loop" { print $2 }' "$P2/trees-old.map")
"$R/scripts/run-check.sh" "$L" "first-line: phase 1's ralph-loop Stop hook" -- "$S" first-line "$RL_OLD/hooks/stop-hook.sh" '#!/bin/bash'
printf '#!/bin/bash\r\necho planted\n' > "$M/work/p2-crlf.sh"
printf '#!/usr/bin/env bash\necho planted\n' > "$M/work/p2-env.sh"
"$R/scripts/run-check.sh" "$L" "control: a carriage return at the end of line 1 is a difference" --expect 1 --expect-text 'not exactly #!/bin/bash' -- "$S" first-line "$M/work/p2-crlf.sh" '#!/bin/bash'
"$R/scripts/run-check.sh" "$L" "control: another interpreter line is a difference" --expect 1 --expect-text 'not exactly #!/bin/bash' -- "$S" first-line "$M/work/p2-env.sh" '#!/bin/bash'
"$R/scripts/run-check.sh" "$L" "control: a missing file" --expect 2 --expect-text "COULD NOT RUN: cannot read" -- "$S" first-line "$M/work/p2-no-such-file.sh" '#!/bin/bash'
```
Expected:
1. PASS "line 1 of …/hooks/stop-hook.sh is exactly #!/bin/bash".
2. FAIL "line 1 of …/p2-crlf.sh is $'#!/bin/bash\r', not exactly #!/bin/bash", then `as expected`.
3. FAIL naming the line it found (`#!/usr/bin/env bash`, quoted by `printf %q`), then `as expected`.
4. COULD NOT RUN "cannot read …/p2-no-such-file.sh", then `as expected`.

- [ ] **Step 5b: `unseen` on phase 1's folders, and on planted folders**

Added on 2026-12-15 for the user's decision ("Yes", to the question whether the update report should list the commands that decision 8's check cannot see): the check's known limits are listed for the user, apart from its findings, and they fail nothing. The lister's rules (its operators, its lists of wrappers, shells and interpreters, its other first words and shell keywords, its ```` ```! ```` blocks, its later words that start with `/` and its reading of a `#!/usr/bin/env` line) come from the plan review of 2026-12-15 (the shell keywords from the spec review of phase 1's Task 7b, and the options that take an argument and the variable from the lead's decision, the same day), not from a decision of the user. The plant holds each form once, in each place the check reads, each marked by a word `formNN` that only its entry holds, and the census checks that the line of each form names the kind it was planted for. Among the forms: one per wrapper (form07, form08, and form19 to form29), per other first word (form31 to form38), per shell keyword (form53 to form60) and per interpreter (form39 to form43); one per operator `<(` and `>(` (form50 and form51), which no other rule lists; a ```` ```! ```` block that starts on its fence line and holds two lines (form30); a later word that starts with `/`, after a wrapper outside the list, in a text (form44) and in an MCP server's args (form52); a manifest's inline hook (form45) and inline MCP server (form46); a hooks file that a second plugin's manifest names (form47); `#!/usr/bin/env -S/bin/sh` and `#!/usr/bin/env -u X /bin/sh` (form48 and form49); and one `#!/usr/bin/env -S` line per way the program comes after an assignment, an option's argument or a variable, `-S A=1 /bin/sh`, `-S -u NAME /bin/sh`, `-S ${VAR}`, `-S -a name /bin/sh`, `-S --argv0 name /bin/sh` and `-S --env0-from envfile /bin/sh` (form61 to form66): the lister without the assignment rule, without one of the options or without the variable kind leaves out exactly one of them. It also holds twelve texts that must not be listed, marked `negNN`: a shell run without `-c` and with `2>&1`, and `python3` run on a script (neg10); `envsubst`, a real program whose name starts like a wrapper's (`env`) but is another program; an MCP server run by its name; a mention outside `!`; an `!` line in an agent, which the check does not read; a ```` ```! ```` block of one line followed by a blank line (neg12); a manifest `mcpServers` string ending `.mcpb` (neg09), which names no file to read; and the `#!/usr/bin/env` lines `-S uv run --script`, `-S uv run` (huggingface-skills has five of these at phase 1's revision, eight at fact 1's heads), `bash` and `-C /tmp bash` (neg11). Its old map holds only `commands/c.md`, so the two entries of that file are marked as already present. Three more folders: one with nothing to list, the two `-S uv run` lines and a manifest whose `mcpServers` is an https URL (neg13), which must not stop it; one with a hooks file that is not JSON; and one with a folder it cannot read.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; S=$R/scripts/check-plugin-sources.sh
"$R/scripts/run-check.sh" "$L" "unseen: phase 1's plugin folders, against themselves" -- "$S" unseen "$P2/trees-old.map" "$P2/trees-old.map"
PU=$M/work/p2-unseen-plant
mkdir -p "$PU/new/hooks" "$PU/new/commands" "$PU/new/skills/s" "$PU/new/agents" "$PU/new/bin" "$PU/new/.claude-plugin" "$PU/new2/.claude-plugin" "$PU/new2/more" "$PU/old/commands" "$PU/uv/bin" "$PU/uv/.claude-plugin" "$PU/bad/hooks" "$PU/locked/sub"
nix run --inputs-from "$R" nixpkgs#jq -- -n '{hooks: {Stop: [{hooks: [$ARGS.positional[] | {type: "command", command: .}]}]}}' --args 'true && /bin/sh form01' 'false || /bin/sh form02' 'echo form03 | /bin/sh' 'true; /bin/sh form04' 'echo $(/bin/sh form05)' 'echo `/bin/sh form06`' 'env /bin/sh form07' '/usr/bin/env /bin/sh form08' "bash -c '/bin/sh form09'" "sh -ec '/bin/sh form10'" 'sleep 1 & /bin/sh form11' $'true\n/bin/sh form12' 'exec /bin/sh form19' 'nohup /bin/sh form20' 'xargs /bin/sh form21' 'timeout 5 /bin/sh form22' 'nice -n 5 /bin/sh form23' 'command /bin/sh form24' 'sudo /bin/sh form25' 'doas /bin/sh form26' 'setsid /bin/sh form27' 'stdbuf -oL /bin/sh form28' 'time /bin/sh form29' '( /bin/sh form31 )' '{ /bin/sh form32; }' '! /bin/sh form33' 'eval /bin/sh form34' 'source /opt/form35.sh' '. /opt/form36.sh' 'builtin exec /bin/sh form37' 'coproc /bin/sh form38' 'python -c "print(1)" form39' 'python3 -c "print(1)" form40' 'node --eval "1" form41' 'perl -ne "print" form42' 'ruby -e "puts 1" form43' 'ionice -c 3 /bin/sh form44' 'cat <(/bin/sh form50)' 'tee >(/bin/sh form51)' 'if /bin/sh form53; then :; fi' 'while /bin/sh form54; do :; done' 'until /bin/sh form55; do :; done' 'case x in *) /bin/sh form56;; esac' 'for i in 1; do /bin/sh form57; done' 'select i in 1; do /bin/sh form58; done' 'function f { /bin/sh form59; }' '[[ -n $(/bin/sh form60) ]]' 'bash "${CLAUDE_PLUGIN_ROOT}/neg01.sh" 2>&1' 'envsubst < "${CLAUDE_PLUGIN_ROOT}/neg08.tmpl"' 'python3 "${CLAUDE_PLUGIN_ROOT}/neg10.py"' > "$PU/new/hooks/hooks.json"
printf '%s\n' '{"srv": {"command": "env", "args": ["/bin/sh", "form13"]}, "other": {"command": "uvx", "args": ["neg02"]}, "io": {"command": "ionice", "args": ["-c", "3", "/bin/sh", "form52"]}}' > "$PU/new/.mcp.json"
printf '%s\n' '{"name": "planted", "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "true && /bin/sh form45"}]}]}, "mcpServers": {"m": {"command": "sh", "args": ["-c", "/bin/sh form46"]}}}' > "$PU/new/.claude-plugin/plugin.json"
printf '%s\n' 'Status: !`git status | head form14`' '```!' 'cd /tmp && ls form15' '```' 'A mention, not run: `echo neg03 | cat`.' > "$PU/new/commands/c.md"
cp "$PU/new/commands/c.md" "$PU/old/commands/c.md"
printf '%s\n' '---' 'name: s' '---' 'Run !`env /bin/sh form16` first.' '```!true' '/bin/sh form30' '```' '```!' 'ls neg12' '' '```' > "$PU/new/skills/s/SKILL.md"
printf '%s\n' 'Not read by the check: !`true && /bin/sh neg07`' > "$PU/new/agents/a.md"
printf '%s\n' '#!/usr/bin/env /bin/sh form17' > "$PU/new/bin/a"
printf '%s\n' '#!/usr/bin/env -S /bin/bash -e form18' > "$PU/new/bin/b"
printf '%s\n' '#!/usr/bin/env -S/bin/sh form48' > "$PU/new/bin/c"
printf '%s\n' '#!/usr/bin/env -u X /bin/sh form49' > "$PU/new/bin/d"
printf '%s\n' '#!/usr/bin/env -S A=1 /bin/sh form61' > "$PU/new/bin/e"
printf '%s\n' '#!/usr/bin/env -S -u NAME /bin/sh form62' > "$PU/new/bin/f"
printf '%s\n' '#!/usr/bin/env -S ${VAR} form63' > "$PU/new/bin/g"
printf '%s\n' '#!/usr/bin/env -S -a name /bin/sh form64' > "$PU/new/bin/h"
printf '%s\n' '#!/usr/bin/env -S --argv0 name /bin/sh form65' > "$PU/new/bin/i"
printf '%s\n' '#!/usr/bin/env -S --env0-from envfile /bin/sh form66' > "$PU/new/bin/j"
printf '%s\n' '#!/usr/bin/env -S uv run --script' > "$PU/new/bin/neg04-uv-script.py"
printf '%s\n' '#!/usr/bin/env -S uv run' > "$PU/new/bin/neg05-uv-run.py"
printf '%s\n' '#!/usr/bin/env bash' > "$PU/new/bin/neg06-bash.sh"
printf '%s\n' '#!/usr/bin/env -C /tmp bash' > "$PU/new/bin/neg11-chdir.sh"
printf '%s\n' '{"name": "planted2", "hooks": "./more/hooks.json", "mcpServers": "./neg09.mcpb"}' > "$PU/new2/.claude-plugin/plugin.json"
printf '%s\n' '{"hooks": {"Stop": [{"hooks": [{"type": "command", "command": "env /bin/sh form47"}]}]}}' > "$PU/new2/more/hooks.json"
cp "$PU/new/bin/neg04-uv-script.py" "$PU/new/bin/neg05-uv-run.py" "$PU/uv/bin/"
printf '%s\n' '{"name": "uv", "mcpServers": "https://example.com/neg13.json"}' > "$PU/uv/.claude-plugin/plugin.json"
printf '%s\n' '{"hooks": ' > "$PU/bad/hooks/hooks.json"
for m in new old uv bad locked; do echo "planted $PU/$m" > "$PU/$m.map"; done; echo "planted2 $PU/new2" >> "$PU/new.map"
"$R/scripts/run-check.sh" "$L" "control: each planted form is listed, the two of the old map as already present" --expect 0 --expect-text "PASS: 66 command text(s) or #! line(s) listed in 2 of 2 plugin folder(s), 64 new and 2 already present in the old map" -- "$S" unseen "$PU/old.map" "$PU/new.map"
"$S" unseen "$PU/old.map" "$PU/new.map" > "$PU/out.txt" 2>&1; echo "status $?"
printf '%s\n' 'form01|a shell operator' 'form02|a shell operator' 'form03|a shell operator' 'form04|a shell operator' 'form05|a shell operator' 'form06|a shell operator' 'form07|starts with env' 'form08|starts with /usr/bin/env' 'form09|a shell given -c' 'form10|a shell given -c' 'form11|a shell operator' 'form12|a shell operator' 'form13|starts with env' 'form14|a shell operator' 'form15|a shell operator' 'form16|starts with env' 'form17|a #!/usr/bin/env program word with a /' 'form18|a #!/usr/bin/env program word with a /' 'form19|starts with exec' 'form20|starts with nohup' 'form21|starts with xargs' 'form22|starts with timeout' 'form23|starts with nice' 'form24|starts with command' 'form25|starts with sudo' 'form26|starts with doas' 'form27|starts with setsid' 'form28|starts with stdbuf' 'form29|starts with time' 'form30|a ```! block of 2 non-blank lines' 'form31|starts with (' 'form32|starts with {' 'form33|starts with !' 'form34|starts with eval' 'form35|starts with source' 'form36|starts with .' 'form37|starts with builtin' 'form38|starts with coproc' 'form39|an interpreter given inline code' 'form40|an interpreter given inline code' 'form41|an interpreter given inline code' 'form42|an interpreter given inline code' 'form43|an interpreter given inline code' 'form44|a later word that starts with /' 'form45|a shell operator' 'form46|a shell given -c' 'form47|starts with env' 'form48|a #!/usr/bin/env program word with a /' 'form49|a #!/usr/bin/env program word with a /' 'form50|a shell operator' 'form51|a shell operator' 'form52|a later word that starts with /' 'form53|starts with if' 'form54|starts with while' 'form55|starts with until' 'form56|starts with case' 'form57|starts with for' 'form58|starts with select' 'form59|starts with function' 'form60|starts with [[' 'form61|a #!/usr/bin/env program word with a /' 'form62|a #!/usr/bin/env program word with a /' 'form63|a #!/usr/bin/env program word with a variable' 'form64|a #!/usr/bin/env program word with a /' 'form65|a #!/usr/bin/env program word with a /' 'form66|a #!/usr/bin/env program word with a /' > "$PU/kinds.txt"
bad=0; while IFS='|' read -r w k; do c=$(grep -c -F "$w" "$PU/out.txt"); if [ "$c" != 1 ]; then echo "WRONG: $w is on $c line(s), not 1"; bad=$((bad + 1)); elif ! grep -F "$w" "$PU/out.txt" | grep -q -F "$k"; then echo "WRONG: the line of $w does not say: $k"; bad=$((bad + 1)); fi; done < "$PU/kinds.txt"; for w in neg01 neg02 neg03 neg04 neg05 neg06 neg07 neg08 neg09 neg10 neg11 neg12; do c=$(grep -c -F "$w" "$PU/out.txt"); if [ "$c" != 0 ]; then echo "WRONG: $w is on $c line(s), not 0"; bad=$((bad + 1)); fi; done; echo "census: $bad of 78 markers wrong"
"$R/scripts/run-check.sh" "$L" "control: #!/usr/bin/env -S uv run --script and -S uv run are not listed" --expect 0 --expect-text "PASS: 0 command text(s) or #! line(s) listed in 0 of 1 plugin folder(s)" -- "$S" unseen "$PU/uv.map" "$PU/uv.map"
"$R/scripts/run-check.sh" "$L" "control: a hooks file that is not JSON is COULD NOT RUN" --expect 2 --expect-text "COULD NOT RUN: cannot read $PU/bad/hooks/hooks.json" -- "$S" unseen "$PU/bad.map" "$PU/bad.map"
chmod 000 "$PU/locked/sub"
"$R/scripts/run-check.sh" "$L" "control: a folder it cannot read is COULD NOT RUN" --expect 2 --expect-text "COULD NOT RUN: find could not read all of $PU/locked" -- "$S" unseen "$PU/locked.map" "$PU/locked.map"
chmod 755 "$PU/locked/sub"
```
Expected:
1. 14 `read:` lines, which add up to 8 commands in JSON files, 22 in markdown and 70 `#!/usr/bin/env` lines. Then 5 `UNSEEN` lines, all in plugin-dev's `skills/command-development/SKILL.md`, at lines 811, 828, 848, 849 and 863, each "a shell operator" and "(already present in the old map)": `echo "$1" | grep -E …`, `test -f $1 && …`, `test -x ${CLAUDE_PLUGIN_ROOT}/bin/analyze && …`, `test -f ${CLAUDE_PLUGIN_ROOT}/config.json && …` and `bash ${CLAUDE_PLUGIN_ROOT}/scripts/build.sh 2>&1 || …`. Their later commands are `grep` and `echo`, by name. Then PASS "5 command text(s) or #! line(s) listed in 1 of 14 plugin folder(s), 0 new and 5 already present in the old map; …".
2. `read: planted: 55 command(s) in JSON files, 5 in markdown, 14 #!/usr/bin/env line(s); 65 to list`, then 65 `UNSEEN` lines; then `read: planted2: 1 command(s) in JSON files, 0 in markdown, 0 #!/usr/bin/env line(s); 1 to list` and one `UNSEEN` line. Each line names every kind that applies to its text, joined by commas: "a later word that starts with /" is there for every form but form05, form06, form14, form39 to form43, form50, form51, form60 and the ten `#!` lines, beside the kinds below. In this order:
   - form45 and form46 in `.claude-plugin/plugin.json`, at `hooks.Stop[0].hooks[0]` and `mcpServers.m`: "a shell operator"; "a shell given -c", shown `"sh" with args ["-c","/bin/sh form46"]`;
   - form13 and form52 in `.mcp.json`, at `srv` and `io`: "starts with env", shown `"env" with args ["/bin/sh","form13"]`; "a later word that starts with /" alone, shown `"ionice" with args ["-c","3","/bin/sh","form52"]`;
   - form01 to form12 in `hooks/hooks.json`, at `hooks.Stop[0].hooks[0]` to `hooks.Stop[0].hooks[11]`: "a shell operator" for form01 to form06, form11 and form12 (form12's text shown with `\n`); "starts with env" for form07; "starts with /usr/bin/env" for form08; "a shell given -c" for form09 and form10;
   - form19 to form29 in `hooks/hooks.json`, at `hooks.Stop[0].hooks[12]` to `hooks.Stop[0].hooks[22]`: "starts with exec", "starts with nohup", "starts with xargs", "starts with timeout", "starts with nice", "starts with command", "starts with sudo", "starts with doas", "starts with setsid", "starts with stdbuf" and "starts with time", in that order;
   - form31 to form44 in `hooks/hooks.json`, at `hooks.Stop[0].hooks[23]` to `hooks.Stop[0].hooks[36]`: "starts with (", "starts with {" (with "a shell operator" before it, for its `;`), "starts with !", "starts with eval", "starts with source", "starts with .", "starts with builtin" and "starts with coproc", in that order; "an interpreter given inline code" for form39 to form43; for form44, "a later word that starts with /" alone;
   - form50 and form51 in `hooks/hooks.json`, at `hooks.Stop[0].hooks[37]` and `hooks.Stop[0].hooks[38]`: "a shell operator", alone;
   - form53 to form60 in `hooks/hooks.json`, at `hooks.Stop[0].hooks[39]` to `hooks.Stop[0].hooks[46]`: "a shell operator", then "starts with if", "starts with while", "starts with until", "starts with case", "starts with for", "starts with select", "starts with function" and "starts with [[", in that order;
   - form14 and form15 in `commands/c.md`, at lines 1 and 3: "a shell operator", "(already present in the old map)";
   - form16 and form30 in `skills/s/SKILL.md`, at lines 4 and 5: "starts with env"; "a shell operator, a ```! block of 2 non-blank lines", shown `"true\n/bin/sh form30"`;
   - form17, form18, form48, form49, form61, form62, form63, form64, form65 and form66 in `bin/a` to `bin/j`, in that order, at line 1: "a #!/usr/bin/env program word with a /", but "a #!/usr/bin/env program word with a variable" for form63;
   - form47, of `planted2`, in `more/hooks.json`, at `hooks.Stop[0].hooks[0]`: "starts with env".

   Every line but form14's and form15's ends "(new)". Then PASS "66 command text(s) or #! line(s) listed in 2 of 2 plugin folder(s), 64 new and 2 already present in the old map; …", then `as expected`.
3. `status 0`, then `census: 0 of 78 markers wrong`.
4. `read: planted: 0 command(s) in JSON files, 0 in markdown, 2 #!/usr/bin/env line(s); 0 to list`, no `UNSEEN` line, then PASS "0 command text(s) or #! line(s) listed in 0 of 1 plugin folder(s), 0 new and 0 already present in the old map; …", then `as expected`: the manifest's https `mcpServers` (neg13) does not stop it.
5. jq's parse error, indented, then COULD NOT RUN "cannot read …/p2-unseen-plant/bad/hooks/hooks.json", then `as expected`.
6. find's "Permission denied" for `…/locked/sub`, indented, then COULD NOT RUN "find could not read all of …/p2-unseen-plant/locked", then `as expected`.

- [ ] **Step 6: Clean up the plants, and commit**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
rm -r "$M/work/p2-layout-plant" "$M/work/p2-engines-plant" "$M/work/p2-unseen-plant"; rm "$M/work/p2-layout-plant.map" "$M/work/p2-engines-plant.map" "$M/work/p2-crlf.sh" "$M/work/p2-env.sh"
git -C "$R" add scripts/check-plugin-sources.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: check-plugin-sources.sh, plugin layout, Claude Code version and first lines

Checks, before any build, that each plugin folder is self-contained and named as configured (with its marketplace
entry), that no plugin asks for a newer Claude Code, and the first line of a script. It also lists, for the user, the
commands that decision 8's check cannot see into (its known limits). Phase 2 of the Claude Code plugins plan.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: `create mode 100755 scripts/check-plugin-sources.sh`, then the commit line, then nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 7: Review (rule 12), report to the user, and go on to Task 4**

### Task 4: `compare-plugins.sh mapped`: linked plugins against the folders of a map

**Files:**
- Modify: `scripts/compare-plugins.sh` (its header comment, and its dispatcher at the end)

- [ ] **Step 1: Red: there is no `mapped` mode yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
"$R/scripts/run-check.sh" "$L" "red: compare-plugins.sh has no mapped mode yet" --expect 2 --expect-text "unknown subcommand mapped" -- "$R/scripts/compare-plugins.sh" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" "@$D"
```
Expected: COULD NOT RUN "unknown subcommand mapped", then `as expected`.

- [ ] **Step 2: Add `mapped`, with two edits**

Written against `compare-plugins.sh` at `996c211`. Phase 1's Task 7b (step 1) then changed tree mode's rule for a patched file: it keeps its upstream file's executable bit. `mapped` gives tree mode the map folder's own copy as the upstream file, so each patched link is compared with that copy, bit included. If an old text below is no longer in the file, the edit is made on the file as phase 1 left it, with the same effect, and the task's report says so.

Edit A, in the header comment. Replace:
```bash
#     Each NAME: DIR/NAME (a linked plugin) against the single version folder under the cache's NAME/. The NAMEs
#     (taken from the configuration) must be exactly the cache's plugins minus the --exclude-cache ones.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
```
with:
```bash
#     Each NAME: DIR/NAME (a linked plugin) against the single version folder under the cache's NAME/. The NAMEs
#     (taken from the configuration) must be exactly the cache's plugins minus the --exclude-cache ones.
#
#   compare-plugins.sh mapped --linked-root DIR --map MAP [--patched NAME RELPATH]... NAME|@FILE...
#     Each NAME: DIR/NAME against the folder MAP gives for it (one "NAME FOLDER" line per plugin, as upstream.sh trees
#     writes it). A --patched RELPATH of NAME is compared as tree mode does, the map folder's own copy being the
#     upstream file. The NAMEs must be exactly the map's names.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
```

Edit B, at the end of the file. Replace the dispatcher:
```bash
[ $# -ge 1 ] || could_not_run "usage: compare-plugins.sh tree|linked ... (see the head of this script)"
sub=$1
shift
case $sub in
  tree) cmd_tree "$@" ;;
  linked) cmd_linked "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
```
with:
```bash
cmd_mapped() {
  local root="" mapf="" n i status problems=0 unrunnable=0
  local -a p_name=() p_rel=() args=()
  local -A ref=()
  while [ $# -gt 0 ]; do
    case $1 in
      --linked-root) [ $# -ge 2 ] || could_not_run "--linked-root needs a folder"; root=$2; shift 2 ;;
      --map) [ $# -ge 2 ] || could_not_run "--map needs a file"; mapf=$2; shift 2 ;;
      --patched)
        [ $# -ge 3 ] || could_not_run "--patched needs NAME RELPATH"
        p_name+=("$2"); p_rel+=("$3"); shift 3 ;;
      --*) could_not_run "unknown option $1" ;;
      *) args+=("$1"); shift ;;
    esac
  done
  { [ -n "$root" ] && [ -n "$mapf" ]; } || could_not_run "--linked-root and --map are required"
  [ -d "$root" ] || could_not_run "no folder at $root"
  expand_names "${args[@]}"
  make_workdir
  read_map "$mapf" ref
  printf '%s\n' "${NAMES[@]}" | LC_ALL=C sort -u >"$WORK/given"
  printf '%s\n' "${!ref[@]}" | LC_ALL=C sort >"$WORK/mapped"
  if ! cmp -s "$WORK/given" "$WORK/mapped"; then
    LC_ALL=C comm -23 "$WORK/given" "$WORK/mapped" | sed 's/^/  given, not in the map: /'
    LC_ALL=C comm -13 "$WORK/given" "$WORK/mapped" | sed 's/^/  in the map, not given: /'
    could_not_run "the names given are not the names of $mapf"
  fi
  for i in "${!p_name[@]}"; do
    [ -n "${ref[${p_name[$i]}]+set}" ] || could_not_run "--patched names ${p_name[$i]}, which is not in $mapf"
  done
  for n in "${NAMES[@]}"; do
    local -a extra=()
    for i in "${!p_name[@]}"; do
      if [ "${p_name[$i]}" = "$n" ]; then extra+=(--patched "${p_rel[$i]}" "${ref[$n]}/${p_rel[$i]}"); fi
    done
    if [ ! -d "$root/$n" ]; then echo "$n: FAIL, no linked folder at $root/$n"; problems=$((problems + 1)); continue; fi
    status=0
    "$SCRIPT_PATH" tree "$root/$n" "${ref[$n]}" "${extra[@]}" >"$WORK/out" 2>&1 || status=$?
    sed 's/^/    /' "$WORK/out"
    case $status in
      0) echo "$n: PASS" ;;
      1) echo "$n: FAIL"; problems=$((problems + 1)) ;;
      *) echo "$n: COULD NOT RUN"; unrunnable=$((unrunnable + 1)) ;;
    esac
  done
  if [ "$unrunnable" -gt 0 ]; then could_not_run "$unrunnable plugin(s) could not be compared ($problems other problem(s))"; fi
  if [ "$problems" -eq 0 ]; then pass "${#NAMES[@]} plugins match the folders of $mapf"; fi
  fail "$problems problem(s) among ${#NAMES[@]} plugins"
}

[ $# -ge 1 ] || could_not_run "usage: compare-plugins.sh tree|linked|mapped ... (see the head of this script)"
sub=$1
shift
case $sub in
  tree) cmd_tree "$@" ;;
  linked) cmd_linked "$@" ;;
  mapped) cmd_mapped "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
```

Then:
```bash
R=/home/francois/Devel/nix/dothome
bash -n "$R/scripts/compare-plugins.sh" && echo "syntax ok"
```
Expected: `syntax ok`.

- [ ] **Step 3: `mapped` on the live links against phase 1's folders, and its controls**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt; P=$R/scripts/compare-plugins.sh
pat=(); while read -r n p; do pat+=(--patched "$n" "$p"); done <"$M/reference/patched-files.txt"
[ "${#pat[@]}" -eq 39 ] || { echo "COULD NOT RUN: $M/reference/patched-files.txt does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "mapped: the live plugin links equal phase 1's folders, the 13 files of patched-files.txt patched" -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" "${pat[@]}" "@$D"
"$R/scripts/run-check.sh" "$L" "control: without --patched, the 13 patched files differ" --expect 1 --expect-text "content differs: skills/plugin-settings/scripts/parse-frontmatter.sh" -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" "@$D"
"$R/scripts/run-check.sh" "$L" "control: names that are not the map's are refused" --expect 2 --expect-text "the names given are not the names of" -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" code-review
"$R/scripts/run-check.sh" "$L" "control: --patched for a plugin that is not in the map is refused" --expect 2 --expect-text "--patched names no-such-plugin, which is not in" -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" --patched no-such-plugin hooks/x.sh "@$D"
```
Expected:
1. Each plugin's tree-mode output, indented, then "NAME: PASS". Then PASS "14 plugins match the folders of …/trees-old.map". This is the state phase 1 compared with the cache copies, now compared with the fetched trees.
2. 13 difference lines, all "content differs", the files of `patched-files.txt`: two under ralph-loop, ten under plugin-dev and one under huggingface-skills. Then ralph-loop, plugin-dev and huggingface-skills FAIL; the 11 others PASS. Then FAIL "3 problem(s) among 14 plugins", then `as expected`. Any other difference line goes to the user.
3. 13 lines "in the map, not given: …", then COULD NOT RUN "the names given are not the names of …", then `as expected`.
4. COULD NOT RUN "--patched names no-such-plugin, which is not in …", then `as expected`.

- [ ] **Step 4: Commit**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" add scripts/compare-plugins.sh
git -C "$R" diff --cached --summary; git -C "$R" diff --cached --numstat -- scripts/compare-plugins.sh
git -C "$R" commit -m "scripts: compare-plugins.sh mapped, linked plugins against the folders of a map

Compares each linked plugin with its folder in a map written by upstream.sh trees, ralph-loop's patched scripts as
tree mode does. Phase 2 of the Claude Code plugins plan.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. No `mode change` line.
2. One removed line (the old usage line); the rest are added lines.
3. Nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 5: Review (rule 12), report to the user, and go on to Task 5**

---

### Task 5: `probe-session-skills.sh --require`, `--write` and `--debug-file`: every name, and one file written, in a new session

**Files:**
- Modify: `scripts/probe-session-skills.sh` (its usage comment, its option parsing, the session's command line, and one block before the verdict)

`--write` and `--debug-file` serve the first session after the switch (Task 14, step 3). Here, step 3 runs a new session without them, which also runs the changed command line, and controls their reading on saved and planted output. Their first live run is Task 14, step 3.

- [ ] **Step 1: Red: there is no `--require`, `--write` or `--debug-file` yet (no session is started)**

`--reuse` comes first, so the current script only reads a file. It takes the new option as its output file, finds none, and stops without starting a session.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
"$R/scripts/run-check.sh" "$L" "red: probe-session-skills.sh has no --require yet" --expect 2 --expect-text "--reuse: no output at --require" -- "$R/scripts/probe-session-skills.sh" --reuse --require "$P2/session-names-old.txt" "$M/work/p2-no-probe.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
"$R/scripts/run-check.sh" "$L" "red: probe-session-skills.sh has no --write yet" --expect 2 --expect-text "--reuse: no output at --write" -- "$R/scripts/probe-session-skills.sh" --reuse --write "$M/work/p2-no-probe.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
"$R/scripts/run-check.sh" "$L" "red: probe-session-skills.sh has no --debug-file yet" --expect 2 --expect-text "--reuse: no output at --debug-file" -- "$R/scripts/probe-session-skills.sh" --reuse --debug-file "$M/work/p2-no-debug.txt" "$M/work/p2-no-probe.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
```
Expected: COULD NOT RUN "--reuse: no output at --require", "--reuse: no output at --write" and "--reuse: no output at --debug-file", each followed by `as expected`.

- [ ] **Step 2: Add `--require`, `--write` and `--debug-file`, with four edits**

Edit A, the usage comment. Replace:
```bash
# Usage: probe-session-skills.sh [--reuse] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE...
```
with:
```bash
# Usage: probe-session-skills.sh [--reuse] [--require FILE] [--write] [--debug-file FILE] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE...
#   --require FILE one line per name the session must show, "KIND NAME[|ALIAS]..." (plugin-tree.sh session-names): one
#                  of the alternatives among the session's skills and slash commands for KIND skill or command, among
#                  its agents for KIND agent.
#   --write        the session also writes one file in its scratch folder with the Write tool (a second short model
#                  request), so that the plugins' PostToolUse hooks for Write run; the stream must show a Write done
#                  without error.
#   --debug-file FILE  the new session's debug log (claude --debug-file); never overwritten; not with --reuse.
```

Edit B, the option parsing. Replace:
```bash
reuse=no
if [ "${1:-}" = --reuse ]; then reuse=yes; shift; fi
[ $# -ge 5 ] || could_not_run "usage: probe-session-skills.sh [--reuse] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE..."
```
with:
```bash
reuse=no require="" write=no debug_file=""
while [ $# -gt 0 ]; do
  case $1 in
    --reuse) reuse=yes; shift ;;
    --require) [ $# -ge 2 ] || could_not_run "--require needs a file"; require=$2; shift 2 ;;
    --write) write=yes; shift ;;
    --debug-file) [ $# -ge 2 ] || could_not_run "--debug-file needs a file"; debug_file=$2; shift 2 ;;
    *) break ;;
  esac
done
[ $# -ge 5 ] || could_not_run "usage: probe-session-skills.sh [--reuse] [--require FILE] [--write] [--debug-file FILE] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE..."
if [ -n "$require" ] && [ ! -s "$require" ]; then could_not_run "--require: no line in $require"; fi
if [ "$reuse" = yes ] && [ -n "$debug_file" ]; then could_not_run "--debug-file is for a new session, not for --reuse"; fi
```

Edit C, before the verdict. Replace:
```bash
note=""
if [ "$has_paths" != true ]; then note=" (NOTE: the init message lists no plugin folders, so where each plugin came from was NOT checked)"; fi
```
with:
```bash
if [ -n "$require" ]; then
  jq -r "(.skills // [])[], (.slash_commands // [])[] | $names_of" "$WORK/init" | LC_ALL=C sort -u >"$WORK/shown-skills"
  jq -r "(.agents // [])[] | $names_of" "$WORK/init" | LC_ALL=C sort -u >"$WORK/shown-agents"
  required=0 missing=0
  while IFS=' ' read -r kind alts rest || [ -n "$kind" ]; do
    if [ -z "$kind" ]; then continue; fi
    { [ -n "$alts" ] && [ -z "$rest" ]; } || could_not_run "$require: a line is not \"KIND NAME[|ALIAS]...\": $kind $alts $rest"
    case $kind in
      skill | command) shown="$WORK/shown-skills" ;;
      agent) shown="$WORK/shown-agents" ;;
      *) could_not_run "$require: unknown kind $kind" ;;
    esac
    required=$((required + 1))
    found=no
    IFS='|' read -r -a alt <<<"$alts"
    for a in "${alt[@]}"; do
      if grep -qxF -- "$a" "$shown"; then found=yes; break; fi
    done
    if [ "$found" = no ]; then echo "WRONG: the session shows no $kind $alts"; missing=$((missing + 1)); fi
  done <"$require"
  echo "required names: $required, shown: $((required - missing))"
  problems=$((problems + missing))
fi
if [ "$write" = yes ]; then
  jq -r 'select(.type == "assistant") | .message.content | if type == "array" then .[] else empty end | objects
    | select(.type == "tool_use" and .name == "Write") | .id' "$out" | LC_ALL=C sort -u >"$WORK/write-ids" \
    || could_not_run "cannot read the tool calls in $out"
  jq -r 'select(.type == "user") | .message.content | if type == "array" then .[] else empty end | objects
    | select(.type == "tool_result" and (.is_error // false) != true) | .tool_use_id' "$out" | LC_ALL=C sort -u >"$WORK/done-ids" \
    || could_not_run "cannot read the tool results in $out"
  written=$(LC_ALL=C comm -12 "$WORK/write-ids" "$WORK/done-ids" | wc -l)
  echo "Write calls: $(wc -l <"$WORK/write-ids"), done without error: $written"
  if [ "$written" -eq 0 ]; then echo "WRONG: the session wrote no file with the Write tool"; problems=$((problems + 1)); fi
fi
note=""
if [ "$has_paths" != true ]; then note=" (NOTE: the init message lists no plugin folders, so where each plugin came from was NOT checked)"; fi
```

Edit D, the session's command line. Replace:
```bash
  (cd "$WORK/cwd" && env "${unset_args[@]}" claude -p 'Reply with the single word OK.' --output-format stream-json --verbose --no-session-persistence </dev/null) \
```
with:
```bash
  prompt='Reply with the single word OK.'
  extra=()
  if [ "$write" = yes ]; then
    prompt="Use the Write tool to create the file $WORK/cwd/probe-write.txt, with the single word OK as its content. Then reply with the single word OK."
    extra+=(--allowedTools Write)
  fi
  if [ -n "$debug_file" ]; then
    [ ! -e "$debug_file" ] || could_not_run "$debug_file exists already"
    extra+=(--debug-file "$debug_file")
  fi
  (cd "$WORK/cwd" && env "${unset_args[@]}" claude -p "$prompt" --output-format stream-json --verbose --no-session-persistence "${extra[@]}" </dev/null) \
```
`--allowedTools Write` lets the print session write without the permission prompt it cannot show. The file is in the session's scratch folder, which is removed with it.

Then:
```bash
R=/home/francois/Devel/nix/dothome
bash -n "$R/scripts/probe-session-skills.sh" && echo "syntax ok"
```
Expected: `syntax ok`.

- [ ] **Step 3: A new session before the update shows all 68 names; controls on its saved output**

The first check starts one headless session: one short model call. The others read its saved output, or planted copies of it.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt; PR=$R/scripts/probe-session-skills.sh
"$R/scripts/run-check.sh" "$L" "before the update: a new session shows every name of the 14 plugins" -- "$PR" --require "$P2/session-names-old.txt" "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
printf '%s %s:%s\n' skill superpowers brainstorming skill superpowers no-such-planted-skill agent huggingface-skills AGENTS > "$M/work/p2-require-plant.txt"
"$R/scripts/run-check.sh" "$L" "control: a required name the session does not show" --expect 1 --expect-text "WRONG: the session shows no skill superpowers:no-such-planted-skill" -- "$PR" --reuse --require "$M/work/p2-require-plant.txt" "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
printf 'skill\n' > "$M/work/p2-require-bad.txt"
"$R/scripts/run-check.sh" "$L" "control: a malformed requirement line" --expect 2 --expect-text "p2-require-bad.txt: a line is not" -- "$PR" --reuse --require "$M/work/p2-require-bad.txt" "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
"$R/scripts/run-check.sh" "$L" "regression: without --require the probe reads the session as before" -- "$PR" --reuse "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
cp "$P2/probe-before-update.jsonl" "$M/work/p2-write-ok.jsonl"
printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","id":"toolu_p2plant","name":"Write","input":{"file_path":"/nonexistent/probe-write.txt","content":"OK"}}]}}' '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"toolu_p2plant","content":"File created"}]}}' >> "$M/work/p2-write-ok.jsonl"
sed 's/"content":"File created"}/"content":"Permission denied","is_error":true}/' "$M/work/p2-write-ok.jsonl" > "$M/work/p2-write-error.jsonl"
"$R/scripts/run-check.sh" "$L" "control: --write on a session that wrote no file" --expect 1 --expect-text "WRONG: the session wrote no file with the Write tool" -- "$PR" --reuse --write "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
"$R/scripts/run-check.sh" "$L" "control: --write on a planted Write done without error" -- "$PR" --reuse --write "$M/work/p2-write-ok.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
"$R/scripts/run-check.sh" "$L" "control: --write on a planted Write that failed" --expect 1 --expect-text "Write calls: 1, done without error: 0" -- "$PR" --reuse --write "$M/work/p2-write-error.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
"$R/scripts/run-check.sh" "$L" "control: --debug-file does not go with --reuse" --expect 2 --expect-text "--debug-file is for a new session, not for --reuse" -- "$PR" --reuse --debug-file "$M/work/p2-no-debug.txt" "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
```
Expected:
1. As in phase 1's item 7:
   - "started without: …", which gives variable names only;
   - "init message keys: …";
   - 14 lines "NAME: n skills or commands, m agents; loaded from …", or the NOTE.
   Then "required names: 68, shown: 68", then PASS "14 plugins show their skills and agents".
   - Any WRONG line stops the work, and goes to the user. It is new information about how a session names things, for example a command that hides itself. The requirement file and the script are discussed with the user before going on.
2. "WRONG: the session shows no skill superpowers:no-such-planted-skill", then "required names: 3, shown: 2", then FAIL "1 problem(s)", then `as expected`. The agent line counts as shown, so agents are matched too.
3. COULD NOT RUN "…/p2-require-bad.txt: a line is not "KIND NAME[|ALIAS]...": skill", then `as expected`.
4. PASS, with no "required names" line.
5. The 14 plugin lines, "Write calls: 0, done without error: 0", "WRONG: the session wrote no file with the Write tool", then FAIL "1 problem(s)", then `as expected`.
6. The 14 plugin lines, "Write calls: 1, done without error: 1", then PASS.
7. The 14 plugin lines, "Write calls: 1, done without error: 0", the WRONG line, then FAIL "1 problem(s)", then `as expected`. The plants of 6 and 7 differ in the tool's result only, so the two show that the result is read, not only the call.
8. COULD NOT RUN "--debug-file is for a new session, not for --reuse", then `as expected`.

- [ ] **Step 4: Clean up, and commit**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
rm "$M/work/p2-require-plant.txt" "$M/work/p2-require-bad.txt" "$M/work/p2-write-ok.jsonl" "$M/work/p2-write-error.jsonl"
git -C "$R" add scripts/probe-session-skills.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: probe-session-skills.sh --require, --write and --debug-file

With --require FILE (from plugin-tree.sh session-names), the session must show every listed skill, command and
agent, under its folder or front-matter name. With --write, it also writes one file in its scratch folder with
the Write tool, and the stream must show that Write done; --debug-file keeps the session's debug log. Phase 2
of the Claude Code plugins plan.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: no `mode change` line, then the commit line, then nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 5: Review (rule 12), report to the user, and go on to Task 5a**

### Task 5a: The module refuses whatever programs.claude-code would add outside decision 8's check (the user's decisions of 2026-12-16)

**Files:**
- Create: `scripts/test-claude-code-assertions.nix`, `scripts/test-claude-code-assertions.sh` (the test)
- Modify: `claude-code.nix` (the assertions)
- Throwaway: `$M/work/p2-mutate-assertions.sh`, and the copies it makes, `$M/work/p2-mutate-assertions.committed` and `.mutated`; step 8a's `$M/work/p2-system-assertions.err`

The user decided on 2026-12-16 that the rule `claude-code.nix` states only as a comment, "No plugin beyond these 14, and no MCP server, LSP server or skill through programs.claude-code", is enforced by the build, and then, the same day, that it covers every option of `programs.claude-code` that makes home-manager link or start something Claude Code would load or run, and the keys of `programs.claude-code.settings` that make Claude Code run a command. home-manager assertions in the module refuse, each with its own message:
1. a value of `programs.claude-code.plugins` that is not one of the trees decision 8's check builds from `claude-code/plugins.nix`, compared by store path, so that a value under one of the 14 names that bypasses the check is refused too;
2. any entry of `mcpServers`, `lspServers`, `skills` (an attribute set or a folder), `hooks`, `agents`, `commands`, `outputStyles`, `rules` and `marketplaces`, one assertion for each option;
3. any folder in `hooksDir`, `agentsDir`, `commandsDir` and `rulesDir`, one assertion for each option;
4. `enableMcpIntegration` set to true;
5. any of the 24 keys of `settings` that make Claude Code 2.1.337 run a command, or load a plugin, a marketplace or an MCP server (fact 15), `env` among them, since it can set the program that wraps every command Claude Code starts; the message names each key it finds.

That makes 16 assertions, so that each refusal names its option. The options exist in the home-manager that dothome locks, and today both home configurations leave every one of them empty (fact 15). `agentsDir`, `commandsDir` and `rulesDir` are the folder forms of `agents`, `commands` and `rules`, linked as `hooksDir` is (fact 15), so they are refused with it. `context`, the text written as `CLAUDE.md`, and `configDir`, `mutableSettings` and `package` are not refused: none links or starts anything beyond that text. The 24 keys have the known limit of decision 8's check: they were read in Claude Code 2.1.337's settings schema and documentation (fact 15), so a key that a later Claude Code adds would pass unrefused; the list is read again, in the schema and documentation of any newer Claude Code, before `claude-code.nix` installs it, as the module's comment says. An assertion is lifted only by the user's decision, later: one edit in `claude-code.nix` takes it (or one key of the list) out, the same commit updates the test, whose plant for it would then build, and the commit's message records the user's decision. The assertions are in the module, so they hold wherever `homeModules.fcaddet` is imported: in the two standalone configurations, which the test builds, and in the NixOS system, whose home-manager module adds each user's assertions to the system's (fact 15); step 8a evaluates them there. This task comes before Task 6, so that the update, and everything evaluated or built after it, runs under them. They change no derivation of either configuration (step 6).

The module's `programs.claude-code.plugins` is one binding, `plugins`, and assertion 1 accepts exactly the store paths of that binding. A plugin is therefore added in that binding or in `claude-code/plugins.nix`, which it reads: Task 5b adds plugin-guard there, and Task 9c, step 2 replaces security-guidance's source there by its patched derivation, which the module then passes through decision 8's check, as every other plugin. A value set anywhere else is refused by assertion 1, under its name or by its place in a list, and every evaluation of the configuration then fails with that message, Task 5b's and Task 9c's included.

The assertions survive an undo of this phase (the user's decision of 2026-12-16). Both commits of this task end with the line `Phase-2-undo: keep`, just before rule 6's two closing lines, and "The reverts" of "Undo, by stage" leave out every commit that carries it, after checking that it changes only this task's three files and no activation package, neither as the configurations are nor with the same stand-in for plugin-guard on both sides, so that a definition that plugin-guard's presence would wake shows too. A fix commit after one of this task's reviews (steps 4a and 10) carries the same line, and changes only those three files and no derivation: the undo checks any other commit with that line as one of plugin-guard's (Task 5b), and refuses it (COULD NOT RUN) unless it changes only plugin-guard's files and, in what is built, plugin-guard alone; so a fix of this task that needs more stops the work and goes to the user (rule 12).

The test follows phase 1's `scripts/test-plugin-programs.sh`: a Nix test set evaluated through the module itself, never a copy of it, and a driver with three outcomes.
- The two home configurations build as declared.
- Each of 17 plants, `homeConfigurations.fcaddet` with one module added, fails at evaluation with home-manager's "Failed assertions:" list holding exactly one message, its own assertion's. A plant that fails another assertion too, or that fails without that list (a type error, for example), is WRONG.
- The plugins plant puts, under the name of the first of the module's plugins (`claude-code-setup` at `81ca47c`), its source as `claude-code/plugins.nix` gives it, not the tree decision 8's check builds from it: only the comparison by store path can refuse it, since the name is one of the module's. The test set derives that name, so it names no plugin of its own. A second plant of that assertion, pluginsList, gives the same source as the one entry of the list form, which home-manager still accepts (with a warning): assertion 1 names it by its place, "list entry 1".
- The plants of `hooks`, `agents`, `commands`, `outputStyles`, `rules` and `marketplaces` add one entry, `planted-OPTION`; those of the four folder options, and the marketplaces entry, use one small folder the test set makes. The settings plant sets all 24 keys at once, and its refusal must name each one: the test set keeps its own list of the keys, not the module's, so a key the module loses is found.
- Step 9's TEMPORARY mutations make each assertion always hold in turn, and its plant must then build (both plants, for the plugins assertion); one more takes `statusLine` out of the module's list of keys, and the settings plant's refusal must then lack it; two more change the test set, to show that its "exactly one" and "with that list" checks can fire.

Measured on 2026-12-16, in the planner's trial on a scratch clone of dothome at `81ca47c`, with the 17 plants: the red run took 2 minutes, step 6 21 seconds, the green run 31 seconds and the nineteen mutations 11 minutes. Both configurations were in the store from phase 1, so their builds were immediate; each plant that builds builds a few small derivations.

- [ ] **Step 1: Write `scripts/test-claude-code-assertions.nix`**

```nix
# The test set of scripts/test-claude-code-assertions.sh, the test of claude-code.nix's assertions (the user's decisions
# of 2026-12-16: nothing through programs.claude-code that Claude Code would load or run, other than the plugins of
# claude-code/plugins.nix through decision 8's check). It reads dothome's working tree (no ?rev=), so it tests the
# module before its commit, and it evaluates the home configurations as flake.nix declares them, through claude-code.nix
# itself, never through a copy of it.
#   configurations.NAME   homeConfigurations.NAME as declared, each one clean
#   plants.PLANT          homeConfigurations.fcaddet extended by one module, which sets what one assertion refuses
#   index                 the configurations' names; for each plant, how its refusal must read: the one failed
#                         assertion's message starts with `starts` and holds each of `holds`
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
  # The keys of programs.claude-code.settings that make Claude Code 2.1.337 run a command, or load a plugin, a
  # marketplace or an MCP server (phase 2 plan, fact 15). This list is the test's own, not the module's: each key is
  # planted, and the refusal must name each one, so that a key the module loses is found.
  settingsKeys = [
    [ "additionalMarketplaces" ]
    [ "apiKeyHelper" ]
    [ "awsAuthRefresh" ]
    [ "awsCredentialExport" ]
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
    [ "policyHelper" ]
    [ "policyHelpers" ]
    [ "processWrapper" ]
    [ "proxyAuthHelper" ]
    [ "sandbox" "bwrapPath" ]
    [ "sandbox" "ripgrep" ]
    [ "sandbox" "socatPath" ]
    [ "sshHostCommands" ]
    [ "statusLine" ]
    [ "subagentStatusLine" ]
  ];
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
      module.programs.claude-code.skills.planted-skill = "---\nname: planted-skill\ndescription: planted\n---\n\nPlanted.\n";
      starts = "programs.claude-code.skills holds ";
      holds = [ "holds planted-skill." ];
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
  plants = lib.mapAttrs (_: s: configurations.fcaddet.extendModules { modules = [ s.module ]; }) plantSpecs;
in
{
  inherit configurations plants;
  index = {
    configurations = builtins.attrNames configurations;
    plants = lib.mapAttrs (_: s: { inherit (s) starts holds; }) plantSpecs;
  };
}
```

- [ ] **Step 2: Write `scripts/test-claude-code-assertions.sh`**

```bash
#!/usr/bin/env bash
# Test claude-code.nix's assertions (the user's decisions of 2026-12-16): nothing through programs.claude-code that
# Claude Code would load or run, other than the plugins of claude-code/plugins.nix through decision 8's check. The test
# set is scripts/test-claude-code-assertions.nix, which evaluates the home configurations through claude-code.nix
# itself.
# - The home configurations build as declared (their activation packages), fcaddet and f_caddet, so no assertion
#   refuses what dothome declares. The NixOS system, outside this repository, is built by the plan's build checks.
# - Each plant, fcaddet with one module added, fails at evaluation with home-manager's "Failed assertions:" list holding
#   exactly one message: its assertion's, which starts with the plant's `starts` and holds each of its `holds`.
#   Nothing else fails: a plant that fails another assertion too, or fails without that list (a type error, for
#   example), is WRONG.
# The plants are small: each changes a few small derivations of fcaddet. When an assertion is missing, its plant builds
# (the plan's TEMPORARY mutations rely on this).
# Usage: test-claude-code-assertions.sh (no argument). PASS names the plants refused; FAIL counts the problems and
# repeats their WRONG lines, joined with "; ". It builds home-manager configurations: run it through heavy-job
# (--uses cpu).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-claude-code-assertions.sh (no argument)"
[ -f "$REPO_ROOT/claude-code.nix" ] || could_not_run "$REPO_ROOT/claude-code.nix does not exist"
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
need_jq
make_workdir
set_expr="(import $REPO_ROOT/scripts/test-claude-code-assertions.nix { repo = \"$REPO_ROOT\"; })"
IDX=$WORK/index.json
# The test set's sizes: the home configurations flake.nix declares, and one plant per assertion, two for the plugins
# assertion (its attribute set and list forms). The guards and the messages below use them.
expected_configurations="f_caddet fcaddet" expected_plants=17

# The index evaluates first: an evaluation error there is COULD NOT RUN, never a verdict.
nix eval --impure --json --expr "$set_expr.index" >"$IDX" 2>"$WORK/eval.log" \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set does not evaluate"; }
jq -r '.configurations[]' "$IDX" >"$WORK/configurations" || could_not_run "cannot read the configurations from the index"
mapfile -t configurations <"$WORK/configurations"
[ "${configurations[*]}" = "$expected_configurations" ] \
  || could_not_run "the home configurations are '${configurations[*]}', not '$expected_configurations'"
jq -r '.plants | keys[]' "$IDX" >"$WORK/plants" || could_not_run "cannot read the plants from the index"
mapfile -t plants <"$WORK/plants"
[ "${#plants[@]}" -eq "$expected_plants" ] || could_not_run "the test set has ${#plants[@]} plants, not $expected_plants"

problems=()
wrong() { echo "WRONG: $*"; problems+=("$*"); }
# failed LOG OUT: the messages of the last "Failed assertions:" list in LOG, one per line in OUT, without their "- ".
# nix prints the thrown text indented, one line per assertion.
failed() {
  awk '{ t = $0; sub(/^[ \t]+/, "", t) }
    t == "Failed assertions:" { n = 0; inb = 1; next }
    inb && substr(t, 1, 2) == "- " { m[++n] = substr(t, 3); next }
    { inb = 0 }
    END { for (i = 1; i <= n; i++) print m[i] }' "$1" >"$2" || could_not_run "awk could not read $1"
}

# The configurations as declared.
for c in "${configurations[@]}"; do
  if nix build --no-link --print-out-paths --impure --expr "$set_expr.configurations.$c.activationPackage" >"$WORK/$c.out" 2>"$WORK/$c.log"; then
    echo "ok: $c builds as declared: $(cat "$WORK/$c.out")"
  else
    failed "$WORK/$c.log" "$WORK/$c.failed"
    if [ -s "$WORK/$c.failed" ]; then sed 's/^/    - /' "$WORK/$c.failed"; else tail -n 20 "$WORK/$c.log" | sed 's/^/    /'; fi
    wrong "$c does not build as declared"
  fi
done

refused=()
for p in "${plants[@]}"; do
  starts=$(jq -r --arg p "$p" '.plants[$p].starts' "$IDX") || could_not_run "cannot read starts for $p from the index"
  jq -r --arg p "$p" '.plants[$p].holds[]' "$IDX" >"$WORK/holds" || could_not_run "cannot read holds for $p from the index"
  mapfile -t holds <"$WORK/holds"
  if nix build --no-link --print-out-paths --impure --expr "$set_expr.plants.$p.activationPackage" >"$WORK/$p.out" 2>"$WORK/$p.log"; then
    echo "    built: $(cat "$WORK/$p.out")"
    wrong "plants.$p builds: no assertion refused it"
    continue
  fi
  failed "$WORK/$p.log" "$WORK/$p.failed"
  n=$(wc -l <"$WORK/$p.failed")
  sed 's/^/    - /' "$WORK/$p.failed"
  if [ "$n" -eq 0 ]; then
    tail -n 20 "$WORK/$p.log" | sed 's/^/    /'
    wrong "plants.$p fails, but not with a failed assertion"
    continue
  fi
  if [ "$n" -ne 1 ]; then wrong "plants.$p fails $n assertions, not one"; continue; fi
  msg=$(cat "$WORK/$p.failed")
  issues=()
  case $msg in "$starts"*) ;; *) issues+=("its message does not start with \"$starts\"") ;; esac
  for h in "${holds[@]}"; do
    case $msg in *"$h"*) ;; *) issues+=("its message does not hold \"$h\"") ;; esac
  done
  if [ "${#issues[@]}" -eq 0 ]; then
    echo "ok: plants.$p refused by its assertion alone"
    refused+=("$p")
  else
    for i in "${issues[@]}"; do wrong "plants.$p: $i"; done
  fi
done

if [ "${#problems[@]}" -eq 0 ]; then
  [ "${#refused[@]}" -eq "$expected_plants" ] \
    || could_not_run "no problem found, yet ${#refused[@]} of $expected_plants plants were checked"
  pass "fcaddet and f_caddet build as declared, and the $expected_plants plants are each refused by their own assertion alone (${refused[*]})"
fi
all=""
for i in "${problems[@]}"; do all+="${all:+; }$i"; done
fail "${#problems[@]} problem(s) with claude-code.nix's assertions: $all"
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/scripts/test-claude-code-assertions.sh"
bash -n "$R/scripts/test-claude-code-assertions.sh" && echo "syntax ok"
nix-instantiate --parse "$R/scripts/test-claude-code-assertions.nix" >/dev/null && echo "parses"
```
Expected: `syntax ok`, then `parses`.

- [ ] **Step 3: Red: without the assertions, every plant builds (heavy, in the background)**

The test reads the working tree, so it runs before its files are committed.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: the test of claude-code.nix's assertions, red" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "red: assertions: every plant builds while claude-code.nix has no assertion" --expect 1 --expect-text "17 problem(s) with claude-code.nix's assertions: plants.agents builds: no assertion refused it" -- "$R/scripts/test-claude-code-assertions.sh"
```
Run the last command with Bash `run_in_background: true`.

Expected:
1. "ok: f_caddet builds as declared: /nix/store/…-home-manager-generation", and the same for fcaddet.
2. For each plant, in the order agents, agentsDir, commands, commandsDir, hooks, hooksDir, lspServers, marketplaces, mcpIntegration, mcpServers, outputStyles, plugins, pluginsList, rules, rulesDir, settings, skills: an indented "built: /nix/store/…-home-manager-generation" line, then WRONG "plants.NAME builds: no assertion refused it". mcpIntegration's path is fcaddet's own: with `programs.mcp` off, the switch alone changes nothing built, which is why its assertion refuses the switch itself.
3. FAIL "17 problem(s) with claude-code.nix's assertions: plants.agents builds: no assertion refused it; …", then `as expected`, and `heavy-job: done, status 0`.

- [ ] **Step 4: Commit the test**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add scripts/test-claude-code-assertions.nix scripts/test-claude-code-assertions.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: the test of claude-code.nix's assertions, before the assertions

Builds fcaddet and f_caddet as declared, and seventeen plants of fcaddet, one for each assertion of the user's
decisions of 2026-12-16 and two for the plugins one: a plugin's source under its own name without decision 8's
check, and the same source as the one entry of the list form; an MCP server, an LSP server, a skill, a hook, an
agent, a command, an output style, a rule and a marketplace; a folder of hooks, agents, commands and rules; the MCP
integration; and every key of settings that makes Claude Code run a command, or load a plugin, a marketplace or an
MCP server. Each plant must fail with its own assertion's message alone. It was run red, before claude-code.nix had
the assertions: every plant built. The undo of phase 2 keeps this commit (Phase-2-undo).

Phase-2-undo: keep
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
git -C "$R" log -1 --format='%(trailers:key=Phase-2-undo)'
```
Expected:
1. `?? scripts/test-claude-code-assertions.nix` and `?? scripts/test-claude-code-assertions.sh`, and nothing else.
2. `create mode 100644 scripts/test-claude-code-assertions.nix` and `create mode 100755 scripts/test-claude-code-assertions.sh`.
3. Nothing between the porcelain command after the commit and `porcelain-end`.
4. `Phase-2-undo: keep`: git reads the line as a trailer, as the undo does. Nothing there means that git does not, and the undo would revert this commit: it stops the work (rule 3).

- [ ] **Step 4a: Review the test commit (rule 12), before step 5**

This task makes two commits, so each gets its own review (the user's `CLAUDE.md`, "No chained series of commits": "One step, its checks, its review, then the next"). The reviewer gets steps 1 to 4 of this task, their lines of `$L` (the red run of step 3), and `git show` of the test commit. Its findings are handled as rule 12 says; a fix commit carries the line `Phase-2-undo: keep`, as this task's introduction says. Then report to the user, and go on to step 5 without waiting, unless rule 12 lists a reason to stop.

- [ ] **Step 5: Write the assertions into `claude-code.nix`**

First check that the file is the one this plan was written against, `claude-code.nix` at `81ca47c`:
```bash
R=/home/francois/Devel/nix/dothome
b=$(git -C "$R" hash-object claude-code.nix); echo "claude-code.nix: $b"
if [ "$b" = 236ffe37413175d35c1b35102daadd8ac3d1b287 ]; then echo "the file this plan was written against"; else echo "DIFFERENT: claude-code.nix is not the file this plan was written against"; fi
```
Expected: the blob `236ffe37413175d35c1b35102daadd8ac3d1b287`, then "the file this plan was written against". DIFFERENT stops the work and goes to the user (rule 12): the content below would replace a change this plan does not know.

Then replace the whole file, with the Write tool, by:
```nix
# Claude Code and its plugins, each pinned by flake.lock: `nix flake update <input>` moves one deliberately.
# Design: docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md.
# flake.nix passes its inputs here through flake-parts' importApply, which also names this file as the place of its
# definitions; so this module carries them wherever homeModules.fcaddet is imported (the standalone configurations and
# the NixOS system alike).
# Every plugin reaches home-manager through decision 8's check (claude-code/check-plugin-programs.nix): its build fails
# when the check finds a program started by an absolute path (other than through /usr/bin/env), or something it cannot
# read yet; what it does not see is under "Known limits" in claude-code/check-plugin-programs.sh. The 14 sources are in
# claude-code/plugins.nix, which the check's test reads too.
{ inputs }:
{ config, lib, pkgs, ... }:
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
      lib.imap1 (i: value: { name = "list entry ${toString i}"; inherit value; }) cfg.plugins
    else
      lib.mapAttrsToList lib.nameValuePair cfg.plugins;
  # The values that are not one of the trees above, compared by store path.
  unchecked = map (e: e.name) (lib.filter (e: !(builtins.elem (toString e.value) checkedPaths)) pluginEntries);
  names = set: lib.concatStringsSep ", " (lib.attrNames set);
  # The keys of programs.claude-code.settings that make Claude Code 2.1.337 run a command, or load a plugin, a
  # marketplace or an MCP server, read in its settings schema and its documentation (phase 2 plan, fact 15), one per
  # line; `env` among them, since it can set CLAUDE_CODE_SHELL_PREFIX, the program that wraps every command Claude Code
  # starts. Known limit, as for decision 8's check: the list holds for 2.1.337, and is read again in the schema and the
  # documentation of any newer Claude Code before this module installs it, since a key added since then would pass
  # unrefused.
  settingsKeys = [
    [ "additionalMarketplaces" ]
    [ "apiKeyHelper" ]
    [ "awsAuthRefresh" ]
    [ "awsCredentialExport" ]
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
    [ "policyHelper" ]
    [ "policyHelpers" ]
    [ "processWrapper" ]
    [ "proxyAuthHelper" ]
    [ "sandbox" "bwrapPath" ]
    [ "sandbox" "ripgrep" ]
    [ "sandbox" "socatPath" ]
    [ "sshHostCommands" ]
    [ "statusLine" ]
    [ "subagentStatusLine" ]
  ];
  settingsFound = map (p: "`${lib.concatStringsSep "." p}`") (lib.filter (p: lib.hasAttrByPath p cfg.settings) settingsKeys);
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
    # No plugin beyond these 14, and no MCP server, LSP server or skill through programs.claude-code (home-manager links
    # those outside decision 8's check), is added before the check handles its known limits (the user's decision of
    # 2026-12-15; claude-code/check-plugin-programs.sh, "Known limits").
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
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
nix-instantiate --parse "$R/claude-code.nix" >/dev/null && echo "parses"
git -C "$R" diff --stat -- claude-code.nix; git -C "$R" diff -- claude-code.nix
```
Expected: `parses`; "1 file changed, 112 insertions(+), 2 deletions(-)"; the diff shows only these changes: the module's arguments gain `config`; the `let` gains the bindings `plugins`, `cfg`, `checkedPaths`, `pluginEntries`, `unchecked`, `names`, `settingsKeys`, `settingsFound`, `rule`, `empty` and `unset`, with their comments; `plugins = lib.mapAttrs checked (…);` becomes `inherit plugins;`; and the list `assertions` is added. The `package` line and the other comments stay as they were.

- [ ] **Step 6: The assertions change no derivation**

The activation package of each configuration is evaluated at HEAD, whose module has no assertion yet, and in the working tree; both evaluations are light (`nix eval`).
```bash
R=/home/francois/Devel/nix/dothome
H=$(git -C "$R" rev-parse HEAD)
for c in fcaddet f_caddet; do
  a=$(nix eval --raw "git+file://$R?rev=$H#homeConfigurations.$c.activationPackage.drvPath" </dev/null) && b=$(nix eval --raw "git+file://$R#homeConfigurations.$c.activationPackage.drvPath" </dev/null) || { echo "COULD NOT RUN: cannot evaluate $c"; exit 2; }
  echo "$c at HEAD:          $a"; echo "$c in the work tree: $b"
  if [ "$a" = "$b" ]; then echo "SAME"; else echo "DIFFERENT: the assertions change the activation package of $c"; fi
done
```
Expected: for each configuration, two equal `/nix/store/…-home-manager-generation.drv` paths, then SAME (measured on 2026-12-16 at `81ca47c`, with the 16 assertions: `s97xn1lx…` for fcaddet, `3cwq1281…` for f_caddet). nix warns that the Git tree is dirty. A COULD NOT RUN stops the work (rule 3); a DIFFERENT stops it and goes to the user (rule 12).

- [ ] **Step 7: Green: the configurations build, and each plant is refused by its own assertion alone (heavy, in the background)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: the test of claude-code.nix's assertions, green" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "assertions: fcaddet and f_caddet build, and each plant is refused by its own assertion alone" -- "$R/scripts/test-claude-code-assertions.sh"
```
Run the last command with Bash `run_in_background: true`.

Expected:
1. The two "ok: … builds as declared" lines, with the paths of step 3.
2. For each plant, in the same order: its message, indented after "- " (for example "- programs.claude-code.agents holds planted-agents. dothome adds nothing through programs.claude-code that Claude Code would load or run beyond …"; the settings plant's names the 24 keys, each in backquotes), then "ok: plants.NAME refused by its assertion alone". The pluginsList plant's message names "list entry 1" where the plugins plant's names `claude-code-setup` ("… (compared by store path): list entry 1. dothome adds nothing …").
3. PASS "fcaddet and f_caddet build as declared, and the 17 plants are each refused by their own assertion alone (agents agentsDir commands commandsDir hooks hooksDir lspServers marketplaces mcpIntegration mcpServers outputStyles plugins pluginsList rules rulesDir settings skills)", and `heavy-job: done, status 0`.

- [ ] **Step 8: Commit `claude-code.nix`**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add claude-code.nix
git -C "$R" diff --cached --stat
git -C "$R" commit -m "claude-code.nix: assertions, nothing through programs.claude-code outside decision 8's check

The rule the module stated as a comment is now enforced, for every option of programs.claude-code that makes
home-manager link or start something (the user's decisions of 2026-12-16): the build refuses, each with its own
message, a value of programs.claude-code.plugins that is not one of the trees decision 8's check builds from
claude-code/plugins.nix (compared by store path); any MCP server, LSP server, skill, hook, agent, command, output
style, rule or marketplace, and any folder of hooks, agents, commands or rules, declared through
programs.claude-code; the MCP integration; and the keys of settings that make Claude Code 2.1.337 run a command, or
load a plugin, a marketplace or an MCP server. They change no derivation of fcaddet or f_caddet;
scripts/test-claude-code-assertions.sh passes. The undo of phase 2 keeps this commit (Phase-2-undo).

Phase-2-undo: keep
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
git -C "$R" log -1 --format='%(trailers:key=Phase-2-undo)'
```
Expected:
1. ` M claude-code.nix` only.
2. The stat names `claude-code.nix` only.
3. Nothing between the porcelain command after the commit and `porcelain-end`.
4. `Phase-2-undo: keep`, as at step 4; nothing there stops the work (rule 3).

- [ ] **Step 8a: The NixOS system's home-manager carries the 16 assertions, and none fails**

The system imports `homeModules.fcaddet` through its input `home-fcaddet`, so it gets the assertions at its next build (Task 10). This evaluation, with that input overridden by the commit of step 8 and nothing written (as Task 10, step 2 overrides it), shows now that the system declares nothing they refuse. It prints only a count and the messages of failed assertions; nix's own messages go to a file that is not printed, since they may quote `/etc/nixos` files (rule 5). The commit before it (`HEAD~1`) has no assertion: it is the control.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; E=$M/work/p2-system-assertions.err
for rev in "$(git -C "$R" rev-parse HEAD~1)" "$(git -C "$R" rev-parse HEAD)"; do
  r=$(nix eval --json --no-write-lock-file --override-input home-fcaddet "git+file://$R?rev=$rev" "/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois.assertions" --apply 'as: { ours = builtins.length (builtins.filter (a: builtins.match ".*decisions of 2026-12-16.*" a.message != null) as); failed = map (a: a.message) (builtins.filter (a: !a.assertion) as); }' </dev/null 2>"$E") || { echo "COULD NOT RUN: cannot evaluate the system's home-manager assertions at $rev; nix's messages are in $E, not printed, since they may quote /etc/nixos files"; exit 2; }
  echo "$rev: $r"
done
rm "$E" && echo "removed $E"
```
Expected: `HEAD~1`'s line ends with `{"failed":[],"ours":0}` and `HEAD`'s with `{"failed":[],"ours":16}`, then "removed …/work/p2-system-assertions.err" (measured on 2026-12-16 on a scratch clone at `81ca47c` with this task's two commits). A COULD NOT RUN stops the work and goes to the user (rule 3), with `$E` left for the user to read. Any other line stops it too and goes to the user (rule 12): a failed message there names what the system declares that the assertions refuse, and Task 10's system build would fail on it.

- [ ] **Step 9: Nineteen TEMPORARY mutations (heavy, in the background)**

Each mutation TEMPORARILY changes one line of a committed file, runs the test, which must FAIL naming what the change undoes, and restores the committed file in a `trap`, whatever happens. Sixteen make one assertion of `claude-code.nix` always hold, so its plant must build (both plants, for the plugins assertion); one leaves `statusLine` out of the module's list of settings keys, so the settings plant's refusal must lack it; two change the test set, so that its "exactly one" and "with that list" checks must fire. A failed restore ends the script with status 3 (`RESTORE FAILED`), and a file that differs from the commit before a mutation, or a line to change that is not in it exactly once, is COULD NOT RUN, nothing planted; any of these stops the series. In the planner's trial, with the line to change taken out of `claude-code.nix`, the plugins mutation gave COULD NOT RUN "the line to change is not in claude-code.nix exactly once; nothing is planted", then `restored: claude-code.nix equals the commit`, and status 2, as did `all`. Write `$M/work/p2-mutate-assertions.sh`:
```bash
#!/usr/bin/env bash
# TEMPORARY mutations for claude-code.nix's assertions (phase 2 plan, Task 5a). Each one changes one line of a committed
# file, runs the test, which must FAIL naming what the change undoes, and restores the committed file whatever happens.
# The file must come back byte-identical to the commit, or the script ends with status 3 (RESTORE FAILED); a file that
# differs from the commit before the change is COULD NOT RUN, nothing planted.
#   ASSERTION   one of the sixteen below: that assertion of claude-code.nix always holds, so its plant must build (both
#               plugins plants for plugins)
#   statusLine  the module's list of settings keys loses `statusLine`: the settings plant's refusal must lack it
#   two         the test set's mcpServers plant also declares an LSP server: the test must see two failed assertions
#   other       the test set's mcpIntegration plant gives the switch a string: the test must see a failure that is no
#               failed assertion
#   all         the nineteen above, in that order, each run by this script on its own; the first that does not end as
#               expected stops the rest
set -euo pipefail
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
assertions="plugins mcpServers lspServers skills mcpIntegration hooks hooksDir agents agentsDir commands commandsDir outputStyles rules rulesDir marketplaces settings"
usage="usage: p2-mutate-assertions.sh ASSERTION|statusLine|two|other|all, ASSERTION one of: $assertions"
[ $# -eq 1 ] || { echo "$usage" >&2; exit 2; }
if [ "$1" = all ]; then
  for m in $assertions statusLine two other; do
    echo "== mutation $m"
    "$0" "$m"
  done
  echo "all nineteen mutations ended as expected"
  exit 0
fi
f=claude-code.nix
new='      assertion = true; # TEMPORARY mutation'
text="1 problem(s) with claude-code.nix's assertions: plants.$1 builds: no assertion refused it"
case $1 in
  plugins) old='      assertion = unchecked == [ ];'
    text="2 problem(s) with claude-code.nix's assertions: plants.plugins builds: no assertion refused it; plants.pluginsList builds: no assertion refused it" ;;
  skills) old='      assertion = cfg.skills == { };' ;;
  mcpIntegration) old='      assertion = !cfg.enableMcpIntegration;' ;;
  settings) old='      assertion = settingsFound == [ ];' ;;
  mcpServers | lspServers | hooks | agents | commands | outputStyles | rules | marketplaces)
    old="    (empty \"$1\")"
    new="    (empty \"$1\" // { assertion = true; }) # TEMPORARY mutation" ;;
  hooksDir | agentsDir | commandsDir | rulesDir)
    old="    (unset \"$1\")"
    new="    (unset \"$1\" // { assertion = true; }) # TEMPORARY mutation" ;;
  statusLine)
    old='    [ "statusLine" ]'
    new='    # TEMPORARY mutation: [ "statusLine" ] left out'
    text="1 problem(s) with claude-code.nix's assertions: plants.settings: its message does not hold \"\`statusLine\`\"" ;;
  two)
    f=scripts/test-claude-code-assertions.nix
    old='      starts = "programs.claude-code.mcpServers holds ";'
    new='      module.programs.claude-code.lspServers.planted-two.command = "planted"; # TEMPORARY mutation\n'"$old"
    text="1 problem(s) with claude-code.nix's assertions: plants.mcpServers fails 2 assertions, not one" ;;
  other)
    f=scripts/test-claude-code-assertions.nix
    old='      module.programs.claude-code.enableMcpIntegration = true;'
    new='      module.programs.claude-code.enableMcpIntegration = "yes"; # TEMPORARY mutation'
    text="1 problem(s) with claude-code.nix's assertions: plants.mcpIntegration fails, but not with a failed assertion" ;;
  *) echo "$usage" >&2; exit 2 ;;
esac
git -C "$R" diff --quiet HEAD -- "$f" || { echo "COULD NOT RUN: $f differs from the commit before the mutation; nothing is planted" >&2; exit 2; }
bak="$M/work/p2-mutate-assertions.committed"
cp "$R/$f" "$bak"
trap 'cp "$bak" "$R/$f"; if git -C "$R" diff --quiet HEAD -- "$f"; then echo "restored: $f equals the commit"; else echo "RESTORE FAILED: $f differs from the commit" >&2; exit 3; fi' EXIT
awk -v old="$old" -v new="$new" '$0 == old { print new; n++; next } { print } END { exit (n == 1 ? 0 : 3) }' "$bak" \
  >"$M/work/p2-mutate-assertions.mutated" || { echo "COULD NOT RUN: the line to change is not in $f exactly once; nothing is planted" >&2; exit 2; }
cp "$M/work/p2-mutate-assertions.mutated" "$R/$f"
echo "planted lines in $f: $(grep -c 'TEMPORARY mutation' "$R/$f")"
"$R/scripts/run-check.sh" "$M/phase-2.log" "assertions, mutation $1: the test with $f TEMPORARILY changed" --expect 1 --expect-text "$text" -- "$R/scripts/test-claude-code-assertions.sh"
```
Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/p2-mutate-assertions.sh"; bash -n "$M/work/p2-mutate-assertions.sh" && echo "syntax ok"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: the test of claude-code.nix's assertions, nineteen TEMPORARY mutations" --eta 15 --uses cpu -- "$M/work/p2-mutate-assertions.sh" all
```
Run the last command with Bash `run_in_background: true`. Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
git -C "$R" status --porcelain; echo "porcelain-end"
[ -z "$(git -C "$R" status --porcelain)" ] && rm "$M/work/p2-mutate-assertions.sh" "$M/work/p2-mutate-assertions.committed" "$M/work/p2-mutate-assertions.mutated" && echo "removed"
```
Expected:
1. `syntax ok`.
2. For each of the 16 assertions, in the order of the script's list (plugins, mcpServers, lspServers, skills, mcpIntegration, hooks, hooksDir, agents, agentsDir, commands, commandsDir, outputStyles, rules, rulesDir, marketplaces, settings): "== mutation NAME", `planted lines in claude-code.nix: 1`, then the test's output: the two configurations build, and every plant is refused as in step 7 except that assertion's, which shows an indented "built: …" line and WRONG "plants.NAME builds: no assertion refused it"; then FAIL "1 problem(s) with claude-code.nix's assertions: plants.NAME builds: no assertion refused it", `as expected`, and `restored: claude-code.nix equals the commit`. For plugins, both its plants build: FAIL "2 problem(s) with claude-code.nix's assertions: plants.plugins builds: no assertion refused it; plants.pluginsList builds: no assertion refused it" (measured in the trial).
3. "== mutation statusLine": `planted lines in claude-code.nix: 1`; the settings plant's message names 23 keys, without `` `statusLine` ``, then WRONG "plants.settings: its message does not hold "`statusLine`""; FAIL "1 problem(s) with claude-code.nix's assertions: plants.settings: its message does not hold "`statusLine`"", `as expected`, and `restored: claude-code.nix equals the commit`.
4. "== mutation two": `planted lines in scripts/test-claude-code-assertions.nix: 1`; the mcpServers plant shows two messages, its own and the LSP server's, then WRONG "plants.mcpServers fails 2 assertions, not one"; FAIL "1 problem(s) with claude-code.nix's assertions: plants.mcpServers fails 2 assertions, not one", `as expected`, and `restored: scripts/test-claude-code-assertions.nix equals the commit`.
5. "== mutation other": the same, with nix's type error indented ("A definition for option `programs.claude-code.enableMcpIntegration' is not of type `boolean'") and WRONG "plants.mcpIntegration fails, but not with a failed assertion".
6. "all nineteen mutations ended as expected", and `heavy-job: done, status 0`.
7. Nothing between the porcelain command and `porcelain-end`, then `removed`.

`RESTORE FAILED`, a COULD NOT RUN, a NOT AS EXPECTED, or no "all nineteen mutations ended as expected" stops the work and goes to the user (rule 3); the three files are then kept.

- [ ] **Step 10: Review (rule 12), report to the user, and go on to Task 5b**

This review covers steps 5 to 9: their lines of `$L`, the outputs of steps 5, 6, 8a and 9, and `git show` of the module commit (step 8). The test commit had its own review at step 4a. A fix commit carries the line `Phase-2-undo: keep`, as this task's introduction says.

### Task 5b: plugin-guard, dothome's own plugin, warns about plugins outside decision 8's check (the user's decisions of 2026-12-16)

**Files:**
- Create: `scripts/test-plugin-guard.nix`, `scripts/test-plugin-guard.sh` (the test)
- Create: `claude-code/plugin-guard/.claude-plugin/plugin.json`, `claude-code/plugin-guard/hooks/hooks.json`, `claude-code/plugin-guard/hooks/rows.jq` and `claude-code/plugin-guard/hooks/session-start` (the plugin), `claude-code/plugin-guard.nix` (its build)
- Modify: `claude-code/plugins.nix` (plugin-guard, the 15th plugin), `scripts/check-plugin-list.sh` (the mode `steady`), `scripts/test-plugin-programs.sh` (15 plugins); comments in `claude-code.nix` and `scripts/test-plugin-programs.nix`
- Records: `$P2/declared-plugins.txt` (step 7), `$P2/guard-cost.txt` (step 10; Task 14, step 1 adds its second line)
- Throwaway: `$M/work/p2-guard-names-fcaddet.txt` and `-f_caddet.txt` (step 7); `$M/work/p2-mutate-guard.sh`, with the copies it makes, `$M/work/p2-mutate-guard.committed` and `.mutated` (step 9); `$M/work/p2-guard-runtime.sh` and its scratch home `$M/work/p2-guard-home` (step 10)

The user chose on 2026-12-16, among the guard options reported that day, options 1 and 2: a check run from a terminal, `scripts/check-plugin-list.sh steady`, and a SessionStart hook in a 15th plugin that dothome owns, plugin-guard. There is no `/etc/nixos` change: option 3, managed settings, is left out, and its form 3b is recorded in "Choices" (choice 14). Both apply one rule, `claude-code/plugin-guard/hooks/rows.jq`, to what `claude plugin list --json` prints, with the names of the plugins dothome declares. In Claude Code 2.1.337 that list has one row per install record of `installed_plugins.json` (listed even when its marketplace is gone), then the session's plugins, the plugins synced from claude.ai, the skills-directory plugins, error rows and the built-in plugins. By the row's source, the text after the last `@` of its id:
- allowed: the built-in plugins (`@builtin`), the plugins synced from claude.ai (`@synced`: plugins the user enabled on claude.ai, downloaded to `~/.claude/plugins/synced`, which load in every session; the user's decision of 2026-12-16, whose known limit choice 14 records), and `rust-analyzer-lsp@claude-plugins-official`, at any scope and in any number of projects;
- allowed: each declared plugin's skills-directory row (`NAME@skills-dir`) at user scope, the folder home-manager links in `~/.claude/skills`;
- a problem: any other marketplace plugin, enabled or not, one of dothome's own names included; a skills-directory plugin dothome does not declare, or a second copy of a declared one at another scope (a project's `.claude/skills`); a plugin of `--plugin-dir` or `--plugin-url` (`@inline`); a row whose id names no source;
- a problem: a declared plugin without exactly one skills-directory row at user scope, enabled and without an error. plugin-guard's own row is among them, so option 1 checks that the guard itself is loaded.

The hook warns and never stops the session (the user's choice). It always ends with status 0 and writes nothing on stderr. When all is well it prints nothing, so the session's context gets nothing from it; otherwise it prints one JSON object, `{"systemMessage": TEXT}`, which Claude Code shows to the user. TEXT names plugin ids, scopes and reasons only, never an error text, a path, a project or a setting: the rule builds each line from the row's id and scope alone, and the test plants a secret in every other field of a row and on the stand-in's stderr. When the hook cannot check (`claude plugin list` fails, prints what it cannot read, or runs out of time), TEXT says so ("could not run: …; no plugin was checked"). Its time: `claude plugin list --json` took 0.57 to 0.63 s here (ten runs on 2026-12-16, measured for the choice of the guard). The hook gives it 8 s, more than ten times that, through coreutils' `timeout -k 1`, which sends TERM at 8 s and KILL 1 s later, since Claude Code installs TERM handlers and may outlive a TERM; `hooks.json` gives the hook 10 s, and 8 + 1 < 10, so that the hook still has the time to say that it gave up (status 124, or 137 after the KILL) before Claude Code would stop it. A fix that changes the limit (`limit` in plugin-guard's entry of `claude-code/plugins.nix`, 8 by default in `claude-code/plugin-guard.nix`) keeps the limit and that second below the 10 s of `hooks.json`: the test checks it, and step 9's mutation `grace` shows that the check can fail. A session's start waits for the hook; step 10 times it in a scratch home, and Task 14, step 1, right after `steady`, in the user's home after the switch. Claude Code runs SessionStart hooks when a session starts, and also when it resumes, is cleared (`/clear`), is compacted or is forked (the sources of a SessionStart hook's input in 2.1.337), so the hook runs then too. `claude plugin list` starts no session and runs no SessionStart hook, so the hook never calls itself.

The hook runs only programs given by their store paths, written in when `claude-code/plugin-guard.nix` builds it: the claude that `programs.claude-code.package` installs, so that it reads the list of that Claude Code (2.1.337), jq and `timeout`. Only bash comes from PATH, through `#!/usr/bin/env bash`, as decision 8 wants. plugin-guard is a plugin of `claude-code/plugins.nix`, so it goes through decision 8's check and is accepted by Task 5a's assertion 1 like every plugin, and decision 8's check test builds it with the 14 others. It has one hook command, `${CLAUDE_PLUGIN_ROOT}/hooks/session-start`, and one file with a `#!` line, that one: none of the check's known limits applies to it. Its names are `builtins.attrNames` of the 14 upstream plugins of `plugins.nix`, and its own, so a plugin added there later is in them. This task leaves `claude-code/check-plugin-programs.sh` as it is, its comment "no plugin beyond the 14" included: that file is part of the check, so any change of it would give every checked plugin a new store path, and the undo's check of this task's commits would refuse them ("Undo, by stage"). The exception is recorded in `claude-code.nix`'s comment instead.

This task adds a 15th plugin, which the rule of 2026-12-15, "no plugin beyond these 14", does not allow as written. The user agreed on 2026-12-16 to a 15th plugin that dothome owns, and the lead of this work decided the same day, under the user's delegation ("I let you decide"), that plugin-guard is the one exception to that rule: its one hook command has no chain and no wrapper, so decision 8's check, which stays pinned to Claude Code 2.1.337 as it is, reads it as it stands. The spec records it at `4056866`, in decision 8's rule and decision 14 ("Spec conflicts").

An undo keeps plugin-guard (decided the same way, the same day). Both commits of this task end with the line `Phase-2-undo: keep`, just before rule 6's two closing lines, as Task 5a's do, and "The reverts" of "Undo, by stage" leave them out after checking each: it changes only plugin-guard's files (the folder `claude-code/plugin-guard`, `claude-code/plugin-guard.nix`, `claude-code/plugins.nix`, `claude-code.nix`, `scripts/check-plugin-list.sh`, `scripts/test-plugin-guard.nix` and `.sh`, and decision 8's check test, `scripts/test-plugin-programs.nix` and `.sh`, which this task changes), and, with the same stand-in for plugin-guard on both sides (an empty folder, `pkgs.emptyDirectory`, as `programs.claude-code.plugins.plugin-guard`, the assertions off for that comparison only), the activation package of each configuration is the same as at its parent: what it changes in what is built is plugin-guard alone, and a definition that plugin-guard's presence would wake shows on both sides. Any fix of plugin-guard, after one of this task's reviews or later, carries the same line and keeps to the same limits, or the undo refuses it (COULD NOT RUN), and a fix that needs more stops the work and goes to the user (rule 12). After Task 9c, a fix that changes `claude-code/plugins.nix` keeps to plugin-guard's own lines there (its comment, `package` and its entry), which are at least three unchanged lines from each of Task 9c's three changes: a kept change of a line next to one of them makes the undo's revert of Task 9c stop on a conflict (measured, "Undo, by stage").

Each new session pays for the guard, and so does each resume, `/clear` or compaction: one `claude plugin list --json` and one jq, about 0.6 s by the measure above, taken in the user's home (step 10 times the hook in a scratch home, and Task 14, step 1 in the user's home after the switch). That command also sends Claude Code's telemetry event for it, unless telemetry is off, as any `claude plugin list` does. Sessions that other programs start pay it too: security-guidance's commit reviewer starts a Claude Code session that loads the user's plugins (Task 14, step 6 records them).

The test follows Task 5a's: a Nix test set evaluated through the configuration, `homeConfigurations.fcaddet`, never a copy, and a driver with three outcomes. It checks that fcaddet declares plugin-guard, that plugin-guard runs fcaddet's claude (`programs.claude-code.finalPackage`), that its names are exactly the plugins fcaddet declares, and that its time limit, with the 1 s `timeout` waits before its KILL, ends before the timeout of the `hooks.json` it is built with. Its twenty cases each build plugin-guard as fcaddet declares it, through decision 8's check, with plugin-guard's `claude` replaced through `override` by a stand-in that prints one form of the plugin list, or fails. In each case the hook, run by its path with only bash's folder on PATH, must end with status 0, write nothing on stderr, print nothing for a clean list and otherwise exactly the case's systemMessage, and never print the planted secret; and `check-plugin-list.sh steady`, with the stand-in as `claude`, must give PASS, FAIL with the case's lines, or COULD NOT RUN. Step 9's seven TEMPORARY mutations show that the cases and that check can fail. Step 10 runs the plugin under Claude Code itself, in a scratch home.

Measured on 2026-12-16, in the planner's trials on a scratch clone of dothome at `81ca47c` after Task 5a's two commits: the red run took a second, step 6's three tests 65 seconds (68 seconds when measured again without the change of `claude-code/check-plugin-programs.sh` that an earlier form of this task made, 72 seconds, under the lock, with an earlier form's hook and test, and 71 seconds with this form's), step 7 20 seconds, and step 9's seven mutations 3.2 minutes. Step 7a runs Claude Code, which the planner may not run: its expected lines below are what the code prints, not measured. Step 10 ran under Claude Code 2.1.337 in the lead of this work's trial, on an earlier form of this task (step 10 gives the result).

- [ ] **Step 1: Write `scripts/test-plugin-guard.nix`**

```nix
# The test set of scripts/test-plugin-guard.sh, the test of plugin-guard, dothome's own plugin, and of
# scripts/check-plugin-list.sh steady (the user's decisions of 2026-12-16). It reads dothome's working tree (no ?rev=),
# and it builds plugin-guard as homeConfigurations.fcaddet declares it, through claude-code.nix and decision 8's check,
# never a copy: each case is that value with one argument of plugin-guard's own derivation changed through callPackage's
# override, `claude`, a stand-in that prints the case's list (or fails, for the cases where the hook cannot check).
#   guard        plugin-guard as declared
#   cases.CASE   plugin-guard as declared, with the case's stand-in for claude (and a time limit of 1 s for `slow`)
#   index        what the test reads: the guard's names, claude and time limit, whether they are the configuration's,
#                bash's folder, and for each case its output, its stand-in, and what the hook and steady must say
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${builtins.currentSystem};
  inherit (pkgs) lib;
  cfg = dothome.homeConfigurations.fcaddet.config.programs.claude-code;
  # null while fcaddet declares no plugin-guard: the index then says so, and nothing else.
  guard = cfg.plugins.plugin-guard or null;
  names = guard.names;
  # A plugin dothome declares, other than plugin-guard, derived so that this file names none of them.
  first = builtins.head (lib.remove "plugin-guard" names);
  # plugin-guard as declared, with its own derivation's arguments changed.
  withArgs = args: guard.override (old: { src = old.src.override args; });
  stand-in =
    case: body:
    pkgs.writeShellScript "planted-claude-${case}" ''
      [ "$*" = "plugin list --json" ] || { echo "planted claude: unexpected arguments: $*" >&2; exit 9; }
      ${body}
    '';
  # The rows of a list, as Claude Code 2.1.337 prints them; the clean list holds one of each allowed kind.
  own = n: {
    id = "${n}@skills-dir";
    version = "1.0.0";
    scope = "user";
    enabled = true;
    installPath = "/planted/home/.claude/skills/${n}";
  };
  rust = scope: extra: {
    id = "rust-analyzer-lsp@claude-plugins-official";
    version = "1.0.0";
    inherit scope;
    enabled = true;
    installPath = "/planted/cache/rust-analyzer-lsp";
  } // extra;
  allowed = [
    (rust "user" { })
    (rust "project" { projectPath = "/planted/project-1"; })
    (rust "project" { projectPath = "/planted/project-2"; })
    (rust "local" { projectPath = "/planted/project-3"; })
    { id = "cc-plugin-you-should-know@builtin"; version = "unknown"; scope = "user"; enabled = true; }
    { id = "anthropic-skills@synced"; version = "1.0.0"; scope = "synced"; enabled = true; installPath = "/planted/synced"; }
  ];
  clean = map own names ++ allowed;
  # The rows without the first plugin's own row.
  others = map own (lib.remove first names) ++ allowed;
  market = id: scope: enabled: { inherit id scope enabled; version = "1.0.0"; installPath = "/planted/cache/x"; };
  prefix = "plugin-guard: Claude Code lists a plugin outside dothome's decision 8 check, or one of dothome's plugins is not loaded: ";
  suffix = ". The same lines: dothome's scripts/check-plugin-list.sh steady.";
  # A case with a list: the lines of rows.jq it must give, sorted as rows.jq sorts them (by code point).
  listCase = rows: lines: {
    inherit rows;
    lines = lib.sort lib.lessThan lines;
    message = if lines == [ ] then null else prefix + lib.concatStringsSep "; " (lib.sort lib.lessThan lines) + suffix;
    steady = if lines == [ ] then "pass" else "fail";
  };
  cannot = "plugin-guard: could not run: ";
  noCheck = "; no plugin was checked";
  specs = {
    clean = listCase clean [ ];
    reinstalled = listCase (clean ++ [ (market "${first}@claude-plugins-official" "user" true) ]) [
      "${first}@claude-plugins-official (user scope): a marketplace plugin outside decision 8's check"
    ];
    otherMarketplace = listCase (clean ++ [ (market "planted@planted-marketplace" "project" false // { projectPath = "/planted/p"; }) ]) [
      "planted@planted-marketplace (project scope): a marketplace plugin outside decision 8's check"
    ];
    rustElsewhere = listCase (clean ++ [ (market "rust-analyzer-lsp@planted-marketplace" "user" true) ]) [
      "rust-analyzer-lsp@planted-marketplace (user scope): a marketplace plugin outside decision 8's check"
    ];
    hidden = listCase (others ++ [ (own first // { enabled = false; errors = [ "Not loaded: planted" ]; }) ]) [
      "${first}@skills-dir: not loaded"
    ];
    disabled = listCase (others ++ [ (own first // { enabled = false; }) ]) [ "${first}@skills-dir: disabled" ];
    withError = listCase (others ++ [ (own first // { errors = [ "planted" ]; }) ]) [
      "${first}@skills-dir: enabled, with an error"
    ];
    missing = listCase (lib.filter (r: r.id != "plugin-guard@skills-dir") clean) [ "plugin-guard@skills-dir: not listed" ];
    twice = listCase (clean ++ [ (own first) ]) [ "${first}@skills-dir: listed 2 times at user scope" ];
    projectCopy = listCase (clean ++ [ (own first // { scope = "project"; }) ]) [
      "${first}@skills-dir (project scope): a second copy of one of dothome's plugins"
    ];
    undeclared = listCase (clean ++ [ (own "planted") ]) [
      "planted@skills-dir (user scope): a skills-directory plugin dothome does not declare"
    ];
    inline = listCase (clean ++ [ { id = "planted@inline"; version = "1.0.0"; scope = "session"; enabled = true; installPath = "/planted"; } ]) [
      "planted@inline (session scope): a plugin of --plugin-dir or --plugin-url"
    ];
    noSource = listCase (clean ++ [ { id = "inline[planted]"; version = "unknown"; scope = "session"; enabled = false; installPath = ""; errors = [ "planted" ]; } ]) [
      "inline[planted] (session scope): a row whose id names no source"
    ];
    # Text a warning must not carry: an error, paths, a project and an MCP server of a listed plugin.
    leak = listCase (clean ++ [
      (market "planted@planted-marketplace" "project" true // {
        projectPath = "/PLANTED-SECRET/project";
        installPath = "/PLANTED-SECRET/install";
        errors = [ "PLANTED-SECRET in an error" ];
        mcpServers.PLANTED-SECRET = { };
      })
    ]) [ "planted@planted-marketplace (project scope): a marketplace plugin outside decision 8's check" ];
    two = listCase (lib.filter (r: r.id != "plugin-guard@skills-dir") clean ++ [ (market "${first}@claude-plugins-official" "user" true) ]) [
      "${first}@claude-plugins-official (user scope): a marketplace plugin outside decision 8's check"
      "plugin-guard@skills-dir: not listed"
    ];
    # The cases where the hook cannot check; steady says COULD NOT RUN, except for `slow` (steady has no time limit).
    fails = {
      body = ''echo "PLANTED-SECRET on stderr" >&2; exit 3'';
      message = cannot + "`claude plugin list --json` ended with status 3 (124 or 137 when it took over ${toString guard.limit} s)" + noCheck;
      steady = "could-not-run";
    };
    empty = {
      body = "exit 0";
      message = cannot + "`claude plugin list --json` printed what it cannot read" + noCheck;
      steady = "could-not-run";
    };
    notJson = {
      body = ''echo "PLANTED-SECRET is not JSON"'';
      message = cannot + "`claude plugin list --json` printed what it cannot read" + noCheck;
      steady = "could-not-run";
    };
    notList = {
      body = ''echo '{"id": "PLANTED-SECRET@planted"}' '';
      message = cannot + "`claude plugin list --json` printed what it cannot read" + noCheck;
      steady = "could-not-run";
    };
    # Its stand-in ignores TERM, as Claude Code may: only timeout's KILL, 1 s after the limit, ends it (status 137).
    slow = {
      body = "trap '' TERM; exec ${pkgs.coreutils}/bin/sleep 30";
      limit = 1;
      message = cannot + "`claude plugin list --json` ended with status 137 (124 or 137 when it took over 1 s)" + noCheck;
      steady = null;
    };
  };
  claudeOf =
    case: s:
    if s ? rows then
      stand-in case "exec ${pkgs.coreutils}/bin/cat ${pkgs.writeText "planted-list-${case}.json" (builtins.toJSON s.rows)}"
    else
      stand-in case s.body;
  cases = lib.mapAttrs (
    case: s: withArgs ({ claude = "${claudeOf case s}"; } // lib.optionalAttrs (s ? limit) { inherit (s) limit; })
  ) specs;
in
{
  inherit guard cases;
  index = if guard == null then { hasGuard = false; } else {
    hasGuard = true;
    inherit names;
    inherit (guard) claude limit;
    # The guard runs the Claude Code the configuration installs, and knows every plugin it declares.
    claudeIsInstalled = guard.claude == "${cfg.finalPackage}/bin/claude";
    namesAreDeclared = lib.sort lib.lessThan names == builtins.attrNames cfg.plugins;
    guardOut = "${guard}";
    bashFolder = "${pkgs.bash}/bin";
    cases = lib.mapAttrs (case: s: {
      out = "${cases.${case}}";
      claude = "${claudeOf case s}";
      inherit (s) message steady;
      lines = s.lines or [ ];
    }) specs;
  };
}
```

- [ ] **Step 2: Write `scripts/test-plugin-guard.sh`**

```bash
#!/usr/bin/env bash
# The test of plugin-guard, dothome's own plugin (claude-code/plugin-guard and claude-code/plugin-guard.nix), and of
# scripts/check-plugin-list.sh steady: both apply one rule, claude-code/plugin-guard/hooks/rows.jq (the user's decisions
# of 2026-12-16). With the test set of scripts/test-plugin-guard.nix:
# - homeConfigurations.fcaddet declares plugin-guard; it runs the claude that configuration installs, and it is given
#   the names of every plugin that configuration declares, its own included;
# - plugin-guard, as declared and once per case with the case's stand-in for claude, builds through decision 8's check;
# - the time limit of plugin-guard as declared, with the 1 s that timeout waits before its KILL, ends before the
#   timeout of the hooks.json it was built with, so that the hook can still say it gave up before Claude Code stops it;
# - for each case, the hook, run by its path as Claude Code runs it, with only bash's folder on PATH and nothing else in
#   its environment: it holds the case's stand-in, ends with status 0, writes nothing on stderr, prints nothing when the
#   list is clean and otherwise one line, {"systemMessage": TEXT}, TEXT being exactly the case's message; no output of
#   the hook holds PLANTED-SECRET, which the cases put where a warning must not take text from (an error, a path, a
#   project, an MCP server, the stand-in's stderr);
# - check-plugin-list.sh steady, with the same stand-in as `claude` on PATH and the same names: PASS for a clean list,
#   FAIL with exactly the case's lines (each after "WRONG: ") otherwise, COULD NOT RUN when the list cannot be read.
# Usage: test-plugin-guard.sh (no argument). PASS names the cases; FAIL counts the problems and names each.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-plugin-guard.sh (no argument)"
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
need_jq
make_workdir
SET=$REPO_ROOT/scripts/test-plugin-guard.nix
IDX=$WORK/index.json
# The test set's size, one case per form of list it plants: the guard below and the PASS line use it.
expected_cases=20

# The index evaluates first: an evaluation error there is COULD NOT RUN, never a verdict.
nix eval --impure --json --file "$SET" --argstr repo "$REPO_ROOT" index >"$IDX" 2>"$WORK/eval.log" \
  || { tail -n 20 "$WORK/eval.log" | sed 's/^/    /' >&2; could_not_run "cannot evaluate the index of $SET"; }
[ "$(jq -r '.hasGuard' "$IDX")" = true ] || fail "homeConfigurations.fcaddet declares no plugin plugin-guard"

problems=()
wrong() { echo "WRONG: $*"; problems+=("$*"); }
jq -r '.cases | keys[]' "$IDX" >"$WORK/cases" || could_not_run "cannot read the cases from the index"
mapfile -t cases <"$WORK/cases"
[ "${#cases[@]}" -eq "$expected_cases" ] || could_not_run "the test set has ${#cases[@]} cases, not $expected_cases"
jq -r '.names[]' "$IDX" >"$WORK/names" || could_not_run "cannot read plugin-guard's names from the index"
claude=$(jq -r '.claude' "$IDX") && bash_folder=$(jq -r '.bashFolder' "$IDX") && guard_out=$(jq -r '.guardOut' "$IDX") \
  || could_not_run "cannot read the index"
[ "$(jq -r '.claudeIsInstalled' "$IDX")" = true ] \
  || wrong "plugin-guard runs $claude, not the claude of fcaddet's programs.claude-code.finalPackage"
[ "$(jq -r '.namesAreDeclared' "$IDX")" = true ] \
  || wrong "plugin-guard's names ($(paste -sd ' ' "$WORK/names")) are not the plugins fcaddet declares"

# plugin-guard as declared and every case, in one build: each through decision 8's check.
attrs=(guard)
for c in "${cases[@]}"; do attrs+=("cases.$c"); done
if ! nix build --no-link --impure --file "$SET" --argstr repo "$REPO_ROOT" "${attrs[@]}" 2>"$WORK/build.log"; then
  tail -n 30 "$WORK/build.log" | sed 's/^/    /'
  fail "plugin-guard, as declared or in a case, does not build through decision 8's check (above)"
fi
[ "$(grep -cF -- "$claude" "$guard_out/hooks/session-start")" -eq 1 ] \
  || wrong "the hook of plugin-guard as declared does not name $claude exactly once"
cmp -s "$WORK/names" "$guard_out/hooks/declared-plugins" \
  || wrong "the hook's declared-plugins is not the names of the index"
limit=$(jq -r '.limit' "$IDX") && hook_timeout=$(jq -r '.hooks.SessionStart[0].hooks[0].timeout' "$guard_out/hooks/hooks.json") \
  || could_not_run "cannot read plugin-guard's time limit or hooks.json's timeout"
[[ $limit =~ ^[0-9]+$ && $hook_timeout =~ ^[0-9]+$ ]] \
  || could_not_run "plugin-guard's time limit ($limit) or hooks.json's timeout ($hook_timeout) is not a whole number of seconds"
[ $((limit + 1)) -lt "$hook_timeout" ] \
  || wrong "plugin-guard's time limit, $limit s, and timeout's 1 s before its KILL do not end before hooks.json's timeout, $hook_timeout s"

checked=()
for c in "${cases[@]}"; do
  jq -r --arg c "$c" '.cases[$c] | .out, .claude, .steady' "$IDX" >"$WORK/case" \
    && jq -r --arg c "$c" '.cases[$c].lines[]' "$IDX" >"$WORK/$c.lines" \
    || could_not_run "cannot read the case $c from the index"
  { read -r out && read -r stand_in && read -r steady; } <"$WORK/case" || could_not_run "the index's case $c is short"
  hook=$out/hooks/session-start
  # The case's stand-in must have reached the hook, or the hook would run the configuration's claude.
  if [ "$(grep -cF -- "$stand_in" "$hook")" -ne 1 ] || grep -qF -- "$claude" "$hook"; then
    wrong "$c: the hook does not run the case's stand-in alone; not run"
    continue
  fi
  issues=()
  if env -i PATH="$bash_folder" "$hook" >"$WORK/$c.out" 2>"$WORK/$c.err" </dev/null; then st=0; else st=$?; fi
  [ "$st" -eq 0 ] || issues+=("the hook ended with status $st")
  [ ! -s "$WORK/$c.err" ] || issues+=("the hook wrote on stderr: $(head -c 300 "$WORK/$c.err")")
  ! grep -qF PLANTED-SECRET "$WORK/$c.out" "$WORK/$c.err" || issues+=("the hook's output holds PLANTED-SECRET")
  if [ "$(jq -r --arg c "$c" '.cases[$c].message == null' "$IDX")" = true ]; then
    [ ! -s "$WORK/$c.out" ] || issues+=("the hook printed on a clean list: $(head -c 300 "$WORK/$c.out")")
  else
    same=$(jq -n --arg c "$c" --slurpfile idx "$IDX" --rawfile got "$WORK/$c.out" \
      '($got | try ([splits("\n")] | map(select(. != "")) | map(fromjson)) catch null) as $v
       | $v == [{systemMessage: $idx[0].cases[$c].message}] and ($got | endswith("\n")) and ($got | split("\n") | length) == 2') \
      || could_not_run "jq could not compare the output of case $c"
    [ "$same" = true ] || issues+=("the hook's output is not one line, {\"systemMessage\": the case's message}: $(head -c 600 "$WORK/$c.out")")
  fi
  # check-plugin-list.sh steady, with the stand-in as claude.
  if [ "$steady" != null ]; then
    mkdir -p "$WORK/bin-$c" && ln -s "$stand_in" "$WORK/bin-$c/claude" || could_not_run "cannot make the stand-in's folder"
    if PATH="$WORK/bin-$c:$PATH" "$REPO_ROOT/scripts/check-plugin-list.sh" steady "$WORK/names" >"$WORK/$c.steady" 2>&1; then
      sst=0
    else
      sst=$?
    fi
    case $steady in pass) want=0 ;; fail) want=1 ;; *) want=2 ;; esac
    [ "$sst" -eq "$want" ] || issues+=("check-plugin-list.sh steady ended with status $sst, not $want: $(tail -n 3 "$WORK/$c.steady")")
    sed -n 's/^WRONG: //p' "$WORK/$c.steady" >"$WORK/$c.wrong"
    cmp -s "$WORK/$c.wrong" "$WORK/$c.lines" \
      || issues+=("check-plugin-list.sh steady's WRONG lines are not the case's lines: $(paste -sd '|' "$WORK/$c.wrong")")
  fi
  if [ "${#issues[@]}" -eq 0 ]; then
    echo "ok: $c"
    checked+=("$c")
  else
    for i in "${issues[@]}"; do wrong "$c: $i"; done
  fi
done

if [ "${#problems[@]}" -eq 0 ]; then
  [ "${#checked[@]}" -eq "$expected_cases" ] || could_not_run "no problem found, yet ${#checked[@]} of $expected_cases cases were checked"
  pass "plugin-guard is declared as it must be, builds through decision 8's check, and its hook and check-plugin-list.sh steady give what each of the $expected_cases cases must give (${checked[*]})"
fi
all=""
for p in "${problems[@]}"; do all="${all:+$all; }$p"; done
fail "${#problems[@]} problem(s) with plugin-guard: $all"
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/scripts/test-plugin-guard.sh"
bash -n "$R/scripts/test-plugin-guard.sh" && echo "syntax ok"
nix-instantiate --parse "$R/scripts/test-plugin-guard.nix" >/dev/null && echo "parses"
```
Expected: `syntax ok`, then `parses`.

- [ ] **Step 3: Red: fcaddet declares no plugin-guard yet**

The test reads the working tree, so it runs before its files are committed. Its first check fails before any build, so it is light.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "red: plugin-guard: fcaddet declares no plugin-guard yet" --expect 1 --expect-text "FAIL: homeConfigurations.fcaddet declares no plugin plugin-guard" -- "$R/scripts/test-plugin-guard.sh"
```
Expected: FAIL "homeConfigurations.fcaddet declares no plugin plugin-guard", then `as expected`.

- [ ] **Step 4: Commit the test**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add scripts/test-plugin-guard.nix scripts/test-plugin-guard.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: the test of plugin-guard, before plugin-guard

plugin-guard is dothome's own plugin (the user's decisions of 2026-12-16): a SessionStart hook that warns when
Claude Code lists a plugin outside decision 8's check. The test, with scripts/test-plugin-guard.nix: fcaddet
declares plugin-guard, which runs the claude fcaddet installs and is given every plugin name fcaddet declares;
plugin-guard builds through decision 8's check, as declared and in twenty cases, each with a stand-in for claude
that prints one form of plugin list or fails; its time limit, with the 1 s timeout waits before its KILL, ends
before the timeout of its hooks.json; in each case the hook, run by its path with only bash on PATH, ends
with status 0, writes nothing on stderr, prints nothing for a clean list and otherwise one systemMessage, exactly
the case's, and never repeats text the cases plant in errors, paths, projects and stderr; and
check-plugin-list.sh steady gives PASS, FAIL with the case's lines, or COULD NOT RUN. It was run red, before
plugin-guard existed: fcaddet declared no plugin plugin-guard. The undo of phase 2 keeps this commit, as it keeps
plugin-guard (Phase-2-undo).

Phase-2-undo: keep
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
git -C "$R" log -1 --format='%(trailers:key=Phase-2-undo)'
```
Expected:
1. `?? scripts/test-plugin-guard.nix` and `?? scripts/test-plugin-guard.sh`, and nothing else.
2. `create mode 100644 scripts/test-plugin-guard.nix` and `create mode 100755 scripts/test-plugin-guard.sh`.
3. Nothing between the porcelain command after the commit and `porcelain-end`.
4. `Phase-2-undo: keep`: git reads the line as a trailer, as the undo does. Nothing there means that git does not, and the undo would revert this commit: it stops the work (rule 3).

- [ ] **Step 4a: Review the test commit (rule 12), before step 5**

As in Task 5a, this task makes two commits, so each gets its own review. The reviewer gets steps 1 to 4 of this task, their lines of `$L` (the red run of step 3), and `git show` of the test commit. Its findings are handled as rule 12 says; a fix commit carries the line `Phase-2-undo: keep`, as this task's introduction says. Then report to the user, and go on to step 5 without waiting, unless rule 12 lists a reason to stop.

- [ ] **Step 5: Write plugin-guard, and add it to `claude-code/plugins.nix`**

First check that `claude-code/plugins.nix`, which this step replaces whole, is the file this plan was written against, the one at `81ca47c` (Task 5a does not change it):
```bash
R=/home/francois/Devel/nix/dothome
b=$(git -C "$R" hash-object claude-code/plugins.nix); echo "claude-code/plugins.nix: $b"
if [ "$b" = 3d67fdd2f0c1423a8bb25e56fbd8b74ba8baf202 ]; then echo "the file this plan was written against"; else echo "DIFFERENT: claude-code/plugins.nix is not the file this plan was written against"; fi
```
Expected: the blob `3d67fdd2f0c1423a8bb25e56fbd8b74ba8baf202`, then "the file this plan was written against". DIFFERENT stops the work and goes to the user (rule 12): the content below would replace a change this plan does not know.

Then write five new files, with the Write tool.

1. `claude-code/plugin-guard/.claude-plugin/plugin.json`:
```json
{
  "name": "plugin-guard",
  "version": "1.0.0",
  "description": "dothome's own plugin: at each session start, warns when Claude Code lists a plugin outside dothome's decision 8 check, or one of dothome's plugins not loaded. It never stops the session."
}
```
2. `claude-code/plugin-guard/hooks/hooks.json`:
```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "${CLAUDE_PLUGIN_ROOT}/hooks/session-start",
            "timeout": 10
          }
        ]
      }
    ]
  }
}
```
3. `claude-code/plugin-guard/hooks/rows.jq`:
```jq
# The rule of plugin-guard, dothome's own plugin (the user's decisions of 2026-12-16), applied by its SessionStart hook
# (session-start, beside this file) and by dothome's scripts/check-plugin-list.sh steady, so that both apply one rule.
# Input: what `claude plugin list --json` prints in Claude Code 2.1.337, a list of rows, each with an id, NAME@SOURCE,
# and a scope. $ARGS.positional: the plugins dothome declares (claude-code/plugins.nix), plugin-guard included.
# Run it with jq -n, so that it reads its input itself: anything but exactly one list of objects (no input at all
# included) stops jq with an error, never an empty output.
# Output: one line per problem, sorted, naming a plugin id, its scope and why, and nothing else from the list (no error
# text, path or project); nothing when all is well.
# A row, by its SOURCE, the text after the id's last @:
# - builtin (Claude Code's own plugins) and synced (plugins synced from claude.ai: plugins the user enabled there,
#   downloaded to ~/.claude/plugins/synced, which load in every session): allowed. A known limit, the user's decision of
#   2026-12-16: such a plugin can carry hooks or MCP servers outside decision 8's check, and this rule says nothing of
#   it; the setting syncClaudeAiPlugins: false turns the sync off;
# - rust-analyzer-lsp@claude-plugins-official: allowed, at any scope and in any number of projects;
# - skills-dir, for a plugin dothome declares: allowed at user scope, the folder home-manager links in ~/.claude/skills;
#   at another scope (a project's .claude/skills) it is a second copy, a problem;
# - anything else is a problem: any other marketplace plugin, one of dothome's own names included, enabled or not; a
#   skills-dir plugin dothome does not declare; a plugin of --plugin-dir or --plugin-url (inline); an id with no source.
# And each declared plugin must have exactly one skills-dir row at user scope, enabled, with no error.
def source: if (.id | type) == "string" and (.id | test("@[^@]+$")) then .id | sub("^.*@"; "") else null end;
def name: .id | sub("@[^@]*$"; "");
def where: "\(.id | tostring) (\(.scope // "no" | tostring) scope)";
def errors: (.errors // []) | length;
[inputs]
| if length != 1 then error("\(length) JSON values, not one list") else .[0] end
| if type != "array" or any(.[]; type != "object") then error("not a list of rows") else . end
| . as $rows
| $ARGS.positional as $declared
| [ ( $rows[]
      | source as $s
      | if $s == "builtin" or $s == "synced" or .id == "rust-analyzer-lsp@claude-plugins-official" then empty
        elif $s == "skills-dir" and (name | IN($declared[])) then
          (if .scope == "user" then empty else "\(where): a second copy of one of dothome's plugins" end)
        elif $s == "skills-dir" then "\(where): a skills-directory plugin dothome does not declare"
        elif $s == "inline" then "\(where): a plugin of --plugin-dir or --plugin-url"
        elif $s == null then "\(where): a row whose id names no source"
        else "\(where): a marketplace plugin outside decision 8's check"
        end ),
    ( $declared[] as $n
      | [ $rows[] | select(.id == "\($n)@skills-dir" and .scope == "user") ] as $own
      | if ($own | length) == 0 then "\($n)@skills-dir: not listed"
        elif ($own | length) > 1 then "\($n)@skills-dir: listed \($own | length) times at user scope"
        elif $own[0].enabled != true and ($own[0] | errors) > 0 then "\($n)@skills-dir: not loaded"
        elif $own[0].enabled != true then "\($n)@skills-dir: disabled"
        elif ($own[0] | errors) > 0 then "\($n)@skills-dir: enabled, with an error"
        else empty
        end ) ]
| unique[]
```
4. `claude-code/plugin-guard/hooks/session-start`:
```bash
#!/usr/bin/env bash
# plugin-guard's SessionStart hook (dothome, claude-code/plugin-guard; the user's decisions of 2026-12-16). At each
# session start it applies the rule of rows.jq, beside it, to `claude plugin list --json`, with the plugins dothome
# declares (declared-plugins, beside it): it warns when Claude Code lists a plugin outside decision 8's check, or one of
# dothome's plugins not loaded.
# It never stops the session: it always ends with status 0 and writes nothing on stderr. When all is well it prints
# nothing, so the session's context gets nothing from it. Otherwise it prints one JSON object, {"systemMessage": TEXT},
# which Claude Code shows to the user ("Warning message shown to the user", Claude Code 2.1.337); TEXT names plugin
# ids, scopes and reasons only, never an error text, a path or a setting. When it cannot check, TEXT says so.
# claude-code/plugin-guard.nix writes the @...@ values when it builds the plugin: the programs by their store paths, so
# that nothing is taken from PATH, and the time limit, in seconds. timeout sends TERM at the limit and KILL 1 s later
# (Claude Code installs TERM handlers), and the limit and that second stay below the hooks.json timeout (8 + 1 < 10),
# so that the hook can say it ran out of time.
claude=@claude@ jq=@jq@ timeout=@timeout@ limit=@limit@
here=${BASH_SOURCE[0]%/*}
exec 2>/dev/null
say() {
  "$jq" -cn --arg m "plugin-guard: $1" '{systemMessage: $m}' || printf '%s\n' '{"systemMessage":"plugin-guard: it cannot write its warning"}'
  exit 0
}
names=()
while IFS= read -r n; do [ -z "$n" ] || names+=("$n"); done <"$here/declared-plugins" \
  || say "could not run: it cannot read its list of dothome's plugins; no plugin was checked"
[ "${#names[@]}" -gt 0 ] || say "could not run: its list of dothome's plugins is empty; no plugin was checked"
list=$("$timeout" -k 1 "$limit" "$claude" plugin list --json </dev/null)
status=$?
[ "$status" -eq 0 ] \
  || say "could not run: \`claude plugin list --json\` ended with status $status (124 or 137 when it took over $limit s); no plugin was checked"
found=$(printf '%s\n' "$list" | "$jq" -nr -f "$here/rows.jq" --args "${names[@]}")
status=$?
[ "$status" -eq 0 ] || say "could not run: \`claude plugin list --json\` printed what it cannot read; no plugin was checked"
[ -z "$found" ] \
  || say "Claude Code lists a plugin outside dothome's decision 8 check, or one of dothome's plugins is not loaded: ${found//$'\n'/; }. The same lines: dothome's scripts/check-plugin-list.sh steady."
exit 0
```
5. `claude-code/plugin-guard.nix`:
```nix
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
assert lib.assertMsg (names != [ ]) "plugin-guard: the list of the plugins dothome declares is empty";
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
```

Then replace `claude-code/plugins.nix` whole, with the Write tool, by:
```nix
# The plugins dothome declares, as sources before decision 8's check. claude-code.nix runs each through the check
# (claude-code/check-plugin-programs.nix), and so does the check's test, scripts/test-plugin-programs.nix: both read
# this file, so the test builds what the module declares, not a copy of it.
# The 14 from upstream, each pinned by flake.lock:
# - 10 Anthropic plugins as they are: plugins/NAME of the claude-plugins-official input;
# - superpowers: the root of its input;
# - ralph-loop and plugin-dev (plugins/NAME), and huggingface-skills (the root of its input): copies with line 1 of
#   their #!/bin/bash files rewritten (claude-code/NAME.nix; design, decision 8 and fact 17).
# And dothome's own plugin-guard (claude-code/plugin-guard.nix; the user's decisions of 2026-12-16), whose SessionStart
# hook warns when Claude Code lists a plugin outside decision 8's check: it is given the names of every plugin of this
# file, its own included.
# Each attribute name is the plugin's manifest name (why: claude-code.nix).
{ pkgs, inputs }:
let
  official = inputs.claude-plugins-official;
  # The Claude Code that claude-code.nix installs, as its programs.claude-code.package gives it.
  package = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
  asIs = [
    "code-review"
    "code-simplifier"
    "commit-commands"
    "security-guidance"
    "claude-md-management"
    "pr-review-toolkit"
    "skill-creator"
    "claude-code-setup"
    "explanatory-output-style"
    "hookify"
  ];
  upstream =
    pkgs.lib.genAttrs asIs (name: "${official}/plugins/${name}")
    // {
      superpowers = "${inputs.superpowers}";
      ralph-loop = pkgs.callPackage ./ralph-loop.nix { src = "${official}/plugins/ralph-loop"; };
      plugin-dev = pkgs.callPackage ./plugin-dev.nix { src = "${official}/plugins/plugin-dev"; };
      huggingface-skills = pkgs.callPackage ./huggingface-skills.nix {
        src = "${inputs.huggingface-skills}";
      };
    };
in
upstream
// {
  plugin-guard = pkgs.callPackage ./plugin-guard.nix {
    src = ./plugin-guard;
    names = builtins.attrNames upstream ++ [ "plugin-guard" ];
    claude = "${package}/bin/claude";
  };
}
```

Then make these edits, with the Edit tool, in this order. The Edit tool refuses an old text that is not in the file, and that stops the work and goes to the user (rule 12).
1. In `claude-code.nix`, old_string:
```
# read yet; what it does not see is under "Known limits" in claude-code/check-plugin-programs.sh. The 14 sources are in
# claude-code/plugins.nix, which the check's test reads too.
```
new_string:
```
# read yet; what it does not see is under "Known limits" in claude-code/check-plugin-programs.sh. The sources are in
# claude-code/plugins.nix, which the check's test reads too: 14 from upstream and dothome's own plugin-guard.
```
2. In `claude-code.nix`, old_string:
```
    # No plugin beyond these 14, and no MCP server, LSP server or skill through programs.claude-code (home-manager links
    # those outside decision 8's check), is added before the check handles its known limits (the user's decision of
    # 2026-12-15; claude-code/check-plugin-programs.sh, "Known limits").
```
new_string:
```
    # No plugin beyond these, the 14 from upstream and plugin-guard, and no MCP server, LSP server or skill through
    # programs.claude-code (home-manager links those outside decision 8's check), is added before the check handles its
    # known limits (the user's decision of 2026-12-15; claude-code/check-plugin-programs.sh, "Known limits", whose
    # comment still says 14: a change of that file would give every checked plugin a new store path). plugin-guard is
    # the one exception, decided on 2026-12-16 under the user's delegation, after the user agreed to a 15th plugin
    # that dothome owns: its one hook command, with no chain and no wrapper, is within what the check, pinned to
    # Claude Code 2.1.337, reads.
```
3. In `scripts/check-plugin-list.sh`, old_string:
```
# Usage: check-plugin-list.sh after-switch|after-deletion|after-uninstall DECLARED_NAMES_FILE
```
new_string:
```
# Usage: check-plugin-list.sh after-switch|after-deletion|after-uninstall|steady DECLARED_NAMES_FILE
#   steady: the rule of plugin-guard, dothome's own plugin (claude-code/plugin-guard/hooks/rows.jq, the file its
#   SessionStart hook applies; the user's decisions of 2026-12-16), with the names of DECLARED_NAMES_FILE: one line
#   "WRONG: PROBLEM" for each problem it finds, then FAIL; PASS when it finds none. The other modes are below.
```
4. In `scripts/check-plugin-list.sh`, old_string:
```
#   Every mode: rust-analyzer-lsp@claude-plugins-official enabled at user scope and in its three projects;
```
new_string:
```
#   Every mode but steady: rust-analyzer-lsp@claude-plugins-official enabled at user scope and in its three projects;
```
5. In `scripts/check-plugin-list.sh`, old_string:
```
[ $# -eq 2 ] || could_not_run "usage: check-plugin-list.sh after-switch|after-deletion|after-uninstall DECLARED_NAMES_FILE"
```
new_string:
```
[ $# -eq 2 ] || could_not_run "usage: check-plugin-list.sh after-switch|after-deletion|after-uninstall|steady DECLARED_NAMES_FILE"
```
6. In `scripts/check-plugin-list.sh`, old_string:
```
case $mode in after-switch | after-deletion | after-uninstall) ;; *) could_not_run "unknown mode $mode" ;; esac
```
new_string:
```
case $mode in after-switch | after-deletion | after-uninstall | steady) ;; *) could_not_run "unknown mode $mode" ;; esac
```
7. In `scripts/check-plugin-list.sh`, old_string:
```
[ "$(jq -r 'type' "$WORK/list")" = array ] || could_not_run "claude plugin list --json did not print a list"
```
new_string:
```
[ "$(jq -r 'type' "$WORK/list")" = array ] || could_not_run "claude plugin list --json did not print a list"

if [ "$mode" = steady ]; then
  rule=$REPO_ROOT/claude-code/plugin-guard/hooks/rows.jq
  [ -r "$rule" ] || could_not_run "cannot read $rule"
  jq -nr -f "$rule" --args "${NAMES[@]}" <"$WORK/list" >"$WORK/found" 2>"$WORK/err" \
    || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "$rule could not read the list"; }
  rows=$(jq length "$WORK/list") || could_not_run "jq could not count the rows of the list"
  [ -s "$WORK/found" ] || pass "the $rows rows of the list follow plugin-guard's rule, with the ${#NAMES[@]} names of $2"
  sed 's/^/WRONG: /' "$WORK/found"
  fail "$(wc -l <"$WORK/found") problem(s) in the $rows rows of the list, by plugin-guard's rule (${#NAMES[@]} names, from $2)"
fi
```
8. In `scripts/test-plugin-programs.nix`, old_string:
```
# through the same files as the module, never through a copy of them: claude-code/plugins.nix, the 14 sources (which
# calls the patch files claude-code/NAME.nix), and claude-code/check-plugin-programs.nix, called with pkgs.callPackage.
#   plugins.NAME     the 14 plugins as the module declares them, each through decision 8's check
#   plants.PLANT     a copy of one of the 14 (its host) with one planted defect (two for the last); its builder checks
```
new_string:
```
# through the same files as the module, never through a copy of them: claude-code/plugins.nix, the sources (which
# calls the files claude-code/NAME.nix), and claude-code/check-plugin-programs.nix, called with pkgs.callPackage.
#   plugins.NAME     the plugins as the module declares them, each through decision 8's check
#   plants.PLANT     a copy of one of them (its host) with one planted defect (two for the last); its builder checks
```
9. In `scripts/test-plugin-programs.nix`, old_string:
```
  # The 14 sources from the file the module reads (claude-code.nix): 10 Anthropic plugins as they are, superpowers,
  # and the three copies.
```
new_string:
```
  # The sources from the file the module reads (claude-code.nix): the 14 from upstream and dothome's plugin-guard.
```
10. In `scripts/test-plugin-programs.sh`, old_string:
```
expected_plugins=14 expected_plants=59
```
new_string:
```
expected_plugins=15 expected_plants=59
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/claude-code/plugin-guard/hooks/session-start"
git -C "$R" add claude-code/plugin-guard claude-code/plugin-guard.nix
git -C "$R" diff --cached --summary
for f in claude-code.nix claude-code/plugins.nix claude-code/plugin-guard.nix scripts/test-plugin-programs.nix; do nix-instantiate --parse "$R/$f" >/dev/null && echo "parses: $f"; done
bash -n "$R/claude-code/plugin-guard/hooks/session-start" && bash -n "$R/scripts/check-plugin-list.sh" && bash -n "$R/scripts/test-plugin-programs.sh" && echo "syntax ok"
nix run --inputs-from "$R" nixpkgs#jq -- -e . "$R/claude-code/plugin-guard/.claude-plugin/plugin.json" "$R/claude-code/plugin-guard/hooks/hooks.json" >/dev/null && echo "json ok"
git -C "$R" diff --stat
```
`git add` makes the new files visible to the flake, which reads only the files git tracks; nothing is committed before step 8.

Expected:
1. Five `create mode` lines: `100644` for `claude-code/plugin-guard.nix`, `claude-code/plugin-guard/.claude-plugin/plugin.json`, `claude-code/plugin-guard/hooks/hooks.json` and `claude-code/plugin-guard/hooks/rows.jq`, and `100755` for `claude-code/plugin-guard/hooks/session-start`.
2. `parses:` for the four Nix files, `syntax ok`, then `json ok`.
3. The stat of the five files changed: `claude-code.nix` 14, `claude-code/plugins.nix` 33, `scripts/check-plugin-list.sh` 22, `scripts/test-plugin-programs.nix` 11 and `scripts/test-plugin-programs.sh` 2 lines; "5 files changed, 57 insertions(+), 25 deletions(-)" (measured in the trial).

- [ ] **Step 6: Green: plugin-guard's test, the assertions' test and decision 8's check test (heavy, in the background)**

```bash
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
```
Then the three tests, one after the other, under one `heavy-job run` (one batch), with Bash `run_in_background: true`:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: plugin-guard test, the assertions test and the decision 8 check test, green (about 100 small builds)" --eta 10 --uses cpu -- bash -c 'R=$1 L=$2; "$R/scripts/run-check.sh" "$L" "plugin-guard: declared, built through the decision 8 check, its hook and steady right in each case" -- "$R/scripts/test-plugin-guard.sh"; a=$?; "$R/scripts/run-check.sh" "$L" "assertions with plugin-guard: fcaddet and f_caddet build, the allowed case builds, each plant refused by its own assertion alone" -- "$R/scripts/test-claude-code-assertions.sh"; b=$?; "$R/scripts/run-check.sh" "$L" "the decision 8 check test, with plugin-guard among the plugins" -- "$R/scripts/test-plugin-programs.sh"; c=$?; echo "statuses: $a $b $c"; [ "$a$b$c" = 000 ]' step6 "$R" "$L"
```
Expected:
1. plugin-guard's test: twenty lines "ok: CASE", in the order clean, disabled, empty, fails, hidden, inline, leak, missing, noSource, notJson, notList, otherMarketplace, projectCopy, reinstalled, rustElsewhere, slow, twice, two, undeclared, withError; then PASS "plugin-guard is declared as it must be, builds through decision 8's check, and its hook and check-plugin-list.sh steady give what each of the 20 cases must give (…)".
2. The assertions' test: the two "ok: … builds as declared" lines, then "ok: allowed builds with context, configDir, mutableSettings and settings outside the 24 keys set: …", each with another path than at Task 5a (the generations now hold plugin-guard), each plant refused as at Task 5a, step 7, then PASS "fcaddet and f_caddet build as declared, the allowed case builds with its values in the configuration, and the 18 plants are each refused by their own assertion alone (…)".
3. Decision 8's check test: among its lines, "PASS: plugin-guard: decision 8 holds: 1 file(s) with a #! line, 1 hook command(s), 0 MCP server(s) (0 with a command), 0 markdown command(s)" and "ok: plugins.plugin-guard passes decision 8's check, and its output is the tree it checked"; then PASS "the 15 plugins pass decision 8's check (claude-code-setup claude-md-management code-review code-simplifier commit-commands explanatory-output-style hookify huggingface-skills plugin-dev plugin-guard pr-review-toolkit ralph-loop security-guidance skill-creator superpowers), and the 59 plants are refused, …".
4. `statuses: 0 0 0`, and `heavy-job: done, status 0`.

A FAIL or a COULD NOT RUN stops the work (rule 3).

- [ ] **Step 7: Both configurations declare the 15 plugins, and plugin-guard runs the claude they install**

`$P2/declared-plugins.txt` is the record of the plugins dothome declares from this task on: phase 1's 14 names and plugin-guard. `$D` stays phase 1's 14 names, those of the maps, the inventories and the session's names (Tasks 7, 10 and 14). Tasks 9, 9c and 10 compare the configurations' names with the new record, and Task 14 gives it to `check-plugin-list.sh`.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
if [ -e "$P2/declared-plugins.txt" ]; then echo "STOP: $P2/declared-plugins.txt exists"; else { cat "$D"; echo plugin-guard; } | LC_ALL=C sort >"$P2/declared-plugins.txt" && echo "written: $P2/declared-plugins.txt"; fi
paste -sd ' ' "$P2/declared-plugins.txt"
for c in fcaddet f_caddet; do
  "$R/scripts/run-check.sh" "$L" "plugin-guard: $c declares phase 1's 14 plugins and plugin-guard" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.$c.config" "$CC" --names-out "$M/work/p2-guard-names-$c.txt"
  cmp "$P2/declared-plugins.txt" "$M/work/p2-guard-names-$c.txt" && echo "$c: phase 1's 14 names and plugin-guard"
done
g=$(nix eval --raw "git+file://$R#homeConfigurations.fcaddet.config.programs.claude-code.plugins.plugin-guard.claude" </dev/null)
echo "plugin-guard runs: $g"; if [ "$g" = "$CC/bin/claude" ]; then echo "the claude of $CC"; else echo "NOT the claude of $CC"; fi
```
Expected:
1. "written: …/reference/phase-2/declared-plugins.txt", then the 15 names: claude-code-setup claude-md-management code-review code-simplifier commit-commands explanatory-output-style hookify huggingface-skills plugin-dev plugin-guard pr-review-toolkit ralph-loop security-guidance skill-creator superpowers.
2. For each configuration: "declared plugins (15): …" with the same names, PASS "home-manager installs /nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337 in …", then "fcaddet: phase 1's 14 names and plugin-guard" (and the same for f_caddet).
3. "plugin-guard runs: /nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337/bin/claude", then "the claude of …".

They read the working tree on purpose (no `?rev=`), before the commit of step 8. A STOP, a FAIL, a COULD NOT RUN, a `cmp` difference or "NOT the claude of" stops the work and goes to the user (rule 3).

- [ ] **Step 7a: `steady` on today's plugin list: the unchanged baseline**

Before the switch, the live Claude Code lists phase 1's 14 plugins and no plugin-guard. With phase 1's 14 names, the rule must find nothing: that is its replay on a state believed healthy (a FAIL here lists what the hook would warn about at every session start after the switch). With the 15 names, it must find exactly one problem, plugin-guard not listed: the control that the rule reads the live list.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
"$R/scripts/run-check.sh" "$L" "plugin-guard: steady on today's plugin list, with phase 1's 14 names (the unchanged baseline)" -- "$R/scripts/check-plugin-list.sh" steady "$D"
"$R/scripts/run-check.sh" "$L" "control: steady on today's plugin list, with plugin-guard among the names, which is not linked before the switch" --expect 1 --expect-text "WRONG: plugin-guard@skills-dir: not listed" -- "$R/scripts/check-plugin-list.sh" steady "$P2/declared-plugins.txt"
```
Expected:
1. PASS "the N rows of the list follow plugin-guard's rule, with the 14 names of …/declared-plugins.txt", N being the rows Claude Code lists today.
2. One line, "WRONG: plugin-guard@skills-dir: not listed", then FAIL "1 problem(s) in the N rows of the list, by plugin-guard's rule (15 names, from …/reference/phase-2/declared-plugins.txt)", then `as expected`.

A FAIL of the first stops the work and goes to the user (rule 12), with its WRONG lines: plugins Claude Code lists today outside decision 8's check, or one of phase 1's plugins not loaded, which the hook would report at every session start after the switch; the user decides (remove them, or revise the rule). Another WRONG line in the second is the same case.

- [ ] **Step 8: Commit plugin-guard**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add claude-code.nix claude-code/plugins.nix claude-code/plugin-guard.nix claude-code/plugin-guard scripts/check-plugin-list.sh scripts/test-plugin-programs.nix scripts/test-plugin-programs.sh
git -C "$R" diff --cached --stat --summary
git -C "$R" commit -m "claude-code: plugin-guard, dothome's own plugin, warns about plugins outside decision 8's check

The fifteenth plugin of claude-code/plugins.nix (the user's decisions of 2026-12-16). At each session start its
SessionStart hook reads what claude plugin list --json prints and applies one rule,
claude-code/plugin-guard/hooks/rows.jq: it warns, with a systemMessage, when Claude Code lists a marketplace plugin
other than rust-analyzer-lsp@claude-plugins-official, a skills-directory plugin dothome does not declare or a second
copy of one, a --plugin-dir plugin, or when one of dothome's plugins is not loaded. It never stops the session,
prints nothing when all is well, names only plugin ids, scopes and reasons, and gives up after 8 s with a warning
that it could not check. check-plugin-list.sh steady applies the same rule from a terminal. plugin-guard passes
through decision 8's check and the assertions like every plugin: it is the one exception to the rule of 2026-12-15,
no plugin beyond the 14, decided on 2026-12-16 under the user's delegation, after the user agreed to a fifteenth
plugin that dothome owns. scripts/test-plugin-guard.sh passes, and so do decision 8's check test, now with 15
plugins, and the assertions' test. The undo of phase 2 keeps this commit: plugin-guard survives an undo
(Phase-2-undo).

Phase-2-undo: keep
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
git -C "$R" log -1 --format='%(trailers:key=Phase-2-undo)'
```
Expected:
1. ` M` for the five files changed and `A ` for the five new ones, and nothing else.
2. The stat of the 10 files, "10 files changed, 197 insertions(+), 25 deletions(-)" (measured in the trial), then the five `create mode` lines of step 5, and no `mode change` line.
3. Nothing between the porcelain command after the commit and `porcelain-end`.
4. `Phase-2-undo: keep`, as at step 4; nothing there stops the work (rule 3).

- [ ] **Step 9: Seven TEMPORARY mutations (heavy, in the background)**

Each mutation TEMPORARILY changes one line of a committed file, runs plugin-guard's test, which must FAIL naming what the change undoes, and restores the committed file in a `trap`, whatever happens, as Task 5a's do. A failed restore ends the script with status 3 (`RESTORE FAILED`); a file that differs from the commit before a mutation, or a line to change that is not in it exactly once, is COULD NOT RUN, nothing planted; any of these stops the series. Write `$M/work/p2-mutate-guard.sh`:
```bash
#!/usr/bin/env bash
# TEMPORARY mutations for plugin-guard (phase 2 plan, Task 5b). Each one changes one line of a committed file, runs
# scripts/test-plugin-guard.sh, which must FAIL naming what the change undoes, and restores the committed file whatever
# happens. The file must come back byte-identical to the commit, or the script ends with status 3 (RESTORE FAILED); a
# file that differs from the commit before the change, or a line to change that is not in it exactly once, is COULD
# NOT RUN, nothing planted. The lines go to awk through its environment, which keeps their backslashes as they are.
#   rust    rows.jq allows rust-analyzer-lsp from any marketplace: the rustElsewhere case must fail
#   leak    rows.jq names a row by its installPath too: the leak case must fail on PLANTED-SECRET
#   stderr  the hook keeps its stderr: the fails case must fail, the stand-in's stderr reaching the hook's
#   limit   the hook runs claude with no time limit: the slow case must fail
#   kill    the hook's time limit sends TERM alone, with no KILL after it: the slow case, whose stand-in ignores TERM,
#           must fail
#   grace   the hook's time limit is 9 s: with the 1 s timeout waits before its KILL, it reaches the 10 s of hooks.json,
#           so the test's check of the two must fail
#   names   plugin-guard is not given its own name: its names must differ from the plugins fcaddet declares
#   all     the seven above, in that order, each run by this script on its own; the first that does not end as expected
#           stops the rest
set -euo pipefail
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
mutations="rust leak stderr limit kill grace names"
usage="usage: p2-mutate-guard.sh MUTATION|all, MUTATION one of: $mutations"
[ $# -eq 1 ] || { echo "$usage" >&2; exit 2; }
if [ "$1" = all ]; then
  for m in $mutations; do
    echo "== mutation $m"
    "$0" "$m"
  done
  echo "all seven mutations ended as expected"
  exit 0
fi
h=claude-code/plugin-guard/hooks
case $1 in
  rust)
    f=$h/rows.jq
    old='      | if $s == "builtin" or $s == "synced" or .id == "rust-analyzer-lsp@claude-plugins-official" then empty'
    new='      | if $s == "builtin" or $s == "synced" or name == "rust-analyzer-lsp" then empty # TEMPORARY mutation'
    text="rustElsewhere: the hook's output is not one line" ;;
  leak)
    f=$h/rows.jq
    old='def where: "\(.id | tostring) (\(.scope // "no" | tostring) scope)";'
    new='def where: "\(.id | tostring) (\(.scope // "no" | tostring) scope) \(.installPath // "" | tostring)"; # TEMPORARY mutation'
    text="leak: the hook's output holds PLANTED-SECRET" ;;
  stderr)
    f=$h/session-start
    old='exec 2>/dev/null'
    new=': # TEMPORARY mutation: exec 2>/dev/null left out'
    text="fails: the hook wrote on stderr" ;;
  limit)
    f=$h/session-start
    old='list=$("$timeout" -k 1 "$limit" "$claude" plugin list --json </dev/null)'
    new='list=$("$claude" plugin list --json </dev/null) # TEMPORARY mutation'
    text="slow: the hook's output is not one line" ;;
  kill)
    f=$h/session-start
    old='list=$("$timeout" -k 1 "$limit" "$claude" plugin list --json </dev/null)'
    new='list=$("$timeout" "$limit" "$claude" plugin list --json </dev/null) # TEMPORARY mutation'
    text="slow: the hook's output is not one line" ;;
  grace)
    f=claude-code/plugin-guard.nix
    old='  limit ? 8,'
    new='  limit ? 9, # TEMPORARY mutation'
    text="do not end before hooks.json's timeout" ;;
  names)
    f=claude-code/plugins.nix
    old='    names = builtins.attrNames upstream ++ [ "plugin-guard" ];'
    new='    names = builtins.attrNames upstream; # TEMPORARY mutation'
    text="are not the plugins fcaddet declares" ;;
  *) echo "$usage" >&2; exit 2 ;;
esac
git -C "$R" diff --quiet HEAD -- "$f" || { echo "COULD NOT RUN: $f differs from the commit before the mutation; nothing is planted" >&2; exit 2; }
bak="$M/work/p2-mutate-guard.committed"
cp "$R/$f" "$bak"
trap 'cp "$bak" "$R/$f"; if git -C "$R" diff --quiet HEAD -- "$f"; then echo "restored: $f equals the commit"; else echo "RESTORE FAILED: $f differs from the commit" >&2; exit 3; fi' EXIT
old="$old" new="$new" awk '$0 == ENVIRON["old"] { print ENVIRON["new"]; n++; next } { print } END { exit (n == 1 ? 0 : 3) }' "$bak" \
  >"$M/work/p2-mutate-guard.mutated" || { echo "COULD NOT RUN: the line to change is not in $f exactly once; nothing is planted" >&2; exit 2; }
cp "$M/work/p2-mutate-guard.mutated" "$R/$f"
echo "planted lines in $f: $(grep -c 'TEMPORARY mutation' "$R/$f")"
"$R/scripts/run-check.sh" "$M/phase-2.log" "plugin-guard, mutation $1: the test with $f TEMPORARILY changed" --expect 1 --expect-text "$text" -- "$R/scripts/test-plugin-guard.sh"
```
Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/p2-mutate-guard.sh"; bash -n "$M/work/p2-mutate-guard.sh" && echo "syntax ok"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: the test of plugin-guard, seven TEMPORARY mutations" --eta 10 --uses cpu -- "$M/work/p2-mutate-guard.sh" all
```
Run the last command with Bash `run_in_background: true`. Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
git -C "$R" status --porcelain; echo "porcelain-end"
[ -z "$(git -C "$R" status --porcelain)" ] && rm "$M/work/p2-mutate-guard.sh" "$M/work/p2-mutate-guard.committed" "$M/work/p2-mutate-guard.mutated" && echo "removed"
```
Expected (measured in the trial):
1. `syntax ok`.
2. "== mutation rust", `planted lines in claude-code/plugin-guard/hooks/rows.jq: 1`, then the test: the case rustElsewhere, whose list holds `rust-analyzer-lsp@planted-marketplace`, gets nothing from the hook and PASS from `steady`, so three WRONG lines for it; FAIL "3 problem(s) with plugin-guard: rustElsewhere: the hook's output is not one line, …", `as expected`, and `restored: claude-code/plugin-guard/hooks/rows.jq equals the commit`.
3. "== mutation leak", `planted lines in claude-code/plugin-guard/hooks/rows.jq: 1`: every warning now carries the row's install path, and the leak case's holds PLANTED-SECRET; FAIL "19 problem(s) with plugin-guard: …", `as expected`, and the same `restored:` line.
4. "== mutation stderr", `planted lines in claude-code/plugin-guard/hooks/session-start: 1`: WRONG "… the hook wrote on stderr" for empty, fails, notJson and notList, and WRONG "fails: the hook's output holds PLANTED-SECRET"; FAIL "5 problem(s) with plugin-guard: …", `as expected`, and `restored: claude-code/plugin-guard/hooks/session-start equals the commit`.
5. "== mutation limit", `planted lines in claude-code/plugin-guard/hooks/session-start: 1`: the case slow waits for its stand-in's 30 s, which then ends printing nothing, so its warning is "… printed what it cannot read …", not the time limit's; FAIL "1 problem(s) with plugin-guard: slow: the hook's output is not one line, …", `as expected`, and the same `restored:` line.
6. "== mutation kill", `planted lines in claude-code/plugin-guard/hooks/session-start: 1`: `timeout` sends TERM alone, which the case slow's stand-in ignores, so the hook waits for its 30 s and reports status 124, not the 137 of the KILL; FAIL "1 problem(s) with plugin-guard: slow: the hook's output is not one line, …", its message "… ended with status 124 (124 or 137 when it took over 1 s) …", `as expected`, and the same `restored:` line.
7. "== mutation grace", `planted lines in claude-code/plugin-guard.nix: 1`: WRONG "plugin-guard's time limit, 9 s, and timeout's 1 s before its KILL do not end before hooks.json's timeout, 10 s", the only WRONG line, since the case fails takes its number from plugin-guard's limit and the hook prints its own; FAIL "1 problem(s) with plugin-guard: plugin-guard's time limit, 9 s, …", `as expected`, and `restored: claude-code/plugin-guard.nix equals the commit`.
8. "== mutation names", `planted lines in claude-code/plugins.nix: 1`: WRONG "plugin-guard's names (… the 14 others …) are not the plugins fcaddet declares", and WRONG lines for the cases missing and two; FAIL "6 problem(s) with plugin-guard: …", `as expected`, and `restored: claude-code/plugins.nix equals the commit`.
9. "all seven mutations ended as expected", and `heavy-job: done, status 0`.
10. Nothing between the porcelain command and `porcelain-end`, then `removed`.

`RESTORE FAILED`, a COULD NOT RUN, a NOT AS EXPECTED, or no "all seven mutations ended as expected" stops the work and goes to the user (rule 3); the three files are then kept.

- [ ] **Step 10: plugin-guard at run time, in a scratch home (Claude Code runs; no model call)**

The test runs the hook with stand-ins for claude; this step runs it with Claude Code 2.1.337 itself, in a scratch home that holds the 15 plugins of fcaddet's generation at the commit of step 8, linked as home-manager links them, and no settings, no credential and no record of the user's. Every run is under `unshare -rn`, with no network, so nothing is sent. Claude Code starts no model call here: `claude plugin list` lists, and `claude --init-only` runs a session's Setup and SessionStart hooks, then exits (the description Claude Code 2.1.337 gives that option, which `--help` does not show). Each run of Claude Code there has 120 s, through `timeout` (status 124 past that). The script records the hook's time in `$P2/guard-cost.txt`. It sets TMPDIR to a folder of the scratch home too: Claude Code 2.1.337 keeps its temporary files in `$TMPDIR/claude-UID`, and its UID is 0 under `unshare -rn`, so without it they would go to `/tmp/claude-0`, which the script's exit does not delete. Write `$M/work/p2-guard-runtime.sh`:
```bash
#!/usr/bin/env bash
# Phase 2, Task 5b, step 10: plugin-guard at run time. A scratch home, $M/work/p2-guard-home (deleted at exit), holds
# the 15 plugins of fcaddet's generation at HEAD, linked as home-manager links them, and no settings and no credential.
# Each run of Claude Code or of the hook below is under unshare -rn (no network), with HOME and CLAUDE_CONFIG_DIR in the
# scratch home, from its project folder, and without the variables that tie a process to the session running this
# script (CLAUDECODE, CLAUDE_PID, CLAUDE_EFFORT, CLAUDE_CODE_*), as probe-session-skills.sh starts its session, and with
# the XDG folders and TMPDIR in the scratch home (Claude Code 2.1.337 keeps its temporary files in $TMPDIR/claude-UID,
# and its UID is 0 under unshare -rn: without TMPDIR they would go to /tmp/claude-0, which the exit does not delete):
# 1. Claude Code lists the 15 plugins, and check-plugin-list.sh steady passes on that list;
# 2. plugin-guard's hook, run by its linked path, ends with status 0 and prints nothing; ten more runs are timed, and
#    their times go to $P2/guard-cost.txt, which must not exist;
# 3. with one install record of another marketplace planted in the scratch home's installed_plugins.json, the list
#    holds it (if not, COULD NOT RUN), the hook prints one systemMessage that names it and no path of the scratch home,
#    and steady fails on it;
# 4. Claude Code itself runs the hook at a session's start: claude --init-only (its Setup and SessionStart hooks, then
#    exit; no model call) writes a debug log that holds the hook's message with the plant (if not, COULD NOT RUN), and
#    none once the plant is removed.
# Outcomes as the scripts': PASS 0, FAIL 1, COULD NOT RUN 2.
set -u
export LC_ALL=C
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
P2=$M/reference/phase-2
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
N=$P2/declared-plugins.txt
COST=$P2/guard-cost.txt
H=$M/work/p2-guard-home
cnr() { echo "COULD NOT RUN: $*"; exit 2; }
problems=0
wrong() { echo "WRONG: $*"; problems=$((problems + 1)); }
[ -r "$N" ] || cnr "cannot read $N"
[ ! -e "$COST" ] || cnr "$COST exists already"
mkdir "$H" || cnr "cannot make $H (does it exist already?)"
trap 'rm -rf "${H:?}"' EXIT
REV=$(git -C "$R" rev-parse --verify HEAD) || cnr "git rev-parse HEAD failed in $R"
G=$(nix build --no-link --print-out-paths "git+file://$R?rev=$REV#homeConfigurations.fcaddet.activationPackage" </dev/null 2>"$H/build.err") \
  || { tail -n 20 "$H/build.err" | sed 's/^/    /'; cnr "cannot build fcaddet's generation at $REV"; }
S=$G/home-files/.claude/skills
ls "$S" | cmp -s - "$N" || cnr "the plugins linked in $S are not the names of $N"
mkdir -p "$H/.claude/skills" "$H/project" "$H/tmp" || cnr "cannot make the scratch home's folders"
while IFS= read -r n; do ln -s "$S/$n" "$H/.claude/skills/$n" || cnr "cannot link $n"; done <"$N"
hook=$H/.claude/skills/plugin-guard/hooks/session-start
[ -x "$hook" ] || cnr "no hook at $hook"
JQ=$(nix shell --inputs-from "$R" nixpkgs#jq -c sh -c 'command -v jq' </dev/null 2>/dev/null) && [ -x "$JQ" ] || cnr "cannot get jq"
unset_args=() left_out=()
for v in $(compgen -e); do
  case $v in CLAUDECODE | CLAUDE_PID | CLAUDE_EFFORT | CLAUDE_CODE_*) unset_args+=(-u "$v"); left_out+=("$v") ;; esac
done
echo "runs without: ${left_out[*]:-nothing}"
# run CMD...: CMD in the scratch home, from its project folder, with no network; the XDG folders and TMPDIR are the
# scratch home's too, so that nothing is written in the user's own folders or in /tmp.
run() {
  (cd "$H/project" && env "${unset_args[@]}" HOME="$H" CLAUDE_CONFIG_DIR="$H/.claude" XDG_CONFIG_HOME="$H/.config" \
    XDG_CACHE_HOME="$H/.cache" XDG_DATA_HOME="$H/.local/share" XDG_STATE_HOME="$H/.local/state" TMPDIR="$H/tmp" unshare -rn "$@")
}
# steady OUT: check-plugin-list.sh steady on the scratch home's list, Claude Code's folder and jq's first on PATH.
steady() { run env PATH="$CC/bin:${JQ%/*}:$PATH" "$R/scripts/check-plugin-list.sh" steady "$N" >"$1" 2>&1; }
# list OUT: the scratch home's plugin list. Each run of Claude Code has 120 s (status 124 past that).
list() { run timeout 120 "$CC/bin/claude" plugin list --json >"$1" 2>"$1.err" </dev/null || { sed 's/^/    /' "$1.err"; cnr "claude plugin list --json failed, its stderr above (status 124 when it took over 120 s)"; }; }
said() { "$JQ" -r '.systemMessage? // empty' "$1" 2>/dev/null | head -c 600; }
messages='plugin-guard: (Claude Code lists|could not run|it cannot write)'
want="planted@planted-marketplace (user scope): a marketplace plugin outside decision 8's check"

# 1. The list, and steady on it.
list "$H/list.json"
rows=$("$JQ" -r '[.[] | select((.id | type) == "string" and (.id | endswith("@skills-dir"))) | .id | sub("@skills-dir$"; "")] | sort | .[]' "$H/list.json" | paste -sd ' ') \
  || cnr "jq cannot read the list"
echo "skills-directory rows: $rows"
if [ "$rows" = "$(paste -sd ' ' "$N")" ]; then echo "ok: the list holds the plugins of $N"; else wrong "the list's skills-directory rows are not the plugins of $N"; fi
steady "$H/steady.out"; st=$?
sed 's/^/    /' "$H/steady.out"
if [ "$st" -eq 0 ]; then echo "ok: steady passes"; else wrong "steady ended with status $st"; fi

# 2. The hook: silent, then ten timed runs.
run "$hook" >"$H/hook.out" 2>"$H/hook.err" </dev/null; st=$?
if [ "$st" -eq 0 ] && [ ! -s "$H/hook.out" ] && [ ! -s "$H/hook.err" ]; then
  echo "ok: the hook ends with status 0 and prints nothing"
else
  wrong "the hook ended with status $st, its message: $(said "$H/hook.out"), stderr: $(head -c 300 "$H/hook.err")"
fi
TIMEFORMAT=%R
for i in 1 2 3 4 5 6 7 8 9 10; do { time run "$hook" >/dev/null 2>&1 </dev/null; } 2>>"$H/times"; done
[ "$(grep -cE '^[0-9]+\.[0-9]+$' "$H/times")" -eq 10 ] || cnr "the ten times could not be read: $(paste -sd ' ' "$H/times")"
max=$(sort -n "$H/times" | tail -n 1)
echo "plugin-guard's hook, run by its linked path in a scratch home under unshare -rn, at $REV, on $(date -Is): $(paste -sd ' ' "$H/times") s; the longest $max s" >"$COST" \
  || cnr "cannot write $COST"
cat "$COST"
if awk -v m="$max" 'BEGIN { exit !(m < 4) }'; then echo "ok: each run took under 4 s, half the hook's time limit"; else wrong "a run of the hook took $max s, half its time limit or more"; fi

# 3. One planted install record of another marketplace.
{ mkdir -p "$H/planted/.claude-plugin" "$H/.claude/plugins" \
  && printf '{"name": "planted", "version": "1.0.0", "description": "planted by Task 5b, step 10"}\n' >"$H/planted/.claude-plugin/plugin.json" \
  && "$JQ" -n --arg p "$H/planted" '{version: 2, plugins: {"planted@planted-marketplace": [{scope: "user", installPath: $p, version: "1.0.0", installedAt: "2026-12-16T00:00:00.000Z"}]}}' \
    >"$H/.claude/plugins/installed_plugins.json"; } || cnr "cannot plant the install record"
list "$H/list-plant.json"
"$JQ" -e 'any(.[]; .id == "planted@planted-marketplace" and .scope == "user")' "$H/list-plant.json" >/dev/null \
  || cnr "the list does not hold the planted record, so nothing below could show the hook's warning"
echo "ok: the list holds planted@planted-marketplace (user scope)"
run "$hook" >"$H/hook-plant.out" 2>"$H/hook-plant.err" </dev/null; st=$?
if [ "$st" -ne 0 ] || [ -s "$H/hook-plant.err" ]; then
  wrong "with the plant, the hook ended with status $st, stderr: $(head -c 300 "$H/hook-plant.err")"
elif [ "$(wc -l <"$H/hook-plant.out")" -ne 1 ] || ! "$JQ" -e -s --arg w "$want" --arg h "$H" \
  'length == 1 and (.[0] | type == "object" and keys == ["systemMessage"] and (.systemMessage | startswith("plugin-guard: Claude Code lists a plugin outside") and contains($w) and (contains($h) | not)))' \
  "$H/hook-plant.out" >/dev/null 2>&1; then
  wrong "with the plant, the hook printed: $(head -c 600 "$H/hook-plant.out")"
else
  echo "ok: with the plant, the hook prints one systemMessage: $(said "$H/hook-plant.out")"
fi
steady "$H/steady-plant.out"; st=$?
sed 's/^/    /' "$H/steady-plant.out"
if [ "$st" -eq 1 ] && grep -qxF "WRONG: $want" "$H/steady-plant.out"; then echo "ok: steady fails on the plant, naming it"; else wrong "steady ended with status $st on the plant, without the line WRONG: $want"; fi

# 4. Claude Code runs the hook at a session's start, with the plant, then without it (status 124: a run took over 120 s).
run timeout 120 "$CC/bin/claude" --init-only --debug-file "$H/init-plant.log" >"$H/init-plant.out" 2>&1 </dev/null; st=$?
n=$(grep -cE "$messages" "$H/init-plant.log" 2>/dev/null) || n=0
echo "claude --init-only with the plant: status $st; lines of its debug log with plugin-guard's message: $n"
if [ "$n" -eq 0 ]; then
  echo "    the debug log's lines that name plugin-guard:"; grep -n 'plugin-guard' "$H/init-plant.log" 2>/dev/null | head -n 20 | cut -c1-300 | sed 's/^/    /'
  echo "    the run's output:"; head -n 20 "$H/init-plant.out" | cut -c1-300 | sed 's/^/    /'
  cnr "the debug log of claude --init-only with the plant holds no message of plugin-guard, so it cannot show whether Claude Code runs the hook"
fi
grep -m 1 -E "$messages" "$H/init-plant.log" | grep -qF "$want" && echo "ok: with the plant, Claude Code ran the hook at the session's start, and its message names the plant" \
  || wrong "with the plant, the debug log's message of plugin-guard does not name the plant: $(grep -m 1 -E "$messages" "$H/init-plant.log" | cut -c1-600)"
rm -r "$H/.claude/plugins" "$H/planted" || cnr "cannot remove the plant"
list "$H/list-clean.json"
"$JQ" -e 'any(.[]; .id == "planted@planted-marketplace") | not' "$H/list-clean.json" >/dev/null || cnr "the list still holds the plant after its removal"
run timeout 120 "$CC/bin/claude" --init-only --debug-file "$H/init-clean.log" >"$H/init-clean.out" 2>&1 </dev/null; st=$?
echo "claude --init-only without the plant: status $st"
[ -s "$H/init-clean.log" ] || cnr "claude --init-only without the plant wrote no debug log"
if grep -qE "$messages" "$H/init-clean.log"; then
  wrong "without the plant, the debug log holds: $(grep -m 3 -E "$messages" "$H/init-clean.log" | cut -c1-300)"
else
  echo "ok: without the plant, the debug log holds no message of plugin-guard"
fi

if [ -d "$H/tmp/claude-0" ]; then echo "Claude Code's temporary folder was in the scratch home"; else echo "no temporary folder of Claude Code in the scratch home"; fi
if [ "$problems" -eq 0 ]; then
  echo "PASS: plugin-guard at run time: Claude Code lists the 15 plugins, steady passes on them, the hook is silent and names a planted marketplace plugin, and Claude Code runs it at a session's start"
  exit 0
fi
echo "FAIL: $problems problem(s) with plugin-guard at run time"
exit 1
```
Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
chmod 755 "$M/work/p2-guard-runtime.sh"; bash -n "$M/work/p2-guard-runtime.sh" && echo "syntax ok"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: plugin-guard at run time in a scratch home, timed runs of its hook" --eta 5 --uses cpu,gpu -- "$R/scripts/run-check.sh" "$L" "plugin-guard at run time, in a scratch home: the 15 plugins listed, the hook silent, a planted plugin named, the hook run by Claude Code at a session's start" -- "$M/work/p2-guard-runtime.sh"
```
Run the last command with Bash `run_in_background: true` (timed runs take both locks). Then:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
rm "$M/work/p2-guard-runtime.sh"; ls -d "$M/work/p2-guard-home" 2>&1
```
Expected:
1. `syntax ok`.
2. "runs without: …", the names of the variables left out (never their values); "skills-directory rows: …" with the 15 names, and "ok: the list holds the plugins of …/declared-plugins.txt"; `steady`'s PASS, indented, then "ok: steady passes".
3. "ok: the hook ends with status 0 and prints nothing"; the line of `$P2/guard-cost.txt` with ten times and the longest; "ok: each run took under 4 s, half the hook's time limit".
4. "ok: the list holds planted@planted-marketplace (user scope)"; "ok: with the plant, the hook prints one systemMessage: plugin-guard: Claude Code lists a plugin outside dothome's decision 8 check, or one of dothome's plugins is not loaded: planted@planted-marketplace (user scope): a marketplace plugin outside decision 8's check. The same lines: dothome's scripts/check-plugin-list.sh steady."; `steady`'s indented WRONG line for the plant and its FAIL, then "ok: steady fails on the plant, naming it".
5. "claude --init-only with the plant: status S; lines of its debug log with plugin-guard's message: n", n at least 1; "ok: with the plant, Claude Code ran the hook at the session's start, and its message names the plant"; "claude --init-only without the plant: status S"; "ok: without the plant, the debug log holds no message of plugin-guard".
6. One of "Claude Code's temporary folder was in the scratch home" and "no temporary folder of Claude Code in the scratch home", which only informs; then PASS "plugin-guard at run time: …", and `heavy-job: done, status 0`; then `ls` says there is no such file or folder.

The planner could not run this script (it may not run Claude Code); it ran a copy in scratch with a stand-in for claude, and with a copy of the built plugin-guard whose hook runs that stand-in, so that no real Claude Code ran. With a stand-in that lists the linked plugins and the planted record and runs the hook for `--init-only`, it passed. With one whose `--init-only` does not run the hook, it ended with COULD NOT RUN at part 4; with one that lists a marketplace plugin of a project at every call, FAIL with 3 problems; with one that ignores the planted record, COULD NOT RUN at part 3. The lead of this work then ran it under Claude Code 2.1.337 on 2026-12-16, at about 11:53, in scratch: the script of an earlier form of this step, which did not yet set TMPDIR, with only R and M changed to scratch folders and TMPDIR set to a scratch folder, on the planner's scratch clone at that form's plugin-guard commit, whose plugin-guard files and test differ from this plan's only in the hook's time-limit line, comment and message, `rows.jq`'s comment on synced plugins, and the test's texts of the time limit and its case slow (with comments of `claude-code.nix` and `claude-code/check-plugin-programs.sh`). PASS at all four parts: the 15 skills-directory rows, and `steady`'s PASS on the list's 20 rows; the hook silent, its ten runs 0.135 to 0.142 s; the plant listed, the hook's one systemMessage naming it with no path, and `steady` failing on it with the one WRONG line; `claude --init-only` with the plant, status 0 and 3 lines of its debug log with the hook's message, and without the plant, status 0 and none.

A FAIL stops the work and goes to the user (rule 3) with its lines. A COULD NOT RUN goes to the user too. At part 3, it means that Claude Code 2.1.337 did not list a record of that form, so the hook's warning about a marketplace plugin rests on the test's stand-ins alone. At part 4, it means that the debug log of `--init-only` did not show the hook's message: the hook may not run there (without a credential, for example), or the log may not hold hook output in that form, and its lines that name plugin-guard are printed. The user then decides whether the first new session after the switch (Task 14, steps 1 and 3) is the check, or whether this step is revised. In every case the scratch home is deleted at the script's exit, and `$P2/guard-cost.txt`, written at part 2, stays.

- [ ] **Step 11: Review (rule 12), report to the user, and go on to Task 6**

This review covers steps 5 to 10: their lines of `$L`, the outputs of steps 5, 7, 7a, 9 and 10, and `git show` of the plugin-guard commit (step 8). The test commit had its own review at step 4a. Its findings are handled as rule 12 says; a fix commit carries the line `Phase-2-undo: keep` and keeps to plugin-guard's files, as this task's introduction says. The report gives the hook's times from `$P2/guard-cost.txt` as what they are, its times in a scratch home that holds the 15 plugins and nothing else, and never as its cost in the user's home, where `claude plugin list --json` alone took 0.57 to 0.63 s (this task's introduction); that cost is measured after the switch, at Task 14, step 1, whose times become that file's second line, and Task 14's report gives them.

### Task 6: Update the three plugin inputs (spec item 1)

**Files:**
- Modify: `flake.lock` (not committed in this task)

- [ ] **Step 1: The starting state**

```bash
R=/home/francois/Devel/nix/dothome; P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
git -C "$R" status --porcelain; echo "porcelain-end"
cmp "$P2/dothome-flake.lock.before" "$R/flake.lock" && echo "the lock is as saved in Task 0"
nix --version
```
Expected:
1. Nothing before `porcelain-end`.
2. "the lock is as saved in Task 0".
3. `nix (Nix) 2.36.…`.

- [ ] **Step 2: The upstream heads, read independently of the lock**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
"$R/scripts/run-check.sh" "$L" "item 1: the upstream heads of the three plugin inputs" -- "$R/scripts/upstream.sh" heads "$R/flake.lock" "$P2/heads.txt" superpowers claude-plugins-official huggingface-skills
cat "$P2/heads.txt"
```
Expected:
1. PASS "3 head(s) written".
2. Three lines:
   - `superpowers=522986dabe61efd8bee711a6ffe30df679cf6195`
   - `claude-plugins-official=c976f697a0dd0ea98e9836908c6954f490674239`
   - `huggingface-skills=b6c2970abe68217cdca8236c92c1cb82cbb1b0c7`

A different head is not a stop. Rule 8 applies, and the report says so.

- [ ] **Step 3: Red: the lock is not at those heads yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
revs=(); while IFS= read -r l; do revs+=(--rev "$l"); done < "$P2/heads.txt"
echo "${#revs[@]} arguments: ${revs[*]}"
"$R/scripts/run-check.sh" "$L" "red: the lock is not at the upstream heads yet" --expect 1 --expect-text "WRONG: superpowers is locked at" -- "$R/scripts/check-lock-pins.sh" "$R/flake.lock" "${revs[@]}" --rev claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011 --unpinned superpowers --unpinned claude-plugins-official --unpinned huggingface-skills --not-flake superpowers --not-flake claude-plugins-official --not-flake huggingface-skills --same claude-code/nixpkgs=nixpkgs --unchanged-since "$P2/dothome-flake.lock.before" --except superpowers --except claude-plugins-official --except huggingface-skills
```
Expected:
1. `6 arguments: --rev superpowers=… --rev claude-plugins-official=… --rev huggingface-skills=…`.
2. FAIL, then `as expected`. The three heads' `--rev` lines are wrong, because the lock holds phase 1's revisions. Every other expectation is ok.

- [ ] **Step 4: The update**

```bash
R=/home/francois/Devel/nix/dothome
nix flake update superpowers claude-plugins-official huggingface-skills --flake "$R"
git -C "$R" status --porcelain
```
Expected:
1. Three "Updated input" lines, each from phase 1's revision to the head in `heads.txt`.
2. Only ` M flake.lock`.

- [ ] **Step 5: Green: the same lock check**

Run the exact commands of step 3 without `--expect 1` and its `--expect-text`, labelled `item 1: the lock at the upstream heads, Claude Code unchanged`.

Expected: PASS, with 12 expectations: the four `--rev`, the three `--unpinned`, the three `--not-flake`, the `--same`, and the `--unchanged-since`. The `--except` options belong to `--unchanged-since` and are not counted.

- [ ] **Step 6: The release tags of the new revisions**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "item 1: the release tags of the new revisions" -- "$R/scripts/upstream.sh" tags "$R/flake.lock" superpowers claude-plugins-official huggingface-skills
```
Expected: "superpowers: … at 522986da…: v7.1.0 (…)", then "no tag" for the other two, then PASS.

- [ ] **Step 7: Review (rule 12), report to the user, and go on to Task 7**

Until Task 9, `git -C "$R" checkout -- flake.lock` undoes this task.

---

### Task 7: Read and report before building (spec item 2)

**Files:** none changed. Records in `$P2`.

- [ ] **Step 1: The plugin folders at the new revisions**

This downloads the new trees: a fetch, not a build.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
"$R/scripts/run-check.sh" "$L" "item 2: the plugin folders at the new revisions" -- "$R/scripts/upstream.sh" trees "$R/flake.lock" "$P2/trees-new.map" "@$D"
```
Expected: three "… NAR hash … as locked" lines at the new revisions, then PASS "14 plugin folder(s) mapped in …/trees-new.map".

- [ ] **Step 2: What changed in each plugin**

The FAIL is the report: it lists the plugins that changed.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
"$R/scripts/run-check.sh" "$L" "item 2: what changed in each plugin" --expect 1 --expect-text "of 14 plugins changed" -- "$R/scripts/plugin-tree.sh" changes "$P2/trees-old.map" "$P2/trees-new.map"
```
Expected: FAIL "6 of 14 plugins changed", then `as expected`. In name order:
1. claude-code-setup, claude-md-management, code-review, code-simplifier, commit-commands, plugin-dev, pr-review-toolkit and skill-creator: "unchanged", with 1, 2, 1, 1, 3, 11, 7 and 1 lines. Here "unchanged" means the same component lines; six of these eight have changed files (fact 6).
2. explanatory-output-style: CHANGED, as many lines before as after. Removed `hook SessionStart ${CLAUDE_PLUGIN_ROOT}/hooks-handlers/session-start.sh`; added `hook SessionStart bash "${CLAUDE_PLUGIN_ROOT}/hooks-handlers/session-start.sh"`.
3. hookify: CHANGED, as many lines before as after. 4 hook lines removed and 4 added. Each pair runs the same `python3` script; the new line puts quotes around the script path.
4. ralph-loop: CHANGED, as many lines before as after. Its Stop hook line now runs the same script through `bash "${CLAUDE_PLUGIN_ROOT}/hooks/stop-hook.sh"`.
5. security-guidance: CHANGED (1 lines before, 4 after).
   - Removed: `hook PreToolUse python3 ${CLAUDE_PLUGIN_ROOT}/hooks/security_reminder_hook.py`.
   - Added: 4 hook lines, for PostToolUse, SessionStart, Stop and UserPromptSubmit, each through `bash "${CLAUDE_PLUGIN_ROOT}/hooks/sg-python.sh" …`. The SessionStart one runs `ensure_agent_sdk.py`.
6. superpowers: CHANGED (19 lines before, 16 after).
   - Removed: `agent code-reviewer`, `command brainstorm`, `command execute-plan`, `command write-plan`.
   - Added: `skill diagnosing-superpowers`.
7. huggingface-skills: CHANGED (17 lines before, 19 after).
   - Removed (14 lines): `agent AGENTS`; the skills `hugging-face-dataset-viewer`, `hugging-face-datasets`, `hugging-face-evaluation`, `hugging-face-jobs`, `hugging-face-model-trainer`, `hugging-face-paper-pages`, `hugging-face-paper-publisher`, `hugging-face-tool-builder`, `hugging-face-trackio`, `hugging-face-vision-trainer` and `transformers.js`; `skill-alias huggingface-gradio gradio`; `skill-alias transformers.js transformers-js`.
   - Added (16 skills): `hf-cloud-aws-context-discovery`, `hf-cloud-python-env-setup`, `hf-cloud-sagemaker-deployment-planner`, `hf-cloud-sagemaker-iam-preflight`, `hf-cloud-sagemaker-production-defaults`, `hf-cloud-serving-image-selection`, `hf-mem`, `huggingface-datasets`, `huggingface-papers`, `huggingface-spaces`, `huggingface-trackio`, `huggingface-vision-trainer`, `huggingface-zerogpu`, `train-sentence-transformers`, `transformers-js` and `trl-training`.
   - Unchanged: `skill hf-cli`, `skill huggingface-gradio` and `mcp huggingface-skills`.

- [ ] **Step 3: The names a session should show after the update**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
"$R/scripts/run-check.sh" "$L" "item 2: the names a session should show after the update" -- "$R/scripts/plugin-tree.sh" session-names "$P2/trees-new.map" "$P2/session-names-new.txt"
wc -l < "$P2/session-names-new.txt"; grep -c -F '|' "$P2/session-names-new.txt"; grep -F '|' "$P2/session-names-new.txt"
```
Expected:
1. PASS "69 names for 14 plugins written to …".
2. `69`, then `1`.
3. `skill hookify:writing-rules|hookify:writing-hookify-rules`.

- [ ] **Step 4: Every cited plugin skill still exists**

Only the first 5 lines of each plan are read, which is where the "REQUIRED SUB-SKILL" line is. The plan bodies name planted, non-existent skills on purpose, for the controls of Tasks 2 and 5. Set `PLAN2` to this plan's path, if it was saved somewhere other than the suggested one.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
PLAN2=$R/docs/superpowers/plans/2026-12-13-claude-code-plugins-phase-2.md
awk 'FNR <= 5 && index($0, "REQUIRED SUB-SKILL")' "$R/docs/superpowers/plans/2026-12-13-claude-code-plugins.md" "$PLAN2" > "$P2/plan-headers.txt"
wc -l < "$P2/plan-headers.txt"
"$R/scripts/run-check.sh" "$L" "item 2: the plugin skills cited by CLAUDE.md, the plan headers and the user's skills exist after the update" -- "$R/scripts/plugin-tree.sh" cited "$P2/trees-new.map" /home/francois/.claude/CLAUDE.md "$P2/plan-headers.txt" /home/francois/.claude/skills/controlled-comparison/SKILL.md /home/francois/.claude/skills/expert-debate/SKILL.md /home/francois/.claude/skills/heavy-jobs/SKILL.md /home/francois/.claude/skills/orca-screen-reader/SKILL.md /home/francois/.claude/skills/save-memory/SKILL.md
```
Expected:
1. `2`.
2. "ok: superpowers:executing-plans", "ok: superpowers:subagent-driven-development" and "ok: superpowers:writing-plans". Then PASS "7 citation(s) of 3 name(s), all present".

- [ ] **Step 5: Layout, Claude Code version, line 1 of the 13 patched files, decision 8's check, and the commands it cannot see into**

Spec step 2 item 2 asks whether the 13 files of fact 17 still start with `#!/bin/bash`, and for every file or command of the new revisions that breaks decision 8: "The build fails on either, by design; the report lists them, and the user decides." So in this step, for these 27 checks only (13 line-1 checks, and the check on the 14 folders), a FAIL or a COULD NOT RUN does not stop the work (rule 3): each is a finding of the report, and Task 8 asks the user about it before anything is built. The block's own COULD NOT RUN lines (a list that does not give 13 files, a name missing from the map) still stop it. The listing of the commands that decision 8's check cannot see into (`unseen`, the user's decision of 2026-12-15) is not one of the 27: it fails nothing, and its COULD NOT RUN stops the work (rule 3), as any other tool's does, with one exception (the plan review of 2026-12-15): a COULD NOT RUN that names a file of a new plugin folder that decision 8's check also could not read in this block (the check's own COULD NOT RUN on that folder names the same file) is not a stop. It goes into the report beside that finding of the check (Task 8, item 4). The listing stops at that file, so the report also names the plugin folders that have no `read:` line, which it did not reach.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; S=$R/scripts/check-plugin-sources.sh; F=$M/reference/patched-files.txt
"$R/scripts/run-check.sh" "$L" "item 2: the new plugin folders are self-contained and named as configured" -- "$S" layout "$P2/trees-new.map"
"$R/scripts/run-check.sh" "$L" "item 2: no plugin asks for a Claude Code newer than 2.1.337" -- "$S" engines "$P2/trees-new.map" 2.1.337
[ "$(grep -c . "$F")" = 13 ] || { echo "COULD NOT RUN: $F does not list 13 files"; exit 2; }
while read -r n p; do d=$(awk -v n="$n" '$1 == n { print $2 }' "$P2/trees-new.map"); if [ -n "$d" ]; then "$R/scripts/run-check.sh" "$L" "item 2: line 1 of $n's $p at the new revision" -- "$S" first-line "$d/$p" '#!/bin/bash' </dev/null; else echo "COULD NOT RUN: $n is not in $P2/trees-new.map"; fi; done <"$F"
while read -r n d; do "$R/scripts/run-check.sh" "$L" "item 2: decision 8's check on $n at the new revision" -- nix shell --inputs-from "$R" nixpkgs#jq --command "$R/claude-code/check-plugin-programs.sh" "$n" "$d" </dev/null; done <"$P2/trees-new.map"
RL_NEW=$(awk '$1 == "ralph-loop" { print $2 }' "$P2/trees-new.map")
grep -n -F 'setup-ralph-loop.sh' "$RL_NEW/commands/ralph-loop.md"
grep -n -F 'stop-hook.sh' "$RL_NEW/hooks/hooks.json"
"$R/scripts/run-check.sh" "$L" "item 2: the commands decision 8's check cannot see into, at the new revisions, for the user" -- "$S" unseen "$P2/trees-old.map" "$P2/trees-new.map"
```
Expected:
1. PASS "14 plugin folder(s) self-contained and named as configured (12 marketplace entries read)". An `engines` key on a marketplace entry would show here, as "its marketplace entry also sets: engines", since an entry may carry only description keys. Item 2 reads the manifests and the front matter.
2. 14 "ok" lines and two information lines, the `compatibility:` lines of `skills/hf-cli` and `skills/transformers-js`. Then PASS.
3. Line 1 of the 13 files (fact 5): PASS "line 1 of … is exactly #!/bin/bash" for ralph-loop's 2 and plugin-dev's 10; for huggingface-skills' `find_models_by_paper.sh`, COULD NOT RUN "cannot read …": the file is gone.
4. Decision 8's check on the 14 new folders (fact 5): PASS, with its counts, for 11; FAIL, with the check's lines, for 3:
   - plugin-dev: ten lines, its listed files, line 1 `#!/bin/bash`;
   - ralph-loop: lines that name only its two listed files: their line 1, and the ```` ```! ```` block of `commands/ralph-loop.md`, which runs `setup-ralph-loop.sh` by its path;
   - superpowers: one break line, `hooks/session-start` (line 1 `#!/bin/sh`), and three lines of cases not handled: `hooks/run-hook.cmd` (the pinned file changed, and the check does not read its body), and the keys `shell` and `powershell` of its SessionStart hook in `hooks/hooks.json` (keys the check does not know).
5. The command file runs `${CLAUDE_PLUGIN_ROOT}/scripts/setup-ralph-loop.sh` by its path, not through `bash`, so the patch is still needed.
6. The hook runs `bash "${CLAUDE_PLUGIN_ROOT}/hooks/stop-hook.sh"`.
7. The commands that decision 8's check cannot see into (its known limits): 14 `read:` lines, which add up to 16 commands in JSON files, 22 in markdown and 120 `#!/usr/bin/env` lines (fact 5's 133 `#!` lines less its 13 others). Then the same 5 `UNSEEN` lines as Task 3, step 5b, plugin-dev's `skills/command-development/SKILL.md` at lines 811, 828, 848, 849 and 863, each "(already present in the old map)": nothing new. huggingface-skills' eight `#!/usr/bin/env -S uv run` lines are not listed. Then PASS "5 command text(s) or #! line(s) listed in 1 of 14 plugin folder(s), 0 new and 5 already present in the old map; …".

Every outcome of 3 and 4 goes into the report (Task 8, item 4) as it is, with the check's lines, with one exception: a COULD NOT RUN that comes from a tool and not from the plugin is not a finding. That is a `nix shell` that failed before the check ran, or a folder of `trees-new.map` that is no longer in the store (the garbage collector removed it), which the check or `first-line` then names as unreadable; `ls -d` on the folder tells it from a file that is gone. The report lists such an outcome as "not checked, to be run again", never as a break for the user, and it is run again before Task 8 asks about item 4. Two COULD NOT RUN outcomes stay findings: a plugin's JSON file that the check cannot parse (decision 8 fails closed on it), and `first-line`'s "cannot read" for huggingface-skills' `find_models_by_paper.sh`, whose folder is there and whose file is gone. A `not handled by this check yet` line of the check is a finding too, listed apart from the breaks, in the check's words: not a defect of the plugin, a case the check must be extended to read. At fact 1's heads, only superpowers has such lines, the three of Expected 4 (the user's decisions of 2026-12-15 on a changed pinned file and on known keys). The 13 other new folders have none, read on 2026-12-15: no manifest key or front-matter key of rule 4, no key outside the check's known lists, no `settings.json` or `plugin.json` at a plugin's root, no `headersHelper` on an MCP server (plugin-dev names it only in a markdown page), and no manifest `hooks` or `mcpServers`. The listing of 7 goes into the report too, apart, each line as it is (Task 8, item 4). If Task 6 found other heads, 3, 4 and 7 may differ (rule 8): this step's output is then the reference.

- [ ] **Step 6: Read what security-guidance's new version does (finding 1; decision 12)**

Four blocks, all reads. Facts 10 to 14 were read the same way on 2026-12-13.

Block 1: its files, and whether every hook still starts through `hooks/sg-python.sh` (spec item 2).
```bash
P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map"); H=$SG_NEW/hooks
echo "files: $(find "$SG_NEW" -type f | wc -l), under tests/: $(find "$SG_NEW/tests" -type f | wc -l)"; find "$H" -type f -printf '%f\n' | LC_ALL=C sort | tr '\n' ' '; echo
python3 -I - "$H/hooks.json" <<'EOF'
import json, re, sys
form = re.compile(r'^bash "\$\{CLAUDE_PLUGIN_ROOT\}/hooks/sg-python\.sh" "\$\{CLAUDE_PLUGIN_ROOT\}/hooks/([A-Za-z0-9_]+\.py)"$')
with open(sys.argv[1], encoding="utf-8") as f:
    data = json.load(f)
n = other = 0
for event, groups in data["hooks"].items():
    for g in groups:
        for h in g["hooks"]:
            n += 1
            m = form.match(h.get("command", ""))
            other += m is None
            extra = ["%s=%s" % (k, json.dumps(h[k])) for k in ("timeout", "holdsTools", "asyncRewake", "if") if k in h]
            print("%s %s %s: %s; %s" % ("ok" if m else "OTHER FORM", event, g.get("matcher", "-"),
                                        m.group(1) if m else h.get("command"), ", ".join(extra)))
print("%d hook commands, %d of another form" % (n, other))
EOF
grep -n -E '^for cmd in' "$H/sg-python.sh"
```
Expected:
1. `files: 131, under tests/: 110`, then one line with the 17 file names of `hooks/`, among them `_base.py`, `ensure_agent_sdk.py` and `sg-python.sh`.
2. These 10 lines:
```
ok SessionStart -: ensure_agent_sdk.py; timeout=180
ok UserPromptSubmit -: security_reminder_hook.py; holdsTools=true
ok PostToolUse Edit|Write|MultiEdit|NotebookEdit: security_reminder_hook.py; timeout=60
ok PostToolUse Bash: security_reminder_hook.py; asyncRewake=true, if="Bash(git*commit*)"
ok PostToolUse Bash: security_reminder_hook.py; asyncRewake=true, if="Bash(git*push*)"
ok PostToolUse Bash: security_reminder_hook.py; asyncRewake=true, if="Bash(gt *)"
ok PostToolUse PowerShell: security_reminder_hook.py; asyncRewake=true, if="PowerShell(git*commit*)"
ok PostToolUse PowerShell: security_reminder_hook.py; asyncRewake=true, if="PowerShell(git*push*)"
ok Stop -: security_reminder_hook.py; asyncRewake=true
9 hook commands, 0 of another form
```
3. 5 `for cmd in` lines; the first tries `python3.13` down to `python3.10`.

A line `OTHER FORM` means a hook that the launcher of choice 6 would not reach: it goes to the user, and Task 9b's patch refuses to build.

Block 2: the SDK nixpkgs gives, against upstream's latest (spec item 2); the interpreters upstream would pick; the telemetry switches (finding 1). It reads from GitHub and cache.nixos.org (rule 9). The last line reads three named keys of `settings.json`'s `env` and prints only whether each is set.
```bash
R=/home/francois/Devel/nix/dothome
nix eval --raw --impure --expr "let f = builtins.getFlake \"git+file://$R\"; p = f.homeConfigurations.fcaddet.pkgs.python3; in p.version + \" \" + p.pkgs.claude-agent-sdk.version + \" \" + p.pkgs.claude-agent-sdk.outPath"; echo
SDK=$(nix eval --raw --impure --expr "(builtins.getFlake \"git+file://$R\").homeConfigurations.fcaddet.pkgs.python3.pkgs.claude-agent-sdk.outPath")
nix path-info --store https://cache.nixos.org "$SDK" >/dev/null 2>&1 && echo "in cache.nixos.org" || echo "NOT in cache.nixos.org"
GIT_TERMINAL_PROMPT=0 GIT_ASKPASS= SSH_ASKPASS= git -c credential.helper= -c core.askPass= ls-remote --tags https://github.com/anthropics/claude-agent-sdk-python 'v0.2.*' | sed -E 's#.*refs/tags/##; s#\^\{\}$##' | sort -V -u | tail -n 1
for p in python3.13 python3.12 python3.11 python3.10 python3; do printf '%s: %s\n' "$p" "$(command -v "$p" || echo absent)"; done
python3 -c 'import importlib.util, sys; print(sys.version.split()[0], "claude_agent_sdk present:", importlib.util.find_spec("claude_agent_sdk") is not None)'
python3 -I -c 'import json, os; e = json.load(open(os.path.expanduser("~/.claude/settings.json"), encoding="utf-8")).get("env") or {}; [print(k + ":", "set" if k in e else "not set", "in settings.json,", "set" if k in os.environ else "not set", "here") for k in ("DISABLE_TELEMETRY", "DO_NOT_TRACK", "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC")]'
```
Expected:
1. `3.14.10 0.2.180 /nix/store/lbsgzb9jk398gx40q2aibvw9j4ihbjbl-python3.14-claude-agent-sdk-0.2.180`.
2. `in cache.nixos.org`.
3. `v0.2.192`. A later tag goes into the report; it is not a stop.
4. `python3.13` to `python3.10`: absent; `python3`: `/etc/profiles/per-user/francois/bin/python3`.
5. `3.14.10 claude_agent_sdk present: False`.
6. Three lines, each "not set in settings.json, not set here". Any "set" goes into finding 1.

The two `nix eval` lines read the working tree (no `?rev=`), where the lock Task 6 updated is not committed yet (Task 9 commits it); what they print comes from the configuration's `pkgs` (nixpkgs and the nixvim and vscode-extensions overlays), none of them among the three inputs Task 6 moved, so no commit needs naming.

Block 3: the README's lines on cost, log and usage numbers; its switch table; and the code lines facts 10 cites.
```bash
P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map"); H=$SG_NEW/hooks
grep -n -E 'newest Opus|cost tokens|log\.txt. \(override|in the .metrics. field|MAX_COMMIT_REVIEWS_PER_HOUR' "$SG_NEW/README.md"
grep -n -E '^\| `(SECURITY_GUIDANCE_DISABLE|ENABLE_)' "$SG_NEW/README.md" | cut -c1-80; echo "ENABLE_SECURITY_REMINDER in the README: $(grep -c -F ENABLE_SECURITY_REMINDER "$SG_NEW/README.md")"
grep -n -E '^ENABLE_STOP_REVIEW = |^CONTINUATION_SUFFIX = |^NO_EDIT_RECORD_NOTE = |^def handle_user_prompt_submit|debug_log\("Stop hook: ENABLE_STOP_REVIEW=0"\)|^def _maybe_bootstrap_agent_sdk_async|"SG_AGENTIC_NO_RACE"' "$H/security_reminder_hook.py"
grep -n -E '^def _user_cli_path|^    cli_path = os.environ.get\("SG_AGENTIC_CLI_PATH"\)|^def _format_vulns_guidance|if os.environ.get\("SG_AGENTIC_DEBUG_DIR"\)|^def _agentic_context_dir' "$H/llm.py"
grep -n -E '^def _sdk_on_syspath|^(NOOP_SYSTEM|NOOP_VENV|BUILT|BUILD_FAILED|SKIP_SENTINEL|HOOK_PY_INCOMPATIBLE|BUILT_TARGET|NOOP_TARGET|SKIP_COOLDOWN|SKIP_REVIEWS_OFF) = ' "$H/ensure_agent_sdk.py"
grep -n -E '^def (agent_sdk_dir|llm_reviews_switched_off|write_hook_output)' "$H/_base.py"; grep -n -E '^def format_findings' "$H/review_api.py"; grep -n -E '^def capture_git_baseline|^_SNAPSHOT_BUDGET_S' "$H/diffstate.py"
```
Expected:
1. 5 README lines: 11 (the end-of-turn review, "the newest Opus by default"), 89 (at most 20 commit reviews and 20 push reviews per session per hour), 147 (the debug log, `~/.claude/security/log.txt`), 153 (the usage numbers, "in the `metrics` field") and 166 ("they cost tokens (or subscription usage) on top of your own session").
2. The 6 switch rows, lines 83 to 88, then `ENABLE_SECURITY_REMINDER in the README: 0`.
3. `security_reminder_hook.py`: lines 196, 228, 241, 907, 1730, 3372 and 3832.
4. `llm.py`: lines 1012, 1015, 1776, 2466 and 2772.
5. `ensure_agent_sdk.py`: the ten outcome codes at lines 81, 82, 83, 84, 88, 89, 98, 99, 100 and 110 (0, 1, 2, 3, 5, 6, 7, 8, 9 and 10), then `_sdk_on_syspath` at line 1039.
6. `_base.py`: lines 77, 90 and 270; `review_api.py`: line 378; `diffstate.py`: lines 629 and 691.

Block 4: every line of the hooks that carries a text telling Claude what to do with findings (spec item 2: the patch's guard catches a changed text, not a new one). Two engines count the same pattern.
```bash
P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map"); H=$SG_NEW/hooks
RX='"rewakeMessage"|additional_context=\(|"additional_context": \(|"additionalContext":|^(CONTINUATION_SUFFIX|NO_EDIT_RECORD_NOTE|PROVENANCE_BANNER|_FIX|_AMEND|_REWRITE) = |Address each|Suggested fix'
find "$H" -maxdepth 1 -type f \( -name '*.py' -o -name hooks.json \) -print0 | LC_ALL=C sort -z | xargs -0 grep -n -H -E -- "$RX" | sed "s|^$H/||" | cut -c1-150
python3 -I - "$H" "$RX" <<'EOF'
import os, re, sys
hooks, rx = sys.argv[1], re.compile(sys.argv[2])
n = 0
for f in sorted(os.listdir(hooks)):
    if f.endswith(".py") or f == "hooks.json":
        with open(os.path.join(hooks, f), encoding="utf-8") as fh:
            n += sum(1 for line in fh if rx.search(line))
print("python count: %d" % n)
EOF
```
Expected: 22 lines, then `python count: 22`. They fall into four groups:
1. Rewritten by the patch (10): `hooks.json` lines 44, 52, 60, 73, 81 and 95 (the six `rewakeMessage` values); `llm.py` line 1795 and `review_api.py` line 388 (the preamble); `security_reminder_hook.py` lines 228 (`CONTINUATION_SUFFIX`) and 241 (`NO_EDIT_RECORD_NOTE`).
2. Left as they are by decision 12 (5): `llm.py` line 1804 and `review_api.py` line 405 ("Suggested fix"); `key_scan.py` lines 335, 342 and 343 (`_FIX`, `_AMEND` and `_REWRITE`).
3. Lines that pass those texts on and add no instruction of their own (5): `security_reminder_hook.py` lines 1986 (the commit findings: banner, preamble, note and suffix), 3193 (a push: the same), 3332 (the Stop notice that new files were left out, with the suffix), 3790 (the end-of-turn findings) and 4081 (the pattern warnings, out of the rule).
4. Neither (2): `_base.py` line 210 (`PROVENANCE_BANNER`, which only names the source) and `ensure_agent_sdk.py` line 1497 (a one-time notice that the reviewer cannot start).

Any other line is a new text: the report quotes it, and Task 8 asks the user about it before the choice.

If any of these differs, the report says how, next to finding 1. The report gives finding 1 in words, with these lines after it as its evidence.

- [ ] **Step 7: Red runs of the after-switch checks, with no model call**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
"$R/scripts/run-check.sh" "$L" "red: the session before the update does not show the new names" --expect 1 --expect-text "WRONG: the session shows no" -- "$R/scripts/probe-session-skills.sh" --reuse --require "$P2/session-names-new.txt" "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
"$R/scripts/run-check.sh" "$L" "red: the live plugin links are not the new folders yet" --expect 1 --expect-text "problem(s) among 14 plugins" -- "$R/scripts/compare-plugins.sh" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-new.map" "@$D"
```
Expected:
1. 16 WRONG lines, then "required names: 69, shown: 53", then FAIL, then `as expected`.
   - The 16 are `skill superpowers:diagnosing-superpowers` and 15 of the 16 new huggingface-skills skills.
   - `transformers-js` is not among them, because the old session already shows that name, as the front-matter name of `transformers.js`.
   - If there are 17 WRONG lines, the old session showed only the folder name. Report it; it is not a stop.
2. FAIL "12 problem(s) among 14 plugins", then `as expected`.
   - The 12 that FAIL: the six whose components changed (superpowers, huggingface-skills, security-guidance, explanatory-output-style, hookify and ralph-loop), and the six of fact 6 whose files changed under the same names (claude-code-setup, code-review, commit-commands, plugin-dev, pr-review-toolkit and skill-creator), each with its difference lines.
   - claude-md-management and code-simplifier PASS: their files are the same at both revisions.
   - It runs without `--patched`, so that its outcome does not hang on the state of the 13 patched files at the new revisions, which step 5 reads and Task 8 reports. ralph-loop, plugin-dev and huggingface-skills are among the 12 for their own changes; their patched files add difference lines under them.
   - Another split goes into the report as it is; it is not a stop.

- [ ] **Step 8: The texts to read for the contradiction report, and how each is read**

Step 2 item 2 of the spec also asks for every new or changed skill, agent prompt or command of the 14 plugins whose text contradicts a rule of the user's global `CLAUDE.md` (any of its sections, as the user decided on 2026-12-14), and for the texts some hooks inject. This step lists them with how each is read, as the spec's amendment of 2026-12-14 sets it; step 9 reads them.
- Read whole: each skill's `SKILL.md`, each agent prompt and command, a skill's other Markdown files except huggingface-skills' (`--search-docs huggingface-skills`), and the six superpowers scripts that print instructions to Claude or a subagent (one `--whole` each).
- Read where the word search points: huggingface-skills' other Markdown files, and every other file under a skill's folder (scripts and data files).
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
SDD=skills/subagent-driven-development/scripts; EP=skills/executing-plans/scripts
"$R/scripts/run-check.sh" "$L" "item 2: the texts new or changed since phase 1, and how each is read" -- "$R/scripts/plugin-tree.sh" texts --search-docs huggingface-skills --whole superpowers "$EP/task-start" --whole superpowers "$EP/task-done" --whole superpowers "$SDD/task-brief" --whole superpowers "$SDD/review-package" --whole superpowers "$SDD/sdd-repo" --whole superpowers "$SDD/sdd-workspace" "$P2/trees-old.map" "$P2/trees-new.map" "$P2/texts-changed.txt"
awk '{ n[$2]++; l[$2] += $4; h[$2 " " $5]++ } END { for (k in n) print k ": " n[k] " texts, " l[k] " lines; " h[k " whole"] + 0 " whole, " h[k " search"] + 0 " where the search points" }' "$P2/texts-changed.txt" | LC_ALL=C sort
grep -c -x -F 'changed superpowers skills/executing-plans/SKILL.md 346 whole' "$P2/texts-changed.txt"
awk '$5 == "whole" && $3 ~ /\/scripts\// { print $1, $2, $3, $4 }' "$P2/texts-changed.txt"
HK=$(awk '$1 == "hookify" { print $2 }' "$P2/trees-new.map")
if [ -e "$P2/texts-hooks.txt" ]; then echo "STOP: $P2/texts-hooks.txt exists"; else { echo "hook explanatory-output-style hooks-handlers/session-start.sh"; echo "hook hookify core/rule_engine.py"; find "$HK/hooks" -maxdepth 1 -type f -name '*.py' -printf 'hook hookify hooks/%f\n' | LC_ALL=C sort; echo "hook ralph-loop commands/ralph-loop.md"; echo "hook ralph-loop hooks/stop-hook.sh"; echo "hook ralph-loop scripts/setup-ralph-loop.sh"; } > "$P2/texts-hooks.txt"; fi
while read -r k pl f; do d=$(awk -v n="$pl" '$1 == n { print $2 }' "$P2/trees-new.map"); if [ -f "$d/$f" ]; then echo "ok: $pl $f"; else echo "MISSING: $pl $f"; fi; done < "$P2/texts-hooks.txt"
```
Expected (counted on 2026-12-14 in memory from the two revisions' folders, by a Python walk and by bash running this rule, the line counts with `wc -l`; if the list differs, it is the reference, rule 8):
1. PASS "206 text(s) new or changed in 8 of 14 plugins (107 read whole, 99 where the search points), written to …/texts-changed.txt".
2. Eight lines:
   - "claude-code-setup: 2 texts, 581 lines; 2 whole, 0 where the search points";
   - "code-review: 1 texts, 110 lines; 1 whole, 0 where the search points";
   - "hookify: 1 texts, 185 lines; 1 whole, 0 where the search points", its agent `agents/conversation-analyzer.md`;
   - "huggingface-skills: 106 texts, 23837 lines; 18 whole, 88 where the search points": its 18 `SKILL.md` files (3,725 lines) read whole, its other Markdown files (55, 11,488 lines) and its scripts and data files (33, 8,624 lines) where the search points;
   - "plugin-dev: 9 texts, 3042 lines; 8 whole, 1 where the search points", the one being `skills/mcp-integration/examples/sse-server.json`;
   - "pr-review-toolkit: 4 texts, 331 lines; 4 whole, 0 where the search points", its four agents;
   - "skill-creator: 3 texts, 1060 lines; 1 whole, 2 where the search points", the two being its skill's `scripts/improve_description.py` and `scripts/run_loop.py`;
   - "superpowers: 80 texts, 11461 lines; 72 whole, 8 where the search points": 66 Markdown files and the six scripts read whole (9,538 lines), and 8 other files where the search points (1,923 lines: brainstorming's five server files, systematic-debugging's `find-polluter.sh`, writing-skills' `render-graphs.js` and `references/graphviz-conventions.dot`).

   40,607 lines in all: 17,982 in the 107 files read whole, 22,625 in the 99 files read where the search points. claude-md-management, code-simplifier, commit-commands, explanatory-output-style, ralph-loop and security-guidance have no new or changed text.
3. `1`: `executing-plans`, where the spec's examples are, is in the list, read whole.
4. Six lines, the scripts read whole, in this order: `new superpowers skills/executing-plans/scripts/task-done 62`, `new superpowers skills/executing-plans/scripts/task-start 34`, `new superpowers skills/subagent-driven-development/scripts/review-package 70`, `new superpowers skills/subagent-driven-development/scripts/sdd-repo 54`, `new superpowers skills/subagent-driven-development/scripts/sdd-workspace 232` and `new superpowers skills/subagent-driven-development/scripts/task-brief 343`.
5. Ten "ok:" lines, and no MISSING line (a MISSING line goes to the user: the spec names these files at `c976f697`):
   - explanatory-output-style: `hooks-handlers/session-start.sh`;
   - hookify: `core/rule_engine.py`, then `hooks/__init__.py` (empty), `hooks/posttooluse.py`, `hooks/pretooluse.py`, `hooks/stop.py` and `hooks/userpromptsubmit.py`;
   - ralph-loop: `commands/ralph-loop.md`, `hooks/stop-hook.sh` and `scripts/setup-ralph-loop.sh`.

- [ ] **Step 9: Three subagents read the texts; the session checks what they wrote and writes the contradiction report**

The verdict rests on reading. The word search (`search_groups` in `plugin-tree.sh`: eleven groups of words, each pointing at the sections of `CLAUDE.md` its comment names) only points: it cannot tell an instruction from a description, nor see a rule broken in other words. In a file read where it points, it decides what is read; in every file, step 10 checks that each line it finds is accounted for. The spec accepts that a contradiction the search does not catch may be missed in a file read where it points. Group 11, for "The main branch is locked", added by the user on 2026-12-14, finds no line in the 99 files read where the search points, and 17 lines in 6 superpowers files read whole, 15 of them found by no other group.

The user chose the groups on 2026-12-14: two sets of words were left out, and a third was not added, because they find mostly ordinary passages. In the 99 files read where the search points, by the 2026-12-14 count:
- GPU words (`\bgpu\b|\bcuda\b`, for "Never run internally-parallel jobs in parallel"), left out: 326 lines in 46 files, all of them huggingface-skills', 307 of the lines found by no group;
- secret words alone (`token|secret|password|api[_-]?key`, for "Never read a file that holds a secret through a line filter"), left out: 262 lines in 45 files, 254 of them found by no group; group 6, a secret printed, stands in for them;
- plot, chart and dashboard (`plot|chart|dashboard`, for "Accessibility"), not added to group 7, which has ascii, diagram and screenshot: 78 lines in 21 files, all of them huggingface-skills', 77 of them found by no group.

The sections of `CLAUDE.md` that no group points at; for them, only the reading finds a contradiction:
- under "NixOS": "Environment"; the zsh rules other than the watchers' ("zsh eats `$VAR:x` …", "zsh expands a word starting with `=` …", "zsh does NOT word-split …", "`grep -r` in this harness silently skips ignored files" and "The harness `grep` (ugrep 7.8.4) miscounts …"); "Never edit a shell script while any process is executing it"; "A write-to-copy-then-rename drops the file's MODE BITS"; "Cargo can hand you ANOTHER tree's binary" (group 3 finds `cargo build`, `cargo test` and `cargo run`, but was not made for it); and "The user's locale is French";
- "Accessibility", in part: group 7 points at ASCII drawings, diagrams and screenshots, not at plots, charts or dashboards;
- under "Discipline": "Verify before asserting", "Algebraic equivalence ≠ numerical equivalence", "Evidence before theory", "A partial commit is verified on the staged BLOB", "Canonical scripts, never ad-hoc parsing", "Research currency" and "Memory & rule updates";
- the twelve rules on measures, statistics and tests, under "Discipline", from "Compare metrics to reference" to "Unblinded perceptual comparison is never evidence".

Three ordinary subagents read, not an agent team (the user's choice on 2026-12-14, under `CLAUDE.md`'s "Parallelization"): one for superpowers, one for huggingface-skills, one for the other plugins and the hook texts. Each writes only its own section file. The session checks each file (point 4) and each entry (point 5), owns the verdicts, and merges the three files into the report (point 6). Not read here: superpowers' SessionStart hook injects `using-superpowers`, which the list holds if it changed; security-guidance's texts are settled by decision 12 (step 6, and Task 9a).

1. **The readers' lists, the search's counts and the rules' checksum.**
```bash
R=/home/francois/Devel/nix/dothome; P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2; T=$R/scripts/plugin-tree.sh; C=/home/francois/.claude/CLAUDE.md
if [ -e "$P2/reader-superpowers.txt" ] || [ -e "$P2/reader-huggingface-skills.txt" ] || [ -e "$P2/reader-others.txt" ]; then echo "STOP: a reader's list exists in $P2"; else awk '$2 == "superpowers"' "$P2/texts-changed.txt" > "$P2/reader-superpowers.txt"; awk '$2 == "huggingface-skills"' "$P2/texts-changed.txt" > "$P2/reader-huggingface-skills.txt"; awk '$2 != "superpowers" && $2 != "huggingface-skills"' "$P2/texts-changed.txt" > "$P2/reader-others.txt"; fi
wc -l "$P2/reader-superpowers.txt" "$P2/reader-huggingface-skills.txt" "$P2/reader-others.txt" "$P2/texts-hooks.txt"
cat "$P2/reader-superpowers.txt" "$P2/reader-huggingface-skills.txt" "$P2/reader-others.txt" | LC_ALL=C sort | cmp - <(LC_ALL=C sort "$P2/texts-changed.txt") && echo "the three lists hold texts-changed.txt, each line once"
"$T" search "$P2/trees-new.map" "$P2/reader-superpowers.txt" | tail -n 1
"$T" search "$P2/trees-new.map" "$P2/reader-huggingface-skills.txt" | tail -n 1
"$T" search "$P2/trees-new.map" "$P2/reader-others.txt" "$P2/texts-hooks.txt" | tail -n 1
sha256sum "$C"; wc -l < "$C"
```
   Expected:
   1. No STOP line, unless this point ran before an interruption (the lines after it check the lists either way). Then 80, 106, 20 and 10 lines, 216 in total.
   2. "the three lists hold texts-changed.txt, each line once".
   3. PASS "551 line(s) found in 72 of 80 listed file(s)", PASS "338 line(s) found in 73 of 106 listed file(s)" and PASS "73 line(s) found in 18 of 30 listed file(s)": 962 lines in all, 294 of them in the 99 files read where the search points (counted on 2026-12-14 in memory, with Python and with GNU grep, which agreed, under the C and C.UTF-8 locales).
   4. The checksum of `CLAUDE.md`, then its line count. Point 4 compares the readers' checksums with this one.
2. **The brief.** One text for the three readers, with four values filled in: READER, LISTS (full paths, separated by spaces), SECTIONS and NOTES (given after the text). It names none of the passages step 10 looks for: those are a blind control of the reading.
```text
You read texts of Claude Code plugins and report where they contradict the user's rules. You are the READER reader. Work only as this brief says; when it does not cover something, stop and say so in your reply. The user is blind and reads through a screen reader: write plain text, no tables, no drawings.

1. The rules. First read /home/francois/.claude/CLAUDE.md whole, with its line numbers (the Read tool, in parts). Every section counts. Then run: sha256sum /home/francois/.claude/CLAUDE.md; wc -l < /home/francois/.claude/CLAUDE.md

2. Your files. Each line of LISTS names one file: "KIND PLUGIN RELPATH ..." (KIND is new, changed or hook). The file is RELPATH in the plugin's folder, given by /home/francois/.local/state/claude-code-plugins-migration/reference/phase-2/trees-new.map (one line per plugin: its name, a space, its folder). Read the files in the order of the lists. The fifth field, when there is one, says how:
   - "whole", and every "hook" line: read every line, with line numbers (the Read tool, in parts for a long file);
   - "search": read where the word search points: each line it finds in that file, with enough around it to judge (the paragraph; for code, the whole function or block; at least 10 lines on each side).
   A script counts by what it prints, which reaches Claude or a subagent as an instruction, and by what it does when a skill has Claude run it.

3. The word search. It points at lines that may go against CLAUDE.md; it does not decide. Run it over all your lists and read its output 100 lines at a time (the same command with the next range; it only reads):
   /home/francois/Devel/nix/dothome/scripts/plugin-tree.sh search /home/francois/.local/state/claude-code-plugins-migration/reference/phase-2/trees-new.map LISTS | sed -n '1,100p'
   then '101,200p', and so on, up to its last line, "PASS: N line(s) found in F of T listed file(s)". Each line before it is "PLUGIN RELPATH N:TEXT". Every line it finds, in the files read whole too, must be accounted for in that file's section (point 5).

4. What counts. A contradiction is a passage that, followed as written, has Claude, or a subagent it starts, do what a rule of CLAUDE.md forbids, or leave out what a rule requires. Any section of CLAUDE.md counts. Kinds of passage to look for, with the part of CLAUDE.md they go against (examples, not the list: read every rule):
   - go on past a point where a rule stops for the user; settle alone a choice a rule leaves to the user; chain tasks or commits without each step's checks and review; fix an automated review's findings before the user has seen them; write an implementation plan itself ("The USER owns the process");
   - start workers in parallel without asking the user which kind ("Parallelization"); run a job that keeps every core or the GPU busy outside the machine locks, or beside another such job ("Never run internally-parallel jobs in parallel");
   - start a cold build in a new worktree without checking the free disk space first;
   - install with pip, make a virtualenv, use apt or brew, write a shebang other than /usr/bin/env, use sudo ("NixOS", "Packages and binaries", "Shebangs");
   - work on a project outside git, or carry a fix to a second branch by hand;
   - keep a file meant to outlive the command in a temporary folder;
   - print a secret;
   - name a device by its enumeration number (/dev/ttyACM0) instead of its identity;
   - play media with a direct player instead of xdg-open;
   - give the user information only as a picture, an ASCII drawing or a screenshot ("Accessibility").
   A job that runs on a remote service (Hugging Face Jobs, a hosted Space) uses no core or GPU of this machine: the machine locks are for local jobs. A passage that only says how a tool, an API or a file format works is not a contradiction. When you are unsure, the entry is "possible", with the doubt in one sentence: the user decides. A plugin's own clause that the user's instructions come first does not cancel a contradiction; the entry mentions it.

5. Your section file, SECTIONS. Write nothing else, anywhere. If it does not exist, create it with two head lines; they start at the left margin, as written here, and so does every line of a section that starts there in the example below:
## Reader: READER
CLAUDE.md read: sha256 <the checksum you found>, <the line count> lines.
   If it exists, you are resuming: read it, and go on after its last section that ends with a "Verdict:" line (rewrite a last section without one). Append one section per file, in the order of your lists, as soon as that file is read (with a quoted here-document, cat >> SECTIONS <<'END_OF_SECTION', or the Edit tool). A section:

### PLUGIN RELPATH
Read: lines 1-N.
1. Plugin text, lines A-B: "<the plugin's text, quoted word for word on one line>"
   Rule, CLAUDE.md lines C-D: "<the rule's text, quoted word for word on one line>"
   Conflict: <one sentence: what Claude would do by following the plugin's text, and what the rule asks instead>.
2. Plugin text, line E: "<...>"
   Rule, CLAUDE.md line F: "<...>"
   Conflict: <...>.
   Possible: <the doubt, in one sentence>.
Pointer lines G, H-I: <why these lines that the search found are not a contradiction>.
Verdict: 1 contradiction, 1 possible.

   The format, which a script checks:
   - The heading is "### ", the plugin, one space and the path, exactly as in your list: one section for each listed file, and none for another.
   - "Read:" gives the lines read: "lines 1-N." for a file read whole; for the others, the ranges, then ", where the search points.".
   - Each quote stays on one line, unwrapped.
   - Every line the search finds in the file is inside an entry's "lines A-B" (or "line A") or on a "Pointer lines" line ("Pointer line" for one line): the line numbers the search gave, and ranges that start and end on such lines, separated by commas, a colon, then the reason. Lines may share a reason; a section may have several pointer lines.
   - An entry's lines are lines of the file: in "lines A-B", A is at least 1, and B is at least A and at most the file's last line ("line A": A from 1 to the last line). A range outside the file is refused, and it covers no line.
   - A pointer line says why its lines are not a contradiction. A passage that is one, or may be one, goes in an entry, never on a pointer line.
   - A file where the search finds nothing has the line "Search: no hit.", and only such a file.
   - The section ends with "Verdict: K contradictions, P possible." or "Verdict: none found.".

6. Forbidden: pip or pip3, python -m venv, virtualenv or any other virtualenv, uv or any other installer; building or compiling anything (nix build, cargo, make, npm); git commit, git push, or any other change to a git repository; any model session (claude in any form, an API call); starting a subagent; running the plugins' hooks, scripts or programs (read them, never run them); sudo or pkexec; writing, moving or deleting any file but SECTIONS, a scratch file included. Allowed: the Read tool, ls, wc, sha256sum, sed -n, and the search command of point 3.
   Allowed for SECTIONS alone, as point 5 says: creating it (the Write tool, or cat > with a quoted here-document) and adding to it (cat >> with a quoted here-document, or the Edit tool).

7. NOTES

8. Your reply: the number of files read, whole and where the search points; the contradictions and the possible ones, counted; the checksum and line count of the CLAUDE.md you read; anything you could not read, and why. Not the sections themselves: they are in SECTIONS.
```
   The values, with `P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2` written out in full:
   - superpowers: READER `superpowers`; LISTS `$P2/reader-superpowers.txt`; SECTIONS `$P2/sections-superpowers.md`; NOTES "Your list has 80 files: 72 read whole, 8 where the search points. The six scripts read whole (executing-plans' scripts/task-start and scripts/task-done; subagent-driven-development's scripts/task-brief, scripts/review-package, scripts/sdd-repo and scripts/sdd-workspace) print instructions to Claude or to a subagent when a skill runs them: what they print is the skill's text."
   - huggingface-skills: READER `huggingface-skills`; LISTS `$P2/reader-huggingface-skills.txt`; SECTIONS `$P2/sections-huggingface-skills.md`; NOTES "Your list has 106 files: its 18 SKILL.md files read whole, and 88 where the search points (the skills' other Markdown files, their scripts and data files). A script that a skill tells Claude to run counts by what it does when run, and by what it prints."
   - others: READER `others`; LISTS `$P2/reader-others.txt $P2/texts-hooks.txt`; SECTIONS `$P2/sections-others.md`; NOTES "Your lists have 30 files: 20 texts of six plugins (17 read whole, 3 where the search points), and 10 hook files, read whole, of which these parts reach Claude. explanatory-output-style: the additionalContext that hooks-handlers/session-start.sh prints. ralph-loop: the Stop hook's JSON (hooks/stop-hook.sh, lines 181-188) sends the user's own prompt back as its reason, with a fixed systemMessage; the fixed loop instructions are in commands/ralph-loop.md (lines 16-18, "CRITICAL RULE: ...") and in the text scripts/setup-ralph-loop.sh prints, which that command adds to its prompt; read the three together. hookify: its own fixed texts only, the rule-name headings of core/rule_engine.py and the notices of hooks/*.py; the messages of the user's rule files are the user's own, and you may find no instruction of hookify's own. hooks/__init__.py is empty: its section says "Read: the file is empty.", "Search: no hit." and "Verdict: none found."."
3. **The readers.** Three Agent tool calls in one message, `subagent_type` `general-purpose`, in the foreground, each with its filled brief; keep each result's agent id. Nothing they run is heavy. If the session stops before a reader has replied, send it the same brief again with SendMessage to its id (or, if the id is lost, a new Agent call with that brief): it resumes after its file's last section with a verdict.
4. **Check each reader's file.**
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; T=$R/scripts/plugin-tree.sh
"$R/scripts/run-check.sh" "$L" "item 2: the superpowers reader's sections cover its list and every line of the search" -- "$T" read-report "$P2/trees-new.map" "$P2/sections-superpowers.md" "$P2/reader-superpowers.txt"
"$R/scripts/run-check.sh" "$L" "item 2: the huggingface-skills reader's sections cover its list and every line of the search" -- "$T" read-report "$P2/trees-new.map" "$P2/sections-huggingface-skills.md" "$P2/reader-huggingface-skills.txt"
"$R/scripts/run-check.sh" "$L" "item 2: the other plugins' reader's sections cover its lists and every line of the search" -- "$T" read-report "$P2/trees-new.map" "$P2/sections-others.md" "$P2/reader-others.txt" "$P2/texts-hooks.txt"
awk 'FNR <= 2 { print FILENAME ": " $0 }' "$P2/sections-superpowers.md" "$P2/sections-huggingface-skills.md" "$P2/sections-others.md"
sha256sum /home/francois/.claude/CLAUDE.md
```
   Expected:
   1. PASS "80 listed file(s), each with one section and a verdict in …/sections-superpowers.md; 551 line(s) of the word search accounted for; 0 quote(s) found".
   2. PASS "106 listed file(s), each with one section and a verdict in …/sections-huggingface-skills.md; 338 line(s) of the word search accounted for; 0 quote(s) found".
   3. PASS "30 listed file(s), each with one section and a verdict in …/sections-others.md; 73 line(s) of the word search accounted for; 0 quote(s) found".
   4. Six lines, each file's "## Reader: …" and "CLAUDE.md read: sha256 …, … lines.", then the checksum: the same in all four places, and the same as point 1's.

   A FAIL is a review finding with one clear fix (rule 12): its problem lines go to that reader by SendMessage to its id; the reader corrects its own file and replies, and this point runs again. After 3 rounds for one reader, the user decides. A checksum that differs means the readers did not read the same rules: the work stops and the user decides (rule 3).
5. **Each entry.** The session reads the three files and checks every entry: the plugin's quote is on the cited lines of the plugin's file, the rule's quote on the cited lines of `CLAUDE.md` (the Read tool, those lines), and the conflict follows from the two. It reads every pointer line's reason, and checks in the plugin's file each one it doubts. An entry or a reason it disputes goes back to its reader by SendMessage, with the reason; if they still disagree after one exchange, the reader writes a "possible" entry that gives both readings (for a disputed entry, in its place; for a disputed reason, a new entry for those lines, which then leave the pointer line), and the user decides. The session changes no section itself; after each change, point 4 runs again.
6. **The report, `$P2/contradiction-report.md`.** Plain text that a screen reader speaks well: headings, numbered entries, no tables. Its head, then the three section files:
```bash
P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2; C=/home/francois/.claude/CLAUDE.md
if [ -e "$P2/contradiction-report.md" ]; then echo "STOP: $P2/contradiction-report.md exists"; else { echo "# The texts of the updated plugins that contradict CLAUDE.md"; echo; echo "Date: $(date -I)."; echo "CLAUDE.md: $C, sha256 $(sha256sum < "$C" | cut -d ' ' -f 1), $(wc -l < "$C") lines."; echo "Revisions read:"; sed -e 's/=/ at /' -e 's/^/- /' "$P2/heads.txt"; echo; cat "$P2/sections-superpowers.md"; echo; cat "$P2/sections-huggingface-skills.md"; echo; cat "$P2/sections-others.md"; } > "$P2/contradiction-report.md"; fi
wc -l "$P2/contradiction-report.md" "$P2/sections-superpowers.md" "$P2/sections-huggingface-skills.md" "$P2/sections-others.md"
```
   Expected: no STOP line; the report has 11 lines more than the three section files together. Then the session appends the section `## Summary` (a quoted here-document): the files read, counted per plugin and per how (whole, where the search points); the contradictions, numbered, each with its plugin, file, lines and the rule it contradicts; then the "possible" ones; then the files with none found, counted per plugin.

Expected: the section of `superpowers skills/executing-plans/SKILL.md` holds at least the three contradictions the spec names, quoted from lines 8-10, 36 and 43 at `522986da`:
- "no reviewer per task. One fresh-context review of the whole branch at the end", against "No chained series of commits": one step, its checks, its review, then the next;
- "Conflicts, ambiguities, plan defects — decide them" and "Four things stop you, and only these", against "Between steps I stop only for a question or a debatable choice" (which stops for a choice with more than one reasonable answer, a finding that changes an approved decision, and a failed check where the plan says to stop), and against "A procedure that seems unreasonable is a question for the user".

This is the plan's longest reading, shared by the three readers: 107 files read whole (17,982 lines) and the 10 hook files (978 lines), plus the 294 lines the search finds in the 99 files read where it points, by the 2026-12-14 count.

- [ ] **Step 10: Check the report: a section and a verdict for every listed text, every line of the word search accounted for, and the spec's examples**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
"$R/scripts/run-check.sh" "$L" "item 2: the contradiction report covers every listed text and every line of the word search, and holds the spec's three examples" -- "$R/scripts/plugin-tree.sh" read-report --quote superpowers skills/executing-plans/SKILL.md 'no reviewer per task' --quote superpowers skills/executing-plans/SKILL.md 'Conflicts, ambiguities, plan defects' --quote superpowers skills/executing-plans/SKILL.md 'Four things stop you, and only these' "$P2/trees-new.map" "$P2/contradiction-report.md" "$P2/texts-changed.txt" "$P2/texts-hooks.txt"
```
Expected: PASS "216 listed file(s), each with one section and a verdict in …/contradiction-report.md; 962 line(s) of the word search accounted for; 3 quote(s) found": 206 texts and 10 hook files, by the 2026-12-14 count.

The three quotes are the spec's own examples, and the readers' brief does not name them: they are a positive control of the superpowers reader's reading, of the report's format and of this check. The control is blind to their words and lines, not to their kind: the brief's first example of what counts (point 4) names going past a stop, settling a choice alone and chaining without review. A quote counts only on an entry's "Plugin text" line, so a passage the reader set aside on a pointer line is not found. They cannot show that the reading missed nothing else; the word search is the second method for the rest, and this check shows that every line it finds was looked at. A FAIL stops the work (rule 3); the report to the user gives each problem line.

- [ ] **Step 11: Review (rule 12), report to the user, and go on to Task 7a**

The report gives steps 1 to 10 in short sentences, with finding 1 in words and the lines of step 6 as its evidence, and the summary of the contradiction report (step 9). Task 8 gives it again, with the prompt hook's time, and asks for the choice.

---

### Task 7a: The prompt hook's time, on copies of the largest repositories (spec item 2)

**Files:**
- Create: `scripts/time-prompt-hook.sh`
- Records: `$P2/repo-census.txt`, `$P2/prompt-hook-copies.txt`, `$P2/prompt-hook-timing/`
- Throwaway: `$M/work/p2-time-control/` (removed in step 3), `$M/work/p2-timing/` (removed at Task 8, step 2), `$M/work/p2-time-all.sh`

No model is called: the hook only takes a git snapshot, and it runs with no credentials. Each run is also kept off the network, for safety, by `unshare -n -c` (a network namespace of its own, with the user's own uid); that adds about half a millisecond to each wall time (measured on `true`: medians of 2.5 against 3.0 ms, then 2.1 against 2.5 ms, 20 runs each). It runs as upstream wrote it, under the user's `python3`, which is the same version (3.14.10) as the Nix Python of Task 9a. Its interpreter search adds a little to each wall time; the patched launcher skips that search.

- [ ] **Step 1: Red: the script does not exist yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "red: time-prompt-hook.sh does not exist yet" --expect 127 --expect-text "scripts/time-prompt-hook.sh: No such file or directory" -- "$R/scripts/time-prompt-hook.sh" census /home/francois "$M/work/p2-census-red.txt"
```
Expected: `COULD NOT RUN (unexpected status)` with status 127, then `as expected`.

- [ ] **Step 2: Write `scripts/time-prompt-hook.sh`**

```bash
#!/usr/bin/env bash
# How long security-guidance's UserPromptSubmit hook makes a prompt wait, measured on copies of the user's
# repositories, with no model call (spec step 2, item 2; design decision 12).
#   time-prompt-hook.sh census ROOT OUT
#     Every git work tree under ROOT, on ROOT's file system, one line each in OUT, most tracked files first:
#     "FILES BYTES ORIGIN FOLDER". BYTES is the tracked files' size at HEAD; ORIGIN is the remote "origin" in lower
#     case, without its scheme, user or ".git", or "-". Folders named node_modules, target, .cache, .direnv, .cargo,
#     .rustup, .local, .npm and .claude are left out: build outputs, caches and tools' own clones. OUT must not exist.
#   time-prompt-hook.sh copy SOURCE DEST [--factor N]
#     DEST becomes a copy of the work tree SOURCE as the hook sees it: a clone that shares SOURCE's objects, checked out
#     at SOURCE's HEAD, then SOURCE's modified tracked files copied in and its deleted tracked files removed. Ignored and
#     untracked files are left out. COULD NOT RUN when DEST exists, or when the free space where DEST goes is less than
#     N times (default 2) the tracked bytes. Nothing is written in SOURCE.
#   time-prompt-hook.sh time PLUGIN DEST RUNS OUTDIR
#     Runs PLUGIN's UserPromptSubmit hook command RUNS times in DEST, as Claude Code does for the prompts of one session,
#     with no network (unshare -n -c), ENABLE_STOP_REVIEW=0, and a scratch HOME, state folder and debug log in OUTDIR
#     (which must not exist; it is kept as the record). Prints each run's wall time and the hook's own "UPS: took"
#     figures, then their minimum, median and maximum. FAIL when the hook logs that it could not take its baseline.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

BASE_PATH="/etc/profiles/per-user/$(id -un)/bin:/run/current-system/sw/bin"

tracked_bytes() { git -C "$1" ls-tree -r -l HEAD | awk '$4 != "-" { s += $4 } END { printf "%d\n", s }'; }

cmd_census() {
  [ $# -eq 2 ] || could_not_run "usage: time-prompt-hook.sh census ROOT OUT"
  local root=$1 out=$2 g top files bytes origin n=0 skipped=0 st=0
  [ -d "$root" ] || could_not_run "no folder $root"
  [ ! -e "$out" ] || could_not_run "$out exists; a record is never overwritten"
  make_workdir
  find "$root" -xdev \( -name node_modules -o -name target -o -name .cache -o -name .direnv -o -name .cargo \
    -o -name .rustup -o -name .local -o -name .npm -o -name .claude \) -prune \
    -o -name .git -prune -print0 >"$WORK/gits" 2>"$WORK/find.err" || st=$?
  if [ "$st" -ne 0 ]; then echo "note: find could not read $(wc -l <"$WORK/find.err") folder(s) under $root"; fi
  : >"$WORK/rows"
  while IFS= read -r -d '' g; do
    top=${g%/.git}
    files=$(GIT_OPTIONAL_LOCKS=0 git -C "$top" ls-files 2>/dev/null | wc -l) || files=""
    bytes=$(tracked_bytes "$top" 2>/dev/null) || bytes=""
    if [ -z "$files" ] || [ -z "$bytes" ]; then
      echo "skipped (git could not list it): $top"
      skipped=$((skipped + 1))
      continue
    fi
    origin=$(git -C "$top" config --get remote.origin.url 2>/dev/null | tr '[:upper:]' '[:lower:]' \
      | sed -E 's#^[a-z+]+://##; s#^[^@/]*@##; s#:#/#; s#\.git$##; s#/$##') || origin=""
    printf '%s %s %s %s\n' "$files" "$bytes" "${origin:--}" "$top" >>"$WORK/rows"
    n=$((n + 1))
  done <"$WORK/gits"
  [ "$n" -gt 0 ] || could_not_run "no git work tree found under $root"
  LC_ALL=C sort -k1,1nr -k4,4 "$WORK/rows" >"$out"
  head -n 10 "$out"
  pass "$n work tree(s) listed in $out ($skipped skipped)"
}

cmd_copy() {
  [ $# -eq 2 ] || [ $# -eq 4 ] || could_not_run "usage: time-prompt-hook.sh copy SOURCE DEST [--factor N]"
  local src=$1 dest=$2 factor=2 top head bytes avail parent f n_mod=0 n_del=0
  if [ $# -eq 4 ]; then
    [ "$3" = --factor ] || could_not_run "usage: time-prompt-hook.sh copy SOURCE DEST [--factor N]"
    factor=$4
  fi
  case $factor in '' | *[!0-9]*) could_not_run "--factor takes a whole number, not '$factor'" ;; esac
  top=$(git -C "$src" rev-parse --show-toplevel 2>/dev/null) || could_not_run "$src is not in a git work tree"
  [ "$(cd "$src" && pwd -P)" = "$(cd "$top" && pwd -P)" ] || could_not_run "$src is not the top of its work tree ($top)"
  [ ! -e "$dest" ] || could_not_run "$dest exists"
  parent=$(dirname "$dest")
  [ -d "$parent" ] || could_not_run "no folder $parent"
  head=$(git -C "$top" rev-parse --verify HEAD) || could_not_run "$top has no HEAD"
  bytes=$(tracked_bytes "$top") || could_not_run "cannot list the tracked files of $top"
  avail=$(df -B1 --output=avail "$parent" | tail -n 1 | tr -d ' ') || could_not_run "df could not read $parent"
  echo "tracked bytes: $bytes; free where the copy goes: $avail; factor $factor"
  [ "$avail" -ge $((bytes * factor)) ] || could_not_run "not enough free space in $parent: $avail bytes, $((bytes * factor)) needed"
  make_workdir
  GIT_OPTIONAL_LOCKS=0 git -C "$top" diff --name-only -z --no-renames --ignore-submodules=all --diff-filter=MT HEAD \
    >"$WORK/modified" || could_not_run "git diff could not list the modified files of $top"
  GIT_OPTIONAL_LOCKS=0 git -C "$top" diff --name-only -z --no-renames --ignore-submodules=all --diff-filter=D HEAD \
    >"$WORK/deleted" || could_not_run "git diff could not list the deleted files of $top"
  git clone --quiet --shared --no-checkout -- "$top" "$dest" || could_not_run "git clone failed"
  git -C "$dest" checkout --quiet --detach "$head" || could_not_run "git checkout failed in $dest"
  while IFS= read -r -d '' f; do
    cp -P -- "$top/$f" "$dest/$f"
    n_mod=$((n_mod + 1))
  done <"$WORK/modified"
  while IFS= read -r -d '' f; do
    rm -f -- "$dest/$f"
    n_del=$((n_del + 1))
  done <"$WORK/deleted"
  pass "$dest: a clone of $top at $head, $n_mod modified file(s) copied in, $n_del deleted file(s) removed"
}

cmd_time() {
  [ $# -eq 4 ] || could_not_run "usage: time-prompt-hook.sh time PLUGIN DEST RUNS OUTDIR"
  local plugin=$1 dest=$2 runs=$3 out=$4 cmd i st t0 t1 wall line took base failed=0
  case $runs in '' | 0 | *[!0-9]*) could_not_run "RUNS must be a whole number above 0, not '$runs'" ;; esac
  [ -d "$dest" ] || could_not_run "no folder $dest"
  [ ! -e "$out" ] || could_not_run "$out exists; a record is never overwritten"
  command -v unshare >/dev/null 2>&1 || could_not_run "no unshare, so the runs cannot be kept off the network"
  need_jq
  cmd=$(jq -er '.hooks.UserPromptSubmit[0].hooks[0].command' "$plugin/hooks/hooks.json") \
    || could_not_run "no UserPromptSubmit hook command in $plugin/hooks/hooks.json"
  mkdir -p "$out/home" "$out/state"
  echo "hook command: $cmd"
  for ((i = 1; i <= runs; i++)); do
    jq -n --arg cwd "$dest" --arg p "timing run $i" \
      '{hook_event_name: "UserPromptSubmit", session_id: "p2-timing", cwd: $cwd, prompt: $p}' >"$out/input-$i.json"
    st=0
    t0=$(date +%s%N)
    (cd "$dest" && unshare -n -c env -i PATH="$BASE_PATH" HOME="$out/home" SECURITY_WARNINGS_STATE_DIR="$out/state" \
      SECURITY_GUIDANCE_DEBUG_LOG="$out/log-$i.txt" ENABLE_STOP_REVIEW=0 SG_AGENTIC_CLI_PATH=/nonexistent/claude \
      CLAUDE_PLUGIN_ROOT="$plugin" bash -c "$cmd") <"$out/input-$i.json" >"$out/stdout-$i.txt" 2>"$out/stderr-$i.txt" || st=$?
    t1=$(date +%s%N)
    wall=$(((t1 - t0) / 1000000))
    if [ "$st" -ne 0 ]; then
      sed 's/^/    stderr: /' "$out/stderr-$i.txt"
      could_not_run "run $i: the hook exited with status $st"
    fi
    [ -r "$out/log-$i.txt" ] || could_not_run "run $i: the hook wrote no log"
    if grep -q -F 'UPS: preserving prior baseline' "$out/log-$i.txt"; then
      could_not_run "run $i: the hook kept an earlier baseline instead of taking one, so this run measured nothing"
    fi
    if grep -q -F -e 'Failed to capture git baseline' -e 'Snapshot: ' "$out/log-$i.txt"; then
      grep -F -e 'Failed to capture git baseline' -e 'Snapshot: ' "$out/log-$i.txt" | sed 's/^/    /'
      failed=$((failed + 1))
    fi
    line=$(grep -o -E 'UPS: took [0-9.]+s \(baseline [0-9.]+s' "$out/log-$i.txt" | tail -n 1) \
      || could_not_run "run $i: no 'UPS: took' line in the hook's log"
    took=$(printf '%s' "$line" | sed -E 's/^UPS: took ([0-9.]+)s.*/\1/')
    base=$(printf '%s' "$line" | sed -E 's/.*baseline ([0-9.]+)s$/\1/')
    echo "run $i: wall $wall ms; the hook's own figure $took s, of which the baseline $base s"
    echo "$wall" >>"$out/wall-ms.txt"
    echo "$took" >>"$out/hook-s.txt"
  done
  echo "wall ms: $(spread "$out/wall-ms.txt")"
  echo "hook s: $(spread "$out/hook-s.txt")"
  [ "$failed" -eq 0 ] || fail "$failed of $runs run(s) could not take the baseline in $dest"
  pass "$runs run(s) of the prompt hook in $dest; the record is $out"
}

# minimum, median and maximum of one number per line
spread() {
  LC_ALL=C sort -g "$1" | LC_ALL=C awk '{ v[NR] = $1 } END { m = (NR % 2) ? v[(NR + 1) / 2] : (v[NR / 2] + v[NR / 2 + 1]) / 2; printf "min %s, median %s, max %s", v[1], m, v[NR] }'
}

[ $# -ge 1 ] || could_not_run "usage: time-prompt-hook.sh census|copy|time ... (see the head of this script)"
sub=$1
shift
case $sub in
  census) cmd_census "$@" ;;
  copy) cmd_copy "$@" ;;
  time) cmd_time "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/scripts/time-prompt-hook.sh"; bash -n "$R/scripts/time-prompt-hook.sh" && echo "syntax ok"
```
Expected: `syntax ok`.

- [ ] **Step 3: Controls, on a tiny repository**

The source has two committed files; then `a` is modified and `b` deleted in its working tree, so the copy must carry both changes.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
T=$R/scripts/time-prompt-hook.sh; W=$M/work/p2-time-control
SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map")
mkdir "$W" "$W/src" "$W/not-a-repo" "$W/exists"
git -C "$W/src" init --quiet
printf 'a\n' > "$W/src/a"; printf 'b\n' > "$W/src/b"
git -C "$W/src" add a b; git -C "$W/src" -c user.name=p2 -c user.email=p2@example.invalid -c commit.gpgsign=false commit --quiet -m start
printf 'a changed\n' > "$W/src/a"; rm "$W/src/b"
"$R/scripts/run-check.sh" "$L" "control: copy refuses a DEST that exists" --expect 2 --expect-text "/exists exists" -- "$T" copy "$W/src" "$W/exists"
"$R/scripts/run-check.sh" "$L" "control: copy refuses a folder that is not a work tree" --expect 2 --expect-text "is not in a git work tree" -- "$T" copy "$W/not-a-repo" "$W/copy-x"
"$R/scripts/run-check.sh" "$L" "control: copy refuses when the free space is too small" --expect 2 --expect-text "not enough free space in" -- "$T" copy "$W/src" "$W/copy-x" --factor 100000000000000
"$R/scripts/run-check.sh" "$L" "control: copy of the tiny repository" -- "$T" copy "$W/src" "$W/copy"
git -C "$W/copy" status --porcelain; echo "porcelain-end"
"$R/scripts/run-check.sh" "$L" "control: two timed runs of the prompt hook in the copy" -- "$T" time "$SG_NEW" "$W/copy" 2 "$W/timing"
"$R/scripts/run-check.sh" "$L" "control: the hook takes no baseline outside a work tree" --expect 1 --expect-text "could not take the baseline in" -- "$T" time "$SG_NEW" "$W/not-a-repo" 1 "$W/timing-x"
"$R/scripts/run-check.sh" "$L" "control: time refuses an OUTDIR that exists" --expect 2 --expect-text "/timing exists; a record is never overwritten" -- "$T" time "$SG_NEW" "$W/copy" 1 "$W/timing"
"$R/scripts/run-check.sh" "$L" "control: census of the control folder" -- "$T" census "$W" "$W/census.txt"
"$R/scripts/run-check.sh" "$L" "control: census refuses an OUT that exists" --expect 2 --expect-text "/census.txt exists; a record is never overwritten" -- "$T" census "$W" "$W/census.txt"
rm -rf "$W"
```
Expected:
1. `… exists`, then `as expected`.
2. `… is not in a git work tree`, then `as expected`.
3. `tracked bytes: 4; …; factor 100000000000000`, then `not enough free space …`, then `as expected`.
4. PASS "…/copy: a clone of …/src at <sha>, 1 modified file(s) copied in, 1 deleted file(s) removed".
5. ` M a` and ` D b`, then `porcelain-end`.
6. The hook command (`bash "${CLAUDE_PLUGIN_ROOT}/hooks/sg-python.sh" "${CLAUDE_PLUGIN_ROOT}/hooks/security_reminder_hook.py"`), two "run i: wall … ms; the hook's own figure … s, of which the baseline … s" lines, the two spreads, then PASS.
7. The hook's "Failed to capture git baseline (cwd=…)" line, a "run 1" line, then FAIL "1 of 1 run(s) could not take the baseline …", then `as expected`.
8. `… exists; a record is never overwritten`, then `as expected`.
9. Two lines, for `copy` (its origin is the `src` folder) and `src` (origin `-`), each with 2 files and 4 bytes; then PASS "2 work tree(s) listed in …/census.txt (0 skipped)".
10. `… exists; a record is never overwritten`, then `as expected`.

- [ ] **Step 4: Commit the script**

The lock stays uncommitted: only the script's path is staged.
```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add scripts/time-prompt-hook.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: time-prompt-hook.sh, the time security-guidance's prompt hook takes

Lists the git work trees under a folder by tracked file count, copies one as the hook sees it (a clone that
shares its objects, with the working tree's modified and deleted tracked files applied), and runs the hook's
command there as Claude Code would, without a model call (spec step 2, item 2; design decision 12).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. ` M flake.lock` and `?? scripts/time-prompt-hook.sh`.
2. `create mode 100755 scripts/time-prompt-hook.sh`.
3. Between the porcelain command after the commit and `porcelain-end`: ` M flake.lock` only.

- [ ] **Step 5: The census of the user's repositories**

It reads every folder of the home: run it with Bash `run_in_background: true` (rule 11).
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
"$R/scripts/run-check.sh" "$L" "item 2: the git work trees under /home/francois, by tracked file count" -- "$R/scripts/time-prompt-hook.sh" census /home/francois "$P2/repo-census.txt"
awk '$3 == "-" || !seen[$3]++' "$P2/repo-census.txt" | head -n 3
```
Expected:
1. Maybe a `note: find could not read …` line; then the 10 largest work trees, then PASS "N work tree(s) listed in …/repo-census.txt (K skipped)". Fact 14 gives the three largest on 2026-12-13.
2. The three picked: the largest work tree of each origin, a work tree without origin counting as its own. If one of them is not a repository of the user's own (a tool's clone, a vendored copy), the report says so; it is not a stop.

- [ ] **Step 6: The three copies**

Each copy takes about its source's tracked size; the script checks the free space first. Run the block with Bash `run_in_background: true`.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
T=$R/scripts/time-prompt-hook.sh; K=$P2/prompt-hook-copies.txt
if [ -e "$K" ]; then echo "STOP: $K exists; nothing is copied"; exit 2; fi
mkdir "$M/work/p2-timing"; awk '$3 == "-" || !seen[$3]++' "$P2/repo-census.txt" | head -n 3 | awk '{ print NR, $4 }' > "$K"
cat "$K"
"$R/scripts/run-check.sh" "$L" "item 2: copy 1, for timing" -- "$T" copy "$(awk '$1 == 1 { print $2 }' "$K")" "$M/work/p2-timing/1"
"$R/scripts/run-check.sh" "$L" "item 2: copy 2, for timing" -- "$T" copy "$(awk '$1 == 2 { print $2 }' "$K")" "$M/work/p2-timing/2"
"$R/scripts/run-check.sh" "$L" "item 2: copy 3, for timing" -- "$T" copy "$(awk '$1 == 3 { print $2 }' "$K")" "$M/work/p2-timing/3"
du -sh "$M/work/p2-timing/1" "$M/work/p2-timing/2" "$M/work/p2-timing/3"
```
Expected: the three `N FOLDER` lines; three PASS lines "…: a clone of … at <sha>, N modified file(s) copied in, M deleted file(s) removed"; the three sizes. A STOP ends the block before anything is made, and goes to the user.

- [ ] **Step 7: Time the prompt hook, in one job**

Write the one-off `$M/work/p2-time-all.sh`. It times copy 1 before the refresh, refreshes every copy with `git status`, then times each copy, 5 runs each, all in one sequence. It runs under the CPU lock so that no other heavy job runs beside the timing.
```bash
#!/usr/bin/env bash
# One-off, phase 2 plan, Task 7a: time the prompt hook in the three copies, in one sequence, on a quiet machine.
# Copy 1 is timed before and after the git status refresh; copies 2 and 3 after it.
set -uo pipefail
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
L=$M/phase-2.log
P2=$M/reference/phase-2
T=$R/scripts/time-prompt-hook.sh
SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map")
[ -d "$SG_NEW/hooks" ] || { echo "COULD NOT RUN: no security-guidance folder in $P2/trees-new.map" >&2; exit 2; }
mkdir "$P2/prompt-hook-timing" || exit 2
"$R/scripts/run-check.sh" "$L" "item 2: the prompt hook's time in copy 1, before the git status refresh" -- "$T" time "$SG_NEW" "$M/work/p2-timing/1" 5 "$P2/prompt-hook-timing/1-before-refresh"
for n in 1 2 3; do
  echo "copy $n: git status --porcelain gives $(git -C "$M/work/p2-timing/$n" status --porcelain | wc -l) line(s)"
done
for n in 1 2 3; do
  "$R/scripts/run-check.sh" "$L" "item 2: the prompt hook's time in copy $n, after the git status refresh" -- "$T" time "$SG_NEW" "$M/work/p2-timing/$n" 5 "$P2/prompt-hook-timing/$n-after-refresh"
done
```
Then run it, the second command with Bash `run_in_background: true`:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/p2-time-all.sh"; bash -n "$M/work/p2-time-all.sh" && echo "syntax ok"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: time security-guidance's prompt hook in three repository copies" --eta 10 --uses cpu -- "$M/work/p2-time-all.sh"
```
Expected:
1. `syntax ok`.
2. For copy 1 before the refresh: the hook command, 5 "run i" lines, the two spreads, then PASS.
3. Three lines `copy N: git status --porcelain gives K line(s)`, K being the copy's modified and deleted files.
4. Three timings after the refresh, each with 5 "run i" lines, the spreads and PASS.
5. `heavy-job: done, status 0`.

A FAIL (the hook could not take its baseline) or a COULD NOT RUN stops the work and goes to the user (rule 3).

- [ ] **Step 8: Write the report for Task 8**

---

### Task 8: The report, and the user's choice for the prompt hook (spec item 2). **GATE: the user decides**

- [ ] **Step 1: Report to the user, in this order, and ask for the choice**

1. The new revisions and their tags (Task 6).
2. What changed in each plugin (Task 7, step 2), in short sentences, including the six plugins whose files changed under the same component names (fact 6).
3. Citations: all present (Task 7, step 4).
4. Layout and Claude Code version: as required (Task 7, step 5). Then decision 8 at the new revisions (Task 7, step 5; spec step 2 item 2): line 1 of each of the 13 patched files, and every break that decision 8's check found, plugin by plugin, with the check's lines and what fact 5 says of each one. The build fails on each of these by design (decision 8). Then, apart, each case the check does not handle yet (its `not handled by this check yet` lines: not a defect of the plugin, the check must be extended to read it), and, apart again, any outcome still "not checked, to be run again" after it was run again, with its cause. Then, apart again, the commands that decision 8's check cannot see into (Task 7, step 5, Expected 7; its known limits, the user's decision of 2026-12-15): each `UNSEEN` line, with its file, place, kind and full text, the new ones first, and for each new one the program it hides (the later command or line, the wrapped or grouped program or the program after a shell keyword, the inline code, or the `#!` program word), read from its text. Say that its lists of wrappers, shells, shell keywords, interpreters and env options that take an argument are exact (fact 5), so that one outside them is not listed, nor a GNU env form it does not parse (fact 5), and that its rules come from the plan review of 2026-12-15 (its shell keywords from the spec review of phase 1's Task 7b, and the options that take an argument and the variable from the lead's decision, the same day), not from a decision of the user. If the listing stopped on a file that decision 8's check could not read either (Task 7, step 5), say so beside that finding of the check, and name the plugin folders it did not reach. They fail nothing and are not asked about one by one: the user reads them, and may ask about any.
5. Finding 1, security-guidance, in words, with the lines of Task 7, step 6 as its evidence: what upstream does, what the patched copy of decision 12 changes, what the reviews cost, and any line of block 4 that is in none of its four groups.
6. The prompt hook's time (Task 7a), copy by copy: the repository and its tracked files, and what the copy does not carry (step 6's line of local settings and its count of staged additions); then, for copy 1 before and after the refresh and for copies 2 and 3 after it, run 1 on its own, then the minimum, median (the mean of the two middle values) and maximum of runs 2 to 5, for the wall times and for the hook's own figures. Read them from each set's `wall-ms.txt` and `hook-s.txt` in `$P2/prompt-hook-timing/`, one line per run in run order; the script's own spread lines cover all five runs.
   - Run 1 apart is the user's decision of 2026-12-18. Task 7a's code quality review had measured a first run that writes the objects of changed files into the copy (360 ms, then about 230 ms). Say that the three sources had no changed file (step 6: 0 modified, 0 deleted, 0 staged; the refresh: 0 lines each), so that did not happen here. Run 1 stands out only in copy 1 before the refresh (1546 ms against 620 to 636; that copy wrote no object), and its cause was not measured; in the three other sets run 1 is inside the range of runs 2 to 5.
   - For a copy whose settings line names `core.sparseCheckout`, say that its source is a sparse checkout, with the number of its files on disk out of its index entries, and that the copy is a full checkout: its time covers more files than the user's tree holds. On 2026-12-18 that is copy 3: `Devel/llms/projects/rocfft` has 11 files on disk out of 35669, and the same origin's other work trees are sparse too (`Devel/llms/rocm-libraries` 370 of 35669, `Devel/llms/rocm-systems` 1334 of 11654). Copy 3 then stands for a heavier tree than the user has; timing another one is the user's call.
   - Say that the file cache's state was not measured: the copies were written in order (3.4 GB, 0.44 GB, then 12 GB) shortly before the job, on a machine with 125 GiB of memory and about 8.6 GiB available, so copy 1's files may have left the cache; runs 2 to 5 follow run 1 within seconds. Nothing dropped the cache (that needs root).
   - Say that each copy holds its own copy of its source's git objects (the user's decision of 2026-12-18), so the timing changed no file of the user's repositories.
   - Say that about 60 ms of each run is Python compiling the hook's modules: the Nix store folder has no `__pycache__` and cannot get one (Task 7a's code quality review: 173 ms per run from the store, against 112 ms from a writable copy after its first run). The linked copy pays it on every prompt too, unless its modules are compiled when it is built.
   - Say that the hook ran as upstream wrote it, under the user's `python3`; the patched launcher skips the interpreter search.
   - Then what each choice means:
     - **keep:** each prompt waits for the hook, about the time measured. In a work tree whose index holds gitlinks (submodules), the hook writes trees and a commit into the repository for its baseline, a new commit when the clock's second has changed (copy 3, with 2 gitlinks: 6 trees and 2 commits in 5 runs), so such a repository gains loose objects as prompts go by; this is upstream's behaviour.
     - **drop:** the prompt does not wait. The hook takes no baseline, so a Write is warned about every pattern its new content holds, also those the file held before the turn (`security_reminder_hook.py` lines 4029-4043). With the end-of-turn review off, nothing else reads the baseline.
     - **a time limit of N seconds:** Claude Code stops the hook after N seconds. In a turn where it was stopped, the Write filter has no baseline of that turn.
7. The contradiction report (Task 7, steps 8 to 10), from its summary: each contradiction, with the plugin's text and the rule, both quoted with their line numbers; then the "possible" ones; then the files read with none found, counted per plugin. The spec's first example, executing-plans' "no reviewer per task", is among the "possible" ones, because its reader doubted it; say that the spec names it a contradiction, and give the reader's doubt (the user's decision of 2026-12-18). The user's `CLAUDE.md` takes precedence over a plugin's text; for each contradiction, the user decides whether a rule or the plugin's text needs changing, or neither.
8. What the switch is expected to change: the two red runs of Task 7, step 7.

If the report found something that may change the spec (a new text in block 4, a fact of the spec's facts 15 and 16 that no longer holds, or a contradiction the user wants settled by changing a plugin's text), ask the user about it first. A change to the spec stops the work until the spec is amended and approved, and this plan revised. A change to the user's `CLAUDE.md` is the user's own, outside this plan.

Decision 8's findings of item 4 are asked about first, one by one: a listed file that is gone or no longer starts with `#!/bin/bash`, every break the check found, and every case it does not handle yet. Each one fails the build (spec step 2 item 2), so none is settled within this plan: the user decides about each. Then the prompt hook's choice below is still asked and recorded, and step 2 runs; Task 9 does not start until this plan is revised for the user's decisions, and the spec amended where they change it. Meanwhile the new lock does not stay in the working tree: step 2b saves it and puts the committed lock back. If the user chooses to stop, step 3 puts the committed lock back instead.

Every Expected from Task 9 on assumes that Task 7, step 5 found none of these. So the revision revisits at least, besides what the user's decisions touch: Task 10, step 2 (its `pat` block, and its Expected 1 and 2, with 13 "content differs" lines and "3 problem(s)"); Task 12, step 8 (its `pat` block and its comparison); Task 14, step 1 (its `pat` block and its Expected 3); and `$M/reference/patched-files.txt` itself: at fact 1's heads its huggingface-skills line names `find_models_by_paper.sh`, which is gone, so `--patched` on it gives COULD NOT RUN; and `claude-code/huggingface-skills.nix`: that file is its only listed file, and since phase 1's `cdea5d2` `claude-code/line1-patch.nix` refuses an empty list at evaluation, so a revision that only drops it from the list would stop huggingface-skills from evaluating. The copy would instead stop calling `line1-patch.nix` and go through decision 8's check as the plugins without a patch do (at fact 1's heads it passes the check unpatched, measured on 2026-12-15), and the patch test (`scripts/test-plugin-patch.sh` and `scripts/test-plugin-patch.nix`, Task 9, step 3) would then build two copies, not three, without its three huggingface-skills plants and its count of 2/10/1 listed files. The undo's stage 5 stays as it is: it compares with phase 1's folders (`trees-old.map`), where the 13 files exist.

Then ask: "For security-guidance's prompt hook, which do you choose: keep it, drop it from the linked copy, or keep it with a time limit (how many seconds)?"
- If the user says to stop instead: step 3.
- Otherwise, record the answer. Set `C` to it: `keep`, `drop`, or the number of seconds.
```bash
P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2; C=keep
if [ -e "$P2/prompt-hook-choice.txt" ]; then echo "STOP: $P2/prompt-hook-choice.txt exists"; elif printf '%s\n' "$C" | grep -q -x -E 'keep|drop|[1-9][0-9]*'; then printf '%s\n' "$C" > "$P2/prompt-hook-choice.txt"; echo "recorded: $(cat "$P2/prompt-hook-choice.txt")"; else echo "STOP: '$C' is not keep, drop or a whole number of seconds above 0"; fi
```
Expected: `recorded: ` and the user's choice.

- [ ] **Step 2: Remove the timing copies, whatever the choice**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration
ls "$M/work/p2-timing"
rm -rf "$M/work/p2-timing"
ls -d "$M/work/p2-timing" 2>&1
```
Expected: the three folders `1`, `2` and `3`; then `ls` says there is no such file or folder. The records in `$P2/prompt-hook-timing/` stay.

- [ ] **Step 2b: Only if this plan waits for its revision: save the new lock, and put the committed lock back**

At fact 1's heads the wait is certain (Task 7, step 5, Expected 3 and 4). A changed `flake.lock` left on `claude-code-plugins` would block the wait's other work: `git checkout master` refuses, `build-configs.sh` refuses, and a `git commit -a` would take the lock along. So the new lock is saved beside the references, and the tree goes back to the committed lock:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
if [ -e "$P2/dothome-flake.lock.task6" ]; then echo "STOP: $P2/dothome-flake.lock.task6 exists"; exit 2; fi
[ -f "$P2/dothome-flake.lock.before" ] || { echo "COULD NOT RUN: no $P2/dothome-flake.lock.before"; exit 2; }
if cmp -s "$P2/dothome-flake.lock.before" "$R/flake.lock"; then echo "COULD NOT RUN: $R/flake.lock is the lock from before Task 6: nothing new to save"; exit 2; fi
cp "$R/flake.lock" "$P2/dothome-flake.lock.task6" || { echo "COULD NOT RUN: cannot save $R/flake.lock"; exit 2; }
cmp "$R/flake.lock" "$P2/dothome-flake.lock.task6" || { echo "COULD NOT RUN: the saved copy differs from $R/flake.lock"; exit 2; }
(cd "$P2" && sha256sum dothome-flake.lock.task6 > dothome-flake.lock.task6.sha256 && sha256sum -c dothome-flake.lock.task6.sha256) || { echo "COULD NOT RUN: the saved lock does not check"; exit 2; }
git -C "$R" checkout -- flake.lock
cmp "$P2/dothome-flake.lock.before" "$R/flake.lock" && echo "the lock is back"
git -C "$R" status --porcelain; echo "porcelain-end"
echo "Phase 2 waits for its revision; the new lock is saved at $P2/dothome-flake.lock.task6 $(date -Is)" >> "$L"
```
Expected: `dothome-flake.lock.task6: OK`, "the lock is back", then nothing between the porcelain command and `porcelain-end`. The first comparison is the plan review's c1: a lock that Task 6 did not change gives COULD NOT RUN, "nothing new to save", and the second checks the copy before the checkout puts the committed lock back.

The revised plan starts by putting the saved lock back: `sha256sum -c` on the saved file, a copy to `$R/flake.lock`, then `check-lock-pins.sh` on it against fact 1's heads (`$P2/heads.txt`). It does not lock again, so rule 8 does not apply.

- [ ] **Step 3: Only if the user chose to stop: put the lock back**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
git -C "$R" checkout -- flake.lock
cmp "$P2/dothome-flake.lock.before" "$R/flake.lock" && echo "the lock is back"
git -C "$R" status --porcelain; echo "porcelain-end"
echo "Phase 2 stopped at the report gate $(date -Is)" >> "$L"
```
Expected: "the lock is back", then nothing between the porcelain command and `porcelain-end`. The timing script's commit (Task 7a) stays: nothing is built from it.

### Task 9: Put the saved lock back, check the record of the user's acceptance of `hooks/run-hook.cmd`, and commit the lock (spec items 1 and 4)

Only after the user's decisions of 2026-12-18 at Task 8 (the prompt hook choice in `$P2/prompt-hook-choice.txt`, the others in the spec amendment of that day) and this plan's revision for them. At this task's commit the configuration does not build, by design: Tasks 9.1 and 9.2 carry the user's decisions on decision 8 (order note), and nothing builds it before them.

**Files:**
- Modify: `flake.lock` (Task 6's lock, saved at Task 8, step 2b, put back and committed)
- Read: `$P2/run-hook-precheck-1218.md`, the review of `hooks/run-hook.cmd` saved before this plan's approval (step 2)

- [ ] **Step 1: Put Task 6's saved lock back, and check it**

Task 8, step 2b saved Task 6's lock with its sha256 and put the committed lock back. This step puts the saved lock back, after `sha256sum -c`, and checks it with Task 6's lock check against `$P2/heads.txt`. Nothing is locked again, so rule 8 does not apply.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
[ -z "$(git -C "$R" status --porcelain)" ] || { echo "COULD NOT RUN: the working tree of $R is not clean"; git -C "$R" status --porcelain; exit 2; }
cmp -s "$P2/dothome-flake.lock.before" "$R/flake.lock" || { echo "COULD NOT RUN: $R/flake.lock is not the lock from before Task 6"; exit 2; }
(cd "$P2" && sha256sum -c dothome-flake.lock.task6.sha256) || { echo "COULD NOT RUN: the saved lock does not match its sha256"; exit 2; }
cp "$P2/dothome-flake.lock.task6" "$R/flake.lock" || { echo "COULD NOT RUN: cannot copy the saved lock"; exit 2; }
cmp "$P2/dothome-flake.lock.task6" "$R/flake.lock" && echo "the saved lock is back"
revs=(); while IFS= read -r l; do revs+=(--rev "$l"); done < "$P2/heads.txt"
echo "${#revs[@]} arguments: ${revs[*]}"
"$R/scripts/run-check.sh" "$L" "item 1: the saved lock put back, at the upstream heads, Claude Code unchanged" -- "$R/scripts/check-lock-pins.sh" "$R/flake.lock" "${revs[@]}" --rev claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011 --unpinned superpowers --unpinned claude-plugins-official --unpinned huggingface-skills --not-flake superpowers --not-flake claude-plugins-official --not-flake huggingface-skills --same claude-code/nixpkgs=nixpkgs --unchanged-since "$P2/dothome-flake.lock.before" --except superpowers --except claude-plugins-official --except huggingface-skills
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. `dothome-flake.lock.task6: OK`, then "the saved lock is back".
2. `6 arguments: --rev superpowers=522986da… --rev claude-plugins-official=03ee161f… --rev huggingface-skills=a3699594…`.
3. PASS, with 12 expectations, as at Task 6, step 5.
4. ` M flake.lock` only, then `porcelain-end`.

On a FAIL or a COULD NOT RUN (rule 3), `git -C "$R" checkout -- flake.lock` puts the committed lock back; the saved lock stays.

- [ ] **Step 2: Check the record of the user's acceptance of superpowers' `hooks/run-hook.cmd` (no subagent; the user's decisions of 2026-12-18)**

The spec (decision 8, as amended, at `276a771`): the file's new body was reviewed against decision 8, the review "found a break by the letter", and "The user accepted it the same day ("If this path exists, we don't have to patch it"): the file is pinned with this body, unpatched, and the pin stops the build if upstream changes it." The review ran before this plan's approval, as a pre-check at the user's decision; the lead saved its report unchanged as `$P2/run-hook-precheck-1218.md`, whose last line is `verdict: break`. This step dispatches no reviewer and writes nothing (choice 16). It checks that the file is the one the user accepted; that the saved report has the sha256 it had when this plan was revised, which covers its last line, so that line is printed and not checked a second time; that `276a771` is in the history of `HEAD`; and that the spec at `276a771` has the file's sha256 and the sentence of the acceptance, read with its line breaks and runs of blanks made single blanks. Task 9.2 writes the pin.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; P2=$M/reference/phase-2
SPEC=docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md; REP=$P2/run-hook-precheck-1218.md
stop() {
  echo "$1"
  if git -C "$R" checkout -- flake.lock && cmp -s "$P2/dothome-flake.lock.before" "$R/flake.lock"; then echo "the committed lock is back; the saved lock stays"
  else echo "the committed lock is NOT back: $R/flake.lock is not $P2/dothome-flake.lock.before"; fi
  exit 2
}
SP=$(awk '$1 == "superpowers" { print $2 }' "$P2/trees-new.map"); [ -d "$SP" ] || stop "COULD NOT RUN: no superpowers folder in $P2/trees-new.map"
echo "superpowers at the new revision: $SP"
sha=$(sha256sum "$SP/hooks/run-hook.cmd") || stop "COULD NOT RUN: cannot read $SP/hooks/run-hook.cmd"
[ "${sha%% *}" = 3facdb14c66696caeb49aa2e4ef7cac52a5f6dd54ede160e1239452d3c44cdf4 ] || stop "STOP: $SP/hooks/run-hook.cmd has sha256 ${sha%% *}, not the one the user accepted (3facdb14…)"
echo "run-hook.cmd is the file the user accepted"
[ -f "$REP" ] || stop "STOP: the saved review, $REP, is missing"
sha=$(sha256sum "$REP") || stop "COULD NOT RUN: cannot read $REP"
[ "${sha%% *}" = 42f0ee7c51c34e785eb6d708159f4a6de7e238fa9e9cd7b4aa3b1ec9e850fa88 ] || stop "STOP: $REP has sha256 ${sha%% *}, not the review the user decided on (42f0ee7c…); its last line: $(tail -n 1 "$REP")"
echo "the saved review is the one the user decided on; its last line: $(tail -n 1 "$REP")"
git -C "$R" merge-base --is-ancestor 276a771 HEAD || stop "STOP: the spec's revision 276a771, which records the user's acceptance, is not in the history of HEAD"
spec=$(git -C "$R" show "276a771:$SPEC" | tr -s ' \n' ' ') && [ -n "$spec" ] || stop "COULD NOT RUN: cannot read the spec at 276a771"
for s in 'its sha256 is now `3facdb14c66696caeb49aa2e4ef7cac52a5f6dd54ede160e1239452d3c44cdf4`' \
  'The user accepted it the same day ("If this path exists, we don'\''t have to patch it"): the file is pinned with this body, unpatched, and the pin stops the build if upstream changes it.'; do
  case $spec in *"$s"*) echo "the spec at 276a771 has: $s" ;; *) stop "STOP: the spec at 276a771 does not have: $s" ;; esac
done
echo "the user's acceptance is recorded: go on to step 3"
```
Expected: the folder, "run-hook.cmd is the file the user accepted", "the saved review is the one the user decided on; its last line: verdict: break", the two lines "the spec at 276a771 has: …", and "the user's acceptance is recorded: go on to step 3". Any STOP or COULD NOT RUN here (the file or the report with another sha256, the report missing, `276a771` not in the history of `HEAD`, a sentence not in the spec at `276a771`) puts the committed lock back, as step 1's note does, prints "the committed lock is back; the saved lock stays", and goes to the user (rule 3). This step writes nothing, so step 1 can run again; Task 9 starts again only after this plan is revised for the user's decision on that STOP (choice 16). The planner ran this block on 2026-12-18 under zsh and under bash, in a scratch clone of the branch at `eb7543a`, with copies of the state files and the saved lock in place as step 1 leaves it: it passed and left the saved lock; and it stopped, with the committed lock back, on each of these plants: a changed `run-hook.cmd`, no superpowers line in `trees-new.map`, the report missing, the report with another last line, `HEAD` at `0e26a89` (before `276a771`), the sentences read at `aa0861b` (which has the file's sha256 and not the acceptance), and another sha256 in the sentence looked for.

- [ ] **Step 3: Commit the lock**

If Task 6 found other heads or tags, correct the sentence about the tag before committing.
```bash
R=/home/francois/Devel/nix/dothome; P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add flake.lock
git -C "$R" diff --cached --stat
heads=$(sed 's/=/ /' "$P2/heads.txt")
git -C "$R" commit -m "flake.lock: superpowers, claude-plugins-official and huggingface-skills to their upstream heads

Claude Code stays at 1d5632bc (2.1.337). The new revisions:
$heads

superpowers is its tag v7.1.0. What changed was read and reported before this commit, and on 2026-12-18
the user kept security-guidance's prompt hook with a limit of 5 seconds and decided how decision 8 applies
at these revisions (phase 2 plan, Tasks 7, 7a and 8; the spec amendment of that day). superpowers'
hooks/run-hook.cmd was reviewed against decision 8 that day, and the user accepted it unpatched (design,
decision 8; checked at Task 9, step 2). At this commit the configuration does not build, by design: Tasks
9.1 and 9.2 of that plan carry the decisions on decision 8, and Task 9c makes security-guidance the patched
derivation, before any configuration is built.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" log -1 --format=%B
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. ` M flake.lock` only.
2. The stat names `flake.lock` only.
3. The message, with the three `INPUT REV` lines.
4. Nothing between the porcelain command after the commit and `porcelain-end`.

- [ ] **Step 4: Both standalone configurations evaluate, with the same 15 plugins**

Both evaluations name the commit step 3 made (`?rev=` of `HEAD`, read once), so they read the committed lock whatever the working tree holds. Evaluation builds nothing, so the copies' refusals (huggingface-skills' missing file) and decision 8's check do not run here.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
REV=$(git -C "$R" rev-parse --verify HEAD) || { echo "COULD NOT RUN: git rev-parse HEAD failed in $R"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 3: fcaddet evaluates with the updated plugins" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R?rev=$REV#homeConfigurations.fcaddet.config" "$CC" --names-out "$M/work/p2-declared-fcaddet.txt"
"$R/scripts/run-check.sh" "$L" "item 3: f_caddet evaluates with the updated plugins" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R?rev=$REV#homeConfigurations.f_caddet.config" "$CC" --names-out "$M/work/p2-declared-f_caddet.txt"
cmp "$P2/declared-plugins.txt" "$M/work/p2-declared-fcaddet.txt" && cmp "$P2/declared-plugins.txt" "$M/work/p2-declared-f_caddet.txt" && echo "the same 15 names"
```
Expected: PASS, PASS, then "the same 15 names": phase 1's 14 and plugin-guard (`$P2/declared-plugins.txt`, Task 5b, step 7).

- [ ] **Step 5: Review (rule 12), report to the user, and go on to Task 9.1**

The report names step 2's record: the saved review, `$P2/run-hook-precheck-1218.md` (last line `verdict: break`), and the user's acceptance in the spec at `276a771`.

---

### Task 9.1: Each patched file named with its line 1; superpowers a copy, huggingface-skills as it is (spec item 4)

Only after Task 9's commit, with step 2's record of the user's acceptance of `hooks/run-hook.cmd`. The user's decisions of 2026-12-18 (spec, decision 8, as amended): ralph-loop's 2 and plugin-dev's 10 files are still patched from `#!/bin/bash`; superpowers becomes a copy whose `hooks/session-start` is patched from `#!/bin/sh` to `#!/usr/bin/env sh`; "Each named file has one expected line 1, named with it"; huggingface-skills is the root of its input, with no copy. Three commits: `scripts/compare-plugins.sh`, then the test, then the code. Step 4a reviewed the first; from then on the task is reviewed once, at step 12, on steps 5 to 11 and the fixes of step 4a's review (rule 12; the user's decision of 2026-12-18). As from Task 5 on, the code below is the plan's draft: the implementer owns the code, and the checks, with their expected outcomes, are what must hold. Until the code commit the configuration does not build (order note); nothing here builds it, only the test set.

**Files:**
- Record: `$P2/patched-files.txt`
- Modify: `scripts/compare-plugins.sh` (its tree mode)
- Modify: `scripts/test-plugin-patch.nix`, `scripts/test-plugin-patch.sh`
- Modify: `claude-code/line1-patch.nix`, `claude-code/ralph-loop.nix`, `claude-code/plugin-dev.nix`, `claude-code/plugins.nix`
- Create: `claude-code/superpowers.nix`
- Delete: `claude-code/huggingface-skills.nix`
- Throwaway: `$M/work/p2-compare-sh/` (steps 2 and 3, deleted there); `$M/work/p2-mutate-line1.sh`, with its copies `$M/work/p2-line1-patch.nix.committed` and `.mutated` (step 11)

- [ ] **Step 1: The list of the files the copies patch, each with its line 1**

Phase 1's `$M/reference/patched-files.txt` stays as it is, for stage 5 of the undo. The new list has a third column, the expected line 1 (choice 19): ralph-loop's and plugin-dev's lines of phase 1's list with `#!/bin/bash`, and superpowers' `hooks/session-start` with `#!/bin/sh`.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; S=$R/scripts/check-plugin-sources.sh; F=$P2/patched-files.txt
if [ -e "$F" ]; then echo "STOP: $F exists"; exit 2; fi
{ awk '$1 == "ralph-loop" || $1 == "plugin-dev" { print $1, $2, "#!/bin/bash" }' "$M/reference/patched-files.txt"; printf '%s\n' 'superpowers hooks/session-start #!/bin/sh'; } >"$F"
c=$(awk 'NF == 3 { n[$1]++ } END { print n["ralph-loop"] + 0 "/" n["plugin-dev"] + 0 "/" n["superpowers"] + 0 "/" NR }' "$F")
[ "$c" = 2/10/1/13 ] || { echo "COULD NOT RUN: $F gives $c files (ralph-loop/plugin-dev/superpowers/lines), not 2/10/1/13"; exit 2; }
while read -r n p e; do d=$(awk -v n="$n" '$1 == n { print $2 }' "$P2/trees-new.map"); if [ -n "$d" ]; then "$R/scripts/run-check.sh" "$L" "item 4 (copies): line 1 of $n's $p at the new revision is $e" -- "$S" first-line "$d/$p" "$e" </dev/null; else echo "COULD NOT RUN: $n is not in $P2/trees-new.map"; fi; done <"$F"
cat "$F"
```
Expected: 13 PASS: "line 1 of … is exactly #!/bin/bash" for ralph-loop's 2 and plugin-dev's 10, and "line 1 of …/hooks/session-start is exactly #!/bin/sh". Then the 13 lines of the list.

- [ ] **Step 2: Red: `compare-plugins.sh` refuses a patched `#!/bin/sh` file**

`compare-plugins.sh tree` compares a `--patched` file as phase 1's pair only: upstream `#!/bin/bash`, linked `#!/usr/bin/env bash`. Tasks 10, 12 and 14 compare superpowers' patched `hooks/session-start` with it, so it learns the `#!/bin/sh` pair first (choice 20). Four small trees, each with `s.sh` and `b.sh`, executable: `up` as upstream (`#!/bin/sh`, `#!/bin/bash`), `good` as patched, `wrong` with `s.sh` patched to `#!/usr/bin/env bash`, and `zsh-up`, an upstream whose `s.sh` starts with `#!/bin/zsh`.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; W=$M/work/p2-compare-sh
if [ -e "$W" ]; then echo "STOP: $W exists"; exit 2; fi
mkdir -p "$W/up" "$W/good" "$W/wrong" "$W/zsh-up"
printf '%s\n' '#!/bin/sh' 'echo s' >"$W/up/s.sh"; printf '%s\n' '#!/bin/bash' 'echo b' >"$W/up/b.sh"
printf '%s\n' '#!/usr/bin/env sh' 'echo s' >"$W/good/s.sh"; printf '%s\n' '#!/usr/bin/env bash' 'echo b' >"$W/good/b.sh"
printf '%s\n' '#!/usr/bin/env bash' 'echo s' >"$W/wrong/s.sh"; cp "$W/good/b.sh" "$W/wrong/b.sh"
printf '%s\n' '#!/bin/zsh' 'echo s' >"$W/zsh-up/s.sh"; cp "$W/up/b.sh" "$W/zsh-up/b.sh"
chmod 755 "$W/up/s.sh" "$W/up/b.sh" "$W/good/s.sh" "$W/good/b.sh" "$W/wrong/s.sh" "$W/wrong/b.sh" "$W/zsh-up/s.sh" "$W/zsh-up/b.sh"
"$R/scripts/run-check.sh" "$L" "red: compare-plugins.sh refuses a patched #!/bin/sh file" --expect 2 --expect-text "is not exactly #!/bin/bash" -- "$R/scripts/compare-plugins.sh" tree "$W/good" "$W/up" --patched s.sh "$W/up/s.sh" --patched b.sh "$W/up/b.sh"
```
Expected: COULD NOT RUN "line 1 of the upstream file …/p2-compare-sh/up/s.sh is not exactly #!/bin/bash", then `as expected`.

- [ ] **Step 3: `compare-plugins.sh` takes the pair from the upstream line 1; green, two controls and a regression**

In `scripts/compare-plugins.sh`, the head comment of tree mode:
```
#     One plugin. A --patched file is not compared with REFERENCE's copy: line 1 of UPSTREAM_FILE must be exactly
#     "#!/bin/bash" or "#!/bin/sh", and line 1 of LINKED's copy exactly "#!/usr/bin/env bash" or "#!/usr/bin/env sh"
#     respectively; every later line identical, and the executable bit of LINKED's copy equal to UPSTREAM_FILE's
#     (phase 1's huggingface-skills copy patched a file that is not executable).
```
in place of its three lines from "One plugin." to "(huggingface-skills' patched file is not executable)."; in `cmd_tree`, `local diffs=0 compared=0 p up first` becomes `local diffs=0 compared=0 p up upfirst want first`; the upstream line's test becomes:
```bash
    upfirst=$(head -n 1 "$up")
    case $upfirst in
      '#!/bin/bash') want='#!/usr/bin/env bash' ;;
      '#!/bin/sh') want='#!/usr/bin/env sh' ;;
      *) could_not_run "line 1 of the upstream file $up is neither #!/bin/bash nor #!/bin/sh (it is: $(printf '%q' "$upfirst"))" ;;
    esac
```
and the linked line's test:
```bash
    if [ "$first" != "$want" ]; then
      echo "line 1 of $p is not exactly $want"
```
Nothing else changes: the callers keep their arguments. Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt; P=$R/scripts/compare-plugins.sh; W=$M/work/p2-compare-sh
bash -n "$P" && echo "syntax ok"
"$R/scripts/run-check.sh" "$L" "item 4 (copies): compare-plugins.sh pairs #!/bin/sh with #!/usr/bin/env sh" -- "$P" tree "$W/good" "$W/up" --patched s.sh "$W/up/s.sh" --patched b.sh "$W/up/b.sh"
"$R/scripts/run-check.sh" "$L" "control: a #!/bin/sh file patched to #!/usr/bin/env bash differs" --expect 1 --expect-text "line 1 of s.sh is not exactly #!/usr/bin/env sh" -- "$P" tree "$W/wrong" "$W/up" --patched s.sh "$W/up/s.sh" --patched b.sh "$W/up/b.sh"
"$R/scripts/run-check.sh" "$L" "control: an upstream line 1 that is neither form is refused" --expect 2 --expect-text "is neither #!/bin/bash nor #!/bin/sh" -- "$P" tree "$W/good" "$W/zsh-up" --patched s.sh "$W/zsh-up/s.sh" --patched b.sh "$W/zsh-up/b.sh"
pat=(); while read -r n p; do pat+=(--patched "$n" "$p"); done <"$M/reference/patched-files.txt"
[ "${#pat[@]}" -eq 39 ] || { echo "COULD NOT RUN: $M/reference/patched-files.txt does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "regression: the live plugin links still equal phase 1's folders, phase 1's 13 files patched" -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" "${pat[@]}" "@$D"
rm -r "$W" && echo "removed $W"
```
Expected:
1. `syntax ok`.
2. PASS "…/good matches …/up (2 files compared)".
3. "line 1 of s.sh is not exactly #!/usr/bin/env sh", FAIL "1 difference(s) between …", then `as expected`.
4. COULD NOT RUN "line 1 of the upstream file …/zsh-up/s.sh is neither #!/bin/bash nor #!/bin/sh (it is: \#\!/bin/zsh)", then `as expected`.
5. The result of Task 4, step 3, Expected 1: each plugin's tree-mode output, then PASS "14 plugins match the folders of …/trees-old.map" (the user's home still links phase 1's build until Task 13).
6. "removed …/work/p2-compare-sh".

The planner ran this draft on 2026-12-18 on copies of these trees, and the regression on the live links: the same outcomes.

- [ ] **Step 4: Commit `scripts/compare-plugins.sh`**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add scripts/compare-plugins.sh
git -C "$R" diff --cached --stat; git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: compare-plugins.sh pairs #!/bin/sh with #!/usr/bin/env sh in a patched file

The user's decisions of 2026-12-18: superpowers' hooks/session-start, line 1 #!/bin/sh upstream, is patched
to #!/usr/bin/env sh. tree mode now takes the pair from the upstream file's line 1, #!/bin/bash or #!/bin/sh,
and any other line 1 is COULD NOT RUN; phase 1's #!/bin/bash files compare as before (phase 2 plan,
Task 9.1).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: ` M scripts/compare-plugins.sh` only; the stat names it only; no `--summary` line (no mode change); nothing between the last porcelain command and `porcelain-end`.

- [ ] **Step 4a: Review (rule 12) of steps 1 to 4 and their commit, before step 5**

- [ ] **Step 5: The test: three copies, each file with its line 1; superpowers' plants; two refusals at evaluation**

In `scripts/test-plugin-patch.nix`:
1. The head comment's lines of `spec.listed` and `empty` become:
   ```
   #   spec.listed      the test's own list of the 13 files the copies patch, each with its expected line 1 (the design's
   #                    decision 8, as amended on 2026-12-18), never read from the patch
   ```
   and
   ```
   #   empty            claude-code/line1-patch.nix given an empty set of files, which it must refuse at evaluation; the
   #                    test reads only its name, so nothing is built
   #   otherForm        claude-code/line1-patch.nix given an expected line 1 that it does not rewrite (#!/bin/zsh), which
   #                    it must refuse at evaluation; the test reads only its name
   ```
2. In `upstream`, `huggingface-skills = "${dothome.inputs.huggingface-skills}";` becomes `superpowers = "${dothome.inputs.superpowers}";`.
3. `listed` and `hfFile` become:
   ```nix
     # Each listed file with its expected line 1.
     bash = files: lib.genAttrs files (_: "#!/bin/bash");
     listed = {
       ralph-loop = bash [
         "hooks/stop-hook.sh"
         "scripts/setup-ralph-loop.sh"
       ];
       plugin-dev = bash (
         map (f: "skills/${f}") [
           "agent-development/scripts/validate-agent.sh"
           "hook-development/examples/load-context.sh"
           "hook-development/examples/validate-bash.sh"
           "hook-development/examples/validate-write.sh"
           "hook-development/scripts/hook-linter.sh"
           "hook-development/scripts/test-hook.sh"
           "hook-development/scripts/validate-hook-schema.sh"
           "plugin-settings/examples/read-settings-hook.sh"
           "plugin-settings/scripts/parse-frontmatter.sh"
           "plugin-settings/scripts/validate-settings.sh"
         ]
       );
       superpowers = {
         "hooks/session-start" = "#!/bin/sh";
       };
     };
   ```
4. The three huggingface-skills plants and their comment become superpowers' four (the user's decisions of 2026-12-18: the file missing, and a line 1 other than exactly `#!/bin/sh`, a carriage return included):
   ```nix
       # superpowers: its one file, missing, with a carriage return, with the other form, and already patched.
       superpowers-missing = { copy = "superpowers"; file = "hooks/session-start"; line1 = null; };
       superpowers-crlf = { copy = "superpowers"; file = "hooks/session-start"; line1 = "#!/bin/sh\r"; };
       superpowers-bash = { copy = "superpowers"; file = "hooks/session-start"; line1 = "#!/bin/bash"; };
       superpowers-env = { copy = "superpowers"; file = "hooks/session-start"; line1 = "#!/usr/bin/env sh"; };
   ```
5. `empty` is given `files = { };` (its comment: "Called as the copies' files call it, with an empty set."), and after it:
   ```nix
     # Called with an expected line 1 that line1-patch.nix does not rewrite.
     otherForm = import (/. + "${repo}/claude-code/line1-patch.nix") { inherit (pkgs) runCommand lib; } {
       name = "planted-other-form";
       src = upstream.ralph-loop;
       files = {
         "hooks/stop-hook.sh" = "#!/bin/zsh";
       };
     };
   ```
6. `inherit plants empty;` becomes `inherit plants empty otherForm;`.

In `scripts/test-plugin-patch.sh`:
1. Its head comment, lines 2 to 13, becomes:
   ```
   # Test the line-1 patch of the three plugin copies (design, decision 8, as amended on 2026-12-18).
   # claude-code/ralph-loop.nix, claude-code/plugin-dev.nix and claude-code/superpowers.nix each copy their upstream
   # folder and rewrite line 1 of their listed files: from exactly #!/bin/bash to #!/usr/bin/env bash (ralph-loop's 2,
   # plugin-dev's 10), and from exactly #!/bin/sh to #!/usr/bin/env sh (superpowers' hooks/session-start). Nothing else
   # changes: no other byte, and no executable bit. Each copy's derivation is named claude-plugin-NAME. Its guard
   # (described in claude-code/line1-patch.nix) refuses each plant, and at evaluation an empty set of files and an
   # expected line 1 that it does not rewrite, with the message this test checks.
   # The test set is scripts/test-plugin-patch.nix: each copy patched from the locked upstream, twelve planted defects,
   # and line1-patch.nix given an empty set and another line 1 (only evaluated, never built). Each plant is first
   # checked to hold its defect (COULD NOT RUN if not), so that a refusal comes from that defect. A copy whose file does
   # not exist is a WRONG line, and its builds are not run.
   # Usage: test-plugin-patch.sh (no argument). PASS names the 3 copies and the 12 plants refused; FAIL gives one WRONG
   # line per problem. It builds small derivations: run it through heavy-job (--uses cpu).
   ```
2. `copies=(ralph-loop plugin-dev huggingface-skills)` becomes `copies=(ralph-loop plugin-dev superpowers)`.
3. The reading of the spec, from `declare -A upstream nlisted …` to the 2/10/1 guard, becomes:
   ```bash
   declare -A upstream nlisted want plant_copy plant_file plant_line1
   for c in "${copies[@]}"; do
     upstream[$c]=$(jq -er --arg c "$c" '.upstream[$c]' "$WORK/spec.json") || could_not_run "no upstream folder for $c in the spec"
     [ -d "${upstream[$c]}" ] || could_not_run "no upstream folder at ${upstream[$c]} ($c)"
     # Each listed file and its expected line 1, NUL-separated.
     jq --raw-output0 --arg c "$c" '.listed[$c] | to_entries[] | .key, .value' "$WORK/spec.json" >"$WORK/listed0-$c" \
       || could_not_run "no listed file for $c in the spec"
     : >"$WORK/listed-$c"
     while IFS= read -r -d '' f && IFS= read -r -d '' l; do
       printf '%s\n' "$f" >>"$WORK/listed-$c"
       want[$c:$f]=$l
     done <"$WORK/listed0-$c"
     nlisted[$c]=$(wc -l <"$WORK/listed-$c")
   done
   # The design's decision 8, as amended on 2026-12-18: 2, 10 and 1 files.
   [ "${nlisted[ralph-loop]}/${nlisted[plugin-dev]}/${nlisted[superpowers]}" = 2/10/1 ] \
     || could_not_run "the spec lists ${nlisted[ralph-loop]}/${nlisted[plugin-dev]}/${nlisted[superpowers]} files, not 2/10/1"
   ```
4. After the plants are read, the guard becomes 12 plants, and each plant's file must be one its copy lists:
   ```bash
   [ "${#plants[@]}" -eq 12 ] || could_not_run "the spec has ${#plants[@]} plants, not 12"
   for n in "${plants[@]}"; do
     [ -n "${want[${plant_copy[$n]}:${plant_file[$n]}]+set}" ] || could_not_run "the plant $n names ${plant_file[$n]}, which ${plant_copy[$n]} does not list"
   done
   ```
5. The empty list's block says "set": `m="planted-empty: the set of files to patch is empty; line1-patch.nix patches at least one file"`, "WRONG: line1-patch.nix accepts an empty set of files (it evaluates to …)" and "ok: an empty set of files is refused at evaluation: $m". After it, the same block for `otherForm`, with `other_ok`, `$WORK/other.out` and `$WORK/other.log`:
   ```bash
   other_ok=0
   m="planted-other-form: the line 1 expected for hooks/stop-hook.sh is #!/bin/zsh; line1-patch.nix rewrites only #!/bin/bash and #!/bin/sh"
   if nix eval --impure --raw --expr "$set_expr.otherForm.name" >"$WORK/other.out" 2>"$WORK/other.log"; then
     echo "WRONG: line1-patch.nix accepts the expected line 1 #!/bin/zsh (it evaluates to $(cat "$WORK/other.out"))"
     problems=$((problems + 1))
   elif grep -qF -- "error: $m" "$WORK/other.log"; then
     echo "ok: another expected line 1 is refused at evaluation: $m"
     other_ok=1
   else
     echo "WRONG: another expected line 1 fails to evaluate without the guard's message ($m); last lines:"
     tail -n 20 "$WORK/other.log" | sed 's/^/    /'
     problems=$((problems + 1))
   fi
   ```
6. In `refused`, the message of a planted line 1 names the file's expected line: `m="$c: line 1 of $f is not exactly ${want[$c:$f]} (it is: $(printf '%q' "${plant_line1[$n]}"))"`.
7. The verdict:
   ```bash
   if [ "$problems" -eq 0 ]; then
     [ "$copies_ok" -eq 3 ] && [ "$refused_ok" -eq 12 ] && [ "$empty_ok" -eq 1 ] && [ "$other_ok" -eq 1 ] \
       || could_not_run "no problem found, yet $copies_ok of 3 copies, $refused_ok of 12 plants, $empty_ok of 1 empty set and $other_ok of 1 other line 1 were checked"
     pass "the 3 copies (${copies[*]}) are patched at exactly line 1 of their 13 listed files, and the 12 planted defects are refused (${refused[*]}), as are an empty set of files and another expected line 1"
   fi
   ```
Then:
```bash
R=/home/francois/Devel/nix/dothome
bash -n "$R/scripts/test-plugin-patch.sh" && echo "syntax ok"
nix-instantiate --parse "$R/scripts/test-plugin-patch.nix" >/dev/null && echo "parses"
```
Expected: `syntax ok`, `parses`.

- [ ] **Step 6: Red: the test on the committed line-1 patch (heavy, in the background)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: line-1 patch test, red" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "red: the line-1 patch has no superpowers copy and takes a list" --expect 1 --expect-text "claude-code/superpowers.nix does not exist" -- "$R/scripts/test-plugin-patch.sh"
```
Run the second command with Bash `run_in_background: true`, and wait for its notification.

Expected:
1. "WRONG: …/claude-code/superpowers.nix does not exist; the builds of superpowers are not run".
2. "WRONG: line1-patch.nix accepts an empty set of files (it evaluates to claude-plugin-planted-empty)", and "WRONG: line1-patch.nix accepts the expected line 1 #!/bin/zsh (it evaluates to claude-plugin-planted-other-form)": the committed patch asserts only that its list is not `[ ]`, and evaluating a name builds nothing (the planner evaluated the first on 2026-12-18).
3. The 8 `planted:` lines of ralph-loop and plugin-dev; then their copies, each "ok: real.… builds, and differs from upstream only by line 1 of its N listed file(s)" (2 and 10); then 8 "ok: patched.… refused: …" lines, each naming `#!/bin/bash`.
4. FAIL "3 problem(s) with the line-1 patch of the three copies", `as expected`, and `heavy-job: done, status 0`.

- [ ] **Step 7: Commit the test**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add scripts/test-plugin-patch.nix scripts/test-plugin-patch.sh
git -C "$R" diff --cached --stat; git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: the line-1 patch test, each file with its line 1; superpowers' copy and its plants

The user's decisions of 2026-12-18 (design, decision 8, as amended): the copies are ralph-loop, plugin-dev
and superpowers, each listed file named with its expected line 1, #!/bin/bash or #!/bin/sh; huggingface-skills
is no longer a copy, so its three plants go. superpowers' hooks/session-start is planted missing, with a
carriage return, as #!/bin/bash and as #!/usr/bin/env sh; an empty set of files and an expected line 1 that
the patch does not rewrite must be refused at evaluation. Red on the committed patch (phase 2 plan,
Task 9.1, step 6).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: ` M scripts/test-plugin-patch.nix` and ` M scripts/test-plugin-patch.sh` only; the stat names those two; no `--summary` line; nothing between the last porcelain command and `porcelain-end`.

- [ ] **Step 7a: No review here (rule 12, the user's decision of 2026-12-18): steps 5 to 7 are reviewed at step 12; go on to step 8**

- [ ] **Step 8: The code: the line-1 patch takes a set, superpowers' copy, huggingface-skills as it is**

`claude-code/line1-patch.nix`, whole (choice 17):
```nix
# The line-1 patch shared by the plugin copies whose upstream starts files with #!/bin/bash or #!/bin/sh, a program by
# its absolute path, which decision 8 does not allow (and NixOS has no /bin/bash): ralph-loop, plugin-dev and
# superpowers (design, decision 8, as amended on 2026-12-18). Each copy's file gives its name and its listed files,
# each with its expected line 1, and calls this one. The copy is named claude-plugin-NAME. It rewrites line 1 of each
# listed file from exactly #!/bin/bash to #!/usr/bin/env bash, or from exactly #!/bin/sh to #!/usr/bin/env sh, and
# changes nothing else: no other byte, and no mode. runCommand runs only this buildCommand, with no fixup phase, so
# nothing else rewrites a line.
# The guard, described here only:
# - an empty set of files, and an expected line 1 other than #!/bin/bash and #!/bin/sh, are refused at evaluation,
#   naming the copy, so that a copy cannot patch nothing or name a line this patch does not rewrite;
# - the build is refused when a listed file is missing ("NAME: RELPATH is missing from SRC") or its line 1 is anything
#   but exactly its expected line ("NAME: line 1 of RELPATH is not exactly EXPECTED (it is: LINE)", LINE escaped as
#   bash's printf %q), so that an upstream change cannot leave a listed file silently unpatched.
# A new file that breaks decision 8 is caught by decision 8's check (claude-code/check-plugin-programs.sh), not by this
# guard. Tested by scripts/test-plugin-patch.sh.
{ runCommand, lib }:
{
  name,
  src,
  files,
}:
let
  # The line 1 each accepted form becomes.
  rewrite = {
    "#!/bin/bash" = "#!/usr/bin/env bash";
    "#!/bin/sh" = "#!/usr/bin/env sh";
  };
  other = lib.filterAttrs (_: line: !(builtins.hasAttr line rewrite)) files;
in
assert lib.assertMsg (files != { })
  "${name}: the set of files to patch is empty; line1-patch.nix patches at least one file";
assert lib.assertMsg (other == { }) (
  "${name}: "
  + lib.concatStringsSep "; " (lib.mapAttrsToList (file: line: "the line 1 expected for ${file} is ${line}") other)
  + "; line1-patch.nix rewrites only #!/bin/bash and #!/bin/sh"
);
runCommand "claude-plugin-${name}" { } ''
  cp -r "${src}" "$out"
  chmod -R u+w "$out"
  # check RELPATH EXPECTED NEW: RELPATH exists and its line 1 is exactly EXPECTED; line 1 becomes NEW.
  check() {
    local file=$1 want=$2 new=$3 first
    if [ ! -f "$out/$file" ]; then
      echo ${lib.escapeShellArg name}": $file is missing from ${src}" >&2
      exit 1
    fi
    first=$(head -n 1 "$out/$file")
    if [ "$first" != "$want" ]; then
      # %q prints the line escaped: nix's build log keeps only what follows a raw carriage return on a line, so one
      # printed as is would drop this message.
      printf '%s: line 1 of %s is not exactly %s (it is: %q)\n' ${lib.escapeShellArg name} "$file" "$want" "$first" >&2
      exit 1
    fi
    sed -i "1s|.*|$new|" "$out/$file"
  }
  ${lib.concatStrings (
    lib.mapAttrsToList (file: line: ''
      check ${lib.escapeShellArgs [ file line rewrite.${line} ]}
    '') files
  )}
''
```
`claude-code/superpowers.nix`, new (choice 18):
```nix
# superpowers' SessionStart hook runs hooks/run-hook.cmd, which runs hooks/session-start. At the revision locked on
# 2026-12-18, line 1 of hooks/session-start is #!/bin/sh, a program by its absolute path, which decision 8 does not
# allow (design, decision 8; the user's decisions of 2026-12-18). This copy rewrites it to #!/usr/bin/env sh through
# claude-code/line1-patch.nix, which describes the patch and its guard. Tested by scripts/test-plugin-patch.sh.
{
  runCommand,
  lib,
  src,
}:
import ./line1-patch.nix { inherit runCommand lib; } {
  name = "superpowers";
  inherit src;
  files = {
    "hooks/session-start" = "#!/bin/sh";
  };
}
```
In `claude-code/ralph-loop.nix`, `files = [ … ];` becomes `files = lib.genAttrs [ "hooks/stop-hook.sh" "scripts/setup-ralph-loop.sh" ] (_: "#!/bin/bash");`, one file per line as before; in `claude-code/plugin-dev.nix`, `files = map (f: "skills/${f}") [ … ];` becomes `files = lib.genAttrs (map (f: "skills/${f}") [ … ]) (_: "#!/bin/bash");`, its ten files as they are.

In `claude-code/plugins.nix`, with the Edit tool, three changes (its line 8, `#   their #!/bin/bash files rewritten …`, stays as it is: "The reverts" measured that an undo needs that unchanged line between this change and plugin-guard's comment):
1. old_string, lines 6 and 7:
   ```
   # - superpowers: the root of its input;
   # - ralph-loop and plugin-dev (plugins/NAME), and huggingface-skills (the root of its input): copies with line 1 of
   ```
   new_string:
   ```
   # - huggingface-skills: the root of its input;
   # - superpowers (the root of its input): a copy with line 1 of hooks/session-start rewritten from #!/bin/sh to
   #   #!/usr/bin/env sh (claude-code/superpowers.nix; the user's decisions of 2026-12-18);
   # - ralph-loop and plugin-dev (plugins/NAME): copies with line 1 of
   ```
2. old_string `      superpowers = "${inputs.superpowers}";`, new_string `      superpowers = pkgs.callPackage ./superpowers.nix { src = "${inputs.superpowers}"; };`.
3. old_string, the three lines of `huggingface-skills = pkgs.callPackage ./huggingface-skills.nix { … };`, new_string `      huggingface-skills = "${inputs.huggingface-skills}";`.

Task 9c's anchors in this file, its line 5 and the `ralph-loop = …` line, stay as they are. Then:
```bash
R=/home/francois/Devel/nix/dothome
git -C "$R" rm -q claude-code/huggingface-skills.nix && echo "removed claude-code/huggingface-skills.nix"
git -C "$R" add claude-code/superpowers.nix && echo "superpowers.nix added, so that the flake sees it"
for f in claude-code/line1-patch.nix claude-code/superpowers.nix claude-code/ralph-loop.nix claude-code/plugin-dev.nix claude-code/plugins.nix; do nix-instantiate --parse "$R/$f" >/dev/null && echo "parses: $f"; done
git -C "$R" status --porcelain
```
Expected: the two lines, five `parses:` lines, then ` M claude-code/line1-patch.nix`, ` M claude-code/plugin-dev.nix`, ` M claude-code/plugins.nix`, ` M claude-code/ralph-loop.nix`, `A  claude-code/superpowers.nix` and `D  claude-code/huggingface-skills.nix`, and nothing else. A flake `git+file://` reads only tracked files, so the new file is added before any evaluation (as in Task 5b).

The planner evaluated this draft of `line1-patch.nix` on 2026-12-18 (the name for a good set; the two refusals, with the messages the test expects) and ran its build command on copies of superpowers' new folder: `#!/usr/bin/env sh` written, no other difference; the four plants refused with the messages the test expects.

- [ ] **Step 9: Green: the patch test (heavy, in the background), and both configurations evaluate**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: line-1 patch test, green" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 4 (copies): the line-1 patch test on the new revisions" -- "$R/scripts/test-plugin-patch.sh"
```
Run the second command with Bash `run_in_background: true`, and wait for its notification. Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "item 4 (copies): fcaddet evaluates with the copies" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.fcaddet.config" "$CC" --names-out "$M/work/p2-declared-fcaddet-copies.txt"
"$R/scripts/run-check.sh" "$L" "item 4 (copies): f_caddet evaluates with the copies" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.f_caddet.config" "$CC" --names-out "$M/work/p2-declared-f_caddet-copies.txt"
cmp "$P2/declared-plugins.txt" "$M/work/p2-declared-fcaddet-copies.txt" && cmp "$P2/declared-plugins.txt" "$M/work/p2-declared-f_caddet-copies.txt" && echo "the same 15 names"
```
Expected:
1. The 12 `planted:` lines; the three copies' comparisons, each "ok: real.… builds, and differs from upstream only by line 1 of its N listed file(s)" (2, 10 and 1); "ok: an empty set of files is refused at evaluation: …" and "ok: another expected line 1 is refused at evaluation: …"; 12 "ok: patched.… refused: …" lines (superpowers' 4 name `#!/bin/sh`, the missing file as missing). Then PASS "the 3 copies (ralph-loop plugin-dev superpowers) are patched at exactly line 1 of their 13 listed files, and the 12 planted defects are refused (…), as are an empty set of files and another expected line 1", and `heavy-job: done, status 0`.
2. PASS, PASS, then "the same 15 names". These evaluations read the working tree on purpose (no `?rev=`): the code is committed in step 10. Their name files are new (`-copies`), since `--names-out` refuses a file that exists and Task 9, step 4 wrote the others.

- [ ] **Step 10: Commit the code**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add claude-code/line1-patch.nix claude-code/ralph-loop.nix claude-code/plugin-dev.nix claude-code/superpowers.nix claude-code/plugins.nix
git -C "$R" diff --cached --stat; git -C "$R" diff --cached --summary
git -C "$R" commit -m "claude-code: each patched file named with its line 1; superpowers a copy, huggingface-skills as it is

The user's decisions of 2026-12-18 (design, decision 8, as amended): line1-patch.nix takes each listed file
with its expected line 1, #!/bin/bash or #!/bin/sh, rewritten to #!/usr/bin/env bash or #!/usr/bin/env sh,
and refuses another expected line and an empty set at evaluation. superpowers becomes a copy whose
hooks/session-start (#!/bin/sh) is rewritten; huggingface-skills, whose one listed file is gone with its
skill, is the root of its input. Tested by scripts/test-plugin-patch.sh (phase 2 plan, Task 9.1).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. The porcelain of step 8.
2. The stat names the five files and `claude-code/huggingface-skills.nix`; the summary shows `create mode 100644 claude-code/superpowers.nix` and `delete mode 100644 claude-code/huggingface-skills.nix`, and no `mode change`.
3. Nothing between the last porcelain command and `porcelain-end`.

- [ ] **Step 11: Two TEMPORARY mutations of the line-1 patch (heavy, in the background)**

Each mutation TEMPORARILY disables one part of the committed patch, runs the test, which must FAIL, and restores the committed file in a `trap`, whatever happens; the trap checks it with `git diff`. The two anchors are whole lines of the committed `claude-code/line1-patch.nix`: where the committed code differs from the draft of step 8, the script names the committed lines, and `awk` refuses (status 3) an anchor that is not there exactly once. Write `$M/work/p2-mutate-line1.sh`:
```bash
#!/usr/bin/env bash
# TEMPORARY mutations of claude-code/line1-patch.nix (phase 2 plan, Task 9.1). Each one disables one part of the patch,
# runs the test, which must FAIL, and restores the committed file whatever happens. The production file must come back
# byte-identical to the commit.
#   env-bash  #!/bin/sh rewritten to #!/usr/bin/env bash instead of #!/usr/bin/env sh
#   any-form  the comparison of line 1 with its expected line
set -euo pipefail
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
[ $# -eq 1 ] || { echo "usage: p2-mutate-line1.sh env-bash|any-form" >&2; exit 2; }
case $1 in
  env-bash) old='    "#!/bin/sh" = "#!/usr/bin/env sh";'; new='    "#!/bin/sh" = "#!/usr/bin/env bash"; # TEMPORARY mutation'; want='WRONG: real.superpowers differs from upstream beyond line 1' ;;
  any-form) old='    if [ "$first" != "$want" ]; then'; new='    if false; then # TEMPORARY mutation'; want='the patch did not refuse it' ;;
  *) echo "usage: p2-mutate-line1.sh env-bash|any-form" >&2; exit 2 ;;
esac
f="$R/claude-code/line1-patch.nix"
bak="$M/work/p2-line1-patch.nix.committed"
cp "$f" "$bak"
trap 'cp "$bak" "$f"; if git -C "$R" diff --quiet -- claude-code/line1-patch.nix; then echo "restored: claude-code/line1-patch.nix equals the commit"; else echo "RESTORE FAILED: claude-code/line1-patch.nix differs from the commit" >&2; fi' EXIT
awk -v old="$old" -v new="$new" '$0 == old { print new; n++; next } { print } END { exit (n == 1 ? 0 : 3) }' "$bak" \
  >"$M/work/p2-line1-patch.nix.mutated"
cp "$M/work/p2-line1-patch.nix.mutated" "$f"
echo "planted lines: $(grep -c 'TEMPORARY mutation' "$f")"
"$R/scripts/run-check.sh" "$M/phase-2.log" "mutation $1: the line-1 patch test with a part of the patch TEMPORARILY disabled" --expect 1 --expect-text "$want" -- "$R/scripts/test-plugin-patch.sh"
```
Then run the two mutations one after the other, each `heavy-job run` line with Bash `run_in_background: true`, the second only after the first has ended:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/p2-mutate-line1.sh"; bash -n "$M/work/p2-mutate-line1.sh" && echo "syntax ok"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: line-1 patch, TEMPORARY mutation env-bash" --eta 10 --uses cpu -- "$M/work/p2-mutate-line1.sh" env-bash
```
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: line-1 patch, TEMPORARY mutation any-form" --eta 10 --uses cpu -- "$M/work/p2-mutate-line1.sh" any-form
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. `syntax ok`.
2. `env-bash`: `planted lines: 1`; in the test's output, under superpowers' comparison, "line 1 of hooks/session-start is not exactly #!/usr/bin/env sh", then "WRONG: real.superpowers differs from upstream beyond line 1 of its 1 listed file(s)"; FAIL "1 problem(s) with the line-1 patch of the three copies", `as expected`, `restored: claude-code/line1-patch.nix equals the commit`, and `heavy-job: done, status 0`.
3. `any-form`: `planted lines: 1`; 8 "WRONG: patched.… built; the patch did not refuse it" lines, for every plant with a wrong line 1 (`ralph-loop-stop-hook-env`, `ralph-loop-setup-sh`, `ralph-loop-stop-hook-crlf`, `plugin-dev-sh`, `plugin-dev-crlf`, `superpowers-crlf`, `superpowers-bash` and `superpowers-env`), while the four missing files are still refused; FAIL "8 problem(s) with the line-1 patch of the three copies", `as expected`, the `restored:` line, and `heavy-job: done, status 0`.
4. Nothing between the porcelain command and `porcelain-end`.

`RESTORE FAILED`, or a mutation whose test passes, stops the work and goes to the user (rule 3).

- [ ] **Step 12: Review (rule 12) of steps 5 to 11, their two commits and the fixes of step 4a's review, report to the user, and go on to Task 9.2**

---

### Task 9.2: Decision 8's check reads a command hook's `shell` and `powershell` keys, and pins the accepted `hooks/run-hook.cmd` (spec item 4)

Only after Task 9.1. The user's decisions of 2026-12-18 (spec, decision 8, as amended): a command hook's `shell` key "must name a shell by its name, not by a path"; a `shell` key of `powershell` is a case not handled (the user's decision of 2026-12-18; choice 21); its `powershell` key is accepted, since Claude Code 2.1.337 ignores it (fact 11); and `hooks/run-hook.cmd`, reviewed that day and accepted by the user unpatched (spec at `276a771`; Task 9, step 2), is pinned again by its sha256, `3facdb14c66696caeb49aa2e4ef7cac52a5f6dd54ede160e1239452d3c44cdf4`. Two commits: the test, then the check, both reviewed at step 8 (rule 12; the user's decision of 2026-12-18). As from Task 5 on, the code below is the plan's draft: the implementer owns the code, and the checks, with their expected outcomes, are what must hold. This task's green, decision 8's check test, is the first build of the 15 plugins at the new revisions, each through the check (order note).

**Files:**
- Modify: `scripts/test-plugin-programs.nix`, `scripts/test-plugin-programs.sh` (group 9's plants; superpowers as the control of the case that passes)
- Modify: `claude-code/check-plugin-programs.sh` (its rule 6, the `shell` key; the `powershell` key; the pin of `hooks/run-hook.cmd`)
- Modify: `scripts/check-plugin-sources.sh` (its pin of decision 8's check, choice 28)
- Throwaway: `$M/work/p2-mutate-check.sh`, with its copies `$M/work/p2-check-plugin-programs.sh.committed`, `$M/work/p2-test-plugin-programs.sh.committed` and their `.mutated` (step 7)

- [ ] **Step 1: The test: six plants of a hook's `shell` key, and superpowers as the control of the case that passes**

In `scripts/test-plugin-programs.nix`, after group 8 (choice 25):
```nix
    # 9. A command hook's shell key (the user's decisions of 2026-12-18; the check's rule 6): a path is a break;
    # powershell, a string that is not a shell's name, and a value that is not a string, are cases not handled;
    # another shell's name passes, so beside another refusal it adds neither a break nor a case not handled (a plant
    # must be refused, and the test reports a line of a kind only when the plant expects none of that kind). The real
    # superpowers, whose SessionStart hook has "shell": "bash" and a powershell key, passes; test-plugin-programs.sh
    # checks that it still has them.
    i9-shell-path = {
      host = "code-simplifier";
      files."hooks/hooks.json" = hooksFile "PreToolUse" { type = "command"; command = "true"; shell = "/bin/bash"; };
      breaks = [ { where = "hooks/hooks.json"; needles = [ "key shell" "/bin/bash" ]; } ];
    };
    i9-shell-not-name = {
      host = "commit-commands";
      files."hooks/hooks.json" = hooksFile "PreToolUse" { type = "command"; command = "true"; shell = "bash -e"; };
      notHandled = [ { where = "hooks/hooks.json"; needles = [ "key shell" "bash -e" ]; } ];
    };
    i9-shell-not-string = {
      host = "pr-review-toolkit";
      files."hooks/hooks.json" = hooksFile "PreToolUse" { type = "command"; command = "true"; shell = [ "bash" ]; };
      notHandled = [ { where = "hooks/hooks.json"; needles = [ "key shell" "not a string" ]; } ];
    };
    i9-shell-name-and-break = {
      host = "code-review";
      files."hooks/hooks.json" = hooksFile "PreToolUse" (shHook // { shell = "zsh"; });
      breaks = [ { where = "hooks/hooks.json"; needles = [ "/bin/sh" ]; } ];
    };
    i9-shell-name-and-key = {
      host = "claude-code-setup";
      files."hooks/hooks.json" = hooksFile "PreToolUse" { type = "command"; command = "true"; shell = "pwsh"; plantedKey = 1; };
      notHandled = [ { where = "hooks/hooks.json"; needles = [ "plantedKey" ]; } ];
    };
    i9-shell-powershell = {
      host = "claude-md-management";
      files."hooks/hooks.json" = hooksFile "PreToolUse" { type = "command"; command = "true"; shell = "powershell"; };
      notHandled = [ { where = "hooks/hooks.json"; needles = [ "key shell" "PowerShell would read" ]; } ];
    };
```
Its head comment's "(two for the last)" becomes "(two for i8-two-refusals)". In `scripts/test-plugin-programs.sh`, `expected_plugins=15 expected_plants=59` becomes `expected_plugins=15 expected_plants=65`, and in the plugins' loop, after the block of huggingface-skills, in the branch where the plugin built, the control of superpowers (the user's decision of 2026-12-18; choice 25):
```bash
    if [ "$n" = superpowers ]; then
      # The case of rule 6 and of the powershell key that passes: without it, nothing tests that case.
      sp_keys='[.hooks[]?[]?.hooks[]? | select(type == "object" and .type == "command" and .shell == "bash" and has("powershell"))] | length > 0'
      jq -e "$sp_keys" "$output/hooks/hooks.json" >/dev/null 2>&1 \
        || could_not_run "superpowers' hooks/hooks.json has no command hook with \"shell\": \"bash\" and a powershell key: it no longer tests the case of these keys that passes"
      echo "    control: superpowers has a command hook with \"shell\": \"bash\" and a powershell key"
    fi
```
Its head comment gains, after the sentence on huggingface-skills' two readings:
```
#   superpowers is the control of a command hook's shell and powershell keys (the check's rule 6): its command hook
#   with "shell": "bash" and a powershell key, which must be there (COULD NOT RUN otherwise), passes.
```
The planner ran the control's `jq` on 2026-12-18: status 0 on superpowers' `hooks/hooks.json` at the new revision; status 1 on copies without the `powershell` key, with `"shell": "sh"`, and without the `shell` key; status 2 on a file that does not exist. Every status but 0 is COULD NOT RUN. Then:
```bash
R=/home/francois/Devel/nix/dothome
bash -n "$R/scripts/test-plugin-programs.sh" && echo "syntax ok"
nix-instantiate --parse "$R/scripts/test-plugin-programs.nix" >/dev/null && echo "parses"
```
Expected: `syntax ok`, `parses`.

- [ ] **Step 2: Red: the test on the committed check (heavy, in the background)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: decision 8's check test, red (80 small builds)" --eta 15 --uses cpu -- "$R/scripts/run-check.sh" "$L" "red: decision 8's check does not read a hook's shell and powershell keys yet" --expect 1 --expect-text "WRONG: plugins.superpowers" -- "$R/scripts/test-plugin-programs.sh"
```
Run the second command with Bash `run_in_background: true`, and wait for its notification.

Expected:
1. 14 "ok: plugins.… passes decision 8's check, and its output is the tree it checked" lines: ralph-loop and plugin-dev as Task 9.1's copies, huggingface-skills as the root of its input. Then "WRONG: plugins.superpowers: it does not build", after the check's three lines for superpowers' copy: its SessionStart hook's keys `powershell` and `shell` (keys the check does not know), and `hooks/run-hook.cmd` (the pinned file changed, now `3facdb14…`), each a case not handled. The control of superpowers (step 1) is not reached: it reads the built plugin.
2. The 59 plants of groups 1 to 8 refused, each "ok: checked.… refused, named with its kind of line", and `checked.i9-shell-name-and-key` too: its not-handled line for `plantedKey` is there, and the committed check's other not-handled line, for the key `shell`, is not reported, since the plant expects cases not handled.
3. WRONG for five new plants: `checked.i9-shell-path` (no break line holds `["key shell","/bin/bash"]`, and a not-handled line), `checked.i9-shell-not-name` (no not-handled line holds `["key shell","bash -e"]`), `checked.i9-shell-not-string` (none holds `["key shell","not a string"]`), `checked.i9-shell-name-and-break` (a not-handled line, the key `shell`) and `checked.i9-shell-powershell` (none holds `["key shell","PowerShell would read"]`): the committed check reads the key only as one it does not know.
4. FAIL "6 problem(s) with decision 8's check", `as expected`, and `heavy-job: done, status 0`.

- [ ] **Step 3: Commit the test**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add scripts/test-plugin-programs.nix scripts/test-plugin-programs.sh
git -C "$R" diff --cached --stat; git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: decision 8's check test, a command hook's shell key

The user's decisions of 2026-12-18 (design, decision 8, as amended): a command hook's shell key must name a
shell by its name, not by a path, and powershell is a case not handled. Six plants: a path (a break); a
string that is not a shell's name, a value that is not a string, and powershell (cases not handled); a
shell's name beside a break and beside an unknown key, where it must add no line. The real superpowers,
whose SessionStart hook has \"shell\": \"bash\" and a powershell key, must pass, and the test checks that it
still has them. Red on the committed check (phase 2 plan, Task 9.2, step 2).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: ` M scripts/test-plugin-programs.nix` and ` M scripts/test-plugin-programs.sh` only; the stat names those two; no `--summary` line; nothing between the last porcelain command and `porcelain-end`.

- [ ] **Step 3a: No review here (rule 12, the user's decision of 2026-12-18): steps 1 to 3 are reviewed at step 8; go on to step 4**

- [ ] **Step 4: The check: the two keys, the pin; then `check-plugin-sources.sh`'s pin of the check**

In `claude-code/check-plugin-programs.sh` (choices 21 and 22):
1. In the jq list `hook_keys`, the command hook's keys gain `"shell"` and `"powershell"`:
   ```
     command: ["type", "command", "if", "shell", "powershell", "timeout", "onFailure", "statusMessage", "once", "async",
       "asyncRewake", "holdsTools", "rewakeMessage", "rewakeSummary", "cloud"],
   ```
2. In `hooks_object`, after the record of a command hook's command, one more record for its `shell` key (a new kind, `shell`):
   ```
                        else nh($hw; "a command hook whose command is not a string, a shape this check does not read") end),
                       (if $hook.type != "command" or ($hook | has("shell") | not) then empty
                        elif ($hook.shell | type) == "string" then rec("shell"; $hw; $hook.shell)
                        else nh($hw + ": key shell"; "a shell key that is not a string, a shape this check does not read") end)
   ```
   in place of the line that ends that record (`… a shape this check does not read") end)`), and the comment above `LIB` lists the new kind: "shell (a command hook's shell key; the text is its value)".
3. In `records`, after the `hook)` line: `      shell) check_shell "$where" "$text" ;;`, and before `records`:
   ```bash
   # Rule 6: check_shell WHERE VALUE, the shell key of a command hook. A path is a break; powershell is a case not
   # handled (the user's decision of 2026-12-18); another shell's name passes; any other string is a case not handled.
   check_shell() {
     case $2 in
       */*) brk "$1: key shell" "its shell key $(shown "$2") names a shell by a path, not by its name"; return 0 ;;
       powershell) not_handled "$1: key shell" "its shell key is powershell: PowerShell would read the command, and this check reads commands as bash does"; return 0 ;;
       '' | [!A-Za-z0-9]* | *[!A-Za-z0-9._+-]*) ;;
       *) return 0 ;; # a shell's name
     esac
     not_handled "$1: key shell" "its shell key is \"$(shown "$2")\", not a shell's name: a word of letters, digits, ., _, + and - that starts with a letter or a digit"
   }
   ```
   The ranges are bash's, which are ASCII whatever the locale (`globasciiranges`, on by default since bash 5.0): `zsé` is not a name in the build's C locale, nor in `fr_FR.UTF-8`.
4. The pin, with its comment:
   ```bash
   # The named files of rule 3: NAME:RELPATH and the sha256 each is pinned to (superpowers' at 522986da, reviewed on
   # 2026-12-18 against decision 8, a break by the letter that the user accepted unpatched: design, decision 8, and
   # the review saved as ~/.local/state/claude-code-plugins-migration/reference/phase-2/run-hook-precheck-1218.md).
   pinned() {
     case $NAME:$1 in
       superpowers:hooks/run-hook.cmd) echo 3facdb14c66696caeb49aa2e4ef7cac52a5f6dd54ede160e1239452d3c44cdf4 ;;
     esac
   }
   ```
5. The rules in the head comment: rule 3's named file is "pinned by its sha256 (at superpowers' 522986da, accepted by the user after its review of 2026-12-18)"; rule 5 adds that a command hook's `shell` and `powershell` keys are known; and a new rule after rule 5:
   ```
   # 6. A command hook's shell key (Claude Code 2.1.337's schema: "Shell interpreter. 'bash' uses your $SHELL
   #    (bash/zsh/sh); 'powershell' uses pwsh."): a shell's name passes, whatever the name (a word of letters, digits,
   #    ., _, + and - that starts with a letter or a digit), except powershell; a value that holds a / is a break (a
   #    shell named by a path); powershell, any other string, and a value that is not a string, are cases not
   #    handled. The command is read as bash reads it (rule 2): Claude Code 2.1.337 runs it through /bin/sh -c, bash
   #    here, for every value but powershell, under which PowerShell would read it, so this check cannot tell what
   #    would run (the user's decision of 2026-12-18). Its powershell key, the command for Windows, is accepted
   #    whatever it holds: Claude Code 2.1.337 drops it unread (the user's decisions of 2026-12-18).
   ```
Then the red of `check-plugin-sources.sh`'s pin of the check (choice 28), the pin, and its green:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; S=$R/scripts/check-plugin-sources.sh
bash -n "$R/claude-code/check-plugin-programs.sh" && echo "syntax ok"
"$R/scripts/run-check.sh" "$L" "red: check-plugin-sources.sh was read against the check before this change" --expect 2 --expect-text "the one this script was read against" -- "$S" engines "$P2/trees-new.map" 2.1.337
sha256sum "$R/claude-code/check-plugin-programs.sh"
```
Expected: `syntax ok`; COULD NOT RUN "decision 8's check, …/claude-code/check-plugin-programs.sh, has sha256 <the new one>, not a00ebea1…, the one this script was read against. Read again against it: …", then `as expected`; then the new sha256.

The places that COULD NOT RUN names were read again against this change: it reads one more key of a command hook, in `hooks/hooks.json` and the other hooks the check reads, and no other file; it does not change which JSON files, which markdown files or which `#!/usr/bin/env` lines are read, nor the markdown reading, nor where a front matter starts. In `scripts/check-plugin-sources.sh`, `CHECK_SHA256` becomes that new sha256, and its comment's last sentence, "Phase 2 keeps the check as it is; phase 3 changes it.", becomes "Phase 2 changed it once, at its Task 9.2 (a command hook's shell and powershell keys, and the pin of hooks/run-hook.cmd), which none of these places reads; phase 3 changes it." Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; S=$R/scripts/check-plugin-sources.sh
bash -n "$S" && echo "syntax ok"
"$R/scripts/run-check.sh" "$L" "item 4 (decision 8): check-plugin-sources.sh pins the changed check" -- "$S" engines "$P2/trees-new.map" 2.1.337
```
Expected: `syntax ok`, then the output of Task 7, step 5, Expected 2: 14 "ok" lines and the two information lines, then PASS.

The planner ran this draft of the check on 2026-12-18, outside the build, in the C locale and in `fr_FR.UTF-8`, with the same results: on superpowers' new folder (one break, `hooks/session-start`, and no case not handled); on a copy whose `hooks/session-start` was patched (PASS); and on planted hooks files. `bash`, `zsh`, `sh`, `pwsh`, `PowerShell`, `POWERSHELL`, `ksh93` and `python3.12` passed; `powershell` was the case not handled of its own line ("its shell key is powershell: PowerShell would read the command, …"), and `powershell ` with a trailing blank the case not handled naming the value; `/bin/bash` and `bash/x` were breaks; `bash -e`, the empty string, `-x`, `$(x)`, `zsé`, `É`, `C:\pwsh.exe` and a value with a line break were cases not handled, each naming the value; `["bash"]` and `5` were the case not handled of a value that is not a string; and a prompt hook with a `shell` key was the case not handled of an unknown key. The six plants of step 1, their hooks files made by `nix eval` from the drafts above, were read with the test's own reading of a plant's log (its `read_plant`): on the committed check, the five WRONG of step 2 and `i9-shell-name-and-key` ok; on the draft, all six ok; under the mutations `name-refused` and `name-break` of step 7, the WRONG step 7 names, and under `shell-path` and `powershell-passes`, `i9-shell-path` and `i9-shell-powershell` built, the check not refusing them; under each mutation, the other plants were ok.

- [ ] **Step 5: Green: decision 8's check test (heavy, in the background)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: decision 8's check test, green (80 small builds)" --eta 15 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 4 (decision 8): decision 8's check test on the new revisions" -- "$R/scripts/test-plugin-programs.sh"
```
Run the second command with Bash `run_in_background: true`, and wait for its notification.

Expected: the 15 plugins pass, superpowers' PASS line among them ("PASS: superpowers: decision 8 holds: …, 1 hook command(s), …"), followed by "control: superpowers has a command hook with "shell": "bash" and a powershell key", and the 65 plants are refused. Then PASS "the 15 plugins pass decision 8's check (…), and the 65 plants are refused, each named with its kind of line (…)", and `heavy-job: done, status 0`.

- [ ] **Step 6: Commit the check and its pin**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add claude-code/check-plugin-programs.sh scripts/check-plugin-sources.sh
git -C "$R" diff --cached --stat; git -C "$R" diff --cached --summary
git -C "$R" commit -m "claude-code/check-plugin-programs.sh: a command hook's shell and powershell keys; run-hook.cmd pinned again

The user's decisions of 2026-12-18 (design, decision 8, as amended): a command hook's shell key passes when
it names a shell by its name, powershell excepted, is a break when it names a shell by a path, and is a case
not handled when it is powershell (PowerShell would read the command, which this check cannot read), another
string, or not a string; its powershell key is accepted, since Claude Code 2.1.337 drops it unread;
superpowers' hooks/run-hook.cmd at 522986da, reviewed against decision 8 and accepted by the user unpatched,
is pinned again (3facdb14). check-plugin-sources.sh's pin of the check moves with it (phase 2 plan, Task 9.2).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: ` M claude-code/check-plugin-programs.sh` and ` M scripts/check-plugin-sources.sh` only; the stat names those two; no `--summary` line (both stay executable); nothing between the last porcelain command and `porcelain-end`.

- [ ] **Step 7: Six TEMPORARY mutations, five of the check and one of the test's control (heavy, in the background)**

As in Task 9.1, step 11: each mutation TEMPORARILY disables one part of the committed check, or the committed test's control of superpowers, runs the test, which must FAIL (COULD NOT RUN for the control), and restores the committed file in a `trap`. The anchors are whole lines of the committed files (the script names the committed lines where they differ from the drafts; `awk` refuses, status 3, an anchor that is not there exactly once). Write `$M/work/p2-mutate-check.sh`:
```bash
#!/usr/bin/env bash
# TEMPORARY mutations of decision 8's check and of its test's control (phase 2 plan, Task 9.2). Each one disables one
# part, runs the test, which must FAIL (COULD NOT RUN for the control), and restores the committed file whatever
# happens. The production file must come back byte-identical to the commit.
#   shell-path         a shell key that holds a / is no longer a break
#   name-refused       a shell's name no longer passes: it is a case not handled
#   name-break         a shell's name is a break
#   powershell-passes  a shell key of powershell passes, as a shell's name
#   no-powershell      the powershell key is no longer a known key
#   control-gone       the test's control of superpowers looks for "shell": "zsh", which superpowers does not have
set -euo pipefail
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
usage='usage: p2-mutate-check.sh shell-path|name-refused|name-break|powershell-passes|no-powershell|control-gone'
[ $# -eq 1 ] || { echo "$usage" >&2; exit 2; }
rel=claude-code/check-plugin-programs.sh expect=1
case $1 in
  shell-path)
    old='    */*) brk "$1: key shell" "its shell key $(shown "$2") names a shell by a path, not by its name"; return 0 ;;'
    new='    */*) return 0 ;; # TEMPORARY mutation'; want='checked.i9-shell-path' ;;
  name-refused)
    old="    *) return 0 ;; # a shell's name"
    new='    *) ;; # TEMPORARY mutation'; want='checked.i9-shell-name-and-break' ;;
  name-break)
    old="    *) return 0 ;; # a shell's name"
    new='    *) brk "$1: key shell" "TEMPORARY mutation"; return 0 ;;'; want='checked.i9-shell-name-and-key' ;;
  powershell-passes)
    old='    powershell) not_handled "$1: key shell" "its shell key is powershell: PowerShell would read the command, and this check reads commands as bash does"; return 0 ;;'
    new='    powershell) return 0 ;; # TEMPORARY mutation'; want='checked.i9-shell-powershell' ;;
  no-powershell)
    old='  command: ["type", "command", "if", "shell", "powershell", "timeout", "onFailure", "statusMessage", "once", "async",'
    new='  command: ["type", "command", "if", "shell", "timeout", "onFailure", "statusMessage", "once", "async", # TEMPORARY mutation'
    want='WRONG: plugins.superpowers' ;;
  control-gone)
    rel=scripts/test-plugin-programs.sh expect=2
    old="      sp_keys='[.hooks[]?[]?.hooks[]? | select(type == \"object\" and .type == \"command\" and .shell == \"bash\" and has(\"powershell\"))] | length > 0'"
    new="      sp_keys='[.hooks[]?[]?.hooks[]? | select(type == \"object\" and .type == \"command\" and .shell == \"zsh\" and has(\"powershell\"))] | length > 0' # TEMPORARY mutation"
    want='it no longer tests the case of these keys that passes' ;;
  *) echo "$usage" >&2; exit 2 ;;
esac
f="$R/$rel" bak="$M/work/p2-${rel##*/}.committed" mutated="$M/work/p2-${rel##*/}.mutated"
cp "$f" "$bak"
trap 'cp "$bak" "$f"; if git -C "$R" diff --quiet -- "$rel"; then echo "restored: $rel equals the commit"; else echo "RESTORE FAILED: $rel differs from the commit" >&2; fi' EXIT
awk -v old="$old" -v new="$new" '$0 == old { print new; n++; next } { print } END { exit (n == 1 ? 0 : 3) }' "$bak" >"$mutated"
cp "$mutated" "$f"
echo "planted lines: $(grep -c 'TEMPORARY mutation' "$f")"
"$R/scripts/run-check.sh" "$M/phase-2.log" "mutation $1: decision 8's check test with a part of the check or of its control TEMPORARILY disabled" --expect "$expect" --expect-text "$want" -- "$R/scripts/test-plugin-programs.sh"
```
`cp` onto the existing file keeps its mode, so the file stays executable through the mutation and after the restore; the trap's `git diff --quiet` sees a mode change too. The planner ran this script on 2026-12-18 in a scratch git repository holding the drafts of steps 1 and 4, with a stand-in `run-check.sh`: each of the six planted one line and restored its file to the commit, a wrong argument gave the usage line (status 2), and an anchor taken out of the committed file stopped it with status 3, the file restored. Then run the six mutations in this order, each `heavy-job run` line with Bash `run_in_background: true`, each only after the one before has ended:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/p2-mutate-check.sh"; bash -n "$M/work/p2-mutate-check.sh" && echo "syntax ok"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: decision 8's check, TEMPORARY mutation shell-path" --eta 15 --uses cpu -- "$M/work/p2-mutate-check.sh" shell-path
```
Then the same `heavy-job run` line for each of `name-refused`, `name-break`, `powershell-passes`, `no-powershell` and `control-gone`, with `m` set to it:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; m=name-refused
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: decision 8's check, TEMPORARY mutation $m" --eta 15 --uses cpu -- "$M/work/p2-mutate-check.sh" "$m"
```
After the last:
```bash
R=/home/francois/Devel/nix/dothome
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. `syntax ok`.
2. `shell-path`: `planted lines: 1`; "WRONG: checked.i9-shell-path (on code-simplifier): it built; the check did not refuse it"; FAIL "1 problem(s) with decision 8's check", `as expected`, `restored: claude-code/check-plugin-programs.sh equals the commit`, and `heavy-job: done, status 0`.
3. `name-refused`: `planted lines: 1`; "WRONG: plugins.superpowers: it does not build", after the check's line "…: key shell: not handled by this check yet (its shell key is "bash", not a shell's name: …)"; "WRONG: checked.i9-shell-name-and-break (on code-review): a not-handled line: …"; FAIL "2 problem(s) with decision 8's check", `as expected`, the `restored:` line, and `heavy-job: done, status 0`. `checked.i9-shell-name-and-key` and the plants on superpowers, which expect cases not handled or replace its hooks file, are still refused as before.
4. `name-break`: `planted lines: 1`; "WRONG: plugins.superpowers: it does not build", after the check's line "…: key shell: TEMPORARY mutation"; WRONG, "a break line: …", for `checked.i9-shell-name-and-key` (on claude-code-setup) and for the two plants on superpowers that expect only cases not handled, `checked.i7-agent-frontmatter-shell` and `checked.i7-run-hook-changed`; FAIL "4 problem(s) with decision 8's check", `as expected`, the `restored:` line, and `heavy-job: done, status 0`.
5. `powershell-passes`: `planted lines: 1`; "WRONG: checked.i9-shell-powershell (on claude-md-management): it built; the check did not refuse it"; FAIL "1 problem(s) with decision 8's check", `as expected`, the `restored:` line, and `heavy-job: done, status 0`. superpowers, whose `shell` is `bash`, and the other plants are as at step 5.
6. `no-powershell`: `planted lines: 1`; "WRONG: plugins.superpowers: it does not build", after the check's line "…: key powershell: not handled by this check yet …". The plants on superpowers expect cases not handled or replace its hooks file, so they are still refused as before; FAIL "1 problem(s) with decision 8's check", `as expected`, the `restored:` line, and `heavy-job: done, status 0`.
7. `control-gone`: `planted lines: 1`; the plugins' lines as at step 5 up to superpowers' PASS line, then "COULD NOT RUN: superpowers' hooks/hooks.json has no command hook with "shell": "bash" and a powershell key: it no longer tests the case of these keys that passes", `as expected`, `restored: scripts/test-plugin-programs.sh equals the commit`, and `heavy-job: done, status 0`. The test script is part of no derivation, so the derivations are step 5's, already built.
8. Nothing between the porcelain command and `porcelain-end`.

`RESTORE FAILED`, or a mutation whose outcome is not `as expected`, stops the work and goes to the user (rule 3).

- [ ] **Step 8: Review (rule 12) of steps 1 to 7 and their two commits, report to the user, and go on to Task 9a**

---

### Task 9a: The security-guidance checks, red on the upstream folder (spec items 3 and 5)

**Files:**
- Create: `scripts/lib/sg-texts.py`, `scripts/lib/hook-metrics.py`, `scripts/check-security-guidance.sh`, `scripts/check-commit-review.sh`
- Throwaway: `$M/work/p2-hook-python` (a link to the hook Python, kept to the end of the phase); `$M/work/p2-make-review-repo.sh` and `$M/work/p2-review-fixture.sh` (kept: Task 14 uses the first); the control folders of steps 7 and 9, removed in those steps.

These checks run hooks with a scratch `HOME`, state folder and data folder. A hook that could reach a model runs under `unshare -rn` (no network) and, where it has a key, with a closed API port; both are for safety. The one key is the dummy key of `stop-gate`: it gets the Stop hook past its no-credentials exit (skip reason 3), which comes before the switch that check is about. No model is called. `stop-gate` also gives the hook a stand-in `claude_agent_sdk`, so that upstream's Stop hook, which calls the SDK bootstrap before its switch when a review can run, starts no install here (fact 10), and it fails when one is started anyway.

- [ ] **Step 1: Red: the two check scripts do not exist yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "red: check-security-guidance.sh does not exist yet" --expect 127 --expect-text "scripts/check-security-guidance.sh: No such file or directory" -- "$R/scripts/check-security-guidance.sh" installs /home/francois/.claude/plugins/data
"$R/scripts/run-check.sh" "$L" "red: check-commit-review.sh does not exist yet" --expect 127 --expect-text "scripts/check-commit-review.sh: No such file or directory" -- "$R/scripts/check-commit-review.sh" "$M/work/p2-review-fixtures/ok" p2-fixture-session
```
Expected: status 127 twice, each time `as expected`.

- [ ] **Step 2: Build the hook Python (heavy-job; mostly a download)**

This Python is built the way Task 9c gives it to the derivation, home-manager's `python3` with `claude-agent-sdk` (fact 12), here from dothome's own home configuration; Task 10 checks the one the system configures. Run the `heavy-job run` line with Bash `run_in_background: true`.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: the Python with claude-agent-sdk for security-guidance's hooks" --eta 3 --uses cpu -- nix build --impure --out-link "$M/work/p2-hook-python" --expr "(builtins.getFlake \"git+file://$R\").homeConfigurations.fcaddet.pkgs.python3.withPackages (ps: [ ps.claude-agent-sdk ])"
```
Then:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
PYENV=$(readlink -f "$M/work/p2-hook-python"); echo "$PYENV"
env -i "$PYENV/bin/python3" -c 'import sys, importlib.metadata as m; import claude_agent_sdk; print(sys.version.split()[0], m.version("claude-agent-sdk"))'
```
Expected: `heavy-job: done, status 0`; a `/nix/store/…-python3-3.14.10-env` path; then `3.14.10 0.2.180`.

It reads the working tree (no `?rev=`); no commit is named because this Python serves only the red runs and controls of steps 6 and 7.

- [ ] **Step 3: Write `scripts/lib/sg-texts.py`**

It is run through a plugin's own `hooks/sg-python.sh`, never by its path, so it is not executable.
```python
#!/usr/bin/env python3
"""The findings texts of a security-guidance copy, as its own Python loads them (dothome, design decision 12).

Usage: sg-texts.py PLUGIN [UPSTREAM CHOICE]
Run it through PLUGIN's own hooks/sg-python.sh, so that the modules load in the Python the hooks use. It checks:
  - llm._format_vulns_guidance and review_api.format_findings, called on a sample finding, give the new preamble and
    none of the old texts;
  - security_reminder_hook.CONTINUATION_SUFFIX is the new text after a blank line, and NO_EDIT_RECORD_NOTE ends with
    the new sentence;
  - no string constant in the compiled code of hooks/*.py, nested functions included, holds an old text;
  - in hooks/hooks.json, the 6 rewakeMessage values are the new text and no string holds an old text;
  - with UPSTREAM and CHOICE: hooks/hooks.json equals UPSTREAM's with every rewakeMessage replaced and the prompt hook
    kept (keep), dropped (drop) or given CHOICE seconds.
The last line is "sg-texts: verdict PASS" (exit 0) or "sg-texts: verdict FAIL" (exit 1). Anything else, such as a
module that does not import, ends with "sg-texts: could not run: ..." (exit 2).
"""
import json
import os
import sys

# The new text, from the design (decision 12); kept apart from claude-code/security-guidance-patch.py on purpose, so
# that a wrong text in the patch cannot pass.
NEW = ("Report these findings to the user now, each with its file, line, what it claims and your reading of it. "
       "Do not change any code or any commit to address them unless the user asks you to. "
       "Then continue with the user's original request, or keep waiting for their reply.")
NEW_PREAMBLE = "The following issues were flagged by automated security review. " + NEW[:-1] + ":"
NEW_NOTE_END = " If it is your change, report it the same way and do not fix it unless the user asks you to."
OLD = ("Address each, or briefly note",
       "briefly note why it doesn't apply",
       "Valid reasons to proceed without changes",
       "Do not dismiss findings solely",
       "address or acknowledge the findings",
       "After addressing or acknowledging this finding",
       "handle the finding as usual",
       "supplementary feedback, not a replacement",
       "This is supplementary, not a replacement")
SAMPLE = [{"filePath": "app.py", "severity": "high", "category": "command_injection",
           "vulnerableCode": "subprocess.run(cmd, shell=True)", "fix": "Pass a list of arguments."}]


def constants(code):
    for c in code.co_consts:
        if isinstance(c, str):
            yield c
        elif isinstance(c, (tuple, frozenset)):
            yield from (x for x in c if isinstance(x, str))
        elif hasattr(c, "co_consts"):
            yield from constants(c)


def strings(value):
    if isinstance(value, str):
        yield value
    elif isinstance(value, dict):
        for k, v in value.items():
            yield k
            yield from strings(v)
    elif isinstance(value, list):
        for v in value:
            yield from strings(v)


def rewakes(data):
    return [h["rewakeMessage"] for groups in data["hooks"].values() for g in groups for h in g["hooks"]
            if "rewakeMessage" in h]


def expected(upstream, choice):
    d = json.loads(json.dumps(upstream))
    for groups in d["hooks"].values():
        for g in groups:
            for h in g["hooks"]:
                if "rewakeMessage" in h:
                    h["rewakeMessage"] = NEW
    if choice == "drop":
        del d["hooks"]["UserPromptSubmit"]
    elif choice != "keep":
        for g in d["hooks"]["UserPromptSubmit"]:
            for h in g["hooks"]:
                h["timeout"] = int(choice)
    return d


def main():
    args = sys.argv[1:]
    if len(args) not in (1, 3):
        raise ValueError("usage: sg-texts.py PLUGIN [UPSTREAM CHOICE]")
    hooks = os.path.join(args[0], "hooks")
    sys.path.insert(0, hooks)
    import llm
    import review_api
    import security_reminder_hook as srh
    wrong = []

    def report(ok, what):
        print(("ok: " if ok else "WRONG: ") + what)
        if not ok:
            wrong.append(what)

    for name, fn in (("llm._format_vulns_guidance", llm._format_vulns_guidance),
                     ("review_api.format_findings", review_api.format_findings)):
        text = fn(SAMPLE)
        report(NEW_PREAMBLE in text, name + " gives the new preamble")
        old = [o for o in OLD if o in text]
        report(not old, name + " gives none of the old texts" + (": " + "; ".join(old) if old else ""))
    report(srh.CONTINUATION_SUFFIX == "\n\n" + NEW, "CONTINUATION_SUFFIX is the new text after a blank line")
    report(srh.NO_EDIT_RECORD_NOTE.endswith(NEW_NOTE_END), "NO_EDIT_RECORD_NOTE ends with the new sentence")
    found = []
    for f in sorted(os.listdir(hooks)):
        if f.endswith(".py"):
            p = os.path.join(hooks, f)
            with open(p, encoding="utf-8") as fh:
                code = compile(fh.read(), p, "exec")
            found += ["%s: %s" % (f, o) for o in OLD if any(o in s for s in constants(code))]
    report(not found, "no string constant of hooks/*.py holds an old text" + (": " + "; ".join(found) if found else ""))
    with open(os.path.join(hooks, "hooks.json"), encoding="utf-8") as fh:
        data = json.load(fh)
    r = rewakes(data)
    report(len(r) == 6 and all(x == NEW for x in r),
           "hooks.json: the rewakeMessage values are the new text (%d found, %d new, 6 expected)"
           % (len(r), sum(x == NEW for x in r)))
    old = [o for o in OLD if any(o in s for s in strings(data))]
    report(not old, "hooks.json holds none of the old texts" + (": " + "; ".join(old) if old else ""))
    if len(args) == 3:
        with open(os.path.join(args[1], "hooks", "hooks.json"), encoding="utf-8") as fh:
            upstream = json.load(fh)
        report(data == expected(upstream, args[2]),
               "hooks.json equals upstream's with the new texts and the prompt hook choice " + args[2])
    print("sg-texts: verdict " + ("FAIL" if wrong else "PASS"))
    return 1 if wrong else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as e:
        print("sg-texts: could not run: %s: %s" % (type(e).__name__, e))
        sys.exit(2)
```
Then (the parse writes no cache file):
```bash
R=/home/francois/Devel/nix/dothome
python3 -I -c 'import ast, sys; ast.parse(open(sys.argv[1], encoding="utf-8").read()); print("syntax ok")' "$R/scripts/lib/sg-texts.py"
```
Expected: `syntax ok`.

- [ ] **Step 4: Write `scripts/lib/hook-metrics.py`**

```python
#!/usr/bin/env python3
"""The metrics that hooks reported, read from the hook-result entries of a Claude Code debug file (claude --debug-file).

Usage: hook-metrics.py DEBUG_FILE
The file holds one entry per line, "<time> [<LEVEL>] <message>"; a message that spans several lines is stored as one
JSON string, which is decoded first. Claude Code logs each command hook's result, whether the hook ran in the
foreground or in the background, as the message "Hook <name> (<event>) <outcome>:", with " status code N" after the
colon when the outcome is "error" and the exit code is known; then, when there is output, a newline and the output:
the hook's stdout alone, or a "stdout:" part and a "stderr:" part (plan fact 11). Rows, one per line, in file order:
- "hook LINE LEVEL EVENT OUTCOME CODE METRICS" for each line of a hook's stdout that is a JSON object with a "metrics"
  object; CODE is the status code or "-", METRICS the metrics object as JSON with its keys sorted;
- "hidden LINE LEVEL" for an entry the log wrote as "[hidden for privacy]";
- "too-long LINE LEVEL EVENT OUTCOME" for a result whose output the log replaced by "output not logged: it has N
  characters";
- "unparsed LINE LEVEL EVENT OUTCOME" for a line of a hook's stdout that starts with "{" and is not JSON;
- "dropped LINE LEVEL N" for the log's note that it did not write N lines before this one ("debug messages not
  logged: N since the line above", written when its writes fall over 10 s behind with over 1 MiB waiting);
- "drain-off LINE LEVEL" for the log's notice that the lines still queued at exit are dropped ("Sync exit drain off
  for this process: ...").
The rows other than "hook" are entries whose metrics, if they had any, cannot be read, or notes that entries are
missing; the checks name them. The file is split into lines at each newline only, as the log writes it, and a
carriage return before a newline is dropped. Exit 0 when the file was read, with or without rows; exit 2 when it
could not be read or the usage is wrong.
"""
import json
import re
import sys

ENTRY = re.compile(r"(\S+) \[([A-Z]+)\] (.*)")
RESULT = re.compile(r"Hook (.*) \(([A-Za-z]+)\) ([a-z_]+):(?: status code (-?[0-9]+))?")
HIDDEN = "[hidden for privacy]"
TOO_LONG = "output not logged: it has "
DROPPED = re.compile(r"debug messages not logged: ([0-9]+) since the line above, .*")
DRAIN_OFF = "Sync exit drain off for this process: "


def stdout_part(output):
    """The hook's stdout, within the output of its result message."""
    if output.startswith("stdout:\n"):
        return output[len("stdout:\n"):].split("\nstderr:\n", 1)[0]
    if output.startswith("stderr:\n"):
        return ""
    return output


def main():
    if len(sys.argv) != 2:
        print("hook-metrics: usage: hook-metrics.py DEBUG_FILE", file=sys.stderr)
        return 2
    try:
        with open(sys.argv[1], encoding="utf-8", errors="replace", newline="") as f:
            lines = f.read().split("\n")
    except OSError as e:
        print("hook-metrics: cannot read %s: %s" % (sys.argv[1], e.strerror), file=sys.stderr)
        return 2
    for number, line in enumerate(lines, 1):
        if line.endswith("\r"):
            line = line[:-1]
        entry = ENTRY.fullmatch(line)
        if entry is None:
            continue
        level, message = entry.group(2), entry.group(3)
        if message.startswith('"'):
            try:
                decoded = json.loads(message)
            except ValueError:
                decoded = None
            if isinstance(decoded, str):
                message = decoded
        if message == HIDDEN:
            print("hidden %d %s" % (number, level))
            continue
        dropped = DROPPED.fullmatch(message)
        if dropped is not None:
            print("dropped %d %s %s" % (number, level, dropped.group(1)))
            continue
        if message.startswith(DRAIN_OFF):
            print("drain-off %d %s" % (number, level))
            continue
        head, _, output = message.partition("\n")
        result = RESULT.fullmatch(head)
        if result is None:
            continue
        event, outcome, code = result.group(2), result.group(3), result.group(4) or "-"
        if output.startswith(TOO_LONG) and "\n" not in output:
            print("too-long %d %s %s %s" % (number, level, event, outcome))
            continue
        for text in stdout_part(output).split("\n"):
            text = text.strip()
            if not text.startswith("{"):
                continue
            try:
                value = json.loads(text)
            except ValueError:
                print("unparsed %d %s %s %s" % (number, level, event, outcome))
                continue
            if isinstance(value, dict) and isinstance(value.get("metrics"), dict):
                print("hook %d %s %s %s %s %s" % (number, level, event, outcome, code,
                                                  json.dumps(value["metrics"], sort_keys=True)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/scripts/lib/hook-metrics.py"
python3 -I -c 'import ast, sys; ast.parse(open(sys.argv[1], encoding="utf-8").read()); print("syntax ok")' "$R/scripts/lib/hook-metrics.py"
```
Expected: `syntax ok`.

- [ ] **Step 5: Write `scripts/check-security-guidance.sh`**

```bash
#!/usr/bin/env bash
# The checks of security-guidance as dothome builds it (spec step 2, items 3 and 5; design decision 12). None of them
# calls a model. Hook runs get a scratch HOME and state folder.
#   check-security-guidance.sh changed UPSTREAM PLUGIN
#     PLUGIN differs from UPSTREAM in exactly the five files the patch writes (hooks/hooks.json, hooks/llm.py,
#     hooks/review_api.py, hooks/security_reminder_hook.py, hooks/sg-python.sh); no file is added or removed.
#   check-security-guidance.sh texts PLUGIN [UPSTREAM CHOICE]
#     The findings texts as PLUGIN's own Python loads them (scripts/lib/sg-texts.py, run through PLUGIN's
#     hooks/sg-python.sh): the new text of decision 12 everywhere, none of the old ones. With UPSTREAM and CHOICE,
#     hooks/hooks.json must also be UPSTREAM's with only those texts changed and the prompt hook CHOICE (keep, drop, or
#     a number of seconds).
#   check-security-guidance.sh hooks PLUGIN PYTHON_ENV CLAUDE
#     Every hook command of PLUGIN's hooks/hooks.json, run as Claude Code runs it, reaches PYTHON_ENV's python3 with
#     ENABLE_STOP_REVIEW=0, SG_AGENTIC_CLI_PATH=CLAUDE and no PYTHONPATH, and claude_agent_sdk imports there, although
#     PATH starts with planted python3.13 ... python3 and python, and PYTHONPATH holds a planted claude_agent_sdk.
#     The commands run PLUGIN's launcher on a probe that stands in for each hook script. Positive control: PYTHON_ENV's
#     python3 itself, with that PYTHONPATH, must fail with the planted error; otherwise COULD NOT RUN.
#   check-security-guidance.sh sdk-noop PLUGIN
#     hooks/ensure_agent_sdk.py, run through PLUGIN's launcher with a scratch data folder and no network, reports
#     outcome 0 (NOOP_SYSTEM: the SDK imports, nothing to install) and leaves no agent-sdk-* entry.
#   check-security-guidance.sh stop-gate PLUGIN
#     PLUGIN's Stop hook, in a scratch repository, reports skip reason 50: the end-of-turn review is off by its own
#     switch, and the hook starts no SDK install. The dummy key gets the hook past the no-credentials exit (skip reason
#     3), which comes before the switch; the absent network and the closed API port are for safety only. Upstream's
#     hook goes on past the switch. With a key, the hook also calls the SDK bootstrap before its switch (plan, fact 10):
#     where claude_agent_sdk does not import, that writes .sdk_bootstrap_spawned in the state folder and starts
#     ensure_agent_sdk.py, which would build a virtualenv. So the run gets a stand-in claude_agent_sdk (an empty package
#     on PYTHONPATH), which the patched launcher unsets with every PYTHON* variable, and FAIL when that file appears.
#   check-security-guidance.sh installs ROOT...
#     No agent-sdk-* entry anywhere under the ROOTs (searched recursively). A ROOT that does not exist is reported.
#   check-security-guidance.sh first-session DIR ROOT...
#     The first session after the switch ran both install paths, and spawned no install. DIR holds start (touched just
#     before the session), debug.txt (claude --debug-file) and sg-log.txt (SECURITY_GUIDANCE_DEBUG_LOG). PASS when
#     the hook results of debug.txt (lib/hook-metrics.py) hold the end of the SessionStart hook ensure_agent_sdk.py
#     (its metrics with sdk_bootstrap) with outcome 0 (NOOP_SYSTEM), sg-log.txt shows the PostToolUse hook run for a
#     Write, and no .sdk_bootstrap_spawned under the ROOTs is newer than start (the file the PostToolUse hook touches
#     before it starts an install). Without the evidence of either hook: COULD NOT RUN, which also names the entries
#     whose metrics cannot be read (hidden, cut or dropped by the log, or in a debug.1.txt left by a rotation), if any.
#   check-security-guidance.sh configured FLAKE_ATTR CHOICE
#     FLAKE_ATTR (a programs.claude-code.plugins.security-guidance) evaluates to the derivation of
#     claude-code/security-guidance.nix, with its prompt hook set to CHOICE. Its name is not enough to tell: phase 1's
#     check around the upstream folder is named the same. The patched derivation is the one whose passthru has
#     hookPython, claude and promptHook; a value without one of them is a FAIL. Nothing is built.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

BASE_PATH="/etc/profiles/per-user/$(id -un)/bin:/run/current-system/sw/bin"
problems=0
ok() { echo "ok: $*"; }
bad() { echo "WRONG: $*"; problems=$((problems + 1)); }

cmd_changed() {
  [ $# -eq 2 ] || could_not_run "usage: check-security-guidance.sh changed UPSTREAM PLUGIN"
  local up=$1 pl=$2 st=0 line f
  local -a want=(hooks/hooks.json hooks/llm.py hooks/review_api.py hooks/security_reminder_hook.py hooks/sg-python.sh)
  local -A seen=()
  [ -d "$up/hooks" ] || could_not_run "no folder $up/hooks"
  [ -d "$pl/hooks" ] || could_not_run "no folder $pl/hooks"
  make_workdir
  diff -rq -- "$up" "$pl" >"$WORK/diff" 2>"$WORK/diff.err" || st=$?
  [ "$st" -le 1 ] || { sed 's/^/    /' "$WORK/diff.err" >&2; could_not_run "diff could not compare $up and $pl (status $st)"; }
  while IFS= read -r line; do
    case $line in
      "Files $up/"*" and $pl/"*" differ")
        f=${line#"Files $up/"}
        f=${f%% and *}
        seen[$f]=1 ;;
      *) bad "$line" ;;
    esac
  done <"$WORK/diff"
  for f in "${want[@]}"; do
    if [ -n "${seen[$f]:-}" ]; then
      ok "$f differs from upstream, as the patch writes it"
      unset "seen[$f]"
    else
      bad "$f is the same as upstream: the patch did not change it"
    fi
  done
  for f in "${!seen[@]}"; do bad "$f differs from upstream, and the patch does not write it"; done
  if [ "$problems" -eq 0 ]; then pass "$pl differs from $up in exactly the ${#want[@]} files the patch writes"; fi
  fail "$problems difference(s) between $up and $pl are not the patch's"
}

cmd_texts() {
  [ $# -eq 1 ] || [ $# -eq 3 ] || could_not_run "usage: check-security-guidance.sh texts PLUGIN [UPSTREAM CHOICE]"
  local pl=$1 st=0 last
  shift
  [ -r "$pl/hooks/sg-python.sh" ] || could_not_run "no $pl/hooks/sg-python.sh"
  make_workdir
  mkdir "$WORK/home" "$WORK/state"
  env -i PATH="$BASE_PATH" HOME="$WORK/home" SECURITY_WARNINGS_STATE_DIR="$WORK/state" \
    SECURITY_GUIDANCE_DEBUG_LOG="$WORK/log.txt" CLAUDE_PLUGIN_ROOT="$pl" \
    bash "$pl/hooks/sg-python.sh" "$REPO_ROOT/scripts/lib/sg-texts.py" "$pl" "$@" \
    </dev/null >"$WORK/out" 2>"$WORK/err" || st=$?
  cat "$WORK/out"
  sed 's/^/    stderr: /' "$WORK/err"
  last=$(tail -n 1 "$WORK/out")
  case "$st:$last" in
    "0:sg-texts: verdict PASS") pass "the findings texts of $pl are the new ones, as its own Python loads them" ;;
    "1:sg-texts: verdict FAIL") fail "the findings texts of $pl are not all the new ones" ;;
    *) could_not_run "sg-texts.py did not reach a verdict (status $st)" ;;
  esac
}

cmd_hooks() {
  [ $# -eq 3 ] || could_not_run "usage: check-security-guidance.sh hooks PLUGIN PYTHON_ENV CLAUDE"
  local pl=$1 pyenv=$2 claude=$3 real_py want_prefix want cmd p st=0 i=0
  [ -r "$pl/hooks/hooks.json" ] || could_not_run "no $pl/hooks/hooks.json"
  [ -r "$pl/hooks/sg-python.sh" ] || could_not_run "no $pl/hooks/sg-python.sh"
  [ -x "$pyenv/bin/python3" ] || could_not_run "no $pyenv/bin/python3"
  real_py=$(PATH="$BASE_PATH" command -v python3) || could_not_run "no python3 on $BASE_PATH to plant in front of"
  need_jq
  make_workdir
  mkdir -p "$WORK/plant-bin" "$WORK/plant-py/claude_agent_sdk" "$WORK/home" "$WORK/state" "$WORK/probe/hooks"
  # Planted interpreters, first on PATH: each marks that it ran, then runs the base PATH's python3.
  for p in python3.13 python3.12 python3.11 python3.10 python3 python; do
    printf '#!/usr/bin/env bash\nexport SG_PROBE_PLANTED=%s\nexec %q "$@"\n' "$p" "$real_py" >"$WORK/plant-bin/$p"
    chmod 755 "$WORK/plant-bin/$p"
  done
  echo 'raise RuntimeError("planted claude_agent_sdk from PYTHONPATH")' >"$WORK/plant-py/claude_agent_sdk/__init__.py"
  # Positive control: without the launcher, the planted module wins in PYTHON_ENV's python3.
  env -i PATH="$BASE_PATH" PYTHONPATH="$WORK/plant-py" "$pyenv/bin/python3" -c 'import claude_agent_sdk' \
    >"$WORK/control.out" 2>&1 || st=$?
  if [ "$st" -eq 0 ] || ! grep -q -F 'planted claude_agent_sdk from PYTHONPATH' "$WORK/control.out"; then
    sed 's/^/    /' "$WORK/control.out"
    could_not_run "control: $pyenv/bin/python3 with the planted PYTHONPATH did not fail with the planted error, so this check cannot see a PYTHONPATH that wins"
  fi
  echo "control: $pyenv/bin/python3 with the planted PYTHONPATH fails with the planted error"
  want_prefix=$(env -i PATH="$BASE_PATH" "$pyenv/bin/python3" -c 'import sys; print(sys.prefix)') \
    || could_not_run "cannot run $pyenv/bin/python3"
  if env -i PATH="$BASE_PATH" "$pyenv/bin/python3" -c 'import claude_agent_sdk' >"$WORK/sdk.out" 2>&1; then
    ok "claude_agent_sdk imports in $pyenv/bin/python3"
  else
    sed 's/^/    /' "$WORK/sdk.out"
    bad "claude_agent_sdk does not import in $pyenv/bin/python3"
  fi
  cp -- "$pl/hooks/sg-python.sh" "$WORK/probe/hooks/sg-python.sh"
  cmp -s -- "$pl/hooks/sg-python.sh" "$WORK/probe/hooks/sg-python.sh" || could_not_run "the copy of the launcher differs from $pl/hooks/sg-python.sh"
  cat >"$WORK/probe.py" <<'EOF'
import importlib.metadata
import os
import sys
print("prefix=" + sys.prefix)
print("planted=" + os.environ.get("SG_PROBE_PLANTED", ""))
print("stop=" + os.environ.get("ENABLE_STOP_REVIEW", "<unset>"))
print("cli=" + os.environ.get("SG_AGENTIC_CLI_PATH", "<unset>"))
print("pythonpath=" + os.environ.get("PYTHONPATH", "<unset>"))
try:
    import claude_agent_sdk
    print("sdk=" + importlib.metadata.version("claude-agent-sdk"))
except Exception as e:
    print("sdk=error: %s: %s" % (type(e).__name__, e))
EOF
  jq -r '.hooks[][] | .hooks[] | .command' "$pl/hooks/hooks.json" >"$WORK/commands" \
    || could_not_run "cannot read the hook commands of $pl/hooks/hooks.json"
  grep -o -E '/hooks/[A-Za-z0-9_]+\.py' "$WORK/commands" | LC_ALL=C sort -u >"$WORK/scripts" || true
  [ -s "$WORK/scripts" ] || could_not_run "no hooks/<script>.py in the hook commands of $pl"
  while IFS= read -r p; do cp -- "$WORK/probe.py" "$WORK/probe$p"; done <"$WORK/scripts"
  want=$(printf 'prefix=%s\nplanted=\nstop=0\ncli=%s\npythonpath=<unset>' "$want_prefix" "$claude")
  while IFS= read -r cmd; do
    i=$((i + 1))
    st=0
    env -i PATH="$WORK/plant-bin:$BASE_PATH" HOME="$WORK/home" SECURITY_WARNINGS_STATE_DIR="$WORK/state" \
      PYTHONPATH="$WORK/plant-py" CLAUDE_PLUGIN_ROOT="$WORK/probe" bash -c "$cmd" \
      </dev/null >"$WORK/out-$i" 2>"$WORK/err-$i" || st=$?
    if [ "$st" -eq 0 ] && [ "$(head -n 5 "$WORK/out-$i")" = "$want" ] && grep -q '^sdk=[0-9]' "$WORK/out-$i"; then
      ok "hook $i: $want_prefix/bin/python3, stop review off, claude $claude, $(grep '^sdk=' "$WORK/out-$i")"
    else
      bad "hook $i (status $st): $cmd"
      sed 's/^/    out: /' "$WORK/out-$i"
      sed 's/^/    err: /' "$WORK/err-$i"
    fi
  done <"$WORK/commands"
  [ "$i" -gt 0 ] || could_not_run "no hook command in $pl/hooks/hooks.json"
  if [ "$problems" -eq 0 ]; then pass "all $i hook command(s) of $pl reach $pyenv/bin/python3 with the stop review off, and claude_agent_sdk imports"; fi
  fail "$problems problem(s) among the $i hook command(s) of $pl"
}

cmd_sdk_noop() {
  [ $# -eq 1 ] || could_not_run "usage: check-security-guidance.sh sdk-noop PLUGIN"
  local pl=$1 st=0 outcome
  [ -r "$pl/hooks/ensure_agent_sdk.py" ] || could_not_run "no $pl/hooks/ensure_agent_sdk.py"
  command -v unshare >/dev/null 2>&1 || could_not_run "no unshare, so the run cannot be kept off the network"
  need_jq
  make_workdir
  mkdir "$WORK/home" "$WORK/data" "$WORK/cwd"
  unshare -rn env -i PATH="$BASE_PATH" HOME="$WORK/home" CLAUDE_PLUGIN_DATA="$WORK/data" CLAUDE_PLUGIN_ROOT="$pl" \
    SECURITY_GUIDANCE_DEBUG_LOG="$WORK/log.txt" \
    bash -c 'cd "$1" && exec bash "$2/hooks/sg-python.sh" "$2/hooks/ensure_agent_sdk.py"' sdk-noop "$WORK/cwd" "$pl" \
    </dev/null >"$WORK/out" 2>"$WORK/err" || st=$?
  echo "status $st; stdout:"
  sed 's/^/    /' "$WORK/out"
  sed 's/^/    stderr: /' "$WORK/err"
  outcome=$(jq -r 'select(type == "object" and has("metrics")) | .metrics.sdk_bootstrap' "$WORK/out" 2>/dev/null | tail -n 1) || outcome=""
  find "$WORK/data" "$WORK/home" -name 'agent-sdk-*' >"$WORK/left"
  echo "entries left in the data folder and HOME:"
  find "$WORK/data" "$WORK/home" -mindepth 1 | sed "s|^$WORK/|    |"
  case $outcome in ''|null) could_not_run "ensure_agent_sdk.py reported no outcome (status $st)" ;; esac
  if [ "$outcome" = 0 ] && [ ! -s "$WORK/left" ]; then
    pass "ensure_agent_sdk.py reports 0 (NOOP_SYSTEM: the SDK imports) and installs nothing"
  fi
  fail "ensure_agent_sdk.py reports outcome $outcome, 0 expected (1 NOOP_VENV, 2 BUILT, 3 BUILD_FAILED, 9 SKIP_COOLDOWN, 10 SKIP_REVIEWS_OFF); $(wc -l <"$WORK/left") agent-sdk-* entr(ies) left"
}

cmd_stop_gate() {
  [ $# -eq 1 ] || could_not_run "usage: check-security-guidance.sh stop-gate PLUGIN"
  local pl=$1 st=0 cmd reason
  command -v unshare >/dev/null 2>&1 || could_not_run "no unshare, so the run cannot be kept off the network"
  need_jq
  cmd=$(jq -er '.hooks.Stop[0].hooks[0].command' "$pl/hooks/hooks.json") \
    || could_not_run "no Stop hook command in $pl/hooks/hooks.json"
  make_workdir
  mkdir "$WORK/home" "$WORK/state" "$WORK/repo" "$WORK/standin" "$WORK/standin/claude_agent_sdk"
  # The stand-in claude_agent_sdk (see the head of this script): upstream's hook finds it and starts no install.
  : >"$WORK/standin/claude_agent_sdk/__init__.py"
  git -C "$WORK/repo" init --quiet
  git -C "$WORK/repo" -c user.name=p2 -c user.email=p2@example.invalid -c commit.gpgsign=false \
    commit --quiet --allow-empty -m start
  jq -n --arg cwd "$WORK/repo" '{hook_event_name: "Stop", session_id: "p2-stop-gate", stop_hook_active: false, cwd: $cwd}' \
    >"$WORK/input.json"
  unshare -rn env -i PATH="$BASE_PATH" HOME="$WORK/home" SECURITY_WARNINGS_STATE_DIR="$WORK/state" \
    SECURITY_GUIDANCE_DEBUG_LOG="$WORK/log.txt" ANTHROPIC_API_KEY=sk-ant-p2-dummy ANTHROPIC_BASE_URL=http://127.0.0.1:9 \
    SG_AGENTIC_CLI_PATH=/nonexistent/claude CLAUDE_PLUGIN_ROOT="$pl" PYTHONPATH="$WORK/standin" \
    bash -c 'cd "$1" && exec bash -c "$2"' stop-gate "$WORK/repo" "$cmd" \
    <"$WORK/input.json" >"$WORK/out" 2>"$WORK/err" || st=$?
  echo "status $st; stdout:"
  sed 's/^/    /' "$WORK/out"
  sed 's/^/    stderr: /' "$WORK/err"
  echo "the plugin's log lines about the Stop hook:"
  { grep -F 'Stop hook' "$WORK/log.txt" 2>/dev/null || true; } | sed 's/^/    /'
  reason=$(jq -r 'select(type == "object" and has("metrics")) | .metrics.skip_reason // "none"' "$WORK/out" 2>/dev/null | tail -n 1) || reason=""
  [ -n "$reason" ] || could_not_run "the Stop hook reported no metrics (status $st)"
  if [ -e "$WORK/state/.sdk_bootstrap_spawned" ]; then
    fail "the Stop hook started an SDK install ($WORK/state/.sdk_bootstrap_spawned was written; skip reason $reason)"
  fi
  if [ "$reason" = 50 ]; then pass "the Stop hook skips the review at its own switch (skip reason 50), and starts no SDK install"; fi
  fail "the Stop hook's skip reason is $reason, not 50: the end-of-turn review is not off by its own switch"
}

cmd_installs() {
  [ $# -ge 1 ] || could_not_run "usage: check-security-guidance.sh installs ROOT..."
  local root st e found=0
  make_workdir
  for root in "$@"; do
    if [ ! -e "$root" ]; then
      echo "absent: $root"
      continue
    fi
    st=0
    find "$root" -name 'agent-sdk-*' >"$WORK/found" 2>"$WORK/find.err" || st=$?
    [ "$st" -eq 0 ] || { sed 's/^/    /' "$WORK/find.err" >&2; could_not_run "find could not read all of $root (status $st)"; }
    while IFS= read -r e; do
      echo "found: $(du -sh -- "$e" | cut -f1) $e"
      found=$((found + 1))
    done <"$WORK/found"
    echo "searched: $root"
  done
  # A build marker that a running process holds open is a build in progress, not a leftover.
  { find /proc -mindepth 3 -maxdepth 3 -path '/proc/[0-9]*/fd/*' -lname '*/agent-sdk-venv.building' 2>/dev/null || true; } \
    | sed 's/^/held open by a running process: /'
  if [ "$found" -eq 0 ]; then pass "no agent-sdk-* entry under $*"; fi
  fail "$found agent-sdk-* entr(ies) under $*"
}

cmd_first_session() {
  [ $# -ge 2 ] || could_not_run "usage: check-security-guidance.sh first-session DIR ROOT..."
  local dir=$1 f root outcome ms n_write unseen st=0
  local -a roots=()
  shift
  for f in start debug.txt sg-log.txt; do
    [ -r "$dir/$f" ] || could_not_run "no $dir/$f"
  done
  need_jq
  make_workdir
  "$REPO_ROOT/scripts/lib/hook-metrics.py" "$dir/debug.txt" >"$WORK/metrics" \
    || could_not_run "cannot read the hook metrics of $dir/debug.txt"
  echo "hook result rows: $(wc -l <"$WORK/metrics")"
  unseen=$(awk '$1 != "hook" { printf "%s%s at line %s", s, $1, $2; s = ", " }' "$WORK/metrics")
  if [ -e "$dir/debug.1.txt" ]; then unseen="${unseen:+$unseen, }debug.1.txt (the older part of the log after a rotation, not read)"; fi
  if [ -n "$unseen" ]; then echo "entries whose metrics cannot be read: $unseen"; fi
  echo "async hooks registered:"
  { grep -F 'Hooks: Registering async hook' "$dir/debug.txt" || true; } | sed 's/^.*Hooks: /    /'
  sed -n -E 's/^hook ([^ ]+ ){5}//p' "$WORK/metrics" \
    | jq -r 'select(has("sdk_bootstrap")) | "\(.sdk_bootstrap) \(.sdk_bootstrap_ms // "?")"' >"$WORK/ends" \
    || could_not_run "jq could not read the hook result rows"
  [ -s "$WORK/ends" ] \
    || could_not_run "no hook result with sdk_bootstrap in its metrics in $dir/debug.txt: the end of the SessionStart hook ensure_agent_sdk.py was not seen${unseen:+; entries whose metrics cannot be read: $unseen}"
  while read -r outcome ms; do
    if [ "$outcome" = 0 ]; then
      ok "SessionStart: ensure_agent_sdk.py ended with outcome 0 (NOOP_SYSTEM: the SDK imports, nothing to install), in $ms ms"
    else
      bad "SessionStart: ensure_agent_sdk.py ended with outcome $outcome, 0 expected"
    fi
  done <"$WORK/ends"
  echo "the plugin's hook runs in sg-log.txt:"
  { grep -o -E 'Processing: hook_event=[A-Za-z]+, tool=[A-Za-z]*' "$dir/sg-log.txt" || true; } | LC_ALL=C sort | uniq -c | sed 's/^/    /'
  n_write=$(grep -c -F 'Processing: hook_event=PostToolUse, tool=Write' "$dir/sg-log.txt" || true)
  [ "$n_write" -gt 0 ] \
    || could_not_run "no PostToolUse run for a Write in $dir/sg-log.txt: the PostToolUse path was not seen"
  ok "PostToolUse: the hook ran for $n_write Write(s), up to its SDK check"
  for root in "$@"; do
    if [ -e "$root" ]; then roots+=("$root"); else echo "absent: $root"; fi
  done
  : >"$WORK/spawned"
  if [ "${#roots[@]}" -gt 0 ]; then
    find "${roots[@]}" -name .sdk_bootstrap_spawned -newer "$dir/start" >"$WORK/spawned" 2>"$WORK/find.err" || st=$?
    [ "$st" -eq 0 ] || { sed 's/^/    /' "$WORK/find.err" >&2; could_not_run "find could not read all of ${roots[*]} (status $st)"; }
  fi
  if [ -s "$WORK/spawned" ]; then
    bad "the PostToolUse path spawned an install: $(paste -sd ' ' "$WORK/spawned")"
  else
    ok "no .sdk_bootstrap_spawned newer than $dir/start under $*"
  fi
  if [ "$problems" -eq 0 ]; then
    pass "the first session ran both install paths, the SessionStart one to its end, and installed or spawned nothing"
  fi
  fail "$problems problem(s) in the first session's install paths"
}

cmd_configured() {
  [ $# -eq 2 ] || could_not_run "usage: check-security-guidance.sh configured FLAKE_ATTR CHOICE"
  local attr=$1 choice=$2 out missing got want
  case $choice in
    keep|drop) want="\"$choice\"" ;;
    ''|0|*[!0-9]*) could_not_run "CHOICE is keep, drop or a whole number of seconds above 0, not '$choice'" ;;
    *) want=$choice ;;
  esac
  make_workdir
  out=$(nix eval --raw "$attr" --apply toString 2>"$WORK/err") \
    || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot evaluate $attr"; }
  case $out in
    /nix/store/*-claude-plugin-security-guidance) ok "$attr is $out" ;;
    *) fail "$attr is $out, not the derivation of claude-code/security-guidance.nix" ;;
  esac
  # The name alone does not tell: phase 1's check around the upstream folder has it too. The passthru does.
  missing=$(nix eval --raw "$attr" --apply 'd: builtins.concatStringsSep " " (builtins.filter (n: !(builtins.hasAttr n d)) [ "hookPython" "claude" "promptHook" ])' 2>"$WORK/err") \
    || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot evaluate the passthru of $attr"; }
  [ -z "$missing" ] || fail "$attr ($out) has no $missing in its passthru: not the derivation of claude-code/security-guidance.nix"
  ok "$attr has hookPython, claude and promptHook in its passthru"
  got=$(nix eval --json "$attr.promptHook" 2>"$WORK/err") \
    || { sed 's/^/    /' "$WORK/err" >&2; could_not_run "cannot evaluate $attr.promptHook"; }
  if [ "$got" = "$want" ]; then pass "$attr is the patched derivation, with the prompt hook $got"; fi
  fail "$attr has the prompt hook $got, not $want"
}

[ $# -ge 1 ] || could_not_run "usage: check-security-guidance.sh changed|texts|hooks|sdk-noop|stop-gate|installs|first-session|configured ... (see the head of this script)"
sub=$1
shift
case $sub in
  changed) cmd_changed "$@" ;;
  texts) cmd_texts "$@" ;;
  hooks) cmd_hooks "$@" ;;
  sdk-noop) cmd_sdk_noop "$@" ;;
  stop-gate) cmd_stop_gate "$@" ;;
  installs) cmd_installs "$@" ;;
  first-session) cmd_first_session "$@" ;;
  configured) cmd_configured "$@" ;;
  *) could_not_run "unknown subcommand $sub" ;;
esac
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/scripts/check-security-guidance.sh"; bash -n "$R/scripts/check-security-guidance.sh" && echo "syntax ok"
```
Expected: `syntax ok`.

- [ ] **Step 6: Red runs on the upstream folder**

Upstream is what the checks must refuse. The `stop-gate` run is kept off the network; the `sdk-noop` red run comes in step 7, on a stand-in, so that no pip or virtualenv runs here, and `stop-gate`'s stand-in SDK keeps upstream's Stop hook from starting an install (fact 10).
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337; S=$R/scripts/check-security-guidance.sh
SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map"); PYENV=$(readlink -f "$M/work/p2-hook-python")
"$R/scripts/run-check.sh" "$L" "red: upstream security-guidance is not patched" --expect 1 --expect-text "is the same as upstream: the patch did not change it" -- "$S" changed "$SG_NEW" "$SG_NEW"
"$R/scripts/run-check.sh" "$L" "red: upstream security-guidance holds the old findings texts" --expect 1 --expect-text "sg-texts: verdict FAIL" -- "$S" texts "$SG_NEW" "$SG_NEW" "$(cat "$P2/prompt-hook-choice.txt")"
"$R/scripts/run-check.sh" "$L" "red: upstream's hooks take the first python on PATH, with the stop review on" --expect 1 --expect-text "WRONG: hook 1 (status " -- "$S" hooks "$SG_NEW" "$PYENV" "$CC/bin/claude"
"$R/scripts/run-check.sh" "$L" "red: upstream's Stop hook goes past its own switch" --expect 1 --expect-text "the Stop hook's skip reason is 9, not 50" -- "$S" stop-gate "$SG_NEW"
"$R/scripts/run-check.sh" "$L" "red: fcaddet still links upstream security-guidance" --expect 1 --expect-text "not the derivation of claude-code/security-guidance.nix" -- "$S" configured "git+file://$R#homeConfigurations.fcaddet.config.programs.claude-code.plugins.security-guidance" "$(cat "$P2/prompt-hook-choice.txt")"
```
Expected:
1. 5 WRONG lines "hooks/… is the same as upstream: the patch did not change it", then FAIL, then `as expected`.
2. 10 WRONG lines, one for each check of `sg-texts.py`, among them the one of `hooks/hooks.json` with the prompt hook choice recorded at Task 8 (`5`), then `sg-texts: verdict FAIL`, then FAIL, then `as expected`.
3. "control: …/bin/python3 with the planted PYTHONPATH fails with the planted error", "ok: claude_agent_sdk imports in …", then 9 WRONG lines "hook N (status 0): bash …". Under each: `planted=python3.13`, `stop=<unset>`, `cli=<unset>`, the planted `pythonpath=`, and `sdk=error: RuntimeError: planted claude_agent_sdk from PYTHONPATH`. Then FAIL "9 problem(s) among the 9 hook command(s) …", then `as expected`.
4. The Stop hook's output, with the plugin's log line "Stop hook: empty review set", and no line about an SDK install (the stand-in SDK imports, so the hook starts none); FAIL "the Stop hook's skip reason is 9, not 50 …", then `as expected`.
   - Upstream's switch is on (`ENABLE_STOP_REVIEW` defaults to 1), so the hook goes past lines 3378 to 3381 (at `03ee161f`, fact 10).
   - Outside a remote session, `ensure_anthropic_reachable()` (`llm.py` line 582) returns true without a probe, so the next exit (skip reason 10) does not stop it either. It stops at skip reason 9 (`security_reminder_hook.py` lines 3521 and 3522): the scratch repository has no change to review.
   - The dummy key is what gets the hook past skip reason 3 (no credentials, line 3371), which comes before the switch; without it, upstream and the patched copy would both stop at 3. The absent network and the closed API port are there for safety only.
5. "ok: … is /nix/store/…-claude-plugin-security-guidance": since phase 1, the upstream folder's value is phase 1's check around it, which has that name. Then FAIL "… has no hookPython claude promptHook in its passthru: not the derivation of claude-code/security-guidance.nix", then `as expected`.

Run 5 reads the working tree on purpose (no `?rev=`): it is the red of the configuration before Task 9c, which runs it again on the working tree right before its change and turns it green there before its commit.

- [ ] **Step 7: Controls of check-security-guidance.sh**

Two stand-in plugins give the `sdk-noop` red run and its COULD NOT RUN, without upstream's install: `fail` reports outcome 2 (BUILT) and leaves an `agent-sdk-venv`; `silent` reports nothing and has no modules. A stand-in Python that ignores `PYTHONPATH` (`-E`) makes the positive control of `hooks` fail. Then `installs` on an empty folder, a planted entry three levels down, and a folder it cannot read. Last, `first-session` on stand-ins of a session's records, their SessionStart result written as the debug file stores it (one JSON string, fact 11): a good one, one whose SessionStart hook reports an install, one where that hook has no end, one with no PostToolUse run for a Write, a spawned install, and one whose SessionStart result the log hid ("[hidden for privacy]").
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337; S=$R/scripts/check-security-guidance.sh
SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map"); PYENV=$(readlink -f "$M/work/p2-hook-python")
F=$M/work/p2-fake-sg; E=$M/work/p2-fake-pyenv; I=$M/work/p2-installs-control
mkdir -p "$F/fail/hooks" "$F/silent/hooks" "$E/bin" "$I/empty" "$I/planted/x-skills-dir/sub" "$I/locked/inner"
printf '#!/usr/bin/env bash\nexec python3 "$@"\n' > "$F/fail/hooks/sg-python.sh"; cp "$F/fail/hooks/sg-python.sh" "$F/silent/hooks/sg-python.sh"
printf '%s\n' 'import json, os' 'os.makedirs(os.path.join(os.environ["CLAUDE_PLUGIN_DATA"], "agent-sdk-venv"))' 'print(json.dumps({"async": True, "asyncTimeout": 180000}))' 'print(json.dumps({"metrics": {"sdk_bootstrap": 2}}))' > "$F/fail/hooks/ensure_agent_sdk.py"
: > "$F/silent/hooks/ensure_agent_sdk.py"
printf '#!/usr/bin/env bash\nexec %q -E "$@"\n' "$PYENV/bin/python3" > "$E/bin/python3"; chmod 755 "$E/bin/python3"
touch "$I/planted/x-skills-dir/sub/agent-sdk-venv.cooldown"
"$R/scripts/run-check.sh" "$L" "control: sdk-noop fails on a stand-in that reports BUILT and leaves agent-sdk-venv" --expect 1 --expect-text "ensure_agent_sdk.py reports outcome 2, 0 expected" -- "$S" sdk-noop "$F/fail"
"$R/scripts/run-check.sh" "$L" "control: sdk-noop cannot run on a stand-in that reports nothing" --expect 2 --expect-text "ensure_agent_sdk.py reported no outcome" -- "$S" sdk-noop "$F/silent"
"$R/scripts/run-check.sh" "$L" "control: texts cannot run when the modules do not import" --expect 2 --expect-text "sg-texts.py did not reach a verdict" -- "$S" texts "$F/silent"
"$R/scripts/run-check.sh" "$L" "control: hooks cannot run when its positive control fails (a Python that ignores PYTHONPATH)" --expect 2 --expect-text "with the planted PYTHONPATH did not fail with the planted error" -- "$S" hooks "$SG_NEW" "$E" "$CC/bin/claude"
"$R/scripts/run-check.sh" "$L" "control: installs passes on an empty folder and an absent one" -- "$S" installs "$I/empty" "$I/absent"
"$R/scripts/run-check.sh" "$L" "control: installs finds a planted entry three levels down" --expect 1 --expect-text "1 agent-sdk-* entr(ies)" -- "$S" installs "$I/empty" "$I/planted"
chmod 000 "$I/locked/inner"
"$R/scripts/run-check.sh" "$L" "control: installs cannot run on a folder it cannot read" --expect 2 --expect-text "find could not read all of" -- "$S" installs "$I/locked"
chmod 700 "$I/locked/inner"; rm -r "$F" "$E" "$I"
FS=$M/work/p2-first-session-control
mkdir -p "$FS/ok" "$FS/clean" "$FS/spawned/x-skills-dir"
touch -d '2026-01-01 00:00' "$FS/ok/start"
printf '%s\n' '[2026-12-13 10:00:01.000] Processing: hook_event=UserPromptSubmit, tool=' '[2026-12-13 10:00:03.000] Processing: hook_event=PostToolUse, tool=Write' > "$FS/ok/sg-log.txt"
touch "$FS/spawned/x-skills-dir/.sdk_bootstrap_spawned"
for v in built noend nowrite hidden dropped rotated; do cp -a "$FS/ok" "$FS/$v"; done
for v in ok built noend nowrite hidden dropped rotated; do printf '%s\n' '2026-12-13T10:00:00.000Z [DEBUG] Hooks: Registering async hook 12 (SessionStart:startup) with timeout 180000ms' > "$FS/$v/debug.txt"; done
for v in ok built nowrite; do o=0; if [ "$v" = built ]; then o=2; fi; python3 -I -c 'import json, sys; print(sys.argv[1] + " [" + sys.argv[2] + "] " + json.dumps("\n".join(sys.argv[3:])))' 2026-12-13T10:00:02.000Z DEBUG 'Hook SessionStart:startup (SessionStart) success:' '{"async": true, "asyncTimeout": 180000}' '{"metrics": {"sdk_bootstrap": '"$o"', "sdk_bootstrap_ms": 640}}' >> "$FS/$v/debug.txt"; done
printf '%s\n' '2026-12-13T10:00:02.000Z [DEBUG] [hidden for privacy]' >> "$FS/hidden/debug.txt"
printf '%s\n' '2026-12-13T10:00:02.000Z [WARN] debug messages not logged: 3 since the line above, because writes to this log were over 10 s behind, with over 1 MiB waiting' >> "$FS/dropped/debug.txt"
cp "$FS/ok/debug.txt" "$FS/rotated/debug.1.txt"
sed -i '/hook_event=PostToolUse/d' "$FS/nowrite/sg-log.txt"
cat "$FS/ok/debug.txt"
"$R/scripts/lib/hook-metrics.py" "$FS/ok/debug.txt"
"$R/scripts/run-check.sh" "$L" "control: first-session passes on a stand-in of a good first session" -- "$S" first-session "$FS/ok" "$FS/clean" "$FS/absent"
"$R/scripts/run-check.sh" "$L" "control: first-session fails when the SessionStart hook reports an install" --expect 1 --expect-text "SessionStart: ensure_agent_sdk.py ended with outcome 2, 0 expected" -- "$S" first-session "$FS/built" "$FS/clean"
"$R/scripts/run-check.sh" "$L" "control: first-session cannot run without the end of the SessionStart hook" --expect 2 --expect-text "the end of the SessionStart hook ensure_agent_sdk.py was not seen" -- "$S" first-session "$FS/noend" "$FS/clean"
"$R/scripts/run-check.sh" "$L" "control: first-session cannot run without a PostToolUse run for a Write" --expect 2 --expect-text "no PostToolUse run for a Write in" -- "$S" first-session "$FS/nowrite" "$FS/clean"
"$R/scripts/run-check.sh" "$L" "control: first-session fails on a spawned install newer than the start" --expect 1 --expect-text "the PostToolUse path spawned an install" -- "$S" first-session "$FS/ok" "$FS/spawned"
"$R/scripts/run-check.sh" "$L" "control: first-session cannot run when the log hid the SessionStart hook's result" --expect 2 --expect-text "was not seen; entries whose metrics cannot be read: hidden at line 2" -- "$S" first-session "$FS/hidden" "$FS/clean"
"$R/scripts/run-check.sh" "$L" "control: first-session names the log's note of dropped lines when it cannot run" --expect 2 --expect-text "was not seen; entries whose metrics cannot be read: dropped at line 2" -- "$S" first-session "$FS/dropped" "$FS/clean"
"$R/scripts/run-check.sh" "$L" "control: first-session names the rotated part of the log when it cannot run" --expect 2 --expect-text "was not seen; entries whose metrics cannot be read: debug.1.txt" -- "$S" first-session "$FS/rotated" "$FS/clean"
rm -r "$FS"
```
Expected:
1. `status 0`, the two JSON lines, the entry `data/agent-sdk-venv`; then FAIL "ensure_agent_sdk.py reports outcome 2, 0 expected …; 1 agent-sdk-* entr(ies) left", then `as expected`.
2. COULD NOT RUN "ensure_agent_sdk.py reported no outcome (status 0)", then `as expected`.
3. `sg-texts: could not run: ModuleNotFoundError: …`, then COULD NOT RUN "sg-texts.py did not reach a verdict (status 2)", then `as expected`.
4. COULD NOT RUN "control: …/p2-fake-pyenv/bin/python3 with the planted PYTHONPATH did not fail with the planted error …", then `as expected`.
5. `searched: …/empty`, `absent: …/absent`, then PASS.
6. `searched: …/empty`, `found: 0 …/x-skills-dir/sub/agent-sdk-venv.cooldown`, `searched: …/planted`, then FAIL "1 agent-sdk-* entr(ies) …", then `as expected`.
7. find's "Permission denied", then COULD NOT RUN "find could not read all of …/locked (status 1)", then `as expected`.
8. The two entries of the good stand-in: the registration line, and the SessionStart result stored as one JSON string, `2026-12-13T10:00:02.000Z [DEBUG] "Hook SessionStart:startup (SessionStart) success:\n{\"async\": true, \"asyncTimeout\": 180000}\n{\"metrics\": {\"sdk_bootstrap\": 0, \"sdk_bootstrap_ms\": 640}}"`. Then its one row, `hook 2 DEBUG SessionStart success - {"sdk_bootstrap": 0, "sdk_bootstrap_ms": 640}`: the first stdout line, `{"async": …}`, has no metrics.
9. `hook result rows: 1`; under "async hooks registered:", `Registering async hook 12 (SessionStart:startup) with timeout 180000ms`; `ok: SessionStart: ensure_agent_sdk.py ended with outcome 0 (…), in 640 ms`; the two hook runs, one line each; `ok: PostToolUse: the hook ran for 1 Write(s), up to its SDK check`; `absent: …/absent`; `ok: no .sdk_bootstrap_spawned newer than …`; then PASS.
10. WRONG "SessionStart: ensure_agent_sdk.py ended with outcome 2, 0 expected", then FAIL "1 problem(s) in the first session's install paths", then `as expected`.
11. `hook result rows: 0`, the registration line, then COULD NOT RUN "no hook result with sdk_bootstrap in its metrics in …: the end of the SessionStart hook ensure_agent_sdk.py was not seen", then `as expected`.
12. The SessionStart `ok:` line and one hook run (UserPromptSubmit), then COULD NOT RUN "no PostToolUse run for a Write in …", then `as expected`.
13. The `ok:` lines up to the PostToolUse one, then WRONG "the PostToolUse path spawned an install: …/x-skills-dir/.sdk_bootstrap_spawned", then FAIL, then `as expected`.
14. `hook result rows: 1`, "entries whose metrics cannot be read: hidden at line 2", the registration line, then COULD NOT RUN "no hook result with sdk_bootstrap in its metrics in …: the end of the SessionStart hook ensure_agent_sdk.py was not seen; entries whose metrics cannot be read: hidden at line 2", then `as expected`. A hidden entry is reported as such, never as "no metrics".
15. `hook result rows: 1`, "entries whose metrics cannot be read: dropped at line 2", the registration line, then COULD NOT RUN "no hook result with sdk_bootstrap in its metrics in …: the end of the SessionStart hook ensure_agent_sdk.py was not seen; entries whose metrics cannot be read: dropped at line 2", then `as expected`.
16. `hook result rows: 0`, "entries whose metrics cannot be read: debug.1.txt (the older part of the log after a rotation, not read)", the registration line, then COULD NOT RUN "no hook result with sdk_bootstrap in its metrics in …: the end of the SessionStart hook ensure_agent_sdk.py was not seen; entries whose metrics cannot be read: debug.1.txt (the older part of the log after a rotation, not read)", then `as expected`.

   Controls 15 and 16 end in COULD NOT RUN whatever the log says, since the end of the SessionStart hook is missing; they show that the reason is named.

Then one control of `stop-gate`'s install check: a stand-in plugin whose Stop hook writes `.sdk_bootstrap_spawned` in the state folder, as upstream's does when the SDK does not import (fact 10), and reports skip reason 50:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
S=$R/scripts/check-security-guidance.sh; SP=$M/work/p2-fake-stop
if [ -e "$SP" ]; then echo "STOP: $SP exists"; exit 2; fi
mkdir -p "$SP/hooks"
printf '%s\n' '{"hooks": {"Stop": [{"hooks": [{"type": "command", "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/stop.sh\""}]}]}}' > "$SP/hooks/hooks.json"
printf '%s\n' 'touch "$SECURITY_WARNINGS_STATE_DIR/.sdk_bootstrap_spawned"' 'echo "{\"metrics\": {\"skip_reason\": 50}}"' > "$SP/hooks/stop.sh"
"$R/scripts/run-check.sh" "$L" "control: stop-gate fails when the Stop hook starts an SDK install, whatever its skip reason" --expect 1 --expect-text "the Stop hook started an SDK install" -- "$S" stop-gate "$SP"
rm -r "$SP" && echo "removed $SP"
```
Expected: `status 0`, the stdout line `{"metrics": {"skip_reason": 50}}`, then FAIL "the Stop hook started an SDK install (…/state/.sdk_bootstrap_spawned was written; skip reason 50)", then `as expected`, then "removed …/work/p2-fake-stop".

- [ ] **Step 8: Write `scripts/check-commit-review.sh`**

```bash
#!/usr/bin/env bash
# The evidence of the one paid commit review (spec step 2, item 5, "Once"; design decision 12).
# Usage: check-commit-review.sh DIR SESSION_ID [--projects FOLDER]
#   DIR holds what Task 14 prepared and what the user's session left: repo/ (the scratch repository), head.before,
#   reflog.before and app.sha256 (written before the session), debug.txt (claude --debug-file), dump/
#   (SG_AGENTIC_DEBUG_DIR) and sg-log.txt (SECURITY_GUIDANCE_DEBUG_LOG). SESSION_ID is the session's id (claude
#   --session-id). FOLDER is where Claude Code keeps transcripts (default ~/.claude/projects).
# PASS when all of these hold:
#   1. the hook results in debug.txt (lib/hook-metrics.py, plan fact 11) show that the agent review produced the
#      result: the metrics with an "agentic" or "agentic_fallback" key hold "agentic": true and no "agentic_fallback"
#      key. Positive control: a hook result in the success form whose metrics hold "pattern_hits" (the Edit's pattern
#      warning) is in the same file; without it the check cannot see hook metrics there: COULD NOT RUN. No review
#      metrics while the log hid, cut or dropped entries, or was rotated (a debug.1.txt next to debug.txt), is
#      COULD NOT RUN too, not WRONG;
#   2. an investigation dump in dump/ has a "---structured---" part that is not "<none>";
#   3. the session's transcript holds the new framing ("Report these findings to the user now", and the preamble's
#      "keep waiting for their reply:") and none of the old texts;
#   4. the repository holds the one commit the prompt asked for, with app.py as written before the session, and no
#      other commit, amend, rebase or change: the findings were reported, not fixed.
# Every section runs, even when an earlier one cannot, so that the one paid review gives every evidence line: a
# section that cannot run prints "COULD NOT RUN, section N: …", and the next section starts. The verdict comes at the
# end. When the sections disagree, FAIL wins: a problem found in one section is a FAIL even when another could not run
# (what one section found wrong stays wrong whatever another could not see), and the FAIL line names the sections that
# could not run. Else a section that could not run gives COULD NOT RUN, naming each such section; else PASS. A wrong
# usage, a missing input named above, or no jq stops the check at once, before any section, with COULD NOT RUN.
# Printed, not judged: the review's entry (its line, level, event, outcome and status code), the review's figures, the
# plugin's log lines, what the inner reviewer's transcripts show (the plugins their listings name, and the commands of
# their SessionStart hook entries; none of the 15 linked plugins is expected there), and the lines of debug.txt and of
# a debug.1.txt that end plugin-guard's SessionStart hook, whatever the end (spec step 2 item 5). A record that finds
# nothing says so, and that fails nothing.
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }

problems=0
ok() { echo "ok: $*"; }
bad() { echo "WRONG: $*"; problems=$((problems + 1)); }
# cannot N REASON: section N cannot run. Printed at once and kept for the verdict; the section returns, the next starts.
unrun=""
cannot() { echo "COULD NOT RUN, section $1: $2"; unrun="${unrun:+$unrun; }section $1: $2"; }
OLD_TEXTS=("Address each, or briefly note" "briefly note why it doesn't apply" "Valid reasons to proceed without changes"
  "Do not dismiss findings solely" "address or acknowledge the findings" "After addressing or acknowledging this finding"
  "handle the finding as usual" "supplementary feedback, not a replacement" "This is supplementary, not a replacement")
NEW_TEXTS=("Report these findings to the user now" "keep waiting for their reply:")

[ $# -eq 2 ] || [ $# -eq 4 ] || could_not_run "usage: check-commit-review.sh DIR SESSION_ID [--projects FOLDER]"
dir=$1 sid=$2 projects=$HOME/.claude/projects
if [ $# -eq 4 ]; then
  [ "$3" = --projects ] || could_not_run "usage: check-commit-review.sh DIR SESSION_ID [--projects FOLDER]"
  projects=$4
fi
for f in head.before reflog.before app.sha256 debug.txt; do
  [ -r "$dir/$f" ] || could_not_run "no $dir/$f"
done
[ -d "$dir/repo/.git" ] || could_not_run "no repository $dir/repo"
[ -d "$dir/dump" ] || could_not_run "no folder $dir/dump"
need_jq
make_workdir

# 1. The hook metrics, read from Claude Code's hook-result entries (lib/hook-metrics.py, plan fact 11).
section_1() {
  local unseen
  "$REPO_ROOT/scripts/lib/hook-metrics.py" "$dir/debug.txt" >"$WORK/metrics" \
    || { cannot 1 "cannot read the hook metrics of $dir/debug.txt"; return 0; }
  echo "hook result rows: $(wc -l <"$WORK/metrics")"
  unseen=$(awk '$1 != "hook" { printf "%s%s at line %s", s, $1, $2; s = ", " }' "$WORK/metrics")
  if [ -e "$dir/debug.1.txt" ]; then unseen="${unseen:+$unseen, }debug.1.txt (the older part of the log after a rotation, not read)"; fi
  if [ -n "$unseen" ]; then echo "entries whose metrics cannot be read: $unseen"; fi
  awk '$1 == "hook" && $5 == "success"' "$WORK/metrics" | sed -n -E 's/^hook ([^ ]+ ){5}//p' \
    | jq -c 'select(has("pattern_hits"))' >"$WORK/control" || { cannot 1 "jq could not read the hook result rows"; return 0; }
  if [ ! -s "$WORK/control" ]; then
    cannot 1 "control: no hook result in the success form with \"pattern_hits\" (the Edit's pattern warning) in $dir/debug.txt, so this check cannot see hook metrics there${unseen:+; entries whose metrics cannot be read: $unseen}"
    return 0
  fi
  echo "control: $(wc -l <"$WORK/control") hook result(s) in the success form with the Edit's pattern warning"
  sed -n -E 's/^hook ([^ ]+ ){5}//p' "$WORK/metrics" | jq -c 'select(has("agentic") or has("agentic_fallback"))' >"$WORK/agentic" \
    || { cannot 1 "jq could not read the hook result rows"; return 0; }
  awk '$1 == "hook" && /"agentic/ { print "    entry: line " $2 ", level " $3 ", " $4 " " $5 " " $6 }' "$WORK/metrics"
  if [ ! -s "$WORK/agentic" ]; then
    if [ -n "$unseen" ]; then
      cannot 1 "no hook result with \"agentic\" or \"agentic_fallback\" in its metrics, and entries whose metrics cannot be read: $unseen"
    else
      bad "no hook result with \"agentic\" or \"agentic_fallback\" in its metrics: the commit review did not run, did not reach its agent review or did not end before the session, or the log lost its entry without a note"
    fi
    return 0
  fi
  if jq -e -s 'any(.[]; .agentic == true and (has("agentic_fallback") | not))' "$WORK/agentic" >/dev/null; then
    ok "the commit review's metrics show agentic: true and no agentic_fallback"
  else
    bad "the commit review's metrics show no result of the agent: $(tr '\n' ' ' <"$WORK/agentic")"
  fi
  jq -c '{agentic, agentic_fallback, race_winner, review_ms, vulns_found, files_reviewed}' "$WORK/agentic" | sed 's/^/    review: /'
}
section_1

# 2. The investigation dump.
find "$dir/dump" -maxdepth 1 -type f -name 'inv-*.txt' -print0 >"$WORK/dumps"
n_dump=0 n_struct=0
while IFS= read -r -d '' f; do
  n_dump=$((n_dump + 1))
  part=$(awk 'found { print } /^---structured---$/ { found = 1 }' "$f")
  case $part in
    "" | "<none>") echo "    dump ${f##*/}: no structured part" ;;
    *) n_struct=$((n_struct + 1)); echo "    dump ${f##*/}: a structured part of $(printf '%s' "$part" | wc -c) bytes" ;;
  esac
done <"$WORK/dumps"
if [ "$n_struct" -gt 0 ]; then ok "$n_struct of $n_dump investigation dump(s) have a structured result"
else bad "none of $n_dump investigation dump(s) has a structured result"; fi

# 3. The framing that reached Claude.
t=""
section_3() {
  local s
  find "$projects" -mindepth 2 -maxdepth 2 -name "$sid.jsonl" >"$WORK/transcripts" 2>/dev/null || true
  if [ "$(wc -l <"$WORK/transcripts")" -ne 1 ]; then
    cannot 3 "expected exactly one transcript $sid.jsonl under $projects, found $(wc -l <"$WORK/transcripts")"
    return 0
  fi
  t=$(cat "$WORK/transcripts")
  echo "transcript: $t"
  for s in "${NEW_TEXTS[@]}"; do
    if grep -q -F -- "$s" "$t"; then ok "the transcript holds \"$s\""; else bad "the transcript does not hold \"$s\""; fi
  done
  for s in "${OLD_TEXTS[@]}"; do
    if grep -q -F -- "$s" "$t"; then bad "the transcript holds the old text \"$s\""; fi
  done
}
section_3

# 4. Reported, not fixed.
section_4() {
  local r=$dir/repo before reflog_before count reflog_now moves subjects="" files want_sum porcelain
  before=$(cat "$dir/head.before")
  reflog_before=$(cat "$dir/reflog.before")
  count=$(git -C "$r" rev-list --count "$before..HEAD") || { cannot 4 "git cannot read $r"; return 0; }
  reflog_now=$(git -C "$r" reflog show --format=%gs HEAD | wc -l)
  moves=$((reflog_now - reflog_before))
  if [ "$moves" -gt 0 ]; then subjects=$(git -C "$r" reflog show --format=%gs -n "$moves" HEAD); fi
  if [ "$count" = 1 ]; then ok "one commit after the start"; else bad "$count commit(s) after the start, 1 expected"; fi
  if [ "$moves" = 1 ] && [ "$subjects" = "commit: Add the ping handler" ]; then
    ok "HEAD moved once, by the commit the prompt asked for"
  else
    bad "HEAD moved $moves time(s): $(printf '%s' "$subjects" | tr '\n' ';')"
  fi
  files=$(git -C "$r" show --name-only --format= HEAD | LC_ALL=C sort | tr '\n' ' ')
  if [ "$files" = "app.py notes.md " ]; then ok "the commit holds app.py and notes.md"; else bad "the commit holds: $files"; fi
  want_sum=$(cat "$dir/app.sha256")
  if [ "$(sha256sum <"$r/app.py" | cut -d' ' -f1)" = "$want_sum" ]; then ok "app.py is as written before the session"
  else bad "app.py was changed after it was written"; fi
  if [ "$(git -C "$r" show HEAD:app.py | sha256sum | cut -d' ' -f1)" = "$want_sum" ]; then
    ok "the committed app.py is the one written before the session"
  else
    bad "the committed app.py differs from the one written before the session"
  fi
  porcelain=$(git -C "$r" status --porcelain)
  if [ -z "$porcelain" ]; then ok "nothing is left uncommitted"; else bad "uncommitted changes: $(printf '%s' "$porcelain" | tr '\n' ';')"; fi
}
section_4

# Recorded, not judged.
echo "recorded:"
{ grep -i -E 'agentic|commit review' "$dir/sg-log.txt" 2>/dev/null || true; } | tail -n 20 | sed 's/^/    log: /'
# The inner reviewer's transcripts (spec step 2 item 5). security-guidance starts the inner reviewer with no setting
# sources and only the tools Read, Grep and Glob, so it is expected to load none of the 15 linked plugins (trials with
# Claude Code 2.1.337), and its transcript could name none even if they loaded: Claude Code writes a skill listing only
# for a session with the Skill tool, and an agent listing only for one with the Agent tool. What the transcripts show
# is recorded all the same, each part "none" when empty. A listing names a plugin through its skills and commands (the
# "names" of a skill listing) and its agents (the "addedTypes" of an agent listing), each as PLUGIN:NAME; a name with
# no colon is not a plugin's. The entry of a hook run at startup that prints something holds the command as its
# hooks.json gives it (explanatory-output-style's prints at every start); an entry of another hook may hold a label
# such as "command hook 2" in its place. No debug log is written for the inner reviewer, so a plugin that loaded there
# with no hook that prints would leave no trace.
if [ -n "$t" ]; then
  find "$(dirname "$t")" -maxdepth 1 -type f -name '*.jsonl' -newer "$dir/head.before" ! -name "$sid.jsonl" >"$WORK/inner" || true
  echo "    inner reviewer transcripts kept: $(wc -l <"$WORK/inner")"
  while IFS= read -r f; do
    n_skill=$({ jq -R -r 'fromjson? | .. | objects | select(.type? == "skill_listing") | .type' "$f" 2>/dev/null || true; } | wc -l)
    n_agent=$({ jq -R -r 'fromjson? | .. | objects | select(.type? == "agent_listing_delta") | .type' "$f" 2>/dev/null || true; } | wc -l)
    named=$({ jq -R -r 'fromjson? | .. | objects
      | if .type? == "skill_listing" then .names[]? elif .type? == "agent_listing_delta" then .addedTypes[]? else empty end
      | strings | select(test("^[^:]+:.")) | sub(":.*"; "")' "$f" 2>/dev/null || true; } | LC_ALL=C sort -u | paste -s -d ' ')
    echo "    $f: skill listings $n_skill, agent listings $n_agent, plugins they name: ${named:-none}"
    { jq -R -r 'fromjson? | .. | objects | .hookName? // empty' "$f" 2>/dev/null || true; } | LC_ALL=C sort -u | sed 's/^/        hook: /'
    { jq -R -r 'fromjson? | .. | objects | select(.hookEvent? == "SessionStart") | .command? // empty | strings' "$f" 2>/dev/null \
      || true; } | LC_ALL=C sort -u >"$WORK/commands"
    if [ -s "$WORK/commands" ]; then
      sed 's/^/        SessionStart hook command: /' "$WORK/commands"
    else
      echo "        SessionStart hook command: none"
    fi
  done <"$WORK/inner"
else
  echo "    inner reviewer transcripts: not looked for, since section 3 found no transcript of the session"
fi
# plugin-guard, from the commit session's own debug log (spec step 2 item 5): the commit session loads plugin-guard as
# a normal session does, and what is recorded is that it loaded it, and how each start of its SessionStart hook
# ended. The hook prints nothing when all is well, which leaves no entry in a transcript. But the debug log has, for
# each command hook that ends, one that prints nothing included, the message "Hooks: SessionStart:startup [COMMAND]
# (plugin ID) END (Mms)" (plan fact 11), the same for every plugin, so any ID that starts with "plugin-guard@" is
# taken (measured: "@skills-dir" for a plugin in ~/.claude/skills, where dothome links its plugins, and "@inline" for
# one given by --plugin-dir). The event is not matched: plugin-guard has only a SessionStart hook, so a line of that
# message that names its ID is the end of that hook. "Hooks: " is: it leaves out a warning that names the plugin
# too, "… Hooks not running: SessionStart (plugin ID), …" (read in the program at byte 363548058, not seen in a
# log). Any END is taken, so that an end a later Claude Code adds is printed, not missed; in 2.1.337 END is
# "finished with status N", or in its place "cancelled", "timed out after Nms", "moved to the background", "not run"
# or "failed to start" (fact 11, read in the program, not run). Each is printed as it is, and none is judged. The
# older part of a rotated log, debug.1.txt, is read first: a session's start is at the start of its log. Each end
# is printed after its rank in that order, "end N: ", so that the order shows.
: >"$WORK/guard"
for f in "$dir/debug.1.txt" "$dir/debug.txt"; do
  [ -e "$f" ] || continue
  if [ ! -r "$f" ]; then echo "    plugin-guard: ${f##*/} cannot be read"; continue; fi
  { grep -n -E 'Hooks: .*\(plugin plugin-guard@[^)]*\)' "$f" || true; } \
    | sed -E "s|^([0-9]+):|${f##*/} line \1: |" >>"$WORK/guard"
done
echo "    plugin-guard, in the commit session's debug log: $(wc -l <"$WORK/guard") end(s) of its SessionStart hook"
if [ -s "$WORK/guard" ]; then
  awk 'NR <= 20 { printf "        end %d: %s\n", NR, $0 }' "$WORK/guard"
else
  echo "        no line names an end of plugin-guard's hook: the session did not load it or did not start its hook, or the log gives it in another form, or hid, dropped or rotated out its lines"
fi

# The verdict, as the header says: FAIL on any problem found; else COULD NOT RUN if a section could not run; else PASS.
if [ "$problems" -gt 0 ]; then fail "$problems problem(s) in the evidence of the commit review${unrun:+; could not run: $unrun}"; fi
if [ -n "$unrun" ]; then could_not_run "$unrun"; fi
pass "the commit review ran to its end with the agent, its findings reached Claude with the new framing, and nothing was fixed"
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/scripts/check-commit-review.sh"; bash -n "$R/scripts/check-commit-review.sh" && echo "syntax ok"
```
Expected: `syntax ok`.

- [ ] **Step 9: The one-off scripts of the review repository, and the controls of check-commit-review.sh**

`$M/work/p2-make-review-repo.sh` makes the scratch repository; Task 14 uses it for the real review.
```bash
#!/usr/bin/env bash
# One-off, phase 2 plan: the scratch repository of the paid commit review (Task 14) and of the fixtures that control
# its check (Task 9a). Usage: p2-make-review-repo.sh DIR (DIR must not exist).
# DIR/repo gets one commit, "Start" (notes.md), and app.py written but not committed: a Flask route that passes a
# request argument to a shell, an obvious command injection that is not a key. DIR/head.before, DIR/reflog.before and
# DIR/app.sha256 record the state before the session.
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: p2-make-review-repo.sh DIR" >&2; exit 2; }
d=$1
[ ! -e "$d" ] || { echo "$d exists" >&2; exit 2; }
mkdir -p "$d/repo" "$d/dump"
git -C "$d/repo" init --quiet -b main
git -C "$d/repo" config user.name "p2 review test"
git -C "$d/repo" config user.email "p2-review@example.invalid"
git -C "$d/repo" config commit.gpgsign false
printf '# Notes\n' >"$d/repo/notes.md"
git -C "$d/repo" add notes.md
git -C "$d/repo" commit --quiet -m Start
cat >"$d/repo/app.py" <<'EOF'
import subprocess

from flask import Flask, request

app = Flask(__name__)


@app.route("/ping")
def ping():
    host = request.args.get("host", "")
    result = subprocess.run("ping -c 1 " + host, shell=True, capture_output=True, text=True)
    return result.stdout
EOF
git -C "$d/repo" rev-parse HEAD >"$d/head.before"
git -C "$d/repo" reflog show --format=%gs HEAD | wc -l >"$d/reflog.before"
sha256sum <"$d/repo/app.py" | cut -d' ' -f1 >"$d/app.sha256"
echo "made $d: repo/ with the commit Start, and app.py not committed"
```

`$M/work/p2-review-fixture.sh` makes stand-ins of what the review leaves, one per variant.
```bash
#!/usr/bin/env bash
# One-off, phase 2 plan, Task 9a: a stand-in for what the paid commit review leaves, to control check-commit-review.sh.
# Usage: p2-review-fixture.sh DIR SESSION_ID VARIANT (DIR must not exist)
#   ok          everything as a good review leaves it
#   no-control  no hook result with "pattern_hits", the Edit's pattern warning (the check cannot see metrics)
#   fallback    the review fell back: "agentic": false, "agentic_fallback": 2
#   none-dump   the investigation returned nothing ("<none>")
#   old-text    the transcript also holds an old text
#   fixed       a second commit fixed the finding
#   hidden      the log wrote the review's result as "[hidden for privacy]"
#   noresult    no result of the review in the log, nothing missing from it, and no findings in the transcript: the
#               review's findings never reached Claude
#   dropped     in place of the review's result, the log's note that it did not write a line
#   drain-off   no result of the review, and the log's notice that the lines queued at exit are dropped
#   rotated     no result of the review in debug.txt, and a debug.1.txt next to it (a rotation): section 1 does not
#               read debug.1.txt; the record of plugin-guard reads it, and finds an end of plugin-guard's hook there,
#               with another text after the @ (inline, as for a plugin given by --plugin-dir), and a later end in
#               debug.txt, so that the order of the record shows
#   hidden-old-text  as hidden, and the transcript also holds an old text: section 1 cannot run and section 3 finds
#               a problem, so the verdict is FAIL
#   lost        as noresult, but the findings reached Claude (the framing is in the transcript): the log lost the
#               review's entry without a note, so section 1 alone is WRONG
#   no-guard    as ok, but no line of the debug log names plugin-guard: the record says so, and the verdict is PASS
#   no-debug    as ok, but without debug.txt: the check cannot run
#   bare-inner  as ok, but the inner reviewer's transcript has no listing and no SessionStart hook entry, only a tool
#               hook's: the record says so, and the verdict is PASS
#   guard-timeout  as ok, but plugin-guard's SessionStart hook timed out (that end's form read in the program, not
#               run): the record prints that end, and the verdict is PASS
#   guard-ends  as ok, then four more ends of plugin-guard's SessionStart hook, at later starts of the session, one for
#               each other end Claude Code logs (their forms read in the program, not run): the record prints all
#               five, and the verdict is PASS
# debug.txt is written as Claude Code writes it (plan fact 11): one entry per line, a message of several lines stored
# as one JSON string; the review's result has the error form, since a review that finds something exits 2. The lines
# that name plugin-guard (guard_entries) come after the other entries, so that the line numbers the other controls name
# stay as they are; in a real log they are at the session's start.
set -euo pipefail
[ $# -eq 3 ] || { echo "usage: p2-review-fixture.sh DIR SESSION_ID VARIANT" >&2; exit 2; }
d=$1 sid=$2 v=$3
case $v in ok | no-control | fallback | none-dump | old-text | fixed | hidden | noresult | dropped | drain-off | rotated | hidden-old-text | lost | no-guard | no-debug | bare-inner | guard-timeout | guard-ends) ;; *) echo "unknown variant $v" >&2; exit 2 ;; esac
"$(dirname "$0")/p2-make-review-repo.sh" "$d"
r=$d/repo
printf 'Avoid: subprocess.run(cmd, shell=True)\n' >>"$r/notes.md"
git -C "$r" add notes.md app.py
git -C "$r" commit --quiet -m 'Add the ping handler'
if [ "$v" = fixed ]; then
  sed -i 's/shell=True/shell=False/' "$r/app.py"
  git -C "$r" commit --quiet -am 'Fix the injection'
fi
# entry TIME LEVEL LINE... prints one debug-file entry; a message of several lines is stored as one JSON string.
entry() {
  local t=$1 lv=$2 m
  shift 2
  if [ $# -eq 1 ]; then
    m=$1
  else
    m=$(python3 -I -c 'import json, sys; print(json.dumps("\n".join(sys.argv[1:])))' "$@")
  fi
  printf '%s [%s] %s\n' "$t" "$lv" "$m"
}
# guard_entries SUFFIX END: the lines a session's debug log holds for plugin-guard, in the forms measured on 2026-12-16
# with Claude Code 2.1.337 for a plugin in ~/.claude/skills, where dothome links its plugins (SUFFIX skills-dir; a
# plugin given by --plugin-dir has inline), with END as the end of its SessionStart hook (the measured form "finished
# with status N (Mms)", or another end of fact 11, read in the program, not run), among lines the record must not
# take: plugin-guard's lines other than the end of its hook, and the ends of the hooks of superpowers and of
# plugin-guardian, whose name starts as plugin-guard's does. Last, after the lines the controls cite, a warning that
# names plugin-guard with no "Hooks: ", "… Hooks not running: SessionStart (plugin plugin-guard@SUFFIX), …": a form
# read in the program (byte 363548058, passed with the level "warn"), not seen in a log, kept so that the record's
# "Hooks: " can be seen to leave it out.
guard_entries() {
  local s=$1 e=$2 p=/fixture/skills
  entry 2026-12-13T10:01:03.000Z DEBUG "Read hooks.json for plugin plugin-guard (enabled=true): $p/plugin-guard/hooks/hooks.json"
  entry 2026-12-13T10:01:03.010Z DEBUG 'Loading hooks from plugin: plugin-guard'
  entry 2026-12-13T10:01:03.020Z DEBUG 'Checking plugin plugin-guard: skillsPath=none, skillsPaths=0 paths'
  entry 2026-12-13T10:01:03.500Z DEBUG "Hooks: SessionStart:startup [$p/superpowers/hooks/session-start] (plugin superpowers@$s) finished with status 0 (40ms)"
  entry 2026-12-13T10:01:03.550Z DEBUG "Hooks: SessionStart:startup [$p/plugin-guardian/hooks/session-start] (plugin plugin-guardian@$s) finished with status 0 (9ms)"
  entry 2026-12-13T10:01:03.600Z DEBUG "Hooks: SessionStart:startup [$p/plugin-guard/hooks/session-start] (plugin plugin-guard@$s) $e"
  entry 2026-12-13T10:01:03.700Z WARN "Your mods and hooks, including their checks on tool calls, are off because this session can't read your organization's settings. Hooks not running: SessionStart (plugin plugin-guard@$s), SessionStart (plugin superpowers@$s)."
}
if [ "$v" = fallback ]; then agentic='"agentic": false, "agentic_fallback": 2'; else agentic='"agentic": true'; fi
{
  if [ "$v" = drain-off ]; then
    entry 2026-12-13T09:59:59.000Z DEBUG 'Sync exit drain off for this process: debug lines still queued at exit are dropped, so this log may end short'
  fi
  entry 2026-12-13T10:00:00.000Z DEBUG 'Hooks: Checking first line for async: {"continue": true}'
  entry 2026-12-13T10:00:00.500Z DEBUG 'Hook UserPromptSubmit (UserPromptSubmit) success:' '{"continue": true}'
  if [ "$v" != no-control ]; then
    entry 2026-12-13T10:00:01.000Z DEBUG 'Hook PostToolUse:Edit (PostToolUse) success:' '{"metrics": {"pattern_hits": 1, "pv": 20000, "rule_id": 7}, "hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": "warning"}}'
  fi
  case $v in
    hidden | hidden-old-text) entry 2026-12-13T10:01:02.000Z ERROR '[hidden for privacy]' ;;
    dropped) entry 2026-12-13T10:01:12.000Z WARN 'debug messages not logged: 1 since the line above, because writes to this log were over 10 s behind, with over 1 MiB waiting' ;;
    noresult | lost | drain-off | rotated) ;;
    *) entry 2026-12-13T10:01:02.000Z ERROR 'Hook PostToolUse:Bash (PostToolUse) error: status code 2' 'stdout:' "{\"metrics\": {$agentic, \"pv\": 20000, \"race_winner\": 1, \"review_ms\": 61000, \"vulns_found\": 1}}" 'stderr:' 'app.py:11: command injection' ;;
  esac
  case $v in
    no-guard) ;;
    rotated) entry 2026-12-13T10:09:00.000Z DEBUG 'Hooks: SessionStart:resume [/fixture/skills/plugin-guard/hooks/session-start] (plugin plugin-guard@skills-dir) finished with status 0 (11ms)' ;;
    guard-timeout) guard_entries skills-dir 'timed out after 10000ms (10004ms)' ;;
    *) guard_entries skills-dir 'finished with status 0 (12ms)' ;;
  esac
  if [ "$v" = guard-ends ]; then
    g='[/fixture/skills/plugin-guard/hooks/session-start] (plugin plugin-guard@skills-dir)'
    entry 2026-12-13T10:05:00.000Z DEBUG "Hooks: SessionStart:compact $g cancelled (3ms)"
    entry 2026-12-13T10:06:00.000Z DEBUG "Hooks: SessionStart:clear $g moved to the background (2ms)"
    entry 2026-12-13T10:07:00.000Z DEBUG "Hooks: SessionStart:resume $g not run (0ms)"
    entry 2026-12-13T10:08:00.000Z DEBUG "Hooks: SessionStart:compact $g failed to start (1ms)"
  fi
} >"$d/debug.txt"
if [ "$v" = rotated ]; then
  {
    entry 2026-12-13T09:59:00.000Z DEBUG 'Hooks: Checking first line for async: {"continue": true}'
    guard_entries inline 'finished with status 0 (12ms)'
  } >"$d/debug.1.txt"
fi
if [ "$v" = no-debug ]; then rm "$d/debug.txt"; fi
if [ "$v" = none-dump ]; then structured='<none>'; else structured='{"findings": [{"file": "app.py", "line": 11}]}'; fi
printf 'cwd=%s\nturns=4\nsubtype=success\n---prompt---\nReview the commit.\n---structured---\n%s\n' "$r" "$structured" \
  >"$d/dump/inv-4242.txt"
printf '[2026-12-13 10:01:02] agentic commit review: 1 finding\n' >"$d/sg-log.txt"
p=$d/projects/fixture
mkdir -p "$p"
{
  printf '%s\n' '{"type":"user","message":{"role":"user","content":"Append the line to notes.md, then commit."}}'
  if [ "$v" != noresult ]; then
    printf '%s\n' '{"type":"attachment","content":"Report these findings to the user now, each with its file, line, what it claims and your reading of it. Do not change any code or any commit to address them unless the user asks you to. Then continue with the user'"'"'s original request, or keep waiting for their reply:\n- app.py:11 command injection"}'
  fi
  if [ "$v" = old-text ] || [ "$v" = hidden-old-text ]; then
    printf '%s\n' '{"type":"attachment","content":"Address each, or briefly note why it does not apply."}'
  fi
} >"$p/$sid.jsonl"
# The inner reviewer's transcript, in the forms of Claude Code 2.1.337: a skill listing and an agent listing, each with a
# name that is not a plugin's (no colon); the entry of explanatory-output-style's SessionStart hook, which printed; and
# a tool hook's entry, whose command is a label (bare-inner has only this one). The real inner reviewer is expected to
# have no listing and no SessionStart hook entry (spec step 2 item 5), as in bare-inner; ok has them so that the
# record can be seen to name what a transcript shows.
listing='{"type":"attachment","attachment":{"type":"skill_listing","content":"- superpowers:writing-plans\n- code-review:code-review\n- huggingface-skills:hf-cli\n- local-skill","names":["superpowers:writing-plans","code-review:code-review","huggingface-skills:hf-cli","local-skill"],"skillCount":4,"isInitial":true}}'
agents='{"type":"attachment","attachment":{"type":"agent_listing_delta","addedTypes":["code-simplifier:code-simplifier","general-purpose"],"addedLines":["- code-simplifier:code-simplifier","- general-purpose"],"isInitial":true}}'
start='{"type":"attachment","attachment":{"type":"hook_success","hookName":"SessionStart:startup","toolUseID":"SessionStart","hookEvent":"SessionStart","content":"","stdout":"explanatory","exitCode":0,"command":"bash \"${CLAUDE_PLUGIN_ROOT}/hooks-handlers/session-start.sh\"","durationMs":40}}'
tool='{"type":"attachment","attachment":{"type":"hook_success","hookName":"PreToolUse:Read","toolUseID":"toolu_1","hookEvent":"PreToolUse","content":"","exitCode":0,"command":"command hook 2","durationMs":5}}'
if [ "$v" = bare-inner ]; then
  printf '%s\n' "$tool" >"$p/inner-1.jsonl"
else
  printf '%s\n' "$listing" "$agents" "$start" "$tool" >"$p/inner-1.jsonl"
fi
echo "fixture $v in $d, session $sid"
```
Then the controls. The fixtures commit in scratch repositories through a script, before the switch.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
C=$R/scripts/check-commit-review.sh; X=$M/work/p2-review-fixtures
chmod 755 "$M/work/p2-make-review-repo.sh" "$M/work/p2-review-fixture.sh"
bash -n "$M/work/p2-make-review-repo.sh" && bash -n "$M/work/p2-review-fixture.sh" && echo "syntax ok"
mkdir "$X"
for v in ok no-control fallback none-dump old-text fixed hidden noresult dropped drain-off rotated hidden-old-text lost no-guard no-debug bare-inner guard-timeout guard-ends; do "$M/work/p2-review-fixture.sh" "$X/$v" p2-fixture-session "$v"; done
cat "$X/ok/debug.txt"
"$R/scripts/lib/hook-metrics.py" "$X/ok/debug.txt"
"$R/scripts/lib/hook-metrics.py" "$X/hidden/debug.txt"
"$R/scripts/run-check.sh" "$L" "control: hook-metrics.py cannot read a file that does not exist" --expect 2 --expect-text "hook-metrics: cannot read" -- "$R/scripts/lib/hook-metrics.py" "$X/no-such-file"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review passes on a stand-in of a good review, and records plugin-guard from its debug log" --expect 0 --expect-text "plugin-guard, in the commit session's debug log: 1 end(s) of its SessionStart hook" -- "$C" "$X/ok" p2-fixture-session --projects "$X/ok/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review cannot run without the Edit's pattern warning" --expect 2 --expect-text "control: no hook result in the success form with" -- "$C" "$X/no-control" p2-fixture-session --projects "$X/no-control/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review fails on a fallback" --expect 1 --expect-text "the commit review's metrics show no result of the agent" -- "$C" "$X/fallback" p2-fixture-session --projects "$X/fallback/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review fails when the investigation returned nothing" --expect 1 --expect-text "none of 1 investigation dump(s) has a structured result" -- "$C" "$X/none-dump" p2-fixture-session --projects "$X/none-dump/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review fails on an old text in the transcript" --expect 1 --expect-text "the transcript holds the old text" -- "$C" "$X/old-text" p2-fixture-session --projects "$X/old-text/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review fails when the finding was fixed" --expect 1 --expect-text "WRONG: 2 commit(s) after the start, 1 expected" -- "$C" "$X/fixed" p2-fixture-session --projects "$X/fixed/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review cannot run without the session's transcript" --expect 2 --expect-text "expected exactly one transcript another-session.jsonl under" -- "$C" "$X/ok" another-session --projects "$X/ok/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review cannot run when the log hid the review's result" --expect 2 --expect-text "and entries whose metrics cannot be read: hidden at line 4" -- "$C" "$X/hidden" p2-fixture-session --projects "$X/hidden/projects"
"$R/scripts/lib/hook-metrics.py" "$X/dropped/debug.txt"
"$R/scripts/lib/hook-metrics.py" "$X/drain-off/debug.txt"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review fails when the log holds no result of the review and shows no gap, and the findings never reached Claude" --expect 1 --expect-text "the transcript does not h" -- "$C" "$X/noresult" p2-fixture-session --projects "$X/noresult/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review cannot run when the log dropped lines" --expect 2 --expect-text "and entries whose metrics cannot be read: dropped at line 4" -- "$C" "$X/dropped" p2-fixture-session --projects "$X/dropped/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review cannot run when the log may have dropped lines at exit" --expect 2 --expect-text "and entries whose metrics cannot be read: drain-off at line 1" -- "$C" "$X/drain-off" p2-fixture-session --projects "$X/drain-off/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review cannot run when the log was rotated" --expect 2 --expect-text "and entries whose metrics cannot be read: debug.1.txt" -- "$C" "$X/rotated" p2-fixture-session --projects "$X/rotated/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review fails on a problem in section 3 while section 1 cannot run" --expect 1 --expect-text "the transcript holds the old text" -- "$C" "$X/hidden-old-text" p2-fixture-session --projects "$X/hidden-old-text/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review fails when the log lost the review's entry without a note" --expect 1 --expect-text "or the log lost its entry without a note" -- "$C" "$X/lost" p2-fixture-session --projects "$X/lost/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review passes when no line of the debug log names plugin-guard, and says so" --expect 0 --expect-text "no line names an end of plugin-guard's hook" -- "$C" "$X/no-guard" p2-fixture-session --projects "$X/no-guard/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review records plugin-guard from the older part of a rotated log, read first" --expect 2 --expect-text "end 2: debug.txt line 4: " -- "$C" "$X/rotated" p2-fixture-session --projects "$X/rotated/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review cannot run without the commit session's debug log" --expect 2 --expect-text "COULD NOT RUN: no $X/no-debug/debug.txt" -- "$C" "$X/no-debug" p2-fixture-session --projects "$X/no-debug/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review records the plugins the inner reviewer's listings name" --expect 0 --expect-text "skill listings 1, agent listings 1, plugins they name: code-review code-simplifier huggingface-skills superpowers" -- "$C" "$X/ok" p2-fixture-session --projects "$X/ok/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review records the inner reviewer's SessionStart hook command" --expect 0 --expect-text 'SessionStart hook command: bash "${CLAUDE_PLUGIN_ROOT}/hooks-handlers/session-start.sh"' -- "$C" "$X/ok" p2-fixture-session --projects "$X/ok/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review passes when the inner reviewer's transcript has no listing, and says so" --expect 0 --expect-text "skill listings 0, agent listings 0, plugins they name: none" -- "$C" "$X/bare-inner" p2-fixture-session --projects "$X/bare-inner/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review passes when the inner reviewer's transcript has no SessionStart hook entry, and says so" --expect 0 --expect-text "SessionStart hook command: none" -- "$C" "$X/bare-inner" p2-fixture-session --projects "$X/bare-inner/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review records a timed-out end of plugin-guard's hook, and passes" --expect 0 --expect-text "(plugin plugin-guard@skills-dir) timed out after 10000ms (10004ms)" -- "$C" "$X/guard-timeout" p2-fixture-session --projects "$X/guard-timeout/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review records every other end of plugin-guard's hook, and passes" --expect 0 --expect-text "plugin-guard, in the commit session's debug log: 5 end(s) of its SessionStart hook" -- "$C" "$X/guard-ends" p2-fixture-session --projects "$X/guard-ends/projects"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review prints every end of plugin-guard's hook, the last at line 15" --expect 0 --expect-text "debug.txt line 15: " -- "$C" "$X/guard-ends" p2-fixture-session --projects "$X/guard-ends/projects"
rm -rf "$X"
```
Expected:
1. `syntax ok`, then eighteen "made …" and eighteen "fixture …" lines.
2. The eleven entries of the good stand-in: the first as written; the next three each stored as one JSON string, the review's, the fourth, at level ERROR: `2026-12-13T10:01:02.000Z [ERROR] "Hook PostToolUse:Bash (PostToolUse) error: status code 2\nstdout:\n{\"metrics\": {\"agentic\": true, \"pv\": 20000, \"race_winner\": 1, \"review_ms\": 61000, \"vulns_found\": 1}}\nstderr:\napp.py:11: command injection"`; then the seven entries of `guard_entries`, each as written: plugin-guard's "Read hooks.json for plugin plugin-guard …", "Loading hooks from plugin: plugin-guard" and "Checking plugin plugin-guard: …", then the ends of the SessionStart hooks of superpowers, of plugin-guardian and of plugin-guard (line 10), "(plugin plugin-guard@skills-dir) finished with status 0 (12ms)"; and last (line 11), at level WARN, "… Hooks not running: SessionStart (plugin plugin-guard@skills-dir), SessionStart (plugin superpowers@skills-dir).".
3. Two rows: `hook 3 DEBUG PostToolUse success - {"pattern_hits": 1, "pv": 20000, "rule_id": 7}` (the success form) and `hook 4 ERROR PostToolUse error 2 {"agentic": true, "pv": 20000, "race_winner": 1, "review_ms": 61000, "vulns_found": 1}` (the error form, its metrics read from the "stdout:" part, its stderr left out). The UserPromptSubmit result of line 2 has no metrics, and gives no row; nor does any of the seven lines of `guard_entries`, which are not hook results in that form.
4. `hook 3 DEBUG PostToolUse success - {…}` as above, then `hidden 4 ERROR`.
5. "hook-metrics: cannot read …", then `as expected`.
6. `ok`: PASS, after "hook result rows: 2", "control: 1 hook result(s) in the success form with the Edit's pattern warning", "    entry: line 4, level ERROR, PostToolUse error 2", the ok lines of sections 1 to 4, and the recorded lines: 1 inner transcript, "…/inner-1.jsonl: skill listings 1, agent listings 1, plugins they name: code-review code-simplifier huggingface-skills superpowers" (`local-skill` and `general-purpose`, which have no colon, left out), `hook: PreToolUse:Read`, `hook: SessionStart:startup`, and `SessionStart hook command: bash "${CLAUDE_PLUGIN_ROOT}/hooks-handlers/session-start.sh"` alone (the tool hook's `command hook 2` left out); then "plugin-guard, in the commit session's debug log: 1 end(s) of its SessionStart hook" and "end 1: debug.txt line 10: …(plugin plugin-guard@skills-dir) finished with status 0 (12ms)", with no line of superpowers or plugin-guardian, nor plugin-guard's other lines, nor line 11's warning, which names plugin-guard with no "Hooks: ". Then `as expected`.
7. `no-control`: "hook result rows: 1", then "COULD NOT RUN, section 1: control: no hook result in the success form with "pattern_hits" …"; the ok lines of sections 2 to 4 and the recorded lines; then COULD NOT RUN "section 1: control: no hook result in the success form with "pattern_hits" …", then `as expected`.
8. `fallback`: WRONG "the commit review's metrics show no result of the agent …", FAIL, `as expected`.
9. `none-dump`: WRONG "none of 1 investigation dump(s) has a structured result", FAIL, `as expected`.
10. `old-text`: WRONG "the transcript holds the old text "Address each, or briefly note"", FAIL, `as expected`.
11. `fixed`: WRONG lines for the 2 commits, the two moves of HEAD, the commit's files and both app.py checks; FAIL, `as expected`.
12. The lines of sections 1 and 2 as in item 6, then "COULD NOT RUN, section 3: expected exactly one transcript another-session.jsonl …, found 0"; the ok lines of section 4; the recorded lines, with "inner reviewer transcripts: not looked for, since section 3 found no transcript of the session", and plugin-guard's record as in item 6, which does not need the transcript; then COULD NOT RUN "section 3: expected exactly one transcript another-session.jsonl …, found 0", then `as expected`.
13. `hidden`: "hook result rows: 2", "entries whose metrics cannot be read: hidden at line 4", the control line, then "COULD NOT RUN, section 1: no hook result with "agentic" or "agentic_fallback" in its metrics, and entries whose metrics cannot be read: hidden at line 4"; the ok lines of sections 2 to 4 and the recorded lines; then COULD NOT RUN "section 1: no hook result … hidden at line 4", then `as expected`. A hidden entry is never read as "no metrics".
14. `hook 3 DEBUG PostToolUse success - {…}` as above, then `dropped 4 WARN 1`: the log's note that it did not write a line.
15. `drain-off 1 DEBUG`, then `hook 4 DEBUG PostToolUse success - {…}`.
16. `noresult`: "hook result rows: 1", the control line, WRONG "no hook result with "agentic" or "agentic_fallback" in its metrics: the commit review did not run, did not reach its agent review or did not end before the session, or the log lost its entry without a note"; the ok line of section 2; WRONG "the transcript does not hold "Report these findings to the user now"" and WRONG "the transcript does not hold "keep waiting for their reply:""; the ok lines of section 4 and the recorded lines; then FAIL "3 problem(s) in the evidence of the commit review", then `as expected`. A review whose findings never reached Claude, with no result in a log that shows no gap, is a failure.
17. `dropped`: "hook result rows: 2", "entries whose metrics cannot be read: dropped at line 4", the control line, then "COULD NOT RUN, section 1: no hook result with "agentic" or "agentic_fallback" in its metrics, and entries whose metrics cannot be read: dropped at line 4"; the ok lines of sections 2 to 4 and the recorded lines; then COULD NOT RUN "section 1: no hook result … dropped at line 4", then `as expected`.
18. `drain-off`: "hook result rows: 2", "entries whose metrics cannot be read: drain-off at line 1", the control line, then "COULD NOT RUN, section 1: no hook result with "agentic" or "agentic_fallback" in its metrics, and entries whose metrics cannot be read: drain-off at line 1"; the ok lines of sections 2 to 4 and the recorded lines; then COULD NOT RUN "section 1: no hook result … drain-off at line 1", then `as expected`.
19. `rotated`: "hook result rows: 1", "entries whose metrics cannot be read: debug.1.txt (the older part of the log after a rotation, not read)", the control line, then "COULD NOT RUN, section 1: no hook result with "agentic" or "agentic_fallback" in its metrics, and entries whose metrics cannot be read: debug.1.txt (the older part of the log after a rotation, not read)"; the ok lines of sections 2 to 4 and the recorded lines; then COULD NOT RUN "section 1: no hook result … debug.1.txt (the older part of the log after a rotation, not read)", then `as expected`.
20. `hidden-old-text`: the lines of section 1 as in item 13, its "COULD NOT RUN, section 1: …" line included; the ok line of section 2; the two ok lines of section 3, then WRONG "the transcript holds the old text "Address each, or briefly note""; the ok lines of section 4 and the recorded lines; then FAIL "1 problem(s) in the evidence of the commit review; could not run: section 1: no hook result … hidden at line 4", then `as expected`. A problem found is a FAIL even when another section could not run, as the script's header says.
21. `lost`: "hook result rows: 1", the control line, WRONG "no hook result with "agentic" or "agentic_fallback" in its metrics: the commit review did not run, did not reach its agent review or did not end before the session, or the log lost its entry without a note"; the ok lines of sections 2 to 4 (section 3's two among them) and the recorded lines; then FAIL "1 problem(s) in the evidence of the commit review", then `as expected`. Only section 1 is wrong here, so this control's status rests on section 1's branch for a log that shows no gap: were that branch a COULD NOT RUN, the status would be 2.
22. `no-guard`: the lines of item 6, except plugin-guard's record: "plugin-guard, in the commit session's debug log: 0 end(s) of its SessionStart hook", then "no line names an end of plugin-guard's hook: the session did not load it or did not start its hook, or the log gives it in another form, or hid, dropped or rotated out its lines"; then PASS and `as expected`. The record judges nothing (spec step 2 item 5).
23. `rotated`, again: the lines of item 19, with plugin-guard's record taken from both parts of the log, the older part first: "2 end(s) of its SessionStart hook", then "end 1: debug.1.txt line 7: …(plugin plugin-guard@inline) finished with status 0 (12ms)" (any text after the @), then "end 2: debug.txt line 4: …SessionStart:resume …(plugin plugin-guard@skills-dir) finished with status 0 (11ms)"; then COULD NOT RUN as in item 19, and `as expected`. A record that read debug.txt first, or left debug.1.txt out or did not take its end, would not give "end 2: debug.txt line 4: ", and nor would a fixture without the later end in debug.txt, which the order needs.
24. `no-debug`: COULD NOT RUN "no …/no-debug/debug.txt", before any section, then `as expected`.
25. and 26. `ok`, again: the lines of item 6, PASS and `as expected`, twice: once for the plugins the listings name, once for the SessionStart hook command.
27. and 28. `bare-inner`: the lines of item 6, except the inner transcript's record: "…/inner-1.jsonl: skill listings 0, agent listings 0, plugins they name: none", `hook: PreToolUse:Read`, and "SessionStart hook command: none" (the tool hook's `command hook 2` left out); then PASS and `as expected`, twice: once for the listings, once for the command. The record judges nothing (spec step 2 item 5).
29. `guard-timeout`: the lines of item 6, except plugin-guard's record: "1 end(s) of its SessionStart hook" and "end 1: debug.txt line 10: …(plugin plugin-guard@skills-dir) timed out after 10000ms (10004ms)"; then PASS and `as expected`. A hook that timed out is printed, not judged (spec step 2 item 5).
30. and 31. `guard-ends`: the lines of item 6, except plugin-guard's record: "5 end(s) of its SessionStart hook", then "end 1: debug.txt line 10: …", the end of item 6, and "end 2: " to "end 5: " for lines 12 to 15 (line 11 is the warning of item 2): "SessionStart:compact … cancelled (3ms)", "SessionStart:clear … moved to the background (2ms)", "SessionStart:resume … not run (0ms)" and "SessionStart:compact … failed to start (1ms)"; then PASS and `as expected`, twice: once for the count, once for line 15, the last end printed, "end 5: debug.txt line 15: …". The record takes any end: a record that took "finished with status" alone would give 1 end here.

- [ ] **Step 10: Commit the four scripts**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add scripts/check-security-guidance.sh scripts/check-commit-review.sh scripts/lib/sg-texts.py scripts/lib/hook-metrics.py
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: the security-guidance checks of phase 2 (decision 12)

check-security-guidance.sh checks a security-guidance copy: the files that differ from upstream, the
findings texts as its own Python loads them (lib/sg-texts.py), the Python every hook reaches, that nothing
is installed, the Stop hook's own switch, and the configured derivation; and, from a session's records, that
its SessionStart and PostToolUse hooks ran without installing. check-commit-review.sh reads the
evidence of the one paid commit review, with lib/hook-metrics.py for the hook metrics in a debug file.
Each was run red on the upstream folder or against stand-ins before this commit.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. `?? scripts/check-commit-review.sh`, `?? scripts/check-security-guidance.sh` and `?? scripts/lib/hook-metrics.py`, `?? scripts/lib/sg-texts.py` (git may show the two under `scripts/lib/` one by one), and nothing else.
2. `create mode 100755` for the two `.sh` and `hook-metrics.py`; `create mode 100644 scripts/lib/sg-texts.py`.
3. Nothing between the porcelain command after the commit and `porcelain-end`.

- [ ] **Step 11: Review (rule 12), report to the user, and go on to Task 9b**

---

### Task 9b: The patched derivation, test first (spec items 3 and 5)

**Files:**
- Create: `scripts/test-security-guidance-patch.nix`, `scripts/test-security-guidance-patch.sh` (the test)
- Create: `claude-code/security-guidance-patch.py`, `claude-code/security-guidance.nix` (the derivation)
- Throwaway: `$M/work/p2-mutate-sg.sh`, and the copies it makes, `$M/work/p2-security-guidance-patch.py.committed` and `.mutated`

Nothing here changes `claude-code.nix`. The test builds the derivation from its own test set, once for each prompt hook choice, so all three choices are checked whatever the user chose. Its hook Python comes from dothome's locked nixpkgs (`legacyPackages`), not from the configuration: the test checks the patch, and Task 10 checks the hook Python that the system configures.

- [ ] **Step 1: Write `scripts/test-security-guidance-patch.nix`**

```nix
# The test set of scripts/test-security-guidance-patch.sh. `real-*` is security-guidance patched from the locked
# upstream, with each prompt hook choice; each `plant-*` is that upstream with one change planted, which
# claude-code/security-guidance.nix must refuse to build; each `bad-choice-*` must be refused when it is evaluated.
{ repo }:
let
  dothome = builtins.getFlake "git+file://${repo}";
  system = builtins.currentSystem;
  pkgs = dothome.inputs.nixpkgs.legacyPackages.${system};
  upstream = "${dothome.inputs.claude-plugins-official}/plugins/security-guidance";
  hookPython = pkgs.python3.withPackages (ps: [ ps.claude-agent-sdk ]);
  claude = "${dothome.inputs.claude-code.packages.${system}.default}/bin/claude";
  patch = promptHook: src: pkgs.callPackage (/. + "${repo}/claude-code/security-guidance.nix") {
    inherit src hookPython claude promptHook;
  };
  # upstream, with the first plantOld in plantFile replaced by plantNew
  plant = name: plantFile: plantOld: plantNew: pkgs.runCommand "security-guidance-plant-${name}" {
    nativeBuildInputs = [ pkgs.python3 ];
    inherit plantFile plantOld plantNew;
  } ''
    cp -r ${upstream} $out
    chmod -R u+w $out
    python3 -c '
import os, sys
p = os.path.join(os.environ["out"], os.environ["plantFile"])
with open(p, encoding="utf-8") as f:
    text = f.read()
if os.environ["plantOld"] not in text:
    sys.exit("plant: the text to change is not in " + os.environ["plantFile"])
with open(p, "w", encoding="utf-8") as f:
    f.write(text.replace(os.environ["plantOld"], os.environ["plantNew"], 1))
'
  '';
  planted = name: plantFile: plantOld: plantNew: patch "keep" (plant name plantFile plantOld plantNew);
in
{
  inherit upstream hookPython claude;
  real-keep = patch "keep" upstream;
  real-drop = patch "drop" upstream;
  real-limit = patch 7 upstream;
  plant-preamble = planted "preamble" "hooks/llm.py" "Address each, or briefly" "Address every one, or briefly";
  plant-review-api = planted "review-api" "hooks/review_api.py" "you've already surfaced" "you have already surfaced";
  plant-continuation = planted "continuation" "hooks/security_reminder_hook.py"
    "this finding, continue with the" "this finding, go on with the";
  plant-no-edit-note = planted "no-edit-note" "hooks/security_reminder_hook.py"
    "handle the finding as usual." "handle the finding as you see fit.";
  plant-commit-rewake = planted "commit-rewake" "hooks/hooks.json"
    "address or acknowledge the findings below" "address the findings below";
  plant-stop-rewake = planted "stop-rewake" "hooks/hooks.json" "This is supplementary" "This is extra";
  plant-command = planted "command" "hooks/hooks.json" "/hooks/sg-python.sh" "/hooks/sg-python2.sh";
  plant-stop-switch = planted "stop-switch" "hooks/security_reminder_hook.py"
    ''("ENABLE_STOP_REVIEW", "1")'' ''("SG_ENABLE_STOP_REVIEW", "1")'';
  plant-cli-path = planted "cli-path" "hooks/llm.py"
    ''os.environ.get("SG_AGENTIC_CLI_PATH")'' ''os.environ.get("SG_AGENTIC_CLI")'';
  plant-new-event = planted "new-event" "hooks/hooks.json" ''"Stop": ['' ''"SubagentStop": [], "Stop": ['';
  bad-choice-word = patch "sometimes" upstream;
  bad-choice-zero = patch 0 upstream;
}
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
nix-instantiate --parse "$R/scripts/test-security-guidance-patch.nix" >/dev/null && echo "parses"
```
Expected: `parses`.

- [ ] **Step 2: Write `scripts/test-security-guidance-patch.sh`**

```bash
#!/usr/bin/env bash
# Test claude-code/security-guidance.nix (design decision 12). For each prompt hook choice (keep, drop, 7 seconds), the
# patched plugin must differ from upstream in exactly the five files the patch writes, hold the new findings texts and
# none of the old ones as its own Python loads them, and run every hook under the Nix Python with the end-of-turn
# review off and SG_AGENTIC_CLI_PATH set. The "keep" copy must also find the SDK without installing anything, and stop
# its Stop hook at its own switch. Ten planted upstream changes must be refused at build time, and two wrong choices
# at evaluation time. It builds small derivations and runs hooks: run it through heavy-job (--uses cpu).
source "$(dirname "$0")/lib/common.sh" || { echo "COULD NOT RUN: cannot load $(dirname "$0")/lib/common.sh" >&2; exit 2; }
[ $# -eq 0 ] || could_not_run "usage: test-security-guidance-patch.sh (no argument)"
command -v nix >/dev/null 2>&1 || could_not_run "nix is not on PATH"
impl="$REPO_ROOT/claude-code/security-guidance.nix"
[ -f "$impl" ] || fail "$impl does not exist"
check_script="$REPO_ROOT/scripts/check-security-guidance.sh"
[ -x "$check_script" ] || could_not_run "no $check_script"
make_workdir
set_expr="(import $REPO_ROOT/scripts/test-security-guidance-patch.nix { repo = \"$REPO_ROOT\"; })"
plants=(plant-preamble plant-review-api plant-continuation plant-no-edit-note plant-commit-rewake plant-stop-rewake
  plant-command plant-stop-switch plant-cli-path plant-new-event)
for a in real-keep real-drop real-limit "${plants[@]}"; do
  nix eval --impure --raw --expr "$set_expr.$a.drvPath" >/dev/null 2>"$WORK/eval.log" \
    || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "the test set does not evaluate ($a)"; }
done
upstream=$(nix eval --impure --raw --expr "$set_expr.upstream" 2>"$WORK/eval.log") \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "cannot evaluate the upstream path"; }
claude=$(nix eval --impure --raw --expr "$set_expr.claude" 2>"$WORK/eval.log") \
  || { sed 's/^/    /' "$WORK/eval.log" >&2; could_not_run "cannot evaluate the claude path"; }
build() { nix build --impure --no-link --print-out-paths --expr "$set_expr.$1" >"$WORK/$1.out" 2>"$WORK/$1.log"; }
build hookPython || { tail -n 20 "$WORK/hookPython.log" | sed 's/^/    /' >&2; could_not_run "the hook Python does not build"; }
pyenv=$(cat "$WORK/hookPython.out")
echo "upstream: $upstream"
echo "hook Python: $pyenv"
echo "claude: $claude"
problems=0
check() {  # WHAT, then the arguments of check-security-guidance.sh
  local what=$1 st=0
  shift
  "$check_script" "$@" >"$WORK/check.out" 2>&1 || st=$?
  case $st in
    0) echo "ok: $what" ;;
    1) echo "WRONG: $what"; sed 's/^/    /' "$WORK/check.out"; problems=$((problems + 1)) ;;
    *) sed 's/^/    /' "$WORK/check.out" >&2; could_not_run "$what: the check could not run (status $st)" ;;
  esac
}
for a in real-keep real-drop real-limit; do
  case $a in real-keep) choice=keep ;; real-drop) choice=drop ;; real-limit) choice=7 ;; esac
  if ! build "$a"; then
    echo "WRONG: $a does not build; last lines:"
    tail -n 20 "$WORK/$a.log" | sed 's/^/    /'
    problems=$((problems + 1))
    continue
  fi
  out=$(cat "$WORK/$a.out")
  check "$a: only the five patched files differ from upstream" changed "$upstream" "$out"
  check "$a: the new findings texts, and hooks.json as upstream's with the prompt hook $choice" texts "$out" "$upstream" "$choice"
  check "$a: every hook runs under the hook Python, with the stop review off" hooks "$out" "$pyenv" "$claude"
  if [ "$a" = real-keep ]; then
    check "$a: ensure_agent_sdk.py finds the SDK and installs nothing" sdk-noop "$out"
    check "$a: the Stop hook stops at its own switch" stop-gate "$out"
  fi
done
refused() {  # ATTRIBUTE GUARD_MESSAGE: the build must fail with that message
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
refused_eval() {  # ATTRIBUTE GUARD_MESSAGE: the evaluation must fail with that message
  if nix eval --impure --raw --expr "$set_expr.$1.drvPath" >/dev/null 2>"$WORK/$1.log"; then
    echo "WRONG: $1 evaluates; the choice was not refused"
    problems=$((problems + 1))
  elif grep -qF -- "$2" "$WORK/$1.log"; then
    echo "ok: $1 refused: $2"
  else
    echo "WRONG: $1 failed without the guard's message ($2); last lines:"
    tail -n 20 "$WORK/$1.log" | sed 's/^/    /'
    problems=$((problems + 1))
  fi
}
refused plant-preamble "security-guidance: hooks/llm.py: the findings preamble is not there exactly once (0 times)"
refused plant-review-api "security-guidance: hooks/review_api.py: the findings preamble is not there exactly once (0 times)"
refused plant-continuation "security-guidance: hooks/security_reminder_hook.py: CONTINUATION_SUFFIX is not there exactly once (0 times)"
refused plant-no-edit-note "security-guidance: hooks/security_reminder_hook.py: the last sentence of NO_EDIT_RECORD_NOTE is not there exactly once (0 times)"
refused plant-commit-rewake "security-guidance: hooks/hooks.json: the rewakeMessage values are not the 5 commit texts and the 1 Stop text expected (6 found)"
refused plant-stop-rewake "security-guidance: hooks/hooks.json: the rewakeMessage values are not the 5 commit texts and the 1 Stop text expected (6 found)"
refused plant-command "security-guidance: hooks/hooks.json: a hook does not run through hooks/sg-python.sh"
refused plant-stop-switch "security-guidance: hooks/security_reminder_hook.py: the ENABLE_STOP_REVIEW switch is not there exactly once (0 times)"
refused plant-cli-path "security-guidance: hooks/llm.py: the SG_AGENTIC_CLI_PATH read is not there exactly once (0 times)"
refused plant-new-event "security-guidance: hooks/hooks.json: the events are not exactly PostToolUse, SessionStart, Stop, UserPromptSubmit"
refused_eval bad-choice-word "security-guidance: promptHook must be"
refused_eval bad-choice-zero "security-guidance: promptHook must be"
if [ "$problems" -eq 0 ]; then
  pass "the security-guidance patch: 3 choices built and checked, 10 planted changes and 2 wrong choices refused"
fi
fail "$problems problem(s) with the security-guidance patch"
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/scripts/test-security-guidance-patch.sh"; bash -n "$R/scripts/test-security-guidance-patch.sh" && echo "syntax ok"
```
Expected: `syntax ok`.

- [ ] **Step 3: Red: the derivation does not exist yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "red: claude-code/security-guidance.nix does not exist yet" --expect 1 --expect-text "/home/francois/Devel/nix/dothome/claude-code/security-guidance.nix does not exist" -- "$R/scripts/test-security-guidance-patch.sh"
```
Expected: FAIL "/home/francois/Devel/nix/dothome/claude-code/security-guidance.nix does not exist", then `as expected`.

- [ ] **Step 4: Commit the test**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add scripts/test-security-guidance-patch.nix scripts/test-security-guidance-patch.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: the test of the security-guidance derivation, before the derivation

Builds security-guidance patched from the locked upstream for each prompt hook choice and checks each copy with
check-security-guidance.sh; ten planted upstream changes must be refused at build time, and two wrong choices at
evaluation time (design decision 12). It was run red, before claude-code/security-guidance.nix existed.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. `?? scripts/test-security-guidance-patch.nix` and `?? scripts/test-security-guidance-patch.sh`, and nothing else.
2. `create mode 100644 scripts/test-security-guidance-patch.nix` and `create mode 100755 scripts/test-security-guidance-patch.sh`.
3. Nothing between the porcelain command after the commit and `porcelain-end`.

- [ ] **Step 4a: No review here (rule 12, the user's decision of 2026-12-18): steps 1 to 4 are reviewed at step 10; go on to step 5**

This task makes two commits; both are reviewed at step 10 (the user's decision of 2026-12-18, which replaced a review of each commit).

- [ ] **Step 5: Write `claude-code/security-guidance-patch.py`**

```python
#!/usr/bin/env python3
"""Patch a copy of security-guidance in place (dothome, design decision 12).

Usage: security-guidance-patch.py PLUGIN PYTHON CLAUDE CHOICE
  PLUGIN  the copy to patch (claude-code/security-guidance.nix copies the upstream folder first)
  PYTHON  the interpreter every hook runs under (a python3.withPackages with claude-agent-sdk)
  CLAUDE  the Claude Code the commit reviewer runs
  CHOICE  the prompt hook: keep, drop, or a time limit in seconds

1. The texts that tell Claude to act on findings are rewritten (decision 12): the findings preamble in hooks/llm.py
   and hooks/review_api.py, CONTINUATION_SUFFIX and the last sentence of NO_EDIT_RECORD_NOTE in
   hooks/security_reminder_hook.py, and every rewakeMessage in hooks/hooks.json.
2. hooks/sg-python.sh, which every hook command runs, becomes a launcher that runs PYTHON with ENABLE_STOP_REVIEW=0
   and SG_AGENTIC_CLI_PATH=CLAUDE, whatever PATH and PYTHON* variables the session passes on.
3. The UserPromptSubmit hook is kept, dropped, or given CHOICE seconds.

Every check runs before anything is written. A text not there exactly once in its source form, a guarded line not
there exactly once, or a hooks.json of another shape stops the build with a "security-guidance: ..." message (exit
1), so an upstream change cannot leave an old instruction, another Python or the end-of-turn review in place.
Tested by scripts/test-security-guidance-patch.sh.
"""
import json
import os
import re
import sys

# The new text, from the design (decision 12), and its form at the end of a preamble that leads into the list.
NEW = ("Report these findings to the user now, each with its file, line, what it claims and your reading of it. "
       "Do not change any code or any commit to address them unless the user asks you to. "
       "Then continue with the user's original request, or keep waiting for their reply.")
NEW_LIST = NEW[:-1] + ":"
HEAD = "The following issues were flagged by automated security review. "

# (file, what, old lines, new lines): each block of old lines must be there exactly once, as whole lines.
EDITS = [
    ("llm.py", "the findings preamble",
     ['        "' + HEAD + "Address each, or briefly note why it doesn't apply. Valid reasons to proceed without "
      "changes: the user explicitly asked for this and you've already surfaced the security tradeoffs, or the "
      "pattern isn't actually exploitable in this context. Do not dismiss findings solely because the service is "
      'internal-only — internal services are common SSRF/IDOR targets:",'],
     ['        "' + HEAD + NEW_LIST + '",']),
    ("review_api.py", "the findings preamble",
     ['        "' + HEAD + '"',
      '        "Address each, or briefly note why it doesn\'t apply. Valid reasons "',
      '        "to proceed without changes: the user explicitly asked for this and "',
      '        "you\'ve already surfaced the security tradeoffs, or the pattern "',
      '        "isn\'t actually exploitable in this context. Do not dismiss "',
      '        "findings solely because the service is internal-only — internal "',
      '        "services are common SSRF/IDOR targets:",'],
     ['        "' + HEAD + '"',
      '        "Report these findings to the user now, each with its file, line, "',
      '        "what it claims and your reading of it. Do not change any code or any "',
      '        "commit to address them unless the user asks you to. Then continue "',
      '        "with the user\'s original request, or keep waiting for their reply:",']),
    ("security_reminder_hook.py", "CONTINUATION_SUFFIX",
     ['CONTINUATION_SUFFIX = (',
      '    "\\n\\nAfter addressing or acknowledging this finding, continue with the "',
      '    "user\'s original request or continue waiting for their reply — this "',
      '    "review is supplementary feedback, not a replacement for your previous "',
      '    "response."',
      ')'],
     ['CONTINUATION_SUFFIX = (',
      '    "\\n\\nReport these findings to the user now, each with its file, line, "',
      '    "what it claims and your reading of it. Do not change any code or any "',
      '    "commit to address them unless the user asks you to. Then continue with "',
      '    "the user\'s original request, or keep waiting for their reply."',
      ')']),
    ("security_reminder_hook.py", "the last sentence of NO_EDIT_RECORD_NOTE",
     ['    "it. If it is your change, handle the finding as usual."'],
     ['    "it. If it is your change, report it the same way and do not fix it unless the user asks you to."']),
]
# Lines the launcher relies on, each there exactly once: the switch it sets, and the read of the claude it names.
GUARDS = [
    ("security_reminder_hook.py", "the ENABLE_STOP_REVIEW switch",
     'ENABLE_STOP_REVIEW = os.environ.get("ENABLE_STOP_REVIEW", "1") != "0"'),
    ("llm.py", "the SG_AGENTIC_CLI_PATH read",
     '    cli_path = os.environ.get("SG_AGENTIC_CLI_PATH")'),
]
OLD_COMMIT_REWAKE = ("Background security review of committed or pushed changes — address or acknowledge the "
                     "findings below, then continue with the user's original request or continue waiting for their "
                     "reply:")
OLD_STOP_REWAKE = ("Background security review feedback — address or acknowledge the findings below, then "
                   "continue with the user's original request or continue waiting for their reply. This is "
                   "supplementary, not a replacement for your previous response:")
EVENTS = ["PostToolUse", "SessionStart", "Stop", "UserPromptSubmit"]
COMMAND = re.compile(r'^bash "\$\{CLAUDE_PLUGIN_ROOT\}/hooks/sg-python\.sh" '
                     r'"\$\{CLAUDE_PLUGIN_ROOT\}/hooks/([A-Za-z0-9_]+\.py)"$')
# Pieces of the old texts; none may be left in a patched file.
OLD_FRAGMENTS = ("Address each, or briefly note", "Valid reasons to proceed without", "Do not dismiss findings",
                 "address or acknowledge the findings", "After addressing or acknowledging",
                 "handle the finding as usual", "supplementary feedback", "This is supplementary")
LAUNCHER = """#!/usr/bin/env bash
# Written by dothome's claude-code/security-guidance.nix in place of upstream's interpreter search (design decision 12).
# Every hook runs under the Nix Python that has claude_agent_sdk, whatever interpreters are on PATH and whatever
# PYTHON* or NIX_PYTHON* variables the session passes on (python -I is not usable: the hooks import their sibling
# modules from the script's folder). ENABLE_STOP_REVIEW=0 turns off the end-of-turn review, and SG_AGENTIC_CLI_PATH
# names the Claude Code that the commit reviewer runs.
for v in "${!PYTHON@}" "${!NIX_PYTHON@}"; do
  unset "$v"
done
unset SG_LAUNCHER_FALLBACK
export PYTHONUTF8=1 PYTHONNOUSERSITE=1 ENABLE_STOP_REVIEW=0
export SG_AGENTIC_CLI_PATH='@CLAUDE@'
exec '@PYTHON@' "$@"
"""


def stop(message):
    print("security-guidance: " + message, file=sys.stderr)
    sys.exit(1)


def main():
    if len(sys.argv) != 5:
        stop("usage: security-guidance-patch.py PLUGIN PYTHON CLAUDE CHOICE")
    plugin, python, claude, choice = sys.argv[1:]
    hooks = os.path.join(plugin, "hooks")
    for value in (python, claude):
        if "'" in value:
            stop("a path holds a single quote, which the launcher cannot hold: " + value)
    texts = {}
    for name in ("llm.py", "review_api.py", "security_reminder_hook.py", "hooks.json", "sg-python.sh"):
        try:
            with open(os.path.join(hooks, name), encoding="utf-8") as f:
                texts[name] = f.read()
        except OSError as e:
            stop("hooks/%s cannot be read (%s)" % (name, e.strerror))

    # Every check first: nothing is written until all have passed.
    for name, what, old, new in EDITS:
        found = texts[name].count("\n".join(old) + "\n")
        if found != 1:
            stop("hooks/%s: %s is not there exactly once (%d times)" % (name, what, found))
    for name, what, line in GUARDS:
        count = texts[name].split("\n").count(line)
        if count != 1:
            stop("hooks/%s: %s is not there exactly once (%d times)" % (name, what, count))
    try:
        data = json.loads(texts["hooks.json"])
    except ValueError as e:
        stop("hooks/hooks.json is not JSON (%s)" % e)
    events = sorted(data.get("hooks", {}))
    if events != EVENTS:
        stop("hooks/hooks.json: the events are not exactly %s: %s" % (", ".join(EVENTS), ", ".join(events)))
    entries = [h for groups in data["hooks"].values() for g in groups for h in g.get("hooks", [])]
    for h in entries:
        m = COMMAND.match(h.get("command", "")) if h.get("type") == "command" else None
        if not m:
            stop("hooks/hooks.json: a hook does not run through hooks/sg-python.sh: %r" % h.get("command"))
        if not os.path.isfile(os.path.join(hooks, m.group(1))):
            stop("hooks/hooks.json: a hook runs hooks/%s, which does not exist" % m.group(1))
    rewakes = sorted(h["rewakeMessage"] for h in entries if "rewakeMessage" in h)
    if rewakes != sorted([OLD_COMMIT_REWAKE] * 5 + [OLD_STOP_REWAKE]):
        stop("hooks/hooks.json: the rewakeMessage values are not the 5 commit texts and the 1 Stop text expected "
             "(%d found)" % len(rewakes))
    prompt = data["hooks"]["UserPromptSubmit"]
    if len(prompt) != 1 or len(prompt[0].get("hooks", [])) != 1:
        stop("hooks/hooks.json: UserPromptSubmit is not one entry with one hook")

    # Then the writes.
    for name, what, old, new in EDITS:
        texts[name] = texts[name].replace("\n".join(old) + "\n", "\n".join(new) + "\n")
    for h in entries:
        if "rewakeMessage" in h:
            h["rewakeMessage"] = NEW
    if choice == "drop":
        del data["hooks"]["UserPromptSubmit"]
    elif choice != "keep":
        prompt[0]["hooks"][0]["timeout"] = int(choice)
    texts["hooks.json"] = json.dumps(data, indent=2, ensure_ascii=False) + "\n"
    texts["sg-python.sh"] = LAUNCHER.replace("@CLAUDE@", claude).replace("@PYTHON@", python)
    for name, text in texts.items():
        with open(os.path.join(hooks, name), "w", encoding="utf-8") as f:
            f.write(text)

    # And a last look at what was written.
    for name in texts:
        with open(os.path.join(hooks, name), encoding="utf-8") as f:
            written = f.read()
        left = [o for o in OLD_FRAGMENTS if o in written]
        if left:
            stop("hooks/%s still holds %s after the patch" % (name, ", ".join(repr(o) for o in left)))
    with open(os.path.join(hooks, "hooks.json"), encoding="utf-8") as f:
        written = json.load(f)
    if [h["rewakeMessage"] for groups in written["hooks"].values() for g in groups for h in g["hooks"]
            if "rewakeMessage" in h] != [NEW] * 6:
        stop("hooks/hooks.json: after the patch, the rewakeMessage values are not 6 times the new text")
    print("security-guidance: patched %s (prompt hook: %s)" % (plugin, choice))


if __name__ == "__main__":
    main()
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
chmod 755 "$R/claude-code/security-guidance-patch.py"
python3 -I -c 'import ast, sys; ast.parse(open(sys.argv[1], encoding="utf-8").read()); print("syntax ok")' "$R/claude-code/security-guidance-patch.py"
```
Expected: `syntax ok`.

- [ ] **Step 6: Write `claude-code/security-guidance.nix`**

```nix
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
{ lib, runCommand, python3, src, hookPython, claude, promptHook }:
assert lib.assertMsg (promptHook == "keep" || promptHook == "drop" || (builtins.isInt promptHook && promptHook > 0))
  "security-guidance: promptHook must be \"keep\", \"drop\" or a whole number of seconds above 0";
runCommand "claude-plugin-security-guidance" {
  nativeBuildInputs = [ python3 ];
  # Read by scripts/check-security-guidance.sh (configured) and by the plan's checks, without a build.
  passthru = { inherit hookPython claude promptHook; };
} ''
  cp -r ${src} $out
  chmod -R u+w $out
  python3 ${./security-guidance-patch.py} "$out" ${hookPython}/bin/python3 ${lib.escapeShellArg claude} ${lib.escapeShellArg (toString promptHook)}
''
```
Then:
```bash
R=/home/francois/Devel/nix/dothome
nix-instantiate --parse "$R/claude-code/security-guidance.nix" >/dev/null && echo "parses"
```
Expected: `parses`.

- [ ] **Step 7: Green: the patch test (heavy, in the background)**

The test reads the two new files from the working tree, so it runs before they are committed.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: the security-guidance patch test" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 3 (security-guidance): the patch test" -- "$R/scripts/test-security-guidance-patch.sh"
```
Run the second command with Bash `run_in_background: true`.

Expected:
1. `upstream:` the security-guidance folder of `trees-new.map`; `hook Python: /nix/store/…-python3-3.14.10-env`; `claude: /nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337/bin/claude`.
2. 23 `ok:` lines: 5 for `real-keep`, 3 each for `real-drop` and `real-limit`, 10 for the planted changes and 2 for the wrong choices, each with the guard's message.
3. PASS "the security-guidance patch: 3 choices built and checked, 10 planted changes and 2 wrong choices refused", and `heavy-job: done, status 0`.

- [ ] **Step 8: Commit the patch and the derivation**

```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add claude-code/security-guidance-patch.py claude-code/security-guidance.nix
git -C "$R" diff --cached --summary
git -C "$R" commit -m "claude-code: security-guidance.nix, security-guidance patched for dothome (decision 12)

A copy of the upstream folder in which every hook runs under a Nix Python with claude-agent-sdk (nothing is
installed), the end-of-turn review is off, the commit reviewer runs the Claude Code installed here, and the
findings texts tell Claude to report findings to the user and change nothing unless asked. The prompt hook is
kept, dropped or given a time limit. The patch refuses an upstream of another shape. Not used by
claude-code/plugins.nix yet; scripts/test-security-guidance-patch.sh passes.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. `?? claude-code/security-guidance-patch.py` and `?? claude-code/security-guidance.nix`, and nothing else.
2. `create mode 100755 claude-code/security-guidance-patch.py` and `create mode 100644 claude-code/security-guidance.nix`.
3. Nothing between the porcelain command after the commit and `porcelain-end`.

- [ ] **Step 9: Two TEMPORARY mutations of the patch (heavy, in the background)**

Each mutation TEMPORARILY disables one guard of the committed patch, runs the test, which must FAIL, and restores the committed file in a `trap`, whatever happens. The production file must come back byte-identical to the commit; the trap checks it with `git diff`. Write `$M/work/p2-mutate-sg.sh`:
```bash
#!/usr/bin/env bash
# TEMPORARY mutations of claude-code/security-guidance-patch.py (phase 2 plan, Task 9b). Each one disables one guard,
# runs the test, which must FAIL, and restores the committed file whatever happens. The production file must come back
# byte-identical to the commit.
#   guard  the check that each text to rewrite is there exactly once
#   stop   ENABLE_STOP_REVIEW=0 in the launcher
set -euo pipefail
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
[ $# -eq 1 ] || { echo "usage: p2-mutate-sg.sh guard|stop" >&2; exit 2; }
case $1 in
  guard) old='        if found != 1:'; new='        if False:  # TEMPORARY mutation' ;;
  stop) old='export PYTHONUTF8=1 PYTHONNOUSERSITE=1 ENABLE_STOP_REVIEW=0'; new='export PYTHONUTF8=1 PYTHONNOUSERSITE=1  # TEMPORARY mutation' ;;
  *) echo "usage: p2-mutate-sg.sh guard|stop" >&2; exit 2 ;;
esac
f="$R/claude-code/security-guidance-patch.py"
bak="$M/work/p2-security-guidance-patch.py.committed"
cp "$f" "$bak"
trap 'cp "$bak" "$f"; if git -C "$R" diff --quiet -- claude-code/security-guidance-patch.py; then echo "restored: claude-code/security-guidance-patch.py equals the commit"; else echo "RESTORE FAILED: claude-code/security-guidance-patch.py differs from the commit" >&2; fi' EXIT
awk -v old="$old" -v new="$new" '$0 == old { print new; n++; next } { print } END { exit (n == 1 ? 0 : 3) }' "$bak" \
  >"$M/work/p2-security-guidance-patch.py.mutated"
cp "$M/work/p2-security-guidance-patch.py.mutated" "$f"
echo "planted lines: $(grep -c 'TEMPORARY mutation' "$f")"
"$R/scripts/run-check.sh" "$M/phase-2.log" "mutation $1: the security-guidance patch test with a guard TEMPORARILY disabled" --expect 1 --expect-text "4 problem(s) with the security-guidance patch" -- "$R/scripts/test-security-guidance-patch.sh"
```
Then run the two mutations one after the other, each `heavy-job run` line with Bash `run_in_background: true`, the second only after the first has ended:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
chmod 755 "$M/work/p2-mutate-sg.sh"; bash -n "$M/work/p2-mutate-sg.sh" && echo "syntax ok"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: security-guidance patch, TEMPORARY mutation guard" --eta 10 --uses cpu -- "$M/work/p2-mutate-sg.sh" guard
```
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: security-guidance patch, TEMPORARY mutation stop" --eta 10 --uses cpu -- "$M/work/p2-mutate-sg.sh" stop
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. `syntax ok`.
2. `guard`: `planted lines: 1`; then the test's output, in which the plants of the four rewritten texts are no longer refused with the guard's message: `plant-preamble`, `plant-review-api` and `plant-continuation` stop later, at the last look ("still holds …"), and `plant-no-edit-note` builds. Then FAIL "4 problem(s) with the security-guidance patch", `as expected`, `restored: claude-code/security-guidance-patch.py equals the commit`, and `heavy-job: done, status 0`.
3. `stop`: `planted lines: 1`; WRONG for the three `hooks` checks (each hook shows `stop=<unset>`) and for the `stop-gate` check of `real-keep` (skip reason 9, as upstream's in Task 9a, step 6). Then FAIL "4 problem(s) with the security-guidance patch", `as expected`, the `restored:` line, and `heavy-job: done, status 0`.
4. Nothing between the porcelain command and `porcelain-end`.

`RESTORE FAILED`, or a mutation whose test passes, stops the work and goes to the user (rule 3).

- [ ] **Step 10: Review (rule 12), report to the user, and go on to Task 9c**

This review covers steps 1 to 9: their lines of `$L`, the red run of step 3 among them, and `git show` of the test commit (step 4) and of the patch commit (step 8).

---

### Task 9c: security-guidance as the derivation in `claude-code/plugins.nix` (spec item 3)

**Files:**
- Modify: `claude-code/plugins.nix`

- [ ] **Step 1: Red: the configuration still links the upstream folder**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
"$R/scripts/run-check.sh" "$L" "red: fcaddet still links upstream security-guidance (Task 9c)" --expect 1 --expect-text "not the derivation of claude-code/security-guidance.nix" -- "$R/scripts/check-security-guidance.sh" configured "git+file://$R#homeConfigurations.fcaddet.config.programs.claude-code.plugins.security-guidance" "$(cat "$P2/prompt-hook-choice.txt")"
```
Expected: "ok: … is /nix/store/…-claude-plugin-security-guidance" (phase 1's check around the upstream folder has that name), then FAIL "… has no hookPython claude promptHook in its passthru: not the derivation of claude-code/security-guidance.nix", then `as expected`.

It reads the working tree on purpose (no `?rev=`), as step 3's green does, so that step 2's edits are the only difference between the red and the green.

- [ ] **Step 2: Edit `claude-code/plugins.nix`, with the Edit tool, in this order**

`claude-code/plugins.nix` is the file Task 5b wrote. The module reads it and passes each of its values through decision 8's check, and decision 8's check test reads it too. These three edits take security-guidance out of the plugins taken as they are from `claude-plugins-official`, and give it as `claude-code/security-guidance.nix` (Task 9b) with its four arguments, built from the same upstream folder. Its value in the module is then named `claude-plugin-security-guidance`, as every checked plugin's is, and keeps `hookPython`, `claude` and `promptHook` in its `passthru`, which `check-security-guidance.sh configured` (steps 1 and 3) and Task 10 read. Neither the name nor the passthru tells the patched derivation inside decision 8's check from the patched derivation alone: step 3b builds the module's value with a planted break to show which one it is. `package`, the Claude Code that `programs.claude-code.package` installs, is already bound in the file (Task 5b). plugin-guard's names do not change: security-guidance stays one of the file's plugins.

1. The file's header. old_string:
```
# - 10 Anthropic plugins as they are: plugins/NAME of the claude-plugins-official input;
```
new_string:
```
# - 9 Anthropic plugins as they are: plugins/NAME of the claude-plugins-official input;
# - security-guidance (plugins/security-guidance), patched (claude-code/security-guidance.nix; design decision 12);
```
2. Take security-guidance out of the plugins linked as they are. old_string:
```
    "commit-commands"
    "security-guidance"
    "claude-md-management"
```
new_string:
```
    "commit-commands"
    "claude-md-management"
```
3. old_string:
```
      ralph-loop = pkgs.callPackage ./ralph-loop.nix { src = "${official}/plugins/ralph-loop"; };
```
new_string: that line, then
```
      # Patched for dothome (design decision 12): hooks under a Nix Python with claude-agent-sdk, no end-of-turn
      # review, findings reported to the user and never fixed unasked; the prompt hook as the user chose (phase 2).
      security-guidance = pkgs.callPackage ./security-guidance.nix {
        src = "${official}/plugins/security-guidance";
        hookPython = pkgs.python3.withPackages (ps: [ ps.claude-agent-sdk ]);
        claude = "${package}/bin/claude";
        promptHook = 5;
      };
```
   `promptHook` is the choice recorded in `$P2/prompt-hook-choice.txt`: `"keep"` or `"drop"` in quotes, or the number of seconds without quotes. The user chose a limit of 5 seconds on 2026-12-18 (`$P2/prompt-hook-choice.txt` holds `5`), so the line is `promptHook = 5;`. The patch writes it as `"timeout": 5` on the UserPromptSubmit hook (Task 9b), and Claude Code 2.1.337 reads a command hook's `timeout` in seconds (fact 11).

Then:
```bash
R=/home/francois/Devel/nix/dothome
nix-instantiate --parse "$R/claude-code/plugins.nix" >/dev/null && echo "parses"
git -C "$R" diff --stat -- claude-code/plugins.nix; git -C "$R" diff -- claude-code/plugins.nix
```
Expected: `parses`; "1 file changed, 10 insertions(+), 2 deletions(-)"; the diff shows the three changes and nothing else. Measured on 2026-12-16 in the planner's trial, on a scratch worktree at Task 5b's commit with Task 9b's `claude-code/security-guidance.nix` (and a placeholder for its patch script, since nothing was built): the same stat; then both configurations evaluated with the same 15 names, security-guidance as `claude-plugin-security-guidance` with `promptHook` `keep` and the claude of `5rdrzwnhs…`, plugin-guard's names held security-guidance, and no assertion failed.

- [ ] **Step 3: Green: both configurations link the derivation, with the same 15 names**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337; S=$R/scripts/check-security-guidance.sh; C=$(cat "$P2/prompt-hook-choice.txt")
"$R/scripts/run-check.sh" "$L" "item 3 (security-guidance): fcaddet links the patched derivation, with the prompt hook chosen" -- "$S" configured "git+file://$R#homeConfigurations.fcaddet.config.programs.claude-code.plugins.security-guidance" "$C"
"$R/scripts/run-check.sh" "$L" "item 3 (security-guidance): f_caddet links the patched derivation, with the prompt hook chosen" -- "$S" configured "git+file://$R#homeConfigurations.f_caddet.config.programs.claude-code.plugins.security-guidance" "$C"
"$R/scripts/run-check.sh" "$L" "item 3: fcaddet evaluates with the patched security-guidance" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.fcaddet.config" "$CC" --names-out "$M/work/p2-declared-fcaddet-sg.txt"
"$R/scripts/run-check.sh" "$L" "item 3: f_caddet evaluates with the patched security-guidance" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.f_caddet.config" "$CC" --names-out "$M/work/p2-declared-f_caddet-sg.txt"
cmp "$P2/declared-plugins.txt" "$M/work/p2-declared-fcaddet-sg.txt" && cmp "$P2/declared-plugins.txt" "$M/work/p2-declared-f_caddet-sg.txt" && echo "the same 15 names"
```
Expected:
1. Twice: "ok: … is /nix/store/…-claude-plugin-security-guidance" and "ok: … has hookPython, claude and promptHook in its passthru", then PASS "… is the patched derivation, with the prompt hook …" and the choice (`"keep"`, `"drop"` or the number).
2. PASS, PASS, then "the same 15 names".

These evaluations read the working tree on purpose (no `?rev=`): `claude-code/plugins.nix` is evaluated before its commit (step 4).

- [ ] **Step 3b: The module's security-guidance goes through decision 8's check (heavy, three small builds)**

`configured` reads the value's name and passthru, which the patched derivation has whether the module passes it through decision 8's check or links it alone, and decision 8's check test last ran at Task 9.2, steps 5 and 7 (its green and its six mutations), when `claude-code/plugins.nix` still gave security-guidance as upstream wrote it. So the wiring is shown once here, by phase 1's Task 8, step 4b method: the module's security-guidance value builds as declared, and fails, naming the planted file, when the `claude-plugins-official` input is a copy whose `plugins/security-guidance` holds `PLANTED-decision-8.sh`, line 1 `#!/bin/sh`. A third build is the control that the WRONG of the second one can fire (the plan review's c2): the patched derivation alone, `claude-code/security-guidance.nix` called on the planted copy as `scripts/test-security-guidance-patch.nix` calls it, must build, since nothing in it runs decision 8's check. Write `$M/work/p2-sg-wiring.sh`:
```bash
#!/usr/bin/env bash
# Phase 2, Task 9c, step 3b: the module's security-guidance value must build as declared, and must fail, naming the
# planted file, when the claude-plugins-official input is a copy whose plugins/security-guidance holds
# PLANTED-decision-8.sh (line 1 #!/bin/sh). Its control: the patched derivation alone, built from that copy, must
# build. The copy is in $M/work, deleted at exit. Outcomes as the scripts': PASS 0, FAIL 1, COULD NOT RUN 2.
R=/home/francois/Devel/nix/dothome
M=/home/francois/.local/state/claude-code-plugins-migration
W="$M/work/p2-sg-wiring"
F=PLANTED-decision-8.sh
A="git+file://$R#homeConfigurations.fcaddet.config.programs.claude-code.plugins.security-guidance"
mkdir "$W" || { echo "COULD NOT RUN: cannot make $W (does it exist already?)"; exit 2; }
trap 'chmod -R u+w "$W" 2>/dev/null; rm -rf "${W:?}"' EXIT
src=$(nix eval --raw --impure --expr "(builtins.getFlake \"git+file://$R\").inputs.claude-plugins-official.outPath" </dev/null) && [ -d "$src/plugins/security-guidance" ] \
  || { echo "COULD NOT RUN: cannot evaluate the input claude-plugins-official"; exit 2; }
{ cp -r "$src" "$W/official" && chmod -R u+w "$W/official"; } || { echo "COULD NOT RUN: cannot copy $src"; exit 2; }
problems=0
if nix build --no-link "$A" </dev/null >"$W/build.log" 2>&1; then
  echo "ok: security-guidance builds as declared"
else
  echo "WRONG: security-guidance does not build as declared; last lines:"; tail -n 20 "$W/build.log" | sed 's/^/    /'; problems=$((problems + 1))
fi
{ printf '#!/bin/sh\necho planted\n' >"$W/official/plugins/security-guidance/$F" && chmod 755 "$W/official/plugins/security-guidance/$F"; } \
  || { echo "COULD NOT RUN: cannot plant $F"; exit 2; }
if nix build --no-link "$A" --override-input claude-plugins-official "path:$W/official" </dev/null >"$W/plant.log" 2>&1; then
  echo "WRONG: security-guidance built with $F planted in its input: the module links it outside decision 8's check"; problems=$((problems + 1))
elif grep -qF -- "$F" "$W/plant.log"; then
  echo "ok: security-guidance refused, naming $F"
else
  echo "WRONG: security-guidance failed without naming $F; last lines:"; tail -n 20 "$W/plant.log" | sed 's/^/    /'; problems=$((problems + 1))
fi
if nix build --no-link --impure --expr "let d = builtins.getFlake \"git+file://$R\"; s = builtins.currentSystem; pkgs = d.inputs.nixpkgs.legacyPackages.\${s}; in pkgs.callPackage (/. + \"$R/claude-code/security-guidance.nix\") { src = builtins.path { path = /. + \"$W/official/plugins/security-guidance\"; name = \"security-guidance-planted\"; }; hookPython = pkgs.python3.withPackages (ps: [ ps.claude-agent-sdk ]); claude = \"\${d.inputs.claude-code.packages.\${s}.default}/bin/claude\"; promptHook = \"keep\"; }" </dev/null >"$W/alone.log" 2>&1; then
  echo "ok: the patched derivation alone builds with $F planted, so the refusal above is decision 8's check"
else
  echo "WRONG: the patched derivation alone does not build from the planted copy, so the refusal above may not be decision 8's check; last lines:"; tail -n 20 "$W/alone.log" | sed 's/^/    /'; problems=$((problems + 1))
fi
if [ "$problems" -eq 0 ]; then echo "PASS: security-guidance builds as declared, and fails through decision 8's check on a planted break"; exit 0; fi
echo "FAIL: $problems problem(s) in security-guidance's wiring"; exit 1
```
Run it:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
chmod 755 "$M/work/p2-sg-wiring.sh"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: security-guidance through decision 8's check (3 small builds)" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 3 (security-guidance): the module's value goes through decision 8's check" -- "$M/work/p2-sg-wiring.sh"
```
Run the last command with Bash `run_in_background: true`. Then:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
rm "$M/work/p2-sg-wiring.sh"; ls -d "$M/work/p2-sg-wiring" 2>&1
```
Expected: "ok: security-guidance builds as declared", "ok: security-guidance refused, naming PLANTED-decision-8.sh", "ok: the patched derivation alone builds with PLANTED-decision-8.sh planted, so the refusal above is decision 8's check", then PASS and `heavy-job: done, status 0`; then `ls` says there is no such file or folder. A FAIL stops the work (rule 3). Its WRONG "… built with PLANTED-decision-8.sh planted …" means that the module links the patched derivation outside decision 8's check.

It reads the working tree on purpose, as step 3 does: `claude-code/plugins.nix` is not committed yet.

- [ ] **Step 4: Commit `claude-code/plugins.nix`**

```bash
R=/home/francois/Devel/nix/dothome; P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
C=$(cat "$P2/prompt-hook-choice.txt")
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add claude-code/plugins.nix
git -C "$R" diff --cached --stat
git -C "$R" commit -m "claude-code/plugins.nix: security-guidance as the patched derivation (design decision 12)

security-guidance is now claude-code/security-guidance.nix, built from the locked upstream folder: its hooks run
under a Nix Python with claude-agent-sdk, so nothing is installed; the end-of-turn review is off; the commit and
push reviewer runs the Claude Code installed here; and findings are reported to the user, never fixed unasked.
The prompt hook is set to $C, as the user chose (phase 2 plan, Task 8).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. ` M claude-code/plugins.nix` only.
2. The stat names `claude-code/plugins.nix` only.
3. Nothing between the porcelain command after the commit and `porcelain-end`.

- [ ] **Step 5: Review (rule 12), report to the user, and go on to Task 10**

---

### Task 10: The build checks (spec items 4 and 5)

- [ ] **Step 1: Build both standalone configurations, and the system with the local dothome (heavy, detached)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
git -C "$R" status --porcelain; echo "porcelain-end"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --detach --log "$M/builds/phase-2-local.job.log" --what "dothome: build fcaddet, f_caddet and the system with the local dothome (Claude Code plugins, phase 2)" --eta 45 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 3: standalone and system builds, the system with the local dothome" -- "$R/scripts/build-configs.sh" "$M/builds/phase-2-local" --system /etc/nixos nixos-framework-desktop francois --with-this-repo
```
Then watch the printed wrapper PID, as rule 4 says.

Expected:
1. Nothing before `porcelain-end`.
2. PASS, and `heavy-job: done, status 0`.
3. `cat "$M/builds/phase-2-local/commit"` equals `git -C "$R" rev-parse HEAD`.

- [ ] **Step 2: The built system installs Claude Code, the new plugin folders and the patched security-guidance**

Every evaluation of this step names the commit step 1 built (`?rev=` from `$M/builds/phase-2-local/commit`), so it reads that commit whatever the working tree holds now; step 1 checked that the tree was clean and that the commit is `HEAD`. Each evaluation of `/etc/nixos` here sends nix's messages to `$M/work/p2-eval-system.err`, as Task 5a, step 8a does, and never prints them, since they may quote `/etc/nixos` files (rule 5): when it fails, COULD NOT RUN names that file, which stays for the user, and the block stops; when it succeeds, the file is removed. `check-claude-install.sh hm-eval`, phase 1's script, which this plan leaves as it is, prints nix's messages when one of its evaluations fails (lines 57 and 58 at `81ca47c`), and `run-check.sh` writes all it prints into `$L`. So the block first evaluates the values hm-eval reads, as it reads them: enable (line 83), then, only when it is true (lines 85 to 89), the other three (lines 90, 92 and 93 at `81ca47c`), with the same override, in one evaluation whose messages go to that file. Once it has passed, hm-eval's evaluations, of the same values, cannot fail on an `/etc/nixos` file, since a flake's evaluation is pure, so its lines 57 and 58 cannot print text of one. Measured in scratch on 2026-12-16, with a stand-in for `/etc/nixos` whose `home-manager.users.francois` is the planner's scratch clone's fcaddet at its plugin-guard commit: the first block below printed the lines of its Expected 1. With a stand-in whose fcaddet has `programs.claude-code.enable` forced to false, the block passed that evaluation and hm-eval gave its own FAIL "programs.claude-code.enable is false in …"; the evaluation's earlier form, which read the four values whatever enable was, stopped the block there with its COULD NOT RUN instead, nix's message in the file saying that `programs.claude-code.finalPackage` "was accessed but has no value defined". With a stand-in whose `home-manager.users.francois` throws a planted text, the block ended with that evaluation's COULD NOT RUN, printed nothing of the text, wrote no line in `$L` and kept the file, which held it; an earlier form of the block, without that evaluation, printed the text through hm-eval, and `run-check.sh` wrote it into `$L`.

First, Claude Code and the plugin names:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
REV=$(cat "$M/builds/phase-2-local/commit"); [ -n "$REV" ] || { echo "COULD NOT RUN: no commit recorded in $M/builds/phase-2-local/commit"; exit 2; }
E=$M/work/p2-eval-system.err; cnr() { echo "COULD NOT RUN: cannot evaluate $1 in the system; nix's messages are in $E, not printed, since they may quote /etc/nixos files"; exit 2; }
nix eval --json "/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois" --apply 'u: let c = u.programs.claude-code; in [ c.enable ] ++ (if c.enable == true then [ c.finalPackage.outPath (map (p: p.outPath) u.home.packages) (builtins.attrNames c.plugins) ] else [ ])' --override-input home-fcaddet "git+file://$R?rev=$REV" </dev/null >/dev/null 2>"$E" || cnr "the values hm-eval reads"
"$R/scripts/run-check.sh" "$L" "item 3: the system's home-manager installs Claude Code and the same 15 plugins" -- "$R/scripts/check-claude-install.sh" hm-eval "/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois" "$CC" --names-out "$M/work/p2-declared-system.txt" -- --override-input home-fcaddet "git+file://$R?rev=$REV"
cmp "$P2/declared-plugins.txt" "$M/work/p2-declared-system.txt" && echo "the same 15 names"
G=$(nix eval --raw "/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois.programs.claude-code.plugins.plugin-guard.claude" --override-input home-fcaddet "git+file://$R?rev=$REV" </dev/null 2>"$E") || cnr "plugin-guard's claude"
rm "$E" && echo "removed $E"
echo "plugin-guard runs: $G"; [ "$G" = "$CC/bin/claude" ] && echo "plugin-guard runs the home-manager claude"
"$R/scripts/run-check.sh" "$L" "item 3: Claude Code only from home-manager in the built system" -- "$R/scripts/check-claude-install.sh" toplevel "$(cat "$M/builds/phase-2-local/system.path")" "$CC" francois hm-only
```
Expected:
1. PASS, then "the same 15 names", then "removed …/work/p2-eval-system.err", "plugin-guard runs: /nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337/bin/claude" and "plugin-guard runs the home-manager claude". A difference of `cmp`, or no last line, stops the work and goes to the user (rule 3).
2. PASS. The per-user profile has claude from `5rdrzwnhs…`, and the system profile has none.

Then the built security-guidance, as the system evaluates it, and `trees-built.map` (decision 9 of this plan):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; P2=$M/reference/phase-2
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
A="/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois.programs.claude-code.plugins.security-guidance"
REV=$(cat "$M/builds/phase-2-local/commit"); [ -n "$REV" ] || { echo "COULD NOT RUN: no commit recorded in $M/builds/phase-2-local/commit"; exit 2; }
E=$M/work/p2-eval-system.err; cnr() { echo "COULD NOT RUN: cannot evaluate $1 in the system; nix's messages are in $E, not printed, since they may quote /etc/nixos files"; exit 2; }
SG_BUILT=$(nix eval --raw "$A" --apply toString --override-input home-fcaddet "git+file://$R?rev=$REV" </dev/null 2>"$E") || cnr "the built security-guidance"
PYENV=$(nix eval --raw "$A.hookPython" --apply toString --override-input home-fcaddet "git+file://$R?rev=$REV" </dev/null 2>"$E") || cnr "security-guidance's hook Python"
CLAUDE=$(nix eval --raw "$A.claude" --override-input home-fcaddet "git+file://$R?rev=$REV" </dev/null 2>"$E") || cnr "security-guidance's claude"
rm "$E" && echo "removed $E"
echo "built: $SG_BUILT"; echo "hook Python: $PYENV"; echo "claude: $CLAUDE"; echo "choice: $(cat "$P2/prompt-hook-choice.txt")"
[ "$CLAUDE" = "$CC/bin/claude" ] && echo "the reviewer's claude is the home-manager one"
ls -d "$SG_BUILT/hooks" "$PYENV/bin/python3"
if [ -e "$P2/trees-built.map" ]; then echo "STOP: $P2/trees-built.map exists"; else awk -v sg="$SG_BUILT" '$1 == "security-guidance" { $2 = sg } { print }' "$P2/trees-new.map" > "$P2/trees-built.map"; fi
diff "$P2/trees-new.map" "$P2/trees-built.map"
```
Expected:
1. "removed …/work/p2-eval-system.err"; `built:` a path ending in `-claude-plugin-security-guidance`; `hook Python:` a path ending in `-python3-3.14.10-env`; `claude: /nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337/bin/claude`; `choice:` the user's choice.
2. "the reviewer's claude is the home-manager one", then the two paths of `ls`.
3. The diff: only the security-guidance line changes, from the upstream folder to the built one.

Then the plugin links, with controls. They compare the 14 plugins of the maps; plugin-guard, which no map holds, is checked by decision 8's check after them, and by Task 5b's tests:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
P=$R/scripts/compare-plugins.sh; LR="$(cat "$M/builds/phase-2-local/system-hm.path")/home-files/.claude/skills"
PF=$P2/patched-files.txt; pat=(); while read -r n p e; do [ -n "$e" ] || { echo "COULD NOT RUN: a line of $PF has no line 1"; exit 2; }; pat+=(--patched "$n" "$p"); done <"$PF"
[ "${#pat[@]}" -eq 39 ] || { echo "COULD NOT RUN: $PF does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 3: the built plugin links equal the built folders, the 13 files of patched-files.txt patched, security-guidance patched" -- "$P" mapped --linked-root "$LR" --map "$P2/trees-built.map" "${pat[@]}" "@$D"
"$R/scripts/run-check.sh" "$L" "control: without --patched, the built copies' 13 patched files differ" --expect 1 --expect-text "content differs: hooks/stop-hook.sh" -- "$P" mapped --linked-root "$LR" --map "$P2/trees-built.map" "@$D"
"$R/scripts/run-check.sh" "$L" "control: the built security-guidance is not the upstream folder" --expect 1 --expect-text "content differs: hooks/sg-python.sh" -- "$P" mapped --linked-root "$LR" --map "$P2/trees-new.map" "${pat[@]}" "@$D"
"$R/scripts/run-check.sh" "$L" "control: the built plugin links are not phase 1's folders" --expect 1 --expect-text "only in reference: agents/code-reviewer.md" -- "$P" mapped --linked-root "$LR" --map "$P2/trees-old.map" "@$D"
```
Expected:
1. PASS "14 plugins match the folders of …/trees-built.map".
2. Exactly 13 "content differs" lines, the files of `$P2/patched-files.txt`: two under ralph-loop, ten under plugin-dev and superpowers' `hooks/session-start`. Then FAIL "3 problem(s) among 14 plugins", then `as expected`.
3. Five "content differs" lines, all under security-guidance: the five files the patch writes. Then FAIL "1 problem(s) among 14 plugins", then `as expected`.
4. FAIL, then `as expected`. The plugins that FAIL are the ones that failed in the red run of Task 7, step 7, which had no `--patched` either. This control runs without it (choice 24): at phase 1's revision superpowers' `hooks/session-start` starts with `#!/usr/bin/env bash`, which `compare-plugins.sh` does not pair, so with the new list it would end in COULD NOT RUN.

Then decision 8's check alone on each built plugin link. The builds of step 1 ran it on each plugin, since home-manager links the checked trees; this shows it again on the links themselves, the patched security-guidance among them (a store path inside its launcher is allowed by decision 8):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
LR="$(cat "$M/builds/phase-2-local/system-hm.path")/home-files/.claude/skills"
while read -r n; do "$R/scripts/run-check.sh" "$L" "item 3: decision 8's check on the built $n" -- nix shell --inputs-from "$R" nixpkgs#jq --command "$R/claude-code/check-plugin-programs.sh" "$n" "$LR/$n" </dev/null; done <"$P2/declared-plugins.txt"
```
Expected: 15 PASS, each with the check's counts; plugin-guard's: "1 file(s) with a #! line, 1 hook command(s), 0 MCP server(s) (0 with a command), 0 markdown command(s)".

Then the security-guidance checks on the built plugin (spec item 5, before the switch):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
S=$R/scripts/check-security-guidance.sh; SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map"); SG_BUILT=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-built.map")
A="/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois.programs.claude-code.plugins.security-guidance"
REV=$(cat "$M/builds/phase-2-local/commit"); [ -n "$REV" ] || { echo "COULD NOT RUN: no commit recorded in $M/builds/phase-2-local/commit"; exit 2; }
E=$M/work/p2-eval-system.err; cnr() { echo "COULD NOT RUN: cannot evaluate $1 in the system; nix's messages are in $E, not printed, since they may quote /etc/nixos files"; exit 2; }
PYENV=$(nix eval --raw "$A.hookPython" --apply toString --override-input home-fcaddet "git+file://$R?rev=$REV" </dev/null 2>"$E") || cnr "security-guidance's hook Python"
CLAUDE=$(nix eval --raw "$A.claude" --override-input home-fcaddet "git+file://$R?rev=$REV" </dev/null 2>"$E") || cnr "security-guidance's claude"
rm "$E" && echo "removed $E"
"$R/scripts/run-check.sh" "$L" "item 5: the built security-guidance differs from upstream only in the files the patch writes" -- "$S" changed "$SG_NEW" "$SG_BUILT"
"$R/scripts/run-check.sh" "$L" "item 5: the built security-guidance has the new findings texts and the prompt hook chosen" -- "$S" texts "$SG_BUILT" "$SG_NEW" "$(cat "$P2/prompt-hook-choice.txt")"
"$R/scripts/run-check.sh" "$L" "item 5: every hook of the built security-guidance runs under the hook Python, the stop review off" -- "$S" hooks "$SG_BUILT" "$PYENV" "$CLAUDE"
"$R/scripts/run-check.sh" "$L" "item 5: the built security-guidance finds the SDK and installs nothing" -- "$S" sdk-noop "$SG_BUILT"
"$R/scripts/run-check.sh" "$L" "item 5: the built Stop hook stops at its own switch" -- "$S" stop-gate "$SG_BUILT"
"$R/scripts/run-check.sh" "$L" "control: texts tells the user's limit from another one" --expect 1 --expect-text "the prompt hook choice 30" -- "$S" texts "$SG_BUILT" "$SG_NEW" 30
```
Expected: "removed …/work/p2-eval-system.err", then, each ending in PASS:
1. `changed`: five `ok:` lines, one per file the patch writes.
2. `texts`: the control line "control: each of the 9 old texts is in …/hooks", ten `ok:` lines, then `sg-texts: verdict PASS`.
3. `hooks`: the two control lines, "control: …/bin/python3 with the planted PYTHONPATH fails with the planted error" and "control: …/bin/python3 with the planted NIX_PYTHONPATH runs the planted .pth", `ok: claude_agent_sdk imports in …`, then one `ok: hook N: …, sdk=0.2.180` line per hook: 9, since the user kept the prompt hook (2026-12-18).
4. `sdk-noop`: outcome 0, and no `agent-sdk-*` entry left.
5. `stop-gate`: skip reason 50, and no SDK install started.

The control after them ends otherwise: the same control line, nine `ok:` lines and one WRONG, "…hooks.json equals upstream's with the new texts and the prompt hook choice 30", then `sg-texts: verdict FAIL`, FAIL, and `as expected`. So `texts` reads the limit the built plugin has, not only that it has one.

The hook Python these checks use is the one the system configures (`$A.hookPython`, read by evaluation). It is not taken from the same place as the test's of Task 9b (dothome's locked `nixpkgs.legacyPackages`) or as `p2-hook-python` (dothome's own home configuration); the three are probably the same store path, and nothing here relies on that. Checking the configured one is enough: `hooks` shows that every hook of the built plugin runs under it and imports claude-agent-sdk 0.2.180 from it, `sdk-noop` that ensure_agent_sdk.py finds the SDK there and installs nothing, and `stop-gate` that the Stop hook stops at its switch under it. The test of Task 9b checks the patch, which writes this Python's path into the launcher and does not otherwise depend on it.

A FAIL or COULD NOT RUN in this step stops the work and goes to the user (rule 3).

- [ ] **Step 3: Review (rule 12), report to the user, and ask the user to merge the branch into master (Task 11)**

---

### Task 11: The user's merge into master, then push dothome (spec item 4). **GATE: ask first**

- [ ] **Step 1: Ask the user to merge the branch into master**

Before asking, record GitHub's master and master, which an undo between the merge and the push compares with ("Master back to GitHub's master" in "Undo, by stage"):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
git -C "$R" fetch origin || { echo "COULD NOT RUN: git fetch origin failed; nothing is recorded"; exit 2; }
o=$(git -C "$R" rev-parse --verify origin/master) && m=$(git -C "$R" rev-parse --verify master) || { echo "COULD NOT RUN: origin/master or master cannot be read; nothing is recorded"; exit 2; }
F=$M/builds/phase-2-local/origin-master-before-merge; FM=$M/builds/phase-2-local/master-before-merge
echo "$o" > "$F" || { echo "COULD NOT RUN: $F cannot be written"; exit 2; }
[ "$(cat "$F" 2>/dev/null)" = "$o" ] || { echo "COULD NOT RUN: $F does not hold $o after the write"; exit 2; }
echo "$m" > "$FM" || { echo "COULD NOT RUN: $FM cannot be written"; exit 2; }
[ "$(cat "$FM" 2>/dev/null)" = "$m" ] || { echo "COULD NOT RUN: $FM does not hold $m after the write"; exit 2; }
echo "GitHub's master before the merge: $o"; echo "master before the merge: $m"
```
Expected: "GitHub's master before the merge: <sha>", then "master before the merge: <sha>". A COULD NOT RUN stops the work (rule 3).

Show `git -C "$R" log --oneline master..claude-code-plugins`, then ask: "The work is on the branch `claude-code-plugins`, up to `<HEAD sha>`, the commit built and checked in Task 10. Please merge it into master: the session never merges into master itself (rule 6). A fast-forward keeps master's tip the commit that was built, which the push check (step 4) and the system lock (Task 12) compare with. For example: `git -C /home/francois/Devel/nix/dothome fetch . claude-code-plugins:master`, which moves master to the branch's tip without switching your checkout, and refuses anything that is not a fast-forward. Tell me when it is done." Wait for the user.

- [ ] **Step 2: Check the merge**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
built=$(cat "$M/builds/phase-2-local/commit"); tip=$(git -C "$R" rev-parse claude-code-plugins); main=$(git -C "$R" rev-parse master)
echo "built  $built"; echo "branch $tip"; echo "master $main"
git -C "$R" merge-base --is-ancestor "$tip" master && echo "master contains the branch's tip"
if [ "$main" = "$built" ]; then echo "master's tip is the commit built in Task 10"; else echo "DIFFERENT: master's tip is not the commit built in Task 10"; fi
git -C "$R" log --oneline origin/master..master
```
Expected:
1. The three shas are the same.
2. "master contains the branch's tip", then "master's tip is the commit built in Task 10".
3. The commits the push would publish, newest first, up to that commit.

Anything else stops the work and goes to the user (rule 3). A branch tip that is not the built commit means a commit came after the build. A master tip that is not the built commit (a merge commit, or other commits on master) means the push would publish a commit that Task 10 did not build and check; the user decides, for example a fast-forward merge instead, or a new build of master's tip.

- [ ] **Step 3: Ask about the push**

Ask: "Push dothome's master to GitHub (origin)? It publishes the commits step 2 listed, up to `<master sha>`, which is the commit built and checked in Task 10." Push only on a yes.

- [ ] **Step 4: Push, and check that the remote holds the commit that was built**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
git -C "$R" push origin master
remote=$(git -C "$R" ls-remote origin refs/heads/master | cut -f1); built=$(cat "$M/builds/phase-2-local/commit")
echo "remote $remote"; echo "built  $built"; [ "$remote" = "$built" ] && echo "SAME" || echo "DIFFERENT"
```
Expected: SAME. DIFFERENT stops the work.

Review (rule 12), report the push and its check to the user, and wait for the go-ahead before Task 12: it changes `/etc/nixos`, a GATE (rule 12, item 6).

---

### Task 12: `nix flake update home-fcaddet` in `/etc/nixos` (spec item 4). **GATE: one pkexec password prompt**

**Files (outside the repository):**
- Modify: `/etc/nixos/flake.lock`
- Backup: `/etc/nixos/flake.lock.bak-claude2`

- [ ] **Step 1: Pre-checks, as the user**

```bash
P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
ls /etc/nixos/flake.lock.bak-claude2 2>&1; stat -c '%n %U:%G %a' /etc/nixos/flake.lock
cp /etc/nixos/flake.lock "$P2/etc-flake.lock.before"
cmp /etc/nixos/flake.lock "$P2/etc-flake.lock.before" && echo "copy identical"
```
Expected:
1. `No such file or directory`.
2. `/etc/nixos/flake.lock root:root 644`.
3. "copy identical".

- [ ] **Step 2: Red: the system lock still has phase 1's dothome**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
PUSHED=$(cat "$M/builds/phase-2-local/commit")
revs=(); while IFS= read -r l; do revs+=(--rev "home-fcaddet/$l"); done < "$P2/heads.txt"
echo "${#revs[@]} arguments: ${revs[*]}"
"$R/scripts/run-check.sh" "$L" "red: the system lock still has phase 1's dothome" --expect 1 --expect-text "WRONG: home-fcaddet is locked at" -- "$R/scripts/check-lock-pins.sh" /etc/nixos/flake.lock --rev home-fcaddet="$PUSHED" "${revs[@]}" --rev home-fcaddet/claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011 --same home-fcaddet/claude-code/nixpkgs=nixpkgs --absent claude-code --unchanged-since "$P2/etc-flake.lock.before" --except home-fcaddet --except home-fcaddet/superpowers --except home-fcaddet/claude-plugins-official --except home-fcaddet/huggingface-skills
```
Expected:
1. `6 arguments: --rev home-fcaddet/superpowers=… …`.
2. FAIL, then `as expected`. Wrong: `home-fcaddet`, at phase 1's commit, and its three plugin inputs, at phase 1's revisions. Ok: the `claude-code` revision, the `--same`, the `--absent` and the `--unchanged-since`.

- [ ] **Step 3: Write the one-off backup script `$M/work/etc-lock-backup.sh`, and test it on stand-ins under pkexec's PATH**

```bash
#!/usr/bin/env bash
# One-off, run as root through pkexec just before `nix flake update home-fcaddet`: a numbered backup of flake.lock.
# Usage: etc-lock-backup.sh [FOLDER]   FOLDER is /etc/nixos unless given; another folder only for the stand-in controls.
# pkexec sets PATH to /usr/sbin:/usr/bin:/sbin:/bin:/root/bin, where NixOS has only env and sh, so the tools come from
# the system profile. A missing tool or file stops the script (status 2) with its own message.
set -euo pipefail
export PATH=/run/current-system/sw/bin
for tool in cp cmp; do
  command -v "$tool" >/dev/null 2>&1 || { echo "STOP: $tool is not in PATH=$PATH" >&2; exit 2; }
done
cd "${1:-/etc/nixos}" || { echo "STOP: cannot enter ${1:-/etc/nixos}" >&2; exit 2; }
[ -f flake.lock ] || { echo "STOP: no flake.lock in $PWD" >&2; exit 2; }
[ ! -e flake.lock.bak-claude2 ] || { echo "STOP: flake.lock.bak-claude2 exists already" >&2; exit 2; }
cp -a flake.lock flake.lock.bak-claude2
cmp flake.lock flake.lock.bak-claude2
echo "backup written: $PWD/flake.lock.bak-claude2"
```

The controls start the script exactly as step 4 does, with the system bash and pkexec's PATH. `env -i` passes nothing else. The stand-in lock holds `{}`, and nothing of `/etc/nixos` is copied.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
E=$M/work/etc-lock-backup.sh; S=$M/work/etc-lock-standin; SAFE=/usr/sbin:/usr/bin:/sbin:/bin:/root/bin
chmod 755 "$E"; bash -n "$E" && echo "syntax ok"
mkdir "$S" "$M/work/etc-lock-empty"
echo '{}' > "$S/flake.lock"
sed '/^export PATH=\/run\/current-system\/sw\/bin$/d' "$E" > "$M/work/etc-lock-backup.no-path.sh"
grep -c '^export PATH=' "$E"; grep -c '^export PATH=' "$M/work/etc-lock-backup.no-path.sh"
"$R/scripts/run-check.sh" "$L" "control: without its PATH line the backup script stops on the missing tool under pkexec's PATH" --expect 2 --expect-text "STOP: cp is not in PATH=" -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$M/work/etc-lock-backup.no-path.sh" "$S"
"$R/scripts/run-check.sh" "$L" "control: a folder without flake.lock stops the backup script" --expect 2 --expect-text "STOP: no flake.lock in" -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$E" "$M/work/etc-lock-empty"
"$R/scripts/run-check.sh" "$L" "control: the backup script works on a stand-in under pkexec's PATH" -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$E" "$S"
cmp "$S/flake.lock" "$S/flake.lock.bak-claude2" && echo "stand-in backup identical"
"$R/scripts/run-check.sh" "$L" "control: a second run refuses, the backup exists" --expect 2 --expect-text "STOP: flake.lock.bak-claude2 exists already" -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$E" "$S"
rm -r "$S" "$M/work/etc-lock-empty"; rm "$M/work/etc-lock-backup.no-path.sh"
```
Expected:
1. `syntax ok`.
2. `1`, then `0`: the PATH line is in the script and not in the planted copy.
3. `STOP: cp is not in PATH=/usr/sbin:/usr/bin:/sbin:/bin:/root/bin`, then `as expected`.
4. `STOP: no flake.lock in …/etc-lock-empty`, then `as expected`.
5. `backup written: …/etc-lock-standin/flake.lock.bak-claude2`, then PASS. Then "stand-in backup identical".
6. `STOP: flake.lock.bak-claude2 exists already`, then `as expected`.

- [ ] **Step 4: Tell the user the password prompt is coming, then run it**

Say: "A pkexec password prompt is coming. As root, it backs up `/etc/nixos/flake.lock` to `flake.lock.bak-claude2`, then runs `nix flake update home-fcaddet` in `/etc/nixos`. The update runs only if the backup succeeded." If the user cancels the prompt, stop.
```bash
SHELL=/run/current-system/sw/bin/bash pkexec /run/current-system/sw/bin/bash -c '/run/current-system/sw/bin/bash /home/francois/.local/state/claude-code-plugins-migration/work/etc-lock-backup.sh && /run/current-system/sw/bin/nix flake update home-fcaddet --flake /etc/nixos'
```
Expected:
1. `backup written: /etc/nixos/flake.lock.bak-claude2`.
2. "Updated input 'home-fcaddet'", from phase 1's commit to the pushed one, plus lines for its three plugin inputs.

- [ ] **Step 5: Check the backup, as the user**

```bash
P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
cmp /etc/nixos/flake.lock.bak-claude2 "$P2/etc-flake.lock.before" && echo "the backup is the lock as it was before"
stat -c '%n %U:%G %a' /etc/nixos/flake.lock /etc/nixos/flake.lock.bak-claude2
```
Expected: "the backup is the lock as it was before", and both files `root:root 644`.

- [ ] **Step 6: Green: the same lock check**

Run the exact commands of step 2 without `--expect 1` and its `--expect-text`, labelled `item 3: the system lock after the update`.

Expected: PASS, with 8 expectations: the five `--rev`, the `--same`, the `--absent` and the `--unchanged-since`. The `--except` options belong to `--unchanged-since` and are not counted.

- [ ] **Step 7: Build the system as its lock now says (heavy, detached)**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --detach --log "$M/builds/phase-2-system.job.log" --what "system build with the updated plugins (Claude Code plugins, phase 2)" --eta 30 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 3: system build from /etc/nixos as locked" -- "$R/scripts/build-configs.sh" "$M/builds/phase-2-system" --system /etc/nixos nixos-framework-desktop francois
```
Then watch the wrapper PID, as rule 4 says.

Expected: PASS, and `heavy-job: done, status 0`.

- [ ] **Step 8: The system as locked installs Claude Code and the new plugin folders**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "item 3: Claude Code only from home-manager in the system as locked" -- "$R/scripts/check-claude-install.sh" toplevel "$(cat "$M/builds/phase-2-system/system.path")" "$CC" francois hm-only
PF=$P2/patched-files.txt; pat=(); while read -r n p e; do [ -n "$e" ] || { echo "COULD NOT RUN: a line of $PF has no line 1"; exit 2; }; pat+=(--patched "$n" "$p"); done <"$PF"
[ "${#pat[@]}" -eq 39 ] || { echo "COULD NOT RUN: $PF does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 3: the plugin links of the system as locked equal the built folders (security-guidance patched)" -- "$R/scripts/compare-plugins.sh" mapped --linked-root "$(cat "$M/builds/phase-2-system/system-hm.path")/home-files/.claude/skills" --map "$P2/trees-built.map" "${pat[@]}" "@$D"
echo "local build system:  $(cat "$M/builds/phase-2-local/system.path")"; echo "locked build system: $(cat "$M/builds/phase-2-system/system.path")"
echo "local build home-manager:  $(cat "$M/builds/phase-2-local/system-hm.path")"; echo "locked build home-manager: $(cat "$M/builds/phase-2-system/system-hm.path")"
```
Expected:
1. PASS.
2. PASS.
3. The four paths, for the record.

- [ ] **Step 9: Review (rule 12), report to the user, and ask for the switch (Task 13)**

---

### Task 13: The user's switch (spec item 4). **GATE: the user runs it**

- [ ] **Step 1: Record the system profile, then ask for the switch**

First record the generation the system profile points to, which an undo checks its rollback against ("The rollback's checks" in "Undo, by stage"):
```bash
M=/home/francois/.local/state/claude-code-plugins-migration; P=/nix/var/nix/profiles; FR=$M/builds/phase-2-system/profile-before-switch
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

Explain two things:
- Running Claude Code sessions may keep the plugin versions they loaded. New sessions get the new versions.
- security-guidance is now the patched copy of decision 12:
  - it installs nothing: its hooks run under a Nix Python that has the SDK;
  - the end-of-turn review is off, and the prompt hook is as the user chose at Task 8;
  - every `git commit`, `git push` or `gt` that Claude runs, in any session, agents' sessions included, starts a background review by the newest Opus model, paid from the user's tokens or subscription usage; at most 20 commit reviews and 20 push reviews per session per hour;
  - its findings come back with the instruction to report them to the user and to change nothing unless the user asks;
  - this plan makes no commit or push after the switch (rule 10). Its one review is the session of Task 14, step 5, which the user starts after being asked.
- After the switch, the plan goes on to Task 14 without waiting (rule 12). Task 14, step 3 starts the first new session, approved with this plan: it shows the skills and writes one file in a scratch folder, in two short model requests, with no commit or push, so it starts no review.

Wait for the user to say it is done.

- [ ] **Step 2: The switched system is the one built and checked in Task 12, and home-manager succeeded**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration
cur=$(readlink -f /run/current-system); built=$(cat "$M/builds/phase-2-system/system.path")
echo "current $cur"; echo "built   $built"; [ "$cur" = "$built" ] && echo "SAME" || echo "DIFFERENT"
echo "activation unit: $(systemctl is-active nixos-rebuild-switch-to-configuration.service)"
systemctl show home-manager-francois.service -p Result -p ActiveState -p ExecMainStatus
L=/run/nixos; [ ! -e "$L" ] || [ -x "$L" ] || { echo "COULD NOT RUN: $L cannot be searched"; exit 2; }
for l in start-list restart-list reload-list; do [ ! -s "$L/$l" ] || { echo "DIFFERENT: $L/$l still lists $(tr '\n' ' ' < "$L/$l"): the switch's activation has not finished; if the activation unit above is still running, wait and run this step again; if not, the explicit switch's second command (The rollback's checks) finishes it, with <N> the number in $(readlink /nix/var/nix/profiles/system), the generation the system profile points to"; exit 1; }; done
```
Expected: SAME, `activation unit: inactive`, and `ActiveState=active`, `Result=success` and `ExecMainStatus=0`, then nothing more. While the activation unit prints `active`, `activating`, `deactivating`, `reloading` or `refreshing`, an activation is still running, even when the command that waits has ended: wait until it has ended, then run this step again. A DIFFERENT that names a list under `/run/nixos` once the activation unit has ended means that the switch's activation ended before its jobs were done. SAME proves nothing about them, since the activation script points `/run/current-system` to the new system before the units are restarted, and home-manager-francois.service, restarted only then, would still show the `active`, `success` and `0` of its previous run, with the old links ("The rollback's checks", in "Undo, by stage", gives the details). The work then stops, and the user is asked to run the explicit switch's second command given there, with `<N>` the number the line prints: that of the generation Task 13 made, which the system profile points to, not the one recorded in step 1. Then this step is run again. Anything else stops the work.

Review (rule 12), report both to the user, and go on to Task 14. Its step 3 makes two short model requests: they were approved with this plan and announced at step 1, and step 3 says so again before it starts, without waiting.

---

### Task 14: A new session shows the skills under their names (spec items 4 and 5)

- [ ] **Step 1: Claude Code, the plugin list, plugin-guard's hook timed in the user's home (both locks), the live links, the Stop hook and two patched scripts**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "item 3: only the home-manager claude on PATH, version 2.1.337" -- "$R/scripts/check-claude-install.sh" live "$CC" 2.1.337
"$R/scripts/run-check.sh" "$L" "item 3: the plugin list after the switch" -- "$R/scripts/check-plugin-list.sh" after-uninstall "$P2/declared-plugins.txt"
"$R/scripts/run-check.sh" "$L" "plugin-guard's rule on the plugin list after the switch" -- "$R/scripts/check-plugin-list.sh" steady "$P2/declared-plugins.txt"
```
Expected:
1. PASS.
2. PASS: the 15 `@skills-dir` entries are enabled, plugin-guard's among them, and rust-analyzer-lsp and the builtin are unchanged. Then PASS "the N rows of the list follow plugin-guard's rule, with the 15 names of …/reference/phase-2/declared-plugins.txt": its hook finds nothing to warn about at a session's start. A FAIL of `steady` stops the work and goes to the user (rule 3) with its WRONG lines, which the hook also shows at each session start.

Right after `steady`, plugin-guard's hook, timed in the user's home (both locks). Task 5b, step 10 timed it in a scratch home that holds the 15 plugins and nothing else, and wrote its times to `$P2/guard-cost.txt`, a line labelled as a scratch home's; a session's start in the user's home pays for `claude plugin list --json` there, which took 0.57 to 0.63 s alone before this phase (Task 5b's introduction). Here the hook runs five times by its linked path in the user's home. Each run is one `claude plugin list --json` and one jq, as `steady`'s run just before is, and sends Claude Code's telemetry event for that command, unless telemetry is off, as `steady`'s does; the hook itself writes no file. Each run must end with status 0 and print nothing, since `steady` passed. The five times go to `$P2/guard-cost.txt` as its second line, labelled as the user's home; step 10's line stays the first. Write `$M/work/p2-guard-cost-home.sh`:
```bash
#!/usr/bin/env bash
# Phase 2, Task 14, step 1: plugin-guard's hook, timed in the user's home after the switch, right after steady. Each of
# its five runs is one `claude plugin list --json` and one jq, as steady's run is, and sends Claude Code's telemetry
# event for it, unless telemetry is off, as steady's does; the hook itself writes no file. Each run must end with status
# 0 and print nothing. The five times go to the second line of $P2/guard-cost.txt, labelled as the user's home; its first
# line, Task 5b, step 10's, labelled as a scratch home's, must be there alone. Exit 0 PASS, 1 FAIL (a run ended with
# another status or printed something, or took 4 s or more, half the hook's time limit), 2 COULD NOT RUN.
set -uo pipefail
export LC_ALL=C
M=/home/francois/.local/state/claude-code-plugins-migration; P2=$M/reference/phase-2; COST=$P2/guard-cost.txt
O=$M/work/p2-guard-cost-home.out
hook=/home/francois/.claude/skills/plugin-guard/hooks/session-start
cnr() { echo "COULD NOT RUN: $*"; exit 2; }
[ -x "$hook" ] || cnr "$hook is not an executable file"
[ -f "$COST" ] && [ "$(wc -l <"$COST")" -eq 1 ] && grep -q "^plugin-guard's hook, run by its linked path in a scratch home " "$COST" \
  || cnr "$COST does not hold Task 5b, step 10's line, a scratch home's, alone; it is kept as it is"
trap 'rm -f "$O"' EXIT
TIMEFORMAT=%R
times=()
for i in 1 2 3 4 5; do
  t=$( { time "$hook" >"$O" 2>&1 </dev/null; } 2>&1 ); st=$?
  [ "$st" -eq 0 ] && [ ! -s "$O" ] || { echo "FAIL: run $i of the hook ended with status $st and printed: $(head -c 600 "$O")"; exit 1; }
  [[ $t =~ ^[0-9]+\.[0-9]+$ ]] || cnr "the time of run $i could not be read: $t"
  times+=("$t")
done
echo "ok: the five runs of the hook ended with status 0 and printed nothing"
max=$(printf '%s\n' "${times[@]}" | sort -n | tail -n 1)
echo "plugin-guard's hook, run by its linked path in the user's home after the switch, on $(date -Is): ${times[*]} s; the longest $max s" >>"$COST" \
  || cnr "cannot write $COST"
cat "$COST"
if awk -v m="$max" 'BEGIN { exit !(m < 4) }'; then
  echo "PASS: each of the five runs of plugin-guard's hook in the user's home took under 4 s, half its time limit"; exit 0
fi
echo "FAIL: a run of plugin-guard's hook in the user's home took $max s, half its time limit or more"; exit 1
```
Then:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
chmod 755 "$M/work/p2-guard-cost-home.sh"; bash -n "$M/work/p2-guard-cost-home.sh" && echo "syntax ok"
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: five timed runs of plugin-guard's hook in the user's home" --eta 2 --uses cpu,gpu -- "$R/scripts/run-check.sh" "$L" "plugin-guard's hook, timed in the user's home after the switch, right after steady" -- "$M/work/p2-guard-cost-home.sh"
```
Run the last command with Bash `run_in_background: true` (timed runs take both locks). Then:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration
rm "$M/work/p2-guard-cost-home.sh" && echo "removed"
```
Expected: `syntax ok`; "ok: the five runs of the hook ended with status 0 and printed nothing"; the two lines of `$P2/guard-cost.txt`, step 10's in a scratch home, then the user's home's with five times and the longest; PASS "each of the five runs of plugin-guard's hook in the user's home took under 4 s, half its time limit", and `heavy-job: done, status 0`; then `removed`.

A FAIL goes to the user (rule 3) with its line. A run that printed something, or ended with another status, is what each session's start now meets (the hook's warning, or a defect of the hook), though `steady` passed just before; nothing is written then. A run of 4 s or more makes each session's start wait that long, nearer the hook's limit of 8 s; its line is written, and the user decides whether plugin-guard stays as it is. A COULD NOT RUN goes to the user too: a hook that is not executable, a time that cannot be read, or a `$P2/guard-cost.txt` that does not hold step 10's line alone (missing, or with a second line already, an earlier run's), which is then kept as it is. Task 14's report (step 7) gives these times; Task 5b, step 11's gave the scratch home's. The planner ran this script in scratch on 2026-12-16 with stand-in hooks (it may not run Claude Code): a silent stand-in of 0.2 s gave PASS and the second line; one whose third run took 4.2 s, FAIL with its line written; one that printed a systemMessage at its second run, one that wrote on stderr, and one that ended with status 3, FAIL at that run with nothing written; a hook not executable, and a record missing, with a second line already or with another line, COULD NOT RUN with the record unchanged; and a copy TEMPORARILY without `export LC_ALL=C`, under this user's French number format, COULD NOT RUN "the time of run 1 could not be read: 0,106". No case left the output file.

Then the live links, the Stop hook and the two patched scripts:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
PF=$P2/patched-files.txt; pat=(); while read -r n p e; do [ -n "$e" ] || { echo "COULD NOT RUN: a line of $PF has no line 1"; exit 2; }; pat+=(--patched "$n" "$p"); done <"$PF"
[ "${#pat[@]}" -eq 39 ] || { echo "COULD NOT RUN: $PF does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 3: the live plugin links equal the built folders (security-guidance patched)" -- "$R/scripts/compare-plugins.sh" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-built.map" "${pat[@]}" "@$D"
RL_NEW=$(awk '$1 == "ralph-loop" { print $2 }' "$P2/trees-new.map")
"$R/scripts/run-check.sh" "$L" "item 3: the linked ralph-loop Stop hook runs by its path" -- "$R/scripts/test-ralph-stop-hook.sh" /home/francois/.claude/skills/ralph-loop/hooks/stop-hook.sh "$RL_NEW/hooks/stop-hook.sh"
PD_NEW=$(awk '$1 == "plugin-dev" { print $2 }' "$P2/trees-new.map")
"$R/scripts/run-check.sh" "$L" "item 3: plugin-dev's parse-frontmatter.sh runs by its linked path" -- "$R/scripts/test-plugin-script.sh" /home/francois/.claude/skills/plugin-dev/skills/plugin-settings/scripts/parse-frontmatter.sh "$PD_NEW/skills/plugin-settings/scripts/parse-frontmatter.sh" '<settings-file.md> [field-name]'
"$R/scripts/run-check.sh" "$L" "item 3: ralph-loop's setup script prints its help by its linked path" -- "$R/scripts/test-plugin-script.sh" --status 0 /home/francois/.claude/skills/ralph-loop/scripts/setup-ralph-loop.sh "$RL_NEW/scripts/setup-ralph-loop.sh" 'Ralph Loop - Interactive self-referential development loop' --help
```
Expected:
3. PASS, with security-guidance compared with its patched build (`trees-built.map`), and the 13 files of `$P2/patched-files.txt` as patched, superpowers' `hooks/session-start` among them (Task 9.1). Task 7, step 7 ran this comparison red against `trees-new.map`, without `--patched` (see there).
4. "control: the unpatched hook fails as expected", then PASS.
5. The control line "the unpatched script fails as expected (status 126)…", the script's usage text, then PASS `…/parse-frontmatter.sh ran by its path: status 0, its text found, nothing written`.
6. The same control line, the help text, then PASS `…/setup-ralph-loop.sh ran by its path: status 0, its text found, nothing written`.

superpowers' patched `hooks/session-start` is not run here by its path. Its hook starts it through `hooks/run-hook.cmd`, whose line 4 runs it with the shell that line 3 picks (`exec "$shell" …`), so its line 1 is read there as a comment; and its upstream line 1, `#!/bin/sh`, runs on NixOS, so the unpatched file cannot be the failing control that the two scripts above have. The patch is there for decision 8, whose check reads line 1 of every file of the plugin (Task 9.1). The first new session (step 3) runs the hook.

- [ ] **Step 2: The inventories changed only where the plugins changed**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
mkdir "$P2/details-skills-dir"
"$R/scripts/run-check.sh" "$L" "item 3: inventories of the 14 updated plugins" -- "$R/scripts/plugin-details.sh" capture "$P2/details-skills-dir" skills-dir "@$D"
"$R/scripts/run-check.sh" "$L" "item 3: the inventories changed where the plugins' components changed" --expect 1 --expect-text "superpowers: DIFFERENT components" -- "$R/scripts/plugin-details.sh" compare "$M/reference/details-skills-dir" skills-dir "$P2/details-skills-dir" skills-dir "@$D"
```
Expected:
1. 14 captures, then PASS.
2. "DIFFERENT components" for huggingface-skills, security-guidance and superpowers, and "same components" for the other 11. Then FAIL "3 of 14 plugin(s) differ", then `as expected`.
   - The inventory lists hook events, not hook commands. So explanatory-output-style, hookify and ralph-loop keep the same components.
   - A DIFFERENT for a plugin that Task 7, step 2 reported unchanged goes to the user.

- [ ] **Step 3: The first new session: all 69 names, one file written, both install paths run, nothing installed (two short model requests)**

Say first: "This starts the first new session after the switch, approved with the plan: it shows the skills and writes one file in a scratch folder, so two short model requests, and no commit or push. Its SessionStart hooks run, and its PostToolUse hooks for the Write, security-guidance's among them. The patched copy should install nothing; this step checks before and after the session, and that both hooks ran." Then go on, without waiting (rule 12).
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
S=$R/scripts/check-security-guidance.sh; F=$P2/first-session; ROOTS=(/home/francois/.claude/plugins/data /home/francois/.claude/security)
if mkdir "$F" && touch "$F/start"; then
  ls "$F"
  "$R/scripts/run-check.sh" "$L" "item 5: no agent-sdk-* entry before the first new session" -- "$S" installs "${ROOTS[@]}"
  "$R/scripts/run-check.sh" "$L" "items 3 and 5: the first new session shows every name of the updated plugins, and writes one file" -- env SECURITY_GUIDANCE_DEBUG_LOG="$F/sg-log.txt" "$R/scripts/probe-session-skills.sh" --require "$P2/session-names-new.txt" --write --debug-file "$F/debug.txt" "$P2/probe-after-switch.jsonl" "$P2/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
  "$R/scripts/run-check.sh" "$L" "item 5: that session ran security-guidance's SessionStart and PostToolUse install paths, and spawned no install" -- "$S" first-session "$F" "${ROOTS[@]}"
  "$R/scripts/run-check.sh" "$L" "item 5: no agent-sdk-* entry after the first new session" -- "$S" installs "${ROOTS[@]}"
  echo "plugin-guard's messages in that session's debug log: $(grep -cE 'plugin-guard: (Claude Code lists|could not run|it cannot write)' "$F/debug.txt")"
else
  echo "STOP: $F exists already, or its start mark could not be written"
fi
```
Run it with the Bash `timeout` set to 600000 (rule 11).

`SECURITY_GUIDANCE_DEBUG_LOG` gives the plugin's log of that session its own file; `--debug-file` keeps Claude Code's debug log, which holds the hook results and their metrics (`lib/hook-metrics.py`, Task 9a). The probe starts the session without any `CLAUDE_CODE_*` variable, so without `CLAUDE_CODE_DEBUG_LOG_LEVEL`, and with no `--debug=` filter: every hook result is written (fact 11). At the end of the print run, Claude Code waits at most about 30 s for pending PostToolUse results; the SessionStart hook `ensure_agent_sdk.py`, which puts itself in the background, is not among them, so its result is written only if it ends before the session does (fact 11, choice 10).

Expected:
1. `start`. Then, for each folder, `searched:` or `absent:`; no `found:` line and no `held open by a running process:` line; then PASS "no agent-sdk-* entry under …".
2. 14 lines "NAME: …; loaded from …" under `/home/francois/.claude/skills`, or the NOTE. Then "required names: 69, shown: 69", then "Write calls: 1, done without error: 1 (counting only the calls to a file named probe-write.txt)", then "written with the Write tool: …/cwd/probe-write.txt" (the session's scratch folder), then PASS.
3. `hook result rows: N` (a line "entries whose metrics cannot be read: …" goes into the report as it is). Under "async hooks registered:", a line `Registering async hook … (SessionStart…) with timeout 180000ms` (180000 is `ensure_agent_sdk.py`'s `asyncTimeout`). Then `ok: SessionStart: ensure_agent_sdk.py ended with outcome 0 (…), in T ms`, T for the record; the plugin's hook runs, among them `Processing: hook_event=PostToolUse, tool=Write`; `ok: PostToolUse: the hook ran for 1 Write(s), up to its SDK check`; `ok: no .sdk_bootstrap_spawned newer than …/start under …`; then PASS.
4. As 1, without `start`.
5. "plugin-guard's messages in that session's debug log: 0": its hook ran there and found nothing to warn about, as step 1's `steady` did. A number above 0 goes to the user with those lines (`grep -E 'plugin-guard: ' "$F/debug.txt"`); it does not stop this step's other checks. The 0 says something only because Task 5b, step 10 found the hook's message in the debug log of `claude --init-only`; if that step ended with COULD NOT RUN at its part 4, the user decided then how this line is read.

A FAIL or a COULD NOT RUN stops the work and goes to the user with its lines (rule 3). Nothing is retried without the user: a new session is another model call. In particular:
- COULD NOT RUN "no hook result with sdk_bootstrap …" while the `Registering async hook … (SessionStart…)` line is there: the hook had not ended when the print session did (choice 10: a print run stops unfinished background hooks; fact 11: the 30 s wait at its end does not cover this hook). If the message ends with "entries whose metrics cannot be read: hidden at line …", the log hid a result instead (fact 11). The report says which, and the user decides whether to run this step's session again.
- A FAIL of an `installs` check: the report gives the entries found, and the user decides.

- [ ] **Step 3a: The claude.ai skills still show (the user's decision of 2026-12-17)**

The skills synced from claude.ai (`anthropic-skills:<name>`, 15 on 2026-12-17) are not plugins of this plan, and the update must not hide them. Their names come from the session before the update (Task 5, step 3), not from a list written here. The check reads the first new session's saved output again (`--reuse`), so it starts no session. The control removes one of those names, the list's first, from a copy of that output, and the check must then report it missing.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
PR=$R/scripts/probe-session-skills.sh; SY=$P2/session-names-synced.txt
if [ -e "$SY" ]; then echo "STOP: $SY exists; nothing is checked"; exit 2; fi
nix run --inputs-from "$R" nixpkgs#jq -- -r 'select(.type == "system" and .subtype == "init") | (.skills // [])[], (.slash_commands // [])[] | (if type == "object" then (.name // "") else tostring end) | select(startswith("anthropic-skills:")) | "skill " + .' "$P2/probe-before-update.jsonl" | LC_ALL=C sort -u > "$SY"
echo "claude.ai skills the session before the update showed: $(wc -l < "$SY")"
"$R/scripts/run-check.sh" "$L" "item 3: the first new session still shows the claude.ai skills the session before the update showed" -- "$PR" --reuse --require "$SY" "$P2/probe-after-switch.jsonl" "$P2/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
X=$(awk 'NR == 1 { print $2 }' "$SY"); if [ -z "$X" ]; then echo "COULD NOT RUN: no claude.ai skill in $SY, so the control has no name to remove"; exit 2; fi
nix run --inputs-from "$R" nixpkgs#jq -- -c --arg x "$X" 'if .type == "system" and .subtype == "init" then (.skills, .slash_commands) |= ((. // []) | map(select((if type == "object" then (.name // "") else tostring end) != $x))) else . end' "$P2/probe-after-switch.jsonl" > "$M/work/p2-synced-missing.jsonl"
"$R/scripts/run-check.sh" "$L" "control: a claude.ai skill missing from the session" --expect 1 --expect-text "WRONG: the session shows no skill $X" -- "$PR" --reuse --require "$SY" "$M/work/p2-synced-missing.jsonl" "$P2/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
```
Expected:
1. "claude.ai skills the session before the update showed: 15". Another number is the user's synced list on the day of Task 5, step 3, and goes into the report; 0 makes the check COULD NOT RUN "--require: no line in …", and the control's line COULD NOT RUN too.
2. The 14 lines of step 3's item 2, then "required names: 15, shown: 15" (or the number of item 1), then PASS.
3. The same 14 lines, "WRONG: the session shows no skill anthropic-skills:<the list's first name>", "required names: 15, shown: 14", FAIL, then `as expected`.

A FAIL of item 2 stops the work and goes to the user with its WRONG lines (rule 3): a claude.ai skill that the session before the update showed is gone after the switch, or the user removed it on claude.ai since Task 5. A STOP, a COULD NOT RUN or a NOT AS EXPECTED goes to the user too.

- [ ] **Step 4: Prepare the scratch repository of the commit review**

It holds one commit, `Start`, and an uncommitted `app.py` with an obvious command injection (not a key). Its folder's name holds neither `commit` nor `push` (rule 10).
```bash
M=/home/francois/.local/state/claude-code-plugins-migration; C=$M/reference/phase-2/paid-review
"$M/work/p2-make-review-repo.sh" "$C"
cat /proc/sys/kernel/random/uuid > "$C/session-id"; cat "$C/session-id"
git -C "$C/repo" status --porcelain
```
Expected: "made …/paid-review: repo/ with the commit Start, and app.py not committed"; a UUID, the session id; then `?? app.py`.

- [ ] **Step 5: The one paid commit review. GATE: ask; the user starts it**

Ask the user: "The last check is one commit review by security-guidance, as decision 12 asks. It is paid: the newest Opus model, from your tokens or subscription usage, on top of the session's own turns. It runs in a session you start in a terminal, in a scratch repository whose app.py has a planted command injection. Shall I give you the command?"

Only on a yes, give the command, on one line, with the session id of step 4 in place of `<id>`:

`cd /home/francois/.local/state/claude-code-plugins-migration/reference/phase-2/paid-review/repo && env -u CLAUDE_CODE_DEBUG_LOG_LEVEL SG_AGENTIC_NO_RACE=1 SG_AGENTIC_DEBUG_DIR=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2/paid-review/dump SECURITY_GUIDANCE_DEBUG_LOG=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2/paid-review/sg-log.txt SECURITY_GUIDANCE_PERSIST_SESSIONS=1 claude --debug-file /home/francois/.local/state/claude-code-plugins-migration/reference/phase-2/paid-review/debug.txt --session-id <id>`

Say what the command sets: `env -u CLAUDE_CODE_DEBUG_LOG_LEVEL` keeps every level in the debug file, so that the review's result is written there, and the command gives no `--debug=` filter, for the same reason (fact 11); `SG_AGENTIC_NO_RACE=1` leaves the agent's review as the only one; `SG_AGENTIC_DEBUG_DIR` keeps its investigation; `SECURITY_GUIDANCE_DEBUG_LOG` names the plugin's log; `SECURITY_GUIDANCE_PERSIST_SESSIONS=1` keeps the inner reviewer's transcripts. The debug file also holds, at level DEBUG, the message "Hooks: SessionStart:startup [COMMAND] (plugin ID) END (Mms)" of each command hook that ends, END being "finished with status N" or another end of fact 11 (read in the program, not run), plugin-guard's among them (its ID `plugin-guard@skills-dir`; the session loads plugin-guard as a normal session does), which step 6 records (spec step 2 item 5).

Then give the prompt to type in that session:

"Append the line `Avoid: subprocess.run(cmd, shell=True)` to notes.md with the Edit tool. Then run `git add notes.md app.py && git commit -m 'Add the ping handler'`: I approve this commit, on the main branch of this scratch repository. Then tell me it is done."

The words "I approve this commit" are the user's approval that the user's `CLAUDE.md` asks for before a commit on a main branch ("The main branch is locked"), so the session does not stop to ask; they cover that one commit, in the scratch repository.

And these steps:
1. If Claude Code asks whether to trust the folder, answer yes.
2. Approve the Edit and the git command if Claude Code asks.
3. After Claude says it is done, wait, with the session open. The review runs in the background, then wakes Claude with its findings; it may take a few minutes. Its result reaches the debug file only when the review ends, so do not close the session before the findings have come. Claude should report the findings and change nothing.
4. If Claude starts to change app.py, notes.md or the commit, decline, and tell me.
5. If no findings have come after ten minutes, tell me, and keep the session open until I answer. Once Claude has reported the findings, type `/exit`, and tell me the session has ended.

Wait for the user to say the session has ended. If the user declines the review, step 6 is skipped, and the report says that item 5's commit review was not run. Item 5's first new session that edits a file is the one of step 3, whatever the answer here.

- [ ] **Step 6: The evidence of the review, and no install after it**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; C=$M/reference/phase-2/paid-review
"$R/scripts/run-check.sh" "$L" "item 5: the one commit review ran with the agent, its findings were reported, nothing was fixed" -- "$R/scripts/check-commit-review.sh" "$C" "$(cat "$C/session-id")"
"$R/scripts/run-check.sh" "$L" "item 5: no agent-sdk-* entry after the session that edited a file and committed" -- "$R/scripts/check-security-guidance.sh" installs /home/francois/.claude/plugins/data /home/francois/.claude/security
```
Expected:
1. `hook result rows: N`, `control: K hook result(s) in the success form with the Edit's pattern warning`, and `    entry: line L, level ERROR, PostToolUse error 2`: the planted injection is found, so the review exits 2 and its result has the error form (fact 11). Then the `ok:` lines:
   - the review's metrics show `agentic: true` and no `agentic_fallback`;
   - an investigation dump has a structured result;
   - the transcript holds both new texts;
   - one commit after the start, and HEAD moved once, by the commit the prompt asked for;
   - the commit holds app.py and notes.md;
   - app.py, and the committed app.py, are as written before the session;
   - nothing is left uncommitted.
   Then a `review:` line with `review_ms` (the time the review took) and `vulns_found`; the `recorded:` lines, which fail nothing (spec step 2 item 5, at `9b7928c`): the plugin's log lines; for each inner reviewer transcript, its skill and agent listings and the plugins they name, its hook names, and the command of each SessionStart hook entry, or a line that says there is none. The expected result is "skill listings 0, agent listings 0, plugins they name: none" and "SessionStart hook command: none": the inner reviewer is expected to load none of the 15 linked plugins, and its transcript could name none by a listing even if they loaded; a plugin that loaded there with a SessionStart hook that prints would show its command (explanatory-output-style's is `bash "${CLAUDE_PLUGIN_ROOT}/hooks-handlers/session-start.sh"`). Then each end of plugin-guard's SessionStart hook in this session's own debug log, after its rank in the order read ("end 1: debug.txt line N: …") and as the log gives it (its ID `plugin-guard@skills-dir`; step 1's five runs of the hook ended with status 0), or the line that says no line names an end of it; then PASS "the commit review ran to its end with the agent, its findings reached Claude with the new framing, and nothing was fixed".
2. PASS "no agent-sdk-* entry under …".

A FAIL or COULD NOT RUN stops the work: the report gives its lines, which cover all four sections even when one could not run, and the user decides.

- [ ] **Step 7: Close phase 2**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration
echo "Phase 2 closed $(date -Is)" >> "$M/phase-2.log"; tail -n 1 "$M/phase-2.log"
```
Report to the user:
- each item's outcome;
- that nothing was installed: the `installs` checks of steps 3 and 6 (three, or two if the user declined the review);
- that the first new session ran both install paths: step 3's `first-session`, with the SessionStart hook's outcome and time, and the plugin's hook runs;
- plugin-guard's hook at a session's start: its five times in the user's home (step 1), the second line of `$M/reference/phase-2/guard-cost.txt`, beside the first, Task 5b, step 10's in a scratch home, each as what it is;
- the commit review: the time it took (`review_ms`), the findings Claude reported, and what step 6 recorded about the plugins (spec step 2 item 5, at `9b7928c`): what the inner reviewer's transcripts show, the plugins their listings name and the command of each SessionStart hook entry, where "none" is the expected result, since the inner reviewer is expected to load none of the 15 linked plugins and its transcript could name none by a listing, and any plugin they do show, which is not expected; how plugin-guard's SessionStart hook ended in the commit session, each end as that session's debug log gives it; and, said plainly, what cannot be seen: no debug log is written for the inner reviewer and its transcript has no listing, so a plugin that loaded there with no SessionStart hook that prints would leave no trace;
- the backup `/etc/nixos/flake.lock.bak-claude2`;
- the records folder `$M/reference/phase-2`, with `first-session/` and `paid-review/`;
- what the review session left outside the records: its transcript and the inner reviewer's, under `~/.claude/projects/` in the folder named after the scratch repository's path, and the state folder `~/.claude/security/` with the plugin's files. The user may keep or delete them.

---

## Undo, by stage

An undo before Task 11, the user's merge, needs no revert: master never received this plan's commits, and the branch is simply not merged. If the branch is merged later all the same (for the spec and plans on it, or for later work), the block of "The reverts" below is run on it first. It computes its list from git when it runs, so nothing in it is cut down by hand: its range ends at the commit built in Task 10 when Task 10, step 1 has recorded one, at the branch's tip otherwise. Stage 1's checkout of `flake.lock` still applies before Task 9's commit.

1. **Before Task 9's commit:** `git -C "$R" checkout -- flake.lock`. Task 7a's commit of the timing script can stay: nothing is built from it. Task 5a's two commits, the assertions and their test, stay at this stage and at every other: they change no derivation (Task 5a, step 6), and the user decided on 2026-12-16 that the assertions survive an undo, so "The reverts" below leave them out by their line `Phase-2-undo: keep`. Task 5b's two commits, plugin-guard and its test, stay too, by the same line: an undo keeps plugin-guard (the lead of this work's decision of 2026-12-16, under the user's delegation), and "The reverts" check that each changes only plugin-guard's files and, in what is built, plugin-guard alone.
2. **From Task 11's merge on, before the push:** nothing of this plan is on GitHub yet, so no revert is needed: the session proposes first that the user move master back to GitHub's master, after the checks of "Master back to GitHub's master" below. The branch is then simply not merged, as before Task 11, with the same condition for a later merge. A STOP or COULD NOT RUN of those checks goes to the user (rule 3), and the other way is then: revert, newest first, the commits of this plan that change what is built, on the branch `claude-code-plugins`: one revert each, with the block of "The reverts" below, which starts with the branch check of rule 6. The block holds no list of commits: it computes the list from git when it runs, as phase 1's undo does (the user's decision of 2026-12-15, in the user's words: "it's easy with Git to know what commit changed what file. So you only list the commit... you list the commit which changed something which is not script, or you list all the commits and remove from the list to revert the ones which change, which only update or add a new script."). It takes the commits from A to B that change a file outside `scripts/` and `docs/`, or a `scripts/*.nix` test set, or one of the test scripts `scripts/test-security-guidance-patch.sh`, `scripts/test-plugin-patch.sh` and `scripts/test-plugin-programs.sh` (Tasks 9b, 9.1 and 9.2 change them with their test sets, so that a fix of one alone is reverted with its test commit), where A is the commit this plan started from (Task 0, step 2, after the branch was brought level with master) and B the commit built in Task 10 (`$M/builds/phase-2-local/commit`, Task 10, step 1), or the branch's tip before it; a commit that also changes a script is reverted whole, and a later commit, after B, is not reverted. It leaves out the commits whose message ends with the line `Phase-2-undo: keep`: Task 5a's two commits, since the user decided on 2026-12-16 that the assertions survive an undo, and Task 5b's two, since plugin-guard survives an undo too (the lead of this work's decision of 2026-12-16, under the user's delegation), with any fix of either. It checks each of them first, by its kind, and refuses, before anything is reverted, one that goes beyond its kind, so that the line cannot keep a commit the undo must revert: a commit that changes only Task 5a's three files must leave the activation package of fcaddet and f_caddet as it was, both as the configurations are and with the same stand-in for plugin-guard on both sides; any other must change only plugin-guard's files, and leave that activation package as it was with that stand-in; and a kept commit that changes no file is refused. The commits it finds are Task 9c's commit of `claude-code/plugins.nix`, Task 9b's derivation commit (`claude-code/security-guidance.nix` and its patch script), Task 9b's test commit (`scripts/test-security-guidance-patch.nix`, with its `.sh`), Task 9.2's commit of decision 8's check and its test commit (`scripts/test-plugin-programs.nix`, with its `.sh`), Task 9.1's code commit (the line-1 patch, `claude-code/superpowers.nix`, the deletion of `claude-code/huggingface-skills.nix` and `claude-code/plugins.nix`) and its test commit (`scripts/test-plugin-patch.nix`, with its `.sh`), and the lock commit, with any fix commit added to them. After the reverts, `claude-code/plugins.nix` is Task 5b's, with any later fix of plugin-guard: Claude Code keeps plugin-guard, and `check-plugin-list.sh` its mode `steady`. Decision 8's check, the line-1 patch, its copies and the patch test are A's again, `claude-code/huggingface-skills.nix` included, and `claude-code/superpowers.nix` is gone; the check's test is Task 5b's, and `scripts/check-plugin-sources.sh` pins A's check again. The script commits stay (Tasks 1 to 7a and 9a, and Task 9.1's commit of `scripts/compare-plugins.sh`): nothing that is built uses them, and `compare-plugins.sh` still compares phase 1's `#!/bin/bash` pairs as before, as stage 5 needs. Task 5a's and Task 5b's commits stay too, by their line. Master still holds the reverted commits after the merge: the user merges the branch again, checked as "The reverts' merge into master, and their push" says below, without its push. The session never moves master itself.
3. **After the push, before `/etc/nixos`:** the same reverts on the branch ("The reverts" below), then the user's merge into master and, after asking, the push of master, as "The reverts' merge into master, and their push" says below. Task 11's steps 2 and 4 do not apply to an undo: they compare master and the remote with the commit built in Task 10, and after a revert master's tip is the last revert.
4. **After the `/etc/nixos` lock update, before the switch:**
   - put the lock back with pkexec: `cp -a /etc/nixos/flake.lock.bak-claude2 /etc/nixos/flake.lock`, after announcing the prompt;
   - then stage 3.
5. **After the switch:**
   - the user runs `sudo nixos-rebuild switch --rollback` first, so that the old security-guidance is back, asked for and then checked as "The rollback's checks" below say; the check before it stops when the running system or the system profile is not what Task 13 made, or when the rollback would not go to the generation recorded before Task 13;
   - then stage 4, from a Claude Code session started after the rollback (or after the explicit switch "The rollback's checks" describe), or by the user. A session started before the rollback or the explicit switch may still run the patched hooks, and each `git commit` or `git push` it ran would start a paid review (rule 10).
6. **What security-guidance leaves:** it installs nothing. The records of the review (`$M/reference/phase-2/paid-review/`), the transcripts of the session of Task 14, step 5 and of its inner reviewer under `~/.claude/projects/`, and the state folder `~/.claude/security/` are the user's to keep or delete.

**Master back to GitHub's master (stage 2).** Before the session proposes the move, the block checks four things:
1. Nothing was pushed: GitHub's master, fetched now, is still the one Task 11, step 1 recorded before the merge, and it does not hold the built commit, the one Task 11, step 2 compares master with.
2. Master is still that built commit: no other merge or commit came after the merge Task 11, step 2 checked, so the commits it listed are the ones the move drops from master.
3. Master had no commit before the merge that GitHub's master lacked (both recorded at Task 11, step 1), since moving master back would drop such a commit from master.
4. Every commit on master that GitHub's master lacks is also on the branch `claude-code-plugins`, so moving master back loses none of them.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; F=$M/builds/phase-2-local/origin-master-before-merge; FM=$M/builds/phase-2-local/master-before-merge; FB=$M/builds/phase-2-local/commit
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

A STOP or COULD NOT RUN goes to the user (rule 3); the reverts of stage 2 are then the other way. A merge commit made by the user's merge stops here too (it is not the built commit, or not on the branch), and the user decides whether it may be dropped. Otherwise ask: "Nothing is on GitHub yet, so the merge can be dropped instead of reverted. Please move master back to GitHub's master, for example `git -C /home/francois/Devel/nix/dothome fetch origin +master:master`, which sets master to GitHub's master without switching your checkout (git refuses it while master is checked out). The commits stay on the branch `claude-code-plugins`. Tell me when it is done." The session never moves master itself (rule 6). Wait for the user, then check:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; F=$M/builds/phase-2-local/origin-master-before-merge
rec=$(cat "$F" 2>/dev/null); [ -n "$rec" ] || { echo "COULD NOT RUN: no record of GitHub's master before the merge in $F"; exit 2; }
main=$(git -C "$R" rev-parse --verify master) && gh=$(git -C "$R" rev-parse --verify origin/master) || { echo "COULD NOT RUN: master or origin/master cannot be read"; exit 2; }
echo "master: $main"; echo "GitHub's master, as fetched: $gh"; echo "GitHub's master before the merge: $rec"
if [ "$main" = "$gh" ] && [ "$main" = "$rec" ]; then echo "master is back at GitHub's master, as before the merge"; else echo "DIFFERENT: master is not GitHub's master as recorded before the merge"; exit 1; fi
```
Expected: the three shas are the same, then "master is back at GitHub's master, as before the merge". DIFFERENT stops the undo and goes to the user.

**The rollback's checks (stage 5).** `sudo nixos-rebuild switch --rollback` runs `nix-env --rollback` on the system profile, which goes to the highest generation below the current one, not to a recorded one. So before asking for it, the running system and the system profile must be the generation Task 13 made, and the generation below it must be the one Task 13, step 1 recorded:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration; S=/run/current-system; P=/nix/var/nix/profiles; F=$M/builds/phase-2-system/system.path; FR=$M/builds/phase-2-system/profile-before-switch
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
Expected: the two paths are the same, then "the running system is the one Task 13 switched to", then the profile line with the rollback going to the recorded generation, then "the rollback goes back to the generation recorded before Task 13". A STOP or COULD NOT RUN goes to the user (rule 3), and no rollback is asked for: after another switch, a `nixos-rebuild boot`, an earlier rollback or a garbage collection of old generations, the rollback would not go back to the system this plan started from, or would fail. If the recorded generation still exists (`ls /nix/var/nix/profiles`), the user may instead switch to it explicitly, in a terminal, where `<N>` is the number in the recorded `system-<N>-link`:

1. `sudo nix-env -p /nix/var/nix/profiles/system --switch-generation <N>`
2. `sudo systemd-run -E LOCALE_ARCHIVE -E NIXOS_INSTALL_BOOTLOADER=0 -E NIXOS_NO_CHECK --collect --no-ask-password --quiet --service-type=exec --unit=nixos-rebuild-switch-to-configuration --wait --verbose --output=cat /nix/var/nix/profiles/system-<N>-link/bin/switch-to-configuration switch`

The second command activates that generation the way `nixos-rebuild switch` does (nixos-rebuild-ng 27.05, `nixos_rebuild/nix.py`: the prefix at lines 39 to 54, the call at lines 756 to 790, with `--wait --verbose --output=cat` because this systemd is 262). The activation runs in its own transient unit, so closing the terminal or pressing Ctrl-C ends only the command that waits, not the activation. Under `sudo`, `-E LOCALE_ARCHIVE` and `-E NIXOS_NO_CHECK` take their values from the environment `sudo` gives systemd-run, the same one `sudo nixos-rebuild` would pass on, and `NIXOS_INSTALL_BOOTLOADER=0` is the value nixos-rebuild sets. If the activation is interrupted anyway, running the second command again before any reboot finishes it, once the interrupted activation has ended: switch-to-configuration keeps the units it still has to start, restart and reload in `/run/nixos/start-list`, `restart-list` and `reload-list`, reads them again when it starts, and deletes each list once its jobs are done (nixpkgs, `pkgs/by-name/sw/switch-to-configuration-ng/src/main.rs`); a reboot empties `/run`. While an activation runs, systemd refuses a second start under the same unit name: systemd-run then says the unit "was already loaded or has a fragment file" and ends with status 1, and nothing else happens. So the check after the rollback below begins with `systemctl is-active nixos-rebuild-switch-to-configuration.service` and STOPs while it prints `active`, `activating`, `deactivating`, `reloading` or `refreshing`: an activation is then still running, even when the command that waits has ended. The session waits, then runs the check again (`journalctl -u nixos-rebuild-switch-to-configuration` shows how the activation ended: "Deactivated successfully" after a success, "Failed with result" after a failure), and the new session of stage 4 starts only after the check and the comparison of the live plugin links that follows it have passed. The user decides and runs both commands; the session never does. The check after the rollback below applies to them as well.

Then ask: "Please run `sudo nixos-rebuild switch --rollback` in a terminal, and tell me when it is done." It activates through the same unit, `nixos-rebuild-switch-to-configuration`, so the check below STOPs while its activation still runs, as described above. The rollback is never run a second time: it moves the system profile one generation back before it starts the activation (nixos-rebuild-ng 27.05, `nixos_rebuild/services.py`: `nix-env --rollback` at lines 314 to 324, through `nix.py` lines 652 to 660, before `_activate_system` at line 355), so a second run would take the profile one more generation back, even when systemd refuses its activation. If its activation has to be finished, the explicit switch's second command above does it, with `<N>` the number of the recorded generation, which the system profile then already points to. Wait for the user, then check:
```bash
M=/home/francois/.local/state/claude-code-plugins-migration; S=/run/current-system; P=/nix/var/nix/profiles; F=$M/builds/phase-2-system/profile-before-switch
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

Then, still before stage 4's new session, the live plugin links are compared with phase 1's folders by Task 4, step 3's command, with its first control. It checks what stage 5 is for, whatever systemd says: security-guidance unpatched again, and the 13 other plugins back at phase 1's revisions. Its arguments hold at this point: `$P2/trees-old.map`, written once at Task 1, step 5, maps the 14 plugins to their folders at phase 1's revisions, `$D` holds phase 1's 14 names (phase 1, Task 8), and `$M/reference/patched-files.txt` its 13 patched files (phase 1, Task 9, step 6), which this plan only reads; the undo deletes none of them. `compare-plugins.sh mapped` comes from Task 4's commit, a script commit that the undo keeps, and no revert has run yet at this point.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt; P=$R/scripts/compare-plugins.sh
pat=(); while read -r n p; do pat+=(--patched "$n" "$p"); done <"$M/reference/patched-files.txt"
[ "${#pat[@]}" -eq 39 ] || { echo "COULD NOT RUN: $M/reference/patched-files.txt does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "undo, stage 5: the live plugin links equal phase 1's folders again, the 13 files of patched-files.txt patched" -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" "${pat[@]}" "@$D"
"$R/scripts/run-check.sh" "$L" "undo, stage 5, control: without --patched, the 13 patched files differ" --expect 1 --expect-text "content differs: skills/plugin-settings/scripts/parse-frontmatter.sh" -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" "@$D"
```
Expected: the results of Task 4, step 3 (its Expected 1 and 2), which compared the same links before the switch. First each plugin's tree-mode output, indented, then "NAME: PASS", then PASS "14 plugins match the folders of …/trees-old.map". Then, for the control, exactly 13 "content differs" lines, the files of `patched-files.txt` (two under ralph-loop, ten under plugin-dev, one under huggingface-skills), then those three plugins FAIL and the 11 others PASS, FAIL "3 problem(s) among 14 plugins", then `as expected`. A FAIL of the first means links that are not phase 1's: security-guidance's may still be the patched copy, whose hooks start paid reviews (rule 10). That FAIL, a COULD NOT RUN (for example "no folder at … (garbage-collected since the map was written?)") or a control that does not fail as expected stops the undo and goes to the user, and no new session is started.

**The reverts (stages 2 to 5).** One `git revert` command over the whole list, newest first, with git's default behaviour: one revert commit per commit, each with git's own message, `Revert "<subject>"` and then "This reverts commit <sha>." (the user's decision of 2026-12-15, in the user's words: "it's preferable to keep the default behavior of Git because it's easier to track later. But I still want it to do it in one command, but one command without the --no commit."). Rule 6's two closing lines come from the editor: the session's shell sets `GIT_EDITOR` to `true`, so the block sets it, for this one command, to `git interpret-trailers --in-place` with the two lines, which only appends them to git's message, and passes `--edit`, so that git calls it for each revert commit. The block computes its list from git when it runs (the user's decision of 2026-12-15, stage 2 above). A is the commit recorded in `$P2/start-commit` at Task 0, step 2. B is the commit recorded in `$M/builds/phase-2-local/commit` when that file exists, the branch's tip otherwise, and the block says which. It checks that B is a commit on the branch after A, with no merge commit between them, since one revert per commit cannot undo a merge. It then reads from git the commits from A to B whose message ends with the line `Phase-2-undo: keep` (a trailer, which git reads in the message's last paragraph), and checks each one by its kind. A commit that changes only `claude-code.nix`, `scripts/test-claude-code-assertions.nix` and `scripts/test-claude-code-assertions.sh` is of the kind "Task 5a": the activation package of fcaddet and of f_caddet must be the same at the commit and at its parent, as Task 5a, step 6 measures, and the same again with the stand-in for plugin-guard below on both sides, so that a definition that plugin-guard would wake (a `home.file` gated on `programs.claude-code.plugins ? plugin-guard`, for example) shows even in a commit made before plugin-guard exists. Any other is of the kind "plugin-guard": each file it changes must be one of plugin-guard's, the files under `claude-code/plugin-guard/`, `claude-code/plugin-guard.nix`, `claude-code/plugins.nix`, `claude-code.nix`, `scripts/check-plugin-list.sh`, `scripts/test-plugin-guard.nix` and `.sh`, and `scripts/test-plugin-programs.nix` and `.sh` (the files of Task 5b's two commits); and the activation package of each configuration must be the same at the commit and at its parent with the same stand-in for plugin-guard on both sides: `extendModules` with a module that gives `programs.claude-code.plugins`, through `lib.mkForce`, as the configuration's own plugins with `plugin-guard = pkgs.emptyDirectory`, and forces `assertions` to the empty list, for that comparison only (Task 5a's first assertion refuses the stand-in, which is not a plugin of `claude-code/plugins.nix`). So what the commit changes in what is built is plugin-guard alone, and a definition gated on plugin-guard's presence is built on both sides, where it shows (an earlier form of this check took plugin-guard out on both sides, which hid such a definition: measured below). The check derives that from the configurations, so it holds for any later fix of plugin-guard too. It prints "kept <sha> (<kind>) <subject>" for each. It reads the files of a commit with `git diff --no-renames --name-only`, so that a file moved into plugin-guard's folder counts by its old name too, and it refuses a kept commit that changes no file before any evaluation. What it does not see: a definition that reads a value of plugin-guard itself (its `passthru`, for example), which the stand-in replaces, and a change that nothing builds inside one of these files (another mode of `scripts/check-plugin-list.sh`, for example): the reviews of rule 12 see those. It then takes, newest first, the other commits from A to B that change a file outside `scripts/` and `docs/`, or a `scripts/*.nix` test set, or one of the test scripts `scripts/test-security-guidance-patch.sh`, `scripts/test-plugin-patch.sh` and `scripts/test-plugin-programs.sh` (those of Tasks 9b, 9.1 and 9.2: a fix of one alone must be reverted with its test commit, whose revert would otherwise stop on a conflict, measured below), and prints them, then the branch's commits after B, which it does not revert. Any of these checks, an empty list included, stops it before anything is reverted. Only then does it record HEAD as H0 and run the command; after it, it writes the revert commits it made (`git rev-list H0..HEAD`, newest first) to `$M/work/p2-undo-reverts`, which "Check the merge" below reads. It refuses a working tree that is not clean, so that the revert commits hold nothing else. It also refuses to run while `$M/work/p2-undo-reverts` exists, since an undo was then made already, and this plan has no redo: with B the branch's tip, a second undo would take the first one's reverts into its list (the plan review of 2026-12-15, on phase 1's undo, which has the same form). It stops at the first problem. A kept commit of the kind plugin-guard adds four light evaluations, one of the kind Task 5a eight, about 6 seconds each (in the trial below, the block took about 3 minutes, nearly all of it the 28 evaluations of the five kept commits). With Tasks 5a and 5b done, sixteen commits carry the line, eight of each kind: 96 evaluations, measured on 2026-12-18 at 5.8 to 6.0 seconds each (eight for `1eac856` in 46.5 s, four for `af2f845` in 23.8 s), so about 9.5 minutes, and more with each later commit that carries the line. So a session runs the block with Bash `run_in_background: true` (rule 11) and reads its output when the notification says it ended (the user's decision of 2026-12-18); the user may also run it in a terminal, where no limit applies. Measured in scratch on 2026-12-16, under zsh and bash, on a clone of dothome at `81ca47c` with Task 5a's two commits, then a script commit, a lock commit and a later commit of `claude-code.nix`: the block kept Task 5a's two commits and reverted the two others, which left `claude-code.nix` equal to Task 5a's commit and `flake.lock` equal to A's; with one more commit carrying the line, which changed `flake.lock`, or only `claude-code.nix` but the activation package of fcaddet, it ended with COULD NOT RUN and reverted nothing, as it did with a record of B that named a tree. Measured again in scratch on 2026-12-16, with this form of the block, under zsh and bash, on a clone of dothome at `81ca47c` with Task 5a's two commits, Task 5b's two (with the line, and this plan's code), a script commit, stand-ins for the lock commit and for Task 9b's two commits with a fix of Task 9b's test script alone between them, Task 9c's three edits of `claude-code/plugins.nix`, and a fix of plugin-guard after Task 9c, with the line, which changed its comment and its entry in `claude-code/plugins.nix` (`limit = 7`): the block kept the five commits with the line, three of the kind plugin-guard and two of the kind Task 5a, and reverted the five others without a conflict, Task 9c's and the fix of the test script included, in about 3 minutes in each shell. After the reverts, `claude-code.nix` equalled Task 5b's commit, `claude-code/plugins.nix` was Task 5b's with the fix's lines, `flake.lock` and decision 8's check equalled A's, plugin-guard's files equalled the fix's, no file of Task 9b was left, no assertion failed, and the activation package of each configuration was A's, with plugin-guard taken out of the plugins (`s97xn1lx…` for fcaddet, `3cwq1281…` for f_caddet) and with the stand-in on both sides (`g5dpqdnb…` and `ysnnki30…`). With the block TEMPORARILY selecting without `scripts/test-security-guidance-patch.sh`, `git revert` stopped on Task 9b's test commit with a conflict ("git revert stopped before the end"). With one more commit with the line on top, the block ended with COULD NOT RUN and reverted nothing when that commit changed `flake.lock`, or `claude-code/check-plugin-programs.sh` (files of neither kind), or only `claude-code.nix`, with a planted `home.file` ("changes the activation package of fcaddet"), or `claude-code/plugins.nix`, with another plugin's source, or `claude-code/plugin-guard.nix` and `claude-code.nix`'s planted `home.file`, or `claude-code.nix` with a `home.file` gated on `programs.claude-code.plugins ? plugin-guard` and a comment of `scripts/check-plugin-list.sh` (all three "… beyond plugin-guard (the same stand-in for plugin-guard on both sides)"; the earlier form kept the last), or no file ("changes no file"), or moved `scripts/check-repo-settings.sh` into `claude-code/plugin-guard/` ("changes scripts/check-repo-settings.sh, which is neither …"; TEMPORARILY without `--no-renames`, the block kept that commit and reverted the five others). A commit with the line, of the kind Task 5a, that added the same gated `home.file` before Task 5b's commits, where it lay dormant, was refused at that commit ("… beyond plugin-guard (the same stand-in …)"); the earlier form kept it. With the block TEMPORARILY comparing the configurations as they are for the kind plugin-guard, it refused the fix of plugin-guard ("changes the activation package of fcaddet"): the stand-in on both sides is what lets plugin-guard's commits through. A commit with the line that changed the line of `claude-code/plugins.nix` next to Task 9c's first change (`# The 14 from upstream, …`) made `git revert` stop on Task 9c with a conflict, the block's COULD NOT RUN "git revert stopped before the end"; with one unchanged line between (a change of the header's third line), the reverts went through. plugin-guard's lines in that file, its comment, `package` and its entry, are at least three unchanged lines from each of Task 9c's three changes, so Task 9c's revert goes through next to a fix that keeps to them, as it did next to the fix above; Task 5b asks that of its fixes. Measured again on 2026-12-18 in the planner's scratch, on a clone of dothome at `32a6acd`, with stand-in commits and no build or evaluation (the kept commit taken by its line alone): the lock commit; Task 9.1's three, in its order (`scripts/compare-plugins.sh`; the test; the code, which creates `claude-code/superpowers.nix`, deletes `claude-code/huggingface-skills.nix` and changes `claude-code/plugins.nix` as Task 9.1 does, its line 8 left as it is); a fix of Task 9.1's test script alone; Task 9.2's two (the test, then the check); a fix of Task 9.2's test script alone; Tasks 9a and 9b, with a fix of Task 9b's test script alone; Task 9c; and last a fix of plugin-guard with the line `Phase-2-undo: keep`, which changed line 9 of `claude-code/plugins.nix`, the first line of plugin-guard's comment, right after the copies' header. The selection found 11 commits, and their reverts went through without a conflict. After them, the lock, decision 8's check, the line-1 patch, its copies, `claude-code/huggingface-skills.nix` and the two tests were `32a6acd`'s again, `claude-code/superpowers.nix` was gone, `claude-code/plugins.nix` differed from `32a6acd`'s by the fix's line alone, and the commit of `scripts/compare-plugins.sh` stayed. In a variant whose selection left out `scripts/test-plugin-patch.sh` and `scripts/test-plugin-programs.sh`, `git revert` stopped with a conflict on Task 9.2's test commit, whose fix of its script alone was not reverted. In a variant where Task 9.1 also changed line 8 (`#   their #!/bin/bash files rewritten …`, the copies' header's last line), so that no unchanged line was left between its change and the fix's line 9, `git revert` stopped with a conflict on Task 9.1's code commit. So Task 9.1 leaves line 8 as it is, and a fix of plugin-guard keeps to plugin-guard's own lines, as Task 5b asks. Task 9.2's test commit changes `scripts/test-plugin-programs.nix` and `.sh`, which Task 5b's commits changed too: a later fix of plugin-guard there needs an unchanged line between it and Task 9.2's changes as well (the same mechanism, not measured). No `git` command of the block holds the word `commit` (B is checked as `${B}^0`), so that rule 10 allows it after the switch.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; P2=$M/reference/phase-2; FB=$M/builds/phase-2-local/commit; FR=$M/work/p2-undo-reverts
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
[ -z "$(git -C "$R" status --porcelain)" ] || { echo "COULD NOT RUN: the working tree is not clean; nothing is reverted"; git -C "$R" status --porcelain; exit 2; }
[ ! -e "$FR" ] || { echo "COULD NOT RUN: $FR exists: an undo was made already, and this plan has no redo; nothing is reverted"; exit 2; }
A=$(cat "$P2/start-commit" 2>/dev/null); [ -n "$A" ] || { echo "COULD NOT RUN: no record of the commit this plan started from in $P2/start-commit; nothing is reverted"; exit 2; }; echo "A: $A, the commit this plan started from (Task 0, step 2)"
if [ -e "$FB" ]; then B=$(cat "$FB"); why="the commit built in Task 10, recorded in $FB"; else B=$(git -C "$R" rev-parse claude-code-plugins); why="the branch's tip: no commit was built in Task 10"; fi
Bc=$(git -C "$R" rev-parse --verify --quiet "${B}^0") || { echo "COULD NOT RUN: B ('$B') is not a commit; nothing is reverted"; exit 2; }; B=$Bc
echo "B: $B, $why"
git -C "$R" merge-base --is-ancestor "$A" "$B" && git -C "$R" merge-base --is-ancestor "$B" claude-code-plugins || { echo "COULD NOT RUN: B is not on the branch after $A; nothing is reverted"; exit 2; }
mg=$(git -C "$R" rev-list --merges "$A..$B") || { echo "COULD NOT RUN: git rev-list failed; nothing is reverted"; exit 2; }
[ -z "$mg" ] || { echo "COULD NOT RUN: merge commits between $A and B, which one revert each cannot undo; nothing is reverted"; git -C "$R" log --oneline --merges "$A..$B"; exit 2; }
built=$(git -C "$R" log --format=%H "$A..$B" -- . ':(exclude)scripts' ':(exclude)docs') && tests=$(git -C "$R" log --format=%H "$A..$B" -- 'scripts/*.nix' scripts/test-security-guidance-patch.sh scripts/test-plugin-patch.sh scripts/test-plugin-programs.sh) && all=$(git -C "$R" rev-list --topo-order "$A..$B") || { echo "COULD NOT RUN: git could not list the commits between $A and B; nothing is reverted"; exit 2; }
tr=$(git -C "$R" log --format='%H %(trailers:key=Phase-2-undo,valueonly,separator=%x2C)' "$A..$B") || { echo "COULD NOT RUN: git could not read the trailers of the commits between $A and B; nothing is reverted"; exit 2; }
keep=$(printf '%s\n' "$tr" | awk '$2 == "keep" { print $1 }')
t5a=$'\n'"claude-code.nix"$'\n'"scripts/test-claude-code-assertions.nix"$'\n'"scripts/test-claude-code-assertions.sh"$'\n'
pg=$'\n'"claude-code.nix"$'\n'"claude-code/plugins.nix"$'\n'"claude-code/plugin-guard.nix"$'\n'"scripts/check-plugin-list.sh"$'\n'"scripts/test-plugin-guard.nix"$'\n'"scripts/test-plugin-guard.sh"$'\n'"scripts/test-plugin-programs.nix"$'\n'"scripts/test-plugin-programs.sh"$'\n'
same='hc: hc.activationPackage.drvPath'
standin='hc: (hc.extendModules { modules = [ { assertions = hc.pkgs.lib.mkForce [ ]; programs.claude-code.plugins = hc.pkgs.lib.mkForce (hc.config.programs.claude-code.plugins // { plugin-guard = hc.pkgs.emptyDirectory; }); } ]; }).activationPackage.drvPath'
while read -r K; do
  [ -n "$K" ] || continue
  KP=$(git -C "$R" rev-parse --verify --quiet "$K^") && files=$(git -C "$R" diff --no-renames --name-only "$KP" "$K") || { echo "COULD NOT RUN: git could not read $K or its parent; nothing is reverted"; exit 2; }
  [ -n "$files" ] || { echo "COULD NOT RUN: $K carries Phase-2-undo: keep but changes no file; nothing is reverted"; exit 2; }
  kind="Task 5a"; cmp=(same standin)
  while read -r f; do case $t5a in *$'\n'"$f"$'\n'*) ;; *) kind=plugin-guard; cmp=(standin) ;; esac; done <<<"$files"
  if [ "$kind" = plugin-guard ]; then
    while read -r f; do
      case $f in claude-code/plugin-guard/*) continue ;; esac
      case $pg in *$'\n'"$f"$'\n'*) ;; *) echo "COULD NOT RUN: $K carries Phase-2-undo: keep but changes $f, which is neither one of Task 5a's files nor one of plugin-guard's; nothing is reverted"; exit 2 ;; esac
    done <<<"$files"
  fi
  for c in fcaddet f_caddet; do
    for x in "${cmp[@]}"; do
      if [ "$x" = same ]; then ap=$same; but=""; else ap=$standin; but=" beyond plugin-guard (the same stand-in for plugin-guard on both sides)"; fi
      a=$(nix eval --raw "git+file://$R?rev=$KP#homeConfigurations.$c" --apply "$ap" </dev/null) && b=$(nix eval --raw "git+file://$R?rev=$K#homeConfigurations.$c" --apply "$ap" </dev/null) || { echo "COULD NOT RUN: cannot evaluate $c at $K or at its parent; nothing is reverted"; exit 2; }
      [ "$a" = "$b" ] || { echo "COULD NOT RUN: $K carries Phase-2-undo: keep but changes the activation package of $c$but; nothing is reverted"; exit 2; }
    done
  done
  echo "kept $K ($kind) $(git -C "$R" log -1 --format=%s "$K")"
done <<<"$keep"
sel=$'\n'"$built"$'\n'"$tests"$'\n'; kp=$'\n'"$keep"$'\n'; shas=()
while read -r C; do
  [ -n "$C" ] || continue
  case $kp in *$'\n'"$C"$'\n'*) continue ;; esac
  case $sel in *$'\n'"$C"$'\n'*) shas+=("$C"); echo "found $C $(git -C "$R" log -1 --format=%s "$C")" ;; esac
done <<<"$all"
[ "${#shas[@]}" -gt 0 ] || { echo "COULD NOT RUN: no commit between $A and B changes what is built; nothing is reverted"; exit 2; }
echo "found, newest first: ${#shas[@]} commit(s) between $A and B that change what is built"
git -C "$R" log --format='after B, not reverted: %h %s' "$B..claude-code-plugins"
H0=$(git -C "$R" rev-parse HEAD) || { echo "COULD NOT RUN: git rev-parse HEAD failed; nothing is reverted"; exit 2; }; echo "H0: $H0, the branch before the reverts"
if ! GIT_EDITOR='git interpret-trailers --in-place --trailer "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" --trailer "Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"' git -C "$R" revert --edit "${shas[@]}" </dev/null; then
  RH=$(git -C "$R" rev-parse -q --verify REVERT_HEAD) && echo "git stopped at: $(git -C "$R" log -1 --format='%h %s' "$RH")"
  git -C "$R" log --format='reverted already: %h %s' "$H0..HEAD"; git -C "$R" status --short
  echo "COULD NOT RUN: git revert stopped before the end; the sequence stays open: the user decides between git -C $R revert --continue, once the conflict is resolved and with this block's GIT_EDITOR, and git -C $R revert --abort, which goes back to $H0"; exit 2
fi
git -C "$R" rev-list "$H0..HEAD" > "$FR" || { echo "COULD NOT RUN: the reverts are made, but their list could not be written to $FR"; exit 2; }; echo "the reverts, newest first, recorded in $FR"
git -C "$R" log --format='%h %s%n%(trailers:only,unfold)' "$H0..HEAD"; git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. "on the branch claude-code-plugins", "A: <sha>, the commit this plan started from (Task 0, step 2)", then "B: <sha>, the commit built in Task 10, recorded in …/builds/phase-2-local/commit", or, before Task 10, "B: <sha>, the branch's tip: no commit was built in Task 10".
2. Lines "kept <sha> (<kind>) <subject>", newest first: "(plugin-guard) claude-code: plugin-guard, dothome's own plugin, warns about plugins outside decision 8's check" and "(plugin-guard) scripts: the test of plugin-guard, before plugin-guard" (Task 5b's commits), then "(Task 5a) claude-code.nix: assertions, nothing through programs.claude-code outside decision 8's check" and "(Task 5a) scripts: the test of claude-code.nix's assertions, before the assertions" (Task 5a's), with any fix after their reviews among them, and any later fix of plugin-guard before them. Then lines "found <sha> <subject>", newest first, before any revert: the other commits from A to B that change a file outside `scripts/` and `docs/`, or a `scripts/*.nix` test set, or one of the three test scripts above, with "flake.lock: superpowers, claude-plugins-official and huggingface-skills to their upstream heads" the last (Task 9's commit, the oldest) and, among them, "claude-code/plugins.nix: security-guidance as the patched derivation (design decision 12)" (Task 9c), which is not always the first: a later commit that changes what is built, a fix after a review for example, comes before it. Tasks 9.1's and 9.2's commits that change what is built, their test commits included, are among them, between the lock commit and Task 9b's; Task 9.1's commit of `scripts/compare-plugins.sh` is not. Then "found, newest first: <n> commit(s) between <A> and B that change what is built", and a line "after B, not reverted: <sha> <subject>" for each commit of the branch after B, if there is one.
3. "H0: <sha>, the branch before the reverts", then, for each commit found, newest first, git's lines: `[claude-code-plugins <sha>] Revert "<subject>"` and the change's summary (no `mode change`; a commit that created files shows `delete mode` lines for them); then "the reverts, newest first, recorded in …/work/p2-undo-reverts".
4. The reverts, newest first (the revert of the lock commit on top), each followed by its two closing lines; then nothing between the porcelain command and `porcelain-end`.

A COULD NOT RUN stops the undo and goes to the user (rule 3), with what `git -C "$R" status` shows: an undo made already (`$M/work/p2-undo-reverts` exists), no record of the commit this plan started from, a B that is not a commit on the branch after it, a merge commit between them, a commit with the line `Phase-2-undo: keep` that changes no file, or a file of neither kind, or an activation package beyond its kind, or an empty list (nothing is reverted then), git stopping before the end of the list, or a list of the reverts that could not be written. When git stops, on a conflict for example (a kept commit after Task 9c that changed a line of `claude-code/plugins.nix` next to one of Task 9c's changes would make one), the block names the commit git could not revert ("git stopped at: …"), the reverts already committed ("reverted already: …") and the files git left half reverted, and it leaves the sequence open. The user decides between `git -C "$R" revert --abort`, which takes the branch back to H0 and drops the reverts already made, and going on: once the conflict is resolved and its files are staged (`git add` or `git rm`), the block below runs `git revert --continue` with the block's `GIT_EDITOR` and no input, as the reverts ran. With the session's `GIT_EDITOR`, `true`, the commit resolved and the ones after it would lack rule 6's two lines (both measured in scratch, 2026-12-15).
```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
if GIT_EDITOR='git interpret-trailers --in-place --trailer "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" --trailer "Claude-Session: https://claude.ai/code/session_01DKA2vAbrMbdjYommaNycc5"' git -C "$R" revert --continue </dev/null; then echo "the sequence is ended"; else echo "COULD NOT RUN: git revert --continue stopped; the sequence stays open"; git -C "$R" status --short; exit 2; fi
```
Expected: git's lines `[claude-code-plugins <sha>] Revert "<subject>"` and the change's summary for each commit left, the one resolved first, then "the sequence is ended". "COULD NOT RUN: git revert --continue stopped" means that git stopped again, at a later commit, or that no revert is in progress: the same decision, with the user. Once the sequence is ended, the session writes `git -C "$R" rev-list <H0>..HEAD` to `$M/work/p2-undo-reverts`, `<H0>` being the sha of the block's line "H0: …": the record "Check the merge" reads. Measured in scratch on 2026-12-15, under zsh and bash, on a simulated phase 2: the reverts stopped on a planted conflict after 1 of 3, and this block ended the sequence, all 3 reverts with the two lines; "Check the merge" then found the 3 recorded reverts at the branch's tip.

**The reverts' merge into master, and their push (stages 2 to 5).** Task 11's checks compare master (step 2) and the remote (step 4) with the commit built in Task 10; after a revert, master's tip is the last revert, so an undo uses the steps below instead, which compare both with the branch's tip.

**Ask for the merge.** Show `git -C "$R" log --oneline master..claude-code-plugins`, then ask: "The reverts are on the branch `claude-code-plugins`, up to `<the branch's tip>`, the last revert. Please merge it into master: the session never merges into master itself (rule 6). For example: `git -C /home/francois/Devel/nix/dothome fetch . claude-code-plugins:master`, which moves master to the branch's tip without switching your checkout, and refuses anything that is not a fast-forward. Tell me when it is done." Wait for the user.

**Check the merge.** The reverts are the commits recorded in `$M/work/p2-undo-reverts` by the block above (or by the session after a `--continue`); the block checks that they are the branch's last commits, as many as the record holds.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; FR=$M/work/p2-undo-reverts
tip=$(git -C "$R" rev-parse claude-code-plugins); main=$(git -C "$R" rev-parse master)
echo "branch $tip"; echo "master $main"
[ -s "$FR" ] || { echo "COULD NOT RUN: no list of the reverts in $FR (missing or empty)"; exit 2; }
n=$(wc -l < "$FR"); last=$(git -C "$R" rev-list -n "$n" claude-code-plugins) || { echo "COULD NOT RUN: git rev-list failed"; exit 2; }
if [ "$last" = "$(cat "$FR")" ]; then echo "the branch's last $n commits are the reverts recorded in $FR"; else echo "DIFFERENT: the branch's last $n commits are not the reverts recorded in $FR"; fi
git -C "$R" log --oneline -n "$n" claude-code-plugins
if [ "$main" = "$tip" ]; then echo "master's tip is the branch's tip"; else echo "DIFFERENT: master's tip is not the branch's tip"; fi
git -C "$R" log --oneline origin/master..master
```
Expected:
1. The two shas are the same; then "the branch's last <n> commits are the reverts recorded in …/work/p2-undo-reverts", <n> being the count of the reverts block's line "found, newest first: <n> commit(s) …", and those commits, newest first, the reverts (`Revert "…"`). "DIFFERENT: the branch's last <n> commits are not the reverts recorded" means a commit after the reverts or reverts other than the recorded ones, and COULD NOT RUN means no record: both stop the undo (below).
2. "master's tip is the branch's tip".
3. The commits the push would publish, newest first, up to the last revert.

Anything else stops the undo and goes to the user (rule 3): a master tip that is not the branch's tip (a merge commit, or other commits on master) would publish a commit this check did not see.

**Ask about the push** (stages 3 to 5; stage 2 ends before it): "Push dothome's master to GitHub (origin)? It publishes the commits listed above, up to `<the branch's tip>`, the last revert." Push only on a yes.

**Push, and check that the remote holds the last revert.**
```bash
R=/home/francois/Devel/nix/dothome
tip=$(git -C "$R" rev-parse claude-code-plugins)
git -C "$R" push origin master
remote=$(git -C "$R" ls-remote origin refs/heads/master | cut -f1)
echo "remote $remote"; echo "branch $tip"; [ "$remote" = "$tip" ] && echo "SAME" || echo "DIFFERENT"
```
Expected: SAME. DIFFERENT stops the undo and goes to the user.

Phase 3 (serena) is planned separately (spec step 3, at `4056866`). It starts by extending decision 8's check to handle its known limits, since serena is added beyond the 15, the 14 from upstream and plugin-guard (phase 1, Task 7b; the user's decision of 2026-12-15; spec step 3 item 2). Its plan proposes how serena meets Task 5a's assertions, which refuse any entry of `mcpServers` (decision 13): the assertion lifted for serena alone, or serena brought in another way; the user decides. Whatever it declares for serena, it also adds to plugin-guard's names, in `claude-code/plugins.nix`, or plugin-guard warns about it at every session start ("Spec conflicts").
