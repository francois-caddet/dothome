"""The runs of a batch: in which order, one after the other, and what happens when one fails or all is stopped.

`order.json` is all that the batch remembers: a list of places, in the order of the plan. Each has its `request`, `arm`
and `round`, and in `runs` the folders that were made for it, in order. The `state` of a folder is null until something
is known. `judged` and `too-long` are final, and that run counts. After `could not run`, with its `reason`, and after
`interrupted`, the place gets another folder. A run is `interrupted` when the batch was stopped during it, and also when
a version, the startup text or a skill has changed since it began.

The file is replaced as a whole, a folder is noted before it is made, and a run counts only once its files are on the
disk. So whenever the batch stops, the same command finds out from the file and the folders what is left to do.
"""

import fcntl
import json
import os
import re
import shutil
import subprocess
import sys
import time
from collections.abc import Callable, Iterator
from contextlib import contextmanager
from pathlib import Path

from skilltrial import build, judge, limit, session
from skilltrial.judge import Answer

ROUNDS = 5
THINKING = "max"
FINAL = ("judged", "too-long")
INTERRUPTED = "interrupted"

HEAVY_JOB = limit.HOME / ".claude" / "skills" / "heavy-jobs" / "heavy-job"
# What its last line begins with, whatever came of the command, and its status when it did not start the command.
WRAPPER_DONE, WRAPPER_GAVE_UP = "heavy-job: done", 75
# After TERM, heavy-job gives the run 60 seconds, then kills it.
WRAPPER_SECONDS = 90
# From the beginning of a session. The driver itself ends one after 20 minutes, and needs a minute or two around them.
HANG_SECONDS = 1800
# Before the second judging, when the first found no reader: the network may come back.
READER_PAUSE = 300
# One run may fill some hundred megabytes, and the user's own programs need the disk too.
FREE_BYTES = 5 * 10**9

NAME = re.compile(r"[A-Za-z0-9_-]+")
# Other folders of TRIAL: two that the write limit uses, and the user's own sessions.
TAKEN = ("stand-in-home", "empty", "session")
# Linux keeps the path of a socket in 108 bytes, the last one a zero.
SOCKET_PATH = 107


class Stop(Exception):
    """The batch cannot go on. The message gives the reason in full sentences."""


def order(rounds: int = ROUNDS) -> list[dict]:
    """Return the places of a batch: in each round a pair of runs for each request, one for each arm.

    The arm that goes first changes from one pair to the next in a round, and for each request from round to round.
    """
    return [
        {"request": request, "arm": arm, "round": number + 1}
        for number in range(rounds)
        for pair, request in enumerate(build.REQUESTS)
        for arm in (("with", "without") if (number + pair) % 2 == 0 else ("without", "with"))
    ]


def pilot_order() -> list[dict]:
    """Return the places of a pilot. Its round is 0, and no report counts that round."""
    return [{"request": request, "arm": "with", "round": 0} for request in build.REQUESTS]


def folder_of(name: str) -> Path:
    """Return the folder of a batch, or raise Stop when the name cannot be one."""
    # systemd refuses a blank or a colon in the paths of a run.
    if not NAME.fullmatch(name):
        raise Stop(f"The name {name!r} cannot be used. Take letters, digits, hyphens and underscores only.")
    if name in TAKEN:
        raise Stop(f"The name {name} is taken by a folder that the trial itself uses. Take another name.")
    folder = limit.TRIAL / name
    if len(bytes(folder / "run-000" / "inside" / "d.sock")) > SOCKET_PATH:
        raise Stop(f"The name {name} is too long: a socket in the folder of a run could not be opened.")
    return folder


def run_all(
    name: str,
    plan: list[dict],
    *,
    model: str,
    base_url: str,
    startup: Path,
    holder: str,
    ask: Callable[[Path], Callable[[str, str], Answer]],
) -> int:
    """Do the runs of a plan that are left. Return 0 when all are finished, and 2 when the batch had to stop.

    `ask` takes the folder of a run, and returns what `judge_run` puts its questions to. `holder` names this batch to
    others who want the GPU.
    """
    try:
        folder = folder_of(name)
        if "HEAVY_JOB_HELD" in os.environ:
            raise Stop("Start this command without heavy-job. It takes the lock itself, for each run anew.")
        for file in (HEAVY_JOB, startup):
            if not file.is_file():
                raise Stop(f"The file {file} does not exist.")
        with claimed(folder):
            settings = {"model": model, "base_url": base_url, "thinking": THINKING, "startup": startup}
            Batch(folder, plan, settings, holder, ask).run()
    except Stop as reason:
        print(f"COULD NOT RUN: {reason}", flush=True)
        return 2
    return 0


