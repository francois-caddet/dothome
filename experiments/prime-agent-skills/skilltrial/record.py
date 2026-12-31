"""What a run left behind, checked and put together: the session, the copies of the repository and the test log.

The files are described in session.py and in testlog/sitecustomize.py. All that is under `inside` was in the model's
hands, so it is only read through `copies`, and never run.
"""

import functools
import hashlib
import json
import os
import re
import stat
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path

from skilltrial import build, copies

# A shorter line can stand in any text.
SKILL_LINE = 40


class CannotRead(Exception):
    """The run cannot be judged. The message is one sentence that names the file or the entry."""


@contextmanager
def reading(file: str) -> Iterator[None]:
    """Turn every error about a file into CannotRead."""
    try:
        yield
    except json.JSONDecodeError as error:
        raise CannotRead(f"The file {file} is not JSON: {error}.") from error
    except (OSError, RecursionError) as error:
        raise CannotRead(f"The file {file} cannot be read: {copies.reason_of(error)}.") from error
    except (LookupError, TypeError, ValueError, AttributeError) as error:
        raise CannotRead(f"The file {file} has another form than expected: {error!r}.") from error


@dataclass
class Entry:
    """A line of the session's file."""

    # The line's number, from 1.
    number: int
    # `user`, `assistant`, `result`, `notice`, or for all the rest prime-agent's own word.
    kind: str
    time: float
    # What can be seen of a message or a notice: neither thinking nor code.
    text: str
    # The message of the user, the model or a cell, else the whole line.
    raw: dict

    @property
    def broken_off(self) -> bool:
        """Say whether the server or the end of the run cut this message off. None of its cells is run then."""
        return self.raw.get("stopReason") in ("error", "aborted")


@dataclass
class Cell:
    """Code that the model wrote, in the message with this number. It can begin only after `start`."""

    number: int
    id: str
    code: str
    start: float
    broken_off: bool
    result: Entry | None = None


@dataclass
class Code:
    """The Python files of a folder by path, and the paths of those that could not be kept."""

    files: dict[str, bytes]
    unread: set[str]


@dataclass
class Copy:
    """The repository at one moment, copied by the driver."""

    run: Path
    name: str
    kind: str
    turn: int
    id: str | None
    time: float
    head: str | None
    left_out: list[dict]
    # Only a copy after a cell has one.
    cell: Cell | None = None

    @functools.cached_property
    def files(self) -> dict[str, tuple]:
        """Return something that differs when a file differs, for each path."""
        with reading(f"outside/copies/{self.name}"):
            files = {path: seen for path, seen, _ in walk(self.run / "outside", "copies", self.name, "repo")}
            return files | {each["path"]: ("left out",) for each in self.left_out}

    @functools.cached_property
    def code(self) -> Code:
        with reading(f"outside/copies/{self.name}"):
            left_out = {each["path"] for each in self.left_out}
            return code_in(left_out, self.run / "outside", "copies", self.name, "repo")


@dataclass
class TestRun:
    """A run of unittest that the log saw. Without `end` it was stopped."""

    run: Path
    n: int
    start: float
    tests: list[str]
    left_out: list[str]
    end: float | None = None
    ran: int | None = None
    failing: list[dict] = field(default_factory=list)
    skipped: list[str] = field(default_factory=list)

    @functools.cached_property
    def code(self) -> Code:
        """The Python files of the repository when the run began."""
        with reading(f"inside/testlog/{self.n:03d}"):
            return code_in(set(self.left_out), self.run / "inside", "testlog", f"{self.n:03d}")


@dataclass
class Record:
    run: Path
    facts: dict
    end: dict
    entries: list[Entry]
    cells: list[Cell]
    copies: list[Copy]
    test_runs: list[TestRun]

    def turn(self, number: int | None = None) -> list[Entry]:
        """Return the entries of a finished turn, or all that came after the user's last message."""
        last = self.end["turns"][number - 1]["entries"] if number else len(self.entries)
        first = max((entry.number for entry in self.entries[:last] if entry.kind == "user"), default=last)
        return self.entries[first:last]

    def cell_at(self, time: float) -> Cell | None:
        """Return the cell that had begun last at a moment."""
        return next((cell for cell in reversed(self.cells) if cell.start <= time), None)

    def skill_lines(self) -> dict[str, set[str]]:
        """Return for each skill that the run had the lines, squeezed, that only its SKILL.md has.

        The skills of the trial come first, then those that prime-agent brings, as they are installed now.
        """
        lines, startup = {}, set()
        if hashes := self.facts["skills_sha256"]:
            startup = self.lines_of(self.facts["startup_sha256"], "cfg", "APPEND_SYSTEM.md")
            lines = {skill: self.lines_of(hashes[skill], "cfg", "skills", skill, "SKILL.md") for skill in hashes}
        brought = sorted(build.prime_agent_skills().glob("*/SKILL.md"))
        if not brought:
            raise CannotRead("The skills that prime-agent brings are not where they are expected.")
        lines |= {file.parent.name: long_lines(file.read_bytes()) for file in brought}
        return {
            skill: own - startup - set().union(*(lines[other] for other in lines if other != skill))
            for skill, own in lines.items()
        }

    def lines_of(self, sha256: str, *path: str) -> set[str]:
        file = "/".join(("inside", *path))
        with reading(file):
            content = copies.read_file(self.run / "inside", *path)
            if hashlib.sha256(content).hexdigest() != sha256:
                raise CannotRead(f"The file {file} is no longer the one that the run began with.")
            return long_lines(content)


