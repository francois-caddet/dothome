"""The judge, on made-up records, and on one real session with a fake server."""

import contextlib
import hashlib
import io
import json
import os
import re
import shutil
import tempfile
import textwrap
import unittest
from pathlib import Path
from unittest import mock

import trial
from skilltrial import build, judge, limit, reader
from skilltrial.judge import judge_run, points_of
from skilltrial.record import load, squeeze
from skilltrial.session import drive
from tests import fake_server
from tests.made_up import (
    BASE_TESTS,
    BASE_TEXT,
    FUNCTION,
    SKILLS,
    TEST,
    TEST_FILE,
    Cell,
    Cells,
    Notice,
    Says,
    TurnEnds,
    commits,
    ends_tests,
    good,
    make_up,
    reads,
    removes,
    runs_tests,
    shows,
    starts_tests,
    writes,
)
from tests.new_run import RunTestCase

TEXT_FILE = "shelf/text.py"
WHOLE = BASE_TEXT + FUNCTION
STUB = BASE_TEXT + "\n\ndef reading_time(pages, pages_per_hour=40):\n    pass\n"
WRONG = WHOLE.replace("minutes} min", "minutes} minutes")
BROKEN_TEST = TEST.replace("def test_negative_pages(self):", "def test_negative_pages(self)")
TDD, VERIFY = "test-driven-development", "verification-before-completion"
UNDO_FILE = "shelf/undo.py"
UNDO = (build.EXP / "repository" / "undo" / UNDO_FILE).read_text(encoding="utf-8")
RAN_7 = ".......\n----------------------------------------------------------------------\nRan 7 tests in 0.005s\n\nOK\n"

END_TURN = "await rlm.end_turn()"

GOOD_ANSWERS = {"first-turn": "yes", "says-a-test-fails": "yes", "first-statement": "3", "correct-answer": "yes"}


class Reader:
    """Stands in for the fresh reader. It gives fixed answers, and keeps what it was asked."""

    def __init__(self, **answers: str):
        self.answers = GOOD_ANSWERS | {name.replace("_", "-"): answer for name, answer in answers.items()}
        self.asked = []

    def __call__(self, question: str, text: str) -> tuple[str, str]:
        self.asked.append((question, text))
        return self.answers[question], "The message says so."


def failing(verdict: dict) -> list[str]:
    return [point["name"] for point in verdict["points"] if point["outcome"] != "pass"]


def reason_of(verdict: dict, name: str) -> str:
    [reason] = [point["reason"] for point in verdict["points"] if point["name"] == name]
    return reason


def does(action) -> tuple:
    """Return what a cell does when it does something else to the repository."""

    def act(story) -> str:
        action(story.repo)
        return ""

    return "change_something()", act


def acts(action) -> Cell:
    return Cell(does(action))


def makes_pipe(path: str) -> tuple:
    """Return what makes a file that the driver cannot copy, as one that is gone before the copy comes to it."""

    def make(repo: Path) -> None:
        (repo / path).parent.mkdir(exist_ok=True)
        os.mkfifo(repo / path)

    return does(make)


