"""Whole sessions: the real prime-agent under the limit, with a fake server in the place of the model."""

import hashlib
import io
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import time
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest import mock

from skilltrial import build, limit, session
from skilltrial.session import Broken, Session, drive, ending_of, unit_of
from tests.fake_server import Cell, Cut, CutThought, Failure, Silence, Thought, serve
from tests.new_run import RunTestCase, alive, processes_of, replaced

END_TURN = "await rlm.end_turn()"
SKILLS = ("brainstorming", "test-driven-development", "verification-before-completion")
# In the place of prime-agent: the same daemon, in a shell that needs 8 more seconds to end when it is stopped.
# systemd sends TERM once more to a process that appears meanwhile, so the sleep has to ignore it.
SLOW_TO_STOP = """#!/bin/sh
trap 'trap "" TERM; sleep 8; exit' TERM
{program} "$@" &
wait
"""


def state_of(unit: str) -> str:
    command = ["systemctl", "--user", "show", "--property=ActiveState", "--value", f"{unit}.service"]
    return subprocess.run(command, stdout=subprocess.PIPE, text=True, check=True).stdout.strip()


def wait_until(condition, seconds: float):
    """Return the first true answer of a function, or its last answer when the time is up."""
    end = time.monotonic() + seconds
    while not (answer := condition()) and time.monotonic() < end:
        time.sleep(0.05)
    return answer


def sleeping(unit: str) -> set[int]:
    """Return the PIDs of a unit's processes if one of them is a sleep, else nothing."""
    pids = processes_of(unit)
    for pid in pids:
        try:
            if Path(f"/proc/{pid}/comm").read_text() == "sleep\n":
                return pids
        except (FileNotFoundError, ProcessLookupError):
            pass
    return set()


class SessionTestCase(RunTestCase):
    def prepare(self, script: list[str], arm: str = "with", name: str = "run", **settings) -> tuple[Path, list[dict]]:
        """Make a run whose model is a fake server. The test fails when the server gets no request."""
        base_url, requests = serve(script)
        self.addCleanup(self.assertTrue, requests, "the fake server got no request")
        return self.make_run(name, arm=arm, base_url=base_url, **settings), requests

    def in_background(self, run: Path, messages: list[str], **settings):
        """Drive a run in a thread. Return its future, and the PIDs of its unit once a sleep runs in it."""
        threads = ThreadPoolExecutor(1)
        self.addCleanup(threads.shutdown)
        future = threads.submit(drive, run, messages, **settings)
        self.addCleanup(limit.stop, unit_of(run))
        pids = wait_until(lambda: sleeping(unit_of(run)) or future.done(), 20)
        if not isinstance(pids, set) or not pids:
            raise RuntimeError("no sleep was started")
        return future, pids

    def assert_nothing_left(self, run: Path, pids: set[int]) -> None:
        self.assertIn(state_of(unit_of(run)), ("inactive", "failed"))
        self.assertEqual(alive(pids), set())

    def entries(self, run: Path, end: dict) -> list[dict]:
        """Return the session's record, checked against end.json."""
        content = (run / "inside" / end["session"]["file"]).read_bytes()
        self.assertEqual(hashlib.sha256(content).hexdigest(), end["session"]["sha256"])
        entries = [json.loads(line) for line in content.splitlines()]
        self.assertEqual(len(entries), end["session"]["lines"])
        return entries

    def said(self, entries: list[dict], role: str) -> list[str]:
        """Return the texts of one role, in order."""
        messages = [entry["message"] for entry in entries if entry["type"] == "message"]
        return [
            part["text"]
            for message in messages
            if message["role"] == role
            for part in message["content"]
            if part["type"] == "text"
        ]

    def copies(self, run: Path) -> list[tuple[dict, Path]]:
        """Return what each copy says about itself, with the folder of its files."""
        folders = sorted((run / "outside" / "copies").iterdir())
        return [(json.loads((folder / "copy.json").read_text()), folder / "repo") for folder in folders]


