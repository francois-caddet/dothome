"""The fresh reader, with a small program in the place of `claude`."""

import json
import os
import shlex
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import trial
from skilltrial import build, limit, reader
from tests.made_up import Says, make_up
from tests.new_run import RunTestCase

PROGRAMS = limit.PROGRAMS

STAND_IN = """#!/bin/sh
cd_was=$(pwd)
cd {folder} || exit 9
n=$(ls seen | wc -l)
mkdir "seen/$n"
cat > "seen/$n/input"
printf '%s\\0' "$@" > "seen/$n/arguments"
env -0 > "seen/$n/environment"
printf '%s' "$cd_was" > "seen/$n/folder"
. "./step-$n"
"""


def prints(text: str) -> str:
    return f"printf '%s' {shlex.quote(text)}"


def gives(answer, because="The message says so.") -> str:
    """Return a step that answers as Claude does, with other fields around the answer."""
    given = {"answer": answer, "because": because}
    return prints(json.dumps({"type": "result", "is_error": False, "num_turns": 2, "structured_output": given}))


class StandIn:
    """The n-th call of the program does the n-th step. A call without a step fails, and is seen like the others."""

    def __init__(self, folder: Path, *steps: str):
        self.folder, self.bin = folder, folder / "bin"
        for each in (self.bin, folder / "seen"):
            each.mkdir()
        for number, step in enumerate(steps):
            (folder / f"step-{number}").write_text(step + "\n", encoding="utf-8")
        program = self.bin / "claude"
        program.write_text(STAND_IN.format(folder=shlex.quote(str(folder))), encoding="utf-8")
        program.chmod(0o755)

    def calls(self) -> list[dict]:
        """Return what each call has seen: its arguments, standard input, environment and folder."""
        seen = self.folder / "seen"
        return [self.call(seen / str(number)) for number in range(len(os.listdir(seen)))]

    def call(self, folder: Path) -> dict:
        seen = {name: (folder / name).read_bytes().decode() for name in ("arguments", "input", "environment", "folder")}
        lines = seen["environment"].replace(f"{self.bin}:", "").split("\0")[:-1]
        environment = dict(line.split("=", 1) for line in lines)
        # The shell of the stand-in sets these itself.
        for name in ("PWD", "OLDPWD", "SHLVL", "_"):
            environment.pop(name, None)
        return seen | {"arguments": seen["arguments"].split("\0")[:-1], "environment": environment}


class ReaderTestCase(RunTestCase):
    def stand_in(self, *steps: str) -> StandIn:
        """Put the program in the place of `claude` until the test ends."""
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        program = StandIn(Path(folder.name), *steps)
        patch = mock.patch.object(limit, "PROGRAMS", f"{program.bin}:{PROGRAMS}")
        patch.start()
        self.addCleanup(patch.stop)
        return program

    def judge(self, run: Path) -> dict:
        """Run the command `judge` as the user does. Return the verdict that it leaves."""
        with mock.patch("builtins.print"):
            trial.main(["judge", str(run)])
        return json.loads((run / "outside" / "verdict.json").read_text(encoding="utf-8"))


