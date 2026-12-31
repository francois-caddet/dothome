#!/usr/bin/env python3
"""The prime-agent skills trial, from the command line.

Every command ends with status 0 for pass, 1 for fail and 2 for COULD NOT RUN.
"""

import argparse
import json
import signal
import sys
import traceback
import unittest
from collections.abc import Callable, Iterator
from pathlib import Path

from skilltrial import batch, build, judge, limit, reader, record, report, session, show

PASS, FAIL, COULD_NOT_RUN = 0, 1, 2
WORDS = {PASS: "pass", FAIL: "FAIL", COULD_NOT_RUN: "COULD NOT RUN"}
STOP_SIGNALS = (signal.SIGTERM, signal.SIGINT, signal.SIGHUP)
STARTUP = build.EXP / "startup" / "APPEND_SYSTEM.md"
GOES_ON = " The same command goes on where it stopped."


def main(arguments: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True, metavar="COMMAND")
    run_all = commands.add_parser("run", help="do the whole trial: the check, the forty runs, and the report")
    pilot_runs = commands.add_parser("pilot", help="do one run of each request, never counted, and estimate the time")
    for command in (run_all, pilot_runs):
        command.add_argument("--model", default=build.MODEL, help="another model of the same server")
        command.add_argument("--startup", type=Path, default=STARTUP, metavar="FILE", help="another startup text")
        command.add_argument("--holder", default="user", help="the name that others who want the GPU will see")
    tell = commands.add_parser("report", help="count a finished batch again, and write its report")
    for command in (run_all, pilot_runs, tell):
        command.add_argument("--name", required=True, help="the batch, which is a folder under the trial's own")
    commands.add_parser("session", help="talk to prime-agent yourself, under the same limit and with the three skills")
    commands.add_parser("check", help="try the write limit, and compare the versions with those of the last run")
    one_run = commands.add_parser("one", help="drive the session of one run, in a folder that is already built")
    judge_run = commands.add_parser("judge", help="judge one run, and keep the verdict in outside/verdict.json")
    show_run = commands.add_parser("show", help="write a whole run as plain text to listen to")
    commands.add_parser("check-reader", help="put the four questions to the reader, about texts with a known answer")
    for command in (one_run, judge_run, show_run):
        command.add_argument("run", type=Path, metavar="RUN", help="the run's folder")
    options = parser.parse_args(arguments)
    try:
        match options.command:
            case "run":
                return until_stopped(lambda: whole_trial(options), GOES_ON)
            case "pilot":
                return until_stopped(lambda: pilot(options), GOES_ON)
            case "report":
                return tell_report(options.name)
            case "session":
                return until_stopped(own_session)
            case "one":
                return one(options.run)
            case "judge":
                return say_verdict(judge.judge_run(options.run, reader.for_run(options.run)))
            case "show":
                print("\n\n".join(show.paragraphs(options.run)))
                return PASS
            case "check-reader":
                return check_reader()
            case _:
                return check()
    except (batch.Stop, record.CannotRead) as reason:
        print(f"{WORDS[COULD_NOT_RUN]}: {reason}")
        return COULD_NOT_RUN
    except Exception as error:
        print(traceback.format_exc(), file=sys.stderr)
        print(f"{WORDS[COULD_NOT_RUN]}: {error!r}")
        return COULD_NOT_RUN


class Stopped(KeyboardInterrupt):
    """A signal asked this program to end. The message is the signal's name.

    It is a KeyboardInterrupt because unittest, which `check` uses, takes all else for the result of a test.
    """


def stop_on_signal(number: int, _) -> None:
    # heavy-job can send the same signal more than once. What is left to do takes seconds, and must not be cut short.
    # The programs started from here on ignore these signals too.
    for each in STOP_SIGNALS:
        signal.signal(each, signal.SIG_IGN)
    raise Stopped(signal.Signals(number).name)


def until_stopped(work: Callable[[], int], then: str = "") -> int:
    """Do work that cleans up behind itself, and return its status, also when TERM, INT or HUP ends it early.

    `then` is what to say in that case, after the signal.
    """
    try:
        for each in STOP_SIGNALS:
            signal.signal(each, stop_on_signal)
        return work()
    except Stopped as signal_name:
        print(f"{WORDS[COULD_NOT_RUN]}: stopped by {signal_name}.{then}")
        return COULD_NOT_RUN


def whole_trial(options: argparse.Namespace) -> int:
    """Check the machine, do the runs that are left, and tell the report."""
    batch.folder_of(options.name)
    plan = batch.order()
    print(f"This checks the machine, does {len(plan)} runs one after the other, and writes the report.", flush=True)
    if status := check(options.model):
        print(f"{WORDS[status]}: the check does not pass, so no run was started.")
        return status
    return run_batch(options, plan) or tell_report(options.name)


def pilot(options: argparse.Namespace) -> int:
    """Do one run of each request with the added text, and say how long they took."""
    plan = batch.pilot_order()
    print(f"This does {len(plan)} runs one after the other. They are never counted.", flush=True)
    if status := run_batch(options, plan):
        return status
    print("\n".join(report.times(options.name)))
    print(f"{WORDS[PASS]}: the pilot {options.name} is finished.")
    return PASS


def run_batch(options: argparse.Namespace, plan: list[dict]) -> int:
    return batch.run_all(
        options.name,
        plan,
        model=options.model,
        base_url=build.BASE_URL,
        startup=options.startup.resolve(),
        holder=options.holder,
        ask=reader.for_run,
    )


