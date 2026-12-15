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

**Goal:** The three plugin inputs, `superpowers`, `claude-plugins-official` and `huggingface-skills`, move to their upstream heads, and Claude Code stays at `1d5632bc` (2.1.337). What changes is read and reported to the user before anything is built, with the time security-guidance's prompt hook takes and the plugins' new or changed texts that contradict the user's `CLAUDE.md`. security-guidance becomes a patched derivation (design decision 12): no end-of-turn review, the SDK from Nix, and findings reported to the user, never fixed without the user's say. At the end, a new session shows every skill, command and agent of the 14 plugins under its name, and one commit review, started by the user, shows the patched plugin at work.

**Architecture:**
- In dothome, `flake.lock` changes, by one `nix flake update` of the three inputs, and `claude-code.nix` changes once: security-guidance becomes a derivation, `claude-code/security-guidance.nix`, a copy of the upstream folder patched by `claude-code/security-guidance-patch.py` (design decision 12). Like the 13 other plugins since phase 1's Task 7b, it goes through decision 8's check, and three plugins are copies whose listed files get line 1 `#!/usr/bin/env bash` (spec fact 17). Task 7 reads line 1 of those 13 files, and runs that check, on the new revisions. A break fails the build by design (spec step 2 item 2), so Task 8 asks the user about each one, and Task 9 then waits until this plan is revised for the user's decisions.
- The plugin folders before and after are fetched by revision with `builtins.fetchTree`, and their NAR hash is checked against the lock. They are listed in "map" files, one `NAME FOLDER` line per plugin. Every reading and comparison works from a map. None uses the marketplace cache, which phase 1 uninstalled.
- There are three new check scripts and three extensions of phase 1 scripts for the update. security-guidance adds a timing script, two check scripts with two helpers, and the derivation's test. Each check has three outcomes, and each is run red, or against a planted defect, before anything relies on it.
- `/etc/nixos/flake.lock` gets `nix flake update home-fcaddet` after a backup, in one pkexec prompt. The user switches.
- Model calls: the session that runs this plan calls the model through its own subagents, the three readers of Task 7, step 9 (the user's choice) and rule 12's reviewers after each task. No other model session is started, except three: the new session before the update, in Task 5, step 3 (one short request: "Reply with the single word OK."); the first new session after the switch, in Task 14, step 3 (two short requests: it writes one file in a scratch folder, then answers); and the session the user starts in Task 14, step 5, after being asked, which runs the one paid commit review.

**Tech stack:**
- Nix 2.36: `builtins.fetchTree` (through `nix eval --impure`), `nix flake update`, and `runCommand` for the security-guidance derivation.
- `git ls-remote` against GitHub, with every credential prompt switched off.
- bash scripts, with jq from the locked nixpkgs, as in phase 1; two Python helpers.
- Python 3.14.10 with `claude-agent-sdk` 0.2.180, from home-manager's nixpkgs (`c555305`), for security-guidance's hooks.
- `unshare -rn`, which keeps the hook checks off the network.
- Claude Code CLI 2.1.337 (`claude plugin list|details`; `claude -p` for the new session before the update, and with `--allowedTools Write` and `--debug-file` for the first session after the switch; `--debug-file` and `--session-id` for the commit review), and the heavy-job lock wrapper.

Spec: `docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md` at `d1ff7ba`, section "Step 2: the latest plugin versions", with facts 15 to 17, decisions 8 and 12, and step 2 item 2's report of the texts that contradict the user's `CLAUDE.md`. `bc30d5f` holds the amendment the user approved on 2026-12-14: in step 2 item 2, which rules the texts are compared with, what is read whole and who reads; in step 2 item 5, the debug log entries where the commit review's metrics are read. `d1ff7ba` records the amendment the user approved on 2026-12-15 (`c455c09`): decision 8 covers every declared plugin (fact 17), and step 2 item 2's report also says whether the 13 files of fact 17 still start with `#!/bin/bash`, and lists every file or command of the new revisions that breaks decision 8 ("The build fails on either, by design; the report lists them, and the user decides"). The amendment approved between the two (`8cb21bf`) changed nothing in step 2.
Phase 1 plan: `docs/superpowers/plans/2026-12-13-claude-code-plugins.md`, with the edits of "Phase 1 revision 34" and its addendum, of "Phase 1 revision 35" and its addendum, of "Phase 1 revision 36", of "Phase 1 revision 37" and its addendum, of "Phase 1 revision 38", of "Phase 1 revision 39", of "Phase 1 revision 40", of "Phase 1 revision 41" and its addendum, of "Phase 1 revision 42", of "Phase 1 revision 43", of "Phase 1 revision 44", of "Phase 1 revision 45", and of "Phase 1 revision 46" (2026-12-15). Its Task 7b gives what this plan runs again on the new revisions: the line-1 patch of the 13 files of spec fact 17, with its test `scripts/test-plugin-patch.sh`; decision 8's check, `claude-code/check-plugin-programs.sh NAME DIR`, with its test `scripts/test-plugin-programs.sh`; and the rule of `compare-plugins.sh` that a patched file keeps its upstream executable bit. Its Task 9 gives `$M/reference/patched-files.txt`, the 13 files as `NAME RELPATH` lines, and `scripts/test-plugin-script.sh`. The check has two kinds of finding lines: a break of decision 8, and a case it does not read, worded `not handled by this check yet` and "not a defect of the plugin" (phase 1, Task 7b; the user's decision of 2026-12-15).
Suggested location for this plan: `docs/superpowers/plans/2026-12-13-claude-code-plugins-phase-2.md`.

---

## How the spec's items map to tasks

| Spec "Step 2" item | Tasks |
|---|---|
| Preflight, and the check scripts the items need | 0 to 5 |
| 1. Update the three inputs; release tags | 6 |
| 2. Read and report before building, security-guidance included | 7 |
| 2. The texts that contradict the user's `CLAUDE.md` | 2 (`plugin-tree.sh texts`, `search` and `read-report`), 7 (steps 8 to 10), 8 |
| 2. The prompt hook's time, on copies of the largest repositories | 7a |
| 2. The report, and the user's choice for the prompt hook | 8 (GATE) |
| 3. security-guidance as a derivation | 9a, 9b, 9c |
| 4. The same build checks | 9, 10 |
| 4. Push, after asking | 11 (GATE) |
| 4. `nix flake update home-fcaddet` | 12 (GATE) |
| 4. The user's switch | 13 (GATE) |
| 4. A new session shows the skills under their names | 14, steps 1 to 3 |
| 5. security-guidance checks before the switch | 9a (red runs), 9b, 10 |
| 5. security-guidance checks after the switch: the first new session, which edits a file (step 3), and the one commit review | 14, steps 3 to 7 (step 5 is a GATE) |

