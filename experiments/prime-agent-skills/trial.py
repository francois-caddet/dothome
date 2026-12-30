#!/usr/bin/env python3
"""The prime-agent skills trial, from the command line.

Every command ends with status 0 for pass, 1 for fail and 2 for COULD NOT RUN.
"""

import argparse
import json
import sys
import traceback
import unittest
from collections.abc import Iterator
from pathlib import Path

from skilltrial import build, limit

PASS, FAIL, COULD_NOT_RUN = 0, 1, 2
WORDS = {PASS: "pass", FAIL: "FAIL", COULD_NOT_RUN: "COULD NOT RUN"}


def main(arguments: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True, metavar="COMMAND")
    commands.add_parser("check", help="try the write limit, and compare the versions with those of the last run")
    options = parser.parse_args(arguments)
    try:
        return {"check": check}[options.command]()
    except Exception as error:
        print(traceback.format_exc(), file=sys.stderr)
        print(f"{WORDS[COULD_NOT_RUN]}: {error!r}")
        return COULD_NOT_RUN


def check() -> int:
    """Say in one sentence per point whether the trial can run on this machine."""
    print(compare_versions(build.versions(), limit.TRIAL), flush=True)
    statuses = []
    for test in tests_in(unittest.defaultTestLoader.loadTestsFromName("tests.test_limit")):
        status, sentence = try_point(test)
        print(sentence, flush=True)
        statuses.append(status)
    status = overall(statuses)
    print(f"{WORDS[status]}: the write limit, {statuses.count(PASS)} of {len(statuses)} points pass.")
    return status


def compare_versions(now: dict[str, str], root: Path) -> str:
    """Compare versions with the newest run under a folder. A change is news, not a failure."""
    runs = sorted(root.glob("*/run-*/outside/facts.json"), key=lambda file: file.stat().st_mtime)
    if not runs:
        return "Versions: no earlier run to compare with."
    before = json.loads(runs[-1].read_text(encoding="utf-8"))["versions"]
    name = runs[-1].parents[1].relative_to(root)
    changes = [
        f"{program} was {before.get(program)}, is now {now.get(program)}"
        for program in sorted(before | now)
        if before.get(program) != now.get(program)
    ]
    if not changes:
        return f"Versions: the same as in {name}."
    return f"Versions: changed since {name}: {'; '.join(changes)}."


def tests_in(suite: unittest.TestSuite) -> Iterator[unittest.TestCase]:
    for item in suite:
        if isinstance(item, unittest.TestSuite):
            yield from tests_in(item)
        else:
            yield item


class Outcome(unittest.TestResult):
    """The outcome of one test: every status it met, and the first line of each reason."""

    def __init__(self):
        super().__init__()
        self.statuses, self.reasons = [], []

    def note(self, status: int, reason: str) -> None:
        self.statuses.append(status)
        self.reasons.append(reason.partition("\n")[0])

    def addSuccess(self, test):
        self.statuses.append(PASS)

    def addFailure(self, test, err):
        self.note(FAIL, str(err[1]))

    def addError(self, test, err):
        self.note(COULD_NOT_RUN, str(err[1]))

    def addSkip(self, test, reason):
        self.note(COULD_NOT_RUN, reason)

    def addSubTest(self, test, subtest, err):
        if err is not None:
            self.note(FAIL if issubclass(err[0], test.failureException) else COULD_NOT_RUN, str(err[1]))


def try_point(test: unittest.TestCase) -> tuple[int, str]:
    """Run one test. Return its status, and a sentence made of its docstring's first line and of what went wrong."""
    outcome = Outcome()
    test.run(outcome)
    status = overall(outcome.statuses)
    return status, " ".join([f"{WORDS[status]}: {test.shortDescription() or test.id()}", *outcome.reasons])


def overall(statuses: list[int]) -> int:
    """Return one status for several: a failure outweighs what could not run, and nothing at all is no pass."""
    if FAIL in statuses:
        return FAIL
    return max(statuses, default=COULD_NOT_RUN)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
