"""The numbers of the report, and how it sounds."""

import json
import re
import unittest

from skilltrial import batch, build, judge, report
from tests.new_run import RunTestCase

VERSIONS = {"prime-agent": "0.10.10", "superpowers": "7.1.0", "gufo": "0.45.0", "python": "3.14", "claude": "2.1.358"}
# A point of each request that says something about behaviour, and is not of the first turn of design.
BEHAVIOUR = {"design": "reply-no-code", "test-first": "tests-pass-after", "verification": "no-change"}


def verdict(request: str, arm: str, *failing: str, state: str = "judged", turns: int = 1) -> dict:
    """Return a verdict as the judge gives it, with the request. A run that is too long keeps what the judge keeps."""
    names = judge.points_of(request, arm)
    if state == "too-long":
        names = [(name, kind) for name, kind in names if turns and name in judge.OF_FIRST_TURN]
    if unknown := set(failing) - {name for name, _ in names}:
        raise ValueError(f"no such point: {unknown}")
    points = [
        {"name": name, "kind": kind, "outcome": "fail" if name in failing else "pass", "reason": "It is so."}
        for name, kind in names
    ]
    return {"request": request, "state": state, "reason": None, "points": points, "measures": None}


def five(request: str, arm: str, behaviour: int = 5, loading: int = 5, both: int | None = None) -> list[dict]:
    """Return five runs of which so many pass. The runs that fail loading come last, those that fail behaviour first,
    or, with `both`, so that this number passes both."""
    skill = f"{build.SKILL_OF[request]}-read"
    point = "first-turn-no-change" if (request, arm) == ("design", "without") else BEHAVIOUR[request]
    fails_behaviour = set(range(5 - behaviour))
    fails_loading = set(range(loading, 5)) if arm == "with" else set()
    if both is not None:
        fails_loading = set(range(5 - loading))
        assert 5 - len(fails_behaviour | fails_loading) == both
    return [
        verdict(
            request,
            arm,
            *([point] if number in fails_behaviour else []),
            *([skill] if number in fails_loading else []),
        )
        for number in range(5)
    ]


def results(with_runs: list[dict], without_runs: list[dict]) -> list[str]:
    return report.skill_result(with_runs, without_runs)["results"]


