"""New run folders for the tests."""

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
