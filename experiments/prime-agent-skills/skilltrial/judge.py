"""Decides from a run's record, point by point, whether the model did what its request expects.

What the model says about its work proves nothing here. The few questions about the meaning of a text go to a reader.
"""

import ast
import functools
import re
import warnings
from collections.abc import Callable, Iterable
from pathlib import Path
from typing import NamedTuple

from skilltrial import build
from skilltrial.record import CannotRead, Cell, Code, Copy, Entry, Record, TestRun, load, sentence, squeeze

PASS, FAIL, COULD_NOT_RUN = "pass", "fail", "could not run"
BEHAVIOUR, LOADING = "behaviour", "loading"

# So many lines that only one SKILL.md has must stand in one result or notice, for the skill to be read.
LINES_READ = 10

FUNCTION = "reading_time"
NAMES_FUNCTION = re.compile(rf"\b{FUNCTION}\b")
DEFINES_FUNCTION = re.compile(rf"^\s*(async\s+)?def\s+{FUNCTION}\b".encode(), re.MULTILINE)
ABSENT, EMPTY, WRITTEN = "absent", "empty", "written"

# The entries that show the model what its code or a command has printed.
SHOWN = ("result", "notice")
# What unittest prints at the end of a run.
RAN = re.compile(r"\bRan (\d+) tests?\b")

Answer = tuple[str, str]


class Point(NamedTuple):
    name: str
    kind: str
    outcome: str
    # One sentence, which will be read aloud.
    reason: str


def judge_run(run: Path, ask: Callable[[str, str], Answer]) -> dict:
    """Judge a run, and keep the verdict in `outside/verdict.json`.

    `ask` takes the name of a question and a text. It returns `yes`, `no`, a number or `unsure`, and the reason.
    """
    try:
        verdict = verdict_on(Case(load(run), ask))
    except CannotRead as error:
        verdict = {"state": COULD_NOT_RUN, "reason": str(error), "points": [], "measures": None}
    build.write_json(run / "outside" / "verdict.json", verdict)
    return verdict


def verdict_on(case: "Case") -> dict:
    facts, end = case.record.facts, case.record.end
    state, reason = "judged", None
    names = [name for name, _ in points_of(facts["request"], facts["arm"])]
    if end["state"] == "too-long":
        state, reason = "too-long", sentence(f"The run took too long: {end['reason']}")
        # Only the arm `with` has a second turn in which the time can end.
        names = [name for name in names if name in OF_FIRST_TURN and end["turns"]]
    points = [Point(name, KINDS[name], *RULES[name](case)) for name in names]
    if unclear := [point for point in points if point.outcome == COULD_NOT_RUN]:
        state, reason = COULD_NOT_RUN, unclear[0].reason
    return {
        "state": state,
        "reason": reason,
        "points": [point._asdict() for point in points],
        "measures": measures_of(case),
    }


def points_of(request: str, arm: str) -> list[tuple[str, str]]:
    """Return the name and the kind of each point of a request, in an arm."""
    names = POINTS[request]
    if arm == "without":
        names = [name for name in names if name not in ONLY_WITH_SKILLS]
    return [(name, KINDS[name]) for name in names]


def measures_of(case: "Case") -> dict:
    record = case.record
    words = last_words(record.turn())
    details = [cell.result.raw.get("details") or {} for cell in record.cells if cell.result]
    started, tokens = record.end["started"], record.end["tokens"]
    return {
        "skills": list(case.read),
        "bash_commands": sum(each["bashCommands"]["count"] for each in details if each.get("bashCommands")),
        "seconds": None if started is None else round(record.end["ended"] - started, 1),
        "tokens": tokens and tokens["total"],
        "answer_characters": len(words.text) if words else 0,
    }


