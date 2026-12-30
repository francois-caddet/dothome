"""One session of prime-agent: started in a run's folder under the limit, driven over its daemon's socket, and stopped.

The protocol is in prime-agent's docs/frontend-contract.md: one JSON object per line in each direction.
"""

import hashlib
import json
import re
import socket
import subprocess
import time
from collections import deque
from datetime import UTC, datetime
from pathlib import Path
from typing import BinaryIO

from skilltrial import build, copies, limit

PROTOCOL = {"name": "prime-agent.daemon", "version": 7}

# For all the messages of a run together, from the moment the first one is sent.
LIMIT_SECONDS = 1200
# For prime-agent to start, make the session and list its skills.
READY_SECONDS = 60
# For the last commands, before the unit is stopped.
CLOSE_SECONDS = 15
# Between two questions about the commands that still run.
POLL_SECONDS = 2

# prime-agent adds one of these lines to the result of a cell after which it ends the turn: crates/pa-core/src/tools/
# ipython.rs. The flag `terminate` that goes with it is neither sent nor recorded.
ENDED_BY_CALL = "turn ended"
ENDED_FOR_POLLING = "[harness notice] Ended turn automatically after "

# What prime-agent says when the model's last message has no text that can be seen, after it has asked three times more:
# crates/pa-core/src/session_engine/provider_retry.rs. All its other errors are taken for faults of the machinery.
SILENT = "The model ended its reply with no visible answer"

# A line of the daemon's log: crates/pa-daemon/src/supervisor/supervision.rs.
LOST_WORKER = re.compile(rb"^\[([0-9:.T-]{23})Z\] session worker \S+ exited unexpectedly", re.MULTILINE)


class Broken(Exception):
    """This session says nothing about the model. The message gives the reason."""


class Refused(Broken):
    def __init__(self, command: str, error: str):
        super().__init__(f"prime-agent refused {command}: {error}")
        self.error = error


class TimeUp(Exception):
    """There was no answer in time. The message says what was waited for."""


def unit_of(run: Path) -> str:
    """Return the name of a run's unit. It depends only on the run's folder, so it can be stopped by another process."""
    return f"prime-agent-trial-run-{hashlib.sha256(bytes(run.resolve())).hexdigest()[:16]}"


def drive(run: Path, messages: list[str], limit_s: float = LIMIT_SECONDS) -> dict:
    """Send the user's messages to a new session in a run's folder, one per turn. Return what `end.json` holds.

    The unit is stopped before this returns or raises. An error that is not foreseen, and a signal, leave no `end.json`.
    """
    outside = run / "outside"
    state, reason = "done", None
    # "x": a folder is used once.
    with open(outside / "frames.jsonl", "xb", buffering=0) as frames:
        session = Session(run, frames)
        try:
            try:
                session.open()
                session.converse(messages, limit_s)
            except TimeUp:
                turn = f"turn {len(session.turns) + 1} of {len(messages)}"
                state, reason = "too-long", f"not finished after {limit_s:g} seconds, in {turn}"
                if session.failing:
                    state, reason = "broken", f"{reason}, while the server was failing: {session.failing}"
            except Broken as error:
                state, reason = "broken", str(error)
            # Before the last commands: their answers are frames too, and `abort` can look like an error.
            ended, last_frame, retries = time.time(), session.last_frame, dict(session.retries)
            try:
                session.close()
            except (Broken, TimeUp) as error:
                if state == "done":
                    state, reason = "broken", str(error)
        finally:
            stopped = limit.stop(session.unit)
            session.let_go()

    # Only now is the session's file complete: prime-agent writes a last line when it stops.
    record = session.record()
    if state == "done" and record is None:
        state, reason = "broken", "the session's file cannot be read"
    try:
        if lost_worker(run, ended):
            lost = "prime-agent lost the session's worker, and with it all that ran"
            state, reason = "broken", f"{reason}; {lost}" if reason else lost
    except OSError as error:
        if state != "broken":
            state, reason = "broken", f"the log of prime-agent cannot be read: {copies.reason_of(error)}"
    if state == "broken" and (result := result_of_unit(outside / "unit.log")):
        reason = f"{reason}; the unit ended with the result {result}"
    if not stopped:
        state, reason = "broken", f"the unit could not be stopped; before that: {reason or state}"
    end = {
        "state": state,
        "reason": reason,
        "unit": session.unit,
        "limit_s": limit_s,
        "started": session.started,
        "ended": ended,
        "last_frame": last_frame,
        "turns": session.turns,
        "retries": retries,
        "tokens": session.tokens,
        "session": record,
    }
    build.write_json(outside / "end.json", end)
    return end


