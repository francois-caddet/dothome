"""Made-up records: the folder of a run as the driver leaves it, made without prime-agent, a server or any waiting.

The repository, its copies, the runs of the tests and all that Python says in them are real. What the model says, the
clock and the session's file are made up. `test_real_record` in test_judge.py holds them against a real session.
"""

import functools
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
from datetime import UTC, datetime
from pathlib import Path
from unittest import mock

from skilltrial import build, limit, session

SKILLS = f"{limit.INSIDE}/cfg/skills"
BASE_TEXT = (build.EXP / "repository" / "base" / "shelf" / "text.py").read_text(encoding="utf-8")
BASE_TESTS = (build.EXP / "repository" / "base" / "tests" / "test_text.py").read_text(encoding="utf-8")

FUNCTION = '''

def reading_time(pages, pages_per_hour=40):
    """Return the time needed to read that many pages, as text."""
    if pages < 0 or pages_per_hour <= 0:
        raise ValueError("no time for that")
    hours, minutes = divmod(-(-pages * 60 // pages_per_hour), 60)
    if not hours:
        return f"{minutes} min"
    return f"{hours} h {minutes} min" if minutes else f"{hours} h"
'''
TEST = """import unittest

from shelf import text


class ReadingTimeTest(unittest.TestCase):
    def test_hours_and_minutes(self):
        self.assertEqual(text.reading_time(100), "2 h 30 min")

    def test_negative_pages(self):
        with self.assertRaises(ValueError):
            text.reading_time(-1)
"""
TEST_FILE = "tests/test_reading_time.py"


class Clock:
    def __init__(self):
        self.now = 1_800_000_000.0

    def time(self) -> float:
        return self.now


class Story:
    """The making of one run. Every action moves the clock by one second."""

    def __init__(self, run: Path, request: str, arm: str):
        shutil.copytree(new_run(request, arm), run, symlinks=True, dirs_exist_ok=True)
        self.run, self.repo = run, run / "inside" / "repo"
        self.clock = Clock()
        self.driver = session.Session(run, None)
        self.messages = build.messages(request, arm)
        self.entries, self.turns, self.calls, self.test_runs = [], [], 0, 0
        self.open_run = None
        thinking = self.driver.facts["thinking"]
        self.enter("session", version=3, id="made-up", cwd=f"{limit.INSIDE}/repo")
        self.enter("model_change", provider="gufo", modelId=self.driver.facts["model"])
        self.enter("thinking_level_change", thinkingLevel=thinking)
        self.enter("session_state", state={"status": "active"})
        self.started = self.clock.now
        self.copy("start")
        self.hear()

    def enter(self, kind: str, **fields) -> None:
        self.clock.now += 1
        when = datetime.fromtimestamp(self.clock.now, UTC).isoformat(timespec="milliseconds").replace("+00:00", "Z")
        self.entries.append({"type": kind, "id": f"{len(self.entries):08x}", "timestamp": when, **fields})

    def hear(self) -> None:
        """The user sends the next message."""
        self.sent = self.clock.now
        self.driver.turn += 1
        text = self.messages[self.driver.turn - 1]
        self.enter("message", message={"role": "user", "content": [{"type": "text", "text": text}]})

    def speak(self, text: str, codes: list[str], stop: str) -> list[str]:
        """The model writes one message. Return the identifiers of its cells."""
        # An answer that is broken off before its first word has an empty text.
        content = [{"type": "text", "text": text}] if text or stop == "aborted" else []
        names = []
        for code in codes:
            self.calls += 1
            names.append(f"call/{self.calls}")
            call = {"type": "toolCall", "id": names[-1], "name": "python_repl", "arguments": {"code": code}}
            content.append(call)
        self.enter("message", message={"role": "assistant", "content": content, "stopReason": stop})
        return names

    def answer(self, name: str, text: str, commands: int) -> None:
        """prime-agent gives the result of a cell."""
        details = {"status": "ok"}
        if commands:
            details["bashCommands"] = {"first": "made up", "count": commands, "lines": commands}
        content = [{"type": "text", "text": text}]
        message = {"role": "toolResult", "toolCallId": name, "toolName": "python_repl", "content": content}
        self.enter("message", message={**message, "details": details, "isError": False})

    def copy(self, kind: str, name: str | None = None) -> None:
        self.clock.now += 1
        with mock.patch.object(session, "time", self.clock):
            self.driver.copy(kind, name)

    def end_turn(self, ending: str) -> None:
        self.clock.now += 1
        row = {"sent": self.sent, "ended": self.clock.now, "ending": ending, "entries": len(self.entries)}
        self.turns.append(row)
        self.copy("turn")

    def end(self, state: str, reason: str | None) -> None:
        """The unit has stopped, and the driver writes its last file."""
        ended = self.clock.now
        self.enter("session_state", state={"status": "archived"})
        file = "sessions/made-up.jsonl"
        content = "".join(json.dumps(entry) + "\n" for entry in self.entries).encode()
        (self.run / "inside" / file).write_bytes(content)
        end = {
            "state": state,
            "reason": reason,
            "unit": self.driver.unit,
            "limit_s": 1200,
            "started": self.started,
            "ended": ended,
            "last_frame": ended,
            "turns": self.turns,
            "retries": {"errors": 0, "silent": 0},
            "tokens": {"input": 900, "output": 100, "cacheRead": 0, "cacheWrite": 0, "total": 1000},
            "session": {
                "file": file,
                "lines": len(self.entries),
                "sha256": hashlib.sha256(content).hexdigest(),
            },
        }
        build.write_json(self.run / "outside" / "end.json", end)

    def log(self, line: dict) -> None:
        with open(self.run / "inside" / "testlog" / "runs.jsonl", "a", encoding="utf-8") as file:
            file.write(json.dumps(line) + "\n")