@contextmanager
def claimed(folder: Path) -> Iterator[None]:
    """Make a folder if it is missing, and hold it for this process. The kernel lets go of it when the process ends."""
    folder.mkdir(parents=True, exist_ok=True)
    handle = os.open(folder, os.O_RDONLY)
    try:
        try:
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise Stop(f"A batch of the name {folder.name} runs already.") from None
        yield
    finally:
        os.close(handle)


def read_order(folder: Path) -> list[dict]:
    """Return the places of a batch, or raise Stop."""
    file = folder / "order.json"
    try:
        places = json.loads(file.read_text(encoding="utf-8"))
        if not isinstance(places, list):
            raise TypeError("it is not a list")
        for place in places:
            {place[key] for key in ("request", "arm", "round")}
            for run in place["runs"]:
                {run[key] for key in ("run", "state", "reason")}
    except FileNotFoundError:
        raise Stop(f"There is no batch in {folder}.") from None
    except (ValueError, LookupError, TypeError) as error:
        raise Stop(f"The file {file} cannot be understood: {error!r}.") from error
    return places


def counted(place: dict) -> str | None:
    """Return the folder's name of the run that counts for a place, if there is one."""
    return next((run["run"] for run in place["runs"] if run["state"] in FINAL), None)


def spoken(seconds: float) -> str:
    """Return a time in words, exact to the second, or to the minute from one hour on."""
    minutes, seconds = divmod(round(seconds), 60)
    hours, minutes = divmod(minutes, 60)
    parts = [(hours, "hour"), (minutes, "minute")] if hours else [(minutes, "minute"), (seconds, "second")]
    said = [f"{count} {unit}{'' if count == 1 else 's'}" for count, unit in parts if count]
    return " and ".join(said) or "0 seconds"


