"""The batch: with stand-ins for the wrapper, the session and the judge, then whole with the real prime-agent."""

import contextlib
import io
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from collections import Counter
from pathlib import Path
from unittest import mock

import trial
from skilltrial import batch, build, judge, limit, report, session
from tests.fake_server import Cell, Silence, serve
from tests.new_run import RunTestCase, alive

STARTUP = build.EXP / "startup" / "APPEND_SYSTEM.md"
VERSIONS = {"prime-agent": "0.10.10", "gufo": "0.45.0"}

# In the place of heavy-job. Its n-th call does the n-th step. A call without a step is a session that ends well.
WRAPPER = """#!/bin/sh
cd {folder} || exit 9
n=$(ls calls | wc -l)
printf '%s\\n' "$@" > "calls/$(printf %03d "$n")"
for run; do :; done
ends() {{ echo '{{"state": "'"$1"'", "reason": null, "started": 100, "ended": 160.4}}' > "$run/outside/end.json"; }}
echo "start $(basename "$run")" >> events
if [ -f "step-$n" ]; then . "./step-$n"; else ends done; fi
echo "heavy-job: done, status 0, after 0 min" >&2
"""
# The same, but it does what it is told, without any lock. Like heavy-job, it hands TERM on, and then waits for the end.
PLAIN_WRAPPER = """#!/bin/sh
while [ "$1" != -- ]; do shift; done
shift
"$@" &
trap 'kill -TERM $!' TERM
wait $!
status=$?
while kill -0 $! 2>/dev/null; do wait $!; status=$?; done
echo "heavy-job: done, status $status, after 0 min" >&2
exit $status
"""
# A batch in a process of its own. Its arguments: the name, the wrapper, the address of the server, how many places.
BATCH = """
import sys
from pathlib import Path
import trial
from skilltrial import batch, build
from tests.test_batch import STARTUP, always
name, wrapper, base_url, places = sys.argv[1:]
batch.HEAVY_JOB = Path(wrapper)
settings = {"model": build.MODEL, "base_url": base_url, "startup": STARTUP, "holder": "test", "ask": always}
sys.exit(trial.until_stopped(lambda: batch.run_all(name, batch.order(1)[:int(places)], **settings)))
"""


def always(run: Path):
    """Return a reader that gives the same answers for every run."""
    return lambda question, text: ("0" if question == "first-statement" else "yes", "It is always so.")


def places_of(plan: list[dict]) -> list[tuple]:
    return [(place["request"], place["arm"]) for place in plan]


class OrderTest(unittest.TestCase):
    def test_order_is_balanced(self):
        plan = batch.order()
        self.assertEqual(len(plan), 40)
        self.assertEqual(set(Counter(places_of(plan)).values()), {5})
        self.assertEqual(len(Counter(places_of(plan))), 8)
        pairs = [plan[at : at + 2] for at in range(0, 40, 2)]
        for pair in pairs:
            self.assertEqual({place["arm"] for place in pair}, {"with", "without"})
            self.assertEqual(len({(place["request"], place["round"]) for place in pair}), 1)
        first = [pair[0]["arm"] for pair in pairs]
        for number in range(5):
            now = pairs[4 * number : 4 * number + 4]
            self.assertEqual([pair[0]["request"] for pair in now], list(build.REQUESTS))
            self.assertEqual({pair[0]["round"] for pair in now}, {number + 1})
            start, other = ("with", "without") if number % 2 == 0 else ("without", "with")
            self.assertEqual(first[4 * number : 4 * number + 4], [start, other, start, other])
        for request in range(4):
            self.assertEqual(sorted(Counter(first[request::4]).values()), [2, 3])

    def test_a_pilot_has_one_run_of_each_request(self):
        plan = batch.pilot_order()
        self.assertEqual(places_of(plan), [(request, "with") for request in build.REQUESTS])