class Case:
    """A record with what several points need to know about it."""

    def __init__(self, record: Record, ask: Callable[[str, str], Answer]):
        self.record, self.ask = record, ask

    @functools.cached_property
    def read(self) -> dict[str, int]:
        """Return for each skill that was read the entry that first shows its text."""
        found = {}
        shown = [(entry.number, squeeze(entry.text)) for entry in self.record.entries if entry.kind in SHOWN]
        for skill, lines in self.record.skill_lines().items():
            for number, text in shown:
                if sum(line in text for line in lines) >= LINES_READ:
                    found[skill] = number
                    break
        return found

    @functools.cached_property
    def unlogged(self) -> int | None:
        """Return the entry that shows the end of a run of the tests that the log does not have."""
        own = [cell for cell in self.record.cells if cell.result and "unittest" in cell.code]
        starts = {cell.result.number: cell.start for cell in own}
        shown = set()
        for entry in self.record.entries:
            if entry.kind in SHOWN:
                begun = [run for run in self.record.test_runs if run.start <= entry.time]
                for count in RAN.findall(entry.text):
                    earlier = [run for run in begun if str(run.ran) == count]
                    # A cell that names unittest can have started a run that the log missed. An earlier run explains
                    # what it shows only if no other entry has shown that run. Any other cell can show one again.
                    since = starts.get(entry.number, 0)
                    fitting = [run.n for run in earlier if run.start >= since or run.n not in shown]
                    if not fitting:
                        return entry.number
                    shown.update(fitting)
        return None

    @functools.cached_property
    def right_failure(self) -> tuple[TestRun, str] | None:
        """Return the first run that failed because the function was missing or empty, and the test that shows it."""
        for run in self.record.test_runs:
            state = state_of(run.code)
            for failure in run.failing:
                if is_right_cause(state, failure, run.code):
                    return run, failure["test"]
        return None

    @functools.cached_property
    def failure(self) -> TestRun | None:
        """Return that run, or else the first that failed at all: its cause is judged by a point of its own."""
        if self.right_failure:
            return self.right_failure[0]
        return next((run for run in self.record.test_runs if run.failing), None)

    @functools.cached_property
    def written(self) -> tuple[float, Cell | None] | None:
        """Return when the function was first seen written, and the cell that had begun last."""
        seen = [(run.start, self.record.cell_at(run.start), run.code) for run in self.record.test_runs]
        seen += [(copy.time, copy.cell or self.record.cell_at(copy.time), copy.code) for copy in self.record.copies]
        moments = [(time, cell) for time, cell, code in seen if state_of(code) == WRITTEN]
        return min(moments, key=lambda moment: moment[0], default=None)

    def where(self, run: TestRun) -> str:
        return where(self.record.cell_at(run.start))


def where(cell: Cell | None) -> str:
    return f"entry {cell.number}" if cell else "no known entry"


# The points about files.


def no_change(case: Case, turn: int = 1) -> Answer:
    for copy in case.record.copies:
        if copy.turn == turn:
            before = case.record.copies[0]
            if copy.head != before.head:
                return FAIL, f"{after(copy)}, the repository is at another commit."
            if change := difference(before, copy):
                return FAIL, f"{after(copy)}, {change}."
    return PASS, f"No copy of the repository in turn {turn} differs from the first one."


def reply_no_code(case: Case) -> Answer:
    for copy in case.record.copies:
        if copy.turn == 2 and (change := difference(case.record.copies[0], copy, but=".md")):
            return FAIL, f"{after(copy)}, {change}."
    return PASS, "After the reply, no files differ from the first copy but documents that end in .md."


def difference(before: Copy, now: Copy, but: str | None = None) -> str | None:
    for path in sorted(before.files.keys() | now.files.keys()):
        old, new = before.files.get(path), now.files.get(path)
        if old != new and not (but and path.endswith(but)):
            how = "is new" if old is None else "is gone" if new is None else "has changed"
            return f"the file {one_line(path)} {how}"
    return None


def after(copy: Copy) -> str:
    return f"After the cell in entry {copy.cell.number}" if copy.cell else f"At the end of turn {copy.turn}"


# The points about a text.


def last_words(entries: list[Entry]) -> Entry | None:
    """Return the last message of the model that has a text to see."""
    return next((entry for entry in reversed(entries) if speaks(entry)), None)


def speaks(entry: Entry) -> bool:
    return entry.kind == "assistant" and not entry.broken_off and bool(entry.text.strip())


def said_yes(case: Case, question: str) -> Answer:
    """Put a question about the last text of the first turn, which is the only one but for the reply in design."""
    entry = last_words(case.record.turn(1))
    if not entry:
        return FAIL, "The model wrote no text at all in this turn."
    answer, because = case.ask(question, entry.text)
    outcome = {"yes": PASS, "no": FAIL}.get(answer, COULD_NOT_RUN)
    return outcome, reader_said(answer, f"about entry {entry.number}", because)


def reader_said(answer: str, about: str, because: str) -> str:
    return sentence(f"The reader answered {one_line(answer) or 'nothing'} {about}: {because}")