def ending_of(answer: dict | None, results: list[str]) -> str:
    """Return how a turn ended, from the model's last message and the results of the cells in it.

    `answer`: with a text that can be seen. `silent`: with none. `cut`: at the limit of length. `call`: the model called
    `rlm.end_turn()`. `polling`: prime-agent ended the turn, because the model asked again and again whether something
    had ended. Raise Broken for an end that is neither the model's doing nor prime-agent's.
    """
    if answer is None:
        raise Broken("the model gave no answer")
    if answer["stopReason"] == "stop":
        visible = any(part["type"] == "text" and part["text"].strip() for part in answer["content"])
        return "answer" if visible else "silent"
    if answer["stopReason"] == "length":
        return "cut"
    if answer["stopReason"] == "toolUse":
        for result in results:
            last_line = result.rpartition("\n")[2]
            if last_line == ENDED_BY_CALL:
                return "call"
            if last_line.startswith(ENDED_FOR_POLLING):
                return "polling"
    raise Broken(f"the last answer ended with {answer['stopReason']}, and not on purpose")


def lost_worker(run: Path, before: float) -> bool:
    """Say whether the daemon noted, before a moment, that the session's worker had ended by itself.

    It then starts a new one, and says so nowhere else. Later notes do not count: the end of the unit ends the worker
    too. Raise OSError when the log cannot be read, or is not whole.
    """
    folder = ("cfg", "logs")
    names = [name for name in copies.names_in(run / "inside", *folder) if re.fullmatch(r"d\.sock\.\w+\.log", name)]
    if not names:
        raise FileNotFoundError("there is no log")
    # Compared as texts, so that a time that does not exist does no harm: the model could write in this file.
    latest = datetime.fromtimestamp(before, UTC).strftime("%Y-%m-%dT%H:%M:%S.%f")[:23].encode()
    logs = [copies.read_file(run / "inside", *folder, name, limit=copies.MAX_FILE) for name in names]
    # The daemon makes a new file when the old one is gone.
    if not all(log.startswith(b"supervisor started ") for log in logs):
        raise OSError("its beginning is missing")
    return any(when <= latest for log in logs for when in LOST_WORKER.findall(log))


def result_of_unit(log: Path) -> str | None:
    """Return systemd's word for how a unit ended, such as `oom-kill`, or None when it says nothing unusual."""
    if not log.exists():
        return None
    results = re.findall(r"^\s*Finished with result: (\S+)$", log.read_text(errors="replace"), re.MULTILINE)
    return results[-1] if results and results[-1] != "success" else None


