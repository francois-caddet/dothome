import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from shelf import store


class StoreTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        settings = mock.patch.dict(os.environ, SHELF_FILE=str(Path(folder.name) / "shelf.json"))
        settings.start()
        self.addCleanup(settings.stop)

    def test_no_file_is_an_empty_shelf(self):
        self.assertEqual(store.load(), {"to_read": [], "done": []})

    def test_load_returns_what_was_saved(self):
        shelf = {"to_read": [{"title": "L'Étranger", "author": "Albert Camus"}], "done": []}
        store.save(shelf)
        self.assertEqual(store.load(), shelf)