class StandInTestCase(RunTestCase):
    """Runs batches in a folder of TRIAL, with stand-ins for all that takes long."""

    def setUp(self):
        super().setUp()
        self.name = self.folder.name
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.scratch = Path(scratch.name)
        (self.scratch / "calls").mkdir()
        self.events = self.scratch / "events"
        self.events.touch()
        self.versions, self.stopped = dict(VERSIONS), []
        self.stands_in(batch, "HEAVY_JOB", self.program("wrapper", WRAPPER.format(folder=self.scratch)))
        self.stands_in(batch, "READER_PAUSE", 0)
        for skill in build.SKILL_OF.values():
            folder = self.scratch / "superpowers" / "skills" / skill
            folder.mkdir(parents=True)
            (folder / "SKILL.md").write_text(f"This is {skill}.\n")
        self.stands_in(build, "superpowers_folder", lambda: self.scratch / "superpowers")
        self.stands_in(build, "versions", self.versions_now)
        self.stands_in(build, "make_run", mock.create_autospec(build.make_run, side_effect=self.make_light_run))
        self.stands_in(judge, "judge_run", mock.create_autospec(judge.judge_run, side_effect=self.judge))
        self.stands_in(limit, "stop", mock.create_autospec(limit.stop, side_effect=self.stop))
        self.reader_fails, self.unsure = 0, set()
        environment = mock.patch.dict(os.environ)
        environment.start()
        self.addCleanup(environment.stop)
        # These tests may themselves run under the wrapper.
        os.environ.pop("HEAVY_JOB_HELD", None)

    def stands_in(self, place, name: str, thing) -> None:
        patch = mock.patch.object(place, name, thing)
        patch.start()
        self.addCleanup(patch.stop)

    def program(self, name: str, text: str) -> Path:
        file = self.scratch / name
        file.write_text(text)
        file.chmod(0o755)
        return file

    def step(self, number: int, text: str) -> None:
        """Say what the wrapper does in one of its calls, counted from 0."""
        (self.scratch / f"step-{number}").write_text(text + "\n")

    def versions_now(self) -> dict[str, str]:
        """Return the versions. A step changes the one of gufo when it writes the file `gufo`."""
        file = self.scratch / "gufo"
        return self.versions | ({"gufo": file.read_text().strip()} if file.exists() else {})

    def make_light_run(self, run, request, arm, *, model, base_url, thinking, startup):
        facts = {"request": request, "arm": arm, "model": model, "thinking": thinking, "versions": self.versions_now()}
        skills = {name: build.superpowers_folder() / "skills" / name / "SKILL.md" for name in build.SKILL_OF.values()}
        facts |= {"startup_sha256": None, "skills_sha256": None}
        if arm == "with":
            facts["startup_sha256"] = build.sha256(startup)
            facts["skills_sha256"] = {name: build.sha256(file) for name, file in skills.items()}
        for name in ("inside", "outside"):
            (run / name).mkdir(parents=True)
        build.write_json(run / "outside" / "facts.json", facts)
        return facts

    def judge(self, run, ask):
        with open(self.events, "a") as events:
            events.write(f"judge {run.name}\n")
        folder = run / "outside" / "reader"
        shutil.rmtree(folder, ignore_errors=True)
        if self.reader_fails:
            self.reader_fails -= 1
            folder.mkdir()
            calls = [{"problem": None}, {"problem": "Claude ended with status 1: no network."}]
            build.write_json(folder / "first-turn.json", {"answer": "unsure", "calls": calls})
        end = json.loads((run / "outside" / "end.json").read_text())
        state = {"done": "judged", "too-long": "too-long"}.get(end["state"], judge.COULD_NOT_RUN)
        if folder.exists() or run.name in self.unsure:
            state = judge.COULD_NOT_RUN
        reason = None if state == "judged" else f"The state is {state}."
        verdict = {"state": state, "reason": reason, "points": [], "measures": None}
        build.write_json(run / "outside" / "verdict.json", verdict)
        return verdict

    def stop(self, unit):
        self.stopped.append(unit)
        return True

    def run_all(self, plan=None, **settings) -> tuple[int, str]:
        """Return the status of a batch, and all that it said."""
        plan = batch.order(1) if plan is None else plan
        settings = {"model": "m", "base_url": "b", "startup": STARTUP, "holder": "test", "ask": always} | settings
        with contextlib.redirect_stdout(io.StringIO()) as said:
            status = batch.run_all(self.name, plan, **settings)
        return status, said.getvalue()

    def order(self) -> list[dict]:
        return json.loads((self.folder / "order.json").read_text())

    def states(self) -> dict[str, str | None]:
        """Return the state of each run, by the name of its folder."""
        return {run["run"]: run["state"] for place in self.order() for run in place["runs"]}

    def counted(self) -> list[tuple]:
        """Return the request and the arm of each place that has a counted run, each run by its own facts."""
        found = []
        for place in self.order():
            for run in place["runs"]:
                if run["state"] in ("judged", "too-long"):
                    facts = json.loads((self.folder / run["run"] / "outside" / "facts.json").read_text())
                    self.assertEqual((facts["request"], facts["arm"]), (place["request"], place["arm"]))
                    found.append((facts["request"], facts["arm"]))
        return found

    def calls(self) -> list[list[str]]:
        return [file.read_text().splitlines() for file in sorted((self.scratch / "calls").iterdir())]


