"""The user's own session, in a pseudo-terminal. A stand-in server answers, never the model."""

import contextlib
import fcntl
import io
import os
import pty
import re
import select
import signal
import struct
import subprocess
import sys
import termios
import time
from pathlib import Path

import trial
from skilltrial import build, limit, session
from tests.fake_server import Cell, serve
from tests.new_run import RunTestCase, processes_of

# What the command `session` does, in another folder and with another server. Its arguments are these two.
OWN_SESSION = """
import sys
from pathlib import Path
import trial
from skilltrial import build
build.BASE_URL = sys.argv[2]
sys.exit(trial.until_stopped(lambda: trial.own_session(Path(sys.argv[1]))))
"""
# Another command in place of prime-agent, by a program that neither ends nor stops anything when the window is closed.
# Its arguments: the folder of the run, the unit, and the command.
OTHER_COMMAND = """
import signal
import sys
from pathlib import Path
from skilltrial import limit
signal.signal(signal.SIGHUP, lambda *_: None)
sys.exit(limit.in_terminal(Path(sys.argv[1]), sys.argv[2], sys.argv[3:]).wait())
"""
# Two processes that go on without the command that started them. Each leaves a file when it ends. They need a session
# of their own: prime-agent kills what is left in that of the command.
LEAVES_BEHIND = """
for name in ("one", "two"):
    await bash(f"(setsid sh -c 'sleep 0.3; echo ended > /tmp/left-{name}' &)")
import asyncio
await asyncio.sleep(1)
"""
# git starts its own housekeeping after a commit, and does not wait for it.
COMMITS = """
result = await bash("git commit --allow-empty --message='docs: keep the design'")
print(result.output)
import asyncio
await asyncio.sleep(1)
"""
# What starts the program in a terminal, and is still there when it has ended, as the user's shell.
SHELL = '"$@"; echo "ended: $?, back in the shell"; exec sleep 600'
FOR_THE_TERMINAL = re.compile(r"\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1b\[[0-?]*[ -/]*[@-~]|\x1b.")
TITLE = re.compile(rb"\x1b\][012];")


class Terminal:
    """A program started from a shell in a pseudo-terminal, as in a terminal window."""

    def __init__(self, command: list[str]):
        self.master, slave = pty.openpty()
        self.resize(50, 160)
        self.before = termios.tcgetattr(slave)
        # With setsid, the shell is the first of the terminal's session: it gets HUP when the window is closed. Tests
        # started with nohup would hand down that HUP is ignored.
        whole = ["setsid", "--ctty", "env", "--default-signal=HUP", "sh", "-c", SHELL, "sh", *command]
        environment = os.environ | {"TERM": "xterm-256color"}
        self.shell = subprocess.Popen(whole, cwd=build.EXP, stdin=slave, stdout=slave, stderr=slave, env=environment)
        os.close(slave)
        self.shown = b""

    def resize(self, lines: int, columns: int) -> None:
        fcntl.ioctl(self.master, termios.TIOCSWINSZ, struct.pack("HHHH", lines, columns, 0, 0))

    def read(self, seconds: float) -> None:
        if select.select([self.master], [], [], seconds)[0]:
            try:
                self.shown += os.read(self.master, 1 << 16)
            except OSError:
                # Nobody has the other end open any more.
                time.sleep(seconds)

    def read_all(self) -> None:
        """Read until nothing more is drawn."""
        before = -1
        while len(self.shown) != before:
            before = len(self.shown)
            self.read(0.5)

    def program(self) -> int:
        """Return the PID of the program."""
        [program] = Path(f"/proc/{self.shell.pid}/task/{self.shell.pid}/children").read_text().split()
        return int(program)

    def text(self) -> str:
        return FOR_THE_TERMINAL.sub("", self.shown.decode(errors="replace"))

    def wait_for(self, words: str, seconds: float = 30) -> None:
        end = time.monotonic() + seconds
        while words not in self.text():
            ended = "ended: " in self.text()
            self.read(0.1)
            if (ended or time.monotonic() > end) and words not in self.text():
                raise AssertionError(f"{words!r} does not appear in {self.text()[-2000:]!r}")

    def type(self, keys: str) -> None:
        self.shown = b""
        for key in keys:
            os.write(self.master, key.encode())
            self.read(0.05)

    def end(self) -> tuple[str, int]:
        """Wait until the program has ended. Return its last words and its status, as the shell knows it."""
        self.wait_for(", back in the shell")
        words, _, status = self.text().rpartition("ended: ")
        return words.rstrip(), int(status.partition(",")[0])


