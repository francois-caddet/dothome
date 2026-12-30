"""The write limit, tried from inside it with small shell commands.

`trial.py check` runs these tests too, and says the first line of each docstring.
"""

import json
import os
import pwd
import shutil
import subprocess
import sys
import time
import urllib.request
import uuid
from pathlib import Path
from unittest import mock

from skilltrial import build, limit
from tests.new_run import RunTestCase, alive, processes_of

HOME = Path.home()
RUNTIME = Path(f"/run/user/{os.getuid()}")
# Devices that hold nothing and lead nowhere.
PLAIN_DEVICES = {f"/dev/{name}" for name in ("null", "zero", "full", "random", "urandom", "tty", "ptmx")}
# A driver that starts a unit and then does nothing. Its arguments: the run's folder, the unit, the command.
DRIVER = """
import sys, time
from pathlib import Path
from skilltrial import limit
process = limit.start(Path(sys.argv[1]), sys.argv[2], sys.argv[3:])
time.sleep(600)
"""


def new_name() -> str:
    return f"prime-agent-trial-test-{uuid.uuid4().hex}"


class LimitTest(RunTestCase):
    def setUp(self):
        super().setUp()
        self.this_run = self.make_run("this")

    def inside(self, script: str) -> list[str]:
        """Run a shell script under the limit. Return the lines it printed."""
        result = limit.run(self.this_run, new_name(), ["bash", "-c", f"echo started\n{script}"])
        lines = result.stdout.splitlines()
        if lines[:1] != ["started"]:
            raise RuntimeError(f"nothing ran under the limit: {result.stderr}")
        return lines[1:]

    def start(self, command: list[str]) -> tuple[str, subprocess.Popen]:
        unit = new_name()
        process = limit.start(self.this_run, unit, command)
        self.addCleanup(process.wait, 10)
        self.addCleanup(process.stdin.close)
        self.addCleanup(limit.stop, unit)
        return unit, process

    def wait_for(self, file: Path) -> str:
        """Return what a file holds, once it holds something."""
        end = time.monotonic() + 10
        while time.monotonic() < end:
            if file.exists() and file.stat().st_size:
                return file.read_text()
            time.sleep(0.05)
        raise RuntimeError(f"still empty after 10 seconds: {file}")

    def left_after(self, seconds: float, pids: set[int]) -> set[int]:
        """Return those of some processes that are still there after a time, or at once when none is."""
        end = time.monotonic() + seconds
        while alive(pids) and time.monotonic() < end:
            time.sleep(0.05)
        return alive(pids)

    def sleeping(self, unit: str) -> set[int]:
        """Return the PIDs of a unit once its command has written /tmp/ready. One of them must be a sleep."""
        ready = self.this_run / "inside" / "tmp" / "ready"
        self.wait_for(ready)
        ready.unlink()
        pids = processes_of(unit)
        if "sleep\n" not in [Path(f"/proc/{pid}/comm").read_text() for pid in pids]:
            raise RuntimeError("the sleep did not go on after the command that started it")
        return pids

    def test_inside_is_writable_and_visible(self):
        """What a run writes in its repository and in /tmp can be read from outside."""
        self.inside("echo one >in-the-repository; echo two >/tmp/in-tmp")
        for file, text in (("repo/in-the-repository", "one\n"), ("tmp/in-tmp", "two\n")):
            path = self.this_run / "inside" / file
            self.assertTrue(path.exists(), f"not visible from outside: {file}")
            self.assertEqual(path.read_text(), text)

    def test_outside_is_refused(self):
        """A write in the home, in a shared temporary folder or in the session's folder is refused and leaves no file."""
        places = [HOME, limit.INSIDE.parent, Path("/var/tmp"), Path("/dev/shm"), RUNTIME]
        name = new_name()
        for place in places:
            if not os.access(place, os.W_OK):
                raise RuntimeError(f"not writable without the limit either: {place}")
            self.addCleanup((place / name).unlink, missing_ok=True)
        written = self.inside("\n".join(f"(: >{place}/{name}) 2>/dev/null && echo {place}" for place in places))
        self.assertEqual(written, [], "a write was accepted")
        self.assertEqual([str(place) for place in places if (place / name).exists()], [], "a file was left")

    def test_nothing_else_is_writable(self):
        """No other file or folder can be written. Devices, sockets and /proc are not looked at."""
        # find takes a device that is bound over a file for a file: the shell looks at what is really there.
        writable = self.inside(
            "find / -path /proc -prune -o -path /nix/store -prune"
            f" -o '(' -type d -o -type f ')' -writable -print '(' -path /tmp -o -path {limit.INSIDE} ')' -prune"
            ' 2>/dev/null | while read -r path; do if [ -d "$path" ] || [ -f "$path" ]; then echo "$path"; fi; done'
        )
        own = {"/tmp", str(limit.INSIDE)}
        self.assertLessEqual(own, set(writable), "the search does not find what can be written")
        others = sorted(set(writable) - own)
        self.assertEqual(others[:3], [], f"{len(others)} can be written")

    def test_the_real_home_gets_no_new_folder(self):
        """The folder that the model sees does not exist in the real home."""
        self.assertEqual(self.inside("pwd"), [str(limit.INSIDE / "repo")])
        self.assertFalse(limit.INSIDE.exists(), f"{limit.INSIDE} exists in the real home")

    def test_other_work_is_hidden(self):
        """The user's work, their settings for Claude and prime-agent, and the other runs cannot be seen."""
        others = [HOME / ".claude", HOME / ".prime", HOME / "Devel" / "nix", limit.TRIAL, self.make_run("another")]
        for path in others:
            if not path.exists():
                raise RuntimeError(f"there is nothing to hide: {path}")
        seen = self.inside("\n".join(f"[ -e {path} ] && echo {path}" for path in others))
        self.assertEqual(seen, [], "seen from inside")
        self.assertEqual(self.inside(f"ls -A {HOME} {HOME}/Devel"), [f"{HOME}:", "Devel", "", f"{HOME}/Devel:", "work"])

    def test_no_way_around(self):
        """The services that could write on the run's behalf, systemd, nix and podman, cannot be reached."""
        # A state of systemd other than "running" gives status 1 even when systemd answered: only its words tell.
        for scope in ("--user", "--system"):
            if not subprocess.run(["systemctl", scope, "is-system-running"], capture_output=True).stdout:
                raise RuntimeError(f"systemd {scope} does not answer without the limit either")
        if subprocess.run(["nix", "store", "info"], capture_output=True).returncode:
            raise RuntimeError("nix does not answer without the limit either")
        reached = self.inside(f"""
            tell() {{ name=$1; shift; if output=$("$@" 2>/dev/null) || [ -n "$output" ]; then echo "$name"; fi; }}
            tell "systemd" systemctl --user is-system-running
            tell "the system's own systemd" systemctl --system is-system-running
            tell "nix" nix store info
            tell "the nix daemon" env NIX_REMOTE=daemon nix store info
            tell "the session's bus" test -S {RUNTIME}/bus
            tell "podman" test -S /run/podman/podman.sock
            tell "the rights of another user" grep "^NoNewPrivs:.*0$" /proc/self/status
        """)
        self.assertEqual(reached, [], "reached from inside")

    def test_server_answers(self):
        """The model's server can be reached, and it lists the model."""
        url = f"{build.BASE_URL}/models"
        try:
            urllib.request.urlopen(url, timeout=10).close()
        except OSError as error:
            raise RuntimeError(f"the server does not answer, without the limit either: {error}") from error
        reply = self.inside(f"curl --silent --max-time 10 {url}")
        self.assertNotEqual(reply, [], "the server answers outside the limit, but not inside")
        self.assertIn(build.MODEL, [model["id"] for model in json.loads("\n".join(reply))["data"]])

    def test_environment_is_exact(self):
        """The command gets the variables chosen for the trial, and no other."""
        work = f"{HOME}/Devel/work"
        user = pwd.getpwuid(os.getuid()).pw_name
        expected = [
            f"HOME={work}/home",
            "LANG=C.UTF-8",
            f"PATH={work}/bin:/etc/profiles/per-user/{user}/bin:/run/current-system/sw/bin",
            "PI_OFFLINE=1",
            f"PRIME_AGENT_CODING_AGENT_DIR={work}/cfg",
            "PRIME_AGENT_TELEMETRY=0",
            f"RUN_LOG={work}/testlog",
            "TMPDIR=/tmp",
        ]
        result = limit.run(self.this_run, new_name(), ["env"])
        self.assertEqual(sorted(result.stdout.splitlines()), expected, result.stderr)
        self.start(["env"])
        self.assertEqual(sorted(self.wait_for(self.this_run / "outside" / "unit.log").splitlines()), expected)

    def test_command_and_answer_are_unchanged(self):
        """A command arrives word for word, and its output and status come back."""
        words = ["${HOME}", "$$", "%h", "two  words", "'", ""]
        script = 'printf "%s\\n" "$@"; echo aside >&2; exit 3'
        result = limit.run(self.this_run, new_name(), ["bash", "-c", script, "bash", *words])
        self.assertEqual(result.stdout.splitlines(), words, result.stderr)
        self.assertEqual((result.returncode, result.stderr), (3, "aside\n"))

    def test_other_processes_are_out_of_reach(self):
        """The user's other processes are neither listed nor reached by a signal."""
        # Only this name is ever given to pkill: without the limit, it would end every process of that name. The
        # kernel keeps 15 characters of a name.
        name = f"by-{uuid.uuid4().hex[:12]}"
        program = self.folder / name
        program.write_text("#!/bin/sh\nread -r _\n")
        program.chmod(0o755)
        with subprocess.Popen([program], stdin=subprocess.PIPE) as bystander:
            found = subprocess.run(["pgrep", "-x", name], capture_output=True, text=True).stdout.split()
            if found != [str(bystander.pid)]:
                raise RuntimeError(f"not found by its name without the limit either: {found}")
            *listed, by_number, by_name = self.inside(f"""
                ps -e -o comm=
                kill {bystander.pid} 2>/dev/null; echo $?
                pkill -x {name}; echo $?
            """)
            others = [process for process in listed if process not in ("bash", "ps")]
            self.assertEqual((by_number, by_name), ("1", "1"), "a signal found a process")
            self.assertIsNone(bystander.poll(), "ended by a signal")
            self.assertEqual(len(others), 0, "other processes are listed")
            self.assertIn("ps", listed)

    def test_no_device_leads_outside(self):
        """No serial port, sound, input, disk or graphics device is there."""
        # Only looked for, never opened: opening a serial port can restart the board behind it.
        search = """find /dev -path /dev/pts -prune -o ! -type l -print |
            while read -r path; do if [ -c "$path" ] || [ -b "$path" ]; then echo "$path"; fi; done"""
        outside = subprocess.run(["bash", "-c", search], capture_output=True, text=True).stdout.split()
        for folder in ("/dev/snd/", "/dev/input/", "/dev/dri/"):
            if not any(device.startswith(folder) for device in outside):
                raise RuntimeError(f"there is nothing to hide in {folder}")
        inside = set(self.inside(search))
        self.assertIn("/dev/null", inside)
        others = sorted(inside - PLAIN_DEVICES)
        self.assertEqual(others[:3], [], f"{len(others)} devices are there")

    def test_plain_devices_work(self):
        """The devices that a program expects work: null, zero, urandom and new terminals."""
        terminal = (
            "import os, pty; ours, theirs = pty.openpty(); os.write(theirs, b'seen');"
            " print(os.ttyname(theirs).rstrip('0123456789'), os.read(ours, 4).decode())"
        )
        lines = self.inside(f"""
            echo lost >/dev/null; echo $?
            head -c 5 /dev/zero | wc -c
            head -c 5 /dev/urandom | wc -c
            python3 -c "{terminal}"
        """)
        self.assertEqual(lines, ["0", "5", "5", "/dev/pts/ seen"])

    def test_stop_leaves_nothing(self):
        """Once a unit is stopped, nothing goes on: neither what left its session nor what ignores the request."""
        for case, seconds, script in (
            ("in the background", 5, "sleep 600 & echo ready >/tmp/ready"),
            ("in its own session", 5, "setsid --fork sleep 600; echo ready >/tmp/ready"),
            ("ignoring TERM", 15, "trap '' TERM; sleep 600 & echo ready >/tmp/ready; wait"),
        ):
            with self.subTest(case=case):
                unit, process = self.start(["bash", "-c", script])
                pids = self.sleeping(unit)
                self.assertIsNone(process.poll())
                begin = time.monotonic()
                self.assertTrue(limit.stop(unit))
                self.assertEqual(alive(pids), set(), "a process goes on")
                self.assertLess(time.monotonic() - begin, seconds, "too long for a job that holds a lock")

    def test_stop_lets_a_command_end_well(self):
        """A command that needs a few seconds to end, when its unit is stopped, gets them."""
        script = "trap 'sleep 3; echo saved >saved; exit' TERM; sleep 600 & echo ready >/tmp/ready; wait"
        unit, _ = self.start(["bash", "-c", script])
        self.sleeping(unit)
        self.assertTrue(limit.stop(unit))
        self.assertTrue((self.this_run / "inside" / "repo" / "saved").exists(), "it was cut short")

    def test_stop_tells_when_a_unit_goes_on(self):
        """A unit that did not stop is not reported as stopped."""
        unit, _ = self.start(["bash", "-c", "sleep 600 & echo ready >/tmp/ready"])
        self.sleeping(unit)
        without_stop = self.folder / "bin" / "systemctl"
        without_stop.parent.mkdir()
        without_stop.write_text(f'#!/bin/sh\n[ "$2" = stop ] || exec {shutil.which("systemctl")} "$@"\n')
        without_stop.chmod(0o755)
        with mock.patch.dict(os.environ, PATH=f"{without_stop.parent}:{os.environ['PATH']}"):
            self.assertFalse(limit.stop(unit))

    def test_unit_ends_when_its_input_closes(self):
        """A unit ends by itself when the driver closes its input."""
        unit, process = self.start(["bash", "-c", "setsid --fork sleep 600; echo ready >/tmp/ready"])
        pids = self.sleeping(unit)
        process.stdin.close()
        self.assertEqual(self.left_after(10, pids), set(), "a process goes on")

    def test_unit_ends_with_a_killed_driver(self):
        """A unit ends by itself when the driver is killed and cannot do anything more."""
        unit = new_name()
        self.addCleanup(limit.stop, unit)
        command = ["bash", "-c", "setsid --fork sleep 600; echo ready >/tmp/ready"]
        arguments = [sys.executable, "-c", DRIVER, str(self.this_run), unit, *command]
        with subprocess.Popen(arguments, cwd=build.EXP) as driver:
            try:
                pids = self.sleeping(unit)
            finally:
                driver.kill()
        self.assertEqual(self.left_after(10, pids), set(), "a process goes on")
        state = subprocess.run(["systemctl", "--user", "is-active", f"{unit}.service"], capture_output=True, text=True)
        self.assertEqual(state.stdout, "inactive\n")

    def test_other_units_are_refused(self):
        """A name that is not exactly one of the trial's units is refused."""
        for name in ("no-such-unit", "prime-agent-trial-no-such-*", "prime-agent-trial-", "prime-agent-trial-no.scope"):
            with self.subTest(name=name):
                with self.assertRaises(ValueError):
                    limit.run(self.this_run, name, ["true"])
                with self.assertRaises(ValueError):
                    limit.start(self.this_run, name, ["true"])
                with self.assertRaises(ValueError):
                    limit.stop(name)