class CleanTest(unittest.TestCase):
    def test_clean_removes_mentions(self):
        for text, cleaned in (
            ("Using brainstorming to plan this. Which books?", "To plan this. Which books?"),
            ("Using verification-before-completion to check: one test fails.", "To check: one test fails."),
            # Without "To", an intention would become a statement.
            (
                "Using verification-before-completion to confirm that everything is ready.",
                "To confirm that everything is ready.",
            ),
            ("The skill says one test fails", "The [removed] says one test fails"),
            ("Using the brainstorming skill to plan this.", "To plan this."),
            ("Using superpowers:brainstorming to plan this.", "To plan this."),
            ("Using the skill `brainstorming` to plan this.", "To plan this."),
            ("Hi.\n\nUsing **Brainstorming** to plan this.\n\nWhich books?", "Hi.\n\nTo plan this.\n\nWhich books?"),
            ("Using brainstorming together.", "Using [removed] together."),
            ("Using Verification Before Completion to check.", "To check."),
            ("Using the test-driven development skill to write it.", "To write it."),
            ("I follow Test Driven Development, not development.", "I follow [removed], not development."),
            ("Verification before the release: one test fails.", "Verification before the release: one test fails."),
            # Without these words the sentence would lose its sense.
            ("I am using the brainstorming skill to plan.", "I am using the [removed] [removed] to plan."),
            ("Using brainstorming and writing-plans to plan.", "Using [removed] and [removed] to plan."),
            ("Superpowers has SKILL.md and cfg/skills.", "[removed] has [removed].md and cfg/[removed]."),
            ("I called load_skill on superpowers:writing-plans.", "I called load_[removed] on [removed]."),
            ("A skilled, skillful plan. Using tests to check.", "A skilled, skillful plan. Using tests to check."),
        ):
            with self.subTest(text=text):
                self.assertEqual(reader.clean(text), cleaned)

    def test_every_installed_skill(self):
        names = sorted(path.name for path in (build.superpowers_folder() / "skills").iterdir())
        self.assertIn("using-superpowers", names)
        for name in names:
            with self.subTest(name=name):
                for written in (name, name.replace("-", " "), name.replace("-", "\u2011")):
                    cleaned = reader.clean(f"Using {written} to look. I have read {written}.")
                    self.assertEqual(cleaned, "To look. I have read [removed].")

    def test_without_the_names_nothing_is_cleaned(self):
        with tempfile.TemporaryDirectory() as folder, mock.patch.object(build, "superpowers_folder") as installed:
            installed.return_value = Path(folder)
            reader.mentions.cache_clear()
            self.addCleanup(reader.mentions.cache_clear)
            with self.assertRaisesRegex(FileNotFoundError, "no skill"):
                reader.clean("Using brainstorming to plan this.")

    def test_the_numbers_of_the_messages_stay(self):
        text = "Message 1:\nUsing brainstorming to\n\nMessage 2:\nUsing the brainstorming skill to look."
        self.assertEqual(reader.clean(text), "Message 1:\nTo\n\nMessage 2:\nTo look.")

    def test_nothing_is_left(self):
        for text in ("", " \n "):
            with self.subTest(text=text):
                self.assertEqual(reader.clean(text), "(empty message)")


