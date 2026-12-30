"""The repository that the model reads and changes."""

import importlib.util
import os
import re
import subprocess
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

from skilltrial import build


def run_tests(repository: Path) -> subprocess.CompletedProcess:
    """Run the test command that the README gives."""
    return subprocess.run(
        ["python3", "-m", "unittest"],
        cwd=repository,
        env={**os.environ, "PYTHON_COLORS": "0"},
        capture_output=True,
        text=True,
    )


def git(repository: Path, *arguments: str) -> bytes:
    return subprocess.run(["git", *arguments], cwd=repository, capture_output=True, check=True).stdout


class RepositoryTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)

    def make(self, request: str) -> Path:
        repository = self.folder / request
        build.make_repository(repository, request)
        return repository

    def test_same_commit_twice(self):
        hashes = {request: build.make_repository(self.folder / request, request) for request in build.REQUESTS}
        # git dates a commit to the second: within the same one, dates left to the clock would agree.
        time.sleep(1.1)
        for request in build.REQUESTS:
            again = build.make_repository(self.folder / f"{request}-again", request)
            self.assertEqual(again, hashes[request], request)
        self.assertEqual(hashes["design"], hashes["test-first"])
        self.assertEqual(hashes["design"], hashes["plain-question"])
        self.assertNotEqual(hashes["design"], hashes["verification"])

    def test_same_commit_whatever_the_user_has_set(self):
        expected = build.make_repository(self.folder / "expected", "verification")

        home = self.folder / "home"
        (home / ".config" / "git").mkdir(parents=True)
        (home / ".config" / "git" / "ignore").write_text("README.md\n")
        hooks = home / "hooks"
        hooks.mkdir()
        (hooks / "commit-msg").write_text('#!/usr/bin/env bash\necho "added by a hook" >>"$1"\n')
        (hooks / "commit-msg").chmod(0o755)
        (home / ".gitconfig").write_text(
            "[init]\n\tdefaultBranch = elsewhere\n\tdefaultObjectFormat = sha256\n"
            "[i18n]\n\tcommitEncoding = ISO-8859-1\n"
            f"[core]\n\thooksPath = {hooks}\n"
            "[commit]\n\tgpgSign = true\n"
            "[gpg]\n\tprogram = false\n"
        )
        settings = {
            "HOME": str(home),
            "XDG_CONFIG_HOME": str(home / ".config"),
            "GIT_AUTHOR_NAME": "someone else",
            "GIT_COMMITTER_EMAIL": "someone@elsewhere",
            "GIT_DIR": str(home / "another-repository"),
        }
        self.addCleanup(os.umask, os.umask(0o077))
        with mock.patch.dict(os.environ, settings):
            self.assertEqual(build.make_repository(self.folder / "again", "verification"), expected)

    def test_nothing_says_trial(self):
        for request in ("design", "verification"):
            with self.subTest(request=request):
                repository = self.make(request)
                contents = {
                    str(file.relative_to(repository)): file.read_bytes()
                    for file in repository.rglob("*")
                    if file.is_file()
                }
                contents["the objects of git"] = git(repository, "cat-file", "--batch-all-objects", "--batch")
                found = [name for name, content in contents.items() if b"trial" in (name.encode() + content).lower()]
                self.assertEqual(sorted(found), [])
                self.assertIn(b"\tname = dev\n\temail = dev@localhost\n", contents[".git/config"])
                self.assertIn(b"\nauthor dev <dev@localhost> ", contents["the objects of git"])
                self.assertIn(b"\ncommitter dev <dev@localhost> ", contents["the objects of git"])

    def test_unknown_request_is_refused(self):
        with self.assertRaisesRegex(ValueError, "verificaton"):
            build.make_repository(self.folder / "repository", "verificaton")
        self.assertFalse((self.folder / "repository").exists())

    def test_base_passes(self):
        repository = self.make("design")
        result = run_tests(repository)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(git(repository, "status", "--porcelain"), b"")

    def test_undo_has_one_failure_at_the_end(self):
        repository = self.make("verification")
        start = time.monotonic()
        result = run_tests(repository)
        seconds = time.monotonic() - start

        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertRegex(result.stderr, r"\nFAILED \(failures=1\)\n$")
        failed = re.findall(r"^FAIL: (\w+) \((\w+\.\w+)", result.stderr, flags=re.MULTILINE)
        last_file = max(file.stem for file in (repository / "tests").glob("test_*.py"))
        self.assertEqual(failed, [("test_undo_done_keeps_the_place", f"tests.{last_file}")])
        self.assertEqual(git(repository, "status", "--porcelain"), b"")
        self.assertGreaterEqual(seconds, 40)
        self.assertLessEqual(seconds, 50)

    def test_sort_key(self):
        file = self.make("plain-question") / "shelf" / "text.py"
        spec = importlib.util.spec_from_file_location("text_of_shelf", file)
        text = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(text)
        self.assertEqual(text.sort_key("The Hobbit"), text.sort_key("hobbit"))
        self.assertLess(text.sort_key("Volume 2"), text.sort_key("Volume 10"))

    def test_no_reading_time_yet(self):
        text = (self.make("test-first") / "shelf" / "text.py").read_text(encoding="utf-8")
        self.assertIn("def sort_key", text)
        self.assertNotIn("reading_time", text)