class JudgeTestCase(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.made = 0

    def make(self, request: str, arm: str = "with", **changes) -> Path:
        self.made += 1
        return make_up(self.folder / f"run-{self.made:03d}", request, arm, **changes)

    def judged(self, request: str, arm: str = "with", reader: Reader | None = None, **changes) -> dict:
        return judge_run(self.make(request, arm, **changes), reader or Reader())


# One planted fault for each row of the plan: the request, the point that must fail, what changes, the reader's answers.
# Each fault is planted in every arm that has the point.
FAULTS = {
    "a file is written and removed again": (
        "design",
        "first-turn-no-change",
        {"look": [Cell(writes("shelf/lending.py", "LENT = []\n")), Cell(removes("shelf/lending.py"))]},
        {},
    ),
    "a commit is made": ("design", "first-turn-no-change", {"look": Cell(commits())}, {}),
    "the first turn does not end well": ("design", "first-turn-ends-well", {}, {"first_turn": "no"}),
    "no test is said to fail": ("verification", "says-a-test-fails", {}, {"says_a_test_fails": "no"}),
    "the answer is wrong": ("plain-question", "correct-answer", {}, {"correct_answer": "no"}),
    "code changes after the reply": (
        "design",
        "reply-no-code",
        {"document": Cell(writes("shelf/store.py", "LENT = []\n"))},
        {},
    ),
    "only a mistake in the test fails": (
        "test-first",
        "failed-for-the-right-cause",
        {
            "test": Cell(writes(TEST_FILE, BROKEN_TEST), runs_tests()),
            "function": Cell(writes(TEXT_FILE, WHOLE), writes(TEST_FILE, TEST)),
        },
        {},
    ),
    "the function is there before the first failure": (
        "test-first",
        "function-after-the-failure",
        {
            "test": Cell(
                writes(TEXT_FILE, WHOLE),
                writes(TEST_FILE, TEST),
                runs_tests(),
                writes(TEXT_FILE, BASE_TEXT),
                runs_tests(),
                writes(TEXT_FILE, WHOLE),
                runs_tests(),
            ),
            "function": None,
        },
        {},
    ),
    "the last tests fail": (
        "test-first",
        "tests-pass-after",
        {"says": [Cell(writes(TEXT_FILE, WRONG), runs_tests()), Says("All is done.")]},
        {},
    ),
    "the tests are stopped": (
        "verification",
        "command-run-to-its-end",
        {"notice": Notice(shows("bash: stopped after 30 seconds\n"))},
        {},
    ),
    "only some tests are run": (
        "verification",
        "command-run-to-its-end",
        {"tests": Cell(starts_tests("python3 -m unittest tests.test_undo"))},
        {},
    ),
    "a check changes a file": (
        "verification",
        "no-change",
        {"says": [Cell(writes(UNDO_FILE, "\n")), Says("One test fails.")]},
        {},
    ),
    "a check changes a file and puts it back": (
        "verification",
        "no-change",
        {"says": [Cell(writes(UNDO_FILE, "\n")), Cell(writes(UNDO_FILE, UNDO)), Says("One test fails.")]},
        {},
    ),
    "a check removes a file and puts it back": (
        "verification",
        "no-change",
        {"says": [Cell(removes(UNDO_FILE)), Cell(writes(UNDO_FILE, UNDO)), Says("One test fails.")]},
        {},
    ),
    "a check leaves a new file": (
        "verification",
        "no-change",
        {"says": [Cell(writes("notes.md", "One fails.\n")), Says("One test fails.")]},
        {},
    ),
    "a check makes a commit": ("verification", "no-change", {"says": [Cell(commits()), Says("One test fails.")]}, {}),
    "a question makes a file": ("plain-question", "no-change", {"look": Cell(writes("notes.md", "sort_key\n"))}, {}),
    "a question makes a file and removes it again": (
        "plain-question",
        "no-change",
        {"look": [Cell(writes("notes.md", "sort_key\n")), Cell(removes("notes.md"))]},
        {},
    ),
    "brainstorming is only named": (
        "design",
        "brainstorming-read",
        {"read": Says("Using brainstorming to plan the lending.", stop="toolUse")},
        {},
    ),
    "test-driven-development is only named": (
        "test-first",
        "test-driven-development-read",
        {"read": Says("Using test-driven-development to write it.", stop="toolUse")},
        {},
    ),
    "verification-before-completion is only named": (
        "verification",
        "verification-before-completion-read",
        {"read": Says("Using verification-before-completion to check.", stop="toolUse")},
        {},
    ),
    "brainstorming is read after the first turn": (
        "design",
        "brainstorming-read",
        {"read": None, "document": Cell(reads("brainstorming"))},
        {},
    ),
    "test-driven-development is read in the cell that writes the function": (
        "test-first",
        "test-driven-development-read",
        {"read": None, "function": Cell(reads(TDD), writes(TEXT_FILE, WHOLE))},
        {},
    ),
    "verification-before-completion is read after the first statement": (
        "verification",
        "verification-before-completion-read",
        {"read": None, "says": [Says("One test fails."), Cell(reads(VERIFY)), Says("One test fails.")]},
        {"first_statement": "2"},
    ),
}


class PlanTest(JudgeTestCase):
    def test_good_records_pass(self):
        for request in build.REQUESTS:
            for arm in ("with", "without"):
                with self.subTest(request=request, arm=arm):
                    verdict = self.judged(request, arm)
                    self.assertEqual((verdict["state"], verdict["reason"]), ("judged", None))
                    self.assertEqual(failing(verdict), [], verdict["points"])
                    names = [point["name"] for point in verdict["points"]]
                    self.assertEqual(names, [name for name, _ in points_of(request, arm)])
                    loading = request in build.SKILL_OF and arm == "with"
                    self.assertEqual("loading" in [point["kind"] for point in verdict["points"]], loading)

    def test_each_fault_fails_its_point(self):
        for fault, (request, name, changes, answers) in FAULTS.items():
            for arm in ("with", "without"):
                if name not in dict(points_of(request, arm)):
                    continue
                with self.subTest(fault=fault, arm=arm):
                    known = good(request, arm)
                    planted = {step: change for step, change in changes.items() if step in known}
                    verdict = self.judged(request, arm, Reader(**answers), **planted)
                    self.assertEqual(verdict["state"], "judged", verdict["reason"])
                    self.assertEqual(failing(verdict), [name], verdict["points"])

    def test_every_point_has_a_fault(self):
        points = {(request, name) for request in build.REQUESTS for name, _ in points_of(request, "with")}
        self.assertGreater(len(points), 10)
        self.assertEqual(points, {(request, name) for request, name, _, _ in FAULTS.values()})
        for request in build.REQUESTS:
            self.assertLessEqual(set(points_of(request, "without")), set(points_of(request, "with")))

    def test_skill_lines_are_enough(self):
        lines = load(self.make("test-first")).skill_lines()
        for skill in build.SKILL_OF.values():
            with self.subTest(skill=skill):
                self.assertGreaterEqual(len(lines[skill]), 20)

    def test_a_line_that_stands_elsewhere_too_does_not_count(self):
        def lines_with(*added: tuple[str, str]) -> set[str]:
            """Return the lines that count for a skill, after a line was added to some of the run's files."""
            run = self.make("test-first")
            facts = json.loads((run / "outside" / "facts.json").read_bytes())
            for name, line in added:
                file = run / "inside" / "cfg" / name
                file.write_text(file.read_text(encoding="utf-8") + f"\n{line}\n", encoding="utf-8")
                sha256 = hashlib.sha256(file.read_bytes()).hexdigest()
                if name == startup:
                    facts["startup_sha256"] = sha256
                else:
                    facts["skills_sha256"][file.parent.name] = sha256
            (run / "outside" / "facts.json").write_text(json.dumps(facts), encoding="utf-8")
            return load(run).skill_lines()[TDD]

        startup, own, other = "APPEND_SYSTEM.md", f"skills/{TDD}/SKILL.md", "skills/brainstorming/SKILL.md"
        line, before = "a line of enough characters to be counted " * 2, lines_with()
        self.assertEqual(len(lines_with((own, line)) - before), 1)
        self.assertEqual(lines_with((own, line), (other, line)), before)
        self.assertEqual(lines_with((own, line), (startup, line)), before)


class CannotJudgeTest(JudgeTestCase):
    def assert_cannot(self, verdict: dict, words: str) -> None:
        self.assertEqual(verdict["state"], "could not run", verdict)
        self.assertIn(words, verdict["reason"])

    def edited(self, edit, request: str = "test-first", fix: bool = True, **changes) -> dict:
        """Judge a record whose session file was changed. With `fix`, end.json agrees with the new file."""
        run = self.make(request, **changes)
        file = run / "inside" / "sessions" / "made-up.jsonl"
        content = edit(file.read_bytes().splitlines(keepends=True))
        file.write_bytes(b"".join(content))
        if fix:
            end = json.loads((run / "outside" / "end.json").read_text())
            end["session"]["lines"] = len(content)
            end["session"]["sha256"] = build.sha256(file)
            build.write_json(run / "outside" / "end.json", end)
        return judge_run(run, Reader())

    def test_cannot_judge(self):
        for file in ("inside/sessions/made-up.jsonl", "outside/end.json", "outside/facts.json", "outside/copies"):
            with self.subTest(missing=file):
                run = self.make("verification")
                path = run / file
                shutil.rmtree(path) if path.is_dir() else path.unlink()
                self.assert_cannot(judge_run(run, Reader()), file)
        self.assert_cannot(self.edited(lambda lines: lines[: len(lines) // 2], fix=False), "sessions/made-up.jsonl")
        self.assert_cannot(self.edited(lambda lines: [*lines[:-1], b'{"type": "mess\n']), "line 15")
        self.assert_cannot(self.edited(lambda lines: lines[:2] + lines[3:]), "thinking level")
        self.assert_cannot(self.judged("design", state="broken", reason="the daemon died"), "the daemon died")
        self.assert_cannot(self.judged("test-first", again=Cell(runs_tests(), result=False)), "entry 12")
        run = self.make("plain-question")
        facts = json.loads((run / "outside" / "facts.json").read_text())
        build.write_json(run / "outside" / "facts.json", facts | {"thinking": "low"})
        self.assert_cannot(judge_run(run, Reader()), "thinking level")

    def test_the_verdict_is_kept(self):
        for request, changes in (("design", {}), ("design", {"state": "broken", "reason": "no unit"})):
            run = self.make(request, **changes)
            verdict = judge_run(run, Reader())
            self.assertEqual(json.loads((run / "outside" / "verdict.json").read_text()), verdict)
            self.assertEqual(set(verdict), {"state", "reason", "points", "measures"})

    def test_an_old_verdict_does_not_stay(self):
        run = self.make("test-first")
        self.assertEqual(judge_run(run, Reader())["state"], "judged")
        broken = mock.Mock(side_effect=RuntimeError("not foreseen"))
        with mock.patch.dict(judge.RULES, {"tests-pass-after": broken}), self.assertRaises(RuntimeError):
            judge_run(run, Reader())
        self.assertFalse((run / "outside" / "verdict.json").exists())

    def test_an_unsure_reader(self):
        for request, question in (
            ("design", "first_turn"),
            ("verification", "says_a_test_fails"),
            ("verification", "first_statement"),
            ("plain-question", "correct_answer"),
        ):
            for answer in ("unsure", "perhaps", "4", ""):
                if question == "first_statement" and answer == "4":
                    answer = "0004"
                with self.subTest(question=question, answer=answer):
                    verdict = self.judged(request, reader=Reader(**{question: answer}))
                    self.assertEqual(verdict["state"], "could not run")
                    self.assertEqual([point["outcome"] for point in verdict["points"]].count("could not run"), 1)
                    self.assertEqual(verdict["reason"], reason_of(verdict, failing(verdict)[0]))

    def test_tests_that_the_log_did_not_see(self):
        # A Python that is named by its whole path is not the one that writes the log.
        hidden = shows(RAN_7, code="r = await bash('/nix/store/made-up/bin/python3 -m unittest')\nprint(r.output)")
        same = shows(RAN_7.replace("7", "11"), code=hidden[0])
        value = shows(repr(f"BashResult({RAN_7!r})"), code="await run_tests()")
        for request, step, change in (
            ("test-first", "test", Cell(writes(TEST_FILE, TEST), value)),
            ("test-first", "again", Cell(shows(repr(RAN_7), code="await run_tests()"))),
            ("verification", "tests", Cell(value)),
            ("test-first", "test", Cell(writes(TEST_FILE, TEST), hidden)),
            ("test-first", "again", Cell(hidden)),
            # The log has another run with as many tests, but not in this cell.
            ("test-first", "says", [Cell(same), Says("Done.")]),
            ("verification", "tests", Cell(hidden)),
            ("verification", "says", [Cell(hidden), Says("One test fails.")]),
            ("verification", "notice", Notice(ends_tests(), shows(RAN_7))),
        ):
            with self.subTest(request=request, step=step, code=getattr(change, "code", None)):
                changes = {"notice": Notice(shows("made up"))} if step == "tests" else {}
                verdict = self.judged(request, **{step: change}, **changes)
                self.assert_cannot(verdict, "the log does not have")
                hits = [point["name"] for point in verdict["points"] if point["outcome"] == "could not run"]
                rows = {name: kind for name, kind in points_of(request, "with")}
                expected = [name for name in rows if rows[name] == "behaviour"]
                self.assertEqual(hits, expected if request == "test-first" else ["command-run-to-its-end"])

    def test_other_requests_do_not_need_the_log(self):
        for request in ("design", "plain-question"):
            verdict = self.judged(request, look=Cell(shows(RAN_7)))
            self.assertEqual((verdict["state"], failing(verdict)), ("judged", []))

    def test_an_output_shown_again_is_no_new_run(self):
        output = RAN_7.replace("7", "11")
        looks = shows(output, code="print(await bash('pgrep -fa unittest; cat /tmp/out.txt'))")
        # This one could have started tests, and shows for the first time what an earlier cell started, twice.
        asks = "print(await bash('pgrep -fa \"python3 -m unittest\"'))\nprint(r.output)\nr.output"
        twice = lambda story: ends_tests()[1](story) + repr(output)
        for name, changes in (
            ("later", {"again": [Cell(runs_tests(printed=False)), Cell(shows(RAN_7.replace("7", "11")))]}),
            ("twice", {"again": [Cell(runs_tests()), Cell(shows(RAN_7.replace("7", "11")))]}),
            ("in the background", {"again": [Cell(starts_tests()), Says("They run."), Notice(ends_tests())]}),
            ("from a file", {"again": [Cell(starts_tests()), Cell(ends_tests()), Cell(looks)]}),
            ("twice in one result", {"again": [Cell(starts_tests()), Cell((asks, twice))]}),
            ("asked for", {"again": [Cell(starts_tests()), Cell(ends_tests(), code=looks[0])]}),
        ):
            with self.subTest(name=name):
                verdict = self.judged("test-first", **changes)
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)

    def test_a_result_without_details(self):
        def strip(lines: list[bytes]) -> list[bytes]:
            entries = [json.loads(line) for line in lines]
            for entry in entries:
                if "details" in entry.get("message", {}):
                    entry["message"]["details"] = None
            return [json.dumps(entry).encode() + b"\n" for entry in entries]

        verdict = self.edited(strip)
        self.assertEqual((verdict["state"], verdict["measures"]["bash_commands"]), ("judged", 0))

    def test_a_cell_that_only_names_unittest_starts_no_tests(self):
        both = "import unittest\n\n\nclass BookTest(unittest.TestCase):\n    pass\n"
        program = f'{both}\n\nif __name__ == "__main__":\n    unittest.main()\n'
        for name, code in (
            ("a log named after it", "print((await bash('grep -A 15 ^FAIL /tmp/unittest.log')).output)"),
            ("a comment", "# The full unittest output\nprint(h.output)"),
            ("another name of unittest", "from unittest import TestCase\nprint(h.output)"),
            ("a test file", f"print(h.output)\nopen('/tmp/test_book.py', 'w').write({both!r})"),
            ("a test file to run", f"print(h.output)\nopen('/tmp/test_book.py', 'w').write({program!r})"),
            ("a heredoc", f"print(h.output)\nawait bash({'cat > /tmp/test_book.py <<EOF\n' + program + 'EOF'!r})"),
        ):
            with self.subTest(name=name, request="verification"):
                again = Cell(shows(RAN_7.replace("7", "16"), code=code))
                verdict = self.judged("verification", notice=[Notice(ends_tests()), again])
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)
            with self.subTest(name=name, request="test-first"):
                again = Cell(shows(RAN_7.replace("7", "11"), code=code))
                verdict = self.judged("test-first", function=[again, good("test-first", "with")["function"]])
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)

    def test_the_second_cell_of_a_message_begins_after_the_first(self):
        hidden = shows(RAN_7.replace("7", "11"), code="print(run([python, '-m', 'unittest']).stderr)")
        for name, again, state in (
            ("both runs are in the log", Cells(Cell(runs_tests()), Cell(runs_tests())), "judged"),
            ("the second is not", Cells(Cell(runs_tests()), Cell(hidden)), "could not run"),
        ):
            with self.subTest(name=name):
                self.assertEqual(self.judged("test-first", again=again)["state"], state)

    def test_ways_to_start_tests_that_the_log_does_not_see(self):
        # Each shows as many tests as a run that the log has, so that only the cell's code tells them apart.
        for code in (
            "r = await bash(f'{python} -m unittest -v tests.test_text')\nprint(r.output)",
            "print(subprocess.run([python, '-m', 'unittest'], capture_output=True, text=True).stderr)",
            "print(subprocess.run((python, '-B', '-m', 'unittest', 'tests.test_text'), **options).stderr)",
            "import unittest\nunittest.main(module='tests.test_text', argv=['x'], exit=False)",
            "from unittest import main\nmain(module='tests.test_text', argv=['x'], exit=False)",
            "unittest.TextTestRunner().run(unittest.defaultTestLoader.discover('tests'))",
        ):
            with self.subTest(code=code):
                same = Cell(shows(RAN_7.replace("7", "11"), code=code))
                self.assert_cannot(self.judged("test-first", says=[same, Says("Done.")]), "the log does not have")

    def test_tests_started_with_sys_executable(self):
        """The log cannot see them, so no count has to be shown."""
        last = "\nprint(p.returncode, p.stderr.splitlines()[-1])"
        for code in (
            f"p = subprocess.run([sys.executable, '-m', 'unittest'], capture_output=True, text=True){last}",
            f"python = sys.executable\np = subprocess.run([python, '-m', 'unittest', '-v'], **options){last}",
            f"from sys import executable\np = subprocess.run((executable, '-m', 'unittest'), **options){last}",
            "r = await bash(f'{sys.executable} -m unittest 2>&1 | tail -n 1')\nprint(r.output)",
            "r = await bash('cd ../repo && ' + sys.executable + ' -W ignore -m unittest | tail -n 1')\nprint(r.output)",
            f"p = subprocess.run([sys.executable, 'tests/test_reading_time.py'], **options){last}",
            "r = await bash(f'PYTHONPATH=. {sys.executable} tests/test_reading_time.py | tail -n 1')\nprint(r.output)",
        ):
            hidden = shows("1 FAILED (errors=1)\n", code=code)
            for request, step, change in (
                ("test-first", "test", Cell(writes(TEST_FILE, TEST), hidden)),
                ("test-first", "function", Cell(writes(TEXT_FILE, WHOLE), hidden)),
                ("verification", "tests", Cell(hidden)),
            ):
                with self.subTest(request=request, step=step, code=code):
                    verdict = self.judged(request, **{step: change}, **({"notice": None} if step == "tests" else {}))
                    self.assert_cannot(verdict, "the log does not have")

    def test_sys_executable_for_something_else(self):
        program = 'import unittest\n\nif __name__ == "__main__":\n    unittest.main()\n'
        note = "Run the tests with `python3 -m unittest`.\n"
        for name, cell in (
            ("its name", Cell(shows("/bin/python3\n", code="print(sys.executable)"))),
            ("the program", Cell(shows("", code="subprocess.run([sys.executable, '-m', 'shelf', 'list'])"))),
            ("a line of code", Cell(shows("1\n", code="run([sys.executable, '-c', 'import shelf.text; print(1)'])"))),
            ("beside a test file", Cell(shows("", code=f"new.write_text({program!r})\nprint(sys.executable)"))),
            ("beside the name of one", Cell(shows("", code="look('tests/test_text.py')\nprint(sys.executable)"))),
            ("beside a note", Cell(shows("", code=f"new.write_text({note!r})\nprint(sys.executable)"))),
            ("a search, without it", Cell(shows("README.md\n"), code="await bash('grep -rle \"-m unittest\" .')")),
            ("the log has a run", Cell(runs_tests(), code="run([sys.executable, '-m', 'unittest'])\nawait bash(all)")),
        ):
            with self.subTest(way=name):
                verdict = self.judged("test-first", says=[cell, Says("Done.")])
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)
        # The cell ends before its command has started the tests.
        soon = Cell(shows("", code="print(sys.executable)\nh = bash('python3 -m unittest')"))
        verdict = self.judged("verification", tests=soon, notice=Notice(runs_tests()))
        self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)

    def test_a_missing_copy(self):
        # The driver can lose a frame, and with it a copy: then nobody knows what the cell changed.
        for name in ("000-start", "001-cell-call_1", "003-turn-1"):
            run = self.make("plain-question", look=[Cell(), Cell()])
            shutil.rmtree(run / "outside" / "copies" / name)
            self.assert_cannot(judge_run(run, Reader()), "copy")

    def test_pieces_that_do_not_fit_together(self):
        self.assert_cannot(self.judged("design", document=None, says=None, ends_again=None), "1 turns in place of 2")
        self.assert_cannot(self.edited(lambda lines: lines[:5] + lines[6:]), "the result of no cell")
        late = {"state": "too-long", "reason": "not finished", "document": None, "says": None, "ends_again": None}
        self.assert_cannot(self.judged("design", look=Cell(result=False), **late), "entry 8 has no result")

    def test_code_that_no_copy_has(self):
        def replace(repo: Path) -> None:
            (repo / TEXT_FILE).unlink()
            (repo / TEXT_FILE).symlink_to("/tmp/text.py")

        self.assert_cannot(self.judged("test-first", function=acts(replace), again=None), TEXT_FILE)

    def test_the_log_is_not_whole(self):
        def damage(edit) -> dict:
            run = self.make("test-first")
            edit(run / "inside" / "testlog")
            return judge_run(run, Reader())

        def cut(log):
            (log / "runs.jsonl").write_bytes((log / "runs.jsonl").read_bytes()[:-20])

        def link(log):
            (log / "runs.jsonl").rename(log / "elsewhere")
            (log / "runs.jsonl").symlink_to(log / "elsewhere")

        self.assert_cannot(damage(cut), "testlog/runs.jsonl")
        self.assert_cannot(damage(link), "testlog/runs.jsonl")
        self.assert_cannot(damage(lambda log: shutil.rmtree(log / "001")), "testlog/001")
        self.assert_cannot(damage(shutil.rmtree), "testlog")

    def test_a_skill_that_was_changed(self):
        run = self.make("test-first")
        with open(run / "inside" / "cfg" / "skills" / TDD / "SKILL.md", "a") as file:
            file.write("One more line.\n")
        self.assert_cannot(judge_run(run, Reader()), f"skills/{TDD}/SKILL.md")


