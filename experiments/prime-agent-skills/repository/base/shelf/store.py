"""The JSON file that holds the books."""

import json
import os
from pathlib import Path


def path():
    """Return the path of the file: SHELF_FILE, or .shelf.json in the home folder."""
    return Path(os.environ.get("SHELF_FILE") or Path.home() / ".shelf.json")


def load():
    """Return the saved shelf, or an empty one when there is no file yet."""
    try:
        saved = path().read_text(encoding="utf-8")
    except FileNotFoundError:
        return {"to_read": [], "done": []}
    return json.loads(saved)


def save(shelf):
    """Replace the file in one step, so that an interruption never leaves half a file."""
    file = path()
    new = file.with_name(file.name + ".new")
    new.write_text(json.dumps(shelf, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    new.replace(file)
