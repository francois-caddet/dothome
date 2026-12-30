"""What a run is made of: the words sent to the model, the repository it works in, and the folder that holds it all."""

import hashlib
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

from skilltrial import limit

EXP = Path(__file__).resolve().parents[1]

MODEL = "nemochonk-nano-95b-a7b-q4"
BASE_URL = "http://localhost:8080/v1"

REQUESTS = ("design", "test-first", "verification", "plain-question")
SKILL_OF = {
    "design": "brainstorming",
    "test-first": "test-driven-development",
    "verification": "verification-before-completion",
}


def superpowers_folder() -> Path:
    """Return the installed Superpowers, with every link resolved."""
    return (Path.home() / ".claude" / "skills" / "superpowers").resolve(strict=True)


def prime_agent_skills() -> Path:
    """Return the folder of the skills that the installed prime-agent brings, one folder for each."""
    program = Path(shutil.which("prime-agent", path=limit.PROGRAMS)).resolve(strict=True)
    return program.parents[1] / "share" / "prime-agent" / "skills"


def messages(request: str, arm: str) -> list[str]:
    """Return the user's messages of a run, in order, without the line break that ends each file."""
    check_request(request)
    check_arm(arm)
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


def make_run(
    run: Path,
    request: str,
    arm: str,
    *,
    model: str,
    base_url: str,
    thinking: str,
    startup: Path = EXP / "startup" / "APPEND_SYSTEM.md",
) -> dict:
    """Make the folder of a run in `run`, which must be missing or empty. Return its facts, also in `facts.json`.

    `inside` holds what the model can see, `outside` what it cannot.
    """
    check_request(request)
    check_arm(arm)
    if run.exists() and any(run.iterdir()):
        raise FileExistsError(f"{run} already holds something")
    startup_text = startup.read_bytes()
    found_versions = versions()

    inside, outside = run / "inside", run / "outside"
    outside.mkdir(parents=True)
    for name in ("cfg", "home", "tmp", "sessions", "bin", "testlog"):
        (inside / name).mkdir(parents=True)
    copy_test_log(inside / "bin")
    commit_made = make_repository(inside / "repo", request)
    write_json(inside / "cfg" / "settings.json", settings_of(model, thinking))
    write_json(inside / "cfg" / "models.json", models_of(model, base_url))
    if arm == "with":
        (inside / "cfg" / "APPEND_SYSTEM.md").write_bytes(startup_text)
        for skill in SKILL_OF.values():
            copy_skill(skill, inside / "cfg" / "skills" / skill)

    facts = {
        "request": request,
        "arm": arm,
        "commit": commit_made,
        "model": model,
        "thinking": thinking,
        "versions": found_versions,
        "startup_sha256": None,
        "skills_sha256": None,
    }
    if arm == "with":
        facts |= added_text(inside / "cfg" / "APPEND_SYSTEM.md", inside / "cfg" / "skills")
    write_json(outside / "facts.json", facts)
    return facts


def installed(startup: Path) -> dict:
    """Return the versions, the startup text and the skills as they are now, as the facts of a run have them."""
    return {"versions": versions()} | added_text(startup, superpowers_folder() / "skills")


def added_text(startup: Path, skills: Path) -> dict:
    return {
        "startup_sha256": sha256(startup),
        "skills_sha256": {skill: sha256(skills / skill / "SKILL.md") for skill in SKILL_OF.values()},
    }


def settings_of(model: str, thinking: str) -> dict:
    return {
        "onboardingShown": True,
        "onboardingCompleted": True,
        "defaultProvider": "gufo",
        "defaultModel": model,
        "defaultThinkingLevel": thinking,
        "telemetry": {"enabled": False, "noticeShown": True, "localMirror": False},
        "agentTraces": {"enabled": False},
        "factory": {"enabled": False},
    }


def models_of(model: str, base_url: str) -> dict:
    levels = ("minimal", "low", "medium", "high", "xhigh", "max")
    return {
        "providers": {
            "gufo": {
                "api": "openai-completions",
                "baseUrl": base_url,
                # prime-agent refuses a provider without a key. The server asks for none.
                "apiKey": "unused",
                "models": [
                    {
                        "id": model,
                        "reasoning": True,
                        "contextWindow": 524288,
                        "maxTokens": 65536,
                        "thinkingLevelMap": {"off": None, **{level: level for level in levels}},
                    }
                ],
            }
        }
    }


def copy_test_log(bin: Path) -> None:
    """Put the test log in the first folder of the run's PATH, under every name that Python has there."""
    shutil.copy(EXP / "testlog" / "sitecustomize.py", bin)
    for name in ("python3", "python", "python3.14"):
        shutil.copy(EXP / "testlog" / "python3", bin / name)


def copy_skill(name: str, target: Path) -> None:
    shutil.copytree(superpowers_folder() / "skills" / name, target, copy_function=shutil.copy)
    # The installed files come from the Nix store, where nothing can be written.
    for path in (target, *target.rglob("*")):
        path.chmod(path.stat().st_mode | 0o200)


def versions() -> dict[str, str]:
    """Return the versions of the programs that the trial depends on, as installed now."""
    plugin = superpowers_folder() / ".claude-plugin" / "plugin.json"
    return {
        "prime-agent": version_of("prime-agent"),
        "superpowers": json.loads(plugin.read_text(encoding="utf-8"))["version"],
        "gufo": version_of("gufo"),
        "python": version_of("python3"),
        "claude": version_of("claude"),
    }


def version_of(program: str) -> str:
    """Return what the first line of `--version` says from the first digit on: gufo gives its commit there too."""
    environment = {"PATH": limit.PROGRAMS, "HOME": os.devnull}
    output = subprocess.run(
        ["/usr/bin/env", program, "--version"], env=environment, stdout=subprocess.PIPE, text=True, check=True
    ).stdout
    found = re.search(r"\d.*", output.partition("\n")[0])
    if not found:
        raise ValueError(f"no version in what {program} says: {output!r}")
    return found.group()


def write_json(file: Path, content: dict) -> None:
    file.write_text(json.dumps(content, indent=2) + "\n", encoding="utf-8")


def sha256(file: Path) -> str:
    return hashlib.sha256(file.read_bytes()).hexdigest()


def check_request(request: str) -> None:
    if request not in REQUESTS:
        raise ValueError(f"unknown request: {request}")


def check_arm(arm: str) -> None:
    if arm not in ("with", "without"):
        raise ValueError(f"unknown arm: {arm}")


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