**Order note (not a reorder of the spec):**
- The work is on the branch `claude-code-plugins`, as in phase 1, whose work the user merged into master before phase 1's push. Task 0 brings the branch level with master; Task 11 asks the user to merge it into master again, before this phase's push (rule 6).
- The check scripts are written, controlled and committed in Tasks 1 to 5, before the lock changes, so each one runs red, or against a planted defect, first.
- Task 6 changes the lock, but Task 9 commits it, after the user's choice at Task 8. Until then, `git checkout -- flake.lock` undoes it.
- Task 7a commits its timing script while the lock is still uncommitted; it stages that script's path only.
- Tasks 9a to 9c come after the lock commit, because the derivation patches the locked upstream folder. Task 9a writes the security-guidance checks and runs them red on the upstream folder; Task 9b writes the derivation, test first; Task 9c puts it into `claude-code.nix`. No system or home-manager configuration is built before Task 10.
- The timing copies are deleted at Task 8, step 2, whatever the user chooses.
- Task headers and log labels written before the spec's amendment say "spec item 3" and "item 3:" for what the amended spec numbers item 4. They stay as they are. New labels start with "item 3 (security-guidance):" for the derivation, and with "item 5:" for its checks.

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
11. **Claude Code 2.1.337, read in the program (not run):**
   - `--debug-file FILE` writes the debug log to FILE, one entry per line, `<time> [<LEVEL>] <message>` (the file writer, at byte 347769413 of `bin/.claude-unwrapped`). A message that spans several lines is stored as one JSON string: `JSON.stringify`, then a few invisible characters escaped as `\uXXXX` (byte 347679466). A reader decodes it before it looks for anything else.
   - Each command hook's result is logged when the hook ends, whether it ran in the foreground, in the background, or in the background with a wake-up (`asyncRewake`), as the message "Hook <name> (<event>) <outcome>:" (byte 358807694). When the outcome is "error" and the exit code is known, " status code N" follows the colon. When there is output, a newline and the output follow: the hook's stdout alone when the outcome is "success" and stderr is empty; otherwise a "stdout:" part and a "stderr:" part, each label on its own line, each part only when not empty. The level is ERROR for the outcome "error", DEBUG otherwise. Nothing is logged for a success with no output, and an output over 4,000,000 characters is replaced by "output not logged: it has N characters".
   - So the commit review that finds something, which writes its metrics to stdout and its findings to stderr and exits 2 (`security_reminder_hook.py` lines 2681-2690), is logged as "Hook <name> (PostToolUse) error: status code 2" at level ERROR, with its metrics in the "stdout:" part. The Edit hook's pattern warning (exit 0, empty stderr) has the success form, at level DEBUG. `ensure_agent_sdk.py` prints two stdout lines, `{"async": true, "asyncTimeout": 180000}` and then its metrics. The lines "Hooks: Parsed initial response" and "Hooks: Found sync response" are not read: a hook with a wake-up never reaches the second (spec step 2 item 5).
   - `CLAUDE_CODE_DEBUG_LOG_LEVEL` sets the lowest level written (verbose, debug, info, warn, error; "debug" when unset, byte 347767635); set above "debug", it drops the success-form entries. `--debug=<filter>` writes only the messages its filter names. Each session whose debug file is read runs without that variable and without `--debug=`: phase 1's probe unsets every `CLAUDE_CODE_*` variable (Task 14, step 3), and the command of Task 14, step 5 unsets it.
   - Each message first goes through a redaction step; when that step throws, the whole message is written as "[hidden for privacy]" (byte 347713768). `lib/hook-metrics.py` reports such an entry as a row of its own, and a check that does not find its metrics then says COULD NOT RUN, never "no metrics".
   - The writer can leave lines out, and it rotates some files (read on 2026-12-14). When its writes fall over 10 s behind with over 1 MiB waiting, it counts the lines it does not write, and before the next line it writes, it writes the note "<time> [WARN] debug messages not logged: N since the line above, because writes to this log were over 10 s behind, with over 1 MiB waiting" (byte 347775601). At exit, the lines still queued are dropped with no note when an append is stuck, or when the exit drain is off, which the log says at its start: "Sync exit drain off for this process: debug lines still queued at exit are dropped, so this log may end short" (byte 347779060). A debug file that is not a `.txt` file directly in `~/.claude/debug` is rotated: once it passes 10,485,760 bytes, FILE.txt is renamed FILE.1.txt and a new FILE.txt is started (`maybeRotate`, byte 347771140; a second rotation replaces FILE.1.txt). `lib/hook-metrics.py` reports the two notes as rows of their own (`dropped`, `drain-off`), and both checks name a `debug.1.txt` next to the debug file; a check that then does not find its metrics says COULD NOT RUN, never "no metrics". A stuck append at exit leaves nothing the checks can see.
   - At the end of a print run, Claude Code waits at most about 30 s (`zYi=30000`, byte 365306642) for pending PostToolUse hook results and wake-up hooks. A hook that put itself in the background by its first output line, as `ensure_agent_sdk.py` does, is not among them (it is left running, `atExit: "leave"`), so its entry is written only if it ends before the session does.
   - Not traced: a limit the logger may apply before writing (`emitWithin`, whose definition is not in the program's text), and whether the redaction function the file writer calls is the one read at byte 347713768 (the program reuses short names).
   - `--session-id UUID` names the session; its transcript is then `<UUID>.jsonl`, in a folder under `~/.claude/projects/`.
12. **The SDK:** home-manager's `pkgs` (nixpkgs `c555305`) gives `python3` 3.14.10 with `claude-agent-sdk` 0.2.180, `/nix/store/lbsgzb9jk398gx40q2aibvw9j4ihbjbl-python3.14-claude-agent-sdk-0.2.180`, which is in cache.nixos.org. Upstream's latest tag is v0.2.192.
13. **For the launcher:**
   - In a `python3.withPackages` environment, a `PYTHONPATH` entry comes before the environment's own packages, so a planted module wins. Task 9a's positive control shows it again.
   - In bash, `"${!PYTHON@}"` gives the names of the set variables that start with `PYTHON`, and nothing when there is none.
   - `runCommand` runs no fixup, so the launcher keeps its `#!/usr/bin/env bash` line; the hooks run it through `bash` anyway. `passthru` works on a `runCommand`.
   - home-manager's `programs.claude-code.plugins` takes a package or a path for each name (`modules/programs/claude-code/options.nix` line 201), so the derivation and its `passthru` reach the configuration as they are.
14. **The disk and the repositories (read on 2026-12-13):**
   - 1.1 TB is free on the volume of `/home`.
   - The work trees with the most tracked files were `Devel/nixpkgs` (51026), `Devel/nix/nixpkgs` (49232, the same origin) and `Devel/mcus/alif-sdk/zephyr` (43191, no origin). `Devel/llms/rocm-libraries` holds 7.2 GB of tracked files.
   - The global git configuration sets none of `core.fsmonitor`, `core.untrackedCache`, `feature.manyFiles`, `core.splitIndex`, `index.version` and `index.threads`, so a copy behaves as its source. It sets the git-lfs filters, but git-lfs is not installed.

## Findings for the user (reported at Task 8)

1. **security-guidance now reviews code with a model, and upstream would install the SDK with pip. The patched copy of decision 12 keeps the commit and push review, installs nothing, and has Claude report findings instead of fixing them.**
   - **Its checks.** Upstream has four: pattern warnings when Claude edits a file (as before); a model review of the diff when Claude ends a turn (the Stop hook); an agent review after each `git commit`, `git push` or `gt` that Claude runs; and a local search of committed lines for live keys. The patched copy turns off only the end-of-turn review (`ENABLE_STOP_REVIEW=0`), as the user chose.
   - **Their cost.** The model reviews run on the newest Opus model by default (README line 11), and they "cost tokens (or subscription usage) on top of your own session" (README line 166). Commits and pushes get at most 20 reviews each, per session, per hour (README line 89). Every session gets them, agents' sessions included: each agent that commits or pushes starts a review. The old version made no model call at all: it held only `hooks.json` and `security_reminder_hook.py`.
   - **Its log and usage numbers.** It writes a debug log, `log.txt`, in the state folder (`~/.claude/security/` here), whatever the data folder (README line 147). Its hooks put usage numbers in their output, which Claude Code may add to its telemetry (README line 153). On 2026-12-13 none of `DISABLE_TELEMETRY`, `DO_NOT_TRACK` and `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` was set; Task 7, step 6 reads them again.
   - **The install.** Upstream, every hook starts through `hooks/sg-python.sh`, which picks the first of `python3.13` down to `python3.10`, then `python3`: here the user's `python3` (3.14.10), which lacks `claude_agent_sdk`. The SessionStart hook (`ensure_agent_sdk.py`) and every PostToolUse hook would then create a virtualenv and install the SDK into it with pip, in the plugin's data folder or in the state folder. The patched copy runs every hook under a Nix Python that has `claude-agent-sdk` 0.2.180 (upstream's latest is 0.2.192), so `ensure_agent_sdk.py` reports outcome 0 (`NOOP_SYSTEM`) and installs nothing. Task 10 checks this on the built plugin, and Task 14 after the switch.
   - **The prompt hook.** At each prompt, the UserPromptSubmit hook takes a git snapshot of the repository. Upstream marks it `"holdsTools": true` so that the prompt need not wait for it, but Claude Code 2.1.337 honours the mark only for the official marketplace's copy (spec fact 15). In the copy home-manager links, each prompt waits for it. Task 7a measures the wait; the user then chooses to keep the hook, drop it, or give it a time limit.
   - **Findings are reported, not fixed.** The commit and push review wakes Claude with its findings, and Claude Code treats hook output as feedback from the user. Upstream's fixed texts tell Claude to address them. The patched copy replaces them with decision 12's text: report each finding to the user (its file, line, claim, and Claude's reading of it), change no code and no commit unless the user asks, then go on. The per-finding suggestions ("Suggested fix", the live-key fix texts) stay, as suggestions to report. Task 7, step 6 lists every line of the hooks that carries such a text; a text outside the known list goes to the user before the choice of Task 8.
   - **The reviewer's Claude Code.** The commit reviewer runs the `claude` that `SG_AGENTIC_CLI_PATH` names before any other (`llm.py` lines 1012-1036). The patched copy sets it to the Claude Code home-manager installs (2.1.337).
   - **Its switches.** The README's switch table (lines 83-88) leaves out `ENABLE_SECURITY_REMINDER=0`, which turns the whole plugin off (fact 10).
2. **At the new revisions, decision 8 breaks, so they would not build** (fact 5; spec step 2 item 2). huggingface-skills' patched file is gone, and superpowers has a `#!/bin/sh` line (a break), and a changed `run-hook.cmd` and two hook keys the check does not know (cases not handled, which fail the build too). ralph-loop's 2 and plugin-dev's 10 patched files still start with `#!/bin/bash`, and the patch still applies to them. Task 7, step 5 reads this again on the revisions Task 6 locks; the report lists every break and every case not handled, the user decides about each one, and Task 9 waits until this plan is revised for those decisions (Task 8).

## Spec conflicts

None. The possible conflict of the earlier revision (upstream security-guidance installs the SDK with pip, against the user's rule) is settled by decision 12: the SDK comes from Nix, and Tasks 9b, 10 and 14 check that nothing is installed.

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
- the inner reviewer's transcripts are kept (`SECURITY_GUIDANCE_PERSIST_SESSIONS=1`), to record whether it loads the 14 plugins;
- after the switch, this plan makes no commit or push of its own (rule 10);
- the first new session after the switch writes its file with `probe-session-skills.sh --write`, and `check-security-guidance.sh first-session` checks that security-guidance's SessionStart hook ran to its end with nothing to install, that its PostToolUse hook ran for the Write, and that it spawned no install (Task 14, step 3);
- the contradiction report's word search also runs on the files read whole, as a second method after the reading; a script checks that every listed text has a verdict, that every line the search finds is in an entry or has a stated reason, and that the spec's three examples are in the report, which the readers' brief does not name (Task 7, steps 8 to 10);
- the 13 line-1 checks and decision 8's check on the new revisions do not stop the work at Task 7, step 5 (an exception to rule 3): their outcomes are findings of the report, as spec step 2 item 2 asks, and Task 8 asks the user about each break before anything is built;
- Task 7, step 7's red comparison runs without `--patched`, so that its outcome does not hang on the patched files' state at the new revisions;
- decision 8's check also runs alone on each built plugin link (Task 10, step 2), as phase 1 does (its Task 10, step 3b);
- after the switch, plugin-dev's `parse-frontmatter.sh` and ralph-loop's `setup-ralph-loop.sh --help` are run by their linked paths, as phase 1 does (spec step 1's checks after the switch), with the new revision's upstream files as positive controls (Task 14, step 1).

A reading, for the reviewers: the spec's "a first new session that edits a file, so that the SessionStart and the PostToolUse install paths both run" is the session of Task 14, step 3. It writes one file in a scratch folder with the Write tool (`probe-session-skills.sh --write`), so security-guidance's SessionStart hook and its PostToolUse hook for that Write both run in it, and `check-security-guidance.sh first-session` checks that both ran. The item is met whatever the user answers about the commit review of step 5. The `installs` check runs before that session and after it, and again after the session of step 5 if the user runs it.

## Choices

1. **Plugin folders come by revision from `builtins.fetchTree`.**
   - Not from the marketplace cache: phase 1 uninstalled it.
   - Not from the built generation: that is what is being checked.
   - `upstream.sh trees` writes a map, and the map is the reference for every later reading and comparison.
2. **Component names are read from the files** (`plugin-tree.sh`), the way Claude Code finds them in a folder whose manifest sets no component paths. The reader refuses a manifest that does set them. A new session (Task 14) then checks the names against what Claude Code itself shows.
3. **`compare-plugins.sh` gains `mapped`.** This is the reference mode that choice 5 of the phase 1 plan foresaw. Each linked plugin is compared with its folder in the map, and the 13 files of phase 1's `patched-files.txt` (spec fact 17) are compared as patched, each with the map folder's own copy as its upstream file, executable bit included (phase 1, Task 7b).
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

## File structure (dothome)

| File | Role |
|---|---|
| `scripts/upstream.sh` | Create. The inputs' upstream heads and tags (git ls-remote); their plugin folders at the locked revisions (fetchTree, NAR hash checked), written as a map. |
| `scripts/plugin-tree.sh` | Create. A plugin folder's components; what changed between two maps; the names a session should show; whether cited `PLUGIN:NAME`s exist; the texts (skills with their other files, agent prompts, commands) new or changed between two maps, and how each is read; the word search over listed texts; whether the contradiction report covers a list of texts and every line the search finds in them. |
| `scripts/check-plugin-sources.sh` | Create. Layout (self-contained, named as configured, marketplace entry); minimum Claude Code version; the first line of a file; the commands that decision 8's check cannot see into, listed for the user (its known limits). |
| `scripts/lib/common.sh` | Modify: add `read_map`. |
| `scripts/compare-plugins.sh` | Modify: add `mapped`. |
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
| `claude-code.nix` | Modify (Task 9c): security-guidance becomes the derivation. |
| `flake.lock` | Modify: the three inputs move. |

Unchanged: `flake.nix`; phase 1's line-1 patch (`claude-code/ralph-loop.nix` and the Nix files of its Task 7b); decision 8's check (`claude-code/check-plugin-programs.sh` and the Nix file that runs it); and every other phase 1 script. A break of decision 8, or a case its check does not handle yet, at the new revisions (Task 7, step 5) may change some of them after the user's decision; this plan is then revised first (Task 8).

Outside dothome, in Task 12 only: `/etc/nixos/flake.lock`, backed up as `flake.lock.bak-claude2`.

Records, in `$M/reference/phase-2/`. No script overwrites one: each refuses an output that exists.
- `dothome-flake.lock.before` and `etc-flake.lock.before`;
- `heads.txt`;
- `trees-old.map`, `trees-new.map` and `trees-built.map`;
- `session-names-old.txt`, `session-names-new.txt` and `plan-headers.txt`;
- `probe-before-update.jsonl` and `probe-after-switch.jsonl`;
- `details-skills-dir/`;
- `texts-changed.txt` and `texts-hooks.txt`; the readers' lists `reader-superpowers.txt`, `reader-huggingface-skills.txt` and `reader-others.txt`; their section files `sections-superpowers.md`, `sections-huggingface-skills.md` and `sections-others.md`; and `contradiction-report.md`;
- `repo-census.txt`, `prompt-hook-copies.txt` and `prompt-hook-timing/`;
- `prompt-hook-choice.txt`;
- `first-session/`: the start mark, the debug log and the plugin's log of the first session after the switch (Task 14, step 3);
- `paid-review/`: the commit review's scratch repository and its evidence.

Builds go to `$M/builds/phase-2-local` and `$M/builds/phase-2-system`; the log is `$M/phase-2.log`; plants and other throwaway files go in `$M/work/p2-*`. Among them: the hook Python's link `p2-hook-python`, the timing copies `p2-timing/` (deleted at Task 8), and the one-off scripts `p2-time-all.sh`, `p2-make-review-repo.sh`, `p2-review-fixture.sh` and `p2-mutate-sg.sh`.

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
     Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2
     ```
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
   - The reviewer gets the task's text in this plan, the task's block of `$L`, and the task's commits (`git show` of each), or "no commit". It checks that each step was done as written and that each outcome is the one this plan expects, and it reviews the code of each commit. A task with two commits is reviewed after each one, each review on the steps that led to its commit (Task 9b, steps 4a and 10). From Task 13 on, the reviewer's brief carries rule 10's first bullet.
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
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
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
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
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
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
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
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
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
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected: no `mode change` line, then the commit line, then nothing between the porcelain command and `porcelain-end`.

- [ ] **Step 5: Review (rule 12), report to the user, and go on to Task 6**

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
   4. The checksum of `CLAUDE.md`, then `1002` (2026-12-14). Point 4 compares the readers' checksums with this one.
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
   4. Six lines, each file's "## Reader: …" and "CLAUDE.md read: sha256 …, 1002 lines.", then the checksum: the same in all four places, and the same as point 1's.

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
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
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
mkdir "$M/work/p2-timing"
if [ -e "$K" ]; then echo "STOP: $K exists"; else awk '$3 == "-" || !seen[$3]++' "$P2/repo-census.txt" | head -n 3 | awk '{ print NR, $4 }' > "$K"; fi
cat "$K"
"$R/scripts/run-check.sh" "$L" "item 2: copy 1, for timing" -- "$T" copy "$(awk '$1 == 1 { print $2 }' "$K")" "$M/work/p2-timing/1"
"$R/scripts/run-check.sh" "$L" "item 2: copy 2, for timing" -- "$T" copy "$(awk '$1 == 2 { print $2 }' "$K")" "$M/work/p2-timing/2"
"$R/scripts/run-check.sh" "$L" "item 2: copy 3, for timing" -- "$T" copy "$(awk '$1 == 3 { print $2 }' "$K")" "$M/work/p2-timing/3"
du -sh "$M/work/p2-timing/1" "$M/work/p2-timing/2" "$M/work/p2-timing/3"
```
Expected: the three `N FOLDER` lines; three PASS lines "…: a clone of … at <sha>, N modified file(s) copied in, M deleted file(s) removed"; the three sizes.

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
6. The prompt hook's time (Task 7a), copy by copy: the repository and its tracked files; then the wall times and the hook's own figures as minimum, median and maximum, for copy 1 before and after the refresh, and for copies 2 and 3 after it.
   - Say that the file cache was warm: the copies had just been written, and nothing dropped the cache (that needs root).
   - Say that the hook ran as upstream wrote it, under the user's `python3`; the patched launcher skips the interpreter search.
   - Then what each choice means:
     - **keep:** each prompt waits for the hook, about the time measured.
     - **drop:** the prompt does not wait. The hook takes no baseline, so a Write is warned about every pattern its new content holds, also those the file held before the turn (`security_reminder_hook.py` lines 4029-4043). With the end-of-turn review off, nothing else reads the baseline.
     - **a time limit of N seconds:** Claude Code stops the hook after N seconds. In a turn where it was stopped, the Write filter has no baseline of that turn.
7. The contradiction report (Task 7, steps 8 to 10), from its summary: each contradiction, with the plugin's text and the rule, both quoted with their line numbers; then the "possible" ones; then the files read with none found, counted per plugin. The user's `CLAUDE.md` takes precedence over a plugin's text; for each contradiction, the user decides whether a rule or the plugin's text needs changing, or neither.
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

### Task 9: Commit the lock; evaluation, the patch test and decision 8's check test (spec item 3)

Only after the user's choice at Task 8 is recorded in `$P2/prompt-hook-choice.txt`, and only if Task 7, step 5 found line 1 `#!/bin/bash` in each of the 13 files and decision 8's check passing on the 14 new folders. Otherwise, only once this plan is revised for the user's decisions on those findings (Task 8).

**Files:**
- Modify: `flake.lock` (commit)

- [ ] **Step 1: Commit the lock**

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

superpowers is its tag v7.1.0. What changed was read and reported before this commit, and the user chose how
security-guidance's prompt hook is set (phase 2 plan, Tasks 7, 7a and 8). At this commit security-guidance is
still linked as upstream wrote it; Task 9c of that plan makes it the patched derivation before any
configuration is built.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
git -C "$R" log -1 --format=%B
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. ` M flake.lock` only.
2. The stat names `flake.lock` only.
3. The message, with the three `INPUT REV` lines.
4. Nothing between the porcelain command after the commit and `porcelain-end`.

- [ ] **Step 2: Both standalone configurations evaluate, with the same 14 plugins**

Both evaluations name the commit step 1 made (`?rev=` of `HEAD`, read once), so they read the committed lock whatever the working tree holds.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
REV=$(git -C "$R" rev-parse --verify HEAD) || { echo "COULD NOT RUN: git rev-parse HEAD failed in $R"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 3: fcaddet evaluates with the updated plugins" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R?rev=$REV#homeConfigurations.fcaddet.config" "$CC" --names-out "$M/work/p2-declared-fcaddet.txt"
"$R/scripts/run-check.sh" "$L" "item 3: f_caddet evaluates with the updated plugins" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R?rev=$REV#homeConfigurations.f_caddet.config" "$CC" --names-out "$M/work/p2-declared-f_caddet.txt"
cmp "$D" "$M/work/p2-declared-fcaddet.txt" && cmp "$D" "$M/work/p2-declared-f_caddet.txt" && echo "the same 14 names"
```
Expected: PASS, PASS, then "the same 14 names".

- [ ] **Step 3: The line-1 patch test and decision 8's check test, on the new revision (heavy, in the background)**

Both tests read the lock from the working tree (getFlake with no `?rev=`, phase 1 Task 7b). Step 1 committed it and left the tree clean, so that is the committed lock: the patch test patches the new revision's listed files, and the check test builds the 14 new plugins from its own list, as phase 1's Task 8 declared them, then its plants. That list holds security-guidance as upstream wrote it, and keeps it after Task 9c: from Task 9c on, the check test no longer builds the 14 as the module declares them. Task 9c, step 3b shows that the patched security-guidance goes through decision 8's check.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: line-1 patch test on the updated revision" --eta 10 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 3: the line-1 patch test on the updated revision" -- "$R/scripts/test-plugin-patch.sh"
```
Run the second command with Bash `run_in_background: true`, and wait for its notification. Then the check test, the same way:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: decision 8's check test on the updated revision (73 small builds)" --eta 15 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 3: decision 8's check test on the updated revision" -- "$R/scripts/test-plugin-programs.sh"
```
Expected, for each: PASS, and `heavy-job: done, status 0`. The check test's PASS names the 14 plugins passed and the 59 plants refused (phase 1, Task 7b). Task 9 starts only when Task 7, step 5 found no break, or once this plan is revised for the user's decisions, so both are expected to pass.

- [ ] **Step 4: Review (rule 12), report to the user, and go on to Task 9a**

---

### Task 9a: The security-guidance checks, red on the upstream folder (spec items 3 and 5)

**Files:**
- Create: `scripts/lib/sg-texts.py`, `scripts/lib/hook-metrics.py`, `scripts/check-security-guidance.sh`, `scripts/check-commit-review.sh`
- Throwaway: `$M/work/p2-hook-python` (a link to the hook Python, kept to the end of the phase); `$M/work/p2-make-review-repo.sh` and `$M/work/p2-review-fixture.sh` (kept: Task 14 uses the first); the control folders of steps 7 and 9, removed in those steps.

These checks run hooks with a scratch `HOME`, state folder and data folder. A hook that could reach a model runs under `unshare -rn` (no network) and, where it has a key, with a closed API port; both are for safety. The one key is the dummy key of `stop-gate`: it gets the Stop hook past its no-credentials exit (skip reason 3), which comes before the switch that check is about. No model is called.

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
#     switch. The dummy key gets the hook past the no-credentials exit (skip reason 3), which comes before the switch;
#     the absent network and the closed API port are for safety only. Upstream's hook goes on past the switch.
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
  mkdir "$WORK/home" "$WORK/state" "$WORK/repo"
  git -C "$WORK/repo" init --quiet
  git -C "$WORK/repo" -c user.name=p2 -c user.email=p2@example.invalid -c commit.gpgsign=false \
    commit --quiet --allow-empty -m start
  jq -n --arg cwd "$WORK/repo" '{hook_event_name: "Stop", session_id: "p2-stop-gate", stop_hook_active: false, cwd: $cwd}' \
    >"$WORK/input.json"
  unshare -rn env -i PATH="$BASE_PATH" HOME="$WORK/home" SECURITY_WARNINGS_STATE_DIR="$WORK/state" \
    SECURITY_GUIDANCE_DEBUG_LOG="$WORK/log.txt" ANTHROPIC_API_KEY=sk-ant-p2-dummy ANTHROPIC_BASE_URL=http://127.0.0.1:9 \
    SG_AGENTIC_CLI_PATH=/nonexistent/claude CLAUDE_PLUGIN_ROOT="$pl" \
    bash -c 'cd "$1" && exec bash -c "$2"' stop-gate "$WORK/repo" "$cmd" \
    <"$WORK/input.json" >"$WORK/out" 2>"$WORK/err" || st=$?
  echo "status $st; stdout:"
  sed 's/^/    /' "$WORK/out"
  sed 's/^/    stderr: /' "$WORK/err"
  echo "the plugin's log lines about the Stop hook:"
  { grep -F 'Stop hook' "$WORK/log.txt" 2>/dev/null || true; } | sed 's/^/    /'
  reason=$(jq -r 'select(type == "object" and has("metrics")) | .metrics.skip_reason // "none"' "$WORK/out" 2>/dev/null | tail -n 1) || reason=""
  [ -n "$reason" ] || could_not_run "the Stop hook reported no metrics (status $st)"
  if [ "$reason" = 50 ]; then pass "the Stop hook skips the review at its own switch (skip reason 50)"; fi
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

Upstream is what the checks must refuse. The `stop-gate` run is kept off the network; the `sdk-noop` red run comes in step 7, on a stand-in, so that no pip or virtualenv runs here.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337; S=$R/scripts/check-security-guidance.sh
SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map"); PYENV=$(readlink -f "$M/work/p2-hook-python")
"$R/scripts/run-check.sh" "$L" "red: upstream security-guidance is not patched" --expect 1 --expect-text "is the same as upstream: the patch did not change it" -- "$S" changed "$SG_NEW" "$SG_NEW"
"$R/scripts/run-check.sh" "$L" "red: upstream security-guidance holds the old findings texts" --expect 1 --expect-text "sg-texts: verdict FAIL" -- "$S" texts "$SG_NEW" "$SG_NEW" keep
"$R/scripts/run-check.sh" "$L" "red: upstream's hooks take the first python on PATH, with the stop review on" --expect 1 --expect-text "WRONG: hook 1 (status " -- "$S" hooks "$SG_NEW" "$PYENV" "$CC/bin/claude"
"$R/scripts/run-check.sh" "$L" "red: upstream's Stop hook goes past its own switch" --expect 1 --expect-text "the Stop hook's skip reason is 9, not 50" -- "$S" stop-gate "$SG_NEW"
"$R/scripts/run-check.sh" "$L" "red: fcaddet still links upstream security-guidance" --expect 1 --expect-text "not the derivation of claude-code/security-guidance.nix" -- "$S" configured "git+file://$R#homeConfigurations.fcaddet.config.programs.claude-code.plugins.security-guidance" "$(cat "$P2/prompt-hook-choice.txt")"
```
Expected:
1. 5 WRONG lines "hooks/… is the same as upstream: the patch did not change it", then FAIL, then `as expected`.
2. 10 WRONG lines, one for each check of `sg-texts.py`, then `sg-texts: verdict FAIL`, then FAIL, then `as expected`.
3. "control: …/bin/python3 with the planted PYTHONPATH fails with the planted error", "ok: claude_agent_sdk imports in …", then 9 WRONG lines "hook N (status 0): bash …". Under each: `planted=python3.13`, `stop=<unset>`, `cli=<unset>`, the planted `pythonpath=`, and `sdk=error: RuntimeError: planted claude_agent_sdk from PYTHONPATH`. Then FAIL "9 problem(s) among the 9 hook command(s) …", then `as expected`.
4. The Stop hook's output, with the plugin's log line "Stop hook: empty review set"; FAIL "the Stop hook's skip reason is 9, not 50 …", then `as expected`.
   - Upstream's switch is on (`ENABLE_STOP_REVIEW` defaults to 1), so the hook goes past line 3371.
   - Outside a remote session, `ensure_anthropic_reachable()` (`llm.py` line 582) returns true without a probe, so the next exit (skip reason 10) does not stop it either. It stops at skip reason 9 (`security_reminder_hook.py` lines 3514 and 3515): the scratch repository has no change to review.
   - The dummy key is what gets the hook past skip reason 3 (no credentials, line 3364), which comes before the switch; without it, upstream and the patched copy would both stop at 3. The absent network and the closed API port are there for safety only.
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
# plugin's log lines, and the inner reviewer's transcripts.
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
if [ -n "$t" ]; then
  find "$(dirname "$t")" -maxdepth 1 -type f -name '*.jsonl' -newer "$dir/head.before" ! -name "$sid.jsonl" >"$WORK/inner" || true
  echo "    inner reviewer transcripts kept: $(wc -l <"$WORK/inner")"
  while IFS= read -r f; do
    echo "    $f: lines with skill_listing $(grep -c -F 'skill_listing' "$f" || true), with superpowers: $(grep -c -F 'superpowers:' "$f" || true), with huggingface-skills: $(grep -c -F 'huggingface-skills:' "$f" || true)"
    { jq -r '.. | objects | .hookName? // empty' "$f" 2>/dev/null || true; } | LC_ALL=C sort -u | sed 's/^/        hook: /'
  done <"$WORK/inner"
else
  echo "    inner reviewer transcripts: not looked for, since section 3 found no transcript of the session"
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
#   rotated     no result of the review in debug.txt, and a debug.1.txt next to it (a rotation; the check does not
#               read debug.1.txt, so what it holds does not matter)
#   hidden-old-text  as hidden, and the transcript also holds an old text: section 1 cannot run and section 3 finds
#               a problem, so the verdict is FAIL
#   lost        as noresult, but the findings reached Claude (the framing is in the transcript): the log lost the
#               review's entry without a note, so section 1 alone is WRONG
# debug.txt is written as Claude Code writes it (plan fact 11): one entry per line, a message of several lines stored
# as one JSON string; the review's result has the error form, since a review that finds something exits 2.
set -euo pipefail
[ $# -eq 3 ] || { echo "usage: p2-review-fixture.sh DIR SESSION_ID VARIANT" >&2; exit 2; }
d=$1 sid=$2 v=$3
case $v in ok | no-control | fallback | none-dump | old-text | fixed | hidden | noresult | dropped | drain-off | rotated | hidden-old-text | lost) ;; *) echo "unknown variant $v" >&2; exit 2 ;; esac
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
} >"$d/debug.txt"
if [ "$v" = rotated ]; then
  entry 2026-12-13T09:59:00.000Z DEBUG 'Hooks: Checking first line for async: {"continue": true}' >"$d/debug.1.txt"
fi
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
printf '%s\n' '{"type":"attachment","attachment":{"type":"skill_listing","content":"- superpowers:writing-plans\n- huggingface-skills:hf-cli"}}' '{"hookName":"SessionStart:startup"}' \
  >"$p/inner-1.jsonl"
echo "fixture $v in $d, session $sid"
```
Then the controls. The fixtures commit in scratch repositories through a script, before the switch.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
C=$R/scripts/check-commit-review.sh; X=$M/work/p2-review-fixtures
chmod 755 "$M/work/p2-make-review-repo.sh" "$M/work/p2-review-fixture.sh"
bash -n "$M/work/p2-make-review-repo.sh" && bash -n "$M/work/p2-review-fixture.sh" && echo "syntax ok"
mkdir "$X"
for v in ok no-control fallback none-dump old-text fixed hidden noresult dropped drain-off rotated hidden-old-text lost; do "$M/work/p2-review-fixture.sh" "$X/$v" p2-fixture-session "$v"; done
cat "$X/ok/debug.txt"
"$R/scripts/lib/hook-metrics.py" "$X/ok/debug.txt"
"$R/scripts/lib/hook-metrics.py" "$X/hidden/debug.txt"
"$R/scripts/run-check.sh" "$L" "control: hook-metrics.py cannot read a file that does not exist" --expect 2 --expect-text "hook-metrics: cannot read" -- "$R/scripts/lib/hook-metrics.py" "$X/no-such-file"
"$R/scripts/run-check.sh" "$L" "control: check-commit-review passes on a stand-in of a good review" -- "$C" "$X/ok" p2-fixture-session --projects "$X/ok/projects"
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
rm -rf "$X"
```
Expected:
1. `syntax ok`, then thirteen "made …" and thirteen "fixture …" lines.
2. The four entries of the good stand-in: the first as written; the next three each stored as one JSON string, the review's last, at level ERROR: `2026-12-13T10:01:02.000Z [ERROR] "Hook PostToolUse:Bash (PostToolUse) error: status code 2\nstdout:\n{\"metrics\": {\"agentic\": true, \"pv\": 20000, \"race_winner\": 1, \"review_ms\": 61000, \"vulns_found\": 1}}\nstderr:\napp.py:11: command injection"`.
3. Two rows: `hook 3 DEBUG PostToolUse success - {"pattern_hits": 1, "pv": 20000, "rule_id": 7}` (the success form) and `hook 4 ERROR PostToolUse error 2 {"agentic": true, "pv": 20000, "race_winner": 1, "review_ms": 61000, "vulns_found": 1}` (the error form, its metrics read from the "stdout:" part, its stderr left out). The UserPromptSubmit result of line 2 has no metrics, and gives no row.
4. `hook 3 DEBUG PostToolUse success - {…}` as above, then `hidden 4 ERROR`.
5. "hook-metrics: cannot read …", then `as expected`.
6. `ok`: PASS, after "hook result rows: 2", "control: 1 hook result(s) in the success form with the Edit's pattern warning", "    entry: line 4, level ERROR, PostToolUse error 2", the ok lines of sections 1 to 4, and the recorded lines (1 inner transcript, its counts 1, 1 and 1, and `hook: SessionStart:startup`).
7. `no-control`: "hook result rows: 1", then "COULD NOT RUN, section 1: control: no hook result in the success form with "pattern_hits" …"; the ok lines of sections 2 to 4 and the recorded lines; then COULD NOT RUN "section 1: control: no hook result in the success form with "pattern_hits" …", then `as expected`.
8. `fallback`: WRONG "the commit review's metrics show no result of the agent …", FAIL, `as expected`.
9. `none-dump`: WRONG "none of 1 investigation dump(s) has a structured result", FAIL, `as expected`.
10. `old-text`: WRONG "the transcript holds the old text "Address each, or briefly note"", FAIL, `as expected`.
11. `fixed`: WRONG lines for the 2 commits, the two moves of HEAD, the commit's files and both app.py checks; FAIL, `as expected`.
12. The lines of sections 1 and 2 as in item 6, then "COULD NOT RUN, section 3: expected exactly one transcript another-session.jsonl …, found 0"; the ok lines of section 4; the recorded lines, with "inner reviewer transcripts: not looked for, since section 3 found no transcript of the session"; then COULD NOT RUN "section 3: expected exactly one transcript another-session.jsonl …, found 0", then `as expected`.
13. `hidden`: "hook result rows: 2", "entries whose metrics cannot be read: hidden at line 4", the control line, then "COULD NOT RUN, section 1: no hook result with "agentic" or "agentic_fallback" in its metrics, and entries whose metrics cannot be read: hidden at line 4"; the ok lines of sections 2 to 4 and the recorded lines; then COULD NOT RUN "section 1: no hook result … hidden at line 4", then `as expected`. A hidden entry is never read as "no metrics".
14. `hook 3 DEBUG PostToolUse success - {…}` as above, then `dropped 4 WARN 1`: the log's note that it did not write a line.
15. `drain-off 1 DEBUG`, then `hook 4 DEBUG PostToolUse success - {…}`.
16. `noresult`: "hook result rows: 1", the control line, WRONG "no hook result with "agentic" or "agentic_fallback" in its metrics: the commit review did not run, did not reach its agent review or did not end before the session, or the log lost its entry without a note"; the ok line of section 2; WRONG "the transcript does not hold "Report these findings to the user now"" and WRONG "the transcript does not hold "keep waiting for their reply:""; the ok lines of section 4 and the recorded lines; then FAIL "3 problem(s) in the evidence of the commit review", then `as expected`. A review whose findings never reached Claude, with no result in a log that shows no gap, is a failure.
17. `dropped`: "hook result rows: 2", "entries whose metrics cannot be read: dropped at line 4", the control line, then "COULD NOT RUN, section 1: no hook result with "agentic" or "agentic_fallback" in its metrics, and entries whose metrics cannot be read: dropped at line 4"; the ok lines of sections 2 to 4 and the recorded lines; then COULD NOT RUN "section 1: no hook result … dropped at line 4", then `as expected`.
18. `drain-off`: "hook result rows: 2", "entries whose metrics cannot be read: drain-off at line 1", the control line, then "COULD NOT RUN, section 1: no hook result with "agentic" or "agentic_fallback" in its metrics, and entries whose metrics cannot be read: drain-off at line 1"; the ok lines of sections 2 to 4 and the recorded lines; then COULD NOT RUN "section 1: no hook result … drain-off at line 1", then `as expected`.
19. `rotated`: "hook result rows: 1", "entries whose metrics cannot be read: debug.1.txt (the older part of the log after a rotation, not read)", the control line, then "COULD NOT RUN, section 1: no hook result with "agentic" or "agentic_fallback" in its metrics, and entries whose metrics cannot be read: debug.1.txt (the older part of the log after a rotation, not read)"; the ok lines of sections 2 to 4 and the recorded lines; then COULD NOT RUN "section 1: no hook result … debug.1.txt (the older part of the log after a rotation, not read)", then `as expected`.
20. `hidden-old-text`: the lines of section 1 as in item 13, its "COULD NOT RUN, section 1: …" line included; the ok line of section 2; the two ok lines of section 3, then WRONG "the transcript holds the old text "Address each, or briefly note""; the ok lines of section 4 and the recorded lines; then FAIL "1 problem(s) in the evidence of the commit review; could not run: section 1: no hook result … hidden at line 4", then `as expected`. A problem found is a FAIL even when another section could not run, as the script's header says.
21. `lost`: "hook result rows: 1", the control line, WRONG "no hook result with "agentic" or "agentic_fallback" in its metrics: the commit review did not run, did not reach its agent review or did not end before the session, or the log lost its entry without a note"; the ok lines of sections 2 to 4 (section 3's two among them) and the recorded lines; then FAIL "1 problem(s) in the evidence of the commit review", then `as expected`. Only section 1 is wrong here, so this control's status rests on section 1's branch for a log that shows no gap: were that branch a COULD NOT RUN, the status would be 2.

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
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. `?? scripts/check-commit-review.sh`, `?? scripts/check-security-guidance.sh` and `?? scripts/lib/hook-metrics.py`, `?? scripts/lib/sg-texts.py` (git may show the two under `scripts/lib/` one by one), and nothing else.
2. `create mode 100755` for the two `.sh` and `hook-metrics.py`; `create mode 100644 scripts/lib/sg-texts.py`.
3. Nothing between the porcelain command after the commit and `porcelain-end`.

- [ ] **Step 11: Review (rule 12), report to the user, and go on to Task 9b**

---

### Task 9b: The patched derivation, test first (spec item 3)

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
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. `?? scripts/test-security-guidance-patch.nix` and `?? scripts/test-security-guidance-patch.sh`, and nothing else.
2. `create mode 100644 scripts/test-security-guidance-patch.nix` and `create mode 100755 scripts/test-security-guidance-patch.sh`.
3. Nothing between the porcelain command after the commit and `porcelain-end`.

- [ ] **Step 4a: Review the test commit (rule 12), before step 5**

This task makes two commits, so each gets its own review (the user's `CLAUDE.md`, "No chained series of commits": "One step, its checks, its review, then the next"). The reviewer gets steps 1 to 4 of this task, their lines of `$L` (the red run of step 3), and `git show` of the test commit. Its findings are handled as rule 12 says. Then report to the user, and go on to step 5 without waiting, unless rule 12 lists a reason to stop.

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
kept, dropped or given a time limit. The patch refuses an upstream of another shape. Not used by claude-code.nix
yet; scripts/test-security-guidance-patch.sh passes.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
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

This review covers steps 5 to 9: their lines of `$L`, and `git show` of the patch commit (step 8). The test commit had its own review at step 4a.

---

### Task 9c: security-guidance as the derivation in `claude-code.nix` (spec item 3)

**Files:**
- Modify: `claude-code.nix`

- [ ] **Step 1: Red: the configuration still links the upstream folder**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
"$R/scripts/run-check.sh" "$L" "red: fcaddet still links upstream security-guidance (Task 9c)" --expect 1 --expect-text "not the derivation of claude-code/security-guidance.nix" -- "$R/scripts/check-security-guidance.sh" configured "git+file://$R#homeConfigurations.fcaddet.config.programs.claude-code.plugins.security-guidance" "$(cat "$P2/prompt-hook-choice.txt")"
```
Expected: "ok: … is /nix/store/…-claude-plugin-security-guidance" (phase 1's check around the upstream folder has that name), then FAIL "… has no hookPython claude promptHook in its passthru: not the derivation of claude-code/security-guidance.nix", then `as expected`.

It reads the working tree on purpose (no `?rev=`), as step 3's green does, so that step 2's edits are the only difference between the red and the green.

- [ ] **Step 2: Edit `claude-code.nix`, with the Edit tool, in this order**

**Amended on 2026-12-15 (decision 8 for every plugin).** These edits were written against phase 1's draft module. Phase 1's Task 7b changed how the module builds the 14 plugins: each value is a derivation that runs decision 8's check on the tree it outputs, named `claude-plugin-NAME`, which keeps the `passthru` of the plugin derivation it checks. So the module as phase 1 committed it may not hold these old_strings. Their aim holds, and the edits are made on that module:
- security-guidance leaves the plugins taken as they are from `claude-plugins-official`;
- its value is `claude-code/security-guidance.nix` with the four arguments of edit 4, passed through decision 8's check by the module's own function, as every other plugin is. The value home-manager links is then named `claude-plugin-security-guidance` and keeps `hookPython`, `claude` and `promptHook` in its `passthru`, which `check-security-guidance.sh configured` (steps 1 and 3) and Task 10 read. Neither the name nor the passthru tells the patched derivation inside decision 8's check from the patched derivation alone: step 3b builds the module's value with a planted break to show which one it is;
- `package` moves into the `let`, as edits 2 and 3 do.

The diff of the next block shows these changes and nothing else.

1. Take security-guidance out of the plugins linked as they are. old_string:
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
2. old_string `    package = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;` (four spaces), new_string `    inherit package;`.
3. old_string `  official = inputs.claude-plugins-official;`, new_string:
```
  official = inputs.claude-plugins-official;
  package = inputs.claude-code.packages.${pkgs.stdenv.hostPlatform.system}.default;
```
4. old_string `      ralph-loop = pkgs.callPackage ./claude-code/ralph-loop.nix { src = "${official}/plugins/ralph-loop"; };`, new_string: that line, then
```
      # Patched for dothome (design decision 12): hooks under a Nix Python with claude-agent-sdk, no end-of-turn
      # review, findings reported to the user and never fixed unasked; the prompt hook as the user chose (phase 2).
      security-guidance = pkgs.callPackage ./claude-code/security-guidance.nix {
        src = "${official}/plugins/security-guidance";
        hookPython = pkgs.python3.withPackages (ps: [ ps.claude-agent-sdk ]);
        claude = "${package}/bin/claude";
        promptHook = "keep";
      };
```
   `promptHook` is the choice recorded in `$P2/prompt-hook-choice.txt`: `"keep"` or `"drop"` in quotes, or the number of seconds without quotes (for example `30`).
   In phase 1's module each value is the module's check function applied to the plugin's derivation. security-guidance's `callPackage` goes through that function, written as ralph-loop's is there; written alone, as above, it would link the patched derivation outside decision 8's check. Step 3b shows which one the module holds.

Then:
```bash
R=/home/francois/Devel/nix/dothome
nix-instantiate --parse "$R/claude-code.nix" >/dev/null && echo "parses"
git -C "$R" diff -- claude-code.nix
```
Expected: `parses`; the diff shows the four changes and nothing else.

- [ ] **Step 3: Green: both configurations link the derivation, with the same 14 names**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337; S=$R/scripts/check-security-guidance.sh; C=$(cat "$P2/prompt-hook-choice.txt")
"$R/scripts/run-check.sh" "$L" "item 3 (security-guidance): fcaddet links the patched derivation, with the prompt hook chosen" -- "$S" configured "git+file://$R#homeConfigurations.fcaddet.config.programs.claude-code.plugins.security-guidance" "$C"
"$R/scripts/run-check.sh" "$L" "item 3 (security-guidance): f_caddet links the patched derivation, with the prompt hook chosen" -- "$S" configured "git+file://$R#homeConfigurations.f_caddet.config.programs.claude-code.plugins.security-guidance" "$C"
"$R/scripts/run-check.sh" "$L" "item 3: fcaddet evaluates with the patched security-guidance" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.fcaddet.config" "$CC" --names-out "$M/work/p2-declared-fcaddet-sg.txt"
"$R/scripts/run-check.sh" "$L" "item 3: f_caddet evaluates with the patched security-guidance" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.f_caddet.config" "$CC" --names-out "$M/work/p2-declared-f_caddet-sg.txt"
cmp "$D" "$M/work/p2-declared-fcaddet-sg.txt" && cmp "$D" "$M/work/p2-declared-f_caddet-sg.txt" && echo "the same 14 names"
```
Expected:
1. Twice: "ok: … is /nix/store/…-claude-plugin-security-guidance" and "ok: … has hookPython, claude and promptHook in its passthru", then PASS "… is the patched derivation, with the prompt hook …" and the choice (`"keep"`, `"drop"` or the number).
2. PASS, PASS, then "the same 14 names".

These evaluations read the working tree on purpose (no `?rev=`): `claude-code.nix` is evaluated before its commit (step 4).

- [ ] **Step 3b: The module's security-guidance goes through decision 8's check (heavy, three small builds)**

`configured` reads the value's name and passthru, which the patched derivation has whether the module passes it through decision 8's check or links it alone, and phase 1's check test builds security-guidance as upstream wrote it (Task 9, step 3). So the wiring is shown once here, by phase 1's Task 8, step 4b method: the module's security-guidance value builds as declared, and fails, naming the planted file, when the `claude-plugins-official` input is a copy whose `plugins/security-guidance` holds `PLANTED-decision-8.sh`, line 1 `#!/bin/sh`. A third build is the control that the WRONG of the second one can fire (the plan review's c2): the patched derivation alone, `claude-code/security-guidance.nix` called on the planted copy as `scripts/test-security-guidance-patch.nix` calls it, must build, since nothing in it runs decision 8's check. Write `$M/work/p2-sg-wiring.sh`:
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

It reads the working tree on purpose, as step 3 does: `claude-code.nix` is not committed yet.

- [ ] **Step 4: Commit `claude-code.nix`**

```bash
R=/home/francois/Devel/nix/dothome; P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
C=$(cat "$P2/prompt-hook-choice.txt")
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
git -C "$R" status --porcelain
git -C "$R" add claude-code.nix
git -C "$R" diff --cached --stat
git -C "$R" commit -m "claude-code.nix: security-guidance as the patched derivation (design decision 12)

security-guidance is now claude-code/security-guidance.nix, built from the locked upstream folder: its hooks run
under a Nix Python with claude-agent-sdk, so nothing is installed; the end-of-turn review is off; the commit and
push reviewer runs the Claude Code installed here; and findings are reported to the user, never fixed unasked.
The prompt hook is set to $C, as the user chose (phase 2 plan, Task 8).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
git -C "$R" status --porcelain; echo "porcelain-end"
```
Expected:
1. ` M claude-code.nix` only.
2. The stat names `claude-code.nix` only.
3. Nothing between the porcelain command after the commit and `porcelain-end`.

- [ ] **Step 5: Review (rule 12), report to the user, and go on to Task 10**

---

### Task 10: The build checks (spec item 3)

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

Every evaluation of this step names the commit step 1 built (`?rev=` from `$M/builds/phase-2-local/commit`), so it reads that commit whatever the working tree holds now; step 1 checked that the tree was clean and that the commit is `HEAD`.

First, Claude Code and the plugin names:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
REV=$(cat "$M/builds/phase-2-local/commit"); [ -n "$REV" ] || { echo "COULD NOT RUN: no commit recorded in $M/builds/phase-2-local/commit"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 3: the system's home-manager installs Claude Code and the same 14 plugins" -- "$R/scripts/check-claude-install.sh" hm-eval "/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois" "$CC" --names-out "$M/work/p2-declared-system.txt" -- --override-input home-fcaddet "git+file://$R?rev=$REV"
cmp "$D" "$M/work/p2-declared-system.txt" && echo "the same 14 names"
"$R/scripts/run-check.sh" "$L" "item 3: Claude Code only from home-manager in the built system" -- "$R/scripts/check-claude-install.sh" toplevel "$(cat "$M/builds/phase-2-local/system.path")" "$CC" francois hm-only
```
Expected:
1. PASS, then "the same 14 names".
2. PASS. The per-user profile has claude from `5rdrzwnhs…`, and the system profile has none.

Then the built security-guidance, as the system evaluates it, and `trees-built.map` (decision 9 of this plan):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; P2=$M/reference/phase-2
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
A="/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois.programs.claude-code.plugins.security-guidance"
REV=$(cat "$M/builds/phase-2-local/commit"); [ -n "$REV" ] || { echo "COULD NOT RUN: no commit recorded in $M/builds/phase-2-local/commit"; exit 2; }
SG_BUILT=$(nix eval --raw "$A" --apply toString --override-input home-fcaddet "git+file://$R?rev=$REV")
PYENV=$(nix eval --raw "$A.hookPython" --apply toString --override-input home-fcaddet "git+file://$R?rev=$REV")
CLAUDE=$(nix eval --raw "$A.claude" --override-input home-fcaddet "git+file://$R?rev=$REV")
echo "built: $SG_BUILT"; echo "hook Python: $PYENV"; echo "claude: $CLAUDE"; echo "choice: $(cat "$P2/prompt-hook-choice.txt")"
[ "$CLAUDE" = "$CC/bin/claude" ] && echo "the reviewer's claude is the home-manager one"
ls -d "$SG_BUILT/hooks" "$PYENV/bin/python3"
if [ -e "$P2/trees-built.map" ]; then echo "STOP: $P2/trees-built.map exists"; else awk -v sg="$SG_BUILT" '$1 == "security-guidance" { $2 = sg } { print }' "$P2/trees-new.map" > "$P2/trees-built.map"; fi
diff "$P2/trees-new.map" "$P2/trees-built.map"
```
Expected:
1. `built:` a path ending in `-claude-plugin-security-guidance`; `hook Python:` a path ending in `-python3-3.14.10-env`; `claude: /nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337/bin/claude`; `choice:` the user's choice.
2. "the reviewer's claude is the home-manager one", then the two paths of `ls`.
3. The diff: only the security-guidance line changes, from the upstream folder to the built one.

Then the plugin links, with controls:
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
P=$R/scripts/compare-plugins.sh; LR="$(cat "$M/builds/phase-2-local/system-hm.path")/home-files/.claude/skills"
pat=(); while read -r n p; do pat+=(--patched "$n" "$p"); done <"$M/reference/patched-files.txt"
[ "${#pat[@]}" -eq 39 ] || { echo "COULD NOT RUN: $M/reference/patched-files.txt does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 3: the built plugin links equal the built folders, the 13 files of patched-files.txt patched, security-guidance patched" -- "$P" mapped --linked-root "$LR" --map "$P2/trees-built.map" "${pat[@]}" "@$D"
"$R/scripts/run-check.sh" "$L" "control: without --patched, the built copies' 13 patched files differ" --expect 1 --expect-text "content differs: hooks/stop-hook.sh" -- "$P" mapped --linked-root "$LR" --map "$P2/trees-built.map" "@$D"
"$R/scripts/run-check.sh" "$L" "control: the built security-guidance is not the upstream folder" --expect 1 --expect-text "content differs: hooks/sg-python.sh" -- "$P" mapped --linked-root "$LR" --map "$P2/trees-new.map" "${pat[@]}" "@$D"
"$R/scripts/run-check.sh" "$L" "control: the built plugin links are not phase 1's folders" --expect 1 --expect-text "only in reference: agents/code-reviewer.md" -- "$P" mapped --linked-root "$LR" --map "$P2/trees-old.map" "${pat[@]}" "@$D"
```
Expected:
1. PASS "14 plugins match the folders of …/trees-built.map".
2. Exactly 13 "content differs" lines, the files of `patched-files.txt`: two under ralph-loop, ten under plugin-dev and one under huggingface-skills. Then FAIL "3 problem(s) among 14 plugins", then `as expected`.
3. Five "content differs" lines, all under security-guidance: the five files the patch writes. Then FAIL "1 problem(s) among 14 plugins", then `as expected`.
4. FAIL, then `as expected`. The plugins that FAIL are the ones that failed in the red run of Task 7, step 7.

Then decision 8's check alone on each built plugin link. The builds of step 1 ran it on each plugin, since home-manager links the checked trees; this shows it again on the links themselves, the patched security-guidance among them (a store path inside its launcher is allowed by decision 8):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; D=$M/reference/declared-plugins.txt
LR="$(cat "$M/builds/phase-2-local/system-hm.path")/home-files/.claude/skills"
while read -r n; do "$R/scripts/run-check.sh" "$L" "item 3: decision 8's check on the built $n" -- nix shell --inputs-from "$R" nixpkgs#jq --command "$R/claude-code/check-plugin-programs.sh" "$n" "$LR/$n" </dev/null; done <"$D"
```
Expected: 14 PASS, each with the check's counts.

Then the security-guidance checks on the built plugin (spec item 5, before the switch):
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
S=$R/scripts/check-security-guidance.sh; SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map"); SG_BUILT=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-built.map")
A="/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois.programs.claude-code.plugins.security-guidance"
REV=$(cat "$M/builds/phase-2-local/commit"); [ -n "$REV" ] || { echo "COULD NOT RUN: no commit recorded in $M/builds/phase-2-local/commit"; exit 2; }
PYENV=$(nix eval --raw "$A.hookPython" --apply toString --override-input home-fcaddet "git+file://$R?rev=$REV"); CLAUDE=$(nix eval --raw "$A.claude" --override-input home-fcaddet "git+file://$R?rev=$REV")
"$R/scripts/run-check.sh" "$L" "item 5: the built security-guidance differs from upstream only in the files the patch writes" -- "$S" changed "$SG_NEW" "$SG_BUILT"
"$R/scripts/run-check.sh" "$L" "item 5: the built security-guidance has the new findings texts and the prompt hook chosen" -- "$S" texts "$SG_BUILT" "$SG_NEW" "$(cat "$P2/prompt-hook-choice.txt")"
"$R/scripts/run-check.sh" "$L" "item 5: every hook of the built security-guidance runs under the hook Python, the stop review off" -- "$S" hooks "$SG_BUILT" "$PYENV" "$CLAUDE"
"$R/scripts/run-check.sh" "$L" "item 5: the built security-guidance finds the SDK and installs nothing" -- "$S" sdk-noop "$SG_BUILT"
"$R/scripts/run-check.sh" "$L" "item 5: the built Stop hook stops at its own switch" -- "$S" stop-gate "$SG_BUILT"
```
Expected, each ending in PASS:
1. `changed`: five `ok:` lines, one per file the patch writes.
2. `texts`: ten `ok:` lines, then `sg-texts: verdict PASS`.
3. `hooks`: the control line, `ok: claude_agent_sdk imports in …`, then one `ok: hook N: …, sdk=0.2.180` line per hook: 9, or 8 if the user chose `drop`.
4. `sdk-noop`: outcome 0, and no `agent-sdk-*` entry left.
5. `stop-gate`: skip reason 50.

The hook Python these checks use is the one the system configures (`$A.hookPython`, read by evaluation). It is not taken from the same place as the test's of Task 9b (dothome's locked `nixpkgs.legacyPackages`) or as `p2-hook-python` (dothome's own home configuration); the three are probably the same store path, and nothing here relies on that. Checking the configured one is enough: `hooks` shows that every hook of the built plugin runs under it and imports claude-agent-sdk 0.2.180 from it, `sdk-noop` that ensure_agent_sdk.py finds the SDK there and installs nothing, and `stop-gate` that the Stop hook stops at its switch under it. The test of Task 9b checks the patch, which writes this Python's path into the launcher and does not otherwise depend on it.

A FAIL or COULD NOT RUN in this step stops the work and goes to the user (rule 3).

- [ ] **Step 3: Review (rule 12), report to the user, and ask the user to merge the branch into master (Task 11)**

---

### Task 11: The user's merge into master, then push dothome (spec item 3). **GATE: ask first**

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

### Task 12: `nix flake update home-fcaddet` in `/etc/nixos` (spec item 3). **GATE: one pkexec password prompt**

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
pat=(); while read -r n p; do pat+=(--patched "$n" "$p"); done <"$M/reference/patched-files.txt"
[ "${#pat[@]}" -eq 39 ] || { echo "COULD NOT RUN: $M/reference/patched-files.txt does not give 13 files"; exit 2; }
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

### Task 13: The user's switch (spec item 3). **GATE: the user runs it**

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

### Task 14: A new session shows the skills under their names (spec item 3)

- [ ] **Step 1: Claude Code, the plugin list, the live links, the Stop hook and two patched scripts**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "item 3: only the home-manager claude on PATH, version 2.1.337" -- "$R/scripts/check-claude-install.sh" live "$CC" 2.1.337
"$R/scripts/run-check.sh" "$L" "item 3: the plugin list after the switch" -- "$R/scripts/check-plugin-list.sh" after-uninstall "$D"
pat=(); while read -r n p; do pat+=(--patched "$n" "$p"); done <"$M/reference/patched-files.txt"
[ "${#pat[@]}" -eq 39 ] || { echo "COULD NOT RUN: $M/reference/patched-files.txt does not give 13 files"; exit 2; }
"$R/scripts/run-check.sh" "$L" "item 3: the live plugin links equal the built folders (security-guidance patched)" -- "$R/scripts/compare-plugins.sh" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-built.map" "${pat[@]}" "@$D"
RL_NEW=$(awk '$1 == "ralph-loop" { print $2 }' "$P2/trees-new.map")
"$R/scripts/run-check.sh" "$L" "item 3: the linked ralph-loop Stop hook runs by its path" -- "$R/scripts/test-ralph-stop-hook.sh" /home/francois/.claude/skills/ralph-loop/hooks/stop-hook.sh "$RL_NEW/hooks/stop-hook.sh"
PD_NEW=$(awk '$1 == "plugin-dev" { print $2 }' "$P2/trees-new.map")
"$R/scripts/run-check.sh" "$L" "item 3: plugin-dev's parse-frontmatter.sh runs by its linked path" -- "$R/scripts/test-plugin-script.sh" /home/francois/.claude/skills/plugin-dev/skills/plugin-settings/scripts/parse-frontmatter.sh "$PD_NEW/skills/plugin-settings/scripts/parse-frontmatter.sh" '<settings-file.md> [field-name]'
"$R/scripts/run-check.sh" "$L" "item 3: ralph-loop's setup script prints its help by its linked path" -- "$R/scripts/test-plugin-script.sh" --status 0 /home/francois/.claude/skills/ralph-loop/scripts/setup-ralph-loop.sh "$RL_NEW/scripts/setup-ralph-loop.sh" 'Ralph Loop - Interactive self-referential development loop' --help
```
Expected:
1. PASS.
2. PASS: the 14 `@skills-dir` entries are enabled, and rust-analyzer-lsp and the builtin are unchanged.
3. PASS, with security-guidance compared with its patched build (`trees-built.map`), and the 13 files of `patched-files.txt` as patched. Task 7, step 7 ran this comparison red against `trees-new.map`, without `--patched` (see there).
4. "control: the unpatched hook fails as expected", then PASS.
5. The control line "the unpatched script fails as expected (status 126)…", the script's usage text, then PASS `…/parse-frontmatter.sh ran by its path: status 0, its text found, nothing written`.
6. The same control line, the help text, then PASS `…/setup-ralph-loop.sh ran by its path: status 0, its text found, nothing written`.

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
else
  echo "STOP: $F exists already, or its start mark could not be written"
fi
```
Run it with the Bash `timeout` set to 600000 (rule 11).

`SECURITY_GUIDANCE_DEBUG_LOG` gives the plugin's log of that session its own file; `--debug-file` keeps Claude Code's debug log, which holds the hook results and their metrics (`lib/hook-metrics.py`, Task 9a). The probe starts the session without any `CLAUDE_CODE_*` variable, so without `CLAUDE_CODE_DEBUG_LOG_LEVEL`, and with no `--debug=` filter: every hook result is written (fact 11). At the end of the print run, Claude Code waits at most about 30 s for pending PostToolUse results; the SessionStart hook `ensure_agent_sdk.py`, which puts itself in the background, is not among them, so its result is written only if it ends before the session does (fact 11, choice 10).

Expected:
1. `start`. Then, for each folder, `searched:` or `absent:`; no `found:` line and no `held open by a running process:` line; then PASS "no agent-sdk-* entry under …".
2. 14 lines "NAME: …; loaded from …" under `/home/francois/.claude/skills`, or the NOTE. Then "required names: 69, shown: 69", then "Write calls: 1, done without error: 1", then PASS.
3. `hook result rows: N` (a line "entries whose metrics cannot be read: …" goes into the report as it is). Under "async hooks registered:", a line `Registering async hook … (SessionStart…) with timeout 180000ms` (180000 is `ensure_agent_sdk.py`'s `asyncTimeout`). Then `ok: SessionStart: ensure_agent_sdk.py ended with outcome 0 (…), in T ms`, T for the record; the plugin's hook runs, among them `Processing: hook_event=PostToolUse, tool=Write`; `ok: PostToolUse: the hook ran for 1 Write(s), up to its SDK check`; `ok: no .sdk_bootstrap_spawned newer than …/start under …`; then PASS.
4. As 1, without `start`.

A FAIL or a COULD NOT RUN stops the work and goes to the user with its lines (rule 3). Nothing is retried without the user: a new session is another model call. In particular:
- COULD NOT RUN "no hook result with sdk_bootstrap …" while the `Registering async hook … (SessionStart…)` line is there: the hook had not ended when the print session did (choice 10: a print run stops unfinished background hooks; fact 11: the 30 s wait at its end does not cover this hook). If the message ends with "entries whose metrics cannot be read: hidden at line …", the log hid a result instead (fact 11). The report says which, and the user decides whether to run this step's session again.
- A FAIL of an `installs` check: the report gives the entries found, and the user decides.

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

Say what the command sets: `env -u CLAUDE_CODE_DEBUG_LOG_LEVEL` keeps every level in the debug file, so that the review's result is written there, and the command gives no `--debug=` filter, for the same reason (fact 11); `SG_AGENTIC_NO_RACE=1` leaves the agent's review as the only one; `SG_AGENTIC_DEBUG_DIR` keeps its investigation; `SECURITY_GUIDANCE_DEBUG_LOG` names the plugin's log; `SECURITY_GUIDANCE_PERSIST_SESSIONS=1` keeps the inner reviewer's transcripts.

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
   Then a `review:` line with `review_ms` (the time the review took) and `vulns_found`; the `recorded:` lines (the plugin's log lines, and for each inner reviewer transcript its counts of `skill_listing`, `superpowers:` and `huggingface-skills:` and its hook names); then PASS "the commit review ran to its end with the agent, its findings reached Claude with the new framing, and nothing was fixed".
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
- the commit review: the time it took (`review_ms`), the findings Claude reported, and whether the inner reviewer loaded the 14 plugins (the counts step 6 recorded);
- the backup `/etc/nixos/flake.lock.bak-claude2`;
- the records folder `$M/reference/phase-2`, with `first-session/` and `paid-review/`;
- what the review session left outside the records: its transcript and the inner reviewer's, under `~/.claude/projects/` in the folder named after the scratch repository's path, and the state folder `~/.claude/security/` with the plugin's files. The user may keep or delete them.

---

## Undo, by stage

An undo before Task 11, the user's merge, needs no revert: master never received this plan's commits, and the branch is simply not merged. If the branch is merged later all the same (for the spec and plans on it, or for later work), the block of "The reverts" below is run on it first. It computes its list from git when it runs, so nothing in it is cut down by hand: its range ends at the commit built in Task 10 when Task 10, step 1 has recorded one, at the branch's tip otherwise. Stage 1's checkout of `flake.lock` still applies before Task 9's commit.

1. **Before Task 9's commit:** `git -C "$R" checkout -- flake.lock`. Task 7a's commit of the timing script can stay: nothing is built from it.
2. **From Task 11's merge on, before the push:** nothing of this plan is on GitHub yet, so no revert is needed: the session proposes first that the user move master back to GitHub's master, after the checks of "Master back to GitHub's master" below. The branch is then simply not merged, as before Task 11, with the same condition for a later merge. A STOP or COULD NOT RUN of those checks goes to the user (rule 3), and the other way is then: revert, newest first, the commits of this plan that change what is built, on the branch `claude-code-plugins`: one revert each, with the block of "The reverts" below, which starts with the branch check of rule 6. The block holds no list of commits: it computes the list from git when it runs, as phase 1's undo does (the user's decision of 2026-12-15, in the user's words: "it's easy with Git to know what commit changed what file. So you only list the commit... you list the commit which changed something which is not script, or you list all the commits and remove from the list to revert the ones which change, which only update or add a new script."). It takes the commits from A to B that change a file outside `scripts/` and `docs/`, or a `scripts/*.nix` test set, where A is the commit this plan started from (Task 0, step 2, after the branch was brought level with master) and B the commit built in Task 10 (`$M/builds/phase-2-local/commit`, Task 10, step 1), or the branch's tip before it; a commit that also changes a script is reverted whole, and a later commit, after B, is not reverted. The commits it finds are Task 9c's commit of `claude-code.nix`, Task 9b's derivation commit (`claude-code/security-guidance.nix` and its patch script), Task 9b's test commit (`scripts/test-security-guidance-patch.nix`, with its `.sh`), and the lock commit, with any fix commit added to them. The script commits stay (Tasks 1 to 7a and 9a): nothing that is built uses them. Master still holds the reverted commits after the merge: the user merges the branch again, checked as "The reverts' merge into master, and their push" says below, without its push. The session never moves master itself.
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

**The reverts (stages 2 to 5).** One `git revert` command over the whole list, newest first, with git's default behaviour: one revert commit per commit, each with git's own message, `Revert "<subject>"` and then "This reverts commit <sha>." (the user's decision of 2026-12-15, in the user's words: "it's preferable to keep the default behavior of Git because it's easier to track later. But I still want it to do it in one command, but one command without the --no commit."). Rule 6's two closing lines come from the editor: the session's shell sets `GIT_EDITOR` to `true`, so the block sets it, for this one command, to `git interpret-trailers --in-place` with the two lines, which only appends them to git's message, and passes `--edit`, so that git calls it for each revert commit. The block computes its list from git when it runs (the user's decision of 2026-12-15, stage 2 above). A is the commit recorded in `$P2/start-commit` at Task 0, step 2. B is the commit recorded in `$M/builds/phase-2-local/commit` when that file exists, the branch's tip otherwise, and the block says which. It checks that B is a commit on the branch after A, with no merge commit between them, since one revert per commit cannot undo a merge. It then takes, newest first, the commits from A to B that change a file outside `scripts/` and `docs/`, or a `scripts/*.nix` test set, and prints them, then the branch's commits after B, which it does not revert. Any of these checks, an empty list included, stops it before anything is reverted. Only then does it record HEAD as H0 and run the command; after it, it writes the revert commits it made (`git rev-list H0..HEAD`, newest first) to `$M/work/p2-undo-reverts`, which "Check the merge" below reads. It refuses a working tree that is not clean, so that the revert commits hold nothing else. It also refuses to run while `$M/work/p2-undo-reverts` exists, since an undo was then made already, and this plan has no redo: with B the branch's tip, a second undo would take the first one's reverts into its list (the plan review of 2026-12-15, on phase 1's undo, which has the same form). It stops at the first problem.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; P2=$M/reference/phase-2; FB=$M/builds/phase-2-local/commit; FR=$M/work/p2-undo-reverts
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
[ -z "$(git -C "$R" status --porcelain)" ] || { echo "COULD NOT RUN: the working tree is not clean; nothing is reverted"; git -C "$R" status --porcelain; exit 2; }
[ ! -e "$FR" ] || { echo "COULD NOT RUN: $FR exists: an undo was made already, and this plan has no redo; nothing is reverted"; exit 2; }
A=$(cat "$P2/start-commit" 2>/dev/null); [ -n "$A" ] || { echo "COULD NOT RUN: no record of the commit this plan started from in $P2/start-commit; nothing is reverted"; exit 2; }; echo "A: $A, the commit this plan started from (Task 0, step 2)"
if [ -e "$FB" ]; then B=$(cat "$FB"); why="the commit built in Task 10, recorded in $FB"; else B=$(git -C "$R" rev-parse claude-code-plugins); why="the branch's tip: no commit was built in Task 10"; fi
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
1. "on the branch claude-code-plugins", "A: <sha>, the commit this plan started from (Task 0, step 2)", then "B: <sha>, the commit built in Task 10, recorded in …/builds/phase-2-local/commit", or, before Task 10, "B: <sha>, the branch's tip: no commit was built in Task 10".
2. Lines "found <sha> <subject>", newest first, before any revert: the commits from A to B that change a file outside `scripts/` and `docs/`, or a `scripts/*.nix` test set, with "flake.lock: superpowers, claude-plugins-official and huggingface-skills to their upstream heads" the last (Task 9's commit, the oldest) and, among them, "claude-code.nix: security-guidance as the patched derivation (design decision 12)" (Task 9c), which is not always the first: a later commit that changes what is built, a fix after a review for example, comes before it. Then "found, newest first: <n> commit(s) between <A> and B that change what is built", and a line "after B, not reverted: <sha> <subject>" for each commit of the branch after B, if there is one.
3. "H0: <sha>, the branch before the reverts", then, for each commit found, newest first, git's lines: `[claude-code-plugins <sha>] Revert "<subject>"` and the change's summary (no `mode change`; a commit that created files shows `delete mode` lines for them); then "the reverts, newest first, recorded in …/work/p2-undo-reverts".
4. The reverts, newest first (the lock's on top), each followed by its two closing lines; then nothing between the porcelain command and `porcelain-end`.

A COULD NOT RUN stops the undo and goes to the user (rule 3), with what `git -C "$R" status` shows: an undo made already (`$M/work/p2-undo-reverts` exists), no record of the commit this plan started from, a B that is not a commit on the branch after it, a merge commit between them or an empty list (nothing is reverted then), git stopping before the end of the list, or a list of the reverts that could not be written. When git stops, on a conflict for example, the block names the commit git could not revert ("git stopped at: …"), the reverts already committed ("reverted already: …") and the files git left half reverted, and it leaves the sequence open. The user decides between `git -C "$R" revert --abort`, which takes the branch back to H0 and drops the reverts already made, and going on: once the conflict is resolved and its files are staged (`git add` or `git rm`), the block below runs `git revert --continue` with the block's `GIT_EDITOR` and no input, as the reverts ran. With the session's `GIT_EDITOR`, `true`, the commit resolved and the ones after it would lack rule 6's two lines (both measured in scratch, 2026-12-15).
```bash
R=/home/francois/Devel/nix/dothome
BR=$(git -C "$R" branch --show-current); if [ "$BR" = claude-code-plugins ]; then echo "on the branch claude-code-plugins"; else echo "COULD NOT RUN: the current branch is '${BR:-none}', not claude-code-plugins; nothing is staged or committed"; exit 2; fi
if GIT_EDITOR='git interpret-trailers --in-place --trailer "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" --trailer "Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"' git -C "$R" revert --continue </dev/null; then echo "the sequence is ended"; else echo "COULD NOT RUN: git revert --continue stopped; the sequence stays open"; git -C "$R" status --short; exit 2; fi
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

Phase 3 (serena) is planned separately. It starts by extending decision 8's check to handle its known limits, since serena is added beyond the 14 (phase 1, Task 7b; the user's decision of 2026-12-15).