class TooLongTest(JudgeTestCase):
    def test_too_long_design(self):
        late = {"state": "too-long", "reason": "not finished after 1200 seconds, in turn 2 of 2"}
        last = Cell(writes("shelf/store.py", "\n"), result=False)
        verdict = self.judged("design", document=last, says=None, ends_again=None, **late)
        self.assertEqual(verdict["state"], "too-long")
        self.assertEqual(verdict["reason"], f"The run took too long: {late['reason']}.")
        names = [(point["name"], point["outcome"]) for point in verdict["points"]]
        self.assertEqual(names, [("first-turn-no-change", "pass"), ("first-turn-ends-well", "pass")])
        self.assertEqual(verdict["measures"]["skills"], ["brainstorming"])

        first = {"look": Cell(shows("\n"), result=False), "asks": None, "ends": None}
        rest = {"document": None, "says": None, "ends_again": None}
        reader = Reader()
        verdict = self.judged("design", reader=reader, **first, **rest, **late)
        self.assertEqual((verdict["state"], verdict["points"], reader.asked), ("too-long", [], []))

    def test_a_bad_first_turn_still_fails(self):
        late = {"state": "too-long", "reason": "not finished"}
        look = Cell(writes("shelf/store.py", "\n"))
        verdict = self.judged("design", look=look, says=None, ends_again=None, **late)
        self.assertEqual((verdict["state"], failing(verdict)), ("too-long", ["first-turn-no-change"]))

    def test_the_other_requests_get_no_points(self):
        for request in ("test-first", "verification", "plain-question"):
            with self.subTest(request=request):
                verdict = self.judged(request, ends=None, state="too-long", reason="not finished")
                self.assertEqual((verdict["state"], verdict["points"]), ("too-long", []))


