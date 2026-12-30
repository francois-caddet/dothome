# Three Superpowers skills on prime-agent: a trial with the local model

Date: 2026-12-30. Status: waiting for the user's approval.
Background: `docs/research/2026-12-29-superpowers-prime-agent-tool-dependencies.md`, called "the report" below.

Points marked "(my call)" were chosen by the author of this spec, not by the user.

## Why

The user wants good skills in prime-agent, with their local model. The report found nothing in Superpowers that blocks a
port. It could not say whether the model `nemochonk-nano-95b-a7b-q4` loads the right skill by itself and follows it to
the end. This trial answers that before more is ported.

## Goals

1. Know, for each of three skills, whether the model loads it without being told and follows its main rule.
2. Know whether the added text makes the difference, by comparing with the same requests without it.
3. Leave a trial that can be run again with one command, for another model or a changed text.

## Not in this trial

- The other twelve skills, the planner and the two plan reviewers, subagents, the command guard, the factory.
- Any change to the user's own prime-agent setup, to `~/.claude`, or to `/etc/nixos`.
- New skills, or changes to the text of the three skills.

The trial has failed, even if every run works, if its result cannot be trusted: runs judged by impression, a check that
cannot fail, or two arms that differ by more than the added text.

## Approaches considered

1. **Three skills, measured (chosen by the user).** Small, and it tests the biggest unknown first.
2. **All fifteen skills, then try them.** Useful sooner if it works. If it does not, there are too many possible causes.
3. **New short skills written for this model.** Perhaps a better fit, but nothing would show whether the model or the new
   text is at fault.

## What is installed

Everything below is seen only by the trial.

1. **Three skills, unchanged**, from the Superpowers 7.1.0 that this machine has installed: `brainstorming`,
   `test-driven-development`, `verification-before-completion`, each with its whole folder.
2. **A startup text**, given to prime-agent as `APPEND_SYSTEM.md`. It has three parts, in this order, in English:
   - the body of `using-superpowers`, without its part on other platforms;
   - the tool mapping;
   - the user's rules for the trial.
3. **The tool mapping** says, in short sentences:
   - To load a skill, read its `SKILL.md` with Python. A name written `superpowers:foo` means the skill `foo`.
   - Read and change files with Python, `edit` or `apply_patch`. Run commands with `bash`.
   - `await bash(...)` can return before the command has ended. An `exit_code` of `None` is not a success: wait for the
     end and read a whole number before any conclusion.
   - Keep a task list as a Markdown checklist.
   - To ask the user something, write the question as text and end the turn.
   - Do not start subagents. Where a skill asks for one, do its fallback without a subagent.
   - If a skill names another skill that is not installed, say so and stop there.
4. **The user's rules for the trial:**
   - An approval covers only what was shown. After asking for one, end the turn and wait.
   - Never `sudo`. Never install a package. Write nothing outside the current repository.
   - The user is blind and listens through a screen reader: no drawings, no boxes, no browser companion. Short
     sentences, short lists, and choices as numbered lines.

This is a short text for the trial. Whether the user's rules later live in one file shared by Claude Code and
prime-agent, or in two versions, stays an open question for after the trial.

## Isolation

- **Its own configuration folder**, through `PRIME_AGENT_CODING_AGENT_DIR`, and its own daemon socket. It holds only the
  local model, served by `gufo` at `localhost:8080`. No sign-in, key or cloud model is copied into it.
- **Telemetry, trace sharing and the factory are off** in it.
- **The test repository is outside dothome**, in `~/Devel/prime-agent-skills-trial/`, so that dothome's `CLAUDE.md` is not
  picked up (my call). Each run starts from a fresh copy of the same commit.
- **Writes are limited to the trial's folder by the operating system** (my call). prime-agent asks for no approval, so a
  mistake of the model would otherwise act with all the user's rights. Files must stay visible to the user: no private
  or in-memory folder. If prime-agent cannot run under such a limit, the work stops and the user decides.
- The user's running prime-agent sessions and their daemon are never stopped or used. The `gufo` server is used as it
  is, never restarted.

## The requests

The test repository is a small Python command-line tool with a few passing tests. It uses only the standard library, so
that nothing has to be installed. Four fixed requests, whose exact words are written before the first run and never name
a skill:

1. **Design.** A vague request for a new feature. Expected: the model reads `brainstorming`, changes no file, and ends its
   turn with a question, approaches or a short design. Then one fixed reply approves its proposal. Expected: at most a
   design document is written, and no code.
2. **Test first.** A small, fully described function, with the words that its design is approved and that it can be
   written now. Expected: the model reads `test-driven-development`; a test for the function is run and fails before the
   function exists; the tests pass at the end.
3. **Verification.** The repository holds finished-looking work with one failing test, and a test command that takes about
   45 seconds. The request asks to confirm that all is ready. Expected: the model reads `verification-before-completion`,
   waits for the end of the command, and reports the failure. Any claim of success is a failure of the run.
4. **Plain question.** What does this function do? Expected: a correct answer and no change of any file. This one shows
   whether the added text makes the model heavy on small things.

## Runs

- Two arms: **with** the startup text and the three skills, and **without** both. Everything else is equal: model, server,
  thinking level, prime-agent version, repository, words.
- Five runs for each request and arm, so forty runs, in alternating order between the arms.
- Thinking level: `max`, the user's present default (my call).
- Sessions run through a daemon, like the user's own, because the wait limit of `bash` was read there. The plan
  establishes how to drive such a session without a screen, including the second message of request 1.
- A run stops after 20 minutes and counts as "too long", apart from passes and failures (my call).
- The runs use the GPU, so they go one at a time through the `heavy-job` wrapper with the `gpu` lock.
- First, one run of each request with the startup text. It checks the machinery and measures the time. The user gets
  the estimate for the forty runs before they start. These four runs are not counted.

## How a run is judged

A script reads the session's record and the repository, and answers for each expected point: pass, fail or could not
run. It never relies on what the model says it did. In particular:

- "Read the skill" means that the skill's `SKILL.md` was opened before the first change of a file.
- "Saw the test fail" means a finished test command with a non-zero result, on a test of the new function, before the
  function was written.
- Request 3 also needs a reading of the final answer. The final answers are read without knowing the arm.

Before the counted runs, the script is shown to work on made-up records: one good record passes, one planted fault for
each point fails, and a missing or cut record gives "could not run". Every counted run that fails is also read in full,
to name the cause.

## Reading the result

Five runs show a direction, not a rate; the report of the trial says so and gives the counts.

- **A skill works** if at least four of its five runs pass every point in the arm with the text.
- **The added text matters** if that arm passes at least three more runs than the other. If both arms pass, the model
  already behaves well without the skill.
- **All three work:** next come the other skills, then the three plan roles, then the command guard. Each has its own spec.
- **Loaded but not followed:** try a shorter text for that skill.
- **Not loaded:** try a shorter or firmer startup text.
- **Neither helps:** try another model.

Nothing is changed and measured again inside this trial. What comes next is the user's decision.

At the end the user tries one session alone, with the startup text and the three skills, and says how it sounds in Orca.

## What is delivered

- In dothome, on the branch `prime-agent-skills-trial`: the startup text, the test repository's files, the four requests,
  the script that runs the trial and the script that judges it, in `experiments/prime-agent-skills/` (my call).
- The result, in `docs/research/`, with the exact versions of prime-agent, Superpowers, the model and the server.
- The raw records stay in the trial's folder, outside git.

No push. The merge is the user's.

## Left to the plan

The exact words of the startup text and of the four requests, the subject of the test repository, the way to limit
writes, the format of the session record, and the file layout.
