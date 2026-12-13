# Claude Code and its plugins in home-manager: Implementation Plan, Phase 2 (the latest plugin versions)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> The user's rules come first, whichever skill runs the plan:
> - Run one task at a time, with its checks. Each task ends with a report, and the next task starts only on a go-ahead.
> - The gates marked **GATE** wait for the user.
> - No script chains one step into the next.
> - This phase starts only after phase 1 is closed; Task 0 checks it.

(Line 3 of this file must stay the "REQUIRED SUB-SKILL" line: Task 7 reads the first 5 lines of each plan for its citations.)

**Goal:** The three plugin inputs, `superpowers`, `claude-plugins-official` and `huggingface-skills`, move to their upstream heads, and Claude Code stays at `1d5632bc` (2.1.337). What changes is read and reported to the user before anything is built. At the end, a new session shows every skill, command and agent of the 14 plugins under its name.

**Architecture:**
- In dothome only `flake.lock` changes, by one `nix flake update` of the three inputs. No `.nix` file changes.
- The plugin folders before and after are fetched by revision with `builtins.fetchTree`, and their NAR hash is checked against the lock. They are listed in "map" files, one `NAME FOLDER` line per plugin. Every reading and comparison works from a map. None uses the marketplace cache, which phase 1 uninstalled.
- There are three new check scripts and three extensions of phase 1 scripts. Each check has three outcomes, and each is run red, or against a planted defect, before anything relies on it.
- `/etc/nixos/flake.lock` gets `nix flake update home-fcaddet` after a backup, in one pkexec prompt. The user switches.

**Tech stack:**
- Nix 2.36: `builtins.fetchTree` (through `nix eval --impure`) and `nix flake update`.
- `git ls-remote` against GitHub, with every credential prompt switched off.
- bash scripts, with jq from the locked nixpkgs, as in phase 1.
- Claude Code CLI 2.1.337 (`claude plugin list|details`, `claude -p`), and the heavy-job lock wrapper.

Spec: `docs/superpowers/specs/2026-12-12-claude-code-plugins-design.md` at `eac837d`, section "Step 2: the latest plugin versions".
Phase 1 plan: `docs/superpowers/plans/2026-12-13-claude-code-plugins.md` at `f297a4b`, which holds the edits of "Phase 1 revision 2".
Suggested location for this plan: `docs/superpowers/plans/2026-12-13-claude-code-plugins-phase-2.md`.

---

## How the spec's items map to tasks

| Spec "Step 2" item | Tasks |
|---|---|
| Preflight, and the check scripts the items need | 0 to 5 |
| 1. Update the three inputs; release tags | 6 |
| 2. Read and report before building | 7, 8 (GATE) |
| 3. The same build checks | 9, 10 |
| 3. Push, after asking | 11 (GATE) |
| 3. `nix flake update home-fcaddet` | 12 (GATE) |
| 3. The user's switch | 13 (GATE) |
| 3. A new session shows the skills under their names | 14 |

**Order note (not a reorder of the spec):**
- The check scripts are written, controlled and committed in Tasks 1 to 5, before the lock changes, so each one runs red, or against a planted defect, first.
- Task 6 changes the lock, but Task 9 commits it, after the user's decision at Task 8. Until then, `git checkout -- flake.lock` undoes it.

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
5. **ralph-loop:**
   - Both scripts still start with `#!/bin/bash`.
   - The Stop hook now runs as `bash "${CLAUDE_PLUGIN_ROOT}/hooks/stop-hook.sh"`.
   - But `commands/ralph-loop.md` still runs the setup script by its path. So the patch of decision 8 is still needed, and it still applies.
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

## Findings for the user (reported at Task 8)

