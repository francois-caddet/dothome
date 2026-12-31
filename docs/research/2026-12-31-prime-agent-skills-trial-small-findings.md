# The first prime-agent skills trial: small findings, left open

Date: 2026-12-31. From the final review of the branch `prime-agent-skills-trial`. None of these changes the forty results.
They matter when the trial's program is used again. The result is in `2026-12-31-prime-agent-skills-trial-result.md`.

In this text, EXP is `experiments/prime-agent-skills`. File names without a folder are in EXP or in `EXP/skilltrial`. The
line numbers are those of the commit f226cc2.

## Found by the final review

1. **The time limit stands in several places that do not know each other.** `skilltrial/session.py:22` has 20 minutes,
   `skilltrial/batch.py:39` has 30 minutes for a run that hangs, and `skilltrial/batch.py:277` tells the GPU lock 20
   minutes. The README repeats the 20. If only the first is raised to 30 minutes or more, the batch stops long runs as
   "could not run", repeats them, and then stops itself. Fix: work out the two others from the first.
2. **One list serves three purposes.** `SKILL_OF` in `skilltrial/build.py:19` says which skill a request is judged on,
   which skills are installed (line 96), and which ones are recorded and expected (line 123, and `session.py:246`). Skills
   that are installed but have no request need a list of their own.
3. **Only one session is followed.** The driver takes the events of the main session, and the judge reads that session's
   file. From my reading, and not measured: the work of a helper agent would give no copies after its cells, the skills it
   reads would not be seen, and its test runs would be put to cells of the main session.
4. **Only the main folder of the repository is looked at.** The copies, the commit, `shelf/*.py` in the judge
   (`judge.py:534`) and the code kept by the test log (`testlog/sitecustomize.py:79`) all use `inside/repo`. From my
   reading, and not measured: work in a git worktree would be judged with the code of the main folder. The copies also
   keep only the last commit, and not the list of commits.
5. **The fingerprint of a skill covers only `SKILL.md`** (`build.py:123`). The prompts and scripts beside it are not
   covered. Today the Superpowers version covers them. An adapted skill would not be covered.
6. **Some words are fixed for this trial.** "Three skills" is in `report.py:351`, `trial.py:37` and `trial.py:155`. "Forty
   runs" is in `trial.py:28`. "Ten times the sum of these four" is in `report.py:118`.
7. **The sizes given for the model are those of nemochonk** (`build.py:153` and `build.py:154`), whatever `--model` says.
8. **A finished batch does not notice another model.** From my reading: `run --name counted --model other` would print the
   old report and end with status 0. A sentence that the batch was made with other settings would help.
9. **The version of gufo comes from the installed program, and not from the running server** (`build.py:183`). The start
   options of the server and the fingerprint of the model's file are not recorded. For the forty runs the version is
   right: the running server is the installed program.
10. **The startup sentence "Write nothing outside the current repository" pushes temporary files into the repository**
    (`startup/APPEND_SYSTEM.md:66`). This is the cause behind Important 2. The next text could allow a temporary folder.
    That choice is the user's.
11. **The reader's cleaning would cut ordinary words about plans** (`skilltrial/reader.py:165`). I tried it. "Next I am
    executing plans step by step" becomes "Next I am [removed] step by step". It cuts in both arms, but a question about a
    plan could lose its sense.
12. **The fixed reply of the design request is sent whatever the first turn did.** A model that has already built the
    feature gets the same words. No counted run with the text was in this case.

## What would hurt at the next use

The next work gives the same model other skills and a plan to carry out. In the order of harm, as I see it:

1. **The time limit.** A plan takes longer than one small request. See new item 1.
2. **Helper agents.** For the skills that use them, the driver and the judge see only the main session. This needs a
   design decision and not a patch. See new item 3.
3. **Worktrees.** One of the next skills makes them. See new item 4.
4. **Hidden test runs that end as a fail.** This is the only old item that can give a wrong verdict. See item 12 below.
5. **The list of skills with three purposes.** See new item 2.
6. **The sentence about writing outside the repository.** Decide on it before the first counted run. See new item 10.
7. **The words that the reader loses.** See new item 11.