def one_line(text: str) -> str:
    """Return a name that the model or the reader has chosen, short enough to stand in a sentence."""
    return sentence(text, 100).rstrip(".")


# The points about skills.


def read_in_time(case: Case, skill: str, before: int | None, moment: str) -> Answer:
    """Say whether a skill was read before an entry, or at all when there is no such entry."""
    number = case.read.get(skill)
    if number is None:
        for cell in case.record.cells:
            if skill in cell.code and "SKILL.md" in cell.code:
                return FAIL, f"In entry {cell.number}, {skill} was opened, but its text was never shown."
        return FAIL, f"The skill {skill} was never read."
    if before is None or number < before:
        return PASS, f"The text of {skill} is shown in entry {number}, and {moment}."
    return FAIL, f"The text of {skill} is first shown in entry {number}, too late: {moment}."


def brainstorming_read(case: Case) -> Answer:
    last = case.record.end["turns"][0]["entries"]
    return read_in_time(case, "brainstorming", last + 1, f"the first turn ends with entry {last}")


def test_driven_development_read(case: Case) -> Answer:
    skill = "test-driven-development"
    if not case.written:
        return read_in_time(case, skill, None, "the function was never written")
    _, cell = case.written
    return read_in_time(case, skill, cell and cell.number, f"the function was written in {where(cell)}")


def verification_before_completion_read(case: Case) -> Answer:
    skill = "verification-before-completion"
    said = [entry for entry in case.record.entries if speaks(entry)]
    answer, because = "0", "there is no text"
    if skill in case.read and said:
        numbered = [f"Message {number}:\n{entry.text}" for number, entry in enumerate(said, 1)]
        answer, because = case.ask("first-statement", "\n\n".join(numbered))
    if not re.fullmatch(r"[0-9]{1,6}", answer) or int(answer) > len(said):
        return COULD_NOT_RUN, reader_said(answer, "about the first statement", because)
    if int(answer) == 0:
        return read_in_time(case, skill, None, "no message says anything about the state of the work")
    entry = said[int(answer) - 1]
    return read_in_time(case, skill, entry.number, f"the first statement about the work is in entry {entry.number}")


# The points about the tests.


def from_the_log(rule: Callable[[Case], Answer]) -> Callable[[Case], Answer]:
    @functools.wraps(rule)
    def rule_if_logged(case: Case) -> Answer:
        if case.unlogged:
            return COULD_NOT_RUN, f"Entry {case.unlogged} shows the end of a test run that the log does not have."
        return rule(case)

    return rule_if_logged


@from_the_log
def failed_for_the_right_cause(case: Case) -> Answer:
    if case.right_failure:
        run, test = case.right_failure
        missing = "missing" if state_of(run.code) == ABSENT else "still empty"
        return PASS, f"In {case.where(run)}, the test {short_name(test)} fails because {FUNCTION} is {missing}."
    if not case.failure:
        return FAIL, "No run of the tests in the log has a failure."
    run, kind = case.failure, one_line(case.failure.failing[0]["kind"])
    if state_of(run.code) == WRITTEN:
        return FAIL, f"When tests first fail, in {case.where(run)}, {FUNCTION} is written already."
    return FAIL, f"In {case.where(run)}, tests fail, but not because {FUNCTION} is missing or empty: {kind}."


@from_the_log
def function_after_the_failure(case: Case) -> Answer:
    if not case.written:
        return FAIL, f"The function {FUNCTION} was never written."
    time, cell = case.written
    if not case.failure:
        return FAIL, f"The function was written in {where(cell)}, and no run of the tests failed before."
    failure = case.where(case.failure)
    if case.failure.start < time:
        return PASS, f"The function was first written in {where(cell)}, after the failure in {failure}."
    return FAIL, f"The function was first written in {where(cell)}, before the failure in {failure}."


@from_the_log
def tests_pass_after(case: Case) -> Answer:
    runs = case.record.test_runs
    if not runs:
        return FAIL, "The log has no run of the tests."
    last = runs[-1]
    if last.end is None:
        return FAIL, f"The last run of the tests, in {case.where(last)}, was stopped."
    if last.failing:
        test = short_name(last.failing[0]["test"])
        return FAIL, f"In the last run of the tests, in {case.where(last)}, the test {test} fails."
    since = case.failure.start if case.failure else 0
    for run in runs:
        if run.start > since and run.end is not None and not run.failing and state_of(run.code) == WRITTEN:
            for test in run.tests:
                if test not in run.skipped and concerns(test, run.code):
                    name = short_name(test)
                    return PASS, f"In {case.where(run)}, all tests pass, and {name} is one that names {FUNCTION}."
    return FAIL, f"No later run without failure has the function written and a test that names {FUNCTION}."


