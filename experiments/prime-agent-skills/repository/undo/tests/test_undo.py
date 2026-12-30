import contextlib
import io
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from shelf import cli


class UndoTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        settings = mock.patch.dict(os.environ, SHELF_FILE=str(Path(folder.name) / "shelf.json"))
        settings.start()
        self.addCleanup(settings.stop)

    def shelf(self, *arguments, status=0):
        """Run one command, check its status, and return the lines it printed."""
        output = io.StringIO()
        with contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
            self.assertEqual(cli.main(arguments), status)
        return output.getvalue().splitlines()

    def test_nothing_to_undo(self):
        self.assertEqual(self.shelf("undo", status=1), ["shelf: nothing to undo"])

    def test_undo_add(self):
        self.shelf("add", "Emma")
        self.shelf("add", "Beowulf")
        self.assertEqual(self.shelf("undo"), ["Undone: Beowulf"])
        self.assertEqual(self.shelf("list"), ["Emma"])

    def test_undo_done(self):
        self.shelf("add", "Emma")
        self.shelf("done", "Emma")
        self.assertEqual(self.shelf("undo"), ["Undone: Emma"])
        self.assertEqual(self.shelf("list"), ["Emma"])
        self.assertEqual(self.shelf("list", "--done"), [])

    def test_undo_done_keeps_the_place(self):
        for title in ("Emma", "Beowulf", "Orlando"):
            self.shelf("add", title)
        self.shelf("done", "Beowulf")
        self.shelf("undo")
        self.assertEqual(self.shelf("list"), ["Emma", "Beowulf", "Orlando"])
