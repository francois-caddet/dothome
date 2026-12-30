"""What the tests share."""

import contextlib
import io
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from shelf import cli


class ShelfTestCase(unittest.TestCase):
    """A test with a file of books of its own, in a temporary folder."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.file = Path(folder.name) / "shelf.json"
        settings = mock.patch.dict(os.environ, SHELF_FILE=str(self.file))
        settings.start()
        self.addCleanup(settings.stop)

    def shelf(self, *arguments, status=0):
        """Run one command, check its status, and return the lines it printed."""
        output = io.StringIO()
        with contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
            self.assertEqual(cli.main(arguments), status)
        return output.getvalue().splitlines()
