"""The commands of trial.py."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import trial
from skilltrial import batch, build, limit, reader, report
from tests.new_run import replaced


class MadeUp(unittest.TestCase):
    """Tests with a known outcome. Their names keep them out of the discovery."""

    def passes(self):
        """The sky is up."""

    def fails(self):
        """The sky is green."""
        self.fail("it is blue\nand more")

    def fails_in_one_part(self):
        """The sky is blue, day and night."""
        for time in ("day", "night"):
            with self.subTest(time=time):
                self.assertEqual(time, "day")

    def breaks(self):
        """The sky can be seen."""
        raise RuntimeError("there is no window")

    def is_skipped(self):
        """The sky is near."""
        self.skipTest("not today")


class CheckTest(unittest.TestCase):
    def test_a_point_has_three_outcomes(self):
        for name, status, start in (
            ("passes", 0, "pass: The sky is up."),
            ("fails", 1, "FAIL: The sky is green. it is blue"),
            ("fails_in_one_part", 1, "FAIL: The sky is blue, day and night. 'night' != 'day'"),
            ("breaks", 2, "COULD NOT RUN: The sky can be seen. there is no window"),
            ("is_skipped", 2, "COULD NOT RUN: The sky is near. not today"),
        ):
            with self.subTest(name=name):
                self.assertEqual(trial.try_point(MadeUp(name)), (status, start))

    def test_status_of_all_points(self):
        for statuses, expected in (([0, 0], 0), ([0, 2], 2), ([2, 1, 0], 1), ([], 2)):
            with self.subTest(statuses=statuses):
                self.assertEqual(trial.overall(statuses), expected)

    def test_versions_are_compared_with_the_last_run(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            self.assertIn("no earlier run", trial.compare_versions({"gufo": "1.0"}, root))
            for age, (name, version) in enumerate((("new/run-001", "1.0"), ("old/run-001", "0.9"))):
                facts = root / name / "outside" / "facts.json"
                facts.parent.mkdir(parents=True)
                facts.write_text(json.dumps({"versions": {"gufo": version, "python": "3.14"}}))
                os.utime(facts, (1000 - age, 1000 - age))
            same = trial.compare_versions({"gufo": "1.0", "python": "3.14"}, root)
            self.assertIn("new/run-001", same)
            self.assertNotIn("changed", same)
            changed = trial.compare_versions({"gufo": "1.1", "python": "3.14"}, root)
            self.assertIn("changed since new/run-001: gufo was 1.0, is now 1.1.", changed)
            self.assertNotIn("python", changed)

    def test_a_machine_where_no_unit_starts_is_could_not_run(self):
        with tempfile.TemporaryDirectory() as folder:
            with replaced(Path(folder), "systemd-run", "echo no systemd here >&2; exit 1"):
                command = [sys.executable, build.EXP / "trial.py", "check"]
                result = subprocess.run(command, capture_output=True, text=True)
        self.assertEqual([line for line in result.stdout.splitlines() if line.startswith("FAIL")], [])
        self.assertIn("no systemd here", result.stdout)
        self.assertEqual(result.returncode, 2)

    def test_an_unexpected_error_is_could_not_run(self):
        broken = mock.patch.object(trial, "check", side_effect=RuntimeError("no window"))
        with broken, mock.patch("builtins.print") as said:
            self.assertEqual(trial.main(["check"]), 2)
        self.assertIn("COULD NOT RUN", str(said.call_args_list))
        self.assertIn("no window", str(said.call_args_list))


class OneTest(unittest.TestCase):
    def one(self, **drive) -> tuple[int, str]:
        """Run the command `one` with a stand-in for the driver. Return its status and what it printed."""
        with tempfile.TemporaryDirectory() as folder:
            run = Path(folder)
            (run / "outside").mkdir()
            (run / "outside" / "facts.json").write_text(json.dumps({"request": "design", "arm": "with"}))
            replaced_drive = mock.patch("skilltrial.session.drive", **drive)
            with replaced_drive as driver, mock.patch("signal.signal"), mock.patch("builtins.print") as said:
                status = trial.main(["one", folder])
        driver.assert_called_once_with(run, build.messages("design", "with"))
        return status, str(said.call_args_list)

    def test_a_state_gives_a_status(self):
        for state, reason, status, words in (
            ("done", None, 0, "pass: the session has ended after 2 seconds, turns: 1"),
            ("too-long", "not finished after 1200 seconds", 1, "FAIL: too long, not finished after 1200 seconds"),
            ("broken", "the daemon died", 2, "COULD NOT RUN: the daemon died"),
        ):
            with self.subTest(state=state):
                end = {"state": state, "reason": reason, "started": 1.0, "ended": 3.5, "turns": [{}]}
                found, said = self.one(return_value=end)
                self.assertEqual(found, status)
                self.assertIn(words, said)

    def test_an_error_of_the_driver_is_could_not_run(self):
        status, said = self.one(side_effect=FileExistsError("used before"))
        self.assertEqual(status, 2)
        self.assertIn("COULD NOT RUN", said)
        self.assertIn("used before", said)

    def test_a_signal_is_could_not_run(self):
        end = {"state": "done", "reason": None, "started": 1.0, "ended": 3.5, "turns": [{}]}
        for moment, drive in (
            ("while it drives", {"side_effect": trial.Stopped("SIGTERM")}),
            ("after its end", {"return_value": end}),
        ):
            for stopped in (True, False):
                with (
                    self.subTest(moment=moment, stopped=stopped),
                    mock.patch.object(limit, "stop", return_value=stopped) as stop,
                    mock.patch.object(trial, "say_end", side_effect=trial.Stopped("SIGTERM")),
                ):
                    status, said = self.one(**drive)
                    self.assertEqual(status, 2)
                    self.assertIn("COULD NOT RUN: stopped by SIGTERM", said)
                    stop.assert_called_once()
                    [unit] = stop.call_args.args
                    self.assertEqual(f"{unit} still runs" in said, not stopped)


class BatchCommandsTest(unittest.TestCase):
    """The commands `run`, `pilot` and `report`, without any run."""

    def main(self, *arguments: str, check: int = 0, batch_status: int = 0, **stand_ins) -> tuple[int, list[str]]:
        """Return the status of a command and the lines that it printed. `self.did` holds the calls of the stand-ins."""
        self.did = mock.Mock()
        self.did.check.return_value, self.did.run_all.return_value = check, batch_status
        self.did.write.return_value = Path(__file__).parent / "none"
        self.did.configure_mock(**stand_ins)
        lines = []
        with (
            mock.patch.object(trial, "check", self.did.check),
            mock.patch.object(batch, "run_all", self.did.run_all),
            mock.patch.object(report, "write", self.did.write),
            mock.patch.object(report, "times", self.did.times),
            mock.patch("signal.signal"),
            mock.patch("builtins.print", side_effect=lambda text="", **_: lines.extend(str(text).splitlines())),
        ):
            status = trial.main(list(arguments))
        return status, lines

    def settings(self, **changes) -> dict:
        startup = build.EXP / "startup" / "APPEND_SYSTEM.md"
        settings = {"model": build.MODEL, "base_url": build.BASE_URL, "startup": startup, "holder": "user"}
        return settings | {"ask": reader.for_run} | changes

    def test_run_does_everything(self):
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / "report.md"
            file.write_text("The skill works.\n")
            status, lines = self.main("run", "--name", "counted", **{"write.return_value": file})
        self.assertEqual(status, 0)
        run_all = mock.call.run_all("counted", batch.order(5), **self.settings())
        self.assertEqual(self.did.mock_calls, [mock.call.check(), run_all, mock.call.write("counted")])
        self.assertIn("The skill works.", lines)
        self.assertEqual(lines[-1], f"pass: the report of the batch counted is in {file}.")

    def test_run_takes_another_model_and_text(self):
        with tempfile.TemporaryDirectory() as folder:
            text = Path(folder) / "text.md"
            text.write_text("Another text.")
            arguments = ("--model", "other", "--startup", os.path.relpath(text), "--holder", "me")
            for command, plan in (("run", batch.order()), ("pilot", batch.pilot_order())):
                self.main(command, "--name", "n", *arguments)
                settings = self.settings(model="other", startup=text.resolve(), holder="me")
                self.did.run_all.assert_called_once_with("n", plan, **settings)

    def test_run_stops_where_something_is_wrong(self):
        for stand_ins, status, done, words in (
            ({"check": 1}, 1, ["check"], "FAIL: the check"),
            ({"check": 2}, 2, ["check"], "COULD NOT RUN: the check"),
            ({"batch_status": 2}, 2, ["check", "run_all"], None),
            ({"write.side_effect": batch.Stop("No.")}, 2, ["check", "run_all", "write"], "COULD NOT RUN: No."),
        ):
            with self.subTest(stand_ins=stand_ins):
                found, lines = self.main("run", "--name", "counted", **stand_ins)
                self.assertEqual(found, status)
                self.assertEqual([name for name, _, _ in self.did.mock_calls], done)
                if words:
                    self.assertIn(words, lines[-1])
                self.assertFalse([line for line in lines if line.startswith("pass")])

    def test_a_bad_name_is_told_before_the_check(self):
        status, lines = self.main("run", "--name", "two words")
        self.assertEqual((status, self.did.mock_calls), (2, []))
        self.assertIn("COULD NOT RUN: The name 'two words' cannot be used", lines[-1])

    def test_pilot_tells_the_times(self):
        status, lines = self.main("pilot", "--name", "first", **{"times.return_value": ["It took long."]})
        self.assertEqual(status, 0)
        run_all = mock.call.run_all("first", batch.pilot_order(), **self.settings())
        self.assertEqual(self.did.mock_calls, [run_all, mock.call.times("first")])
        self.assertIn("It took long.", lines)
        self.assertRegex(lines[-1], "^pass: ")
        status, lines = self.main("pilot", "--name", "first", batch_status=2)
        self.assertEqual((status, self.did.times.called), (2, False))

    def test_report_is_told_and_kept(self):
        with tempfile.TemporaryDirectory() as folder:
            file = Path(folder) / "report.md"
            file.write_text("The skill works.\n")
            status, lines = self.main("report", "--name", "counted", **{"write.return_value": file})
            self.assertEqual((status, lines[0]), (0, "The skill works."))
        status, lines = self.main("report", "--name", "counted", **{"write.side_effect": batch.Stop("Not finished.")})
        self.assertEqual((status, lines), (2, ["COULD NOT RUN: Not finished."]))

    def test_a_signal_is_told(self):
        stopped = {"run_all.side_effect": trial.Stopped("SIGHUP")}
        for command in ("run", "pilot"):
            status, lines = self.main(command, "--name", "counted", **stopped)
            self.assertEqual(status, 2)
            self.assertIn("COULD NOT RUN: stopped by SIGHUP. The same command goes on where it stopped.", lines)

    def test_a_signal_ends_the_check_too(self):
        """unittest takes what a test raises for a result, unless it is a KeyboardInterrupt."""
        test = MadeUp("breaks")
        with mock.patch.object(MadeUp, "breaks", side_effect=trial.Stopped("SIGTERM")):
            with self.assertRaises(trial.Stopped):
                trial.try_point(test)