class TerminalTestCase(RunTestCase):
    def open_terminal(self, program: str, *arguments: str) -> Terminal:
        terminal = Terminal([sys.executable, "-c", program, *arguments])
        self.addCleanup(terminal.shell.wait)
        self.addCleanup(terminal.shell.kill)
        return terminal

    def assert_nothing_left(self, run: Path) -> None:
        end = time.monotonic() + 15
        while processes_of(session.unit_of(run)):
            self.assertLess(time.monotonic(), end, "the unit goes on")
            time.sleep(0.1)


class InTerminalTest(TerminalTestCase):
    """What `limit.in_terminal` promises, without prime-agent and without the stop that `own_session` adds."""

    def begin(self, name: str, *command: str) -> tuple[Terminal, Path]:
        run = self.make_run(name)
        self.addCleanup(limit.stop, session.unit_of(run))
        return self.open_terminal(OTHER_COMMAND, str(run), session.unit_of(run), *command), run

    def test_the_status_arrives_and_the_unit_ends_with_the_command(self):
        for status in (0, 7):
            with self.subTest(status=status):
                terminal, run = self.begin(f"run-{status}", "sh", "-c", f"sleep 60 & echo ready; exit {status}")
                self.assertEqual(terminal.end(), ("ready", status))
                self.assert_nothing_left(run)

    def test_the_command_has_the_terminal_from_the_beginning(self):
        # A shell and prime-agent would also get it by opening it. This command does not open it.
        terminal, _ = self.begin("run-001", "ps", "-C", "ps", "-o", "tty=")
        words, status = terminal.end()
        self.assertRegex(words, r"^pts/\d+$")
        self.assertEqual(status, 0)

    def test_the_command_has_the_environment_of_a_run(self):
        """The shell before it would add variables of its own, such as SHLVL."""
        terminal, _ = self.begin("run-001", "env")
        words, _ = terminal.end()
        expected = limit.ENVIRONMENT | {"TERM": "xterm-256color"}
        self.assertEqual(sorted(words.split()), sorted(f"{name}={value}" for name, value in expected.items()))

    def test_the_command_is_told_that_the_window_closes(self):
        # One command does something about it. The other only ends, which a unit's first process would not do.
        for name, script in (
            ("acts", "trap 'echo told > /tmp/told; exit' HUP; echo ready; while :; do sleep 0.1; done"),
            ("ends", "echo ready; exec sleep 60"),
        ):
            with self.subTest(name=name):
                terminal, run = self.begin(name, "sh", "-c", script)
                terminal.wait_for("ready")
                os.close(terminal.master)
                self.assert_nothing_left(run)
                self.assertEqual((run / "inside" / "tmp" / "told").exists(), name == "acts")


