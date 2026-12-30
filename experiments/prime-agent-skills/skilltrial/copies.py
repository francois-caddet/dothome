"""Reading and copying files that a run's model had in its hands.

Any of them can be a link to a file of the user, a pipe that never answers, or a file without end. So no link is
followed, only plain files are opened, and there are limits on the size. No program is started: git would obey the
repository's own configuration, which can name programs.
"""

import os
import re
import stat
from collections.abc import Iterator
from contextlib import contextmanager
from pathlib import Path

LEFT_ASIDE = (".git", "__pycache__")
MAX_FILE = 10_000_000
MAX_COPY = 100_000_000
OPEN_FOLDER = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW


def read_file(root: Path, *parts: str, limit: int | None = None) -> bytes:
    """Return the content of a plain file under a folder. Raise OSError for anything else, and for a link on the way."""
    with open_folder(root, *parts[:-1]) as folder:
        return read_at(folder, parts[-1], limit)[0]


def names_in(root: Path, *parts: str) -> list[str]:
    """Return the names in a folder under another. Raise OSError when it is no folder, and for a link on the way."""
    with open_folder(root, *parts) as folder:
        return os.listdir(folder)


@contextmanager
def open_folder(root: Path, *parts: str) -> Iterator[int]:
    folder = os.open(root, OPEN_FOLDER)
    try:
        for part in parts:
            inner = os.open(part, OPEN_FOLDER, dir_fd=folder)
            os.close(folder)
            folder = inner
        yield folder
    finally:
        os.close(folder)


def read_at(folder: int, name: str, limit: int | None) -> tuple[bytes, int]:
    """Return the content and the mode of a plain file in an open folder."""
    # Without O_NONBLOCK, opening a pipe would wait for somebody to write to it.
    file = os.open(name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=folder)
    with open(file, "rb") as opened:
        mode = os.fstat(file).st_mode
        if not stat.S_ISREG(mode):
            raise OSError("not a plain file")
        # The size is not asked for: the file can grow while it is read.
        content = opened.read(-1 if limit is None else limit + 1)
    if limit is not None and len(content) > limit:
        raise OSError(f"larger than {limit} bytes")
    return content, mode


def copy_tree(source: Path, target: Path) -> list[dict[str, str]]:
    """Copy a folder without LEFT_ASIDE. Return the path of what could not be copied, and the reason."""
    copy = Copy(target)
    target.mkdir(parents=True)
    copy.attempt(".", lambda: copy.folder(os.open(source, OPEN_FOLDER), "."))
    return copy.left_out


class Copy:
    def __init__(self, target: Path):
        self.target = target
        self.room = MAX_COPY
        self.left_out = []

    def attempt(self, path: str, action) -> None:
        try:
            action()
        except (OSError, RecursionError) as error:
            self.left_out.append({"path": os.path.normpath(path), "reason": reason_of(error)})

    def folder(self, opened: int, path: str) -> None:
        """Copy what an open folder holds, and close it."""
        try:
            for name in sorted(set(os.listdir(opened)) - set(LEFT_ASIDE)):
                inner = os.path.join(path, name)
                self.attempt(inner, lambda: self.entry(opened, name, inner))
        finally:
            os.close(opened)

    def entry(self, folder: int, name: str, path: str) -> None:
        mode = os.stat(name, dir_fd=folder, follow_symlinks=False).st_mode
        if stat.S_ISDIR(mode):
            (self.target / path).mkdir()
            self.folder(os.open(name, OPEN_FOLDER, dir_fd=folder), path)
        elif stat.S_ISLNK(mode):
            (self.target / path).symlink_to(os.readlink(name, dir_fd=folder))
        elif not stat.S_ISREG(mode):
            raise OSError("not a plain file")
        else:
            content, mode = read_at(folder, name, MAX_FILE)
            if len(content) > self.room:
                raise OSError(f"the copy is larger than {MAX_COPY} bytes")
            self.room -= len(content)
            (self.target / path).write_bytes(content)
            (self.target / path).chmod(0o600 | mode & 0o111)


def reason_of(error: Exception) -> str:
    """Return the words of an error without the path, which is a number when a file was opened from an open folder."""
    return getattr(error, "strerror", None) or str(error)


def head(repository: Path) -> str:
    """Return the hash of the commit that a repository is at. Raise OSError when it cannot be read."""
    now = read_line(repository, "HEAD")
    if now.startswith("ref: refs/"):
        branch = now.removeprefix("ref: ")
        parts = branch.split("/")
        if ".." in parts:
            raise OSError("HEAD names no branch")
        try:
            now = read_line(repository, *parts)
        except FileNotFoundError:
            now = packed(repository, branch)
    if not re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", now):
        raise OSError("HEAD leads to no commit")
    return now


def packed(repository: Path, branch: str) -> str:
    """Return the hash of a branch from git's packed-refs: a line per branch, with the hash, a space and the name."""
    for line in read_file(repository, ".git", "packed-refs", limit=MAX_FILE).decode(errors="replace").splitlines():
        commit, _, name = line.partition(" ")
        if name == branch:
            return commit
    raise OSError(f"no commit on {branch}")


def read_line(repository: Path, *parts: str) -> str:
    return read_file(repository, ".git", *parts, limit=MAX_FILE).decode(errors="replace").strip()
