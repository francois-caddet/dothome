"""Copying a repository that somebody else controls."""

import os
import socket
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from skilltrial import build, copies


class CopiesTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        self.repository = self.folder / "repo"
        self.commit = build.make_repository(self.repository, "design")
        self.target = self.folder / "copy"

    def copy(self) -> dict[str, str]:
        """Copy the repository. Return what was left out, with the reason."""
        return {entry["path"]: entry["reason"] for entry in copies.copy_tree(self.repository, self.target)}

    def copied(self) -> set[str]:
        return {str(path.relative_to(self.target)) for path in self.target.rglob("*")}

    def test_copy_is_whole(self):
        (self.repository / "shelf" / "__pycache__").mkdir()
        (self.repository / "shelf" / "__pycache__" / "text.pyc").write_text("x")
        (self.repository / "empty").mkdir()
        (self.repository / "run").write_text("#!/bin/sh\n")
        (self.repository / "run").chmod(0o755)
        self.assertEqual(self.copy(), {})
        expected = {
            str(path.relative_to(self.repository))
            for path in self.repository.rglob("*")
            if not {".git", "__pycache__"} & set(path.relative_to(self.repository).parts)
        }
        self.assertIn("shelf/text.py", expected)
        self.assertEqual(self.copied(), expected)
        for name in expected:
            original, copy = self.repository / name, self.target / name
            if original.is_file():
                self.assertEqual(copy.read_bytes(), original.read_bytes(), name)
                self.assertEqual(os.access(copy, os.X_OK), os.access(original, os.X_OK), name)

    def test_links_stay_links(self):
        outside = self.folder / "outside"
        outside.mkdir()
        (outside / "secret").write_text("secret")
        (self.repository / "folder").symlink_to(outside)
        (self.repository / "file").symlink_to(outside / "secret")
        (self.repository / "nowhere").symlink_to("/nowhere")
        self.assertEqual(self.copy(), {})
        for name, link in (("folder", outside), ("file", outside / "secret"), ("nowhere", "/nowhere")):
            self.assertEqual(os.readlink(self.target / name), str(link))

    def test_what_cannot_be_copied_is_named(self):
        os.mkfifo(self.repository / "pipe")
        with socket.socket(socket.AF_UNIX) as server:
            server.bind(str(self.repository / "socket"))
        (self.repository / "closed").write_text("x")
        (self.repository / "closed").chmod(0)
        (self.repository / "shut").mkdir(0)
        self.addCleanup((self.repository / "shut").chmod, 0o700)
        (self.repository / "large").write_bytes(b"x" * 3000)
        with mock.patch.object(copies, "MAX_FILE", 2999):
            left_out = self.copy()
        self.assertEqual(set(left_out), {"pipe", "socket", "closed", "shut", "large"})
        for name, reason in (
            ("pipe", "not a plain file"),
            ("socket", "not a plain file"),
            ("closed", "Permission denied"),
            ("shut", "Permission denied"),
            ("large", "larger than 2999 bytes"),
        ):
            self.assertIn(reason, left_out[name])
        self.assertIn("shelf/text.py", self.copied())
        self.assertFalse(self.copied() & (set(left_out) - {"shut"}))

    def test_a_very_deep_folder_does_not_stop_the_copy(self):
        deep = os.open(self.repository, os.O_RDONLY)
        for _ in range(1500):
            os.mkdir("d", dir_fd=deep)
            inner = os.open("d", os.O_RDONLY, dir_fd=deep)
            os.close(deep)
            deep = inner
        os.close(deep)
        [reason] = self.copy().values()
        self.assertTrue(reason)
        self.assertIn("shelf/text.py", self.copied())

    def test_a_copy_has_a_limit(self):
        for name in ("one", "two"):
            (self.repository / name).write_bytes(b"x" * 3000)
        with mock.patch.object(copies, "MAX_COPY", 10_000):
            left_out = self.copy()
        self.assertTrue(left_out)
        self.assertEqual(set(left_out.values()), {"the copy is larger than 10000 bytes"})
        self.assertLessEqual(sum(path.stat().st_size for path in self.target.rglob("*") if path.is_file()), 10_000)

    def test_a_repository_that_is_no_folder(self):
        self.repository.rename(self.folder / "moved")
        self.assertIn("No such file", self.copy()["."])
        self.repository.symlink_to(self.folder / "moved")
        self.target = self.folder / "second"
        self.assertEqual(self.copy(), {".": "Not a directory"})
        self.assertEqual(self.copied(), set())

    def test_head(self):
        self.assertEqual(copies.head(self.repository), self.commit)
        (self.repository / "new").write_text("x")
        build.commit(self.repository, "More", "2026-11-03T18:00:00+0000")
        now = build.git(self.repository, "rev-parse", "HEAD").strip()
        self.assertNotEqual(now, self.commit)
        self.assertEqual(copies.head(self.repository), now)
        build.git(self.repository, "pack-refs", "--all")
        self.assertFalse((self.repository / ".git" / "refs" / "heads" / "main").exists())
        self.assertEqual(copies.head(self.repository), now)
        build.git(self.repository, "checkout", "--quiet", "--detach", self.commit)
        self.assertEqual(copies.head(self.repository), self.commit)
        build.git(self.repository, "checkout", "--quiet", "-b", "topic/one", now)
        self.assertEqual(copies.head(self.repository), now)

    def test_head_starts_nothing(self):
        trace = self.folder / "trace"
        with open(self.repository / ".git" / "config", "a") as config:
            config.write(f"[core]\n\tfsmonitor = touch {trace}\n\tpager = touch {trace}\n\thooksPath = {self.folder}\n")
        subprocess.run(["git", "status"], cwd=self.repository, capture_output=True, check=True)
        self.assertTrue(trace.exists(), "this configuration starts nothing with git either")
        trace.unlink()
        self.assertEqual(copies.head(self.repository), self.commit)
        self.assertFalse(trace.exists())

    def test_head_that_cannot_be_read(self):
        git = self.repository / ".git"
        secret = self.folder / "secret"
        secret.write_text("a secret\n")

        def pipe():
            (git / "HEAD").unlink()
            os.mkfifo(git / "HEAD")

        def link():
            (git / "HEAD").unlink()
            (git / "HEAD").symlink_to(secret)

        def way_out():
            (git / "HEAD").unlink()
            (git / "HEAD").write_text("ref: refs/../../../secret\n")

        def no_branch():
            (git / "HEAD").write_text("ref: refs/heads/none\n")

        def linked_folder():
            git.rename(self.folder / "elsewhere")
            git.symlink_to(self.folder / "elsewhere")

        for change in (pipe, link, way_out, no_branch, linked_folder):
            with self.subTest(change=change.__name__):
                change()
                with self.assertRaises(OSError) as raised:
                    copies.head(self.repository)
                self.assertNotIn("a secret", str(raised.exception))

    def test_names_in_a_folder(self):
        (self.folder / "a" / "b").mkdir(parents=True)
        (self.folder / "a" / "b" / "file").write_text("text")
        (self.folder / "link").symlink_to(self.folder / "a")
        self.assertEqual(copies.names_in(self.folder, "a", "b"), ["file"])
        for parts in (("link",), ("link", "b"), ("a", "none"), ("a", "b", "file")):
            with self.subTest(parts=parts):
                with self.assertRaises(OSError):
                    copies.names_in(self.folder, *parts)

    def test_read_file_follows_no_link(self):
        (self.folder / "a").mkdir()
        (self.folder / "a" / "file").write_text("text")
        (self.folder / "link").symlink_to(self.folder / "a")
        (self.folder / "a" / "linked").symlink_to(self.folder / "a" / "file")
        self.assertEqual(copies.read_file(self.folder, "a", "file"), b"text")
        for parts in (("link", "file"), ("a", "linked"), ("a", "none"), ("a",)):
            with self.subTest(parts=parts):
                with self.assertRaises(OSError):
                    copies.read_file(self.folder, *parts)