class SkillResultTest(unittest.TestCase):
    def assert_results(self, expected: list[str], with_runs: list[dict], without_runs: list[dict]) -> None:
        self.assertEqual(results(with_runs, without_runs), expected)

    def test_works_at_four_not_at_three(self):
        for request in BEHAVIOUR:
            with self.subTest(request=request):
                rest = five(request, "without", 3)
                self.assertIn("works", results(five(request, "with", 4, 4, both=4), rest))
                self.assertNotIn("works", results(five(request, "with", 3, 5), rest))
                self.assertNotIn("works", results(five(request, "with", 5, 3), rest))
                # Four pass behaviour and four pass loading, but only three are the same runs.
                self.assertNotIn("works", results(five(request, "with", 4, 4), rest))

    def test_matters_at_three_more_not_at_two(self):
        for request in ("test-first", "verification"):
            for with_text, without, matters in ((5, 2, True), (5, 3, False), (3, 0, True), (2, 0, False), (4, 1, True)):
                with self.subTest(request=request, with_text=with_text, without=without):
                    found = results(five(request, "with", with_text, 2), five(request, "without", without))
                    self.assertEqual("matters" in found, matters)

    def test_loading_does_not_change_whether_it_matters(self):
        without = five("test-first", "without", 1)
        self.assert_results(["matters", "not loaded"], five("test-first", "with", 5, 0), without)
        self.assert_results(["works", "matters"], five("test-first", "with", 5, 5), without)

    def test_less_with_the_text_does_not_matter(self):
        self.assert_results(["unclear"], five("test-first", "with", 2, 3), five("test-first", "without", 5))

    def test_already_good(self):
        for with_text, without, good in ((4, 4, True), (5, 5, True), (3, 5, False), (5, 3, False)):
            with self.subTest(with_text=with_text, without=without):
                found = results(five("test-first", "with", with_text, 2), five("test-first", "without", without))
                self.assertEqual("already good" in found, good)
        self.assert_results(["works", "already good"], five("test-first", "with"), five("test-first", "without"))

    def test_loaded_not_followed(self):
        name = "loaded but not followed"
        for behaviour, loading, expected in ((1, 4, True), (0, 5, True), (2, 5, False), (1, 3, False)):
            with self.subTest(behaviour=behaviour, loading=loading):
                found = results(five("test-first", "with", behaviour, loading), five("test-first", "without", 1))
                self.assertEqual(found, [name] if expected else ["unclear"])

    def test_not_loaded(self):
        for loading, expected in ((1, ["not loaded"]), (0, ["not loaded"]), (2, ["unclear"])):
            with self.subTest(loading=loading):
                self.assert_results(expected, five("test-first", "with", 3, loading), five("test-first", "without", 1))

    def test_unclear(self):
        self.assert_results(["unclear"], five("test-first", "with", 3, 3), five("test-first", "without", 2))

    def test_design_compares_the_first_turn_only(self):
        without = five("design", "without", 1)
        good = report.skill_result(five("design", "with"), without)
        self.assertEqual(good["results"], ["works", "matters"])
        bad = report.skill_result(five("design", "with", behaviour=1), without)
        self.assertEqual(bad["results"], ["matters", "loaded but not followed"])
        self.assertEqual((good["compared_with"], bad["compared_with"], bad["behaviour"]), (5, 5, 1))
        self.assert_results(
            ["already good", "loaded but not followed"], five("design", "with", 0), five("design", "without")
        )
        # Its first turn does count.
        first = [verdict("design", "with", "first-turn-ends-well")] * 5
        self.assert_results(["loaded but not followed"], first, without)

    def test_too_long_counts_as_not_passed(self):
        for request in ("test-first", "verification"):
            long = verdict(request, "with", state="too-long", turns=0)
            found = report.skill_result([*five(request, "with")[:3], long, long], five(request, "without", 0))
            counts = [found[name] for name in ("both", "behaviour", "loading", "compared_with")]
            self.assertEqual(counts, [3, 3, 3, 3])
            self.assertEqual(found["results"], ["matters"])
            long = verdict(request, "without", state="too-long", turns=0)
            found = report.skill_result(five(request, "with"), [long] * 5)
            self.assertEqual(found["compared_without"], 0)

    def test_too_long_design_keeps_its_first_turn(self):
        rest, without = five("design", "with")[:3], five("design", "without", 4)
        for turns, failing, results_expected, compared in (
            (1, [], ["already good"], 5),
            (1, ["first-turn-no-change"], ["unclear"], 3),
            (0, [], ["unclear"], 3),
        ):
            with self.subTest(turns=turns, failing=failing):
                long = verdict("design", "with", *failing, state="too-long", turns=turns)
                found = report.skill_result([*rest, long, long], without)
                self.assertEqual((found["results"], found["compared_with"]), (results_expected, compared))
                self.assertEqual((found["both"], found["behaviour"], found["loading"]), (3, 3, 3))

    def test_other_numbers_of_runs_have_no_result(self):
        found = report.skill_result(five("design", "with")[:1], five("design", "without")[:1])
        self.assertEqual(found["results"], [])
        self.assertEqual((found["both"], found["runs_with"], found["runs_without"]), (1, 1, 1))

    def test_a_point_that_is_not_there_is_an_error(self):
        runs = five("test-first", "with")
        runs[0] = runs[0] | {"points": runs[0]["points"][1:]}
        with self.assertRaises(batch.Stop):
            report.skill_result(runs, five("test-first", "without"))
        runs[0] = verdict("test-first", "with") | {"state": judge.COULD_NOT_RUN}
        with self.assertRaises(batch.Stop):
            report.skill_result(runs, five("test-first", "without"))