def long_lines(content: bytes) -> set[str]:
    lines = (line.strip() for line in content.decode().splitlines())
    return {squeeze(line) for line in lines if len(line) >= SKILL_LINE}


def sentence(text: str, longest: int = 280) -> str:
    """Return a text in one line, cut if it is long, with one full stop."""
    text = " ".join(text.split())
    return (text if len(text) <= longest else f"{text[:longest].rstrip()} and more").rstrip(".") + "."


def squeeze(text: str) -> str:
    """Return a text without blanks, quotes and backslashes: the same one whether it was printed or shown as a value."""
    return re.sub(r"\\+[nt]|[\s\\'\"]", "", text)


def load(run: Path) -> Record:
    """Read all that a run left. Raise CannotRead when something is missing or does not fit together."""
    facts, end = read_json(run, "facts.json"), read_json(run, "end.json")
    with reading("outside/facts.json"):
        expected = len(build.messages(facts["request"], facts["arm"]))
    with reading("outside/end.json"):
        if end["state"] == "broken":
            raise CannotRead(sentence(f"The session was broken: {end['reason']}"))
        if end["state"] == "done" and len(end["turns"]) != expected:
            raise CannotRead(f"The file outside/end.json has {len(end['turns'])} turns in place of {expected}.")
    entries = read_entries(run, end)
    with reading(f"inside/{end['session']['file']}"):
        levels = {entry.raw["thinkingLevel"] for entry in entries if entry.kind == "thinking_level_change"}
        if levels != {facts["thinking"]}:
            found = " and ".join(sorted(levels)) or "missing"
            raise CannotRead(f"The thinking level in the session is {found}, and not {facts['thinking']}.")
        cells = cells_of(entries)
        check_results(entries, cells, end["state"])
    return Record(run, facts, end, entries, cells, read_copies(run, end, cells), read_test_runs(run))


def read_json(run: Path, name: str) -> dict:
    with reading(f"outside/{name}"):
        return json.loads((run / "outside" / name).read_bytes())


def read_entries(run: Path, end: dict, check: bool = True) -> list[Entry]:
    """Return the lines of the session's file. Unless told otherwise, it must be the one that end.json describes."""
    with reading("outside/end.json"):
        if end["session"] is None:
            raise CannotRead("The session left no file.")
        path, lines, sha256 = (end["session"][name] for name in ("file", "lines", "sha256"))
    with reading(f"inside/{path}"):
        content = copies.read_file(run / "inside", *path.split("/"))
        if check and (content.count(b"\n"), hashlib.sha256(content).hexdigest()) != (lines, sha256):
            raise CannotRead(f"The file inside/{path} is not the one that end.json describes.")
        return entries_in(content, path)


def entries_in(content: bytes, path: str) -> list[Entry]:
    """Return the lines of a session's file with this content. The path is for the message of an error."""
    entries = []
    for number, line in enumerate(content.removesuffix(b"\n").split(b"\n"), 1):
        try:
            line = json.loads(line)
        except ValueError as error:
            raise CannotRead(f"In the file inside/{path}, line {number} is not JSON.") from error
        entries.append(entry_of(number, line))
    return entries


def entry_of(number: int, line: dict) -> Entry:
    raw = line["message"] if line["type"] == "message" else line
    kind = raw.get("role", line["type"])
    content = raw.get("content") or ""
    if not isinstance(content, str):
        content = "\n".join(part["text"] for part in content if part["type"] == "text")
    kinds = {"toolResult": "result", "custom_message": "notice"}
    return Entry(number, kinds.get(kind, kind), datetime.fromisoformat(line["timestamp"]).timestamp(), content, raw)