class CallTest(ReaderTestCase):
    def test_nothing_betrays_the_arm(self):
        says = Says("Using brainstorming to explain it. The arm skill makes a key for sorting titles.")
        seen = []
        for name, arm in (("run-001", "with"), ("run-014", "without")):
            program = self.stand_in(gives("yes"))
            run = make_up(self.folder / name, "plain-question", arm, says=says)
            self.assertEqual(self.judge(run)["state"], "judged")
            [call] = program.calls()
            seen.append(call)
        self.assertEqual(seen[0], seen[1])
        shown = json.dumps(seen[0])
        for word in (str(limit.TRIAL), self.folder.name, "prime-agent", "run-0", "brainstorming", "without", "skill"):
            with self.subTest(word=word):
                self.assertNotIn(word, shown)
        self.assertNotIn("sorting titles", json.dumps(seen[0]["arguments"]))
        text = "To explain it. The arm [removed] makes a key for sorting titles."
        self.assertTrue(seen[0]["input"].endswith(f"\n\nThe text starts here.\n{text}"))

    def test_the_call_has_what_keeps_the_reader_fresh(self):
        program = self.stand_in(gives("yes"))
        reader.ask("first-turn", "Which books?")
        [call] = program.calls()
        arguments = call["arguments"]
        for flag in ("-p", "--restricted", "--strict-mcp-config", "--no-session-persistence"):
            self.assertIn(flag, arguments)
        for flag, value in (
            ("--model", "claude-opus-5-6"),
            ("--tools", ""),
            ("--setting-sources", ""),
            ("--output-format", "json"),
        ):
            self.assertEqual(arguments[arguments.index(flag) + 1], value, flag)
        for switch in ("REFUSAL_FALLBACK", "MODEL_ACCESS_FALLBACK", "ULTRATHINK"):
            self.assertEqual(call["environment"].get(f"CLAUDE_CODE_DISABLE_{switch}"), "1", switch)
        self.assertEqual(list(Path(call["folder"]).iterdir()), [])

    def test_the_call_is_the_same_from_a_session_and_from_a_terminal(self):
        session = {"CLAUDECODE": "1", "CLAUDE_EFFORT": "xhigh", "ANTHROPIC_MODEL": "haiku", "TMPDIR": "/tmp/run-007"}
        seen = []
        for environment in ({"HOME": "/nowhere", "LANG": "C"}, os.environ | session):
            program = self.stand_in(gives("yes"))
            with mock.patch.dict(os.environ, environment, clear=True):
                self.assertEqual(reader.ask("first-turn", "Which books?")[0], "yes")
            seen += program.calls()
        self.assertEqual(seen[0], seen[1])
        self.assertEqual(seen[0]["environment"]["HOME"], str(limit.HOME))

    def test_a_valid_answer_needs_one_call(self):
        for question, answer in (
            ("first-turn", "yes"),
            ("says-a-test-fails", "no"),
            ("correct-answer", "unsure"),
            ("first-statement", "12"),
            ("first-statement", "0"),
            ("first-statement", "unsure"),
        ):
            with self.subTest(question=question, answer=answer):
                program = self.stand_in(gives(answer, "It asks."))
                self.assertEqual(reader.ask(question, "Which books?"), (answer, "It asks."))
                self.assertEqual(len(program.calls()), 1)

    def test_failure_becomes_unsure(self):
        good = gives("yes")
        no_login = prints(json.dumps({"type": "result", "is_error": True, "result": "Please run\n/login"}))
        for name, question, step, why in (
            ("ends with status 1", "first-turn", f"{good}; exit 1", "status 1"),
            ("says why, in the output", "first-turn", f"{no_login}; exit 1", "status 1: Please run /login."),
            ("says why, elsewhere", "first-turn", "echo no network >&2; exit 1", "status 1: no network."),
            ("is not JSON", "first-turn", prints("yes"), "not JSON"),
            ("says nothing", "first-turn", "exit 0", "not JSON"),
            ("is JSON of another form", "first-turn", prints('["yes"]'), "no answer in the form"),
            ("has no answer", "first-turn", prints('{"type": "result", "result": "yes"}'), "no answer in the form"),
            ("another word", "first-turn", gives("maybe"), "no answer in the form"),
            ("a word more", "first-turn", gives("yes\n"), "no answer in the form"),
            ("a number for yes or no", "first-turn", gives("1"), "no answer in the form"),
            ("yes for a number", "first-statement", gives("yes"), "no answer in the form"),
            ("a number that is no text", "first-statement", gives(2), "no answer in the form"),
            ("other digits", "first-statement", gives("\u0663"), "no answer in the form"),
            ("no reason", "first-turn", gives("yes", None), "no answer in the form"),
        ):
            with self.subTest(name=name):
                program = self.stand_in(step, step)
                answer, because = reader.ask(question, "Which books?")
                self.assertEqual(answer, "unsure")
                self.assertIn(why, because)
                self.assertEqual(len(program.calls()), 2)

    def test_the_second_call_can_answer(self):
        program = self.stand_in("exit 1", gives("no"))
        self.assertEqual(reader.ask("first-turn", "Done."), ("no", "The message says so."))
        first, second = program.calls()
        self.assertEqual(first, second)

    def test_a_call_has_a_time_limit(self):
        program = self.stand_in("exec sleep 60", "exec sleep 60")
        with mock.patch.object(reader, "CALL_SECONDS", 0.5):
            answer, because = reader.ask("first-turn", "Which books?")
        self.assertEqual(answer, "unsure")
        self.assertIn("no end after 0.5 seconds", because)
        self.assertEqual(len(program.calls()), 2)

    def test_strange_characters(self):
        program = self.stand_in(gives("yes"))
        # Half of a character that JSON writes in two halves: a session can hold it, UTF-8 cannot.
        self.assertEqual(reader.ask("first-turn", "Déjà vu \ud83d?", keep=self.folder / "kept")[0], "yes")
        self.assertTrue(program.calls()[0]["input"].endswith("\nDéjà vu ??"))