class OwnSessionTest(TerminalTestCase):
    def begin(self, *script: str) -> tuple[Terminal, Path]:
        """Begin a session in which the server gives these answers."""
        before = set(self.folder.glob("run-*"))
        base_url, self.requests = serve(list(script))
        terminal = self.open_terminal(OWN_SESSION, str(self.folder), base_url)
        terminal.wait_for("0 shells")
        [run] = set(self.folder.glob("run-*")) - before
        self.addCleanup(limit.stop, session.unit_of(run))
        self.assertNotEqual(processes_of(session.unit_of(run)), set())
        return terminal, run

    def test_it_goes_on_when_left_over_processes_end(self):
        for name, code in (("two processes", LEAVES_BEHIND), ("a commit", COMMITS)):
            with self.subTest(name=name):
                terminal, run = self.begin(Cell(code), "The design is kept.", "Here is the next part.")
                terminal.type("yes\r")
                terminal.wait_for("The design is kept.")
                if code == LEAVES_BEHIND:
                    left = {file.name for file in (run / "inside" / "tmp").glob("left-*")}
                    self.assertEqual(left, {"left-one", "left-two"})
                else:
                    subject = build.git(run / "inside" / "repo", "log", "-1", "--format=%s")
                    self.assertEqual(subject, "docs: keep the design\n")
                terminal.type("go on\r")
                terminal.wait_for("Here is the next part.")
                self.assertEqual(len(self.requests), 3)
                terminal.type("/quit\r")
                words, status = terminal.end()
                self.assertEqual(status, 0, words)
                self.assert_nothing_left(run)

    def test_show_writes_it_as_text(self):
        terminal, run = self.begin("The design is kept.")
        terminal.type("yes\r")
        terminal.wait_for("The design is kept.")
        terminal.type("/quit\r")
        words, status = terminal.end()
        self.assertEqual(status, 0, words)
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            self.assertEqual(trial.main(["show", str(run)]), 0, output.getvalue())
        self.assertRegex(output.getvalue(), r"\AEntry 1\. The session begins\.\n")
        self.assertRegex(output.getvalue(), r"(?m)^Entry \d+\. The user says: yes$")
        self.assertRegex(output.getvalue(), r"(?m)^Entry \d+\. .*The model says: The design is kept\.$")

    def test_it_lists_the_skills_and_ends_on_request(self):
        terminal, run = self.begin()
        self.assertIn("To leave, type /quit and press Enter", terminal.text())
        self.assertIn("work/repo", terminal.text())
        terminal.wait_for(f"{build.MODEL}:max")
        # Neither systemd-run nor this program draws anything or names the window.
        self.assertIsNone(TITLE.search(terminal.shown.partition(b"\x1b[?1049h")[0]))
        for skill in build.SKILL_OF.values():
            terminal.type(f"/skill:{skill[:6]}")
            terminal.wait_for(f"skill:{skill}")
            terminal.type("\x15")
        # Else a screen reader hears lines that are cut in the wrong places.
        terminal.read_all()
        terminal.shown = b""
        terminal.resize(40, 100)
        terminal.wait_for("\N{BOX DRAWINGS LIGHT HORIZONTAL}" * 100)
        self.assertNotIn("\N{BOX DRAWINGS LIGHT HORIZONTAL}" * 101, terminal.text())
        terminal.type("/quit\r")
        words, status = terminal.end()
        self.assertEqual(status, 0)
        self.assertTrue(words.endswith(f"pass: the session has ended. Its files are in {run}."), words)
        self.assert_nothing_left(run)
        self.assertEqual(termios.tcgetattr(terminal.master)[:4], terminal.before[:4])

    def test_it_ends_with_the_terminal_or_the_program(self):
        for how in ("the window is closed", "TERM", "KILL"):
            with self.subTest(how=how):
                terminal, run = self.begin()
                if how == "the window is closed":
                    os.close(terminal.master)
                    self.assert_nothing_left(run)
                    continue
                os.kill(terminal.program(), signal.Signals[f"SIG{how}"])
                words, status = terminal.end()
                self.assertEqual(status, 2 if how == "TERM" else 128 + signal.SIGKILL)
                if how == "TERM":
                    self.assertTrue(words.endswith("COULD NOT RUN: stopped by SIGTERM."), words)
                self.assert_nothing_left(run)
                # The user can go on in the same terminal.
                self.assertEqual(termios.tcgetattr(terminal.master)[:4], terminal.before[:4])

    def test_it_needs_a_terminal(self):
        command = [sys.executable, "trial.py", "session"]
        done = subprocess.run(command, cwd=build.EXP, stdin=subprocess.DEVNULL, capture_output=True, text=True)
        self.assertEqual(done.returncode, 2)
        self.assertIn("COULD NOT RUN: this command needs a terminal", done.stdout)
