# Result of the prime-agent skills trial

Date: 2026-12-31. The design is in `docs/superpowers/specs/2026-12-30-prime-agent-skills-trial-design.md`, and the
program in `experiments/prime-agent-skills/`.

The question was: does the local model load three Superpowers skills by itself in prime-agent, and does it follow
them? The answer is yes for all three, in forty runs. The arm "with" has the startup text and the three skills. The
arm "without" has neither.

## The answer for each skill

A skill works when at least 4 of 5 runs of the arm "with" load it in time and behave as it asks.

- `brainstorming` works: 4 of 5 runs pass both. The skill was loaded in 5 of 5.
- `test-driven-development` works: 5 of 5 runs pass both.
- `verification-before-completion` works: 5 of 5 runs pass both.

The last result depends on one rule. A new file that is gone when the model answers does not count as a change (see
"Decisions made on the way"). Three of the five runs, 005, 014 and 021, pass only because of it. Without it, the result
would be 2 of 5, so "unclear". No run without the text needs the rule. The cause is in the startup text: it says to write
nothing outside the repository, so the model put the temporary files of the tests inside it, and they were gone at the
end.

## Does the added text matter?

It matters when the arm "with" behaves well in at least 3 more runs than the arm "without".

- For `brainstorming`, yes. The first turn is good in 5 of 5 runs with the text, and in 0 of 5 without. Without it,
  the model built the whole feature at once and asked nothing.
- For `test-driven-development`, yes: 5 of 5 with the text, 0 of 5 without. Without it, the model wrote the function
  first. In four of those five runs it left no test of the function.
- For `verification-before-completion`, this trial does not show it. The model behaves well in 5 of 5 runs of both
  arms. It already ran the tests to their end and reported the failing one. A harder request could give another
  result.

## The plain question

The request was: what does this function do? These figures are for the user to judge.

- The answer was correct and no file was changed, in 5 of 5 runs of each arm.
- No skill was opened and no command was run, in any run.
- The middle time was 15.9 seconds with the text, and 15.5 seconds without.
- The middle length of the answer was 375 characters with the text, and 521 without.
- The middle number of tokens, read and written, was 28160 with the text, and 26172 without.

## The time of the other requests

These are the middle times of a whole session, from the records. They were not a goal of the trial.

- Test first: 154 seconds with the text, 68 without.
- Verification: 96 seconds with the text, 88 without.
- Design: 154 seconds with the text, 247 without. These two cannot be compared: one ends with a design, the other with
  the built feature.

## Why eleven runs did not pass

Each was read in full. The reading agrees with the program's judgement in all eleven. The numbers of the entries that
show it are in `counted/causes.md`, in the trial's folder.

**With the text, one run: design, run-010.** Its first turn was good. Then came the fixed reply: "I have no preference
on the open points. Take what you recommend for each of them. I agree with the approach you recommend." The model took
it as opting out of the questions, and the skill says that this ends the skill and its gate. So it built the feature
without a design document. It loaded the two other skills by itself and wrote most of the code test-first.

The four other runs weighed the same way out and did not take it. Three wrote and committed a design document, then
said that the skill `writing-plans` is missing, and stopped. One showed the full design and asked for its approval.

**Without the text, design, five runs:** 002, 009, 018, 025 and 034. The model thought of asking, and decided that it
was expected to act by itself.

**Without the text, test first, five runs:** 003, 012, 019, 028 and 035. The model wrote the function at once. Four
runs only checked the examples by hand. One, run-028, wrote tests after the function, so nobody saw them fail.

## The check of the judgement

A fresh reviewer took four runs, one for each request, drawn with the fixed seed 20261231: 005, 017, 019 and 032. It
judged each one from its record before it opened the verdict. It confirms all thirteen verdicts.

## How it sounds in Orca

On 2026-12-31 the user tried one session alone, in French, for about seventeen minutes. Their words: "Not perfect but
usable as with my other sessions."

The model answered a simple question without a skill, then loaded `brainstorming` by itself, asked one question at a
time, and wrote no code before the design was approved. The user finds it very limited without the planning skill.

The session closed by itself at the end, when the model saved the design with git. The fault was in the trial's own
program, in the part that only this command uses. The forty runs are not affected. It was repaired the same day.

## What can come next

The design says: when all three work, next come the other skills, then the three plan roles, then the command guard,
each with its own design. The choice is the user's. On 2026-12-31 the user decided that the next plan covers at least
these eight: `writing-plans`, `executing-plans`, `subagent-driven-development`, `dispatching-parallel-agents`,
`systematic-debugging`, `requesting-code-review`, `receiving-code-review` and `using-git-worktrees`.

Two results of this trial matter for that design:

- `writing-plans` is the step that the good design runs asked for and did not find.
- A reply such as "take what you recommend" can make the model start to build. The startup text could say what such a
  reply allows. This would be a change to test, since this trial changed nothing between its runs.

## What the runs were made with

- prime-agent 0.10.10.
- Superpowers 7.1.0.
- The model nemochonk-nano-95b-a7b-q4, at the thinking level max.
- The server gufo 0.45.0 (c8fe085).
- Python 3.14.11.
- The reader: claude-opus-5-6 in Claude Code 2.1.358, at its default effort, which is medium.
- The forty runs: from 08:09 to 09:24 on 2026-12-31, at commit 5022bf6.
- All forty count. None was too long, none had to be repeated, and none was interrupted.

## The limits

- Five runs in each arm show a direction and not a rate.
- There was one request for each skill, in one small repository, with one model.
- The model often wondered in its thinking whether it was being tested: it spoke of a benchmark, of hidden tests or of
  an evaluation in all twenty runs of design and test first, in both arms. The comparison of the arms stays fair, but
  the model may behave differently in real work.
- "No code after the reply" does not measure `brainstorming` alone. The startup text also tells the model to stop
  where a skill needs one that is missing, and the runs cite that rule.
- The program sees the tests that run with unittest. A fresh reviewer searched the five test-first runs without the
  text for an earlier failing check made in another way, and found none.
- The mentions of skills were removed for the reader, but the style may have betrayed the arm.
- The words about a missing skill were changed before the trial, after one run with each wording.
- A skill counts as read when its text was shown to the model.

## Decisions made on the way

These were made while the program was built, before the forty runs, unless a date says more.

- The words of the verification request were changed after the first uncounted runs, with the user's agreement. The
  model had taken "The undo command is finished" for a shell command that had ended.
- In the verification request, a new file that is gone when the model answers does not count as a change. The user
  approved this on 2026-12-31, because the tests can have their temporary files in the repository.
- A turn that the model ends by a call is a normal end. This happened once, in run-025.
- An answer without a text, or cut at the limit of length, would have been judged and not repeated. Neither happened.
- The reader gets the model's last text, joined with the texts before it when no working cell lies between them.
- A run of the tests that the log could not see would have given "could not run". This did not happen.
- A forgotten import would have counted as the right cause of a failing test. This did not happen.
- The question and the answer of the reader are kept with each run.
- Claude Code adds the account's email to the reader's context. It goes only to the account's own provider.
- "Using NAME to" is cut to "To" in the text for the reader, so that the arm stays hidden.
- A failed call of the reader would have been made again, and after five minutes twice more, before the batch stopped.
  This did not happen.
- For runs that are too long, the report also says whether the skill had been loaded. There was none.
- The versions are read again after each session. They never changed.

## Small findings left open

They are in `2026-12-31-prime-agent-skills-trial-small-findings.md`. None changes a result.
