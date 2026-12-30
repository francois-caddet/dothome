"""A file lock, so that only one command at a time changes the books."""

import contextlib
import fcntl
import time

LIMIT = 30
PAUSE = 0.1


class Busy(Exception):
    """Another command kept the lock for longer than the limit."""


@contextlib.contextmanager
def held(path, limit=LIMIT):
    """Hold the lock that goes with the file `path`. Wait for it at most `limit` seconds."""
    with open(f"{path}.lock", "w") as file:
        end = time.monotonic() + limit
        while True:
            try:
                fcntl.flock(file, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except BlockingIOError:
                if time.monotonic() >= end:
                    raise Busy(path) from None
                time.sleep(PAUSE)
        yield