1. **security-guidance now installs Python packages when a session starts.**
   - Its new SessionStart hook runs `ensure_agent_sdk.py` through `sg-python.sh`, which tries `python3.13` down to `python3.10` first, then `python3`. None of the first four is on the PATH today, so it gets `python3` (`/etc/profiles/per-user/francois/bin/python3`, 3.14.10), which lacks `claude_agent_sdk`.
   - The script then creates a virtualenv, `agent-sdk-venv`, and installs the SDK into it with pip. Where it cannot create the virtualenv, it installs into a folder `agent-sdk-libs` with `pip --target`.
   - Both go into the plugin's data folder (`agent_sdk_dir()` in `hooks/_base.py`). Claude Code 2.1.337 names that folder after the plugin's id, `security-guidance@skills-dir`, with the `@` turned into `-`: `~/.claude/plugins/data/security-guidance-skills-dir/`. It makes the folder when a hook of the plugin runs, so the old PreToolUse hook will most likely have made it before the switch; its presence says nothing. Only without a data folder (Claude Code before 2.1.78, or `SECURITY_WARNINGS_STATE_DIR` set) would the install go to `~/.claude/security/`. Task 14 looks for `agent-sdk-*` inside both.
   - Size: the script's comments say "a few hundred MB", and "about 450 MB" for the installs of versions before 2.0.24. Task 14 measures it.
   - The hook runs in the background: it first prints `{"async": true, "asyncTimeout": 180000}`, and the session does not wait for it. pip gets 120 s, the hook 180 s.
   - A failed install is tried again after 10 minutes, the wait doubling after each failure up to 4 hours; after an hour when pip ran out of time; after a day when the build was killed (the README's install line). Deleting `agent-sdk-venv.failed`, `agent-sdk-venv.timeout` and `agent-sdk-venv.cooldown` in that folder lets the next session try again.
   - The script's own comment says Claude Code stops an unfinished SessionStart hook when a print run (`claude -p`) ends. The probe of Task 14, step 3 is such a run, and it ends after one short answer. So the install may be cut short there, and if that is recorded as a kill, the next try waits a day. Task 14, step 3 waits at most 4 minutes after the probe, then reports what it finds.
   - The new hooks also add a model review of the diff at Stop, and an agentic review after `git commit` and `git push`. Both send the changed code to a model.
   - The install is skipped when `llm_reviews_switched_off()` (`hooks/_base.py`) is true, that is when one of these holds: `SECURITY_GUIDANCE_DISABLE` is 1, true, yes or on; `ENABLE_SECURITY_REMINDER=0`; `ENABLE_CODE_SECURITY_REVIEW=0`; or both `ENABLE_STOP_REVIEW=0` and `ENABLE_COMMIT_REVIEW=0`. One of the last two alone, or `ENABLE_KEY_SCAN=0`, does not skip it. The README's table lists five switches and leaves out `ENABLE_SECURITY_REMINDER`. Task 7, step 6 prints the lines that decide this.
   - This conflicts with the user's rule "Python packages go in the project flake as derivations, never in a virtualenv or via pip". See "Spec conflicts".
2. **The ralph-loop patch stays** (fact 5). Nothing changes, and Task 9 runs the patch test again on the new source.

## Spec conflicts

1. **A possible conflict, for the user at Task 8.**
   - Decision 3 makes the 11 Anthropic plugins share one input and move together, and step 2 moves that input to its head.
   - That head's security-guidance installs a virtualenv with pip (finding 1), which goes against the user's rule.
   - This plan does not resolve the conflict. At Task 8 the user either goes on with the versions as they are, or stops, and the lock goes back.
   - Any other choice changes the spec: for example, keeping security-guidance at its old revision, setting its switches, or leaving it out. The spec must then be amended and approved first.

There is no other conflict. These are additions, and none changes a decision:
- the report lists hooks and MCP servers as well as skill names;
- the citation check also reads the two plan headers and the user's five own skills;
- the heads are read from GitHub, independently of the lock, and the lock is checked against them;
- the NAR hash of every fetched tree is checked against the lock;
- after the switch, the `claude plugin details` inventories are compared with phase 1's;
- the session check requires every name, not just one per plugin (`probe-session-skills.sh --require`);
- the report waits for the user's decision (Task 8) before the lock is committed.

## Choices

1. **Plugin folders come by revision from `builtins.fetchTree`.**
   - Not from the marketplace cache: phase 1 uninstalled it.
   - Not from the built generation: that is what is being checked.
   - `upstream.sh trees` writes a map, and the map is the reference for every later reading and comparison.
2. **Component names are read from the files** (`plugin-tree.sh`), the way Claude Code finds them in a folder whose manifest sets no component paths. The reader refuses a manifest that does set them. A new session (Task 14) then checks the names against what Claude Code itself shows.
3. **`compare-plugins.sh` gains `mapped`.** This is the reference mode that choice 5 of the phase 1 plan foresaw. Each linked plugin is compared with its folder in the map, and ralph-loop's two scripts are compared as patched.
4. **`probe-session-skills.sh` gains `--require FILE`.** The session must show every name that `plugin-tree.sh session-names` lists, not just one per plugin.
5. **Task 12 has one pkexec prompt** for both the backup and the update, joined by `&&`, so the update never runs without the backup.

## File structure (dothome)

| File | Role |
|---|---|
| `scripts/upstream.sh` | Create. The inputs' upstream heads and tags (git ls-remote); their plugin folders at the locked revisions (fetchTree, NAR hash checked), written as a map. |
| `scripts/plugin-tree.sh` | Create. A plugin folder's components; what changed between two maps; the names a session should show; whether cited `PLUGIN:NAME`s exist. |
| `scripts/check-plugin-sources.sh` | Create. Layout (self-contained, named as configured, marketplace entry); minimum Claude Code version; the first line of a file. |
| `scripts/lib/common.sh` | Modify: add `read_map`. |
| `scripts/compare-plugins.sh` | Modify: add `mapped`. |
| `scripts/probe-session-skills.sh` | Modify: add `--require`. |
| `flake.lock` | Modify: the three inputs move. |

Unchanged: `flake.nix`, `claude-code.nix`, `claude-code/ralph-loop.nix`, and every other phase 1 script.

Outside dothome, in Task 12 only: `/etc/nixos/flake.lock`, backed up as `flake.lock.bak-claude2`.

Records, in `$M/reference/phase-2/`. No script overwrites one: each refuses an output that exists.
- `dothome-flake.lock.before` and `etc-flake.lock.before`;
- `heads.txt`;
- `trees-old.map` and `trees-new.map`;
- `session-names-old.txt`, `session-names-new.txt` and `plan-headers.txt`;
- `probe-before-update.jsonl` and `probe-after-switch.jsonl`;
- `details-skills-dir/`.

Builds go to `$M/builds/phase-2-local` and `$M/builds/phase-2-system`; the log is `$M/phase-2.log`; plants and other throwaway files go in `$M/work/p2-*`.

## Rules for every task

1. **Shell.** The Bash tool runs zsh.
   - Start each block with the variables it uses, and quote every expansion.
   - zsh does not split an unquoted `$var`. A list of arguments is built as an array, `revs+=(--rev "$l")`, and passed as `"${revs[@]}"`.
   - Never name a variable `path`: in zsh it is the `PATH` array.
   - Write `"${REV}:path"` with the braces.
   - In this harness `grep` is ugrep. Counts use `grep -c` on one file at a time.
2. **Logging.** Every check runs as `scripts/run-check.sh "$L" "<label>" [--expect N] -- <check>`.
   - A red run or a control states the status it must give with `--expect`: 1 for FAIL, 2 for COULD NOT RUN, and 127 for a script that does not exist yet (bash's status for a missing command, which run-check prints as `COULD NOT RUN (unexpected status)`).
   - run-check then exits 0 when the outcome is as expected, and 1 with `NOT AS EXPECTED` otherwise.
3. **Stopping.** These outcomes stop the work and go to the user, with the log's last block:
   - FAIL where PASS was expected;
   - COULD NOT RUN;
   - NOT AS EXPECTED;
   - a missing outcome line.
   Nothing is retried until it turns green.
4. **Heavy jobs.** Every `nix build` other than a fetch runs under `/home/francois/.claude/skills/heavy-jobs/heavy-job run …` with `--uses cpu`, and the wrapper comes outermost.
   - First run `heavy-job status` and `ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15`.
   - Jobs with an ETA under 30 minutes run with Bash `run_in_background: true`.
   - Longer jobs run with `--detach --log <file>`, and then a background watcher on the wrapper's PID: `while kill -0 <PID> 2>/dev/null; do sleep 60; done; tail -n 5 <log>`. Also read the log directly about every 10 minutes: a watcher's silence is not a result.
   - The job's outcome is the wrapper's last line, `heavy-job: done, status N`, plus run-check's `outcome:` line.
   - Add `--session <name>` if the running session has a name.
5. **Secrets.** Never print `~/.claude/settings.json`, nor any `/etc/nixos` file. `/etc/nixos/flake.lock` is compared with `cmp`, and read only through `check-lock-pins.sh`.
6. **Commits.**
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
2. Nothing before `porcelain-end`.
3. "HEAD descends from the phase 1 build …".
4. "this plan's last commit: <sha> docs: …"; NONE means this plan is not committed. Then the last 5 commits, for the report. This plan was committed before phase 1 ran, so phase 1's commits may come after it; the order does not matter.
5. `drwx------` for `$M`, then `14`, then `14`.
6. heavy-job: no holder, or a holder whose job is waited for.
7. At least 50 GB available on both.

Anything else stops the work.

- [ ] **Step 2: The records folder and the log**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration; P2=$M/reference/phase-2; L=$M/phase-2.log
if [ -e "$P2" ] || [ -e "$L" ]; then echo "STOP: $P2 or $L exists already; ask the user"; else
  mkdir -m 700 "$P2"
  { echo "Phase 2 log, the latest plugin versions. Started $(date -Is)."; echo "dothome HEAD $(git -C /home/francois/Devel/nix/dothome rev-parse HEAD)"; } > "$L"
  ls -ld "$P2"; cat "$L"
fi
```
Expected: `drwx------` for `$P2`, and the log's two lines. A STOP goes to the user: the folder is never reused silently.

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

- [ ] **Step 5: Report to the user, and wait for the go-ahead for Task 1**

### Task 1: `scripts/upstream.sh`: heads, tags and trees

**Files:**
- Create: `scripts/upstream.sh`

- [ ] **Step 1: Red: the script does not exist yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "red: upstream.sh does not exist yet" --expect 127 -- "$R/scripts/upstream.sh" heads "$R/flake.lock" "$M/work/p2-heads-red.txt" superpowers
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
source "$(dirname "$0")/lib/common.sh"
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
  [ "${#NAMES[@]}" -gt 0 ] || could_not_run "no plugin name given"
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
"$R/scripts/run-check.sh" "$L" "control: an input the lock does not have" --expect 2 -- "$U" heads "$B4" "$M/work/p2-heads-none.txt" no-such-input
"$R/scripts/run-check.sh" "$L" "control: a repository that asks for credentials stops at once, with no prompt" --expect 2 -- "$U" heads "$M/work/p2-lock-bad-owner.json" "$M/work/p2-heads-none.txt" superpowers
"$R/scripts/run-check.sh" "$L" "control: heads never overwrites its output" --expect 2 -- "$U" heads "$B4" "$M/work/p2-heads-control.txt" superpowers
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
"$R/scripts/run-check.sh" "$L" "control: a NAR hash that differs from the lock" --expect 1 -- "$U" trees "$M/work/p2-lock-bad-nar.json" "$M/work/p2-map-none.map" superpowers
"$R/scripts/run-check.sh" "$L" "control: a plugin folder that does not exist" --expect 1 -- "$U" trees "$B4" "$M/work/p2-map-none.map" code-review no-such-plugin
"$R/scripts/run-check.sh" "$L" "control: trees never overwrites a map" --expect 2 -- "$U" trees "$B4" "$P2/trees-old.map" code-review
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
rm "$M/work/p2-heads-control.txt" "$M/work/p2-lock-bad-owner.json" "$M/work/p2-lock-tagged-rev.json" "$M/work/p2-lock-bad-nar.json"
git -C "$R" add scripts/upstream.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: upstream.sh, the plugin inputs' upstream heads, tags and trees

Reads each input's upstream head and tags with git ls-remote, with every credential prompt switched off, and fetches
the plugin folders at the locked revisions with builtins.fetchTree, checking each NAR hash against the lock.
Phase 2 of the Claude Code plugins plan.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
```
Expected: `create mode 100755 scripts/upstream.sh`, then the commit line.

- [ ] **Step 7: Report to the user, and wait for the go-ahead for Task 2**

### Task 2: `read_map`, and `scripts/plugin-tree.sh`: what a plugin folder offers, and what changed

**Files:**
- Modify: `scripts/lib/common.sh` (add `read_map` at the end)
- Create: `scripts/plugin-tree.sh`

- [ ] **Step 1: Red: the script does not exist yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "red: plugin-tree.sh does not exist yet" --expect 127 -- "$R/scripts/plugin-tree.sh" changes "$M/reference/phase-2/trees-old.map" "$M/reference/phase-2/trees-old.map"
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
```
Expected: `syntax ok`, then PASS.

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
source "$(dirname "$0")/lib/common.sh"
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

[ $# -ge 1 ] || could_not_run "usage: plugin-tree.sh names|changes|session-names|cited ... (see the head of this script)"
sub=$1
shift
case $sub in
  names) cmd_names "$@" ;;
  changes) cmd_changes "$@" ;;
  session-names) cmd_session_names "$@" ;;
  cited) cmd_cited "$@" ;;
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
"$R/scripts/run-check.sh" "$L" "control: a manifest with its own component paths is refused" --expect 2 -- "$T" names "$M/work/p2-tree-plant"
"$R/scripts/run-check.sh" "$L" "control: a folder without a manifest is refused" --expect 2 -- "$T" names "$M/work"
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
"$R/scripts/run-check.sh" "$L" "control: a removed skill and an added one are reported" --expect 1 -- "$T" changes "$P2/trees-old.map" "$M/work/p2-plant.map"
head -n 13 "$P2/trees-old.map" > "$M/work/p2-short.map"
"$R/scripts/run-check.sh" "$L" "control: two maps of different plugins are refused" --expect 2 -- "$T" changes "$P2/trees-old.map" "$M/work/p2-short.map"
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
"$R/scripts/run-check.sh" "$L" "control: session-names never overwrites its output" --expect 2 -- "$T" session-names "$P2/trees-old.map" "$P2/session-names-old.txt"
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
"$R/scripts/run-check.sh" "$L" "control: a cited name that does not exist is reported" --expect 1 -- "$T" cited "$P2/trees-old.map" "$M/work/p2-cited-plant.md"
"$R/scripts/run-check.sh" "$L" "control: a file that cannot be read" --expect 2 -- "$T" cited "$P2/trees-old.map" /nonexistent-p2-file
```
Expected:
1. "ok: superpowers:writing-plans", then PASS "3 citation(s) of 1 name(s), all present".
2. Three lines, then FAIL "1 of 3 cited name(s) missing", then `as expected`:
   - "ok: hookify:writing-hookify-rules", a front-matter name;
   - "NOT FOUND: superpowers:no-such-skill, cited in …/p2-cited-plant.md", with no final dot: the sentence's dot is not part of the name;
   - "ok: superpowers:writing-plans".
3. COULD NOT RUN "cannot read /nonexistent-p2-file", then `as expected`.

- [ ] **Step 8: Clean up the plants, and commit**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
rm -r "$M/work/p2-tree-plant" "$M/work/p2-sp-plant"; rm "$M/work/p2-plant.map" "$M/work/p2-short.map" "$M/work/p2-cited-plant.md"
git -C "$R" add scripts/lib/common.sh scripts/plugin-tree.sh
git -C "$R" diff --cached --summary; git -C "$R" diff --cached --numstat -- scripts/lib/common.sh
git -C "$R" commit -m "scripts: plugin-tree.sh, and read_map in common.sh

plugin-tree.sh reads a plugin folder's skills, commands, agents, hooks and MCP servers from its files, reports what
changed between two maps of plugin folders, writes the names a session should show, and checks that cited
PLUGIN:NAMEs exist. read_map reads the map files upstream.sh writes. Phase 2 of the Claude Code plugins plan.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
```
Expected:
1. `create mode 100755 scripts/plugin-tree.sh`, and no `mode change` line.
2. For `common.sh`, only added lines: `16	0	scripts/lib/common.sh`.

- [ ] **Step 9: Report to the user, and wait for the go-ahead for Task 3**

### Task 3: `scripts/check-plugin-sources.sh`: layout, minimum Claude Code version, first lines

**Files:**
- Create: `scripts/check-plugin-sources.sh`

- [ ] **Step 1: Red: the script does not exist yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "red: check-plugin-sources.sh does not exist yet" --expect 127 -- "$R/scripts/check-plugin-sources.sh" layout "$M/reference/phase-2/trees-old.map"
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
source "$(dirname "$0")/lib/common.sh"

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

[ $# -ge 1 ] || could_not_run "usage: check-plugin-sources.sh layout|engines|first-line ... (see the head of this script)"
sub=$1
shift
case $sub in
  layout) cmd_layout "$@" ;;
  engines) cmd_engines "$@" ;;
  first-line) cmd_first_line "$@" ;;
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
"$R/scripts/run-check.sh" "$L" "control: five planted layout defects are reported" --expect 1 -- "$S" layout "$M/work/p2-layout-plant.map"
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
"$R/scripts/run-check.sh" "$L" "control: a plugin that asks for a newer Claude Code" --expect 1 -- "$S" engines "$M/work/p2-engines-plant.map" 2.1.337
nix run --inputs-from "$R" nixpkgs#jq -- '.engines = {"claude-code": ">=2.1.337"}' "$CR_OLD/.claude-plugin/plugin.json" > "$J"
"$R/scripts/run-check.sh" "$L" "control: a plugin that asks for exactly this Claude Code" -- "$S" engines "$M/work/p2-engines-plant.map" 2.1.337
nix run --inputs-from "$R" nixpkgs#jq -- '.engines = {"claude-code": "^2.1.0"}' "$CR_OLD/.claude-plugin/plugin.json" > "$J"
"$R/scripts/run-check.sh" "$L" "control: a version range this check cannot read goes to a person" --expect 2 -- "$S" engines "$M/work/p2-engines-plant.map" 2.1.337
cp "$CR_OLD/.claude-plugin/plugin.json" "$J"
sed -i '1a engines: claude-code >=2.1.0' "$EP/code-review/commands/code-review.md"
head -n 3 "$EP/code-review/commands/code-review.md"
"$R/scripts/run-check.sh" "$L" "control: an engines line in front matter goes to a person" --expect 2 -- "$S" engines "$M/work/p2-engines-plant.map" 2.1.337
"$R/scripts/run-check.sh" "$L" "control: a VERSION that is not a version" --expect 2 -- "$S" engines "$M/work/p2-engines-plant.map" 2.1.x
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
"$R/scripts/run-check.sh" "$L" "control: a carriage return at the end of line 1 is a difference" --expect 1 -- "$S" first-line "$M/work/p2-crlf.sh" '#!/bin/bash'
"$R/scripts/run-check.sh" "$L" "control: another interpreter line is a difference" --expect 1 -- "$S" first-line "$M/work/p2-env.sh" '#!/bin/bash'
"$R/scripts/run-check.sh" "$L" "control: a missing file" --expect 2 -- "$S" first-line "$M/work/p2-no-such-file.sh" '#!/bin/bash'
```
Expected:
1. PASS "line 1 of …/hooks/stop-hook.sh is exactly #!/bin/bash".
2. FAIL "line 1 of …/p2-crlf.sh is $'#!/bin/bash\r', not exactly #!/bin/bash", then `as expected`.
3. FAIL naming the line it found (`#!/usr/bin/env bash`, quoted by `printf %q`), then `as expected`.
4. COULD NOT RUN "cannot read …/p2-no-such-file.sh", then `as expected`.

- [ ] **Step 6: Clean up the plants, and commit**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
rm -r "$M/work/p2-layout-plant" "$M/work/p2-engines-plant"; rm "$M/work/p2-layout-plant.map" "$M/work/p2-engines-plant.map" "$M/work/p2-crlf.sh" "$M/work/p2-env.sh"
git -C "$R" add scripts/check-plugin-sources.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: check-plugin-sources.sh, plugin layout, Claude Code version and first lines

Checks, before any build, that each plugin folder is self-contained and named as configured (with its marketplace
entry), that no plugin asks for a newer Claude Code, and the first line of a script. Phase 2 of the Claude Code
plugins plan.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
```
Expected: `create mode 100755 scripts/check-plugin-sources.sh`, then the commit line.

- [ ] **Step 7: Report to the user, and wait for the go-ahead for Task 4**

### Task 4: `compare-plugins.sh mapped`: linked plugins against the folders of a map

**Files:**
- Modify: `scripts/compare-plugins.sh` (its header comment, and its dispatcher at the end)

- [ ] **Step 1: Red: there is no `mapped` mode yet**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
"$R/scripts/run-check.sh" "$L" "red: compare-plugins.sh has no mapped mode yet" --expect 2 -- "$R/scripts/compare-plugins.sh" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" "@$D"
```
Expected: COULD NOT RUN "unknown subcommand mapped", then `as expected`.

- [ ] **Step 2: Add `mapped`, with two edits**

Edit A, in the header comment. Replace:
```bash
#     Each NAME: DIR/NAME (a linked plugin) against the single version folder under the cache's NAME/. The NAMEs
#     (taken from the configuration) must be exactly the cache's plugins minus the --exclude-cache ones.
source "$(dirname "$0")/lib/common.sh"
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
source "$(dirname "$0")/lib/common.sh"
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
  [ "${#NAMES[@]}" -gt 0 ] || could_not_run "no plugin name given"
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
"$R/scripts/run-check.sh" "$L" "mapped: the live plugin links equal phase 1's folders, ralph-loop's two scripts patched" -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" --patched ralph-loop hooks/stop-hook.sh --patched ralph-loop scripts/setup-ralph-loop.sh "@$D"
"$R/scripts/run-check.sh" "$L" "control: without --patched, ralph-loop's two scripts differ" --expect 1 -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" "@$D"
"$R/scripts/run-check.sh" "$L" "control: names that are not the map's are refused" --expect 2 -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" code-review
"$R/scripts/run-check.sh" "$L" "control: --patched for a plugin that is not in the map is refused" --expect 2 -- "$P" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-old.map" --patched no-such-plugin hooks/x.sh "@$D"
```
Expected:
1. Each plugin's tree-mode output, indented, then "NAME: PASS". Then PASS "14 plugins match the folders of …/trees-old.map". This is the state phase 1 compared with the cache copies, now compared with the fetched trees.
2. Under ralph-loop, exactly two difference lines: "content differs: hooks/stop-hook.sh" and "content differs: scripts/setup-ralph-loop.sh". Then "ralph-loop: FAIL"; the 13 others PASS. Then FAIL "1 problem(s) among 14 plugins", then `as expected`. Any other difference line goes to the user.
3. 13 lines "in the map, not given: …", then COULD NOT RUN "the names given are not the names of …", then `as expected`.
4. COULD NOT RUN "--patched names no-such-plugin, which is not in …", then `as expected`.

- [ ] **Step 4: Commit**

```bash
R=/home/francois/Devel/nix/dothome
git -C "$R" add scripts/compare-plugins.sh
git -C "$R" diff --cached --summary; git -C "$R" diff --cached --numstat -- scripts/compare-plugins.sh
git -C "$R" commit -m "scripts: compare-plugins.sh mapped, linked plugins against the folders of a map

Compares each linked plugin with its folder in a map written by upstream.sh trees, ralph-loop's patched scripts as
tree mode does. Phase 2 of the Claude Code plugins plan.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
```
Expected:
1. No `mode change` line.
2. One removed line (the old usage line); the rest are added lines.

- [ ] **Step 5: Report to the user, and wait for the go-ahead for Task 5**

---

### Task 5: `probe-session-skills.sh --require`: every name, in a new session

**Files:**
- Modify: `scripts/probe-session-skills.sh` (its usage comment, its option parsing, and one block before the verdict)

- [ ] **Step 1: Red: there is no `--require` yet (no session is started)**

`--reuse` comes first, so the current script only reads a file. It takes `--require` as its output file, finds none, and stops without starting a session.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
"$R/scripts/run-check.sh" "$L" "red: probe-session-skills.sh has no --require yet" --expect 2 -- "$R/scripts/probe-session-skills.sh" --reuse --require "$P2/session-names-old.txt" "$M/work/p2-no-probe.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
```
Expected: COULD NOT RUN "--reuse: no output at --require", then `as expected`.

- [ ] **Step 2: Add `--require`, with three edits**

Edit A, the usage comment. Replace:
```bash
# Usage: probe-session-skills.sh [--reuse] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE...
```
with:
```bash
# Usage: probe-session-skills.sh [--reuse] [--require FILE] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE...
#   --require FILE one line per name the session must show, "KIND NAME[|ALIAS]..." (plugin-tree.sh session-names): one
#                  of the alternatives among the session's skills and slash commands for KIND skill or command, among
#                  its agents for KIND agent.
```

Edit B, the option parsing. Replace:
```bash
reuse=no
if [ "${1:-}" = --reuse ]; then reuse=yes; shift; fi
[ $# -ge 5 ] || could_not_run "usage: probe-session-skills.sh [--reuse] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE..."
```
with:
```bash
reuse=no require=""
while [ $# -gt 0 ]; do
  case $1 in
    --reuse) reuse=yes; shift ;;
    --require) [ $# -ge 2 ] || could_not_run "--require needs a file"; require=$2; shift 2 ;;
    *) break ;;
  esac
done
[ $# -ge 5 ] || could_not_run "usage: probe-session-skills.sh [--reuse] [--require FILE] OUT_FILE REF_DIR REF_MARKETPLACE EXPECTED_ROOT NAME|@FILE..."
if [ -n "$require" ] && [ ! -s "$require" ]; then could_not_run "--require: no line in $require"; fi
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
note=""
if [ "$has_paths" != true ]; then note=" (NOTE: the init message lists no plugin folders, so where each plugin came from was NOT checked)"; fi
```

Then:
```bash
R=/home/francois/Devel/nix/dothome
bash -n "$R/scripts/probe-session-skills.sh" && echo "syntax ok"
```
Expected: `syntax ok`.

- [ ] **Step 3: A new session before the update shows all 68 names; controls on its saved output**

The first check starts one headless session: one short model call.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt; PR=$R/scripts/probe-session-skills.sh
"$R/scripts/run-check.sh" "$L" "before the update: a new session shows every name of the 14 plugins" -- "$PR" --require "$P2/session-names-old.txt" "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
printf '%s %s:%s\n' skill superpowers brainstorming skill superpowers no-such-planted-skill agent huggingface-skills AGENTS > "$M/work/p2-require-plant.txt"
"$R/scripts/run-check.sh" "$L" "control: a required name the session does not show" --expect 1 -- "$PR" --reuse --require "$M/work/p2-require-plant.txt" "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
printf 'skill\n' > "$M/work/p2-require-bad.txt"
"$R/scripts/run-check.sh" "$L" "control: a malformed requirement line" --expect 2 -- "$PR" --reuse --require "$M/work/p2-require-bad.txt" "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
"$R/scripts/run-check.sh" "$L" "regression: without --require the probe reads the session as before" -- "$PR" --reuse "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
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

- [ ] **Step 4: Clean up, and commit**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
rm "$M/work/p2-require-plant.txt" "$M/work/p2-require-bad.txt"
git -C "$R" add scripts/probe-session-skills.sh
git -C "$R" diff --cached --summary
git -C "$R" commit -m "scripts: probe-session-skills.sh --require, every name in a new session

With --require FILE (from plugin-tree.sh session-names), the session must show every listed skill, command and
agent, under its folder or front-matter name. Phase 2 of the Claude Code plugins plan.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
```
Expected: no `mode change` line, then the commit line.

- [ ] **Step 5: Report to the user, and wait for the go-ahead for Task 6**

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
"$R/scripts/run-check.sh" "$L" "red: the lock is not at the upstream heads yet" --expect 1 -- "$R/scripts/check-lock-pins.sh" "$R/flake.lock" "${revs[@]}" --rev claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011 --unpinned superpowers --unpinned claude-plugins-official --unpinned huggingface-skills --not-flake superpowers --not-flake claude-plugins-official --not-flake huggingface-skills --same claude-code/nixpkgs=nixpkgs --unchanged-since "$P2/dothome-flake.lock.before" --except superpowers --except claude-plugins-official --except huggingface-skills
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

Run the exact commands of step 3 without `--expect 1`, labelled `item 1: the lock at the upstream heads, Claude Code unchanged`.

Expected: PASS, with 12 expectations: the four `--rev`, the three `--unpinned`, the three `--not-flake`, the `--same`, and the `--unchanged-since`. The `--except` options belong to `--unchanged-since` and are not counted.

- [ ] **Step 6: The release tags of the new revisions**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
"$R/scripts/run-check.sh" "$L" "item 1: the release tags of the new revisions" -- "$R/scripts/upstream.sh" tags "$R/flake.lock" superpowers claude-plugins-official huggingface-skills
```
Expected: "superpowers: … at 522986da…: v7.1.0 (…)", then "no tag" for the other two, then PASS.

- [ ] **Step 7: Report to the user, and wait for the go-ahead for Task 7**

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
"$R/scripts/run-check.sh" "$L" "item 2: what changed in each plugin" --expect 1 -- "$R/scripts/plugin-tree.sh" changes "$P2/trees-old.map" "$P2/trees-new.map"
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

- [ ] **Step 5: Layout, Claude Code version, and ralph-loop's two scripts**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; S=$R/scripts/check-plugin-sources.sh
"$R/scripts/run-check.sh" "$L" "item 2: the new plugin folders are self-contained and named as configured" -- "$S" layout "$P2/trees-new.map"
"$R/scripts/run-check.sh" "$L" "item 2: no plugin asks for a Claude Code newer than 2.1.337" -- "$S" engines "$P2/trees-new.map" 2.1.337
RL_NEW=$(awk '$1 == "ralph-loop" { print $2 }' "$P2/trees-new.map")
"$R/scripts/run-check.sh" "$L" "item 2: ralph-loop's Stop hook still starts with the line the patch expects" -- "$S" first-line "$RL_NEW/hooks/stop-hook.sh" '#!/bin/bash'
"$R/scripts/run-check.sh" "$L" "item 2: ralph-loop's setup script still starts with the line the patch expects" -- "$S" first-line "$RL_NEW/scripts/setup-ralph-loop.sh" '#!/bin/bash'
grep -n -F 'setup-ralph-loop.sh' "$RL_NEW/commands/ralph-loop.md"
grep -n -F 'stop-hook.sh' "$RL_NEW/hooks/hooks.json"
```
Expected:
1. PASS "14 plugin folder(s) self-contained and named as configured (12 marketplace entries read)". An `engines` key on a marketplace entry would show here, as "its marketplace entry also sets: engines", since an entry may carry only description keys. Item 2 reads the manifests and the front matter.
2. 14 "ok" lines and two information lines, the `compatibility:` lines of `skills/hf-cli` and `skills/transformers-js`. Then PASS.
3. PASS. 4. PASS.
5. The command file runs `${CLAUDE_PLUGIN_ROOT}/scripts/setup-ralph-loop.sh` by its path, not through `bash`, so the patch is still needed.
6. The hook runs `bash "${CLAUDE_PLUGIN_ROOT}/hooks/stop-hook.sh"`.

- [ ] **Step 6: Read what security-guidance's new hooks do (finding 1)**

```bash
P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
SG_NEW=$(awk '$1 == "security-guidance" { print $2 }' "$P2/trees-new.map"); H=$SG_NEW/hooks
echo "files: $(find "$SG_NEW" -type f | wc -l), under tests/: $(find "$SG_NEW/tests" -type f | wc -l)"; find "$H" -type f -printf '%f\n' | LC_ALL=C sort | tr '\n' ' '; echo
sed -n '/^def agent_sdk_dir/,/^def agent_sdk_site_dirs/p' "$H/_base.py"
grep -n -E 'few hundred MB|about 450 MB|unfinished SessionStart|if llm_reviews_switched_off|venv = state_dir / "agent-sdk-venv"|/ "agent-sdk-libs"|^_PIP_TIMEOUT_SEC|^SIGNAL_KILL_COOLDOWN_SEC|"async": True' "$H/ensure_agent_sdk.py"
grep -n -E 'ensure_agent_sdk|"timeout": 180' "$H/hooks.json"
grep -n -E '^for cmd in' "$H/sg-python.sh"
grep -F -- '- The first session installs the Agent SDK' "$SG_NEW/README.md"
grep -E '^\| `(SECURITY_GUIDANCE_DISABLE|ENABLE_)' "$SG_NEW/README.md"
for p in python3.13 python3.12 python3.11 python3.10 python3; do printf '%s: %s\n' "$p" "$(command -v "$p" || echo absent)"; done
python3 -c 'import importlib.util, sys; print(sys.version.split()[0], "claude_agent_sdk present:", importlib.util.find_spec("claude_agent_sdk") is not None)'
```
Expected:
1. `files: 131, under tests/: 110`, then one line with the 17 file names of `hooks/`, among them `_base.py`, `ensure_agent_sdk.py` and `sg-python.sh`.
2. `agent_sdk_dir()` and `llm_reviews_switched_off()` from `_base.py`, whole: 31 lines, ending with the next `def` line.
3. In `ensure_agent_sdk.py`, 9 lines, in this order: the cooldown of a day (`24 * 3600`), the `agent-sdk-libs` folder, the comment on a print run that stops an unfinished SessionStart hook, the pip time-out of 120 s, "about 450 MB" for versions before 2.0.24, "a few hundred MB", the skip when the reviews are off, the `agent-sdk-venv` folder, and the line that prints `{"async": True, "asyncTimeout": 180000}`.
4. In `hooks.json`: the SessionStart command and its `"timeout": 180`.
5. In `sg-python.sh`: 5 `for cmd in` lines; the first tries `python3.13` down to `python3.10`.
6. From the README: the install line (the data folder, the retries, the markers), then the 6 switch rows of its table.
7. `python3.13` to `python3.10`: absent; `python3`: `/etc/profiles/per-user/francois/bin/python3`.
8. `3.14.10 claude_agent_sdk present: False`.

If any of these differs, the report says how, next to finding 1. The report gives finding 1 in words, with these lines after it as its evidence.

- [ ] **Step 7: Red runs of the after-switch checks, with no model call**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
"$R/scripts/run-check.sh" "$L" "red: the session before the update does not show the new names" --expect 1 -- "$R/scripts/probe-session-skills.sh" --reuse --require "$P2/session-names-new.txt" "$P2/probe-before-update.jsonl" "$M/reference/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
"$R/scripts/run-check.sh" "$L" "red: the live plugin links are not the new folders yet" --expect 1 -- "$R/scripts/compare-plugins.sh" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-new.map" --patched ralph-loop hooks/stop-hook.sh --patched ralph-loop scripts/setup-ralph-loop.sh "@$D"
```
Expected:
1. 16 WRONG lines, then "required names: 69, shown: 53", then FAIL, then `as expected`.
   - The 16 are `skill superpowers:diagnosing-superpowers` and 15 of the 16 new huggingface-skills skills.
   - `transformers-js` is not among them, because the old session already shows that name, as the front-matter name of `transformers.js`.
   - If there are 17 WRONG lines, the old session showed only the folder name. Report it; it is not a stop.
2. FAIL "12 problem(s) among 14 plugins", then `as expected`.
   - The 12 that FAIL: the six whose components changed (superpowers, huggingface-skills, security-guidance, explanatory-output-style, hookify and ralph-loop), and the six of fact 6 whose files changed under the same names (claude-code-setup, code-review, commit-commands, plugin-dev, pr-review-toolkit and skill-creator), each with its difference lines.
   - claude-md-management and code-simplifier PASS: their files are the same at both revisions.
   - Another split goes into the report as it is; it is not a stop.

- [ ] **Step 8: Write the report for Task 8**

---

### Task 8: The report, and the user's decision (spec item 2). **GATE: the user decides**

- [ ] **Step 1: Report to the user, in this order**

1. The new revisions and their tags (Task 6).
2. What changed in each plugin (Task 7, step 2), in short sentences, including the six plugins whose files changed under the same component names (fact 6).
3. Citations: all present (Task 7, step 4).
4. Layout, Claude Code version and ralph-loop's first lines: as required (Task 7, step 5).
5. Finding 1, security-guidance, with the lines read in Task 7, step 6, and its conflict with the user's rule against virtualenvs and pip.
6. What the switch is expected to change: the two red runs of Task 7, step 7.

Then ask: "Go on with these versions, or stop?"
- **Go on:** Task 9 commits the lock.
- **Stop:** step 2 below.
- **Anything else** changes the spec. Examples: keep security-guidance at its old revision, set its switches in the configuration, leave it out, or pin another revision. The work stops here until the spec is amended and approved, and then this plan is revised.

- [ ] **Step 2: Only if the user chose to stop: put the lock back**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2
git -C "$R" checkout -- flake.lock
cmp "$P2/dothome-flake.lock.before" "$R/flake.lock" && echo "the lock is back"
git -C "$R" status --porcelain; echo "porcelain-end"
echo "Phase 2 stopped at the report gate $(date -Is)" >> "$L"
```
Expected: "the lock is back", and nothing before `porcelain-end`.

### Task 9: Commit the lock; evaluation and the patch test (spec item 3)

Only after the user chose "go on" at Task 8.

**Files:**
- Modify: `flake.lock` (commit)

- [ ] **Step 1: Commit the lock**

If Task 6 found other heads or tags, correct the sentence about the tag before committing.
```bash
R=/home/francois/Devel/nix/dothome; P2=/home/francois/.local/state/claude-code-plugins-migration/reference/phase-2
git -C "$R" status --porcelain
git -C "$R" add flake.lock
git -C "$R" diff --cached --stat
heads=$(sed 's/=/ /' "$P2/heads.txt")
git -C "$R" commit -m "flake.lock: superpowers, claude-plugins-official and huggingface-skills to their upstream heads

Claude Code stays at 1d5632bc (2.1.337). The new revisions:
$heads

superpowers is its tag v7.1.0. What changed was read and reported before this commit, and the user chose to go on
(phase 2 plan, Tasks 7 and 8).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01DKA2vCJMxBx8azv1a1KHz2"
git -C "$R" log -1 --format=%B
```
Expected:
1. ` M flake.lock` only.
2. The stat names `flake.lock` only.
3. The message, with the three `INPUT REV` lines.

- [ ] **Step 2: Both standalone configurations evaluate, with the same 14 plugins**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "item 3: fcaddet evaluates with the updated plugins" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.fcaddet.config" "$CC" --names-out "$M/work/p2-declared-fcaddet.txt"
"$R/scripts/run-check.sh" "$L" "item 3: f_caddet evaluates with the updated plugins" -- "$R/scripts/check-claude-install.sh" hm-eval "git+file://$R#homeConfigurations.f_caddet.config" "$CC" --names-out "$M/work/p2-declared-f_caddet.txt"
cmp "$D" "$M/work/p2-declared-fcaddet.txt" && cmp "$D" "$M/work/p2-declared-f_caddet.txt" && echo "the same 14 names"
```
Expected: PASS, PASS, then "the same 14 names".

- [ ] **Step 3: The ralph-loop patch test, on the new revision (heavy, in the background)**

The test builds the patch derivation from the committed lock, so it now patches the new revision's two scripts.
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log
/home/francois/.claude/skills/heavy-jobs/heavy-job status; ps -eo pid,etime,pcpu,args --sort=-pcpu | head -15
/home/francois/.claude/skills/heavy-jobs/heavy-job run --what "dothome: ralph-loop patch test on the updated revision" --eta 5 --uses cpu -- "$R/scripts/run-check.sh" "$L" "item 3: the ralph-loop patch test on the updated revision" -- "$R/scripts/test-ralph-loop-patch.sh"
```
Run the second command with Bash `run_in_background: true`.

Expected: PASS, and `heavy-job: done, status 0`.

- [ ] **Step 4: Report to the user, and wait for the go-ahead for Task 10**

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

- [ ] **Step 2: The built system installs Claude Code and the new plugin folders**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337; P=$R/scripts/compare-plugins.sh
"$R/scripts/run-check.sh" "$L" "item 3: the system's home-manager installs Claude Code and the same 14 plugins" -- "$R/scripts/check-claude-install.sh" hm-eval "/etc/nixos#nixosConfigurations.nixos-framework-desktop.config.home-manager.users.francois" "$CC" --names-out "$M/work/p2-declared-system.txt" -- --override-input home-fcaddet "git+file://$R"
cmp "$D" "$M/work/p2-declared-system.txt" && echo "the same 14 names"
"$R/scripts/run-check.sh" "$L" "item 3: Claude Code only from home-manager in the built system" -- "$R/scripts/check-claude-install.sh" toplevel "$(cat "$M/builds/phase-2-local/system.path")" "$CC" francois hm-only
LR="$(cat "$M/builds/phase-2-local/system-hm.path")/home-files/.claude/skills"
"$R/scripts/run-check.sh" "$L" "item 3: the built plugin links equal the new folders, ralph-loop's two scripts patched" -- "$P" mapped --linked-root "$LR" --map "$P2/trees-new.map" --patched ralph-loop hooks/stop-hook.sh --patched ralph-loop scripts/setup-ralph-loop.sh "@$D"
"$R/scripts/run-check.sh" "$L" "control: without --patched, the built ralph-loop's two scripts differ" --expect 1 -- "$P" mapped --linked-root "$LR" --map "$P2/trees-new.map" "@$D"
"$R/scripts/run-check.sh" "$L" "control: the built plugin links are not phase 1's folders" --expect 1 -- "$P" mapped --linked-root "$LR" --map "$P2/trees-old.map" --patched ralph-loop hooks/stop-hook.sh --patched ralph-loop scripts/setup-ralph-loop.sh "@$D"
```
Expected:
1. PASS, then "the same 14 names".
2. PASS. The per-user profile has claude from `5rdrzwnhs…`, and the system profile has none.
3. PASS "14 plugins match the folders of …/trees-new.map".
4. Exactly two "content differs" lines, both under ralph-loop. Then FAIL "1 problem(s) among 14 plugins", then `as expected`.
5. FAIL, then `as expected`. The plugins that FAIL are the ones that failed in the red run of Task 7, step 7.

- [ ] **Step 3: Report to the user, and ask about the push (Task 11)**

---

### Task 11: Push dothome (spec item 3). **GATE: ask first**

- [ ] **Step 1: Ask the user**

Show `git -C "$R" log --oneline origin/master..HEAD`, then ask: "Push dothome's master to GitHub (origin)? It publishes the commits listed, up to `<HEAD sha>`, which is the commit built and checked in Task 10." Push only on a yes.

- [ ] **Step 2: Push, and check that the remote holds the commit that was built**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration
git -C "$R" push origin master
remote=$(git -C "$R" ls-remote origin refs/heads/master | cut -f1); built=$(cat "$M/builds/phase-2-local/commit")
echo "remote $remote"; echo "built  $built"; [ "$remote" = "$built" ] && echo "SAME" || echo "DIFFERENT"
```
Expected: SAME. DIFFERENT stops the work.

Report the push and its check to the user, and wait for the go-ahead before Task 12.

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
"$R/scripts/run-check.sh" "$L" "red: the system lock still has phase 1's dothome" --expect 1 -- "$R/scripts/check-lock-pins.sh" /etc/nixos/flake.lock --rev home-fcaddet="$PUSHED" "${revs[@]}" --rev home-fcaddet/claude-code=1d5632bc351b8adf13b8f04ca828da77ca5a9011 --same home-fcaddet/claude-code/nixpkgs=nixpkgs --absent claude-code --unchanged-since "$P2/etc-flake.lock.before" --except home-fcaddet --except home-fcaddet/superpowers --except home-fcaddet/claude-plugins-official --except home-fcaddet/huggingface-skills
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
"$R/scripts/run-check.sh" "$L" "control: without its PATH line the backup script stops on the missing tool under pkexec's PATH" --expect 2 -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$M/work/etc-lock-backup.no-path.sh" "$S"
"$R/scripts/run-check.sh" "$L" "control: a folder without flake.lock stops the backup script" --expect 2 -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$E" "$M/work/etc-lock-empty"
"$R/scripts/run-check.sh" "$L" "control: the backup script works on a stand-in under pkexec's PATH" -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$E" "$S"
cmp "$S/flake.lock" "$S/flake.lock.bak-claude2" && echo "stand-in backup identical"
"$R/scripts/run-check.sh" "$L" "control: a second run refuses, the backup exists" --expect 2 -- env -i PATH="$SAFE" /run/current-system/sw/bin/bash "$E" "$S"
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

Run the exact commands of step 2 without `--expect 1`, labelled `item 3: the system lock after the update`.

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
"$R/scripts/run-check.sh" "$L" "item 3: the plugin links of the system as locked equal the new folders" -- "$R/scripts/compare-plugins.sh" mapped --linked-root "$(cat "$M/builds/phase-2-system/system-hm.path")/home-files/.claude/skills" --map "$P2/trees-new.map" --patched ralph-loop hooks/stop-hook.sh --patched ralph-loop scripts/setup-ralph-loop.sh "@$D"
echo "local build system:  $(cat "$M/builds/phase-2-local/system.path")"; echo "locked build system: $(cat "$M/builds/phase-2-system/system.path")"
echo "local build home-manager:  $(cat "$M/builds/phase-2-local/system-hm.path")"; echo "locked build home-manager: $(cat "$M/builds/phase-2-system/system-hm.path")"
```
Expected:
1. PASS.
2. PASS.
3. The four paths, for the record.

- [ ] **Step 9: Report to the user, and ask for the switch (Task 13)**

---

### Task 13: The user's switch (spec item 3). **GATE: the user runs it**

- [ ] **Step 1: Ask the user to run, in a terminal:**

`sudo nixos-rebuild switch --flake /etc/nixos#nixos-framework-desktop`

Explain two things:
- Running Claude Code sessions may keep the plugin versions they loaded. New sessions get the new versions.
- In the first new session, security-guidance's SessionStart hook may start installing the SDK in a virtualenv with pip, in the background (finding 1). This plan's first new session should be the probe of Task 14, step 3, which waits for the install at most 4 minutes and reports what it finds. A session the user starts before that may run the install instead; Task 14 reports what is there either way.

Wait for the user to say it is done.

- [ ] **Step 2: The switched system is the one built and checked in Task 12, and home-manager succeeded**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration
cur=$(readlink -f /run/current-system); built=$(cat "$M/builds/phase-2-system/system.path")
echo "current $cur"; echo "built   $built"; [ "$cur" = "$built" ] && echo "SAME" || echo "DIFFERENT"
systemctl show home-manager-francois.service -p Result -p ActiveState -p ExecMainStatus
```
Expected: SAME, and `Result=success` with `ExecMainStatus=0`. Anything else stops the work.

Report both to the user, and wait for the go-ahead before Task 14, whose step 3 starts a session with a model call.

---

### Task 14: A new session shows the skills under their names (spec item 3)

- [ ] **Step 1: Claude Code, the plugin list, the live links and the Stop hook**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
CC=/nix/store/5rdrzwnhsbkvd961jsmzynw48gqx0q2j-claude-code-2.1.337
"$R/scripts/run-check.sh" "$L" "item 3: only the home-manager claude on PATH, version 2.1.337" -- "$R/scripts/check-claude-install.sh" live "$CC" 2.1.337
"$R/scripts/run-check.sh" "$L" "item 3: the plugin list after the switch" -- "$R/scripts/check-plugin-list.sh" after-uninstall "$D"
"$R/scripts/run-check.sh" "$L" "item 3: the live plugin links equal the new folders" -- "$R/scripts/compare-plugins.sh" mapped --linked-root /home/francois/.claude/skills --map "$P2/trees-new.map" --patched ralph-loop hooks/stop-hook.sh --patched ralph-loop scripts/setup-ralph-loop.sh "@$D"
RL_NEW=$(awk '$1 == "ralph-loop" { print $2 }' "$P2/trees-new.map")
"$R/scripts/run-check.sh" "$L" "item 3: the linked ralph-loop Stop hook runs by its path" -- "$R/scripts/test-ralph-stop-hook.sh" /home/francois/.claude/skills/ralph-loop/hooks/stop-hook.sh "$RL_NEW/hooks/stop-hook.sh"
```
Expected:
1. PASS.
2. PASS: the 14 `@skills-dir` entries are enabled, and rust-analyzer-lsp and the builtin are unchanged.
3. PASS. This is the red run of Task 7, step 7, now green.
4. "control: the unpatched hook fails as expected", then PASS.

- [ ] **Step 2: The inventories changed only where the plugins changed**

```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
mkdir "$P2/details-skills-dir"
"$R/scripts/run-check.sh" "$L" "item 3: inventories of the 14 updated plugins" -- "$R/scripts/plugin-details.sh" capture "$P2/details-skills-dir" skills-dir "@$D"
"$R/scripts/run-check.sh" "$L" "item 3: the inventories changed where the plugins' components changed" --expect 1 -- "$R/scripts/plugin-details.sh" compare "$M/reference/details-skills-dir" skills-dir "$P2/details-skills-dir" skills-dir "@$D"
```
Expected:
1. 14 captures, then PASS.
2. "DIFFERENT components" for huggingface-skills, security-guidance and superpowers, and "same components" for the other 11. Then FAIL "3 of 14 plugin(s) differ", then `as expected`.
   - The inventory lists hook events, not hook commands. So explanatory-output-style, hookify and ralph-loop keep the same components.
   - A DIFFERENT for a plugin that Task 7, step 2 reported unchanged goes to the user.

- [ ] **Step 3: A new session shows all 69 names (one short model call)**

Say first: "This starts one new session, with one short model call. Its SessionStart hooks run, so security-guidance's install, if it happens, starts now. After the session, this step waits at most 4 minutes for the install to end."
```bash
R=/home/francois/Devel/nix/dothome; M=/home/francois/.local/state/claude-code-plugins-migration; L=$M/phase-2.log; P2=$M/reference/phase-2; D=$M/reference/declared-plugins.txt
SDK_ROOTS=(/home/francois/.claude/plugins/data /home/francois/.claude/security)
sdk_scan() { find "$@" -maxdepth 2 -name 'agent-sdk-*' 2>/dev/null | LC_ALL=C sort; }
sdk_report() { while IFS= read -r v; do du -sh "$v"; if [ -d "$v" ]; then find "$v" -maxdepth 4 -name 'claude_agent_sdk-*.dist-info' -printf '    SDK installed: %f\n'; fi; done; }
C=$M/work/p2-sdk-control; mkdir -p "$C/data/x-skills-dir/agent-sdk-venv/lib/python3.14/site-packages/claude_agent_sdk-0.0.0.dist-info"; touch "$C/data/x-skills-dir/agent-sdk-venv.cooldown"
echo "control:"; sdk_scan "$C/data" "$C/security" | sdk_report; rm -r "$C"
echo "before:"; sdk_scan "${SDK_ROOTS[@]}" | sdk_report
"$R/scripts/run-check.sh" "$L" "item 3: a new session shows every name of the updated plugins" -- "$R/scripts/probe-session-skills.sh" --require "$P2/session-names-new.txt" "$P2/probe-after-switch.jsonl" "$P2/details-skills-dir" skills-dir /home/francois/.claude/skills "@$D"
echo "session ended $(date +%T)"
timeout 240 bash -c 'while [ -n "$(find "$@" -maxdepth 2 -name agent-sdk-venv.building 2>/dev/null)" ]; do sleep 5; done' wait-sdk "${SDK_ROOTS[@]}"; ws=$?
echo "wait ended $(date +%T), status $ws (0: no build marker left; 124: a build marker is still there)"
echo "after:"; sdk_scan "${SDK_ROOTS[@]}" | sdk_report
```
If the tool refuses a waiting command in the foreground, run the `timeout 240 …` line in the background and go on when it has ended; it cannot last more than 4 minutes.
Expected:
1. `control:`, then three lines: the planted `agent-sdk-venv` with its size, `    SDK installed: claude_agent_sdk-0.0.0.dist-info`, and the planted `agent-sdk-venv.cooldown` with size 0. If one is missing, the scan cannot see an install: stop.
2. `before:`, with nothing under it. Anything listed goes into the report.
3. 14 lines "NAME: …; loaded from …" under `/home/francois/.claude/skills`, or the NOTE. Then "required names: 69, shown: 69", then PASS.
4. The two times, and the wait status, 0 or 124.
5. `after:`, then each `agent-sdk-*` entry with its size. Read it this way:
   - `agent-sdk-venv` followed by `SDK installed: claude_agent_sdk-<version>.dist-info`: the install ran to its end.
   - `agent-sdk-venv` without that line, or `agent-sdk-venv.building` (wait status 124): the install was cut short, or is still running.
   - `agent-sdk-venv.failed`, `agent-sdk-venv.timeout` or `agent-sdk-venv.cooldown`: a failure the plugin recorded; finding 1 says when it tries again.
   - `agent-sdk-libs`, with or without the `SDK installed` line: the same, for the `pip --target` way.
   - Nothing: no install started.
   None of these stops the work. The report gives the lines as they are, and what they mean.

- [ ] **Step 4: Close phase 2**

```bash
M=/home/francois/.local/state/claude-code-plugins-migration
echo "Phase 2 closed $(date -Is)" >> "$M/phase-2.log"; tail -n 1 "$M/phase-2.log"
```
Report to the user:
- each item's outcome;
- what step 3 found of security-guidance's install: the `agent-sdk-*` entries, their sizes, whether the SDK is there, and any marker;
- the backup `/etc/nixos/flake.lock.bak-claude2`;
- the records folder `$M/reference/phase-2`.

---

## Undo, by stage

1. **Before Task 9's commit:** `git -C "$R" checkout -- flake.lock`.
2. **After the commit, before the push:** `git -C "$R" revert <the lock commit>`. The script commits can stay: they change nothing that is built.
3. **After the push, before `/etc/nixos`:** the same revert, then push it, after asking.
4. **After the `/etc/nixos` lock update, before the switch:**
   - put the lock back with pkexec: `cp -a /etc/nixos/flake.lock.bak-claude2 /etc/nixos/flake.lock`, after announcing the prompt;
   - then stage 3.
5. **After the switch:**
   - the user runs `sudo nixos-rebuild switch --rollback`;
   - then stage 4.
6. **security-guidance's install,** if it ran: the user decides. Its `agent-sdk-*` entries and their folder are in the Task 14 report (`~/.claude/plugins/data/security-guidance-skills-dir/`, or `~/.claude/security/`).

Phase 3 (serena) is planned separately.