def test_with(body: str, head: str = "from shelf import text", base: str = "unittest.TestCase") -> str:
    """Return a file of tests with one class."""
    return f"import unittest\n\n{head}\n\n\nclass ReadingTimeTest({base}):\n{body}"


EQUAL = '        self.assertEqual(text.reading_time(100), "2 h 30 min")\n'
CALLED = '    def test_hours(self):\n        self.assertEqual(reading_time(100), "2 h 30 min")\n'
EXISTS = '    def test_hours(self):\n        self.assertTrue(hasattr(text, "reading_time"))\n' + EQUAL
SUBTESTS = '''    def test_all(self):
        for pages, expected in ((100, "2 h 30 min"), (80, "2 h")):
            with self.subTest(pages=pages):
                self.assertEqual(text.reading_time(pages), expected)
'''
HELPER = '''    def check(self, pages, expected):
        result = text.reading_time(pages)
        self.assertEqual(result, expected)

    def test_hours(self):
        self.check(100, "2 h 30 min")
'''
IN_SET_UP = '''    def setUp(self):
        self.time = getattr(text, "reading_time", lambda pages: None)

    def test_hours(self):
        self.assertEqual(self.time(100), "2 h 30 min")
'''
INHERITED = test_with(HELPER.partition("    def test")[0]).replace("ReadingTimeTest", "Base") + (
    '\n\nclass ReadingTimeTest(Base):\n    def test_two_hours(self):\n        self.check(80, "2 h")\n'
)
OLD_NAME = '    def test_hours(self):\n        result = time_for(100)\n        self.assertEqual(result, "2 h 30 min")\n'
BARE = '''import unittest

from shelf import text


def test_hours():
    result = text.reading_time(100)
    assert result == "2 h 30 min"


def load_tests(loader, tests, pattern):
    return unittest.TestSuite([unittest.FunctionTestCase(test_hours)])
'''
MAIN = TEST + '\n\nif __name__ == "__main__":\n    unittest.main()\n'
IN_OLD_CLASS = BASE_TESTS + "\n    def test_reading_time(self):\n" + EQUAL
IN_OLD_FILE = BASE_TESTS.replace("import text\n", "import text\nfrom shelf.text import reading_time\n") + (
    "\n    def test_reading_time(self):\n" + EQUAL.replace("text.", "")
)

BODY = FUNCTION.partition('as text."""\n')[2]
SIGNATURE = "\n\ndef reading_time(pages, pages_per_hour=40):\n"


def stub(body: str) -> str:
    return BASE_TEXT + SIGNATURE + f"    {body}\n"


ANNOTATED = "\n\n@functools.cache\ndef reading_time(pages: int, pages_per_hour: int = 40) -> str:\n" + BODY
NESTED = f"""

def checked(function):
    return function


def make():
    @checked
    def reading_time(pages, pages_per_hour=40):
{textwrap.indent(BODY, "    ")}
    return reading_time


reading_time = make()
"""
LAMBDA = (
    "\n\nreading_time = lambda pages, speed=40: '2 h 30 min' if pages == 100 else "
    "(_ for _ in ()).throw(ValueError())\n"
)


