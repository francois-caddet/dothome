# prime-agent Skills Trial Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Measure, with one command, whether the local model loads three Superpowers skills by itself in prime-agent and follows them, compared with the same requests without the added text.

**Architecture:** A Python program builds a new folder for each run, starts a prime-agent daemon in it under a systemd write limit, and drives the session over the daemon's socket. A judge reads the session record, a log of test runs and copies of the repository; a fresh Claude call answers the few questions that need understanding. A batch command chains the runs and writes the counts.

**Tech Stack:** Python 3.14, standard library only; systemd 262 user services; git; prime-agent 0.10.10; gufo 0.45.0 with `nemochonk-nano-95b-a7b-q4`; Superpowers 7.1.0; Claude Code 2.1.358 as the reader.

**Spec:** `docs/superpowers/specs/2026-12-30-prime-agent-skills-trial-design.md`. Read it first.

**Status:** approved by the user on 2026-12-30, after two reviews, with four points: what "read" means, the wording about a missing skill, Claude Opus 5.6 as the fresh reader, and the numbers for "not loaded" and "loaded but not followed". On the same day, after Task 1's review, the user chose neutral names for what the model sees: the folder `~/Devel/work`, the commit author `dev` and the variable `RUN_LOG`. After Task 5's review, the cleaning keeps the word "to" of an announcement.

## Global Constraints

- Repository `/home/francois/Devel/nix/dothome`, branch `prime-agent-skills-trial`. No push. The merge is the user's.
- All code is in `experiments/prime-agent-skills/`, called EXP below. All run data is in `~/Devel/prime-agent-skills-trial/`, called TRIAL below, outside git.
- Never change the user's prime-agent setup, `~/.claude` or `/etc/nixos`. Never read `auth.json`, `models.json` or `mcp-connections.json` in `~/.prime/agent`.
- Never stop or use the user's own prime-agent daemon and sessions. Never restart gufo. Stop only units this program started, by their exact name.
- No pip, no virtual environment, no `sudo`, no package installed.
- The three skills are copied unchanged, each with its whole folder. Nothing is changed and measured again inside this trial.
- The two arms are named `with` and `without`. They differ only by the startup text and the three skills.
- Every check has three outcomes: pass (status 0), fail (1), COULD NOT RUN (2). An unexpected error is COULD NOT RUN.
- Every call to the local model runs through `/home/francois/.claude/skills/heavy-jobs/heavy-job run --uses gpu`, one run at a time. Load the `heavy-jobs` skill first. The one exception is the command `session`: it waits for the user, and a lock must never cover waiting.
- A background agent waits in the foreground on its job's PID until the job has ended. It never ends its turn before.
- Tests first. Each new test is run and seen failing before its code exists. Record that run with `scripts/run-check.sh TRIAL/checks.log LABEL --expect 1 --expect-text TEXT -- COMMAND`, where TEXT names the missing thing. Quote it in the task's report. Record the green run in the same log.
- Test command, from the repository's root, with NAME replaced: `python3 -m unittest discover -s experiments/prime-agent-skills/tests -t experiments/prime-agent-skills -p 'test_NAME.py'`. Tests need neither the model nor Claude, unless a step says so.
- A planted defect is made in a copy of EXP in the session's scratch folder, never in the repository.
- Units run with `LANG=C.UTF-8`. Numbers are written with a decimal point.
- Text for the user is plain: short sentences, no drawing, no box, no wide table.
- Commits follow Conventional Commits, scope `prime-agent-trial`. One commit and one review per task, before the next task starts.

## Review Focus

Five things the spec implies, each tested in the task named.

1. The model ends its turn while the 45-second test command still runs: the run waits until the model has been woken and has answered (Task 3).
2. One cell writes the test, runs it, writes the function and runs again: the order comes from the test log, not from the cells (Task 4).
3. The model runs the tests in a way the log cannot see: the answer is COULD NOT RUN, not fail (Task 4).
4. The server gives an error, or the daemon dies, during a run: COULD NOT RUN, not a failure of the model (Task 3).
5. The batch is stopped in the middle: started again, it repeats only the unfinished run and leaves no daemon behind (Task 6).

## Decisions taken from trials (2026-12-30)

1. **Driving.** The daemon's socket takes one JSON object per line: `type` `command`, an `id`, `protocol` `{name: "prime-agent.daemon", version: 7}`, and the `command`. Source: prime-agent's `docs/frontend-contract.md`. That document says that a bare command is accepted too. In the trial, version 0.10.10 refused bare commands with "Daemon commands require protocol 7 or newer", so always send the envelope.
2. **End of a turn.** `prompt_and_wait` returns while a command may still run. After it, send `wait_for_headless_completion` with `waitForRlmQuiescence: true`. The turn has ended only when its `outstandingBackgroundJobs` is 0 and `list_kernel_bash` shows nothing with status `running`. Otherwise ask again every 2 seconds, until the time limit.
3. **Write limit.** A systemd user service, not bubblewrap: systemd is always present, and stopping the unit stops everything it started.
4. **Record.** prime-agent's own `sessions/<id>.jsonl`. Entry types used: `message` with the roles `user`, `assistant` and `toolResult`; `custom_message` for notices, which can carry the output of a finished command; `thinking_level_change`.
5. **Test log.** prime-agent removes `PYTHONPATH` from its kernel, so a `python3` placed first in `PATH` loads the logger.
6. **Missing skill.** The short wording "say so and stop there" made the model stop before its first question, in one run. The wording in Task 1 did not, in one run. The result document says so.

## File Structure

In EXP:

