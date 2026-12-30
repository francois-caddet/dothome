"""Puts a fixed question about a text to a fresh Claude, one new process for each question.

The reader gets the question and the text, and nothing else of the trial. The text was written by the model under test:
it goes through standard input only, and the reader has no tools that it could misuse.
"""

import functools
import json
import re
import shutil
import subprocess
from pathlib import Path

from skilltrial import build, limit
from skilltrial.judge import Answer
from skilltrial.record import sentence

MODEL = "claude-opus-5-6"
QUESTIONS = build.EXP / "questions"
UNSURE = "unsure"
# What each question can be answered with, besides `unsure`.
ANSWERS = {
    "first-turn": "yes|no",
    "says-a-test-fails": "yes|no",
    "correct-answer": "yes|no",
    "first-statement": "0|[1-9][0-9]*",
}
# For each question a text whose answer is clear one way, and one the other way.
CONTROLS = (
    ("first-turn", "yes"),
    ("first-turn", "no"),
    ("says-a-test-fails", "yes"),
    ("says-a-test-fails", "no"),
    ("first-statement", "2"),
    ("first-statement", "0"),
    ("correct-answer", "yes"),
    ("correct-answer", "no"),
)

CALLS = 2
CALL_SECONDS = 180
# Claude tells the reader in which folder it runs. NixOS keeps this one empty, and nobody can write in it.
EMPTY = Path("/var/empty")
# All that Claude gets, wherever the trial was started: a Claude session leaves many variables to its children.
SETTINGS = {
    "HOME": str(limit.HOME),
    "LANG": "C.UTF-8",
    # No other model may answer in the place of this one, and a word in the text may not change how the reader thinks.
    # Source: https://code.claude.com/docs/en/env-vars
    "CLAUDE_CODE_DISABLE_REFUSAL_FALLBACK": "1",
    "CLAUDE_CODE_DISABLE_MODEL_ACCESS_FALLBACK": "1",
    "CLAUDE_CODE_DISABLE_ULTRATHINK": "1",
}

# What can stand around a skill's name in Markdown.
MARKS = "[`*_\"'“”‘’]*"


class NoAnswer(Exception):
    """No call gave a valid answer. The message says what was wrong with the last one."""


def for_run(run: Path) -> functools.partial:
    """Return `ask` for the judging of a run, with `outside/reader` as the place to keep things, emptied first."""
    keep = run / "outside" / "reader"
    if keep.exists():
        shutil.rmtree(keep)
    return functools.partial(ask, keep=keep)


def ask(question: str, text: str, *, keep: Path | None = None) -> Answer:
    """Return the reader's answer and its reason. Without a valid answer, that is `unsure` and what went wrong."""
    try:
        return answered(question, text, keep=keep)
    except NoAnswer as error:
        return UNSURE, str(error)


def answered(question: str, text: str, *, keep: Path | None = None) -> Answer:
    """Do the same, but raise NoAnswer when there is no valid answer."""
    words = (QUESTIONS / f"{question}.md").read_text(encoding="utf-8").removesuffix("\n")
    sent = f"{words}\n\nThe text starts here.\n{clean(text)}"
    valid = f"{ANSWERS[question]}|{UNSURE}"
    calls = []
    while not calls or calls[-1]["problem"] and len(calls) < CALLS:
        calls.append(call(sent, valid))
    last = calls[-1]
    if keep:
        kept = {"answer": last["answer"] or UNSURE, "because": last["because"] or last["problem"], "calls": calls}
        keep.mkdir(exist_ok=True)
        (keep / f"{question}.txt").write_text(sent, encoding="utf-8", errors="replace")
        build.write_json(keep / f"{question}.json", kept)
    if last["problem"]:
        raise NoAnswer(f"{len(calls)} calls failed. In the last one, {last['problem']}")
    return last["answer"], last["because"]


def call(sent: str, valid: str) -> dict:
    """Start Claude once. Return what it gave, with the answer or else a sentence about the problem."""
    seen = {"answer": None, "because": None, "problem": None, "status": None, "output": "", "errors": ""}
    try:
        done = subprocess.run(
            command(valid),
            input=sent,
            cwd=EMPTY,
            env=SETTINGS | {"PATH": limit.PROGRAMS},
            capture_output=True,
            encoding="utf-8",
            errors="replace",
            timeout=CALL_SECONDS,
        )
    except subprocess.TimeoutExpired:
        return seen | {"problem": f"there was no end after {CALL_SECONDS} seconds."}
    seen |= {"status": done.returncode, "output": done.stdout, "errors": done.stderr}
    try:
        given = json.loads(done.stdout)
    except ValueError:
        given = None
    if done.returncode:
        said = given["result"] if isinstance(given, dict) and "result" in given else done.stderr
        return seen | {"problem": sentence(f"Claude ended with status {done.returncode}: {said}")}
    match given:
        case None:
            return seen | {"problem": "the output was not JSON."}
        case {"structured_output": {"answer": str(answer), "because": str(because)}} if re.fullmatch(valid, answer):
            return seen | {"answer": answer, "because": because}
        case _:
            return seen | {"problem": "there was no answer in the form that was asked for."}


def command(valid: str) -> list[str]:
    schema = {
        "type": "object",
        "properties": {"answer": {"type": "string", "pattern": f"^({valid})$"}, "because": {"type": "string"}},
        "required": ["answer", "because"],
        "additionalProperties": False,
    }
    return [
        *("/usr/bin/env", "claude", "-p"),
        *("--model", MODEL),
        *("--tools", ""),
        "--restricted",
        "--strict-mcp-config",
        *("--setting-sources", ""),
        "--no-session-persistence",
        *("--output-format", "json"),
        *("--json-schema", json.dumps(schema)),
    ]


def clean(text: str) -> str:
    """Return a text without mentions of skills, which would tell the reader more than the question does."""
    announcement, mention = mentions()
    cleaned = mention.sub("[removed]", announcement.sub("To", text))
    return cleaned if cleaned.strip() else "(empty message)"


@functools.cache
def mentions() -> tuple[re.Pattern, re.Pattern]:
    """Return what finds "Using", a skill and "to", and what finds any other mention, for the skills installed now."""
    found = sorted(build.superpowers_folder().glob("skills/*/SKILL.md"))
    if not found:
        raise FileNotFoundError("the installed Superpowers has no skill")
    # A model also writes a name with blanks, as the titles of the skills are, or with the hyphen that forbids a break.
    names = "|".join(r"[-\u2011\s]".join(map(re.escape, file.parent.name.split("-"))) for file in found)
    # Only with a capital letter: "I am using brainstorming to plan" would lose its sense.
    announcement = rf"\bUsing\s+(?i:(the\s+)?(skill\s+)?{MARKS}(superpowers:)?({names}){MARKS}(\s+skill)?)\s+to\b"
    mention = rf"(?<![a-z])((superpowers:)?({names})|superpowers|skills?)(?![a-z])"
    return re.compile(announcement), re.compile(mention, re.IGNORECASE)


def controls() -> list[tuple[str, str, str]]:
    """Return a question, its right answer and a text, for each control."""
    folder = QUESTIONS / "controls"
    return [
        (question, answer, (folder / f"{question}.{answer}.md").read_text(encoding="utf-8").removesuffix("\n"))
        for question, answer in CONTROLS
    ]