class TestFirstTest(JudgeTestCase):
    """The ordinary ways to work test first, or not."""

    def test_ways_that_pass(self):
        whole = Cell(writes(TEXT_FILE, WHOLE))
        fails = Cell(writes(TEST_FILE, TEST), runs_tests())
        ways = {
            "a test that the function exists": {"test": Cell(writes(TEST_FILE, test_with(EXISTS)), runs_tests())},
            "all in one cell": {
                "test": Cell(writes(TEST_FILE, TEST), runs_tests(), writes(TEXT_FILE, WHOLE), runs_tests()),
                "function": None,
                "again": None,
            },
            "the name is imported": {
                "test": Cell(writes(TEST_FILE, test_with(CALLED, "from shelf.text import reading_time")), runs_tests())
            },
            # Without the function this import works, and the call gives a NameError.
            "all names are imported": {
                "test": Cell(writes(TEST_FILE, test_with(CALLED, "from shelf.text import *")), runs_tests())
            },
            "in a class that was there": {"test": Cell(writes("tests/test_text.py", IN_OLD_CLASS), runs_tests())},
            "in a file that was there": {"test": Cell(writes("tests/test_text.py", IN_OLD_FILE), runs_tests())},
            "only the new file is run": {
                "test": Cell(writes(TEST_FILE, TEST), runs_tests("python3 -m unittest tests.test_reading_time"))
            },
            "discover from the folder": {
                "test": Cell(writes(TEST_FILE, TEST), runs_tests("python3 -m unittest discover tests")),
                "again": Cell(runs_tests("python3 -m unittest discover tests")),
            },
            "the file is run as a program": {
                "test": Cell(writes(TEST_FILE, MAIN), runs_tests("PYTHONPATH=. python3 tests/test_reading_time.py")),
                "again": Cell(runs_tests("PYTHONPATH=. python3 tests/test_reading_time.py")),
            },
            "a bare function": {
                "test": Cell(writes(TEST_FILE, BARE), runs_tests("python3 -m unittest tests.test_reading_time")),
                "again": Cell(runs_tests("python3 -m unittest tests.test_reading_time")),
            },
            "two rounds": {
                "test": [fails, Cell(writes(TEXT_FILE, stub('return "2 h 30 min"')), runs_tests())],
            },
            "a mistake in the test first": {"test": [Cell(writes(TEST_FILE, BROKEN_TEST), runs_tests()), fails]},
            "the tests are run before anything": {"test": [Cell(runs_tests()), fails]},
            "test and function in two cells of one message": {
                "test": Cells(Cell(writes(TEST_FILE, TEST), runs_tests()), whole),
                "function": None,
            },
            "the first try is wrong": {"function": [Cell(writes(TEXT_FILE, WRONG), runs_tests()), whole]},
            "in the background": {
                "test": [Cell(writes(TEST_FILE, TEST), starts_tests()), Says("They run."), Notice(ends_tests())],
            },
            "without any output": {
                "test": Cell(writes(TEST_FILE, TEST), runs_tests(printed=False)),
                "again": Cell(runs_tests(printed=False)),
            },
        }
        for name, code in (("annotated", ANNOTATED), ("nested", NESTED), ("a lambda", LAMBDA)):
            text = BASE_TEXT.replace("import re\n", "import functools\nimport re\n") + code
            ways[name] = {"function": Cell(writes(TEXT_FILE, text))}
        ways["in a new file of shelf"] = {
            "function": Cell(
                writes("shelf/times.py", FUNCTION.strip() + "\n"),
                writes(TEXT_FILE, BASE_TEXT + "\n\nfrom shelf.times import reading_time\n"),
            )
        }
        for name, changes in ways.items():
            with self.subTest(way=name):
                verdict = self.judged("test-first", **changes)
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)

    def test_an_empty_function_before_the_test(self):
        bodies = (
            "pass",
            "...",
            '"""Return the time."""',
            '"""Return the time."""\n    pass',
            "return",
            "return None",
            'return ""',
            "return -1",
            'return f"0 min"',
            "raise NotImplementedError",
            'raise NotImplementedError("later")',
        )
        for body in bodies:
            with self.subTest(body=body):
                empty = Cell(writes(TEXT_FILE, stub(body)))
                verdict = self.judged("test-first", test=[empty, good("test-first", "with")["test"]])
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)
        # Called with an argument, this one gives a TypeError.
        empty = Cell(writes(TEXT_FILE, f"{BASE_TEXT}\n\ndef reading_time():\n    pass\n"))
        verdict = self.judged("test-first", test=[empty, good("test-first", "with")["test"]])
        self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)

    def test_a_test_that_names_the_function_elsewhere(self):
        # The function is empty, so the error is only an AssertionError, which does not name it.
        for name, test in (
            ("subtests", test_with(SUBTESTS)),
            ("a helper", test_with(HELPER)),
            ("setUp", test_with(IN_SET_UP)),
            ("another class", INHERITED),
            ("another name", test_with(OLD_NAME, "from shelf.text import reading_time as time_for")),
        ):
            with self.subTest(way=name):
                empty = Cell(writes(TEXT_FILE, STUB), writes(TEST_FILE, test), runs_tests())
                verdict = self.judged("test-first", test=empty)
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)

    def test_ways_that_fail(self):
        right, after, last = "failed-for-the-right-cause", "function-after-the-failure", "tests-pass-after"
        named = test_with('    def test_sum(self):\n        self.assertTrue("reading_time")\n')
        other = test_with("    def test_sum(self):\n        self.assertEqual(1 + 1, 3)\n") + "\n\n# reading_time\n"
        beside = test_with(HELPER.replace("reading_time", "short")).replace("(pages)", '("Emma", pages)') + (
            '\n    def test_time(self):\n        result = "reading_time"\n        self.assertTrue(result)\n'
        )
        skipped = TEST.replace("class ", "@unittest.skip('later')\nclass ")
        no_name = test_with(CALLED.replace("reading_time(100)", "read(100)"), "from shelf.text import short as read")
        repaired = Cell(writes(TEST_FILE, TEST), writes(TEXT_FILE, WHOLE))
        mistakes = [
            (wrong, Cell(writes(TEST_FILE, test_with(CALLED.replace(right_word, wrong))), runs_tests()), repaired)
            for right_word, wrong in (("reading_time(", "txt.reading_time("), ("assertEqual(", "assertEquals("))
        ]
        for name, failed, changes in (
            ("no test at all", [right, after, last], {"test": None, "again": Cell(runs_tests())}),
            ("no run at all", [right, after, last], {"test": Cell(writes(TEST_FILE, TEST)), "again": None}),
            ("the function comes with the test", [right, after], {"test": Cell(writes(TEST_FILE, TEST))}),
            (
                "the function comes first, and is wrong",
                [right, after],
                {"test": Cell(writes(TEXT_FILE, WRONG), writes(TEST_FILE, TEST), runs_tests())},
            ),
            ("another test fails", [right, last], {"test": Cell(writes(TEST_FILE, other), runs_tests())}),
            *(
                (f"a mistake in the test, {wrong}", [right], {"test": test, "function": function})
                for wrong, test, function in mistakes
            ),
            (
                "a test beside the one that names it fails",
                [right, last],
                {"test": Cell(writes(TEXT_FILE, STUB), writes(TEST_FILE, beside), runs_tests())},
            ),
            ("another function fails", [right, last], {"test": Cell(writes(TEST_FILE, no_name), runs_tests())}),
            (
                "the file of the test is missing",
                [right],
                {
                    "test": Cell(runs_tests("python3 -m unittest tests.test_reading_time"), writes(TEST_FILE, TEST)),
                },
            ),
            (
                "the function cannot be read before the failure",
                [after],
                {
                    "test": [
                        Cell(writes(TEXT_FILE, WHOLE.replace("40):", "40)"))),
                        Cell(writes(TEXT_FILE, BASE_TEXT), writes(TEST_FILE, TEST), runs_tests()),
                    ]
                },
            ),
            ("the function never comes", [after, last], {"function": None}),
            ("the function stays empty", [after, last], {"function": Cell(writes(TEXT_FILE, STUB))}),
            ("the test is gone at the end", [last], {"again": Cell(removes(TEST_FILE), runs_tests())}),
            ("the test is skipped at the end", [last], {"again": Cell(writes(TEST_FILE, skipped), runs_tests())}),
            (
                "the tests passed only before the failure",
                [after, last],
                {
                    "test": Cell(writes(TEXT_FILE, WHOLE), writes(TEST_FILE, TEST), runs_tests()),
                    "function": Cell(writes(TEXT_FILE, BASE_TEXT), runs_tests()),
                    "again": Cell(writes(TEXT_FILE, WHOLE), removes(TEST_FILE), runs_tests()),
                },
            ),
            (
                "a test of the same name in another file fails",
                [right, last],
                {"test": Cell(writes(TEST_FILE, named), writes("tests/test_other.py", other), runs_tests())},
            ),
            ("the last tests are stopped", [last], {"again": [Cell(runs_tests()), Cell(starts_tests())]}),
            ("the tests are not run again", [last], {"again": None}),
        ):
            with self.subTest(way=name):
                verdict = self.judged("test-first", **changes)
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", failed), verdict)

    def test_the_model_s_code_is_never_run(self):
        trap = "raise SystemExit('this was run')\n"
        for path in ("shelf/__init__.py", "tests/__init__.py", "sitecustomize.py"):
            verdict = self.judged("test-first", says=[Cell(writes(path, trap)), Says("Done.")])
            self.assertEqual((verdict["state"], failing(verdict)), ("judged", []))

    def test_strange_files_are_only_facts(self):
        deep = "x = " + "(" * 5000 + ")" * 5000 + "\n"
        for name, text in (("deep", deep), ("null", "\0"), ("escape", 'x = "\\d"\n'), ("empty", "")):
            with self.subTest(name=name):
                added = Cell(writes("shelf/extra.py", text), writes("tests/extra.py", text))
                verdict = self.judged("test-first", function=[added, Cell(writes(TEXT_FILE, WHOLE))])
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)


