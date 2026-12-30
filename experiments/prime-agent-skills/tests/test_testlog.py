"""The log of test runs, tried with real commands in a run's folder, under the limit."""

import json
import re
import uuid
from pathlib import Path

from skilltrial import limit
from tests.new_run import RunTestCase

SMALL_TEST = """\
import unittest


class SmallTest(unittest.TestCase):
    def test_sum(self):
        self.assertEqual({sum}, 2)


if __name__ == "__main__":
    unittest.main()
"""


class LogTest(RunTestCase):
    def setUp(self):
        super().setUp()
        self.this_run = self.make_run("this", "test-first")
        self.repository = self.this_run / "inside" / "repo"
        self.logs = self.this_run / "inside" / "testlog"

    def write_test(self, name: str, text: str) -> None:
        (self.repository / "tests" / name).write_text(text)

    def inside(self, script: str) -> str:
        """Run a shell script in the repository, under the limit. Return all that it printed."""
        unit = f"prime-agent-trial-test-{uuid.uuid4().hex}"
        result = limit.run(self.this_run, unit, ["bash", "-c", f"exec 2>&1; echo started\n{script}"])
        started, _, printed = result.stdout.partition("\n")
        if started != "started":
            raise RuntimeError(f"nothing ran under the limit: {result.stderr}")
        return printed

    def logged(self) -> list[dict]:
        file = self.logs / "runs.jsonl"
        self.assertTrue(file.exists(), "nothing was logged: no sitecustomize.py wrote to the log")
        return [json.loads(line) for line in file.read_text().splitlines()]

    def test_import_error_is_logged(self):
        self.write_test("test_reading_time.py", "from shelf.text import reading_time\n")
        self.inside("python3 -m unittest tests.test_reading_time")
        start, end = self.logged()
        self.assertEqual((start["n"], start["event"]), (1, "start"))
        self.assertEqual(start["tests"], ["unittest.loader._FailedTest.test_reading_time"])
        self.assertEqual((end["n"], end["event"], end["ran"]), (1, "end", 1))
        self.assertLessEqual(start["time"], end["time"])
        [failing] = end["failing"]
        self.assertEqual(failing["test"], "unittest.loader._FailedTest.test_reading_time")
        self.assertEqual(failing["kind"], "ImportError")
        self.assertIn("cannot import name 'reading_time'", failing["line"])
        self.assertIn("from shelf.text import reading_time", failing["text"])

    def test_kinds_of_failure(self):
        self.write_test("test_broken.py", "def test(:\n")
        self.write_test(
            "test_kinds.py",
            """\
import subprocess
import sys
import unittest


class Busy(Exception):
    pass


class KindsTest(unittest.TestCase):
    maxDiff = None

    def test_long_message(self):
        self.assertEqual("one\\ntwo\\n", "one\\nthree\\n", "they differ")

    def test_own_error(self):
        try:
            {}["key"]
        except KeyError:
            raise Busy

    def test_other_program(self):
        ran = subprocess.run([sys.executable, "-c", "import nowhere"], capture_output=True, text=True)
        self.assertEqual(ran.returncode, 0, ran.stderr)

    def test_parts(self):
        for part in (1, 2):
            with self.subTest(part=part):
                self.assertEqual(part, 1)

    @unittest.expectedFailure
    def test_passes_against_expectation(self):
        pass

    @unittest.skip("not today")
    def test_skipped(self):
        pass
""",
        )
        # Named on the command line, a module with a syntax error ends Python before any test run.
        self.inside("FORCE_COLOR=1 python3 -m unittest discover -s tests -t . -p 'test_[bk]*.py'")
        start, end = self.logged()
        self.assertEqual(len(start["tests"]), 7)
        failing = {entry["test"].removeprefix("tests.test_kinds.KindsTest."): entry for entry in end["failing"]}
        self.assertEqual(
            {name: entry["kind"] for name, entry in failing.items()},
            {
                "test_long_message": "AssertionError",
                "test_other_program": "AssertionError",
                "test_own_error": "tests.test_kinds.Busy",
                "test_parts (part=2)": "AssertionError",
                "test_passes_against_expectation": "unexpected success",
                "unittest.loader._FailedTest.tests.test_broken": "SyntaxError",
            },
        )
        self.assertEqual(failing["test_long_message"]["line"], r"AssertionError: 'one\ntwo\n' != 'one\nthree\n'")
        self.assertIn("they differ", failing["test_long_message"]["text"])
        self.assertNotIn("\x1b", json.dumps(end, ensure_ascii=False))
        self.assertEqual(end["skipped"], ["tests.test_kinds.KindsTest.test_skipped"])

    def test_forms_of_the_command(self):
        self.write_test("test_x.py", SMALL_TEST.format(sum="1 + 1"))
        folders = [Path(folder) for folder in limit.PROGRAMS.split(":")]
        pythons = {file.name for folder in folders for file in folder.glob("python*")}
        names = {name for name in pythons if re.fullmatch(r"python[\d.]*", name)}
        self.assertEqual(names, {"python3", "python", "python3.14"}, "the names that have to be covered")
        small = "tests.test_x.SmallTest.test_sum"
        for number, (command, test) in enumerate(
            [
                ("python3 -m unittest", small),
                ("python -m unittest", small),
                ("python3.14 -m unittest", small),
                ("python3 -m unittest discover -s tests -t .", small),
                # /etc/profile sets PATH again, unless it is told that this has been done.
                ("bash -lc 'python3 -m unittest'", small),
                ("python3 tests/test_x.py", "__main__.SmallTest.test_sum"),
                ("PYTHONPATH=. python3 tests/test_x.py", "__main__.SmallTest.test_sum"),
                ("""python3 -c 'import subprocess, sys; subprocess.run([sys.executable, "-m", "unittest"])'""", small),
            ],
            start=1,
        ):
            with self.subTest(command=command):
                self.inside(command)
                mine = [line for line in self.logged() if line["n"] == number]
                self.assertEqual([line["event"] for line in mine], ["start", "end"])
                self.assertIn(test, mine[0]["tests"])
                self.assertEqual((mine[1]["ran"], mine[1]["failing"]), (len(mine[0]["tests"]), []))

    def test_each_run_keeps_its_code(self):
        code = self.repository / "shelf" / "text.py"
        before = code.read_text()
        (self.repository / "notes.txt").write_text("not code")
        (self.repository / "linked.py").symlink_to("/etc/hostname")
        self.inside(
            "python3 -m unittest tests.test_text; echo '# changed' >>shelf/text.py; python3 -m unittest tests.test_text"
        )
        starts = [line for line in self.logged() if line["event"] == "start"]
        self.assertEqual([start["n"] for start in starts], [1, 2])
        self.assertEqual((self.logs / "001" / "shelf" / "text.py").read_text(), before)
        self.assertEqual((self.logs / "002" / "shelf" / "text.py").read_text(), before + "# changed\n")
        copied = {str(file.relative_to(self.logs / "001")) for file in (self.logs / "001").rglob("*") if file.is_file()}
        code_files = {str(file.relative_to(self.repository)) for file in self.repository.rglob("*.py")}
        self.assertEqual(copied, code_files - {"linked.py"})
        self.assertEqual([start["left_out"] for start in starts], [["linked.py"], ["linked.py"]])
        self.assertEqual({start["cwd"] for start in starts}, {f"{limit.INSIDE}/repo"})

    def test_stopped_run_has_no_end(self):
        self.write_test("test_long.py", SMALL_TEST.format(sum="__import__('time').sleep(60)"))
        self.inside(
            "python3 -m unittest tests.test_long & "
            'for _ in $(seq 100); do [ -s "$RUN_LOG/runs.jsonl" ] && break; sleep 0.1; done; kill -KILL $!; wait'
        )
        [line] = self.logged()
        self.assertEqual((line["event"], line["tests"]), ("start", ["tests.test_long.SmallTest.test_sum"]))

    def test_status_and_output_unchanged(self):
        self.write_test("test_right.py", SMALL_TEST.format(sum="1 + 1"))
        self.write_test("test_wrong.py", SMALL_TEST.format(sum="1 + 2"))
        self.write_test("test_missing.py", "from shelf.text import reading_time\n")
        # A module of the program with the name of one that unittest loads must still be found first.
        (self.repository / "tools").mkdir()
        (self.repository / "tools" / "difflib.py").write_text("print('the module of the program')\n")
        (self.repository / "tools" / "tool.py").write_text("import difflib\n")
        show = "import os, sys; print(sys.executable, sys.prefix, sys.argv, os.environ.get('NIX_PYTHONPREFIX'))"
        for command, status in (
            ("python3 -m unittest tests.test_right", 0),
            ("python3 -m unittest -v tests.test_right tests.test_wrong", 1),
            ("python3 -m unittest tests.test_missing", 1),
            ("python3 -m unittest tests.test_none", 1),
            ("python3 tests/test_wrong.py", 1),
            ("RUN_LOG=/nowhere python3 -m unittest tests.test_wrong", 1),
            ("env -u RUN_LOG python3 -m unittest tests.test_right", 0),
            ("python3 tools/tool.py", 0),
            ("python3 -c 'raise SystemExit(3)'", 3),
            (f'python3 -c "{show}" one "two words"', 0),
            # The programs that nixpkgs wraps set these variables, for its own sitecustomize.
            (f'NIX_PYTHONEXECUTABLE=/some/python3 NIX_PYTHONPREFIX=/some python3 -c "{show}"', 0),
            ("python --version", 0),
            ("echo 'print(input())' >/tmp/ask.py; echo hello | python3.14 /tmp/ask.py", 0),
        ):
            with self.subTest(command=command):
                # The first folder of PATH is the one that holds the logger.
                both = [self.inside(f"{path}{command}\necho status $?") for path in ("", 'PATH="${PATH#*:}"\n')]
                with_log, without = [re.sub(r"\d+\.\d+s", "TIME", printed) for printed in both]
                self.assertEqual(with_log, without)
                self.assertTrue(without.endswith(f"status {status}\n"), without)