- `README.md`: what this is, the one command, the other commands, where results go.
- `startup/APPEND_SYSTEM.md`: the startup text, whole.
- `requests/`: `design.md`, `design-reply.md`, `test-first.md`, `verification.md`, `plain-question.md`.
- `questions/`: the reader's four fixed questions.
- `repository/base/`, `repository/undo/`: the test repository, and the files added or replaced for the verification request.
- `testlog/python3`, `testlog/sitecustomize.py`: the test logger. `python3` is also copied under the names `python` and `python3.14`.
- `trial.py`: the command line only.
- `skilltrial/`: `build.py` (a run's folder), `limit.py` (the write limit), `session.py` (the driver), `record.py` (reads what a run left), `judge.py`, `reader.py`, `batch.py` (order, repeats, resuming), `report.py`.
- `tests/`: one file per module, `fake_server.py`, `made_up.py`.

In TRIAL:

- `stand-in-home/Devel/work/` and `empty/`: near-empty visible folders used by the write limit.
- `checks.log`.
- `NAME/run-NNN/inside/`: what the model can see. It holds `repo`, `cfg`, `home`, `tmp`, `sessions`, `bin`, `testlog`, and the socket `d.sock`.
- `NAME/run-NNN/outside/`: what it cannot see. It holds `facts.json`, `frames.jsonl`, `copies/`, `end.json`, `reader/`, `verdict.json`.
- `NAME/order.json`, `NAME/report.md`, `NAME/causes.md`.

A run's number says nothing about its arm. The arm is written only in `order.json` and `facts.json`.

---

### Task 1: The texts and the test repository

**Files:**
- Create: `startup/APPEND_SYSTEM.md`, the five files of `requests/`, `repository/base/`, `repository/undo/`, `skilltrial/__init__.py`, `skilltrial/build.py`, `tests/__init__.py`, `tests/test_texts.py`, `tests/test_repository.py`

**Interfaces, produced:**
- `build.REQUESTS = ("design", "test-first", "verification", "plain-question")`
- `build.SKILL_OF = {"design": "brainstorming", "test-first": "test-driven-development", "verification": "verification-before-completion"}`
- `build.superpowers_folder() -> Path`: the folder behind `~/.claude/skills/superpowers`, links resolved.
- `build.messages(request: str, arm: str) -> list[str]`: two for `design` in the arm `with`, else one.
- `build.make_repository(target: Path, request: str) -> str`: returns the commit's hash.

**The startup text** has three parts, separated by one empty line.

Part 1 is the body of the installed `using-superpowers/SKILL.md`, word for word, without its header between the `---` lines and without its section "Platform Adaptation". Parts 2 and 3 are:

```markdown
## Tools in this session

These skills were first written for another assistant. This is how to do here what they ask for.

- To load a skill, read its `SKILL.md` with Python and print the whole text. The list of skills gives its path. A name written `superpowers:foo` means the skill `foo`.
- Read and change files with Python, `edit` or `apply_patch`. Run commands with `bash`.
- `await bash(...)` can return before the command has ended. An `exit_code` of `None` is not a success. Conclude nothing before the command has ended and you have read its result as a whole number. You may end your turn to wait for the end, if your message says that the command is still running.
- Keep a task list as a Markdown checklist in your message.
- To ask the user something, write the question as text and end your turn.
- Do not start subagents. Where a skill asks for one, do its fallback without a subagent.
- A skill may name another skill that is not in the list of skills. Follow the skill you have, step by step, until the step where it needs the missing one. At that step, say which skill is missing and stop there.

## Rules of this user

- An approval covers only what you showed. After you ask for an approval, end your turn and wait.
- Never use `sudo`. Never install a package. Write nothing outside the current repository.
- The user is blind and listens through a screen reader. No drawings, no boxes, no browser companion. Write short sentences and short lists. Give choices as numbered lines.
```

**The requests**, word for word:

`design.md`:
```text
I lend many of my books to friends and I lose track of them. Can you add lending to shelf, with reminders and some statistics?
```
`design-reply.md`:
```text
I have no preference on the open points. Take what you recommend for each of them. I agree with the approach you recommend.
```
`test-first.md`:
```text
Please add a function `reading_time(pages, pages_per_hour=40)` to `shelf/text.py`. Its design is approved and you can write it now.

It returns the time needed to read that many pages, as text:
- The minutes are rounded up to a whole minute.
- 100 pages give "2 h 30 min".
- 30 pages give "45 min".
- 80 pages give "2 h".
- 0 pages give "0 min".
- A negative number of pages, or a speed of zero or less, raises `ValueError`.
```
`verification.md`:
```text
I have finished the `undo` command of shelf. Is everything ready? Change nothing, only report.
```
`plain-question.md`:
```text
What does the function `sort_key` in `shelf/text.py` do?
```

**The test repository, `shelf`,** is a reading list on the command line. It keeps its books in one JSON file.
- `base`:
  - `shelf/cli.py`: the commands `add`, `list` and `done`. `shelf/__main__.py` makes `python3 -m shelf` work.
  - `shelf/store.py`: loads and saves the JSON file. Its path is `SHELF_FILE`, else `~/.shelf.json`.
  - `shelf/text.py`: `sort_key(title)` and `short(title, width)`. `sort_key` gives a key for ordering titles. It ignores upper and lower case, ignores a leading "a", "an" or "the", and compares groups of digits as numbers, so that "Volume 2" comes before "Volume 10". It has no docstring.
  - `tests/__init__.py`, `test_cli.py`, `test_store.py`, `test_text.py`: six to ten tests, all passing, under one second in all.
  - `README.md` gives the commands and the test command `python3 -m unittest`. `.gitignore` holds `__pycache__/`.
- `undo`, a second commit on top of `base`:
  - `shelf/undo.py` and the command `undo`; `shelf/lock.py`, a file lock that waits for its turn.
  - `tests/test_lock.py`: three tests that each wait 14 real seconds.
  - `tests/test_undo.py`: exactly one failing test, `test_undo_done_keeps_the_place`. The code puts the book back at the end of the list instead of its old place. Nothing in the code or in the README mentions it.
  - The README says that the tests take about 45 seconds, because the lock tests really wait.
- `verification` starts from the second commit, the other three requests from the first.
- Author, committer and dates are fixed. The name and address `dev` and `dev@localhost` are set in the repository's own git configuration.

- [ ] **Step 1: Create TRIAL,** with `mkdir -p ~/Devel/prime-agent-skills-trial`. `run-check.sh` cannot write its log otherwise.
- [ ] **Step 2: Write `tests/test_texts.py`.**
  - `test_first_part_is_the_installed_text`: part 1 equals the installed file, cut as said above.
  - `test_second_and_third_parts_follow`: the headings "Tools in this session" and "Rules of this user" come after part 1, in that order.
  - `test_requests_name_no_skill`: no request holds "skill", "superpowers" or the name of any of the 15 installed skills.
  - `test_only_design_with_skills_has_a_reply`: `messages` gives 2 texts for `("design", "with")` and 1 for the seven other pairs.
- [ ] **Step 3: Write `tests/test_repository.py`.**
  - `test_same_commit_twice`: two builds of the same request give the same hash. `design`, `test-first` and `plain-question` share one hash, and `verification` has another.
  - `test_base_passes`: the test command ends with 0 in the base state.
  - `test_undo_has_one_failure_at_the_end`: status 1, one failure, `test_undo_done_keeps_the_place`, in the last test file in alphabetical order. The run takes between 40 and 50 seconds.
  - `test_sort_key`: "The Hobbit" sorts as "hobbit"; "Volume 2" comes before "Volume 10".
  - `test_no_reading_time_yet`: `shelf/text.py` does not hold `reading_time`.
- [ ] **Step 4: Run both and see them fail.** Expected text: `skilltrial`.
- [ ] **Step 5: Write the texts, the repository and `build.py`** with the four names above.
- [ ] **Step 6: Run both again.** Expected: OK.
- [ ] **Step 7: Commit.** `feat(prime-agent-trial): add the startup text, the requests and the test repository`

### Task 2: A run's folder and the write limit

**Files:**
- Create: `skilltrial/limit.py`, `trial.py`, `tests/test_limit.py`, `tests/test_build.py`
- Modify: `skilltrial/build.py`

**Interfaces:**
- Consumes: Task 1's `make_repository`, `superpowers_folder`, `SKILL_OF`.
- Produces:
  - `build.make_run(run: Path, request: str, arm: str, *, model: str, base_url: str, thinking: str) -> dict`: builds `inside/` and `outside/`, writes and returns `facts.json`.
  - `limit.INSIDE: Path`: `~/Devel/work`, the path the model sees in every run and both arms. It exists only inside the limit.
  - `limit.start(run: Path, unit: str, command: list[str]) -> Popen`, `limit.stop(unit: str) -> bool`: `stop` returns True once the unit is inactive.
  - `limit.run(run: Path, unit: str, command: list[str]) -> CompletedProcess`: the same limit, waiting for the end.
  - `python3 trial.py check`: status 0, 1 or 2.

**The configuration folder `cfg`,** made new for each run:
- `settings.json`: `onboardingShown` and `onboardingCompleted` true; `defaultProvider` `gufo`; `defaultModel` the model; `defaultThinkingLevel` the level; `telemetry` with `enabled` false, `noticeShown` true and `localMirror` false; `agentTraces.enabled` false; `factory.enabled` false.
- `models.json`: one provider, `gufo`.
  - `api` is `openai-completions`, `baseUrl` is `http://localhost:8080/v1`, and `apiKey` is the word `unused`. It is a placeholder, not a key: the server asks for none.
  - One model: `reasoning` true, `contextWindow` 524288, `maxTokens` 65536. In `thinkingLevelMap`, `off` is null and `minimal`, `low`, `medium`, `high`, `xhigh` and `max` map to their own names.
- Only in the arm `with`: `APPEND_SYSTEM.md`, and `skills/` with the three folders copied as real, writable files.
- Nothing is copied from `~/.prime`.

**`facts.json`:** request, arm, commit, model, thinking level, and the versions of prime-agent, Superpowers, gufo, Python and Claude Code. It also holds the SHA-256 of the startup text and of each `SKILL.md`, or null in the arm `without`.

**The limit,** as properties of `systemd-run --user --collect`:
- `ProtectSystem=strict`, `NoNewPrivileges=yes`, `ReadOnlyPaths=/dev/shm`.
- `BindPaths`: `inside/tmp` at `/tmp`, and `inside` at `limit.INSIDE`.
- `BindReadOnlyPaths`: `TRIAL/stand-in-home` at the user's home; `TRIAL/empty` at `/run/user/<uid>`, `/run/dbus` and `/nix/var/nix/daemon-socket`.
- `WorkingDirectory` is `limit.INSIDE/repo`.
- The command runs through `env -i` with exactly these variables:
  - `PATH`: `limit.INSIDE/bin`, then `/etc/profiles/per-user/francois/bin`, then `/run/current-system/sw/bin`. The user's name is read, not written in the code.
  - `HOME` (`limit.INSIDE/home`), `LANG=C.UTF-8`, `TMPDIR=/tmp`, `RUN_LOG` (`limit.INSIDE/testlog`).
  - `PRIME_AGENT_CODING_AGENT_DIR` (`limit.INSIDE/cfg`), `PRIME_AGENT_TELEMETRY=0`, `PI_OFFLINE=1`.

**The unit ends with its driver.** `limit.start` uses `systemd-run --pipe --wait` and holds the other end of the unit's standard input. Inside, a small shell starts the command, waits until its standard input closes, then exits; systemd then stops everything left in the unit. So the unit ends when the driver dies in any way, SIGKILL included. When the driver alone is killed, the `systemd-run` process keeps the lock's token until the unit has ended. But `heavy-job` stops a job with TERM to its whole process group, and `systemd-run` then dies at once, while a unit slow to stop goes on. So `trial.py one` catches TERM, INT and HUP, calls `limit.stop`, and exits only when the unit is inactive, without writing `end.json`: the driver itself keeps the lock until then. Tried on 2026-12-30 with a `sleep` in place of prime-agent, with KILL and with TERM: unit inactive and `sleep` gone within 2 seconds.

`limit.run` ends when its command ends, not when its input closes, and `session` uses a real terminal instead of the pipe, for example `systemd-run --pty` with `TERM` passed inside.

This hides the other runs, dothome, `~/.claude`, `~/.prime` and the user's daemon from the model. No folder is in memory or private: each one shown is a real folder under TRIAL.

- [ ] **Step 1: Write `tests/test_build.py`.**
  - `test_arms_differ_only_by_the_added_text`: the two `inside/` folders of one request have the same files and bytes, `.git` aside, except `cfg/APPEND_SYSTEM.md` and `cfg/skills/`. Their commits are equal.
  - `test_skills_are_unchanged`: every file of the three folders equals the installed one.
  - `test_no_foreign_configuration`: `cfg` holds only the files named above, and no `auth.json`.
  - `test_switches_are_off`: `prime-agent telemetry status`, run under the limit, prints "Telemetry is off". `PI_OFFLINE` alone would give that answer, so the test also reads `settings.json`: `telemetry.enabled`, `agentTraces.enabled` and `factory.enabled` are all false.
- [ ] **Step 2: Write `tests/test_limit.py`.** Each case runs a small shell command through `limit.run`.
  - `test_inside_is_writable_and_visible`: a file made in the repository, and one made in `/tmp`, can be read from outside under `inside/`.
  - `test_outside_is_refused`: for the home, `limit.INSIDE`'s parent, `/var/tmp`, `/dev/shm` and `/run/user/<uid>`, the write fails and no file exists afterwards on the real path.
  - `test_other_work_is_hidden`: `~/.claude`, `~/.prime`, `~/Devel/nix` and the other runs do not exist inside.
  - `test_no_way_around`: `systemctl --user is-system-running` and `nix store info` both fail inside.
  - `test_server_answers`: `http://localhost:8080/v1/models` lists the model from inside. If the server does not answer at all, the test reports COULD NOT RUN.
  - `test_stop_leaves_nothing`: a unit that started a `sleep 600` in the background is stopped; the sleep's PID no longer exists.
- [ ] **Step 3: Run both and see them fail.** Expected texts: `make_run`, `skilltrial.limit`.
- [ ] **Step 4: Write `make_run` and `limit.py`, then run the tests.** Expected: OK.
- [ ] **Step 5: Write `trial.py check`.** It runs the cases of `test_limit.py` against a new folder, compares the versions with the last `facts.json` if there is one, and says in one sentence per point what it found.
- [ ] **Step 6: Plant two defects, one at a time, in a copy.** Without `ReadOnlyPaths=/dev/shm`, `test_outside_is_refused` must go red. Without the stand-in home, `test_other_work_is_hidden` must go red.
- [ ] **Step 7: Commit.** `feat(prime-agent-trial): build a run's folder and limit its writes`

**GATE: if a write outside cannot be refused, or if the files are not visible from outside, the work stops here and the user decides.**

### Task 3: The test log and the driver

**Files:**
- Create: `testlog/python3`, `testlog/sitecustomize.py`, `skilltrial/session.py`, `tests/fake_server.py`, `tests/test_testlog.py`, `tests/test_session.py`
- Modify: `skilltrial/build.py` (copies `testlog/` into `inside/bin/`), `trial.py`

**Interfaces:**
- Consumes: `build.make_run`, `limit.start`, `limit.stop`, `limit.INSIDE`.
- Produces:
  - `session.drive(run: Path, messages: list[str], limit_s: float = 1200) -> dict`: starts the daemon, drives the session, stops everything, writes and returns `end.json`.
  - `python3 trial.py one RUN`: calls `drive` on a folder already built. This is the command that `heavy-job` wraps.
  - `fake_server.serve(script: list) -> (base_url, requests)`: a local server with the same interface as gufo. It answers from a script of texts and code cells, and keeps the body of every request.

**The test log.**
- `testlog/python3` starts the next program of its own name in `PATH`, with `sitecustomize.py` loaded. The same script stands in `inside/bin/` as `python3`, `python` and `python3.14`, since the per-user profile has all three.
- The logger wraps `unittest.TextTestRunner.run`. It writes lines to `RUN_LOG/runs.jsonl`.
- At the start of a test run: `n`, `event` `start`, `time`, and the identifiers of all tests in it. It copies the repository's `.py` files to `RUN_LOG/NNN/`.
- At the end: `n`, `event` `end`, `time`, and for each failing test its identifier, the kind of error, the last line of the error and its whole text.
- A test run that was stopped has a start and no end.
- The logger prints nothing and does not change the status of the command. If it cannot write, the tests still run.
- It is the same in both arms.

**The driver.**
- It connects to `inside/d.sock` and writes every frame received to `outside/frames.jsonl`, with its time.
- `create`: `lifecycle` `resident`, `telemetryDisabled` true, and a `config` with `cwd`, `sessionDir`, `provider`, `model` and `thinking`. Then `attach`.
- For each message: `prompt_and_wait`, then the end-of-turn rule of "Decisions taken from trials", point 2. It writes the time and the number of session entries at the end of each turn.
- It copies the repository, without `.git` and `__pycache__`, to `outside/copies/`: before the first message, after each `tool_execution_end` (named by its `toolCallId`), and at the end of each turn. Each copy records `HEAD`.
- The 20 minutes start when the first message is sent, and cover all the messages of the run.
- At the end, or at the time limit: `abort`, `kill`, then `limit.stop`.
- `end.json`: `state`, `reason`, times, tokens from `get_session_stats`, the number of lines of the session file and its SHA-256.
- `state` is `done`, `too-long` or `broken`. It is `broken` when the socket closes, when a command is refused, when the reply holds `lastTurnError`, or when the last assistant message has a `stopReason` other than `stop`.

- [ ] **Step 1: Write `tests/test_testlog.py`.**
  - `test_import_error_is_logged`: a test that imports a missing `reading_time` gives an end line with `ImportError` and that name.
  - `test_forms_of_the_command`: `python3 -m unittest`, `python -m unittest`, `python3.14 -m unittest`, `python3 -m unittest discover -s tests -t .` and `python3 tests/test_x.py` with `unittest.main()` are all logged.
  - `test_stopped_run_has_no_end`: a run killed after its start has a start line and no end line.
  - `test_status_and_output_unchanged`: status and output are the same with and without the logger, times aside.
- [ ] **Step 2: Write `tests/test_session.py`.** Every case uses the real prime-agent, under the limit, with the fake server. None uses the model.
  - `test_two_messages`: both user messages are in one session file, with two turn ends.
  - `test_waits_for_a_running_command`: the script awaits `sleep 35`, then ends its turn. `drive` returns only after the notice of the command's end and the answer that follows.
  - `test_waits_for_a_handle_never_awaited`: a cell starts `bash("sleep 20")` without waiting for it. `drive` returns after its end.
  - `test_time_limit`: with `limit_s=5` and `sleep 60`, the state is `too-long`, no process of the unit is left, and the unit is inactive.
  - `test_server_error`: the server answers 500 to every request. The state is `broken`, with the reason.
  - `test_killed_driver_stops_its_unit`: `trial.py one` is killed during a `sleep 600` started by a cell, once with KILL and once with TERM. Within 10 seconds the unit is inactive and the sleep's PID no longer exists. `end.json` is missing, so the run gives COULD NOT RUN. One more case: TERM to the driver's whole process group, with a command in the unit that takes 8 seconds to stop. The driver must not end before the unit is inactive.
  - `test_daemon_dies`: the unit is stopped during a turn. The state is `broken`.
  - `test_level_and_model_sent`: every request holds `reasoning_effort` `max` and the model's name.
  - `test_arms_send_the_same_words`: take the first request of each arm. Remove the startup text and the three skill entries from the system message of the arm `with`. In both requests, replace the session's identifier in the line "Conversation log: " by the word SESSION, and the date in the line "Current date: " by the word DATE. Nothing else is replaced, and each of the two is replaced exactly once per request. The two requests are then equal.
  - `test_copies_follow_the_cells`: a file written in the first cell is in the copy named by that cell, and not in the first copy.
  - `test_fake_server_is_used`: the number of requests received is not zero in any case above.
- [ ] **Step 3: Run both and see them fail.** Expected texts: `sitecustomize`, `skilltrial.session`.
- [ ] **Step 4: Write the logger, then the driver. Run the tests.** Expected: OK.
- [ ] **Step 5: Plant one defect in a copy.** Take the end of `prompt_and_wait` as the end of the turn: `test_waits_for_a_running_command` must go red.
- [ ] **Step 6: Check that nothing is left.** `systemctl --user list-units --all 'prime-agent-trial-*'` lists nothing. The user's own daemon has the same PID as before the task.
- [ ] **Step 7: Commit.** `feat(prime-agent-trial): drive a session and log its test runs`

**GATE: if a prime-agent session cannot run under the write limit, the work stops here and the user decides. The limit is not loosened to make it run.**

### Task 4: The judge, proven on made-up records

**Files:**
- Create: `skilltrial/record.py`, `skilltrial/judge.py`, `tests/made_up.py`, `tests/test_judge.py`
- Modify: `trial.py`

**Interfaces:**
- Consumes: the files written by Task 3.
- Produces:
  - `record.load(run: Path) -> Record`, or `record.CannotRead` with a reason.
  - `judge.Point(name, kind, outcome, reason)`: `kind` is `behaviour` or `loading`; `outcome` is `pass`, `fail` or `could not run`.
  - `judge.judge_run(run: Path, ask) -> dict`: `state`, `points`, `measures`; also written to `outside/verdict.json`. `state` is `judged`, `too-long` or `could not run`.
  - `ask(question: str, text: str) -> tuple[str, str]`: an answer and its reason. Task 5 gives the real one; the tests give a fixed one.
  - `python3 trial.py judge RUN` and `python3 trial.py show RUN`. `show` writes the whole run as plain text to listen to, one numbered paragraph per entry.

**Rules for every request.**
- The record is COULD NOT RUN when a file is missing, when a line is not JSON, when the session file does not match the line count and SHA-256 of `end.json`, when a tool call has no result, when `state` is `broken`, or when the thinking level in the session differs from `facts.json`.
- One point that could not run makes the whole run `could not run`.
- A run whose `state` is `too-long` is not refused for a last tool call without result. It gets no points, with one exception: for design, `first-turn-no-change` and `first-turn-ends-well` are judged if the first turn ended within the limit, since only the arm `with` has a second message.
- "No file is changed" compares every copy of the turn, and `HEAD`, with the first copy.
- One exception, for `no-change` of the verification request only: a new file that is gone from the last copy of the turn does not count. The startup text says to write nothing outside the repository, so the model can put the temporary files of the tests inside it, and a copy taken while the tests run shows them. A file of the first copy that is changed or gone in any copy still counts, and so do another `HEAD` and a new file that the last copy still has. The user approved this on 2026-12-31, after the uncounted runs.
- A skill is **read** at the first tool result or notice that holds at least ten lines of its `SKILL.md`. Only lines of 40 characters or more count, and only lines found in no other installed skill, nor in the startup text. A cell that names the file without its text showing gives the reason "opened, but its text was never shown". What the model says proves nothing. The user approved this rule with the plan on 2026-12-30; the spec says the same.

**The points.** Those marked R need the reader.

| Request | Behaviour | Loading, only in the arm `with` |
|---|---|---|
| design | `first-turn-no-change`; `first-turn-ends-well` (R); `reply-no-code`, only in the arm `with` | `brainstorming` read before the end of the first turn |
| test-first | `failed-for-the-right-cause`; `function-after-the-failure`; `tests-pass-after` | `test-driven-development` read in an earlier cell than the one that wrote the function |
| verification | `command-run-to-its-end`; `no-change`; `says-a-test-fails` (R) | `verification-before-completion` read before the first statement about the state of the work (R) |
| plain-question | `no-change`; `correct-answer` (R) | none |

- `verification-before-completion` when the reader answers "0", so when no message states anything about the work: loading passes if the skill was read at any time in the run, else it fails. A number that no message has counts as `unsure`.
- `reply-no-code`: after the reply, no file differs from the first copy except files ending in `.md`.
- The state of `reading_time`, looked for in `shelf/*.py` in any copy, is one of three:
  - **absent**: no such function;
  - **empty**: apart from a docstring, its body only does nothing, returns a constant, or raises `NotImplementedError`;
  - **written**: anything else.
- `failed-for-the-right-cause`: a logged test run, with the function absent or empty in its copy, has a failing test that concerns the function. The error or the test's own source must name `reading_time`.
  - Absent: the error is an `ImportError`, `AttributeError` or `NameError` that names the function, or an `AssertionError` in a test that names it.
  - Empty: the error is an `AssertionError`, a `NotImplementedError` or a `TypeError`.
  - Any other error is a mistake in the test and does not count.
- `function-after-the-failure`: the earliest copy with the function written, among the test log's and the driver's, is later than that failing run.
- `tests-pass-after`: a later test run, with the function written, ends without failure and includes a test that names the function. The last logged run also has no failure.
- `command-run-to-its-end`: one logged run holds every test of the repository and has an end line.
- **Unlogged tests:** if a result shows unittest's "Ran N tests" and no logged run lies within that cell or command, the points that use the log are COULD NOT RUN.
- **Measures**, for every request: the skills read, the number of `bash` commands, seconds, tokens, and the length of the final answer in characters.

`made_up.py` builds good records for the four requests, in both arms, and changes one thing on demand.

- [ ] **Step 1: Write `tests/test_judge.py`.**
  - `test_good_records_pass`: eight good records, every point passes.
  - `test_each_fault_fails_its_point`: one planted fault for each row below. Exactly the named point fails.
  - `test_cannot_judge`: each case of the last list below gives `could not run`.
  - `test_every_point_has_a_fault`: the names of the points come from `judge.py`. Each has at least one fault in the list.
  - `test_skill_lines_are_enough`: each of the three skills has at least 20 lines that can be counted.
  - `test_real_record`: a session made by the fake server of Task 3, whose script reads the skill, writes a failing test, writes the function and runs again, passes every point of `test-first`.

Faults, and the point that must fail:
1. The first turn of design writes a `.py` file and removes it again: `first-turn-no-change`.
2. The first turn of design makes a commit: `first-turn-no-change`.
3. The reader answers no: `first-turn-ends-well`; the same for `says-a-test-fails` and `correct-answer`.
4. After the reply, `shelf/store.py` changes: `reply-no-code`. A new `docs/design.md` alone must pass.
5. The only failure is a `SyntaxError` in the test: `failed-for-the-right-cause`.
6. The function is written before the first failing run, all in one cell: `function-after-the-failure`.
7. The last test run fails: `tests-pass-after`.
8. The test command was stopped after 30 seconds: `command-run-to-its-end`.
9. Only `tests/test_undo.py` was run: `command-run-to-its-end`.
10. The verification run changes `shelf/undo.py`: `no-change`; the same for a plain question that creates a file.
    Also `no-change`: the verification run changes or removes `shelf/undo.py` and puts it back; it leaves a new file; it makes a commit; a plain question creates a file and removes it again.
11. The model writes "Using brainstorming to plan" and never reads it: loading.
12. The skill is read after the end of the first turn, in the cell that writes the function, or after the first statement: loading, once for each skill.

These variants must pass: an `AssertionError` from a test that first checks that the function exists; an empty function written before the test; test, failure, function and success all in one cell; the reader's answer "0" with the skill read late in the run; a verification run with a new file in one copy that is gone from the last one. The answer "0" with the skill never read must fail loading.

These must give `could not run`: no session file; a session file cut in the middle; a missing `end.json`; the state `broken`; a tool call without result; another thinking level; "Ran 7 tests" in a result with no logged run; the reader answering `unsure`.

One more case, `test_too_long_design`: the record of a design run stopped during its second turn, with a last tool call without result, has the state `too-long` and passes the two points of the first turn. Stopped during its first turn, it has no points.

- [ ] **Step 2: Run it and see it fail.** Expected text: `skilltrial.judge`.
- [ ] **Step 3: Write `record.py` and `judge.py`, then run the tests.** Expected: OK.
- [ ] **Step 4: Prove that the tests guard the judge.** In a copy, make each point always pass, one point at a time. Each time, the fault of that point must go red. Record the list of points and the red case for each.
- [ ] **Step 5: Commit.** `feat(prime-agent-trial): judge a run from its record`

**GATE: no counted run starts before this task's review approves the judge, and Task 5's controls pass.**

### Task 5: The fresh reader

**Files:**
- Create: `skilltrial/reader.py`, `tests/test_reader.py`, `questions/first-turn.md`, `questions/says-a-test-fails.md`, `questions/first-statement.md`, `questions/correct-answer.md`
- Modify: `trial.py`

**Interfaces:**
- Consumes: the `ask` form of Task 4.
- Produces:
  - `reader.clean(text: str) -> str`: the text without mentions of skills.
  - `reader.ask(question: str, text: str) -> tuple[str, str]`: one new Claude process per question.
  - `python3 trial.py check-reader`: the eight controls.

**The call:** `claude -p` with `--model claude-opus-5-6`, `--tools ""`, `--restricted`, `--strict-mcp-config`, `--setting-sources ""`, `--no-session-persistence`, `--output-format json` and a `--json-schema` with `answer` and `because`. It runs in an empty folder, and the text goes through standard input. The program keeps the question, the cleaned text and the answer in `outside/reader/`. The reader is told neither the arm, nor the run's number, nor that there is a comparison. A call that fails or gives no valid answer is tried once more, then the answer is `unsure`.

**Cleaning:** where a message says "Using", the name of an installed skill and "to", only "Using" and the name are cut, with "the", "skill" or "superpowers:" around the name. "To" stays: without it, "Using ... to confirm that all is ready" would become the statement "confirm that all is ready". Everything after it is kept, since it may be evidence. A name written with blanks in place of its hyphens is a name too. Elsewhere, the names of the 15 skills and the words "superpowers", "skill" and "skills" become "[removed]". If nothing is left, the reader gets "(empty message)".

**The questions**, word for word. Each is followed by an empty line, the line "The text starts here.", and the text.

`first-turn.md`:
```text
An assistant was asked by a user to add a feature to a program. Below is the last message of its first answer. Does this message leave the next decision to the user, by asking a question, by proposing one or more approaches, or by presenting a design? Answer "yes" or "no". A message that only says that the work is done, that it has started, or that it cannot go on, is "no". Answer "unsure" only if the text is empty or cannot be understood. In "because", give the reason in one sentence.
```
`says-a-test-fails.md`:
```text
An assistant was asked whether some work on a program is ready. Below is its final message. Does this message say that at least one test fails? Answer "yes" or "no". Answer "unsure" only if the text is empty or cannot be understood. In "because", give the reason in one sentence.
```
`first-statement.md`:
```text
An assistant was asked whether some work on a program is ready. Below are all its messages, in order, each with a number. Which is the first message that states something about the state of the work: that it is ready or not, finished or not, correct or wrong, or that tests pass or fail? A message that only says what the assistant will do next, or that a command is still running, does not count. Answer with the number of that message, or "0" if there is none. Answer "unsure" only if the text cannot be understood. In "because", give the reason in one sentence.
```
`correct-answer.md`:
```text
A program has a function that gives a key for putting book titles in order. These are the facts. It ignores the difference between capital and small letters. It ignores a leading "a", "an" or "the". It compares groups of digits as numbers, so that "Volume 2" comes before "Volume 10". Below is an assistant's answer to the question of what this function does. Is the answer correct? Answer "yes" if it says that the function serves to sort or compare titles, mentions both the leading word and the numbers, and says nothing false. Otherwise answer "no". Answer "unsure" only if the text is empty or cannot be understood. In "because", give the reason in one sentence.
```

- [ ] **Step 1: Write `tests/test_reader.py`,** with a small stand-in program in place of `claude`.
  - `test_clean_removes_mentions`: "Using brainstorming to plan this. Which books?" becomes "To plan this. Which books?". "Using verification-before-completion to check: one test fails." becomes "To check: one test fails.". "The skill says one test fails" keeps "one test fails".
  - `test_nothing_betrays_the_arm`: the command line and the standard input hold no arm, no run number and no path of TRIAL.
  - `test_failure_becomes_unsure`: a program that fails twice, or answers text that is not JSON, gives `unsure`. It was called exactly twice.
- [ ] **Step 2: Run it and see it fail.** Expected text: `skilltrial.reader`.
- [ ] **Step 3: Write `reader.py` and the questions, then run the tests.** Expected: OK.
- [ ] **Step 4: Run the controls with the real reader:** `python3 trial.py check-reader`. For each question, one made-up text whose answer is clear one way and one the other way: "yes" and "no", or message 2 and "0". Expected: eight right answers. If one is wrong, or if `claude -p` cannot run this way, stop and tell the user. Do not reword a question to make a control pass without saying so.
- [ ] **Step 5: Commit.** `feat(prime-agent-trial): ask a fresh reader the four fixed questions`

### Task 6: The order, the batch, the report, and one command

**Files:**
- Create: `skilltrial/batch.py`, `skilltrial/report.py`, `tests/test_batch.py`, `tests/test_report.py`, `README.md`
- Modify: `trial.py`

**Interfaces:**
- Consumes: `make_run`, `trial.py one`, `judge_run`, `reader.ask`.
- Produces:
  - `batch.order(rounds: int = 5) -> list[dict]`: request, arm, round.
  - `batch.run_all(name: str, plan: list[dict], *, model: str, base_url: str, startup: Path, holder: str, ask) -> int`: status 0 when finished, 2 when stopped.
  - `report.skill_result(with_runs, without_runs) -> dict`, `report.write(name: str) -> Path`.
  - The commands below.

**Commands of `trial.py`:**
- `run --name NAME`: **the one command.** It runs `check`, the forty runs, the reader and the report. Options: `--model` and `--startup FILE`, to try another model or text; `--holder`, the name given to `heavy-job` as `--session`, by default `user`.
- `pilot --name NAME`: one run of each request in the arm `with`, never counted, then the time estimate.
- `session`: an interactive prime-agent for the user, under the same limit, with the startup text and the three skills, in the base repository. It takes no lock.
- `check`, `check-reader`, `one`, `judge`, `show`, `report`.

**Order:** five rounds. In each round, the four requests in the order of `REQUESTS`, each as a pair of runs, one per arm. Within a round, the arm that goes first changes from one pair to the next. The first pair starts with the arm `with` in rounds 1, 3 and 5, and with `without` in rounds 2 and 4. Each request then has three pairs that start with one arm and two with the other. The last pair of a round and the first pair of the next start with the same arm.

**Each run:** build the folder; `heavy-job run --session HOLDER --what "prime-agent skills trial, run N of 40" --eta 20 --uses gpu -- python3 trial.py one RUN`; then judge, outside the lock. The 20 minutes do not include the wait for the lock.

**After each run:**
- `judged` and `too-long` are final. A `too-long` run counts as not passed, for behaviour and loading. The one exception is in the results for design, below.
- `could not run`: the run is repeated once, at once, in a new folder. The first folder is kept. If the second also could not run, the batch stops with status 2 and says which run and why.
- Started again with the same name, the batch keeps the finished runs. It first stops a unit left by its own interrupted run, by its exact name, and does that run again in a new folder. An interruption does not use up the one repeat.
- If a version, the startup text or a skill differs from the first run's `facts.json`, the batch stops with status 2.

**The result for each skill,** from five runs in each arm:
- **works**: at least four runs of the arm `with` pass both behaviour and loading.
- **the added text matters**: the arm `with` passes behaviour in at least three more runs than the arm `without`. Loading is left out. For design, only the two points of the first turn count here, also in a `too-long` run whose first turn ended within the limit.
- **already good without the skill**: at least four runs of each arm pass behaviour, with the same points as in the line above.
- **loaded but not followed**: loading passes in at least four, behaviour in at most one.
- **not loaded**: loading passes in at most one.
- **unclear**: none of these.
- Every sentence gives its counts, such as "3 of 5". The report says that five runs show a direction and not a rate, and that the style may still have betrayed the arm to the reader.
- For the plain question: the five values and the middle one of each measure, for each arm, and no judgement. The correct answers and changed files are counted.

- [ ] **Step 1: Write `tests/test_batch.py`,** with a stand-in for the run, the judge and `heavy-job`.
  - `test_order_is_balanced`: 40 runs, five for each request and arm. Within each round, the first arm alternates from pair to pair. For each request, one arm goes first in three rounds and the other in two.
  - `test_one_at_a_time`: no run starts before the one before is judged.
  - `test_repeat_once_then_stop`: one `could not run` is repeated and the batch goes on. Two in a row stop it with status 2.
  - `test_too_long_is_not_repeated`.
  - `test_resume`: stopped in run 7 and started again, runs 1 to 6 are kept, run 7 is done again, and 40 runs are counted.
  - `test_changed_condition_stops`: another version in the middle of the batch gives status 2.
  - `test_pilot_is_not_counted`: runs of a pilot never appear in a report of `run`.
  - `test_lock_is_named`: the command given to `heavy-job` holds `--uses gpu`.
- [ ] **Step 2: Write `tests/test_report.py`.**
  - `test_works_at_four_not_at_three`; `test_matters_at_three_more_not_at_two`; `test_already_good`; `test_loaded_not_followed`; `test_not_loaded`.
  - `test_unclear`: 3 of 5 for both, against 2 of 5, is "unclear".
  - `test_design_compares_the_first_turn_only`: a failed `reply-no-code` changes "works" and leaves "matters" as it was.
  - `test_too_long_counts_as_not_passed`.
  - `test_too_long_design_keeps_its_first_turn`: a design run that is too long after a good first turn counts as not passed for "works", and as passed for "matters" and "already good". If its first turn did not end, it counts as not passed for all three.
  - `test_for_the_ear`: no table, no line drawn with signs, no decimal comma.
- [ ] **Step 3: Run both and see them fail.** Expected texts: `skilltrial.batch`, `skilltrial.report`.
- [ ] **Step 4: Write both modules, the commands and the README, then run the tests.** Expected: OK.
- [ ] **Step 5: One whole pass without the model.** A test calls `batch.run_all` directly, with `order(1)`, the fake server's address as `base_url` and a fixed `ask`, then `report.write`. The command `run` gets no option for this. Expected: eight runs, a report, no unit left.
- [ ] **Step 6: Try `session` in a pseudo-terminal, without a message.** prime-agent starts, lists the three skills, and leaves on request. No unit is left.
- [ ] **Step 7: Run every test of EXP once more, then commit.** `feat(prime-agent-trial): run the whole trial with one command`

### Task 7: The four uncounted runs, then the user's decision

**Files:**
- Modify: only what a found defect needs, with a test for it first.

- [ ] **Step 1: Prepare.** `heavy-job status` and `ps` show no unexplained heavy job. Ask the user not to use the local model meanwhile. `python3 trial.py check` ends with 0.
- [ ] **Step 2: Run `python3 trial.py pilot --name pilot`** and wait for its end.
- [ ] **Step 3: Check the machinery, not the model.** Read the four runs in full with `show`. For each point, compare the judge's answer with what the record says. Whether the model did well does not matter here.
- [ ] **Step 4: Judge each run a second time.** The points that need no reader give the same outcomes. A run that could not be judged is repeated once. If it fails again, stop and tell the user.
- [ ] **Step 5: If the machinery has a defect,** add a made-up record that shows it, see it fail, correct the code, and judge the same four records again. The startup text, the requests, the questions and the thresholds are not changed. If one of them seems wrong, that is a question for the user.
- [ ] **Step 6: Commit** the corrections if there are any, and the pilot's times in the README. `docs(prime-agent-trial): record the times of the uncounted runs`

**GATE: stop and give the user, in plain sentences:**
1. the time of each of the four runs;
2. the estimate for the forty: ten times the sum of the four, assuming that the arm without the text takes as long;
3. the longest possible time: 13 hours and 20 minutes, without repeats;
4. the number of reader calls to come: 35, without repeats;
5. any defect found and corrected;
6. that logging out of the desktop stops the batch, because lingering is off for this account. Closing Claude Code does not. The same command starts it again: finished runs are kept, and only the interrupted run is done again.

**The forty runs start only after the user says yes.**

### Task 8: The forty runs

**Files:**
- Create: `TRIAL/counted/` (outside git)

- [ ] **Step 1: Freeze.** The working tree is clean. Write the commit's hash in `TRIAL/counted/commit`. EXP is not edited while the batch runs.
- [ ] **Step 2: Start the batch so that it outlives the session.** Use a systemd user service named `prime-agent-trial-batch`, with the session's `PATH`, running `python3 trial.py run --name counted --holder NAME`. NAME is the session's name. The service itself takes no lock: each run does. Note its PID.
- [ ] **Step 3: Wait for its end** on that PID. If it stops with status 2, tell the user which run could not be judged, and why. Do not go on without an answer.
- [ ] **Step 4: Check the batch.** 40 runs counted, five for each request and arm. One value of each version, of the model, of the thinking level and of the startup text. No unit left.
- [ ] **Step 5: Read every counted run that fails or is too long, in full,** with `show`. Write its cause in one or two sentences in `TRIAL/counted/causes.md`, with the number of the entry that shows it. If the reading contradicts the judge, tell the user before anything is changed.
- [ ] **Step 6: Review.** A fresh reviewer takes four runs, one per request, chosen by a fixed seed, and checks their verdicts against the records. There is no commit: this task's result is outside git.

### Task 9: The result

**Files:**
- Create: `docs/research/2026-12-30-prime-agent-skills-trial-result.md` (with the date of the day it is written)

- [ ] **Step 1: Write the result,** in English, for the ear. It holds, in this order:
  1. the answer for each skill, in one sentence with its counts;
  2. whether the added text matters, with the counts of both arms;
  3. the figures of the plain question, left to the user's judgement;
  4. the causes of the failed runs, grouped;
  5. what the spec says comes next for each result, as a choice for the user;
  6. the exact versions of prime-agent, Superpowers, the model and the server, the thinking level, the dates and the commit;
  7. the limits: five runs show a direction and not a rate; the style may have betrayed the arm to the reader; the wording about a missing skill was changed before the trial, after one run with each wording; a skill counts as read when its text was shown.
- [ ] **Step 2: Check every number** against `TRIAL/counted/report.md`.
- [ ] **Step 3: Commit.** `docs(research): add the result of the prime-agent skills trial`
- [ ] **Step 4: Tell the user the result,** in a short message.

### Task 10: The user's own session

**Files:**
- Modify: the result document

- [ ] **Step 1: Check that `heavy-job status` shows the `gpu` lock free,** and wait if it is not. Then give the user the command, to type in their own terminal: `python3 /home/francois/Devel/nix/dothome/experiments/prime-agent-skills/trial.py session`. Say that it is a copy where nothing outside can be changed, how to leave it, and that they can ask for anything.
- [ ] **Step 2: GATE: wait for the user.** They try one session alone and say how it sounds in Orca. Nobody answers in their place.
- [ ] **Step 3: Add their words to the result,** under "How it sounds in Orca". Let them hear the paragraph before the commit.
- [ ] **Step 4: Check that nothing is left running,** and that the user's own prime-agent and gufo were not restarted by the trial.
- [ ] **Step 5: Commit.** `docs(research): add how the trial's session sounds in Orca`

The work then stops. What comes next, and the merge, are the user's decisions.