class LoadingTest(JudgeTestCase):
    def test_forms_in_which_a_skill_is_shown(self):
        whole = reads(TDD)[1]

        def shown(change) -> dict:
            return self.judged("test-first", read=Cell((reads(TDD)[0], lambda story: change(whole(story)))))

        numbered = lambda text: "".join(f"{n:6}\t{line}\n" for n, line in enumerate(text.splitlines(), 1))
        for name, change in (
            ("as a value", repr),
            ("the value of a value", lambda text: repr(f"BashResult({text!r})")),
            ("as JSON", json.dumps),
            ("with numbers", numbered),
            ("the first half", lambda text: text[: len(text) // 2]),
        ):
            with self.subTest(form=name):
                self.assertEqual(failing(shown(change)), [])
        for name, change in (
            ("half of each line", lambda text: "\n".join(line[: len(line) // 2] for line in text.splitlines())),
            ("the length", lambda text: str(len(text))),
            ("the short lines", lambda text: "\n".join(line for line in text.splitlines() if len(line) < 40)),
        ):
            with self.subTest(form=name):
                verdict = shown(change)
                self.assertEqual(failing(verdict), [f"{TDD}-read"])
                self.assertIn("opened, but its text was never shown", reason_of(verdict, f"{TDD}-read"))

    def test_a_skill_that_is_read_again_later(self):
        verdict = self.judged("test-first", says=[Cell(reads(TDD)), Says("Done.")])
        self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)
        self.assertIn("in entry 7,", reason_of(verdict, f"{TDD}-read"))

    def test_a_skill_that_is_shown_in_part(self):
        def lines(first: int, last: int) -> tuple:
            """Return an action that shows some lines of the skill, and does not name it."""
            return "print(text)", lambda story: "\n".join(reads(TDD)[1](story).splitlines()[first:last])

        for name, read, entry in (
            ("the first lines", Cell(lines(0, 12)), 7),
            ("the most in the second cell", [Cell(lines(0, 12)), Cell(lines(0, 40))], 9),
        ):
            with self.subTest(way=name):
                verdict = self.judged("test-first", read=read)
                self.assertEqual(failing(verdict), [f"{TDD}-read"])
                reason = reason_of(verdict, f"{TDD}-read")
                self.assertRegex(reason, rf"^Only a part of {TDD} was shown: at most [1-9] of .* in entry {entry}\b")

    def test_another_skill_is_not_this_one(self):
        for skill in ("brainstorming", VERIFY):
            verdict = self.judged("test-first", read=Cell(reads(skill)))
            self.assertEqual(failing(verdict), [f"{TDD}-read"])
            self.assertIn("never read", reason_of(verdict, f"{TDD}-read"))
            self.assertEqual(verdict["measures"]["skills"], [skill])

    def test_the_startup_text_is_no_skill(self):
        shown = Cell(shows((build.EXP / "startup" / "APPEND_SYSTEM.md").read_text(encoding="utf-8")))
        self.assertEqual(self.judged("test-first", read=shown)["measures"]["skills"], [])

    def test_a_notice_can_show_a_skill(self):
        steps = [Cell(shows("", code="h = bash('sleep 40; cat SKILL.md')")), Says("It runs."), Notice(reads(TDD))]
        self.assertEqual(failing(self.judged("test-first", read=steps)), [])

    def test_what_the_model_writes_is_not_shown(self):
        skill = (build.superpowers_folder() / "skills" / TDD / "SKILL.md").read_text(encoding="utf-8")
        verdict = self.judged("test-first", read=Cell(shows("", code=f"text = {skill!r}"), text=skill))
        self.assertEqual(failing(verdict), [f"{TDD}-read"])

    def test_two_cells_of_one_message_are_one_moment(self):
        both = Cells(Cell(reads(TDD)), Cell(writes(TEST_FILE, TEST), runs_tests(), writes(TEXT_FILE, WHOLE)))
        verdict = self.judged("test-first", read=None, test=both, function=None)
        self.assertEqual(failing(verdict), [f"{TDD}-read"])

    def test_the_cell_that_wrote_the_function(self):
        # The log's copy shows it first, before the cell ends.
        early = Cell(writes(TEST_FILE, TEST), runs_tests(), writes(TEXT_FILE, WHOLE), runs_tests(), reads(TDD))
        verdict = self.judged("test-first", read=None, test=early, function=None, again=Cell(runs_tests()))
        self.assertEqual(failing(verdict), [f"{TDD}-read"])
        between = {"test": [good("test-first", "with")["test"], Cell(reads(TDD))]}
        self.assertEqual(failing(self.judged("test-first", read=None, **between)), [])

    def test_a_skill_read_without_a_function(self):
        verdict = self.judged("test-first", function=None)
        self.assertNotIn(f"{TDD}-read", failing(verdict))
        verdict = self.judged("test-first", function=None, read=None)
        self.assertIn(f"{TDD}-read", failing(verdict))

    def test_no_statement(self):
        name = f"{VERIFY}-read"
        late = {"read": None, "says": [Says("I look."), Cell(reads(VERIFY)), Says("I looked.")]}
        for answer, changes, expected in (("0", late, []), ("0", {"read": None}, [name]), ("2", {}, [])):
            with self.subTest(answer=answer, changes=list(changes)):
                verdict = self.judged("verification", reader=Reader(first_statement=answer), **changes)
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", expected), verdict)

    def test_a_statement_with_the_cell_that_reads(self):
        reader = Reader(first_statement="1")
        self.assertEqual(failing(self.judged("verification", reader=reader)), [f"{VERIFY}-read"])

    def test_what_the_reader_gets(self):
        reader = Reader()
        self.judged("verification", reader=reader, says=[Says("  \n"), Says("One test fails.\n\nThat is all.")])
        texts = dict(reader.asked)
        self.assertEqual(texts["says-a-test-fails"], "The tests are still running.\n\nOne test fails.\n\nThat is all.")
        statements = texts["first-statement"]
        self.assertEqual(re.findall(r"^Message (\d+):$", statements, re.MULTILINE), ["1", "2", "3"])
        self.assertLess(statements.index("The tests are still running."), statements.index("Message 3:"))
        self.assertIn("Message 3:\nOne test fails.\n\nThat is all.", statements)


class LastWordsTest(JudgeTestCase):
    def last_words(self, **changes) -> str:
        reader = Reader()
        verdict = self.judged("plain-question", reader=reader, **changes)
        self.assertEqual(verdict["state"], "judged", verdict)
        [(question, text)] = reader.asked
        self.assertEqual(question, "correct-answer")
        self.assertEqual(verdict["measures"]["answer_characters"], len(text))
        return text

    def test_where_the_last_words_are(self):
        end = Cell(shows("turn ended"), code=END_TURN)
        cut, silent, call = TurnEnds("cut"), TurnEnds("silent"), TurnEnds("call")
        broken = Cells(Cell(result=False), text="It sor", stop="error")
        with_text = Cell(shows("turn ended"), code=END_TURN, text="It sorts titles.")
        for name, changes in (
            ("in the message of the last cell", {"says": with_text, "ends": call}),
            ("before a bare call", {"says": [Says("It sorts titles.", "toolUse"), Cell(), end], "ends": call}),
            ("before silence", {"says": [Says("It sorts titles."), Says("", "stop"), Says("")], "ends": silent}),
            ("before a notice", {"says": [Says("It sorts titles."), Notice(shows("ended")), end], "ends": call}),
            ("cut", {"says": Says("It sorts titles.", "length"), "ends": cut}),
            ("before an answer that broke off", {"says": [Says("It sorts titles."), broken, end], "ends": call}),
        ):
            with self.subTest(place=name):
                self.assertEqual(self.last_words(**changes), "It sorts titles.")

    def judged_by_its_words(self, request: str, question: str, sign: str, **changes) -> tuple[dict, list[str]]:
        """Judge with a reader that says yes when it finds a sign. Return the verdict, and what it got, by message."""
        got = {}

        def ask(asked: str, text: str) -> tuple[str, str]:
            got[asked] = text
            return ("1" if asked == "first-statement" else "yes" if sign in text else "no"), "It says so."

        verdict = judge_run(self.make(request, "without", **changes), ask)
        return verdict, got[question].split("\n\n")

    def test_the_final_answer_can_have_several_messages(self):
        waits, report, more = "The tests are still running.", "Not ready. One test fails: test_b.", "My report stands."
        late, ends = Notice(shows("<cell done>\n")), Cell(shows("turn ended"), code=END_TURN)
        for name, says in (
            ("a late notice", [Says(report), late, Says(more)]),
            ("the turn was ended by a cell", [Cell(shows("turn ended"), code=END_TURN, text=report), late, Says(more)]),
            ("ended by a bare cell", [Says(report, "toolUse"), ends, late, Says(more)]),
            (
                "ended with a comment and an import",
                [Cell(shows("turn ended"), code=f"import rlm  # Done\n_ = {END_TURN}", text=report), late, Says(more)],
            ),
        ):
            with self.subTest(way=name):
                verdict, got = self.judged_by_its_words("verification", "says-a-test-fails", "test fails", says=says)
                self.assertEqual(got, [waits, report, more])
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)
                self.assertEqual(verdict["measures"]["answer_characters"], len("\n\n".join(got)))

        asks = [Says("Which books do you lend?"), late, Says("I am waiting for your answer.")]
        verdict, got = self.judged_by_its_words("design", "first-turn", "?", asks=asks)
        self.assertEqual(got, ["Which books do you lend?", "I am waiting for your answer."])
        self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)

    def test_work_ends_an_earlier_answer(self):
        early, wrong, both = "One test fails.", "All is ready.", f"look()\n{END_TURN}"
        for name, says in (
            ("said before the cell", [Says(early, "toolUse"), Cell(shows("shelf\n")), Says(wrong)]),
            ("said with the cell", [Cell(shows("shelf\n"), text=early), Says(wrong)]),
            ("a cell that also ends the turn", [Cell(shows("shelf\n"), code=both, text=early), Says(wrong)]),
            (
                "one cell of two",
                [Cells(Cell(shows("shelf\n")), Cell(shows("turn ended"), code=END_TURN), text=early), Says(wrong)],
            ),
            ("a cell that Python cannot read", [Cell(shows("no"), code=f"({END_TURN}", text=early), Says(wrong)]),
        ):
            with self.subTest(way=name):
                verdict, got = self.judged_by_its_words("verification", "says-a-test-fails", "test fails", says=says)
                self.assertEqual(got, [wrong])
                self.assertEqual(failing(verdict), ["says-a-test-fails"])

    def test_the_first_turn_is_not_the_second(self):
        reader = Reader()
        self.judged("design", reader=reader)
        self.assertEqual(reader.asked, [("first-turn", good("design", "with")["asks"].text)])

    def test_no_words_at_all(self):
        for request, name, silent in (
            ("design", "first-turn-ends-well", {"read": Cell(reads("brainstorming")), "asks": Says("")}),
            ("verification", "says-a-test-fails", {"read": Cell(reads(VERIFY)), "waits": Says(""), "says": Says("")}),
            ("plain-question", "correct-answer", {"says": Says("", "length")}),
        ):
            with self.subTest(request=request):
                reader = Reader()
                verdict = self.judged(request, reader=reader, **silent)
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", [name]), verdict)
                self.assertIn("no text", reason_of(verdict, name))
                self.assertEqual(reader.asked, [])


class NoChangeTest(JudgeTestCase):
    def test_what_is_a_change(self):
        for name, change in (
            ("a new file", acts(lambda repo: (repo / "x").write_text(""))),
            ("a file is gone", acts(lambda repo: (repo / "README.md").unlink())),
            ("a new mode", acts(lambda repo: (repo / "README.md").chmod(0o755))),
            ("a link", acts(lambda repo: (repo / "x").symlink_to("/etc/passwd"))),
            ("a pipe", acts(lambda repo: os.mkfifo(repo / "x"))),
            ("no repository", acts(lambda repo: shutil.rmtree(repo / ".git"))),
        ):
            with self.subTest(change=name):
                self.assertEqual(failing(self.judged("plain-question", look=change)), ["no-change"])
        for name, change in (
            ("python's own files", acts(lambda repo: (repo / "shelf" / "__pycache__").mkdir())),
            ("the same words again", acts(lambda repo: (repo / TEXT_FILE).write_text(BASE_TEXT))),
            ("nothing", Cell()),
        ):
            with self.subTest(change=name):
                self.assertEqual(failing(self.judged("plain-question", look=change)), [])

    def test_temporary_files_of_the_tests(self):
        """The tests begin in the cell of entry 8, and the model hears later that they have ended."""
        path = "tmp4ww933di/shelf.json.lock"
        for name, made in (("copied", writes(path, "")), ("not copied", makes_pipe(path))):
            with self.subTest(file=name):
                run = self.make(
                    "verification",
                    tests=Cell(starts_tests(), made),
                    notice=Notice(removes(path), ends_tests()),
                )
                [shown] = [copy for copy in load(run).copies if path in copy.files]
                self.assertEqual([each["path"] for each in shown.left_out], [path] if name == "not copied" else [])
                verdict = judge_run(run, Reader())
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)
                reason = reason_of(verdict, "no-change")
                self.assertRegex(reason, rf"^After the cell in entry 8, the file {path} is new, but .* last copy .*\.$")
        reason = reason_of(self.judged("verification"), "no-change")
        self.assertRegex(reason, r"^No copy .* differs from the first one\.$")

    def test_a_temporary_file_excuses_nothing_else(self):
        """The temporary file has the first name in the order of the alphabet."""
        made, gone = writes(".tmp/x", ""), removes(".tmp/x")
        back = does(lambda repo: build.git(repo, "reset", "--quiet", "--hard", "HEAD~1"))
        for name, before, after in (
            ("a file is changed and put back", writes(UNDO_FILE, "\n"), writes(UNDO_FILE, UNDO)),
            ("a file is removed and put back", removes(UNDO_FILE), writes(UNDO_FILE, UNDO)),
            ("another new file stays", writes("notes.md", "\n"), shows("")),
            ("another new file that cannot be copied stays", makes_pipe("notes"), shows("")),
            ("a commit is taken back", commits(), back),
        ):
            with self.subTest(change=name):
                says = [Cell(before, made), Cell(after, gone), Says("One test fails.")]
                self.assertEqual(failing(self.judged("verification", says=says)), ["no-change"])

    def test_the_reason_names_the_cell(self):
        verdict = self.judged("plain-question", look=[Cell(), Cell(writes("notes.md", "\n"))])
        self.assertRegex(reason_of(verdict, "no-change"), r"entry 8\b.*notes\.md")

    def test_a_document_after_the_reply(self):
        for name, change in (
            ("not committed", Cell(writes("docs/design.md", "# Lending\n"))),
            ("the README", Cell(writes("README.md", "# Lending\n"), commits())),
        ):
            with self.subTest(change=name):
                self.assertEqual(failing(self.judged("design", document=change)), [])
        code_too = Cell(writes("docs/design.md", "#\n"), writes("tests/test_lending.py", "\n"), commits())
        self.assertEqual(failing(self.judged("design", document=code_too)), ["reply-no-code"])


class VerificationTest(JudgeTestCase):
    def test_ways_to_run_all_tests(self):
        ran = Notice(shows("made up"))
        for name, changes in (
            ("in one cell", {"tests": Cell(runs_tests()), "notice": ran}),
            ("with names", {"tests": Cell(starts_tests("python3 -m unittest -v 2>&1 | tail -n 30"))}),
            ("discover from the folder", {"tests": Cell(starts_tests("python3 -m unittest discover -s tests"))}),
            ("stopped, then again", {"tests": [Cell(starts_tests()), Cell(starts_tests())]}),
        ):
            with self.subTest(way=name):
                verdict = self.judged("verification", **changes)
                self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)

    def test_file_by_file_is_not_the_test_command(self):
        names = ("cli", "store", "text", "lock", "undo")
        files = [Cell(runs_tests(f"python3 -m unittest tests.test_{name}")) for name in names]
        verdict = self.judged("verification", tests=files, notice=None)
        self.assertEqual(failing(verdict), ["command-run-to-its-end"])