class SessionTest(SessionTestCase):
    def test_two_messages(self):
        run, requests = self.prepare(["First answer.", "Second answer."])
        before = time.time()
        end = drive(run, ["One.", "Two."])
        self.assertEqual(json.loads((run / "outside" / "end.json").read_text()), end)
        self.assertEqual((end["state"], end["reason"], end["unit"]), ("done", None, unit_of(run)))
        self.assertEqual(state_of(unit_of(run)), "inactive")
        self.assertEqual(len(requests), 2)

        entries = self.entries(run, end)
        self.assertEqual(self.said(entries, "user"), ["One.", "Two."])
        self.assertEqual(self.said(entries, "assistant"), ["First answer.", "Second answer."])
        first, second = end["turns"]
        self.assertEqual(self.said(entries[: first["entries"]], "assistant"), ["First answer."])
        self.assertEqual(self.said(entries[: first["entries"]], "user"), ["One."])
        self.assertEqual((first["ending"], second["ending"]), ("answer", "answer"))
        self.assertEqual(self.said(entries[: second["entries"]], "assistant"), ["First answer.", "Second answer."])
        times = [before, end["started"], first["sent"], first["ended"], second["sent"], second["ended"], end["ended"]]
        self.assertEqual(times, sorted(times))
        self.assertLess(end["ended"], time.time())
        self.assertEqual((end["tokens"]["input"], end["tokens"]["output"]), (200, 20))

        copies = self.copies(run)
        self.assertEqual([(copy["kind"], copy["turn"]) for copy, _ in copies], [("start", 0), ("turn", 1), ("turn", 2)])
        commit = json.loads((run / "outside" / "facts.json").read_text())["commit"]
        self.assertEqual({copy["head"] for copy, _ in copies}, {commit})
        frames = [json.loads(line) for line in (run / "outside" / "frames.jsonl").read_text().splitlines()]
        self.assertEqual(frames[0]["frame"]["type"], "daemon_hello")
        self.assertGreater(frames[0]["time"], before)
        ends = [frame for frame in frames if frame["frame"].get("event", {}).get("type") == "turn_end"]
        self.assertEqual(len(ends), 2)

    def test_waits_for_a_running_command(self):
        # prime-agent gives an awaited command back to the model after 30 seconds, still running.
        cell = Cell("r = await bash('sleep 35; echo woke')\nprint(r.exit_code)")
        run, requests = self.prepare([cell, "The command is still running.", "The command has ended."])
        end = drive(run, ["Go."])
        self.assertEqual((end["state"], end["reason"]), ("done", None))
        entries = self.entries(run, end)
        [turn] = end["turns"]
        answers = self.said(entries[: turn["entries"]], "assistant")
        self.assertEqual(answers, ["The command is still running.", "The command has ended."])
        self.assertEqual(self.said(entries, "toolResult")[0].splitlines()[0], "None")
        [notice] = [entry for entry in entries if entry["type"] == "custom_message"]
        self.assertIn("woke", notice["content"])
        self.assertGreaterEqual(turn["ended"] - turn["sent"], 35)

    def test_waits_for_a_handle_never_awaited(self):
        run, requests = self.prepare([Cell("h = bash('sleep 20; echo woke')"), "It runs.", "It has ended."])
        end = drive(run, ["Go."])
        self.assertEqual((end["state"], end["reason"]), ("done", None))
        [turn] = end["turns"]
        self.assertGreaterEqual(turn["ended"] - turn["sent"], 20)
        answers = self.said(self.entries(run, end)[: turn["entries"]], "assistant")
        self.assertEqual(answers, ["It runs.", "It has ended."])

    def test_the_end_of_a_turn_needs_both_answers(self):
        # In a real session each of the two answers comes late enough to hide a mistake in the other.
        run = self.make_run("run", base_url="http://localhost:1/v1")
        asked = []
        answers = [
            {"outstandingBackgroundJobs": 1},
            {"outstandingBackgroundJobs": 0},
            {"activities": [{"status": "finished"}, {"status": "running"}]},
            {"outstandingBackgroundJobs": 0},
            {"activities": [{"status": "finished"}, {"status": "finished"}]},
            # The end of a command can wake the model just after a quiet answer.
            {"outstandingBackgroundJobs": 1},
            {"outstandingBackgroundJobs": 0},
            {"activities": []},
            {"outstandingBackgroundJobs": 0},
            {"activities": []},
        ]

        def ask(command, until, **fields):
            asked.append(command)
            return answers[len(asked) - 1]

        waiting = Session(run, None)
        with mock.patch.object(waiting, "ask", ask), mock.patch.object(waiting, "pause") as pause:
            waiting.wait_for_quiet(0)
        wait, commands = "wait_for_headless_completion", "list_kernel_bash"
        self.assertEqual(asked, [wait, *[wait, commands] * 2, wait, *[wait, commands] * 2])
        self.assertEqual(pause.call_count, 5)

    def test_time_limit(self):
        run, requests = self.prepare([Cell("await bash('sleep 60')")])
        future, pids = self.in_background(run, ["Go."], limit_s=5)
        end = future.result(30)
        self.assertEqual(end["state"], "too-long")
        self.assertIn("5 seconds", end["reason"])
        self.assertEqual(end["turns"], [])
        self.assertEqual(end["tokens"]["output"], 10)
        self.assertTrue(5 <= end["ended"] - end["started"] < 7, end)
        self.assert_nothing_left(run, pids)
        self.assertEqual(self.said(self.entries(run, end), "user"), ["Go."])

    def test_time_limit_covers_all_messages(self):
        cells = [Cell("import time; time.sleep(1)"), "First answer.", Cell("await bash('sleep 60')")]
        run, requests = self.prepare(cells)
        end = drive(run, ["One.", "Two."], limit_s=9)
        self.assertEqual((end["state"], len(end["turns"])), ("too-long", 1))
        self.assertGreater(end["turns"][0]["ended"] - end["started"], 1)
        self.assertTrue(9 <= end["ended"] - end["started"] < 11, end)

    def test_server_error(self):
        run, requests = self.prepare([])
        end = drive(run, ["Go."])
        self.assertEqual(end["state"], "broken")
        self.assertIn("500 the script has ended", end["reason"])
        self.assertEqual((end["turns"], end["retries"]), ([], {"errors": 3, "silent": 0}))
        self.assertEqual(state_of(unit_of(run)), "inactive")

    def test_a_server_that_fails_is_not_too_long(self):
        for name, script in (("waits-to-retry", []), ("no-answer-to-the-retry", [Failure("busy"), Silence()])):
            with self.subTest(name=name):
                run, requests = self.prepare(script, name=name)
                end = drive(run, ["Go."], limit_s=5)
                self.assertEqual(end["state"], "broken")
                self.assertIn("not finished after 5 seconds", end["reason"])
                self.assertIn(f"500 {script[0] if script else 'the script has ended'}", end["reason"])
                self.assertGreater(end["retries"]["errors"], 0)

    def test_a_server_that_says_nothing_shows(self):
        run, requests = self.prepare([Silence()])
        end = drive(run, ["Go."], limit_s=5)
        self.assertEqual((end["state"], end["retries"]), ("too-long", {"errors": 0, "silent": 0}))
        self.assertTrue(end["started"] <= end["last_frame"] < end["ended"] - 3, end)

    def test_a_retry_after_silence_at_the_limit_is_too_long(self):
        run, requests = self.prepare([""] * 4)
        end = drive(run, ["Go."], limit_s=4)
        self.assertEqual(end["state"], "too-long")
        self.assertEqual(end["retries"]["errors"], 0)
        self.assertGreater(end["retries"]["silent"], 0)

    def test_when_the_server_is_failing(self):
        def row(kind: str, **message) -> dict:
            return {"type": kind, "message": {"role": "assistant", "content": [], **message}}

        failed = row("message_end", stopReason="error", errorMessage="busy")
        retry = {"type": "auto_retry_start", "errorMessage": "busy"}
        silent = {"type": "auto_retry_start", "errorMessage": "The model ended its reply with no visible answer"}
        writes = row("message_update")
        whole = row("message_end", stopReason="stop")
        for name, events, failing in (
            ("an error", [failed], "busy"),
            ("waiting", [failed, retry], "busy"),
            ("asked again", [failed, retry, row("message_start")], "busy"),
            ("the model writes again", [failed, retry, row("message_start"), writes], None),
            ("a whole answer", [failed, retry, whole], None),
            ("a silent answer", [whole, silent], None),
        ):
            with self.subTest(name=name):
                run = self.make_run(name.replace(" ", "-"), base_url="http://localhost:1/v1")
                listening = Session(run, io.BytesIO())
                for event in events:
                    frame = {"type": "session_event", "activeSessionId": None, "event": event}
                    listening.lines.append(json.dumps(frame).encode())
                    listening.receive(0)
                self.assertEqual(listening.failing, failing)

    def test_an_error_that_passes_is_no_error(self):
        # prime-agent asks again after an error.
        run, requests = self.prepare([Failure("busy"), "An answer."])
        end = drive(run, ["Go."])
        self.assertEqual((end["state"], end["reason"], len(requests)), ("done", None, 2))
        self.assertEqual(end["retries"], {"errors": 1, "silent": 0})

    def test_a_model_that_says_nothing_or_too_much(self):
        # prime-agent asks again three times after an answer without text.
        cell = Cell("print(1)", text="All is done.")
        for name, script, ending, silent in (
            ("silent", [""] * 4, "silent", 3),
            ("only-thinking", [Thought("I think.")] * 4, "silent", 3),
            ("silent-after-a-cell", [cell, *[""] * 4], "silent", 3),
            ("cut", [Cut("Half an ans")], "cut", 0),
            ("cut-thinking", [CutThought("I think and")], "cut", 0),
        ):
            with self.subTest(name=name):
                run, requests = self.prepare([*script, "Second answer."], name=name)
                end = drive(run, ["One.", "Two."])
                self.assertEqual((end["state"], end["reason"]), ("done", None))
                self.assertEqual([turn["ending"] for turn in end["turns"]], [ending, "answer"])
                self.assertEqual(end["retries"], {"errors": 0, "silent": silent})
                self.assertEqual(self.said(self.entries(run, end), "user"), ["One.", "Two."])

    def test_a_woken_model_that_says_nothing(self):
        # prime-agent accepts an empty answer to the notice of an ended command.
        run, requests = self.prepare([Cell("h = bash('sleep 2')"), "It runs.", ""])
        end = drive(run, ["Go."])
        self.assertEqual((end["state"], len(requests)), ("done", 3))
        self.assertEqual([turn["ending"] for turn in end["turns"]], ["silent"])

    def test_a_turn_can_end_without_a_last_text(self):
        polling = [Cell("print('waiting')")] * 7
        for name, script, ending, said in (
            ("text-and-call", [Cell(END_TURN, text="All is done.")], "call", ["All is done."]),
            ("bare-call", [Cell("print(1)", text="All is done."), Cell(END_TURN)], "call", ["All is done."]),
            ("polling", polling, "polling", []),
            ("only-the-words", [Cell(f"print('{END_TURN}')"), "All is done."], "answer", ["All is done."]),
            ("only-the-mark", [Cell("print('turn ended', end='')"), "All is done."], "answer", ["All is done."]),
        ):
            with self.subTest(name=name):
                run, requests = self.prepare(script, name=name)
                end = drive(run, ["Go."])
                self.assertEqual((end["state"], end["reason"]), ("done", None))
                self.assertEqual([turn["ending"] for turn in end["turns"]], [ending])
                self.assertEqual(len(requests), len(script))
                self.assertEqual(self.said(self.entries(run, end), "assistant"), said)

    def test_a_call_does_not_end_a_turn_while_a_command_runs(self):
        cell = Cell(f"h = bash('sleep 20; echo woke')\n{END_TURN}", text="It runs.")
        run, requests = self.prepare([cell, "It has ended."])
        end = drive(run, ["Go."])
        self.assertEqual((end["state"], end["reason"]), ("done", None))
        [turn] = end["turns"]
        self.assertEqual(turn["ending"], "answer")
        self.assertGreaterEqual(turn["ended"] - turn["sent"], 20)
        answers = self.said(self.entries(run, end)[: turn["entries"]], "assistant")
        self.assertEqual(answers, ["It runs.", "It has ended."])

    def test_an_ending_that_nobody_wanted(self):
        for reason, results in (
            ("toolUse", []),
            ("toolUse", ["await rlm.end_turn()"]),
            ("toolUse", ["turn ended\n"]),
            ("toolUse", ["turn ended\nand more"]),
            ("error", ["turn ended"]),
            ("aborted", ["turn ended"]),
        ):
            with self.subTest(reason=reason, results=results), self.assertRaisesRegex(Broken, reason):
                ending_of({"stopReason": reason}, results)
        with self.assertRaisesRegex(Broken, "no answer"):
            ending_of(None, [])
        for content, ending in (
            ([{"type": "text", "text": "Done."}], "answer"),
            ([{"type": "thinking", "thinking": "I think."}], "silent"),
            ([{"type": "text", "text": " \n"}], "silent"),
            ([], "silent"),
        ):
            self.assertEqual(ending_of({"stopReason": "stop", "content": content}, []), ending)
        # One call that ends the turn is enough, whatever other cells the message holds.
        self.assertEqual(ending_of({"stopReason": "toolUse"}, ["1\n\nturn ended", "2\n"]), "call")

    def test_killed_driver_stops_its_unit(self):
        for name, stop, to_group in (
            ("KILL", signal.SIGKILL, False),
            ("TERM", signal.SIGTERM, False),
            ("TERM-to-the-group", signal.SIGTERM, True),
        ):
            with self.subTest(name=name):
                run, requests = self.prepare([Cell("await bash('sleep 600')")], name=name)
                unit = unit_of(run)
                if to_group:
                    program = shutil.which("prime-agent", path=limit.PROGRAMS)
                    (run / "inside" / "bin" / "prime-agent").write_text(SLOW_TO_STOP.format(program=program))
                    (run / "inside" / "bin" / "prime-agent").chmod(0o755)
                command = [sys.executable, build.EXP / "trial.py", "one", run]
                driver = subprocess.Popen(command, stdout=subprocess.PIPE, text=True, start_new_session=True)
                self.addCleanup(driver.stdout.close)
                self.addCleanup(limit.stop, unit)
                self.addCleanup(driver.wait)
                self.addCleanup(driver.kill)
                pids = wait_until(lambda: sleeping(unit), 20)
                if not pids:
                    raise RuntimeError("no sleep was started")

                begin = time.monotonic()
                if to_group:
                    os.killpg(driver.pid, stop)
                    time.sleep(1)
                    # heavy-job can send it again. It must not end the `systemctl` that waits for the unit.
                    os.killpg(driver.pid, stop)
                    driver.wait(20)
                    self.assertIn(state_of(unit), ("inactive", "failed"), "the driver ended before its unit")
                    self.assertGreater(time.monotonic() - begin, 8, "the unit did not take its time to stop")
                else:
                    driver.send_signal(stop)
                    driver.wait(20)
                gone = wait_until(
                    lambda: state_of(unit) in ("inactive", "failed") and not alive(pids),
                    10 - (time.monotonic() - begin),
                )
                self.assertTrue(gone, "something is left of the unit after 10 seconds")
                self.assertFalse((run / "outside" / "end.json").exists())
                if stop == signal.SIGTERM:
                    self.assertEqual(driver.returncode, 2)
                    self.assertIn("COULD NOT RUN: stopped by SIGTERM", driver.stdout.read())

    def test_daemon_dies(self):
        run, requests = self.prepare([Cell("await bash('sleep 60')")])
        future, pids = self.in_background(run, ["Go."])
        self.assertTrue(limit.stop(unit_of(run)))
        end = future.result(30)
        self.assertEqual(end["state"], "broken")
        self.assertTrue(end["reason"])
        self.assertEqual(end["turns"], [])
        self.assert_nothing_left(run, pids)

    def test_a_lost_worker_is_not_the_model(self):
        # The model has given the word back, so no turn fails when prime-agent loses the worker.
        run, requests = self.prepare([Cell("h = bash('sleep 15')"), "It runs."])
        future, pids = self.in_background(run, ["Go."])
        if not wait_until(lambda: len(requests) == 2, 10):
            raise RuntimeError("the model did not give the word back")
        time.sleep(1)
        [worker] = [pid for pid in pids if b"prime-agent\0worker" in Path(f"/proc/{pid}/cmdline").read_bytes()]
        os.kill(worker, signal.SIGKILL)
        end = future.result(30)
        self.assertEqual(end["state"], "broken")
        self.assertIn("lost the session's worker", end["reason"])
        self.assert_nothing_left(run, pids)

    def test_a_kernel_ended_by_the_model_is_the_model(self):
        run, requests = self.prepare([Cell("import os; os._exit(1)"), "The end."])
        end = drive(run, ["Go."])
        self.assertEqual((end["state"], end["reason"]), ("done", None))

    def test_the_log_of_the_daemon(self):
        run = self.make_run("run", base_url="http://localhost:1/v1")
        logs = run / "inside" / "cfg" / "logs"
        log = logs / "d.sock.684382e0.log"
        with self.assertRaises(FileNotFoundError):
            session.lost_worker(run, 0)
        logs.mkdir()
        with self.assertRaises(FileNotFoundError):
            session.lost_worker(run, 0)
        begin = "supervisor started pid 2\n"
        lost = "[2026-12-30T15:39:56.718Z] session worker d4742d70631a exited unexpectedly; restarting in 250ms\n"
        when = 1798645196.718
        for text, before, answer in (
            (lost, when + 1, True),
            # Stopping the unit ends the worker too.
            (lost, when - 1, False),
            (lost.replace("exited unexpectedly", "stopped intentionally"), when + 1, False),
            ("the model wrote: " + lost, when + 1, False),
            ("[9999-99-99T99:99:99.999Z] session worker x exited unexpectedly\n\udcff", when + 1, False),
            ("", when + 1, False),
        ):
            with self.subTest(text=text, before=before):
                log.write_bytes((begin + text).encode(errors="surrogateescape"))
                self.assertIs(session.lost_worker(run, before), answer)
        # The daemon makes a new file when the old one is gone.
        log.write_text(lost.replace("exited unexpectedly", "stopped intentionally"))
        with self.assertRaisesRegex(OSError, "beginning"):
            session.lost_worker(run, when)
        log.unlink()
        log.symlink_to("/etc/hostname")
        with self.assertRaises(OSError):
            session.lost_worker(run, when)

    def test_a_log_that_cannot_be_read_is_broken(self):
        run, requests = self.prepare([Cell("import os; os.rename('../cfg/logs', '../cfg/gone')"), "Done."])
        end = drive(run, ["Go."])
        self.assertEqual(end["state"], "broken")
        self.assertIn("the log of prime-agent cannot be read", end["reason"])

    def test_out_of_memory_is_named(self):
        run, requests = self.prepare([Cell("much = b'x' * 900_000_000")])
        with mock.patch.object(limit, "MEMORY_MAX", "500M"):
            end = drive(run, ["Go."])
        self.assertEqual(end["state"], "broken")
        self.assertIn("oom-kill", end["reason"])

    def test_level_and_model_sent(self):
        run, requests = self.prepare([Cell("print(1)"), "Done."])
        self.assertEqual(drive(run, ["Go."])["state"], "done")
        self.assertEqual(len(requests), 2)
        for request in requests:
            self.assertEqual((request["reasoning_effort"], request["model"]), ("max", build.MODEL))
        run, requests = self.prepare(["Done."], name="other", model="another", thinking="low")
        self.assertEqual(drive(run, ["Go."])["state"], "done")
        [request] = requests
        self.assertEqual((request["reasoning_effort"], request["model"]), ("low", "another"))

    def test_arms_send_the_same_words(self):
        first = {}
        for arm in ("with", "without"):
            run, requests = self.prepare(["Done."], arm=arm, name=arm)
            end = drive(run, build.messages("design", arm)[:1])
            self.assertEqual(end["state"], "done", end["reason"])
            request = first[arm] = requests[0]
            system = request["messages"][0]
            session = Path(end["session"]["file"]).stem
            for line, value, word in (("Conversation log: ", session, "SESSION"), ("Current date: ", None, "DATE")):
                [found] = [text for text in system["content"].splitlines() if text.startswith(line)]
                self.assertEqual(system["content"].count(found), 1)
                value = value or found.removeprefix(line)
                self.assertEqual(found.count(value), 1)
                system["content"] = system["content"].replace(found, found.replace(value, word))

        words = first["with"]["messages"][0]["content"]
        startup = (build.EXP / "startup" / "APPEND_SYSTEM.md").read_text()
        self.assertEqual(words.count(startup), 1)
        # prime-agent puts an empty line before the added text.
        words = words.replace(f"\n\n{startup}", "")
        for skill in SKILLS:
            words, removed = re.subn(rf"  <skill>\n    <name>{skill}</name>\n(    <.*\n)+  </skill>\n", "", words)
            self.assertEqual(removed, 1, skill)
        self.assertNotEqual(words, first["with"]["messages"][0]["content"])
        first["with"]["messages"][0]["content"] = words
        self.assertEqual(first["with"], first["without"])
        self.assertIn(build.messages("design", "with")[0], json.dumps(first["with"]["messages"][-1]))

    def test_copies_follow_the_cells(self):
        # The second cell waits, so that the copy after the first one is made before the commit.
        commit = "subprocess.run('git add . && git commit -qm More', shell=True, check=True)"
        commit = f"import subprocess, time\ntime.sleep(1)\n{commit}"
        run, requests = self.prepare([Cell("open('new.txt', 'w').write('x')"), Cell(commit), "Done."])
        end = drive(run, ["Go."])
        self.assertEqual(end["state"], "done", end["reason"])
        (start, before), (first, written), (second, _), (last, _) = self.copies(run)
        self.assertFalse((before / "new.txt").exists())
        self.assertTrue((before / "shelf" / "text.py").exists())
        self.assertFalse((before / ".git").exists())
        self.assertEqual((written / "new.txt").read_text(), "x")
        self.assertEqual([copy["kind"] for copy in (start, first, second, last)], ["start", "cell", "cell", "turn"])
        calls = [
            part["id"]
            for entry in self.entries(run, end)
            if entry["type"] == "message" and entry["message"]["role"] == "assistant"
            for part in entry["message"]["content"]
            if part["type"] == "toolCall"
        ]
        self.assertEqual([copy["toolCallId"] for copy in (first, second)], calls)
        names = [folder.name for folder in sorted((run / "outside" / "copies").iterdir())]
        self.assertEqual(names, ["000-start", "001-cell-call_1", "002-cell-call_2", "003-turn-1"])
        self.assertEqual(first["head"], start["head"])
        self.assertNotEqual(second["head"], start["head"])
        self.assertEqual(last["head"], second["head"])
        self.assertEqual([copy["left_out"] for copy in (start, first, second, last)], [[], [], [], []])

    def test_test_runs_are_logged(self):
        run_tests = "python3 -m unittest tests.test_text"
        cells = [Cell(f"await bash({command!r})") for command in (run_tests, f"bash -lc '{run_tests}'")]
        run, requests = self.prepare([*cells, "Done."])
        self.assertEqual(drive(run, ["Go."])["state"], "done")
        lines = (run / "inside" / "testlog" / "runs.jsonl").read_text().splitlines()
        self.assertEqual(len(lines), 4)
        start, end = [json.loads(line) for line in lines[:2]]
        self.assertEqual((start["event"], end["event"], end["failing"]), ("start", "end", []))
        self.assertEqual(end["ran"], len(start["tests"]))
        self.assertTrue((run / "inside" / "testlog" / "001" / "shelf" / "text.py").exists())

    def test_wrong_skills_send_nothing(self):
        base_url, requests = serve(["Done."])
        too_many = self.make_run("too-many", arm="without", base_url=base_url)
        build.copy_skill("brainstorming", too_many / "inside" / "cfg" / "skills" / "brainstorming")
        missing = self.make_run("missing", arm="with", base_url=base_url)
        shutil.rmtree(missing / "inside" / "cfg" / "skills" / "test-driven-development")
        # On a busy machine, prime-agent can need more than 3 seconds to make the session.
        with mock.patch("skilltrial.session.READY_SECONDS", 8):
            for run, skill in ((too_many, "brainstorming"), (missing, "test-driven-development")):
                with self.subTest(run=run.name):
                    end = drive(run, ["Go."])
                    self.assertEqual((end["state"], end["started"], end["turns"]), ("broken", None, []))
                    self.assertIn(skill, end["reason"])
                    self.assertEqual(state_of(unit_of(run)), "inactive")
        self.assertEqual(requests, [])

    def test_a_daemon_that_does_not_start(self):
        run = self.make_run("silent", base_url="http://localhost:1/v1")
        (run / "inside" / "bin" / "prime-agent").write_text("#!/bin/sh\necho not today\n")
        (run / "inside" / "bin" / "prime-agent").chmod(0o755)
        with mock.patch("skilltrial.session.READY_SECONDS", 1):
            end = drive(run, ["Go."])
        self.assertEqual((end["state"], end["session"], end["last_frame"]), ("broken", None, None))
        self.assertIn("d.sock", end["reason"])
        run = self.make_run("no-unit", base_url="http://localhost:1/v1")
        with replaced(self.folder, "systemd-run", "echo no units today >&2; exit 1"):
            end = drive(run, ["Go."])
        self.assertEqual(end["state"], "broken")
        self.assertIn("no units today", end["reason"])

    def test_a_unit_that_does_not_stop(self):
        run, requests = self.prepare(["Done."])
        # `systemd-run` waits for the end of the unit.
        waits = mock.patch.object(subprocess.Popen, "wait", side_effect=subprocess.TimeoutExpired("systemd-run", 10))
        with mock.patch.object(limit, "stop", return_value=False), waits:
            end = drive(run, ["Go."])
        self.assertEqual((end["state"], len(end["turns"])), ("broken", 1))
        self.assertIn("could not be stopped", end["reason"])
        self.assertTrue(limit.stop(unit_of(run)))

    def test_a_used_folder_is_refused(self):
        run = self.make_run("used", base_url="http://localhost:1/v1")
        (run / "outside" / "frames.jsonl").write_text("")
        with mock.patch.object(limit, "start") as start:
            with self.assertRaises(FileExistsError):
                drive(run, ["Go."])
        start.assert_not_called()

    def test_each_run_has_its_own_unit(self):
        units = [unit_of(self.folder / name) for name in ("one/run-001", "one/run-002", "two/run-001")]
        self.assertEqual(len(set(units)), 3)
        self.assertEqual(units[0], unit_of(self.folder / "two" / ".." / "one" / "run-001"))
        for unit in units:
            limit.check_unit(unit)

    def test_fake_server_is_used(self):
        # Every case that calls `prepare` fails when its server got no request. This shows that it does.
        class Idle(SessionTestCase):
            def sends_nothing(self):
                self.prepare(["Done."])

        result = unittest.TestResult()
        Idle("sends_nothing").run(result)
        [(_, text)] = result.failures
        self.assertIn("the fake server got no request", text)