def tell_report(name: str) -> int:
    file = report.write(name)
    print(file.read_text(encoding="utf-8"))
    print(f"{WORDS[PASS]}: the report of the batch {name} is in {file}.")
    return PASS


def own_session(folder: Path = limit.TRIAL / "session") -> int:
    """Give the user's terminal to prime-agent, in a new folder of a run in the arm `with`. It ends in every case."""
    if not (sys.stdin.isatty() and sys.stdout.isatty()):
        print(f"{WORDS[COULD_NOT_RUN]}: this command needs a terminal.")
        return COULD_NOT_RUN
    number = 1 + max((int(run.name.removeprefix("run-")) for run in folder.glob("run-*")), default=0)
    run = folder / f"run-{number:03d}"
    settings = {"model": build.MODEL, "base_url": build.BASE_URL, "thinking": batch.THINKING}
    build.make_run(run, "design", "with", **settings)
    print("prime-agent starts now, with the startup text and the three skills, in a new copy of the test repository.")
    print(f"It can change nothing outside of {run}.")
    print("To leave, type /quit and press Enter, or press Control and C twice.", flush=True)
    unit = session.unit_of(run)
    program = limit.in_terminal(run, unit, ["prime-agent"])
    try:
        status = program.wait()
    finally:
        stopped = limit.stop(unit)
        program.wait(limit.STOP_SECONDS)
    if status or not stopped:
        problem = f"prime-agent ended with status {status}" if stopped else f"the unit {unit} still runs"
        print(f"{WORDS[COULD_NOT_RUN]}: {problem}. The files are in {run}.")
        return COULD_NOT_RUN
    print(f"{WORDS[PASS]}: the session has ended. Its files are in {run}.")
    return PASS


def one(run: Path) -> int:
    """Drive the session of one run. `outside/end.json` holds the result; the status only says how the session ended."""
    try:
        for each in STOP_SIGNALS:
            signal.signal(each, stop_on_signal)
        facts = json.loads((run / "outside" / "facts.json").read_text(encoding="utf-8"))
        return say_end(session.drive(run, build.messages(facts["request"], facts["arm"])))
    except Stopped as signal_name:
        # Once more, for a signal that came while the unit was being stopped.
        unit = session.unit_of(run)
        left = "" if limit.stop(unit) else f", and {unit} still runs"
        print(f"{WORDS[COULD_NOT_RUN]}: stopped by {signal_name}{left}")
        return COULD_NOT_RUN


def say_end(end: dict) -> int:
    """Print how a session ended, and return the status for it."""
    if end["state"] == "done":
        turns, seconds = len(end["turns"]), end["ended"] - end["started"]
        print(f"{WORDS[PASS]}: the session has ended after {seconds:.0f} seconds, turns: {turns}")
        return PASS
    if end["state"] == "too-long":
        print(f"{WORDS[FAIL]}: too long, {end['reason']}")
        return FAIL
    print(f"{WORDS[COULD_NOT_RUN]}: {end['reason']}")
    return COULD_NOT_RUN


def say_verdict(verdict: dict) -> int:
    """Print a verdict, one line for each point, and return the status for it."""
    statuses = {judge.PASS: PASS, judge.FAIL: FAIL, judge.COULD_NOT_RUN: COULD_NOT_RUN}
    for point in verdict["points"]:
        print(f"{WORDS[statuses[point['outcome']]]}: {point['name']}. {point['reason']}")
    if verdict["state"] == judge.COULD_NOT_RUN:
        print(f"{WORDS[COULD_NOT_RUN]}: {verdict['reason']}")
        return COULD_NOT_RUN
    if verdict["state"] == "too-long":
        print(f"{WORDS[FAIL]}: {verdict['reason']}")
        return FAIL
    status = overall([statuses[point["outcome"]] for point in verdict["points"]])
    passed = sum(point["outcome"] == judge.PASS for point in verdict["points"])
    print(f"{WORDS[status]}: the run, {passed} of {len(verdict['points'])} points pass.")
    return status


def check(model: str = build.MODEL) -> int:
    """Say in one sentence per point whether a trial with this model can run on this machine."""
    print(compare_versions(build.versions(), limit.TRIAL), flush=True)
    statuses = []
    for test in tests_in(unittest.defaultTestLoader.loadTestsFromName("tests.test_limit")):
        test.model = model
        status, sentence = try_point(test)
        print(sentence, flush=True)
        statuses.append(status)
    status = overall(statuses)
    print(f"{WORDS[status]}: the write limit, {statuses.count(PASS)} of {len(statuses)} points pass.")
    return status


def check_reader() -> int:
    """Put each question to the real reader about texts with a known answer, and say one sentence for each."""
    statuses = []
    for question, right, text in reader.controls():
        about = f"{question}, where {right} is right"
        try:
            answer, because = reader.answered(question, text)
        except reader.NoAnswer as error:
            status, found = COULD_NOT_RUN, str(error)
        else:
            status, found = PASS if answer == right else FAIL, f"The reader answered {answer}: {because}"
        print(f"{WORDS[status]}: {about}. {found}", flush=True)
        statuses.append(status)
    status = overall(statuses)
    print(f"{WORDS[status]}: the reader, {statuses.count(PASS)} of {len(statuses)} controls pass.")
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