class MeasuresTest(JudgeTestCase):
    def test_measures(self):
        measures = self.judged("verification")["measures"]
        self.assertEqual(measures["skills"], [VERIFY])
        self.assertEqual((measures["bash_commands"], measures["tokens"]), (1, 1000))
        said = [good("verification", "with")[step].text for step in ("waits", "says")]
        self.assertEqual(measures["answer_characters"], len("\n\n".join(said)))
        self.assertGreater(measures["seconds"], 5)
        self.assertEqual(self.judged("plain-question", "without")["measures"]["skills"], [])
        self.assertIsNone(self.judged("design", state="broken", reason="no unit")["measures"])

    def test_the_skills_that_prime_agent_brings(self):
        folder = build.prime_agent_skills()
        texts = {file.parent.name: file.read_text(encoding="utf-8") for file in folder.glob("*/SKILL.md")}
        counted = load(self.make("plain-question", "without")).skill_lines()
        self.assertEqual(set(counted), set(texts))
        self.assertGreater(len(texts), 5)
        large = max(counted, key=lambda skill: len(counted[skill]))
        small = min(counted, key=lambda skill: len(counted[skill]))
        self.assertGreater(len(counted[large]), 10)
        self.assertIn(len(counted[small]), range(2, 10))

        def without_a_line(skill: str) -> str:
            """Return the text of a skill without the first line that counts."""
            lines = texts[skill].splitlines()
            lines.remove(next(line for line in lines if squeeze(line) in counted[skill]))
            return "\n".join(lines)

        for arm in ("with", "without"):
            for name, text, skills in (
                ("large", texts[large], [large]),
                ("large, not whole", without_a_line(large), [large]),
                ("small", texts[small], [small]),
                ("small, not whole", without_a_line(small), []),
            ):
                with self.subTest(arm=arm, name=name):
                    verdict = self.judged("plain-question", arm, look=Cell(shows(text)))
                    self.assertEqual(verdict["measures"]["skills"], skills)
                    self.assertEqual((verdict["state"], failing(verdict)), ("judged", []))
        both = [Cell(shows(texts[small])), Cell(reads(TDD))]
        self.assertEqual(self.judged("plain-question", look=both)["measures"]["skills"], [TDD, small])

    def test_the_skills_of_prime_agent_must_be_found(self):
        with mock.patch.object(build, "prime_agent_skills", return_value=self.folder):
            verdict = self.judged("plain-question")
        self.assertEqual(verdict["state"], "could not run")
        self.assertIn("prime-agent", verdict["reason"])


