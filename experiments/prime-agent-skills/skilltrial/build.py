"""What a run is made of: the words sent to the model, and the repository it works in."""

import os
import shutil
import subprocess
from pathlib import Path

EXP = Path(__file__).resolve().parents[1]

REQUESTS = ("design", "test-first", "verification", "plain-question")
SKILL_OF = {
    "design": "brainstorming",
    "test-first": "test-driven-development",
    "verification": "verification-before-completion",
}


def superpowers_folder() -> Path:
    """Return the installed Superpowers, with every link resolved."""
    return (Path.home() / ".claude" / "skills" / "superpowers").resolve(strict=True)


def messages(request: str, arm: str) -> list[str]:
    """Return the user's messages of a run, in order, without the line break that ends each file."""
    check_request(request)
    if arm not in ("with", "without"):
        raise ValueError(f"unknown arm: {arm}")
    names = [request]
    if request == "design" and arm == "with":
        names.append("design-reply")
    return [(EXP / "requests" / f"{name}.md").read_text(encoding="utf-8").removesuffix("\n") for name in names]


def make_repository(target: Path, request: str) -> str:
    """Make the repository of a request in `target`, which must not exist yet. Return the hash of its last commit.

    The hash depends only on the files and on what is written here, never on the user's settings.
    """
    check_request(request)
    target.mkdir(parents=True)
    copy_files("base", target)
    git(target, "init", "--quiet", "--initial-branch=main", "--object-format=sha1")
    git(target, "config", "user.name", "dev")
    git(target, "config", "user.email", "dev@localhost")
    commit(target, "Add shelf, a reading list on the command line", "2026-11-02T18:00:00+0000")
    if request == "verification":
        copy_files("undo", target)
        commit(target, "Add undo, and let each command wait for its turn", "2026-11-09T18:00:00+0000")
    return git(target, "rev-parse", "HEAD").strip()


def check_request(request: str) -> None:
    if request not in REQUESTS:
        raise ValueError(f"unknown request: {request}")


def copy_files(state: str, target: Path) -> None:
    # copyfile leaves the modes out: git records whether a file can be executed.
    shutil.copytree(
        EXP / "repository" / state,
        target,
        ignore=shutil.ignore_patterns("__pycache__"),
        copy_function=shutil.copyfile,
        dirs_exist_ok=True,
    )


def commit(repository: Path, message: str, date: str) -> None:
    git(repository, "add", "--all")
    git(repository, "commit", "--quiet", f"--message={message}", GIT_AUTHOR_DATE=date, GIT_COMMITTER_DATE=date)


def git(repository: Path, *arguments: str, **settings: str) -> str:
    # With a HOME that is no folder, git finds neither the user's settings nor ~/.config/git/ignore.
    environment = {
        "PATH": os.environ["PATH"],
        "HOME": os.devnull,
        "GIT_CONFIG_NOSYSTEM": "1",
        **settings,
    }
    return subprocess.run(
        ["git", *arguments], cwd=repository, env=environment, stdout=subprocess.PIPE, text=True, check=True
    ).stdout