class BatchTest(StandInTestCase):
    def test_one_at_a_time(self):
        self.assertEqual(self.run_all()[0], 0)
        runs = [f"run-{number:03d}" for number in range(1, 9)]
        expected = [f"{do} {run}" for run in runs for do in ("start", "judge")]
        self.assertEqual(self.events.read_text().splitlines(), expected)
        self.assertEqual(self.states(), dict.fromkeys(runs, "judged"))
        self.assertEqual(self.counted(), places_of(batch.order(1)))

    def test_lock_is_named(self):
        self.run_all(batch.order(1)[:2], holder="somebody")
        for number, call in enumerate(self.calls(), 1):
            run = str(self.folder / f"run-{number:03d}")
            what = f"prime-agent skills trial, run {number} of 2"
            before = ["run", "--session", "somebody", "--what", what, "--eta", "20", "--uses", "gpu", "--"]
            self.assertEqual(call, [*before, sys.executable, str(build.EXP / "trial.py"), "one", run])

    def test_the_wrapper_is_the_real_one(self):
        command = [sys.executable, "-c", "from skilltrial import batch; print(batch.HEAVY_JOB)"]
        found = subprocess.run(command, cwd=build.EXP, stdout=subprocess.PIPE, text=True).stdout.strip()
        self.assertEqual(found, "/home/francois/.claude/skills/heavy-jobs/heavy-job")
        self.assertTrue(os.access(found, os.X_OK))

    def test_what_is_said_does_not_tell_the_arm(self):
        self.step(2, "ends broken")
        status, said = self.run_all()
        self.assertEqual(status, 0)
        self.assertNotRegex(said + str(self.calls()), r"\bwith(out)?\b")
        self.assertIn("Run 1 of 8, design, in run-001: judged. The session took 1 minute.", said)

    def test_repeat_once_then_stop(self):
        for number in (1, 4, 6, 7):
            self.step(number, "ends broken")
        status, said = self.run_all()
        self.assertEqual(status, 2)
        bad, good = judge.COULD_NOT_RUN, "judged"
        self.assertEqual(list(self.states().values()), [good, bad, good, good, bad, good, bad, bad])
        self.assertEqual([len(place["runs"]) for place in self.order()], [1, 2, 1, 2, 2, 0, 0, 0])
        [last] = [line for line in said.splitlines() if line.startswith("COULD NOT RUN")]
        for words in ("run 5 of 8", "run-007", "run-008", "The state is could not run."):
            self.assertIn(words, last)
        for name in self.states():
            self.assertTrue((self.folder / name / "outside" / "end.json").exists())

        # The user has looked at the cause. The same command tries again, once more with one repeat.
        self.step(8, "ends broken")
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual(self.counted(), places_of(batch.order(1)))

    def test_a_used_repeat_stays_used(self):
        self.step(0, "ends broken")
        self.step(1, "kill -TERM $PPID; exec sleep 30")
        self.step(2, "ends broken")
        self.stop_by_a_signal()
        self.assertEqual(self.run_all()[0], 2)
        self.assertEqual(list(self.states().values()), [judge.COULD_NOT_RUN, "interrupted", judge.COULD_NOT_RUN])

    def test_a_session_without_end_is_could_not_run(self):
        self.step(0, "echo 'disk full'")
        self.assertEqual(self.run_all()[0], 0)
        [first, *_] = self.order()
        self.assertEqual([run["state"] for run in first["runs"]], [judge.COULD_NOT_RUN, "judged"])
        self.assertIn("disk full", first["runs"][0]["reason"])
        self.assertNotIn("judge run-001", self.events.read_text())

    def test_end_json_decides_and_not_the_status(self):
        self.step(0, "ends done; echo 'heavy-job: done, status 2, after 0 min' >&2; exit 2")
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual(self.states()["run-001"], "judged")

    def test_too_long_is_not_repeated(self):
        self.step(3, "ends too-long")
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual(len(self.states()), 8)
        self.assertEqual(self.states()["run-004"], "too-long")

    def stop_by_a_signal(self, plan=None) -> None:
        """Run a batch in which a step sends TERM to this process. The handler is the one of the commands."""
        before = {number: signal.signal(number, trial.stop_on_signal) for number in trial.STOP_SIGNALS}
        try:
            with self.assertRaises(trial.Stopped):
                self.run_all(plan)
        finally:
            for number, handler in before.items():
                signal.signal(number, handler)

    def test_resume(self):
        self.step(6, "echo $$ > pid; kill -TERM $PPID; exec sleep 30")
        plan = batch.order()
        self.stop_by_a_signal(plan)
        self.assertEqual(alive({int((self.scratch / "pid").read_text())}), set())
        unit = session.unit_of(self.folder / "run-007")
        self.assertIn(unit, self.stopped)
        kept = {name: self.contents(name) for name in list(self.states())[:6]}
        self.assertEqual(list(self.states().values()), ["judged"] * 6 + [None])

        self.stopped.clear()
        status, said = self.run_all(plan)
        self.assertEqual(status, 0)
        self.assertIn("6 of the 40 runs are finished", said)
        self.assertEqual(self.stopped[0], unit)
        self.assertEqual({name: self.contents(name) for name in kept}, kept)
        self.assertEqual(self.states()["run-007"], "interrupted")
        self.assertEqual(self.states()["run-008"], "judged")
        self.assertEqual([run["run"] for run in self.order()[6]["runs"]], ["run-007", "run-008"])
        self.assertEqual(self.counted(), places_of(plan))
        self.assertEqual(self.events.read_text().count("start"), 41)

        # Once more, with nothing left to do.
        self.assertEqual(self.run_all(plan)[0], 0)
        self.assertEqual(self.events.read_text().count("start"), 41)

    def contents(self, name: str) -> dict[str, tuple]:
        files = (self.folder / name).rglob("*")
        return {str(file): (file.read_bytes(), file.stat().st_mtime_ns) for file in files if file.is_file()}

    def test_a_finished_session_is_kept_when_the_judging_was_interrupted(self):
        judge.judge_run.side_effect = trial.Stopped("SIGTERM")
        with self.assertRaises(trial.Stopped):
            self.run_all()
        self.assertEqual(self.states(), {"run-001": None})
        judge.judge_run.side_effect = self.judge
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual(len(self.states()), 8)
        self.assertEqual(self.states()["run-001"], "judged")

    def test_a_session_broken_by_the_interruption_is_no_failure(self):
        # At a logout, systemd stops the run's unit too: its driver can still write that the session broke.
        self.step(0, "ends broken; kill -TERM $PPID; exec sleep 30")
        self.stop_by_a_signal()
        self.step(1, "ends broken")
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual(list(self.states().values())[:3], ["interrupted", judge.COULD_NOT_RUN, "judged"])

    def test_a_folder_without_facts_is_done_again(self):
        """The batch can be killed while it builds a folder."""
        build.make_run.side_effect = trial.Stopped("SIGTERM")
        with self.assertRaises(trial.Stopped):
            self.run_all()
        self.assertEqual(self.states(), {"run-001": None})
        build.make_run.side_effect = self.make_light_run
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual(list(self.states().values()), ["interrupted"] + ["judged"] * 8)

    def test_changed_condition_stops(self):
        def another_version():
            self.versions["gufo"] = "0.46.0"

        def another_text():
            settings["startup"] = self.scratch / "startup.md"
            settings["startup"].write_text("Another text.")

        def another_model():
            settings["model"] = "n"

        for change, words in (
            (another_version, "the version of gufo was 0.45.0, is now 0.46.0"),
            (another_text, "the startup text has changed"),
            (another_model, "the model was m, is now n"),
        ):
            with self.subTest(words=words):
                shutil.rmtree(self.folder)
                self.events.write_text("")
                self.versions, settings = dict(VERSIONS), {}
                # After run 3, whose pair begins with the arm that has no added text, comes a run that has it.
                with mock.patch.object(judge, "judge_run", side_effect=self.stop_after(3)):
                    with self.assertRaises(trial.Stopped):
                        self.run_all()
                change()
                status, said = self.run_all(**settings)
                self.assertEqual(status, 2)
                self.assertIn(words, said)
                self.assertIn("run-001", said)
                self.assertEqual(self.events.read_text().count("start"), 3)
                # What is changed back lets the batch go on, and nothing of the attempt is counted.
                self.versions = dict(VERSIONS)
                self.assertEqual(self.run_all()[0], 0)
                self.assertEqual(self.counted(), places_of(batch.order(1)))

    def test_a_run_during_which_something_changes_does_not_count(self):
        changes = (
            ("gufo", "0.45.0", "0.46.0", "the version of gufo was 0.45.0, is now 0.46.0"),
            ("startup.md", "The text.", "Another text.", "the startup text has changed"),
            (
                "superpowers/skills/brainstorming/SKILL.md",
                "The skill.",
                "Another skill.",
                "the text of the skill brainstorming has changed",
            ),
        )
        # Both are runs with the added text, and after the last one no other run would notice.
        for number in (4, 8):
            for file, before, after, words in changes:
                with self.subTest(number=number, words=words):
                    self.begin_anew()
                    for name, text, *_ in changes:
                        (self.scratch / name).write_text(text)
                    self.step(number - 1, f"ends done; printf %s '{after}' > {file}")
                    run = f"run-{number:03d}"
                    status, said = self.run_all(startup=self.scratch / "startup.md")
                    self.assertEqual(status, 2)
                    self.assertEqual(self.states()[run], "interrupted")
                    [reason] = [each["reason"] for each in self.order()[number - 1]["runs"] if each["run"] == run]
                    self.assertIn(words, reason)
                    self.assertIn(reason, said)
                    self.assertNotIn(f"judge {run}", self.events.read_text())
                    self.assertIn("The conditions are no longer those of the first run", said.splitlines()[-1])
                    self.assertEqual(self.events.read_text().count("start"), number)

                    # Once it is changed back, the run is done again, and still has its repeat.
                    (self.scratch / file).write_text(before)
                    self.step(number, "ends broken")
                    self.assertEqual(self.run_all(startup=self.scratch / "startup.md")[0], 0)
                    self.assertEqual(self.counted(), places_of(batch.order(1)))
                    self.assertEqual(list(self.states().values()).count(judge.COULD_NOT_RUN), 1)

    def begin_anew(self) -> None:
        """Forget all runs, and what the wrapper was to do."""
        shutil.rmtree(self.folder)
        shutil.rmtree(self.scratch / "calls")
        (self.scratch / "calls").mkdir()
        for file in self.scratch.glob("step-*"):
            file.unlink()
        self.events.write_text("")

    def test_a_session_broken_by_a_change_does_not_use_the_repeat(self):
        # A switch of the system starts gufo again, and the session breaks.
        for step in ("ends broken", ""):
            with self.subTest(step=step):
                self.begin_anew()
                (self.scratch / "gufo").write_text("0.45.0")
                self.step(0, f"{step}\necho 0.46.0 > gufo")
                self.assertEqual(self.run_all()[0], 2)
                (self.scratch / "gufo").write_text("0.45.0")
                self.step(1, "ends broken")
                self.assertEqual(self.run_all()[0], 0)
                states = [run["state"] for run in self.order()[0]["runs"]]
                self.assertEqual(states, ["interrupted", "interrupted", judge.COULD_NOT_RUN, "judged"])

    def test_a_change_of_what_a_run_does_not_have_leaves_it_alone(self):
        """A run without the added text counts, although that text has changed. The next run with it stops the batch."""
        startup = self.scratch / "startup.md"
        startup.write_text("The text.")
        self.step(1, "ends done; echo more >> startup.md; echo more >> superpowers/skills/brainstorming/SKILL.md")
        status, said = self.run_all(startup=startup)
        self.assertEqual(status, 2)
        self.assertEqual(self.states(), {f"run-{n:03d}": "judged" for n in (1, 2, 3)} | {"run-004": None})
        for words in ("the startup text has changed", "the text of the skill brainstorming has changed"):
            self.assertIn(words, said.splitlines()[-1])

    def test_a_change_after_an_interruption_is_noticed(self):
        judge.judge_run.side_effect = trial.Stopped("SIGTERM")
        with self.assertRaises(trial.Stopped):
            self.run_all()
        judge.judge_run.side_effect = self.judge
        self.versions["gufo"] = "0.46.0"
        status, said = self.run_all()
        self.assertEqual(status, 2)
        self.assertEqual(self.states(), {"run-001": "interrupted", "run-002": None})
        self.assertIn("the version of gufo was 0.45.0, is now 0.46.0", self.order()[0]["runs"][0]["reason"])
        self.assertEqual(self.events.read_text(), "start run-001\n")

    def stop_after(self, runs: int):
        """Judge, and stop the batch as soon as it judges a run after these ones."""

        def judge_until(run, ask):
            verdict = self.judge(run, ask)
            if run.name == f"run-{runs:03d}":
                raise trial.Stopped("SIGTERM")
            return verdict

        return judge_until

    def test_a_failed_reader_is_asked_again(self):
        self.reader_fails = 1
        status, said = self.run_all()
        self.assertEqual(status, 0)
        self.assertIn("no answer about run-001: Claude ended with status 1: no network. The batch asks again in", said)
        self.assertEqual(self.events.read_text().split("\n")[:3], ["start run-001", "judge run-001", "judge run-001"])
        self.assertEqual(self.states(), {f"run-{number:03d}": "judged" for number in range(1, 9)})

    def test_a_reader_that_stays_away_stops_the_batch(self):
        self.reader_fails = 2
        status, said = self.run_all()
        self.assertEqual(status, 2)
        self.assertIn("no network", said)
        self.assertIn("run-001", said)
        self.assertEqual(self.states(), {"run-001": None})
        # The session is not repeated, and its one repeat is still there.
        self.unsure = {"run-001"}
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual(self.events.read_text().count("start run-001"), 1)
        self.assertEqual(list(self.states().values())[:2], [judge.COULD_NOT_RUN, "judged"])

    def test_an_unsure_reader_is_a_run_that_could_not_be_judged(self):
        self.unsure = {"run-001"}
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual(list(self.states().values())[:2], [judge.COULD_NOT_RUN, "judged"])
        self.assertEqual(self.events.read_text().count("judge run-001"), 1)

    def test_a_lock_that_is_not_given_counts_against_no_run(self):
        self.step(1, "echo 'heavy-job: COULD NOT RUN: cannot open the locks'; exit 75")
        status, said = self.run_all()
        self.assertEqual(status, 2)
        self.assertIn("cannot open the locks", said)
        self.assertIn("No session has begun", said)
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual(self.states()["run-002"], "interrupted")

    def test_the_wait_for_the_lock_is_told(self):
        held = "  cpu: HELD by session build, wrapper PID 2\n  gpu: HELD by session training, wrapper PID 1"
        waiting = f"heavy-job: waiting for the gpu lock(s)\n{held}"
        self.step(0, f"echo '{waiting}'; sleep 1.5; ends done")
        self.assertIn("The GPU lock is held by session training. This run waits for it.", self.run_all()[1])

    def test_a_run_that_hangs_is_ended(self):
        self.stands_in(batch, "HANG_SECONDS", 1)
        self.step(0, "echo $$ > pid; : > $run/outside/frames.jsonl; exec sleep 60")
        # Waiting for the lock is not hanging.
        self.step(1, "sleep 3; ends done")
        began = time.monotonic()
        self.assertEqual(self.run_all(batch.order(1)[:1])[0], 0)
        self.assertLess(time.monotonic() - began, 20)
        self.assertEqual(alive({int((self.scratch / "pid").read_text())}), set())
        self.assertEqual(list(self.states().values()), [judge.COULD_NOT_RUN, "judged"])
        self.assertIn("did not end", self.order()[0]["runs"][0]["reason"])

    def test_a_unit_that_goes_on_stops_the_batch(self):
        limit.stop.side_effect = lambda unit: False
        status, said = self.run_all()
        self.assertEqual(status, 2)
        self.assertIn(f"{session.unit_of(self.folder / 'run-001')} still runs", said)
        self.assertEqual(self.events.read_text().count("start"), 1)

    def test_a_full_disk_stops_before_the_run(self):
        usage = shutil.disk_usage(self.folder)._replace(free=10**9)
        with mock.patch("shutil.disk_usage", return_value=usage):
            status, said = self.run_all()
        self.assertEqual(status, 2)
        self.assertIn("1.0 GB", said)
        self.assertEqual(self.states(), {})

    def test_the_memory_survives_a_stop_while_it_is_written(self):
        real = os.replace
        for moment in ("before", "after"):
            with self.subTest(moment=moment):
                writes = iter(range(100))

                def interrupted(old, new):
                    # The third time, run 1 has just been judged.
                    if next(writes) != 2:
                        return real(old, new)
                    if moment == "after":
                        real(old, new)
                    raise trial.Stopped("SIGKILL")

                shutil.rmtree(self.folder)
                self.events.write_text("")
                with mock.patch("os.replace", side_effect=interrupted), self.assertRaises(trial.Stopped):
                    self.run_all()
                self.assertEqual(self.states(), {"run-001": None if moment == "before" else "judged"})
                self.assertEqual(self.run_all()[0], 0)
                self.assertEqual(self.counted(), places_of(batch.order(1)))
                self.assertEqual(self.events.read_text().count("start"), 8)

    def test_a_disk_that_is_full_when_the_memory_is_written(self):
        self.run_all(batch.order(1)[:2])
        before = (self.folder / "order.json").read_text()
        (self.folder / "order.json").write_text(before.replace('"judged"', "null"))
        cut = (self.folder / "order.json").read_text()
        with mock.patch("os.fsync", side_effect=OSError(28, "No space left on device")), self.assertRaises(OSError):
            self.run_all(batch.order(1)[:2])
        self.assertEqual((self.folder / "order.json").read_text(), cut)
        self.assertEqual(self.run_all(batch.order(1)[:2])[0], 0)
        self.assertEqual((self.folder / "order.json").read_text(), before)

    def test_all_is_on_the_disk_before_a_run_counts(self):
        """After a power cut, order.json must not count a run whose files are lost."""
        seen = []
        with mock.patch("os.sync", side_effect=lambda: seen.append(dict(self.states()))):
            self.run_all(batch.order(1)[:2])
        self.assertEqual(seen, [{"run-001": None}, {"run-001": "judged", "run-002": None}])

    def test_the_same_name_cannot_run_twice(self):
        with batch.claimed(self.folder):
            status, said = self.run_all()
        self.assertEqual(status, 2)
        self.assertIn("runs already", said)
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual(self.run_all()[0], 0)

    def test_only_the_lock_says_that_a_batch_runs(self):
        with self.assertRaises(BlockingIOError), batch.claimed(self.folder):
            raise BlockingIOError("the terminal is slow")

    def test_what_may_be_in_the_folder(self):
        (self.folder / "commit").write_text("8457c85\n")
        self.assertEqual(self.run_all()[0], 0)
        self.assertEqual((self.folder / "commit").read_text(), "8457c85\n")

        for files, words in (
            ({"notes": "mine"}, "notes"),
            ({"order.json": "{"}, "order.json"),
            ({"order.json": "{}"}, "order.json"),
        ):
            with self.subTest(files=files):
                shutil.rmtree(self.folder)
                self.folder.mkdir()
                for name, text in files.items():
                    (self.folder / name).write_text(text)
                status, said = self.run_all()
                self.assertEqual(status, 2)
                self.assertIn(words, said)
                self.assertEqual({file.name: file.read_text() for file in self.folder.iterdir()}, files)

    def test_a_name_keeps_its_plan(self):
        self.assertEqual(self.run_all(batch.pilot_order())[0], 0)
        before = (self.folder / "order.json").read_text()
        status, said = self.run_all(batch.order(1))
        self.assertEqual(status, 2)
        self.assertIn("another name", said)
        self.assertEqual((self.folder / "order.json").read_text(), before)

    def test_names_that_cannot_be_used(self):
        longest = 107 - len(f"{limit.TRIAL}//run-000/inside/d.sock")
        for name, good in (
            ("counted", True),
            ("Try_2-b", True),
            ("", False),
            ("two words", False),
            ("a:b", False),
            ("../out", False),
            ("a.b", False),
            ("é", False),
            ("line\n", False),
            ("empty", False),
            ("stand-in-home", False),
            ("session", False),
            ("n" * longest, True),
            ("n" * (longest + 1), False),
        ):
            with self.subTest(name=name):
                if good:
                    self.assertEqual(batch.folder_of(name), limit.TRIAL / name)
                    continue
                with self.assertRaises(batch.Stop):
                    batch.folder_of(name)
                self.name = name
                before = sorted(limit.TRIAL.iterdir())
                self.assertEqual(self.run_all()[0], 2)
                self.assertEqual(sorted(limit.TRIAL.iterdir()), before)

    def test_it_never_runs_under_the_wrapper(self):
        os.environ["HEAVY_JOB_HELD"] = "/run/user/1000/heavy-jobs|gpu:1:2"
        status, said = self.run_all()
        self.assertEqual(status, 2)
        self.assertIn("without heavy-job", said)
        self.assertEqual(self.events.read_text(), "")

    def test_a_missing_startup_text_or_wrapper_begins_nothing(self):
        for settings, wrapper in (({"startup": self.scratch / "none"}, batch.HEAVY_JOB), ({}, self.scratch / "none")):
            with self.subTest(wrapper=wrapper), mock.patch.object(batch, "HEAVY_JOB", wrapper):
                status, said = self.run_all(**settings)
                self.assertEqual(status, 2)
                self.assertIn(str(self.scratch / "none"), said)
                self.assertEqual(list(self.folder.iterdir()), [])

    def test_pilot_is_not_counted(self):
        self.assertEqual(self.run_all(batch.pilot_order())[0], 0)
        with self.assertRaisesRegex(batch.Stop, "never counted"):
            report.write(self.name)
        self.assertFalse((self.folder / "report.md").exists())