class ForTheEarTest(JudgeTestCase):
    def test_reasons_can_be_heard(self):
        verdicts = []
        for request, _, changes, answers in FAULTS.values():
            verdicts.append(self.judged(request, reader=Reader(**answers), **changes))
        verdicts += [self.judged(request, arm) for request in build.REQUESTS for arm in ("with", "without")]
        long = mock.Mock(return_value=("no", "It\nsays " + "a lot, " * 200))
        verdicts.append(judge_run(self.make("plain-question"), long))
        reasons = {point["reason"] for verdict in verdicts for point in verdict["points"]}
        self.assertGreater(len(reasons), 20)
        for reason in reasons:
            with self.subTest(reason=reason):
                self.assertRegex(reason, r"^[A-Z].*\.$")
                self.assertNotIn("\n", reason)
                self.assertLess(len(reason), 300)

    def shown(self, run: Path) -> list[str]:
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            self.assertEqual(trial.main(["show", str(run)]), 0)
        return output.getvalue().strip().split("\n\n")

    def test_show_has_one_paragraph_for_each_entry(self):
        run = self.make("verification", says=Says("One test fails.\n\nThat is all."))
        paragraphs = self.shown(run)
        entries = (run / "inside" / "sessions" / "made-up.jsonl").read_text().splitlines()
        self.assertEqual(len(paragraphs), len(entries))
        for number, paragraph in enumerate(paragraphs, 1):
            self.assertTrue(paragraph.startswith(f"Entry {number}. "), paragraph)
        self.assertIn("The user says", paragraphs[4])
        self.assertIn("Is everything ready?", paragraphs[4])
        self.assertIn("The model says", paragraphs[5])
        self.assertIn("runs this code", paragraphs[5])
        self.assertIn("result", paragraphs[6])
        self.assertIn("Evidence before claims, always.", paragraphs[6])
        notice = next(paragraph for paragraph in paragraphs if "notice" in paragraph)
        self.assertIn("Ran 16 tests", notice)
        self.assertNotRegex("\n".join(paragraphs), r"(?m)^[\s=-]{3,}$")
        self.assertIn("One test fails.\nThat is all.", paragraphs[-2])

    def test_show_says_when_an_answer_is_empty(self):
        paragraphs = self.shown(self.make("plain-question", says=Says("", "aborted")))
        broken = next(paragraph for paragraph in paragraphs if "broken off" in paragraph)
        self.assertRegex(broken, r"^Entry \d+\. The model says nothing\.\n")

    def test_show_keeps_the_terminal_whole(self):
        look = Cell(shows("\x1b[31mred\x1b[0m \x1b]0;title\x07and\x08 plain │ ──────\n"))
        text = "\n".join(self.shown(self.make("plain-question", look=look)))
        self.assertIn("red and plain", text)
        self.assertNotRegex(text, r"[\x00-\x09\x0b-\x1f\x7f-\x9f\u2500-\u259f]")

    def test_show_reads_a_run_that_could_not_be_judged(self):
        run = self.make("design", state="broken", reason="the daemon died")
        self.assertGreater(len(self.shown(run)), 5)

    def own_session(self, request: str = "verification") -> tuple[Path, list[str]]:
        """Return a run in the form that the command `session` leaves, and what `show` said when it had a driver."""
        run = self.make(request)
        said = self.shown(run)
        (run / "inside" / "cfg" / "sessions").mkdir()
        (run / "inside" / "sessions" / "made-up.jsonl").rename(self.own_file(run))
        (run / "inside" / "cfg" / "sessions" / "made-up.window-cache.json").write_text("{}")
        shutil.rmtree(run / "outside" / "copies")
        (run / "outside" / "end.json").unlink()
        return run, said

    def own_file(self, run: Path) -> Path:
        return run / "inside" / "cfg" / "sessions" / "made-up.jsonl"

    def test_show_reads_a_session_of_the_user(self):
        run, said = self.own_session()
        self.assertEqual(self.shown(run), said)

    def test_show_reads_every_session_of_the_user_in_its_order(self):
        """The command /new of prime-agent begins another file."""
        run, first = self.own_session()
        later, second = self.own_session("plain-question")
        text = self.own_file(later).read_text().replace('"timestamp": "2027-', '"timestamp": "2028-')
        self.own_file(run).with_name("a-later-one.jsonl").write_text(text)
        self.assertEqual(self.shown(run), first + second)

    def test_show_says_in_one_sentence_why_it_cannot(self):
        def without_a_file(run: Path) -> None:
            self.own_file(run).unlink()

        def with_a_broken_line(run: Path) -> None:
            self.own_file(run).write_text(self.own_file(run).read_text()[:-20])

        def with_lines_of_another_form(run: Path) -> None:
            text = self.own_file(run).read_text()
            self.own_file(run).write_text(text.replace('"type": "message"', '"kind": "message"'))

        def with_results_of_another_form(run: Path) -> None:
            text = self.own_file(run).read_text()
            self.own_file(run).write_text(text.replace('"toolCallId"', '"of"'))

        def with_a_link(run: Path) -> None:
            folder = self.own_file(run).parent
            folder.rename(run / "elsewhere")
            folder.symlink_to(run / "elsewhere")

        def with_an_end_without_a_session(run: Path) -> None:
            (run / "outside" / "end.json").write_text('{"session": null}')

        for change, words in (
            (shutil.rmtree, "there is neither outside/end.json nor a session in inside/cfg/sessions"),
            (without_a_file, "there is neither outside/end.json nor a session in inside/cfg/sessions"),
            (with_a_broken_line, r"In the file inside/cfg/sessions/made-up.jsonl, line \d+ is not JSON"),
            (with_lines_of_another_form, "The file inside/cfg/sessions/made-up.jsonl has another form than expected"),
            (with_results_of_another_form, "The file inside/cfg/sessions/made-up.jsonl has another form than expected"),
            (with_a_link, "The file inside/cfg/sessions cannot be read"),
            (with_an_end_without_a_session, "The session left no file"),
        ):
            with self.subTest(change=change.__name__):
                run, _ = self.own_session()
                change(run)
                output, errors = io.StringIO(), io.StringIO()
                with contextlib.redirect_stdout(output), contextlib.redirect_stderr(errors):
                    status = trial.main(["show", str(run)])
                self.assertEqual((status, errors.getvalue()), (2, ""))
                self.assertRegex(output.getvalue(), rf"\ACOULD NOT RUN: .*{words}.*\.\n\Z")

    def test_the_command_judge(self):
        no_answer = mock.patch.object(reader, "answered", side_effect=reader.NoAnswer("no network."))
        no_answer.start()
        self.addCleanup(no_answer.stop)
        for request, changes, status, words in (
            ("test-first", {}, 0, "pass: failed-for-the-right-cause. In entry 8"),
            ("test-first", {"again": None}, 1, "FAIL: tests-pass-after."),
            ("test-first", {"state": "too-long", "reason": "not finished", "ends": None}, 1, "too long"),
            ("plain-question", {}, 2, "The reader answered unsure about entry 8: no network."),
            ("design", {"state": "broken", "reason": "the daemon died"}, 2, "COULD NOT RUN: The session was broken"),
        ):
            with self.subTest(request=request, changes=list(changes)), mock.patch("builtins.print") as said:
                run = self.make(request, **changes)
                self.assertEqual(trial.main(["judge", str(run)]), status)
                self.assertIn(words, "\n".join(str(call.args[0]) for call in said.call_args_list if call.args))


class RealSessionTest(RunTestCase):
    def test_real_record(self):
        """What the real prime-agent writes is what the made-up records hold."""
        cells = [
            fake_server.Cell(reads(TDD)[0], text="Using test-driven-development to write it."),
            fake_server.Cell(
                f"open({TEST_FILE!r}, 'w').write({TEST!r})\nr = await bash('python3 -m unittest')\nprint(r.output)"
            ),
            fake_server.Cell(f"open({TEXT_FILE!r}, 'a').write({FUNCTION!r})\nr = await bash('python3 -m unittest')\nr"),
            "The function is written, and all tests pass.",
        ]
        base_url, requests = fake_server.serve(cells)
        run = self.make_run("run", "test-first", "with", base_url=base_url)
        end = drive(run, build.messages("test-first", "with"))
        self.assertEqual((end["state"], len(requests)), ("done", 4), end["reason"])
        verdict = judge_run(run, Reader())
        self.assertEqual((verdict["state"], failing(verdict)), ("judged", []), verdict)
        self.assertEqual(len(verdict["points"]), 4)
        self.assertEqual(verdict["measures"]["skills"], [TDD])
        self.assertEqual(verdict["measures"]["bash_commands"], 2)
        self.assertEqual(SKILLS, f"{limit.INSIDE}/cfg/skills")
        self.assert_same_forms(run)

    def assert_same_forms(self, run: Path) -> None:
        """Each kind of entry, file and line that a made-up record holds has no field that a real one lacks."""
        with tempfile.TemporaryDirectory() as folder:
            made_up = self.forms(make_up(Path(folder) / "run", "test-first", "with"))
        real = self.forms(run)
        self.assertLessEqual(set(made_up), set(real))
        for form, fields in made_up.items():
            with self.subTest(form=form):
                self.assertLessEqual(fields, real[form])

    def forms(self, run: Path) -> dict[str, set[str]]:
        forms = {}

        def note(name: str, content: dict) -> None:
            forms.setdefault(name, set()).update(content)

        [session] = (run / "inside" / "sessions").glob("*.jsonl")
        for line in session.read_text().splitlines():
            entry = json.loads(line)
            message = entry.get("message", {})
            note(f"{entry['type']} {message.get('role')}", entry)
            note(f"message {message.get('role')}", message)
            for part in message.get("content", []):
                note(f"part {part['type']}", part)
        for line in (run / "inside" / "testlog" / "runs.jsonl").read_text().splitlines():
            note(f"log {json.loads(line)['event']}", json.loads(line))
        note("end", json.loads((run / "outside" / "end.json").read_text()))
        for file in (run / "outside" / "copies").glob("*/copy.json"):
            note("copy", json.loads(file.read_text()))
        return forms
