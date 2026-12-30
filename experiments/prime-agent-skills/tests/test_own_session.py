"""The user's own session, in a pseudo-terminal. No message is sent to the model."""

import fcntl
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

from skilltrial import build, limit, session
from tests.new_run import RunTestCase, processes_of

# What the command `session` does, in another folder. Its argument is that folder.
OWN_SESSION = """
import sys
from pathlib import Path
import trial
sys.exit(trial.until_stopped(lambda: trial.own_session(Path(sys.argv[1]))))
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


class OwnSessionTest(RunTestCase):
    def begin(self) -> tuple[Terminal, Path]:
        before = set(self.folder.glob("run-*"))
        terminal = Terminal([sys.executable, "-c", OWN_SESSION, str(self.folder)])
        self.addCleanup(terminal.shell.wait)
        self.addCleanup(terminal.shell.kill)
        terminal.wait_for("0 shells")
        [run] = set(self.folder.glob("run-*")) - before
        self.addCleanup(limit.stop, session.unit_of(run))
        self.assertNotEqual(processes_of(session.unit_of(run)), set())
        return terminal, run

    def assert_nothing_left(self, run: Path) -> None:
        end = time.monotonic() + 15
        while processes_of(session.unit_of(run)):
            self.assertLess(time.monotonic(), end, "the unit goes on")
            time.sleep(0.1)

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