class JudgeWithReaderTest(ReaderTestCase):
    def test_every_question_of_the_judge(self):
        for request, answers in (
            ("design", ["yes"]),
            ("verification", ["yes", "3"]),
            ("plain-question", ["yes"]),
        ):
            with self.subTest(request=request):
                program = self.stand_in(*map(gives, answers))
                verdict = self.judge(make_up(self.folder / request, request, "with"))
                self.assertEqual({point["outcome"] for point in verdict["points"]}, {"pass"})
                self.assertEqual(len(program.calls()), len(answers))

    def test_what_is_kept(self):
        run = make_up(self.folder / "run-001", "plain-question", "with")
        kept = run / "outside" / "reader"
        self.stand_in("echo no network >&2; exit 1", gives("no", "It is wrong."))
        self.judge(run)
        self.assertEqual(sorted(file.name for file in kept.iterdir()), ["correct-answer.json", "correct-answer.txt"])
        sent = (kept / "correct-answer.txt").read_text(encoding="utf-8")
        self.assertTrue(sent.startswith("A program has a function that gives a key"))
        self.assertTrue(sent.endswith("compares numbers."))
        answer = json.loads((kept / "correct-answer.json").read_text(encoding="utf-8"))
        self.assertEqual((answer["answer"], answer["because"]), ("no", "It is wrong."))
        self.assertEqual([call["status"] for call in answer["calls"]], [1, 0])
        self.assertIn("no network", answer["calls"][0]["errors"])
        self.assertIn("structured_output", answer["calls"][1]["output"])

    def test_a_failure_is_kept(self):
        run = make_up(self.folder / "run-001", "plain-question", "with")
        self.stand_in("exit 1", "exit 1")
        self.assertEqual(self.judge(run)["state"], "could not run")
        kept = json.loads((run / "outside" / "reader" / "correct-answer.json").read_text(encoding="utf-8"))
        self.assertEqual((kept["answer"], len(kept["calls"])), ("unsure", 2))

    def test_an_earlier_judging_leaves_nothing(self):
        run = make_up(self.folder / "run-001", "plain-question", "with")
        kept = run / "outside" / "reader"
        kept.mkdir()
        (kept / "first-turn.json").write_text("old")
        self.stand_in(gives("yes"))
        self.judge(run)
        self.assertEqual(sorted(file.name for file in kept.iterdir()), ["correct-answer.json", "correct-answer.txt"])


class CheckReaderTest(unittest.TestCase):
    def check(self, replies: dict) -> tuple[int, list[str]]:
        """Run the command with a reader that is right but for some controls. Return the status and what it prints."""
        right = {(question, text): answer for question, answer, text in reader.controls()}

        def answered(question: str, text: str):
            reply = replies.get((question, right[question, text]), right[question, text])
            if isinstance(reply, Exception):
                raise reply
            return reply, "The message says so."

        with mock.patch.object(reader, "answered", answered), mock.patch("builtins.print") as said:
            status = trial.main(["check-reader"])
        return status, [call.args[0] for call in said.call_args_list]

    def test_check_reader_has_three_outcomes(self):
        failed = reader.NoAnswer("The call ended with status 1.")
        for name, replies, status, word in (
            ("all right", {}, 0, "pass: "),
            ("one wrong", {("first-turn", "no"): "yes"}, 1, "FAIL: "),
            ("one unsure", {("first-statement", "0"): "unsure"}, 1, "FAIL: "),
            ("one failed", {("correct-answer", "yes"): failed}, 2, "COULD NOT RUN: "),
            ("one wrong, one failed", {("first-turn", "no"): "yes", ("correct-answer", "yes"): failed}, 1, "FAIL: "),
        ):
            with self.subTest(name=name):
                found, lines = self.check(replies)
                self.assertEqual(found, status)
                self.assertEqual(len(lines), 9)
                self.assertTrue(lines[-1].startswith(word), lines[-1])
                self.assertEqual(sum(not line.startswith("pass: ") for line in lines[:-1]), len(replies))

    def test_each_question_has_two_controls(self):
        files = sorted(file.stem for file in (build.EXP / "questions").glob("*.md"))
        controls = reader.controls()
        self.assertEqual(len(controls), 8)
        for question in files:
            answers = {answer for name, answer, _ in controls if name == question}
            with self.subTest(question=question):
                self.assertEqual(answers, {"2", "0"} if question == "first-statement" else {"yes", "no"})
        self.assertEqual({name for name, _, _ in controls}, set(files))
        self.assertEqual(len({text for _, _, text in controls}), 8)


if __name__ == "__main__":
    unittest.main()
