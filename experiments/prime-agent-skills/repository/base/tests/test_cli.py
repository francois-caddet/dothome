import contextlib
import io
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from shelf import cli


class CliTest(unittest.TestCase):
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

    def test_added_books_are_listed(self):
        self.shelf("add", "Emma", "--author", "Jane Austen")
        self.shelf("add", "Beowulf")
        self.assertEqual(self.shelf("list"), ["Emma, Jane Austen", "Beowulf"])

    def test_list_by_title(self):
        for title in ("The Odyssey", "Emma", "Persuasion"):
            self.shelf("add", title)
        self.assertEqual(self.shelf("list", "--by-title"), ["Emma", "The Odyssey", "Persuasion"])

    def test_done_moves_the_book(self):
        self.shelf("add", "Emma")
        self.shelf("done", "Emma")
        self.assertEqual(self.shelf("list"), [])
        self.assertEqual(self.shelf("list", "--done"), ["Emma"])

    def test_done_with_an_unknown_title(self):
        self.assertEqual(self.shelf("done", "Emma", status=1), ["shelf: not on the list: Emma"])