def units() -> set[str]:
    """Return the names of the runs' units that systemd knows."""
    command = ["systemctl", "--user", "list-units", "--all", "--plain", "--no-legend", "prime-agent-trial-run-*"]
    lines = subprocess.run(command, stdout=subprocess.PIPE, text=True, check=True).stdout.splitlines()
    return {line.split()[0].removesuffix(".service") for line in lines}


class WholeTest(RunTestCase):
    """The real prime-agent, the real limit and the real judge, with a fake server and a fixed reader."""

    def setUp(self):
        super().setUp()
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.wrapper = Path(scratch.name) / "wrapper"
        self.wrapper.write_text(PLAIN_WRAPPER)
        self.wrapper.chmod(0o755)
        environment = mock.patch.dict(os.environ)
        environment.start()
        self.addCleanup(environment.stop)
        os.environ.pop("HEAVY_JOB_HELD", None)

    def units_of_runs(self) -> set[str]:
        return units() & {session.unit_of(run) for run in self.folder.glob("run-*")}

    def run_all(self, plan: list[dict], base_url: str) -> int:
        settings = {"model": build.MODEL, "base_url": base_url, "startup": STARTUP, "holder": "test", "ask": always}
        with mock.patch.object(batch, "HEAVY_JOB", self.wrapper), contextlib.redirect_stdout(io.StringIO()):
            return batch.run_all(self.folder.name, plan, **settings)

    def states(self) -> list[list[str]]:
        order = json.loads((self.folder / "order.json").read_text())
        return [[run["state"] for run in place["runs"]] for place in order]

    def test_whole_pass(self):
        skill = f"{limit.INSIDE}/cfg/skills/brainstorming/SKILL.md"
        script = [
            *(Cell(f"print(open('{skill}').read())"), "Per book or per friend?", "Here is the design. Do you agree?"),
            "Per book or per friend?",
            *("It is written.", "It is written."),
            *("One test fails.", "One test fails."),
            *("It makes a key for sorting.", "It makes a key for sorting."),
        ]
        base_url, requests = serve(script)
        self.assertEqual(self.run_all(batch.order(1), base_url), 0)
        self.assertEqual(len(requests), len(script))
        self.assertEqual(self.states(), [["judged"]] * 8)
        text = report.write(self.folder.name).read_text()
        self.assertIn("behaviour passes in 1 of 1 run, loading in 1 of 1, and both together in 1 of 1", text)
        self.assertEqual(self.units_of_runs(), set())

    def test_a_killed_batch_leaves_nothing_and_goes_on(self):
        answers = ["Per book or per friend?", "Here is the design. Do you agree?", "Per book or per friend?"]
        base_url, requests = serve([Silence(), Silence(), *answers])
        for number in (signal.SIGKILL, signal.SIGTERM):
            with self.subTest(signal=number.name):
                heard = len(requests)
                command = [sys.executable, "-c", BATCH, self.folder.name, self.wrapper, base_url, "2"]
                process = subprocess.Popen(command, cwd=build.EXP, stdout=subprocess.PIPE, text=True)
                self.addCleanup(process.stdout.close)
                self.wait_until(lambda: len(requests) > heard, 30)
                self.assertEqual(len(self.units_of_runs()), 1)
                process.send_signal(number)
                status = process.wait(30)
                self.wait_until(lambda: not self.units_of_runs(), 15)
                if number == signal.SIGTERM:
                    self.assertEqual(status, 2)
                    self.assertIn("COULD NOT RUN: stopped by SIGTERM", process.stdout.read())
        self.assertEqual(self.run_all(batch.order(1)[:2], base_url), 0)
        self.assertEqual(self.states(), [["interrupted", "interrupted", "judged"], ["judged"]])
        self.assertEqual(self.units_of_runs(), set())

    def wait_until(self, condition, seconds: float) -> None:
        end = time.monotonic() + seconds
        while not condition():
            self.assertLess(time.monotonic(), end, "it takes too long")
            time.sleep(0.05)
