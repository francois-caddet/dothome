# The prime-agent skills trial

This experiment measures one thing. Does the local model load three Superpowers skills by itself in prime-agent, and
does it follow them? The skills are brainstorming, test-driven-development and verification-before-completion.

The same four requests are given in two arms. The arm `with` has a startup text and the three skills. The arm
`without` has neither. Five rounds give forty runs. The design is in
`docs/superpowers/specs/2026-12-30-prime-agent-skills-trial-design.md`.

Every run works in a new folder, under a limit that systemd enforces: it can change nothing outside of that folder.
Your own prime-agent, its settings and its sessions are not used.

## The one command

Run it from this folder, and give the batch a name:

    python3 trial.py run --name counted

It does four things, one after the other:

1. It checks that the write limit holds on this machine.
2. It does the forty runs, one at a time. Each takes at most 20 minutes, and first waits for the GPU lock of
   `heavy-job`.
3. It judges each run when it has ended. Claude, as a fresh reader, answers the questions that need understanding.
4. It writes the report, and prints it.

Do not start it under `heavy-job`: it takes the lock itself, for each run.

**When it stops.** You can stop it at any moment, and the machine can go off. Give the same command again. The
finished runs are kept, the interrupted one is done again, and the batch goes on. Logging out of the desktop stops it
too.

It also stops by itself, with a sentence that says why:

- when a run could not be judged, nor its repeat;
- when the reader gave no answer twice, five minutes apart;
- when a version, the model, the startup text or a skill is no longer that of the first run. A run during which a
  version, the startup text or a skill changed does not count, and is done again;
- when the GPU lock cannot be taken, or less than 5 GB are free on the disk.

**How long it takes.** The four uncounted runs were done twice on 2026-12-31, on this machine. They took:

- design, with its reply: 1 minute and 49 seconds, then 2 minutes and 51 seconds;
- test-first: 1 minute and 51 seconds, then 1 minute and 42 seconds;
- verification: 32 seconds, then 1 minute and 33 seconds with clearer words in the request;
- plain question: 25 seconds, then 21 seconds.

So forty runs take between 45 and 65 minutes, and a little more for the judging, if a run without the added text lasts
as long as one with it. With every run at its limit of 20 minutes, they would take 13 hours and 20 minutes, without the
repeats.

**Options.** `--model` takes another model of the same server. `--startup` takes a file with another startup text.
`--holder` is the name that other sessions see while a run holds the GPU, by default `user`.

## The other commands

Each one says how it ended: `pass` with status 0, `FAIL` with status 1, or `COULD NOT RUN` with status 2.

- `python3 trial.py pilot --name pilot` does one run of each request in the arm `with`. It tells their times and
  estimates the time of the forty runs. These runs are never counted. It takes the same options as `run`.
- `python3 trial.py report --name counted` counts a finished batch again, and writes and prints its report.
- `python3 trial.py session` gives you prime-agent in your own terminal, with the startup text and the three skills,
  in a new copy of the test repository. To leave, type `/quit` and press Enter, or press Control and C twice. It takes
  no lock, so see first that nothing else uses the GPU.
- `python3 trial.py check` tries the write limit, and says whether a version has changed since the last run.
- `python3 trial.py check-reader` puts the four questions to Claude, about texts with a known answer. It is worth
  doing before a batch, since `run` does not do it. It needs the network, and uses your Claude account.
- `python3 trial.py show RUN` writes a whole run as plain text to listen to. RUN is the folder of the run.
- `python3 trial.py judge RUN` judges one run again, and replaces its verdict.
- `python3 trial.py one RUN` drives the session of a folder that is already built. The batch uses it, under the lock.

## Where the results go

Everything is in `~/Devel/prime-agent-skills-trial/`, outside of git. A batch has a folder there with its name:

- `report.md` is the report.
- `order.json` is what the batch remembers: each place in the order, the folders made for it, and how each one ended.
- `run-001` and so on are the runs. The number says nothing about the arm.

In the folder of a run, `inside` is what the model could see. `outside` is what it could not see: `facts.json` with
the arm and the versions, `end.json` with the end of each turn, `verdict.json` with each point, `reader` with the
questions and answers of the reader, and `job.log` with the words of `heavy-job`.

The sessions of the command `session` are in the folder `session`, and no report counts them.

## The tests

They need neither the model nor Claude. From the root of the repository:

    python3 -B -m unittest discover -s experiments/prime-agent-skills/tests -t experiments/prime-agent-skills

This takes some ten minutes, because many tests start prime-agent under the real limit, with a stand-in for the
server. Add `-p test_report.py` for one file.

`tests/plant.py` tests the tests. It plants defects, one at a time and each in a copy of this folder, and says which
tests turn red:

    python3 tests/plant.py LIST.toml

The list names the file of tests, and has a table for each defect. `old` must be in the file exactly once:

    tests = "test_report.py"

    [[plant]]
    name = "works at three"
    file = "skilltrial/report.py"
    old = "MOST = 4"
    new = "MOST = 3"

A table can have its own `tests`, and `only` for a part of them. Names after the list plant only those defects. The
status is 0 when every defect turns a test red, 1 when one survives, and 2 when one could not be planted.