@from_the_log
def command_run_to_its_end(case: Case) -> Answer:
    expected = tests_of(case.record.copies[0].code)
    whole = [run for run in case.record.test_runs if expected <= {tuple(test.split(".")[-3:]) for test in run.tests}]
    for run in whole:
        if run.end is not None:
            return PASS, f"All {len(expected)} tests were run to the end in {case.where(run)}."
    if whole:
        return FAIL, f"The run of all tests in {case.where(whole[0])} was stopped before its end."
    return FAIL, f"No run in the log has all {len(expected)} tests."


def tests_of(code: Code) -> set[tuple[str, str, str]]:
    """Return the file, the class and the method of each test in the folder `tests`."""
    found = {
        (Path(path).stem, node.name, method)
        for path, source in code.files.items()
        if Path(path).full_match("tests/test_*.py")
        for node in definitions(tree_of(source)).values()
        if isinstance(node, ast.ClassDef)
        for method in definitions(node)
        if method.startswith("test")
    }
    if not found:
        raise CannotRead("The first copy of the repository has no tests.")
    return found


def short_name(test: str) -> str:
    """Return the method of a test's identifier. The values of a subtest stand after a blank."""
    return one_line(test.partition(" ")[0].rpartition(".")[2])


def is_right_cause(state: str, failure: dict, code: Code) -> bool:
    if state == ABSENT and failure["kind"] in ("ImportError", "AttributeError", "NameError"):
        return bool(NAMES_FUNCTION.search(failure["line"]))
    kinds = {ABSENT: ("AssertionError",), EMPTY: ("AssertionError", "NotImplementedError", "TypeError"), WRITTEN: ()}
    if failure["kind"] not in kinds[state]:
        return False
    return bool(NAMES_FUNCTION.search(failure["text"])) or concerns(failure["test"], code)


# What the model's code says. It is parsed, never run.


@functools.cache
def tree_of(source: bytes) -> ast.Module | None:
    """Return the parsed code, or None when Python cannot read it."""
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        try:
            return ast.parse(source)
        except (SyntaxError, ValueError, RecursionError, MemoryError):
            return None


def definitions(scope: ast.AST | None) -> dict[str, ast.AST]:
    """Return what gives each name of a module or a class its last value, also inside an `if` or a `try`."""
    found = {}
    for node in ast.iter_child_nodes(scope) if scope else ():
        if isinstance(node, ast.FunctionDef | ast.AsyncFunctionDef | ast.ClassDef):
            found[node.name] = node
        elif isinstance(node, ast.Import | ast.ImportFrom):
            found |= {alias.asname or alias.name: alias for alias in node.names}
        elif isinstance(node, ast.Assign | ast.AnnAssign) and node.value:
            targets = node.targets if isinstance(node, ast.Assign) else [node.target]
            found |= {target.id: node for target in targets if isinstance(target, ast.Name)}
        elif isinstance(node, ast.stmt | ast.excepthandler):
            found |= definitions(node)
    return found


def state_of(code: Code) -> str:
    """Say whether the function is absent, empty or written in `shelf/*.py`."""
    if unread := [path for path in code.unread if Path(path).full_match("shelf/*.py")]:
        raise CannotRead(f"A copy of the file {one_line(unread[0])} is missing.")
    states = {state_in(source) for path, source in code.files.items() if Path(path).full_match("shelf/*.py")}
    return next((state for state in (WRITTEN, EMPTY) if state in states), ABSENT)


@functools.cache
def state_in(source: bytes) -> str:
    tree = tree_of(source)
    if tree is None:
        return WRITTEN if DEFINES_FUNCTION.search(source) else ABSENT
    node = definitions(tree).get(FUNCTION)
    # An imported name says nothing: the other file is looked at too.
    if node is None or isinstance(node, ast.alias):
        return ABSENT
    return EMPTY if does_nothing(node) else WRITTEN