def cells_of(entries: list[Entry]) -> list[Cell]:
    """Return all cells, each with its result. The server chooses their identifiers, and can use one again."""
    cells, waiting = [], []
    for entry in entries:
        if entry.kind == "assistant":
            calls = [part for part in entry.raw["content"] if part["type"] == "toolCall"]
            waiting = [
                Cell(entry.number, call["id"], str(call["arguments"].get("code", "")), entry.time, entry.broken_off)
                for call in calls
            ]
            cells += waiting
        elif entry.kind == "result":
            cell = next((cell for cell in waiting if cell.id == entry.raw["toolCallId"] and not cell.result), None)
            if not cell:
                raise CannotRead(f"Entry {entry.number} is the result of no cell.")
            cell.result = entry
            # prime-agent runs the cells of a message one after the other.
            for later in waiting:
                if not later.result:
                    later.start = entry.time
    return cells


def check_results(entries: list[Entry], cells: list[Cell], state: str) -> None:
    """Every cell that was run has a result. Only the end of the time can take it from the last message."""
    last = max((entry.number for entry in entries if entry.kind in ("user", "assistant")), default=0)
    for cell in cells:
        cut_off = state == "too-long" and cell.number == last
        if not cell.result and not cell.broken_off and not cut_off:
            raise CannotRead(f"The cell in entry {cell.number} has no result.")


def read_copies(run: Path, end: dict, cells: list[Cell]) -> list[Copy]:
    """Return the copies in their order. There must be one for the start, for each finished turn and each cell in it."""
    with reading("outside/copies"):
        names = sorted(copies.names_in(run / "outside", "copies"), key=lambda name: int(name.partition("-")[0]))
    found = []
    for name in names:
        with reading(f"outside/copies/{name}/copy.json"):
            about = json.loads((run / "outside" / "copies" / name / "copy.json").read_bytes())
            fields = (about[key] for key in ("kind", "turn", "toolCallId", "time", "head", "left_out"))
            found.append(Copy(run, name, *fields))
    if [copy.kind for copy in found[:1]] != ["start"]:
        raise CannotRead("The copy of the repository at the start is missing.")

    with reading("outside/end.json"):
        turns = len(end["turns"])
        last = end["turns"][-1]["entries"] if turns else 0
    if [copy.turn for copy in found if copy.kind == "turn"] != list(range(1, turns + 1)):
        raise CannotRead("A copy of the repository at the end of a turn is missing.")
    after_cells = iter([copy for copy in found if copy.kind == "cell"])
    for cell in cells:
        if cell.result:
            copy = next(after_cells, None)
            if copy and copy.id == cell.id:
                copy.cell = cell
            elif cell.result.number <= last:
                raise CannotRead(f"The copy of the repository after the cell in entry {cell.number} is missing.")
    return found


def read_test_runs(run: Path) -> list[TestRun]:
    """Return the runs of unittest in the order in which they began."""
    found = {}
    with reading("inside/testlog"):
        if "runs.jsonl" not in copies.names_in(run / "inside", "testlog"):
            return []
    with reading("inside/testlog/runs.jsonl"):
        for line in copies.read_file(run / "inside", "testlog", "runs.jsonl", limit=copies.MAX_FILE).splitlines():
            row = json.loads(line)
            if row["event"] == "start":
                found[row["n"]] = TestRun(run, *(row[key] for key in ("n", "time", "tests", "left_out")))
            else:
                ended = found[row["n"]]
                ended.end, ended.ran, ended.skipped = row["time"], row["ran"], row["skipped"]
                keys = ("test", "kind", "line", "text")
                ended.failing = [{key: str(each[key]) for key in keys} for each in row["failing"]]
        return sorted(found.values(), key=lambda each: each.start)


def walk(root: Path, *parts: str) -> Iterator[tuple[str, tuple, bytes | None]]:
    """Go through the files under a folder without following links.

    Give for each its path, something that differs when the file differs, and its content if it is Python code.
    """

    def inside(folder: int, path: str) -> Iterator[tuple[str, tuple, bytes | None]]:
        for name in sorted(os.listdir(folder)):
            inner = os.path.join(path, name)
            mode = os.stat(name, dir_fd=folder, follow_symlinks=False).st_mode
            if stat.S_ISDIR(mode):
                opened = os.open(name, copies.OPEN_FOLDER, dir_fd=folder)
                try:
                    yield from inside(opened, inner)
                finally:
                    os.close(opened)
            elif stat.S_ISLNK(mode):
                yield inner, ("link", os.readlink(name, dir_fd=folder)), None
            else:
                content, mode = copies.read_at(folder, name, copies.MAX_FILE)
                seen = ("file", bool(mode & 0o111), hashlib.sha256(content).hexdigest())
                yield inner, seen, content if name.endswith(".py") else None

    with copies.open_folder(root, *parts) as folder:
        yield from inside(folder, "")


def code_in(left_out: set[str], root: Path, *parts: str) -> Code:
    files, unread = {}, set(left_out)
    for path, _, content in walk(root, *parts):
        if content is not None:
            files[path] = content
        elif path.endswith(".py"):
            unread.add(path)
    return Code(files, unread)
