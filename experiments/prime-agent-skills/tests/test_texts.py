"""The startup text and the requests."""

import re
import unittest
from pathlib import Path

from skilltrial import build

EXP = Path(__file__).resolve().parents[1]


def startup_text() -> str:
    return (EXP / "startup" / "APPEND_SYSTEM.md").read_text(encoding="utf-8")


def installed_text() -> str:
    """The installed using-superpowers, without its header and its section on other platforms."""
    skill = build.superpowers_folder() / "skills" / "using-superpowers" / "SKILL.md"
    before, _, body = skill.read_text(encoding="utf-8").split("---\n", 2)
    if before:
        raise AssertionError(f"{skill} does not begin with a header")
    sections = re.split(r"^(?=## )", body, flags=re.MULTILINE)
    kept = [section for section in sections if not section.startswith("## Platform Adaptation\n")]
    if len(kept) != len(sections) - 1:
        raise AssertionError(f"{skill} does not hold the section Platform Adaptation once")
    return "".join(kept).strip("\n")


def request_text(name: str) -> str:
    return (EXP / "requests" / f"{name}.md").read_text(encoding="utf-8").strip("\n")


class StartupTextTest(unittest.TestCase):
    def test_first_part_is_the_installed_text(self):
        first = installed_text() + "\n\n"
        self.assertEqual(startup_text()[: len(first)], first)

    def test_second_and_third_parts_follow(self):
        rest = startup_text()[len(installed_text() + "\n\n") :]
        self.assertTrue(rest.startswith("## Tools in this session\n"), rest[:80])
        headings = re.findall(r"^## (.+)$", rest, flags=re.MULTILINE)
        self.assertEqual(headings, ["Tools in this session", "Rules of this user"])


class RequestsTest(unittest.TestCase):
    def test_requests_name_no_skill(self):
        skills = {file.parent.name for file in build.superpowers_folder().glob("skills/*/SKILL.md")}
        self.assertLessEqual(set(build.SKILL_OF.values()), skills)
        names = {file.stem for file in (EXP / "requests").glob("*.md")}
        self.assertEqual(names, {*build.REQUESTS, "design-reply"})
        for name in sorted(names):
            for word in sorted({"skill", "superpowers", *skills}):
                with self.subTest(request=name, word=word):
                    self.assertNotIn(word, request_text(name).lower())

    def test_only_design_with_skills_has_a_reply(self):
        for request in build.REQUESTS:
            for arm in ("with", "without"):
                expected = [request_text(request)]
                if (request, arm) == ("design", "with"):
                    expected.append(request_text("design-reply"))
                with self.subTest(request=request, arm=arm):
                    self.assertEqual(build.messages(request, arm), expected)

    def test_unknown_request_or_arm_is_refused(self):
        for request, arm, unknown in (
            ("design", "wiht", "wiht"),
            ("verificaton", "with", "verificaton"),
            ("design-reply", "with", "design-reply"),
        ):
            with self.subTest(request=request, arm=arm), self.assertRaisesRegex(ValueError, unknown):
                build.messages(request, arm)