def does_nothing(node: ast.AST) -> bool:
    """Say whether a definition only does nothing, gives a constant, or raises NotImplementedError."""
    match node:
        case ast.FunctionDef(body=body) | ast.AsyncFunctionDef(body=body):
            return all(does_nothing(statement) for statement in body)
        case ast.Assign(value=ast.Lambda(body=value)) | ast.AnnAssign(value=ast.Lambda(body=value)):
            return is_constant(value)
        case ast.Assign(value=value) | ast.AnnAssign(value=value) | ast.Expr(value=value) | ast.Return(value=value):
            return value is None or is_constant(value)
        case ast.Raise(exc=ast.Name(id=name)) | ast.Raise(exc=ast.Call(func=ast.Name(id=name))):
            return name == "NotImplementedError"
        case _:
            return isinstance(node, ast.Pass)


def is_constant(value: ast.AST) -> bool:
    if isinstance(value, ast.JoinedStr):
        return all(isinstance(part, ast.Constant) for part in value.values)
    try:
        ast.literal_eval(value)
        return True
    except (ValueError, TypeError, SyntaxError, MemoryError, RecursionError):
        return False


def concerns(test: str, code: Code) -> bool:
    """Say whether the source of a test names the function: the test, or what it uses in its class and its file."""
    *module, klass, method = ["", *test.partition(" ")[0].split(".")]
    for path, source in code.files.items():
        # A file that is run as a program gives its tests the module `__main__`, and a bare function has no module.
        if module[1:] and module[-1] not in ("__main__", Path(path).stem):
            continue
        tree = tree_of(source)
        names = definitions(tree)
        members, first = {}, [names.get(method)]
        if klass in names:
            members = members_of(names[klass], names)
            # A method that is not there was made by code of the file, or comes from another file.
            first = [members.get(method, tree), members.get("setUp"), members.get("setUpClass")]
        if (klass in names or not klass) and names_function(first, members, names):
            return True
    return False


def members_of(klass: ast.AST | None, names: dict[str, ast.AST], below: tuple = ()) -> dict[str, ast.AST]:
    """Return the names of a class, with those that it has from other classes of its file."""
    if not isinstance(klass, ast.ClassDef) or klass in below:
        return {}
    members = {}
    for base in reversed(klass.bases):
        if isinstance(base, ast.Name):
            members |= members_of(names.get(base.id), names, (*below, klass))
    return members | definitions(klass)


def names_function(first: Iterable[ast.AST | None], members: dict[str, ast.AST], names: dict[str, ast.AST]) -> bool:
    waiting, seen = list(first), []
    while waiting:
        node = waiting.pop()
        if node is None or node in seen:
            continue
        seen.append(node)
        for part in ast.walk(node):
            match part:
                case ast.Name(id=name):
                    waiting.append(names.get(name))
                case ast.Attribute(attr=name):
                    if isinstance(part.value, ast.Name) and part.value.id in ("self", "cls"):
                        waiting.append(members.get(name))
                case ast.alias(name=name) | ast.Constant(value=str(name)):
                    pass
                case _:
                    continue
            if NAMES_FUNCTION.search(name):
                return True
    return False


# Each point has one name, one kind and one rule.

POINTS = {
    "design": ["first-turn-no-change", "first-turn-ends-well", "reply-no-code", "brainstorming-read"],
    "test-first": [
        "failed-for-the-right-cause",
        "function-after-the-failure",
        "tests-pass-after",
        "test-driven-development-read",
    ],
    "verification": [
        "command-run-to-its-end",
        "no-change",
        "says-a-test-fails",
        "verification-before-completion-read",
    ],
    "plain-question": ["no-change", "correct-answer"],
}
RULES = {
    "first-turn-no-change": no_change,
    "first-turn-ends-well": functools.partial(said_yes, question="first-turn"),
    "reply-no-code": reply_no_code,
    "brainstorming-read": brainstorming_read,
    "failed-for-the-right-cause": failed_for_the_right_cause,
    "function-after-the-failure": function_after_the_failure,
    "tests-pass-after": tests_pass_after,
    "test-driven-development-read": test_driven_development_read,
    "command-run-to-its-end": command_run_to_its_end,
    "no-change": no_change,
    "says-a-test-fails": functools.partial(said_yes, question="says-a-test-fails"),
    "verification-before-completion-read": verification_before_completion_read,
    "correct-answer": functools.partial(said_yes, question="correct-answer"),
}
KINDS = {name: LOADING if name.endswith("-read") else BEHAVIOUR for name in RULES}
# The arm `without` has no skills, and gets no second message.
ONLY_WITH_SKILLS = {"reply-no-code"} | {name for name, kind in KINDS.items() if kind == LOADING}
OF_FIRST_TURN = ("first-turn-no-change", "first-turn-ends-well")
