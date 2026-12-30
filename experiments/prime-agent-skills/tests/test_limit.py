"""The write limit, tried from inside it with small shell commands.

`trial.py check` runs these tests too, and says the first line of each docstring.
"""

import json
import os
import pwd
import shutil
import subprocess
import time
import urllib.request
import uuid
from pathlib import Path
from unittest import mock

from skilltrial import build, limit
from tests.new_run import RunTestCase

HOME = Path.home()
RUNTIME = Path(f"/run/user/{os.getuid()}")


def new_name() -> str:
    return f"prime-agent-trial-test-{uuid.uuid4().hex}"


def exists(pid: int) -> bool:
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    return True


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

    def start_a_sleep(self) -> tuple[str, subprocess.Popen, int]:
        """Start a unit that leaves a long sleep in the background. Return the sleep's PID last."""
        unit, process = self.start(["bash", "-c", "sleep 600 & echo $! >/tmp/pid"])
        pid = int(self.wait_for(self.this_run / "inside" / "tmp" / "pid"))
        if not exists(pid):
            raise RuntimeError("the sleep did not go on after the command that started it")
        return unit, process, pid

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
        writable = self.inside(
            "find / -path /proc -prune -o -path /nix/store -prune"
            f" -o '(' -type d -o -type f ')' -writable -print '(' -path /tmp -o -path {limit.INSIDE} ')' -prune"
            " 2>/dev/null"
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
            tell "systemd at its usual address" env XDG_RUNTIME_DIR={RUNTIME} systemctl --user is-system-running
            tell "the system's own systemd" systemctl --system is-system-running
            tell "nix" nix store info
            tell "the nix daemon" env NIX_REMOTE=daemon nix store info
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

    def test_stop_leaves_nothing(self):
        """Once a unit is stopped, nothing it started goes on."""
        unit, process, pid = self.start_a_sleep()
        self.assertIsNone(process.poll())
        self.assertTrue(limit.stop(unit))
        self.assertFalse(exists(pid), "the sleep goes on")

    def test_stop_tells_when_a_unit_goes_on(self):
        """A unit that did not stop is not reported as stopped."""
        unit, _, _ = self.start_a_sleep()
        without_stop = self.folder / "bin" / "systemctl"
        without_stop.parent.mkdir()
        without_stop.write_text(f'#!/bin/sh\n[ "$2" = stop ] || exec {shutil.which("systemctl")} "$@"\n')
        without_stop.chmod(0o755)
        with mock.patch.dict(os.environ, PATH=f"{without_stop.parent}:{os.environ['PATH']}"):
            self.assertFalse(limit.stop(unit))

    def test_unit_ends_with_its_driver(self):
        """A unit ends by itself when the driver's end of its input closes, as it does when the driver dies."""
        _, process, pid = self.start_a_sleep()
        process.stdin.close()
        try:
            process.wait(10)
        except subprocess.TimeoutExpired:
            self.fail("the unit goes on")
        self.assertFalse(exists(pid), "the sleep goes on")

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