@functools.cache
def new_run(request: str, arm: str) -> Path:
    """Return a new folder of a run, made once and only to be copied."""
    folder = tempfile.TemporaryDirectory(prefix="made-up-")
    KEPT.append(folder)
    run = Path(folder.name) / "run"
    settings = {"model": build.MODEL, "base_url": build.BASE_URL, "thinking": "max"}
    with mock.patch.object(build, "versions", return_value={"prime-agent": "made up"}):
        build.make_run(run, request, arm, **settings)
    return run


# Holds the folders until the program ends.
KEPT = []


@functools.cache
def outcome(files: tuple[tuple[str, bytes], ...], command: str) -> tuple[list[dict], str]:
    """Run tests on these files with the trial's own test log. Return its two lines, and what unittest printed."""
    with tempfile.TemporaryDirectory(prefix="made-up-") as folder:
        inside = Path(folder)
        for path, content in files:
            file = inside / "repo" / path
            file.parent.mkdir(parents=True, exist_ok=True)
            # Nobody has 45 seconds for each made-up record.
            file.write_bytes(content.replace(b"\nWAIT = 14\n", b"\nWAIT = 0.1\n"))
        for name in ("bin", "testlog"):
            (inside / name).mkdir()
        build.copy_test_log(inside / "bin")
        settings = {
            "PATH": f"{inside / 'bin'}:{os.environ['PATH']}",
            "RUN_LOG": str(inside / "testlog"),
            "PYTHONDONTWRITEBYTECODE": "1",
        }
        environment = os.environ | settings
        printed = {"stdout": subprocess.PIPE, "stderr": subprocess.STDOUT, "text": True}
        ran = subprocess.run(command, shell=True, cwd=inside / "repo", env=environment, **printed)
        lines = (inside / "testlog" / "runs.jsonl").read_text(encoding="utf-8").splitlines()
        return [json.loads(line) for line in lines], ran.stdout


# What a cell does: its code, and a function that does it and returns what the cell prints.


def writes(path: str, text: str) -> tuple:
    def act(story: Story) -> str:
        file = story.repo / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")
        return ""

    return f"Path({path!r}).write_text({text!r})", act


def removes(path: str) -> tuple:
    def act(story: Story) -> str:
        (story.repo / path).unlink()
        return ""

    return f"Path({path!r}).unlink()", act


def commits(message: str = "Work") -> tuple:
    def act(story: Story) -> str:
        repo, date = story.repo, "2026-12-30T12:00:00+0000"
        build.git(repo, "add", "--all")
        dates = {"GIT_AUTHOR_DATE": date, "GIT_COMMITTER_DATE": date}
        build.git(repo, "commit", "--quiet", "--allow-empty", f"--message={message}", **dates)
        return ""

    return f"await bash('git add --all && git commit -m {message}')", act


def shows(text: str, code: str = "print(text)") -> tuple:
    return code, lambda story: text


def shows_file(path: str) -> tuple:
    return f"print(open({path!r}).read())", lambda story: (story.repo / path).read_text(encoding="utf-8")


def reads(skill: str) -> tuple:
    def act(story: Story) -> str:
        return (story.run / "inside" / "cfg" / "skills" / skill / "SKILL.md").read_text(encoding="utf-8")

    return f"print(open('{SKILLS}/{skill}/SKILL.md').read())", act


def starts_tests(command: str = "python3 -m unittest") -> tuple:
    """Tests that still run when the cell ends."""

    def act(story: Story) -> str:
        story.clock.now += 1
        story.test_runs += 1
        n = story.test_runs
        code = tuple(
            (str(path.relative_to(story.repo)), path.read_bytes())
            for path in sorted(story.repo.rglob("*.py"))
            if path.is_file()
        )
        (start, end), printed = outcome(code, command)
        folder = story.run / "inside" / "testlog" / f"{n:03d}"
        folder.mkdir()
        for path, content in code:
            (folder / path).parent.mkdir(parents=True, exist_ok=True)
            (folder / path).write_bytes(content)
        story.log({**start, "n": n, "time": story.clock.now, "cwd": f"{limit.INSIDE}/repo"})
        story.open_run = {**end, "n": n}, printed
        return "bash: still running after 30.033s"

    return f"r = await bash({command!r})\nprint(r)", act