class Batch:
    def __init__(self, folder: Path, plan: list[dict], settings: dict, holder: str, ask: Callable):
        self.folder, self.settings, self.holder, self.ask = folder, settings, holder, ask
        if (folder / "order.json").exists():
            self.places = read_order(folder)
            if [{key: place[key] for key in place if key != "runs"} for place in self.places] != plan:
                raise Stop(f"The folder {folder} holds a batch of another plan. Take another name.")
            return
        # `commit` is written before the start. The other file is left when the batch is stopped before its first run.
        for file in sorted(folder.iterdir()):
            if file.name not in ("commit", "order.json.new"):
                raise Stop(f"The folder {folder} holds {file.name}, and no order.json. Take another name.")
        self.places = [place | {"runs": []} for place in plan]
        self.save()

    def save(self) -> None:
        new = self.folder / "order.json.new"
        with open(new, "w", encoding="utf-8") as file:
            file.write(json.dumps(self.places, indent=2) + "\n")
            file.flush()
            os.fsync(file.fileno())
        os.replace(new, self.folder / "order.json")
        handle = os.open(self.folder, os.O_RDONLY)
        try:
            os.fsync(handle)
        finally:
            os.close(handle)

    def run(self) -> None:
        total = len(self.places)
        finished = sum(counted(place) is not None for place in self.places)
        print(f"The batch {self.folder.name}: {finished} of the {total} runs are finished.", flush=True)
        for number, place in enumerate(self.places, 1):
            while counted(place) is None:
                self.bring_on(place, f"run {number} of {total}")
        print(f"All {total} runs of the batch {self.folder.name} are finished.", flush=True)

    def bring_on(self, place: dict, which: str) -> None:
        """Settle the run that an earlier batch has left, or else make one more run and settle it."""
        left = place["runs"][-1] if place["runs"] and place["runs"][-1]["state"] is None else None
        if left:
            entry, run = left, self.folder / left["run"]
            stop_unit(run)
            state, reason = self.settle_left(run)
        else:
            entry, run = self.make(place)
            state, reason = self.settle(run, self.drive(run, which))
        # A run must not count when a power cut can still take its files away.
        os.sync()
        entry |= {"state": state, "reason": reason}
        self.save()

        about = f"{which[0].upper()}{which[1:]}, {place['request']}, in {run.name}"
        if state in FINAL:
            end = read_end(run)
            took = spoken(end["ended"] - end["started"])
            print(f"{about}: {state}. The session took {took}.", flush=True)
            return
        print(f"{about}: {state}. {reason}", flush=True)
        failed = [run for run in place["runs"] if run["state"] == judge.COULD_NOT_RUN]
        # Each start after such a stop gives the place one more run and one more repeat.
        if state == judge.COULD_NOT_RUN and len(failed) % 2 == 0:
            both = " and ".join(run["run"] for run in failed[-2:])
            raise Stop(
                f"The batch stops at {which}, {place['request']}. It could not be judged, nor could its repeat: "
                f"{both} in {self.folder}. The last reason: {reason} Started again, the batch tries this run anew."
            )

    def make(self, place: dict) -> tuple[dict, Path]:
        """Note a new run for a place, build its folder, and see that the conditions are those of the first run."""
        if (free := shutil.disk_usage(self.folder).free) < FREE_BYTES:
            raise Stop(
                f"Only {free / 10**9:.1f} GB are free on the disk of {self.folder}, and a run needs up to "
                f"{FREE_BYTES / 10**9:.0f}. Make room, and start the same command again."
            )
        number = 1 + sum(len(each["runs"]) for each in self.places)
        entry = {"run": f"run-{number:03d}", "state": None, "reason": None}
        place["runs"].append(entry)
        self.save()
        run = self.folder / entry["run"]
        facts = build.make_run(run, place["request"], place["arm"], **self.settings)
        if changes := self.changes(facts):
            raise Stop(
                f"The conditions are no longer those of the first run: {'; '.join(changes)}. The runs would not be "
                f"alike. Go back to what it was, or begin a new batch under another name. No session has begun in "
                f"{run.name}."
            )
        return entry, run

    def changes(self, facts: dict) -> list[str]:
        """Say how a new run differs from the first one of the batch that has the same thing to compare."""
        known = {}
        names = sorted(run["run"] for place in self.places for run in place["runs"])
        for name in names:
            earlier = conditions(read_json(self.folder / name / "outside" / "facts.json") or {})
            known = {what: (value, name) for what, value in earlier.items()} | known
        return [
            f"{difference(what, old, new)}, compared with {name}"
            for what, new in conditions(facts).items()
            for old, name in [known[what]]
            if new != old
        ]

    def changes_since(self, run: Path) -> list[str]:
        """Say what is no longer as the facts of a run have it, as far as this run had it at all."""
        now = conditions(build.installed(self.settings["startup"]))
        facts = conditions(read_json(run / "outside" / "facts.json") or {})
        return [difference(what, old, now[what]) for what, old in facts.items() if what in now and now[what] != old]

    def drive(self, run: Path, which: str) -> str:
        """Drive the session of a run under the GPU lock. Return what to say if it has left no `end.json`."""
        log = run / "outside" / "job.log"
        what = ["--what", f"prime-agent skills trial, {which}", "--eta", "20", "--uses", "gpu"]
        command = [str(HEAVY_JOB), "run", "--session", self.holder, *what, "--"]
        command += [sys.executable, str(build.EXP / "trial.py"), "one", str(run)]
        reason = None
        with open(log, "wb") as output:
            job = subprocess.Popen(limit.tied(command), stdin=subprocess.DEVNULL, stdout=output, stderr=output)
        try:
            reason = wait_for(job, run, log)
        finally:
            end_job(job)
            stop_unit(run)
        said = read_log(log).splitlines()
        if job.returncode == WRAPPER_GAVE_UP and not any(line.startswith(WRAPPER_DONE) for line in said):
            raise Stop(
                f"The GPU lock was not given for {which}. No session has begun, and nothing counts against the run. "
                f"The wrapper said: {last_words(said)}"
            )
        return reason or f"The session has left no end.json. Its last words: {last_words(said)}"

    def settle_left(self, run: Path) -> tuple[str, str | None]:
        """Settle a run that an earlier batch has left. The interruption itself can have broken its session."""
        end = read_end(run)
        if end is None or end["state"] == "broken":
            return INTERRUPTED, "The batch was stopped during this run."
        return self.settle(run, "")

    def settle(self, run: Path, without_end: str) -> tuple[str, str | None]:
        """Judge a run whose session is over. Return its state and the reason for it."""
        # First of all: a change can have broken the session too, for example when the server was started again.
        if changes := self.changes_since(run):
            return INTERRUPTED, f"Something has changed since this run began: {'; '.join(changes)}."
        if read_end(run) is None:
            return judge.COULD_NOT_RUN, without_end
        verdict = judge.judge_run(run, self.ask(run))
        if problem := reader_problem(run):
            again = f"The batch asks again in {spoken(READER_PAUSE)}."
            print(f"The reader gave no answer about {run.name}: {problem} {again}", flush=True)
            time.sleep(READER_PAUSE)
            verdict = judge.judge_run(run, self.ask(run))
        if problem := reader_problem(run):
            raise Stop(
                f"The reader gave no answer about {run.name}, twice: {problem} The session is kept. Started again, the "
                f"batch judges it once more and goes on."
            )
        return verdict["state"], verdict["reason"]


