import contextlib
import io
import os
import tempfile
import threading
import time
import unittest
from pathlib import Path
from unittest import mock

from shelf import cli, lock, store

# Real seconds: a short wait would not show that a command stays patient.
WAIT = 14


class LockTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.file = Path(folder.name) / "shelf.json"
        settings = mock.patch.dict(os.environ, SHELF_FILE=str(self.file))
        settings.start()
        self.addCleanup(settings.stop)

    def hold_elsewhere(self, before_release=lambda: None):
        """Let another thread hold the lock for WAIT seconds. Return once it has it."""
        taken = threading.Event()

        def hold():
            with lock.held(self.file):
                taken.set()
                time.sleep(WAIT)
                before_release()

        thread = threading.Thread(target=hold)
        thread.start()
        self.addCleanup(thread.join)
        taken.wait()

    def test_waits_for_its_turn(self):
        self.hold_elsewhere()
        start = time.monotonic()
        with lock.held(self.file):
            waited = time.monotonic() - start
        self.assertGreater(waited, WAIT - 1)

    def test_gives_up_at_the_limit(self):
        with lock.held(self.file):
            start = time.monotonic()
            with self.assertRaises(lock.Busy):
                with lock.held(self.file, limit=WAIT):
                    pass
            self.assertGreaterEqual(time.monotonic() - start, WAIT)

    def test_add_keeps_what_was_saved_while_it_waited(self):
        emma = {"title": "Emma", "author": None}
        self.hold_elsewhere(lambda: store.save({"to_read": [emma], "done": []}))
        with contextlib.redirect_stdout(io.StringIO()):
            cli.main(["add", "Beowulf"])
        self.assertEqual([book["title"] for book in store.load()["to_read"]], ["Emma", "Beowulf"])
