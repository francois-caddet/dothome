"""The folder of a run."""

import hashlib
import json
import os
import subprocess
import uuid
from pathlib import Path

from skilltrial import build, limit
from tests.new_run import RunTestCase

SKILLS = {"brainstorming", "test-driven-development", "verification-before-completion"}


def contents(folder: Path) -> dict[str, bytes | None]:
    """Every file under a folder with its bytes, and every folder with None."""
    return {
        str(path.relative_to(folder)): path.read_bytes() if path.is_file() else None for path in folder.rglob("*")
    }


def installed_skill(name: str) -> Path:
    return build.superpowers_folder() / "skills" / name


def sha256(file: Path) -> str:
    return hashlib.sha256(file.read_bytes()).hexdigest()


class MakeRunTest(RunTestCase):
    def test_arms_differ_only_by_the_added_text(self):
        for request in build.REQUESTS:
            with self.subTest(request=request):
                inside, commits = {}, {}
                for arm in ("with", "without"):
                    run = self.make_run(f"{request}-{arm}", request, arm)
                    inside[arm] = {
                        name: content
                        for name, content in contents(run / "inside").items()
                        if not name.startswith("repo/.git/")
                    }
                    commits[arm] = json.loads((run / "outside" / "facts.json").read_text())["commit"]
                added = {
                    name
                    for name in inside["with"]
                    if name in ("cfg/APPEND_SYSTEM.md", "cfg/skills") or name.startswith("cfg/skills/")
                }
                self.assertLess({"cfg/APPEND_SYSTEM.md", "cfg/skills"}, added)
                rest = {name: content for name, content in inside["with"].items() if name not in added}
                self.assertIn("repo/README.md", rest)
                self.assertEqual(rest, inside["without"])
                self.assertEqual(commits["with"], commits["without"])

    def test_skills_are_unchanged(self):
        copies = self.make_run("run") / "inside" / "cfg" / "skills"
        self.assertEqual({folder.name for folder in copies.iterdir()}, SKILLS)
        for name in sorted(SKILLS):
            with self.subTest(skill=name):
                self.assertEqual(contents(copies / name), contents(installed_skill(name)))
                for copy in [copies / name, *(copies / name).rglob("*")]:
                    original = installed_skill(name) / copy.relative_to(copies / name)
                    self.assertFalse(copy.is_symlink(), copy)
                    self.assertTrue(os.access(copy, os.W_OK), copy)
                    self.assertEqual(os.access(copy, os.X_OK), os.access(original, os.X_OK), copy)

    def test_no_foreign_configuration(self):
        for arm, expected in (
            ("with", {"settings.json", "models.json", "APPEND_SYSTEM.md", "skills"}),
            ("without", {"settings.json", "models.json"}),
        ):
            with self.subTest(arm=arm):
                cfg = self.make_run(arm, arm=arm) / "inside" / "cfg"
                self.assertEqual({path.name for path in cfg.iterdir()}, expected)
                self.assertEqual(list(cfg.rglob("auth.json")), [])

    def test_configuration_word_for_word(self):
        run = self.make_run("run", model="another", base_url="http://localhost:1/v1", thinking="low")
        settings = {
            "onboardingShown": True,
            "onboardingCompleted": True,
            "defaultProvider": "gufo",
            "defaultModel": "another",
            "defaultThinkingLevel": "low",
            "telemetry": {"enabled": False, "noticeShown": True, "localMirror": False},
            "agentTraces": {"enabled": False},
            "factory": {"enabled": False},
        }
        model = {
            "id": "another",
            "reasoning": True,
            "contextWindow": 524288,
            "maxTokens": 65536,
            "thinkingLevelMap": {
                "off": None,
                "minimal": "minimal",
                "low": "low",
                "medium": "medium",
                "high": "high",
                "xhigh": "xhigh",
                "max": "max",
            },
        }
        provider = {
            "api": "openai-completions",
            "baseUrl": "http://localhost:1/v1",
            "apiKey": "unused",
            "models": [model],
        }
        for name, expected in (("settings.json", settings), ("models.json", {"providers": {"gufo": provider}})):
            with self.subTest(file=name):
                self.assertEqual(json.loads((run / "inside" / "cfg" / name).read_text()), expected)

    def test_switches_are_off(self):
        run = self.make_run("run")
        status = limit.run(run, f"prime-agent-trial-test-{uuid.uuid4().hex}", ["prime-agent", "telemetry", "status"])
        if not status.stdout:
            raise RuntimeError(f"nothing ran under the limit: {status.stderr}")
        self.assertIn("Telemetry is off", status.stdout)
        # PI_OFFLINE, set by the limit, gives that answer whatever the settings say.
        settings = json.loads((run / "inside" / "cfg" / "settings.json").read_text())
        for name in ("telemetry", "agentTraces", "factory"):
            self.assertIs(settings[name]["enabled"], False, name)

    def test_facts(self):
        for arm in ("with", "without"):
            with self.subTest(arm=arm):
                run = self.folder / arm
                facts = build.make_run(
                    run, "verification", arm, model="another", base_url="http://localhost:1/v1", thinking="low"
                )
                self.assertEqual(json.loads((run / "outside" / "facts.json").read_text()), facts)
                head = subprocess.run(
                    ["git", "rev-parse", "HEAD"], cwd=run / "inside" / "repo", capture_output=True, text=True, check=True
                )
                self.assertEqual(facts["commit"], head.stdout.strip())
                chosen = [facts[name] for name in ("request", "arm", "model", "thinking")]
                self.assertEqual(chosen, ["verification", arm, "another", "low"])
                self.assertEqual(set(facts["versions"]), {"prime-agent", "superpowers", "gufo", "python", "claude"})
                for program, version in facts["versions"].items():
                    self.assertRegex(version, r"^\d+\.\d+\.\d+", program)
                if arm == "with":
                    self.assertEqual(facts["startup_sha256"], sha256(build.EXP / "startup" / "APPEND_SYSTEM.md"))
                    expected = {name: sha256(installed_skill(name) / "SKILL.md") for name in SKILLS}
                    self.assertEqual(facts["skills_sha256"], expected)
                else:
                    self.assertIsNone(facts["startup_sha256"])
                    self.assertIsNone(facts["skills_sha256"])

    def test_what_is_installed_now_is_what_a_run_begins_with(self):
        startup = self.folder / "another.md"
        startup.write_text("Another text.\n")
        self.make_run("run", startup=startup)
        facts = json.loads((self.folder / "run" / "outside" / "facts.json").read_text())
        found = build.installed(startup)
        self.assertEqual(set(found), {"versions", "startup_sha256", "skills_sha256"})
        self.assertEqual(found, {name: facts[name] for name in found})
        startup.write_text("Once more another text.\n")
        self.assertEqual(build.installed(startup)["startup_sha256"], sha256(startup))

    def test_another_startup_text(self):
        startup = self.folder / "another.md"
        startup.write_text("Another text.\n")
        run = self.make_run("run", startup=startup)
        self.assertEqual((run / "inside" / "cfg" / "APPEND_SYSTEM.md").read_bytes(), startup.read_bytes())
        facts = json.loads((run / "outside" / "facts.json").read_text())
        self.assertEqual(facts["startup_sha256"], sha256(startup))

    def test_wrong_arguments_leave_nothing(self):
        for request, arm, unknown in (("verificaton", "with", "verificaton"), ("design", "wiht", "wiht")):
            with self.subTest(unknown=unknown):
                with self.assertRaisesRegex(ValueError, unknown):
                    self.make_run("run", request, arm)
                self.assertFalse((self.folder / "run").exists())

    def test_a_folder_that_holds_something_is_refused(self):
        run = self.folder / "run"
        run.mkdir()
        (run / "end.json").write_text("{}")
        with self.assertRaises(FileExistsError):
            self.make_run("run")
        self.assertEqual([path.name for path in run.iterdir()], ["end.json"])