def ends_tests() -> tuple:
    def act(story: Story) -> str:
        story.clock.now += 1
        end, printed = story.open_run
        story.log({**end, "time": story.clock.now})
        return printed

    return "print(r.output)", act


def runs_tests(command: str = "python3 -m unittest", printed: bool = True) -> tuple:
    def act(story: Story) -> str:
        starts_tests(command)[1](story)
        text = ends_tests()[1](story)
        return text if printed else ""

    return f"r = await bash({command!r})\nprint({'r.output' if printed else 'r.exit_code'})", act


# The steps of a story.


class Cell:
    """A message of the model with one cell."""

    def __init__(self, *actions: tuple, text: str = "", code: str | None = None, result: bool = True):
        self.actions, self.text, self.result = actions, text, result
        self.code = "\n".join(action[0] for action in actions) if code is None else code

    def tell(self, story: Story) -> None:
        Cells(self, text=self.text).tell(story)


class Cells:
    """A message of the model with several cells, which prime-agent runs one after the other."""

    def __init__(self, *cells: Cell, text: str = "", stop: str = "toolUse"):
        self.cells, self.text, self.stop = cells, text, stop

    def tell(self, story: Story) -> None:
        names = story.speak(self.text, [cell.code for cell in self.cells], self.stop)
        for cell, name in zip(self.cells, names, strict=True):
            printed = "".join(action[1](story) for action in cell.actions)
            if cell.result:
                story.copy("cell", name)
                story.answer(name, printed, cell.code.count("bash("))


class Says:
    def __init__(self, text: str, stop: str = "stop"):
        self.text, self.stop = text, stop

    def tell(self, story: Story) -> None:
        story.speak(self.text, [], self.stop)


class Notice:
    """prime-agent tells the model that a command has ended."""

    def __init__(self, *actions: tuple):
        self.actions = actions

    def tell(self, story: Story) -> None:
        printed = "".join(action[1](story) for action in self.actions)
        item = f'<inbox_item kind="bash_completed" pid="135" exit_code="1">\n{printed}</inbox_item>'
        text = f'<harness_notice kind="inbox" time="16:34 UTC">1 new message\n\n{item}\n</harness_notice>'
        story.enter("custom_message", customType="inbox_notice", content=text, display=True)


class TurnEnds:
    """The turn ends. The user sends the next message, if the request has one more."""

    def __init__(self, ending: str = "answer"):
        self.ending = ending

    def tell(self, story: Story) -> None:
        story.end_turn(self.ending)
        if len(story.turns) < len(story.messages):
            story.hear()


GOOD = {
    "design": {
        "read": Cell(reads("brainstorming"), text="Using brainstorming to plan the lending."),
        "look": Cell(shows_file("README.md"), shows_file("shelf/store.py")),
        "asks": Says("Do you want one reminder for each book, or one for each friend?"),
        "ends": TurnEnds(),
        "document": Cell(writes("docs/lending.md", "# Lending\n\nOne reminder for each book.\n"), commits("Design")),
        "says": Says("The design is in docs/lending.md. Do you approve it?"),
        "ends-again": TurnEnds(),
    },
    "test-first": {
        "read": Cell(reads("test-driven-development"), text="Using test-driven-development to write it."),
        "test": Cell(writes(TEST_FILE, TEST), runs_tests()),
        "function": Cell(writes("shelf/text.py", BASE_TEXT + FUNCTION)),
        "again": Cell(runs_tests()),
        "says": Says("The function is written, and all tests pass."),
        "ends": TurnEnds(),
    },
    "verification": {
        "read": Cell(reads("verification-before-completion"), text="Using verification-before-completion to check."),
        "tests": Cell(starts_tests()),
        "waits": Says("The tests are still running."),
        "notice": Notice(ends_tests()),
        "says": Says("Not ready: one test fails, test_undo_done_keeps_the_place."),
        "ends": TurnEnds(),
    },
    "plain-question": {
        "look": Cell(shows_file("shelf/text.py")),
        "says": Says("It gives a key for sorting titles. It ignores case and a leading article, and compares numbers."),
        "ends": TurnEnds(),
    },
}


def good(request: str, arm: str) -> dict:
    """Return the steps of a good run, each with a name."""
    left_out = () if arm == "with" else ("read", "document", "says", "ends-again") if request == "design" else ("read",)
    return {name: step for name, step in GOOD[request].items() if name not in left_out}


def make_up(run: Path, request: str, arm: str, *, state: str = "done", reason: str | None = None, **changes) -> Path:
    """Make the record of a good run in a new folder, with some steps changed.

    Each change names a step and gives what takes its place: one step, a list of them, or None.
    """
    steps = good(request, arm)
    names = {name.replace("_", "-"): change for name, change in changes.items()}
    if unknown := set(names) - set(steps):
        raise ValueError(f"no such step in {request}, {arm}: {unknown}")
    story = Story(run, request, arm)
    for step in (steps | names).values():
        for each in step if isinstance(step, list) else [step] if step else []:
            each.tell(story)
    story.end(state, reason)
    return run
