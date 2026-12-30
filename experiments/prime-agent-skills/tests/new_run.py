"""What several test files need: new run folders, and the processes of a unit."""

import subprocess
import tempfile
import unittest
from pathlib import Path

from skilltrial import build, limit


class RunTestCase(unittest.TestCase):
    """Gives each test a folder of its own under TRIAL, where the real runs are, so that the limit hides it likewise."""

    def setUp(self):
        limit.TRIAL.mkdir(exist_ok=True)
        folder = tempfile.TemporaryDirectory(dir=limit.TRIAL, prefix="test-")
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)

    def make_run(self, name: str, request: str = "design", arm: str = "with", **settings) -> Path:
        run = self.folder / name
        settings = {"model": build.MODEL, "base_url": build.BASE_URL, "thinking": "max", **settings}
        build.make_run(run, request, arm, **settings)
        return run


def processes_of(unit: str) -> set[int]:
    """Return the PIDs of a unit's processes, as they are outside. Inside, the same processes have other numbers."""
    group = subprocess.run(
        ["systemctl", "--user", "show", "--property=ControlGroup", "--value", f"{unit}.service"],
        stdout=subprocess.PIPE,
        text=True,
        check=True,
    ).stdout.strip()
    if not group:
        return set()
    lists = Path(f"/sys/fs/cgroup{group}").rglob("cgroup.procs")
    return {int(pid) for file in lists for pid in file.read_text().split()}


def alive(pids: set[int]) -> set[int]:
    return {pid for pid in pids if Path(f"/proc/{pid}").exists()}