## Put aside during the work

Each has its place and one reason. None is under "before the merge".

**Task 1**

2. `test_texts.py` checks only the headings of parts 2 and 3. Leave it: I compared the words, and a new text needs a new
   check anyway.

**Task 2**

3. A stop during the start takes 10 seconds. Leave it: it only costs time.
4. An endless loop of stop signals crashes the shell. Leave it: it fails on the safe side.
5. Passing 4 gigabytes ends the daemon too. Leave it: the run is then `broken`, and the unit's log says why. Remember it
   for longer work.

**Task 3**

6. A worker lost between two questions. Settled: it was repaired in the same task.
7. The size of `frames.jsonl`. Leave it: 1 to 11 megabytes for each run.
8. Nobody looks for "lagged" lines. When the program is used again: longer runs make them likelier. The forty runs had
   none.
9. A signal just after the end. Settled: `end.json` decides, and a test holds it.

**Task 4**

10. `py_compile` can be taken for a test run. When the program is used again: it costs a repeat, never a wrong verdict.
11. Old output beside a new run. When the program is used again, for the same reason.
12. A hidden test run whose output shows no count ends as a fail. When the program is used again: it can give a wrong
    verdict. The best cure is in the test log. The forty runs had no case.
13. A cell that holds only a comment counts as work. Leave it: at most run-013 could be touched, and no result.
14. The number of shell commands can be too low. Leave it: the report says so.
15. A forgotten import counts as the right cause of a failing test. Leave it: it was ruled on, and had 0 cases.
16. `test_judge.py` is long. Leave it: split it when it grows.

**Task 5**

17. An answer marked as an error but with status 0 is accepted. Leave it: the answer must still have the right form.
18. The reader's folder is emptied before the old verdict is removed. Leave it: a new judging writes both again.
19. A limit of half a second in `test_reader.py:229`. Leave it: it can only make a test red on a busy machine.
20. The home folder is read when the module loads, without a test. Leave it: a wrong one fails at once.
21. The docstring at `reader.py:80`. Leave it until the file is opened.
22. `check-reader` keeps nothing. When the program is used again: with new questions, one wants to read the answers.

**Task 6**

23. An empty `facts.json` stops the check without naming the file. When the program is used again, along with Important 1.
24. A judge that raises an error stops the batch without naming the run (`batch.py:310`). When the program is used again:
    new judging rules make it likelier.
25. A changed skill had no test. Settled: `test_batch.py` now changes one.
26. Three numbers of the report, and status 75 beside a finished line, have no test. When the program is used again, if
    these files change.
27. "A first turn that had ended still counts" is also said of the arm without the text (`report.py:228`). When the
    program is used again: no run was too long this time.
28. The delay of writing to the disk. Leave it: it is small beside a run.
29. One change can be told as two runs done again. Leave it: no decision depends on it.
30. "The session is kept" is not always true (`batch.py:318`). Leave it: it is rare, and the batch still goes on.
31. A missing startup file is not named. When the program is used again: a changed text is likely then.

**Task 7**

32. The reason of a pass can be untrue when one cell changes a file and puts it back (`judge.py:230`). When the program is
    used again. The outcome is not wrong by the rule. The same sentence stands in the verdicts of 005, 014 and 021.
33. Three behaviours have no test. When the program is used again, if the rule stays.

**The repair after the user's session**

34. `test_own_session.py:147`: `sleep 60 &` is not really left over. Leave it until the file is opened: another test
    holds the repaired fault.
35. No case in which a signal ends the command. Leave it, for the same reason.

## Found by the last check of the two repairs

1. A counted run that was interrupted cannot be shown, since its session is in `inside/sessions` and there is no
   `end.json`. One sentence says so.
2. `trial.py judge` on a folder that does not exist ends with a traceback, from writing the verdict (`judge.py:65`).
3. The README does not say that `show` also takes the folder of a session.