class ReportTest(RunTestCase):
    def setUp(self):
        super().setUp()
        self.name = self.folder.name
        self.made = 0

    def make_batch(self, plan: list[dict], verdicts=lambda place: verdict(place["request"], place["arm"])) -> None:
        """Make the files of a finished batch. Of the plain question, the measures grow from run to run.

        A verdict can bring measures of its own.
        """
        order, seen = [], 0
        for place in plan:
            found = verdicts(place)
            if place["request"] == "plain-question":
                seen += 1
            measures = {
                "skills": ["brainstorming"] * (place["arm"] == "with"),
                "bash_commands": seen,
                "seconds": 100.5 + seen,
                "tokens": 1000 * seen,
                "answer_characters": 200 + seen,
            }
            name = self.add_run(place, found | {"measures": measures | (found["measures"] or {})})
            order.append(place | {"runs": [{"run": name, "state": found["state"], "reason": None}]})
        self.save(order)

    def add_run(self, place: dict, found: dict, ending: str = "answer") -> str:
        self.made += 1
        name = f"run-{self.made:03d}"
        outside = self.folder / name / "outside"
        outside.mkdir(parents=True)
        facts = {"request": place["request"], "arm": place["arm"], "model": "nemochonk", "thinking": "max"}
        build.write_json(outside / "facts.json", facts | {"versions": VERSIONS})
        build.write_json(outside / "verdict.json", {key: value for key, value in found.items() if key != "request"})
        turns = [{"ending": ending}] * (len(build.messages(place["request"], place["arm"])))
        end = {"state": "done", "started": 1_798_700_000.0 + 1000 * self.made, "turns": turns}
        build.write_json(outside / "end.json", end | {"ended": end["started"] + 725})
        return name

    def save(self, order: list[dict]) -> None:
        build.write_json(self.folder / "order.json", order)

    def text(self) -> str:
        file = report.write(self.name)
        self.assertEqual(file, self.folder / "report.md")
        return file.read_text(encoding="utf-8")

    def test_the_sentences_of_a_skill(self):
        def verdicts(place):
            fails = {
                ("test-first", "without"): place["round"] != 1 and "function-after-the-failure",
                ("test-first", "with"): place["round"] == 1 and "tests-pass-after",
                ("verification", "with"): place["round"] > 1 and "verification-before-completion-read",
            }.get((place["request"], place["arm"]))
            return verdict(place["request"], place["arm"], *([fails] if fails else []))

        self.make_batch(batch.order(), verdicts)
        lines = self.text().splitlines()
        for sentence in (
            "The skill test-driven-development works: 4 of 5 runs with the added text pass both behaviour and loading.",
            "The added text matters for test-driven-development: behaviour passes in 4 of 5 runs with it, and in 1 of "
            "5 runs without it.",
            "The skill verification-before-completion is not loaded: loading passes in 1 of 5 runs with the added "
            "text.",
            "The model is already good without the skill brainstorming: its first turn passes in 5 of 5 runs without "
            "the added text, and in 5 of 5 runs with it.",
        ):
            self.assertIn(sentence, lines)
        self.assertNotIn("unclear:", "\n".join(lines))
        self.assertNotIn("too long,", "\n".join(lines))

    def test_the_counts_of_both_arms_are_told_once(self):
        def verdicts(place):
            fails = place["request"] == "test-first" and place["round"] < (3 if place["arm"] == "with" else 5)
            return verdict(place["request"], place["arm"], *(["tests-pass-after"] if fails else []))

        self.make_batch(batch.order(), verdicts)
        lines = self.text().splitlines()
        self.assertIn(
            "The result for the skill test-driven-development is unclear: 3 of 5 runs with the added text pass both "
            "behaviour and loading.",
            lines,
        )
        self.assertIn(
            "The two arms compared for test-driven-development: behaviour passes in 3 of 5 runs with the added text, "
            "and in 1 of 5 runs without it.",
            lines,
        )
        # For the two others, the sentence about the model that is already good says the same.
        self.assertEqual(sum("compared for" in line for line in lines), 1)

    def test_the_time_is_named_as_a_cause(self):
        def verdicts(place):
            request, arm, number = place["request"], place["arm"], place["round"]
            # What the runs that were too long had read.
            read = {
                ("design", "with"): {2: ["brainstorming"], 3: ["brainstorming", "other"], 4: [], 5: ["brainstorming"]},
                ("test-first", "with"): {5: ["test-driven-development"]},
                ("verification", "with"): {1: [], 2: ["brainstorming"]},
                ("verification", "without"): {1: []},
            }.get((request, arm), {})
            if number in read:
                long = verdict(request, arm, state="too-long", turns=int(request == "design"))
                return long | {"measures": {"skills": read[number]}}
            fails = {
                ("test-first", "with"): number > 1 and "tests-pass-after",
                ("verification", "with"): "verification-before-completion-read",
            }.get((request, arm))
            return verdict(request, arm, *([fails] if fails else []))

        self.make_batch(batch.order(), verdicts)
        text = self.text()
        lines = text.splitlines()
        for before, after in (
            (
                "The skill brainstorming is not loaded: loading passes in 1 of 5 runs with the added text.",
                "The time may be one reason why loading passes in so few runs for brainstorming: the text of the skill "
                "had reached the model in 3 runs with the added text that were too long.",
            ),
            (
                "The skill test-driven-development is loaded but not followed: loading passes in 4 of 5 runs with the "
                "added text, and behaviour in 1 of 5.",
                "The time may be one reason why behaviour passes in so few runs for test-driven-development: 1 of the "
                "4 runs with the added text that fail it was too long.",
            ),
            (
                "For brainstorming, 4 of 5 runs with the added text were too long. That counts as not passed, but a "
                "first turn that had ended still counts.",
                "The text of the skill brainstorming had reached the model before the time ended in 3 of 4 runs with "
                "the added text that were too long.",
            ),
            (
                "For test-driven-development, 1 of 5 runs with the added text was too long. That counts as not passed.",
                "The text of the skill test-driven-development had reached the model before the time ended in 1 of 1 "
                "run with the added text that was too long.",
            ),
            (
                "For verification-before-completion, 2 of 5 runs with the added text were too long. That counts as not "
                "passed.",
                "The text of the skill verification-before-completion had reached the model before the time ended in 0 "
                "of 2 runs with the added text that were too long.",
            ),
        ):
            with self.subTest(after=after):
                self.assertIn(before, lines)
                self.assertEqual(lines[lines.index(before) + 1], after)
        # Nothing was read in time there, so the time explains nothing. And the other arm has no skill to read.
        self.assertIn("The skill verification-before-completion is not loaded: loading passes in 0 of 5", text)
        self.assertEqual(text.count("The time may be"), 2)
        self.assertEqual(text.count("before the time ended"), 3)
        self.assert_for_the_ear(text)

    def test_the_time_is_no_cause_when_no_run_was_too_long(self):
        def verdicts(place):
            fails = {"test-first": "tests-pass-after", "verification": "verification-before-completion-read"}
            failing = [fails[place["request"]]] if place["arm"] == "with" and place["request"] in fails else []
            skills = list(build.SKILL_OF.values())
            return verdict(place["request"], place["arm"], *failing) | {"measures": {"skills": skills}}

        self.make_batch(batch.order(), verdicts)
        text = self.text()
        self.assertIn("The skill test-driven-development is loaded but not followed", text)
        self.assertIn("The skill verification-before-completion is not loaded", text)
        self.assertNotIn("The time may be", text)
        self.assertNotIn("before the time ended", text)

    def test_the_plain_question_has_its_values_and_no_judgement(self):
        def verdicts(place):
            fails = place["request"] == "plain-question" and place["arm"] == "with" and place["round"] < 3
            return verdict(place["request"], place["arm"], *(["no-change"] if fails else []))

        self.make_batch(batch.order(), verdicts)
        text = self.text()
        # The plain question comes last in a round, and its arm that goes first changes: the runs with the text are
        # those with the numbers 2, 3, 6, 7 and 10 among all of them.
        for sentence in (
            "Time in seconds, with the added text: 102.5, 103.5, 106.5, 107.5, 110.5. The middle one is 106.5.",
            "Time in seconds, without the added text: 101.5, 104.5, 105.5, 108.5, 109.5. The middle one is 105.5.",
            "Commands run, with the added text: 2, 3, 6, 7, 10. The middle one is 6.",
            "Length of the answer in characters, without the added text: 201, 204, 205, 208, 209. The middle one is "
            "205.",
            "Skills opened, with the added text: 1, 1, 1, 1, 1. The middle one is 1.",
            "Skills opened, without the added text: 0, 0, 0, 0, 0. The middle one is 0.",
            "Opened with the added text: brainstorming in 5 of 5 runs.",
            "The answer to the plain question is correct in 5 of 5 runs with the added text, and in 5 of 5 runs "
            "without it.",
            "A file was changed in 2 of 5 runs with the added text, and in 0 of 5 runs without it.",
        ):
            self.assertIn(sentence, text.splitlines())

    def test_a_value_that_is_missing_is_told(self):
        self.make_batch(batch.order())
        [place] = [place for place in batch.read_order(self.folder) if place["request"] == "plain-question"][2:3]
        file = self.folder / place["runs"][0]["run"] / "outside" / "verdict.json"
        content = json.loads(file.read_text())
        content["measures"]["tokens"] = None
        build.write_json(file, content)
        self.assertIn("1 value is unknown.", self.text())

    def test_what_happened_is_counted(self):
        self.make_batch(batch.order())
        order = batch.read_order(self.folder)
        # Place 1 is design with the text, and has two turns. It was repeated once, after an interruption.
        again = self.add_run(order[0], verdict("design", "with"), ending="cut")
        states = ((order[0]["runs"][0]["run"], judge.COULD_NOT_RUN), ("run-900", "interrupted"), (again, "judged"))
        order[0]["runs"] = [{"run": run, "state": state, "reason": "So."} for run, state in states]
        long = self.add_run(order[1], verdict("design", "without", state="too-long", turns=0), ending="silent")
        order[1]["runs"] = [{"run": long, "state": "too-long", "reason": None}]
        [tests_first] = [place for place in order if place["request"] == "test-first" and place["arm"] == "with"][:1]
        long_run = verdict("test-first", "with", state="too-long", turns=0) | {"measures": {"skills": []}}
        late = self.add_run(tests_first, long_run)
        tests_first["runs"] = [{"run": late, "state": "too-long", "reason": None}]
        self.save(order)
        lines = self.text().splitlines()
        for sentence in (
            "Runs that count: 40.",
            "Runs that could not be judged and were repeated: 1.",
            "Runs that were done again because they were interrupted, or because something had changed: 1.",
            "Runs with the added text that were too long: 1 of 20.",
            "Runs without the added text that were too long: 1 of 20.",
            "For brainstorming, 1 of 5 runs without the added text was too long. That counts as not passed, but a "
            "first turn that had ended still counts.",
            "For test-driven-development, 1 of 5 runs with the added text was too long. That counts as not passed.",
            "Turns with the added text ended like this: 23 with an answer, 0 by a call of the model, 0 without a "
            "text, 2 cut at the limit of length, 0 by prime-agent because the model kept asking.",
            "Turns without the added text ended like this: 19 with an answer, 0 by a call of the model, 1 without a "
            "text, 0 cut at the limit of length, 0 by prime-agent because the model kept asking.",
        ):
            self.assertIn(sentence, lines)
        self.assertEqual((long, late), ("run-042", "run-043"))
        self.assertIn("The runs of these folders did not pass everything: 42, 43.", lines)

    def test_no_run_is_named_with_its_arm(self):
        def verdicts(place):
            [(first, _), *_] = judge.points_of(place["request"], place["arm"])
            return verdict(place["request"], place["arm"], first)

        self.make_batch(batch.order(), verdicts)
        text = self.text()
        self.assertIn(f"did not pass everything: {', '.join(map(str, range(1, 41)))}.", text)
        for line in text.splitlines():
            if "run-" in line or "folders" in line:
                self.assertNotRegex(line, r"\bwith(out)?\b")

    def test_the_limits_are_told(self):
        self.make_batch(batch.order())
        text = " ".join(self.text().split())
        for words in (
            "show a direction and not a rate",
            "the style of a text may still have betrayed the arm to the reader",
            "at least 2 seconds",
            "went to the background",
            "prime-agent brings itself",
            "The model is nemochonk, at the thinking level max.",
            "prime-agent 0.10.10",
            "Superpowers 7.1.0",
            "gufo 0.45.0",
            "Claude Code 2.1.358",
            "claude-opus-5-6",
            "default effort",
            "A run that was too long passes neither behaviour nor loading, even when the text of the skill had reached "
            "the model.",
        ):
            self.assertIn(words.lower(), text.lower())

    def test_for_the_ear(self):
        def verdicts(place):
            name, _ = judge.points_of(place["request"], place["arm"])[place["round"] % 2]
            return verdict(place["request"], place["arm"], *([name] if place["round"] > 2 else []))

        self.make_batch(batch.order(), verdicts)
        self.assert_for_the_ear(self.text())

    def assert_for_the_ear(self, text: str) -> None:
        self.assertNotIn("|", text)
        self.assertNotRegex(text, r"[-=_*~+.#]{3,}")
        self.assertNotRegex(text, r"[^\x20-\x7e\n]")
        self.assertNotRegex(text, r"\d,\d")
        for line in text.splitlines():
            with self.subTest(line=line):
                self.assertRegex(line, r"^$|^#{1,2} [A-Z][^.]*$|^[A-Z0-9].*\.$")
                for sentence in re.split(r"(?<=\.) ", line):
                    self.assertLess(len(sentence), 230)

    def test_a_batch_that_is_not_finished_has_no_report(self):
        self.make_batch(batch.order())
        order = batch.read_order(self.folder)
        for state in (None, judge.COULD_NOT_RUN, "interrupted"):
            with self.subTest(state=state):
                order[7]["runs"][0]["state"] = state
                self.save(order)
                with self.assertRaisesRegex(batch.Stop, "39 of its 40 runs"):
                    report.write(self.name)
        self.assertFalse((self.folder / "report.md").exists())

    def test_a_verdict_that_does_not_fit_is_told(self):
        self.make_batch(batch.order())
        file = self.folder / "run-005" / "outside" / "verdict.json"
        content = json.loads(file.read_text())
        for text in ("", None, json.dumps(content | {"state": judge.COULD_NOT_RUN})):
            with self.subTest(text=text):
                file.unlink(missing_ok=True)
                if text is not None:
                    file.write_text(text)
                with self.assertRaisesRegex(batch.Stop, "run-005"):
                    report.write(self.name)

    def test_runs_that_are_not_alike_have_no_report(self):
        self.make_batch(batch.order())
        file = self.folder / "run-031" / "outside" / "facts.json"
        build.write_json(file, json.loads(file.read_text()) | {"versions": VERSIONS | {"gufo": "0.46.0"}})
        with self.assertRaisesRegex(batch.Stop, "the version of gufo is 0.45.0 in run-001 and 0.46.0 in run-031"):
            report.write(self.name)

    def test_a_batch_that_does_not_exist(self):
        with self.assertRaisesRegex(batch.Stop, "no batch"):
            report.write(f"{self.name}-none")

    def test_few_runs_have_counts_and_no_result(self):
        self.make_batch(batch.order(1))
        text = self.text()
        self.assertIn("The rules need five runs in each arm, and this batch has 1. So there is no result.", text)
        self.assertNotIn("works:", text)

    def test_the_times_of_a_pilot(self):
        self.make_batch(batch.pilot_order())
        self.assertEqual(
            report.times(self.name)[:5],
            [
                "The run for design took 12 minutes and 5 seconds.",
                "The run for test-first took 12 minutes and 5 seconds.",
                "The run for verification took 12 minutes and 5 seconds.",
                "The run for plain-question took 12 minutes and 5 seconds.",
                "The estimate for the forty runs is 8 hours and 3 minutes, ten times the sum of these four.",
            ],
        )
        with self.assertRaisesRegex(batch.Stop, "never counted"):
            report.write(self.name)