def conditions(facts: dict) -> dict[str, str]:
    """Return what must be the same in all runs of a batch. An arm without the added text has nothing to say on it."""
    found = {"the model": facts.get("model"), "the thinking level": facts.get("thinking")}
    found |= {f"the version of {program}": version for program, version in (facts.get("versions") or {}).items()}
    found |= {"the startup text": facts.get("startup_sha256")}
    found |= {f"the text of the skill {skill}": sha256 for skill, sha256 in (facts.get("skills_sha256") or {}).items()}
    return {what: value for what, value in found.items() if value is not None}


def difference(what: str, old: str, new: str) -> str:
    # A text is known by its hash, which says nothing to the ear.
    return f"{what} has changed" if "text" in what else f"{what} was {old}, is now {new}"


def wait_for(job: subprocess.Popen, run: Path, log: Path) -> str | None:
    """Wait for the end of a run. Return a reason when it had to be given up.

    The wait for the lock has no limit. The session has one, and it begins when the driver opens its first file.
    """
    began, told = None, False
    while True:
        try:
            job.wait(1)
            return None
        except subprocess.TimeoutExpired:
            pass
        if began is None:
            if (run / "outside" / "frames.jsonl").exists():
                began = time.monotonic()
            elif not told and (holder := re.search(r"gpu: HELD by (session .*?), wrapper", read_log(log))):
                print(f"The GPU lock is held by {holder.group(1)}. This run waits for it.", flush=True)
                told = True
        elif time.monotonic() - began > HANG_SECONDS:
            return f"The run did not end within {spoken(HANG_SECONDS)}, and was stopped."


def end_job(job: subprocess.Popen) -> None:
    """End the wrapper, if it still runs, and with it the driver, which stops its unit."""
    if job.poll() is None:
        job.terminate()
        try:
            job.wait(WRAPPER_SECONDS)
        except subprocess.TimeoutExpired:
            job.kill()
            job.wait()


def stop_unit(run: Path) -> None:
    unit = session.unit_of(run)
    if not limit.stop(unit):
        raise Stop(f"The unit {unit} still runs, though it was stopped. It belongs to {run}.")


def read_end(run: Path) -> dict | None:
    """Return how a session ended, or None when the driver could not write it."""
    return read_json(run / "outside" / "end.json")


def read_json(file: Path) -> dict | None:
    try:
        return json.loads(file.read_text(encoding="utf-8"))
    except (FileNotFoundError, ValueError):
        return None


def reader_problem(run: Path) -> str | None:
    """Return what went wrong when the reader was last asked about a run and gave no answer. `unsure` is an answer."""
    for file in sorted((run / "outside" / "reader").glob("*.json")):
        if problem := json.loads(file.read_text(encoding="utf-8"))["calls"][-1]["problem"]:
            return problem
    return None


def read_log(log: Path) -> str:
    return log.read_text(encoding="utf-8", errors="replace")


def last_words(lines: list[str]) -> str:
    said = [line for line in lines if line.strip() and not line.startswith(WRAPPER_DONE)]
    return judge.sentence(said[-1]) if said else "nothing."