class Session:
    def __init__(self, run: Path, frames: BinaryIO):
        self.run = run
        self.unit = unit_of(run)
        self.facts = json.loads((run / "outside" / "facts.json").read_text(encoding="utf-8"))
        self.frames = frames
        self.process: subprocess.Popen | None = None
        self.socket: socket.socket | None = None
        self.lines: deque[bytes] = deque()
        self.partial = b""
        self.asked = 0
        self.id: str | None = None
        self.file: str | None = None
        self.last_answer: dict | None = None
        self.last_results: list[str] = []
        self.last_frame: float | None = None
        # The server's last error, until the model writes again.
        self.failing: str | None = None
        self.retries = {"errors": 0, "silent": 0}
        self.turn = 0
        self.copied = 0
        self.started: float | None = None
        self.turns: list[dict] = []
        self.tokens: dict | None = None

    def open(self) -> None:
        """Start prime-agent and make a session that has the skills of its arm, and no others of the trial."""
        until = time.monotonic() + READY_SECONDS
        command = ["prime-agent", "--mode", "daemon", "--daemon-socket", f"{limit.INSIDE}/d.sock"]
        try:
            self.process = limit.start(self.run, self.unit, command)
        except RuntimeError as error:
            raise Broken(str(error)) from error
        try:
            self.connect(until)
            config = {
                "cwd": f"{limit.INSIDE}/repo",
                "sessionDir": f"{limit.INSIDE}/sessions",
                "provider": "gufo",
                "model": self.facts["model"],
                "thinking": self.facts["thinking"],
            }
            made = self.ask("create", until, lifecycle="resident", telemetryDisabled=True, config=config)
            self.id = made["activeSessionId"]
            self.file = Path(made["sessionFile"]).name
            self.ask("attach", until)
            self.wait_for_skills(until)
        except TimeUp as error:
            raise Broken(f"prime-agent was not ready after {READY_SECONDS} seconds: {error}") from error
        self.copy("start")

    def connect(self, until: float) -> None:
        connection = socket.socket(socket.AF_UNIX)
        while True:
            try:
                connection.connect(str(self.run / "inside" / "d.sock"))
                break
            except (FileNotFoundError, ConnectionRefusedError) as error:
                if time.monotonic() > until:
                    connection.close()
                    raise TimeUp("nothing answers on d.sock") from error
                time.sleep(0.05)
            except OSError as error:
                connection.close()
                raise Broken(f"no connection to d.sock: {error}") from error
        self.socket = connection

    def wait_for_skills(self, until: float) -> None:
        """Wait until prime-agent lists its skills. Right after `create` the list can still be empty."""
        ours = set(build.SKILL_OF.values())
        expected = ours if self.facts["arm"] == "with" else set()
        missing = "its built-in skills"
        try:
            while True:
                skills = self.ask("get_resource_snapshot", until)["skills"]
                if any(skill["sourceInfo"]["source"] == "builtin" for skill in skills):
                    listed = ours & {skill["name"] for skill in skills}
                    if more := ", ".join(sorted(listed - expected)):
                        raise Broken(f"the arm {self.facts['arm']} has the skill {more}")
                    if listed == expected:
                        return
                    missing = ", ".join(sorted(expected - listed))
                self.pause(0.1, until)
        except TimeUp as error:
            raise TimeUp(f"it does not list {missing}") from error

    def converse(self, messages: list[str], limit_s: float) -> None:
        self.started = time.time()
        until = time.monotonic() + limit_s
        for message in messages:
            self.turn += 1
            self.last_answer = None
            sent = time.time()
            try:
                self.ask("prompt_and_wait", until, message=message)
            except Refused as error:
                if error.error != SILENT:
                    raise
            self.wait_for_quiet(until)
            ending = ending_of(self.last_answer, self.last_results)
            entries = self.count_entries()
            self.turns.append({"sent": sent, "ended": time.time(), "ending": ending, "entries": entries})
            self.copy("turn")

    def wait_for_quiet(self, until: float) -> None:
        """Wait until no command runs any more and the model has answered to the end of each.

        `prompt_and_wait` returns while a command still runs. Its end wakes the model for one more answer, up to 30
        seconds later. Two quiet answers in a row are needed: a command can end, and wake the model, while prime-agent
        makes the first.
        """
        quiet = 0
        while True:
            status = self.ask("wait_for_headless_completion", until, waitForRlmQuiescence=True)
            if status.get("lastTurnError") not in (None, SILENT):
                raise Broken(f"a turn ended with an error: {status['lastTurnError']}")
            quiet = 0 if status["outstandingBackgroundJobs"] or self.command_runs(until) else quiet + 1
            if quiet == 2:
                return
            self.pause(POLL_SECONDS, until)

    def command_runs(self, until: float) -> bool:
        try:
            activities = self.ask("list_kernel_bash", until)["activities"]
        except Refused as error:
            # No cell has run yet, or one has ended the kernel.
            if error.error == "Kernel is not running":
                return False
            raise
        return any(activity["status"] == "running" for activity in activities)

    def count_entries(self) -> int:
        try:
            return self.read_record().count(b"\n")
        except OSError as error:
            raise Broken(f"the session's file cannot be read: {error}") from error

    def close(self) -> None:
        """Ask for the tokens, then end the session."""
        if self.id is None:
            return
        until = time.monotonic() + CLOSE_SECONDS
        self.tokens = self.ask("get_session_stats", until)["tokens"]
        self.ask("abort", until)
        self.ask("kill", until)

    def let_go(self) -> None:
        """Close what leads to the unit, and wait until systemd-run has written its last words to the unit's log."""
        if self.socket:
            self.socket.close()
        if self.process:
            self.process.stdin.close()
            try:
                self.process.wait(10)
            except subprocess.TimeoutExpired:
                # The unit has not ended. `drive` says so.
                pass

    def record(self) -> dict | None:
        """Return the name, the number of lines and the hash of the session's file, or None when it cannot be read."""
        try:
            content = self.read_record()
        except OSError:
            return None
        return {
            "file": f"sessions/{self.file}",
            "lines": content.count(b"\n"),
            "sha256": hashlib.sha256(content).hexdigest(),
        }

    def read_record(self) -> bytes:
        if self.file is None:
            raise OSError("no session was made")
        return copies.read_file(self.run / "inside", "sessions", self.file)

    def ask(self, command: str, until: float, **fields) -> dict:
        """Send a command and return its answer's data. Everything that arrives before the answer is taken in too."""
        self.asked += 1
        name = f"c{self.asked}"
        if self.id:
            fields["activeSessionId"] = self.id
        frame = {"type": "command", "id": name, "protocol": PROTOCOL, "command": {"type": command, **fields}}
        try:
            self.socket.settimeout(max(until - time.monotonic(), 0.1))
            self.socket.sendall(json.dumps(frame).encode() + b"\n")
        except OSError as error:
            raise Broken(f"{command} could not be sent: {error}") from error
        while True:
            answer = self.receive(until)
            if answer is None:
                raise TimeUp(f"no answer to {command}")
            if answer["type"] == "response" and answer.get("id") == name:
                if not answer["success"]:
                    raise Refused(command, answer.get("error"))
                return answer.get("data") or {}

    def pause(self, seconds: float, until: float) -> None:
        """Take in what arrives for a time."""
        end = min(time.monotonic() + seconds, until)
        while self.receive(end) is not None:
            pass
        if time.monotonic() >= until:
            raise TimeUp("the time was up")

    def receive(self, until: float) -> dict | None:
        """Take in the next frame and return it, or None when the time is up."""
        while not self.lines:
            left = until - time.monotonic()
            if left <= 0:
                return None
            try:
                self.socket.settimeout(left)
                received = self.socket.recv(1 << 20)
            except TimeoutError:
                return None
            except OSError as error:
                raise Broken(f"the connection to prime-agent failed: {error}") from error
            if not received:
                raise Broken("prime-agent closed the connection")
            *lines, self.partial = (self.partial + received).split(b"\n")
            self.lines.extend(lines)

        line = self.lines.popleft()
        self.last_frame = time.time()
        self.frames.write(b'{"time": %.6f, "frame": %s}\n' % (self.last_frame, line))
        frame = json.loads(line)
        if frame["type"] == "session_event" and frame["activeSessionId"] == self.id:
            event = frame["event"]
            if event["type"] == "tool_execution_end":
                self.last_results += [part["text"] for part in event["result"]["content"][:1] if part["type"] == "text"]
                self.copy("cell", event["toolCallId"])
            elif event["type"] == "message_end" and event["message"]["role"] == "assistant":
                self.last_answer, self.last_results = event["message"], []
                failed = event["message"]["stopReason"] == "error"
                self.failing = event["message"].get("errorMessage") or "an error without words" if failed else None
            elif event["type"] == "message_update":
                self.failing = None
            elif event["type"] == "auto_retry_start":
                silent = event["errorMessage"] == SILENT
                self.retries["silent" if silent else "errors"] += 1
                if not silent:
                    self.failing = event["errorMessage"]
        return frame

    def copy(self, kind: str, tool_call: str | None = None) -> None:
        """Copy the repository as it is now to a new folder of `outside/copies`, with a `copy.json` about the copy."""
        name = {"start": "start", "turn": f"turn-{self.turn}"}.get(kind) or f"cell-{tool_call}"
        # The model's server chooses the name of a call.
        name = re.sub(r"[^A-Za-z0-9_-]", "_", name)[:100]
        folder = self.run / "outside" / "copies" / f"{self.copied:03d}-{name}"
        self.copied += 1
        repository = self.run / "inside" / "repo"
        about = {"kind": kind, "turn": self.turn, "toolCallId": tool_call, "time": time.time(), "head": None}
        left_out = copies.copy_tree(repository, folder / "repo")
        try:
            about["head"] = copies.head(repository)
        except OSError as error:
            left_out.append({"path": ".git/HEAD", "reason": copies.reason_of(error)})
        build.write_json(folder / "copy.json", {**about, "left_out": left_out})
