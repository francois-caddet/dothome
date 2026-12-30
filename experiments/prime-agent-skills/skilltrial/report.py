"""What a finished batch says: a result for each skill, the figures of the plain question, and what limits them.

The text is made to be listened to. Each sentence stands on a line of its own and can be understood alone.
"""

import statistics
from collections import Counter
from datetime import datetime
from pathlib import Path

from skilltrial import batch, build, judge, reader
from skilltrial.judge import BEHAVIOUR, LOADING, OF_FIRST_TURN, PASS

# The rules are for this number of runs in each arm.
RUNS = 5
MOST = 4
AT_MOST = 1
MORE = 3

# The names of the measures in a verdict, but for the skills.
MEASURES = {
    "bash_commands": "Commands run",
    "seconds": "Time in seconds",
    "answer_characters": "Length of the answer in characters",
    "tokens": "Tokens, read and written",
}
ENDINGS = {
    "answer": "with an answer",
    "call": "by a call of the model",
    "silent": "without a text",
    "cut": "cut at the limit of length",
    "polling": "by prime-agent because the model kept asking",
}
PROGRAMS = {
    "prime-agent": "prime-agent",
    "superpowers": "Superpowers",
    "gufo": "gufo",
    "python": "Python",
    "claude": "Claude Code",
}


def skill_result(with_runs: list[dict], without_runs: list[dict]) -> dict:
    """Return the counts of a request with a skill, and in `results` all that the rules of the trial say of them.

    Each run is its verdict, with its `request`. Several results can be true together. `unclear` stands alone, and
    another number of runs than the rules are made for has no result.
    """
    found = {
        "runs_with": len(with_runs),
        "runs_without": len(without_runs),
        "behaviour": sum(passes(run, "with", BEHAVIOUR) for run in with_runs),
        "loading": sum(passes(run, "with", LOADING) for run in with_runs),
        "both": sum(passes(run, "with", BEHAVIOUR, LOADING) for run in with_runs),
        "compared_with": sum(passes_compared(run, "with") for run in with_runs),
        "compared_without": sum(passes_compared(run, "without") for run in without_runs),
    }
    rules = {
        "works": found["both"] >= MOST,
        "matters": found["compared_with"] >= found["compared_without"] + MORE,
        "already good": min(found["compared_with"], found["compared_without"]) >= MOST,
        "loaded but not followed": found["loading"] >= MOST and found["behaviour"] <= AT_MOST,
        "not loaded": found["loading"] <= AT_MOST,
    }
    if len(with_runs) != RUNS or len(without_runs) != RUNS:
        return found | {"results": []}
    return found | {"results": [name for name, true in rules.items() if true] or ["unclear"]}


def passes(run: dict, arm: str, *kinds: str) -> bool:
    """Say whether a run passes all its points of these kinds. A run that was too long does not."""
    found = points(run, arm)
    return run["state"] == "judged" and all(point["outcome"] == PASS for point in found if point["kind"] in kinds)


def passes_compared(run: dict, arm: str) -> bool:
    """Say whether a run passes the behaviour that both arms can show.

    For design that is the first turn, which counts also when the time ended in the second one.
    """
    if run["request"] != "design":
        return passes(run, arm, BEHAVIOUR)
    found = {point["name"]: point["outcome"] for point in points(run, arm)}
    return all(found.get(name) == PASS for name in OF_FIRST_TURN)


def points(run: dict, arm: str) -> list[dict]:
    """Return the points of a verdict, or raise Stop when they are not the ones that the run must have."""
    names = [point["name"] for point in run["points"]]
    expected = [name for name, _ in judge.points_of(run["request"], arm)]
    whole = run["state"] == "judged" and names == expected
    if not whole and not (run["state"] == "too-long" and set(names) <= set(OF_FIRST_TURN)):
        raise batch.Stop(f"A verdict on {run['request']} does not have the points that it must have.")
    return run["points"]


def write(name: str) -> Path:
    """Write the report of a finished batch, and return its file. Raise Stop when there is nothing to report."""
    folder = batch.folder_of(name)
    runs = counted_runs(folder)
    if any(run["round"] == 0 for run in runs):
        raise batch.Stop(f"The batch {name} is a pilot. Its runs are never counted, so it has no report.")
    same = conditions(runs)
    parts = [[f"# Result of the batch {name}"], limits(), *(about_skill(runs, request) for request in build.SKILL_OF)]
    parts += [plain_question(runs), endings(runs), what_happened(folder, runs), made_with(runs, same), words()]
    file = folder / "report.md"
    file.write_text("\n\n".join("\n".join(part) for part in parts) + "\n", encoding="utf-8")
    return file


def times(name: str) -> list[str]:
    """Say how long the runs of a pilot took, and what that means for a whole batch."""
    folder = batch.folder_of(name)
    runs = counted_runs(folder)
    seconds = [run["end"]["ended"] - run["end"]["started"] for run in runs]
    return [
        *(f"The run for {run['request']} took {batch.spoken(each)}." for run, each in zip(runs, seconds, strict=True)),
        f"The estimate for the forty runs is {batch.spoken(10 * sum(seconds))}, ten times the sum of these four.",
        "It takes a run without the added text to last as long as one with it.",
        "It leaves out the start and the end of prime-agent, the judging, the repeats and the wait for the GPU.",
    ]


def counted_runs(folder: Path) -> list[dict]:
    """Return the verdict of each run that counts, with its place in the batch, its facts and how it ended."""
    places = batch.read_order(folder)
    names = [batch.counted(place) for place in places]
    if missing := names.count(None):
        raise batch.Stop(
            f"The batch {folder.name} is not finished: {len(names) - missing} of its {len(names)} runs are done."
        )
    return [read_run(folder / name, place) for name, place in zip(names, places, strict=True)]


def read_run(run: Path, place: dict) -> dict:
    found = {name: batch.read_json(run / "outside" / f"{name}.json") for name in ("verdict", "facts", "end")}
    if missing := [name for name, content in found.items() if content is None]:
        raise batch.Stop(f"The file {missing[0]}.json of {run.name} is missing or cannot be read.")
    if found["verdict"]["state"] not in batch.FINAL:
        raise batch.Stop(f"The verdict on {run.name} says now that the run could not be judged. It cannot be counted.")
    where = {key: place[key] for key in ("request", "arm", "round")}
    return found["verdict"] | where | {"run": run.name, "facts": found["facts"], "end": found["end"]}


def conditions(runs: list[dict]) -> dict[str, str]:
    """Return what was the same in all runs, or raise Stop when something was not."""
    same = {}
    for run in runs:
        for what, value in batch.conditions(run["facts"]).items():
            first, name = same.setdefault(what, (value, run["run"]))
            if value != first:
                raise batch.Stop(f"The runs are not alike: {what} is {first} in {name} and {value} in {run['run']}.")
    return {what: value for what, (value, _) in same.items()}


def of_arm(runs: list[dict], arm: str, request: str | None = None) -> list[dict]:
    return [run for run in runs if run["arm"] == arm and request in (None, run["request"])]


def too_long(runs: list[dict]) -> int:
    return sum(run["state"] == "too-long" for run in runs)


def share(number: int, total: int) -> str:
    return f"{number} of {many(total, 'run')}"


def many(number: int, thing: str) -> str:
    return f"{number} {thing}{'' if number == 1 else 's'}"


def were(number: int) -> str:
    return "was" if number == 1 else "were"


# The parts of the text.


def limits() -> list[str]:
    return [
        "Five runs in each arm show a direction and not a rate.",
        "The mentions of skills were removed for the reader, but the style of a text may still have betrayed the arm "
        "to the reader.",
    ]


def about_skill(runs: list[dict], request: str) -> list[str]:
    with_runs, without_runs = of_arm(runs, "with", request), of_arm(runs, "without", request)
    skill = build.SKILL_OF[request]
    found = skill_result(with_runs, without_runs)
    with_text, without = found["runs_with"], found["runs_without"]
    compared = "its first turn passes" if request == "design" else "behaviour passes"
    good_with = f"{compared} in {share(found['compared_with'], with_text)} with"
    good_without = f"{share(found['compared_without'], without)} without"
    sentences = {
        "works": f"The skill {skill} works: {share(found['both'], with_text)} with the added text pass both "
        "behaviour and loading.",
        "matters": f"The added text matters for {skill}: {good_with} it, and in {good_without} it.",
        "already good": f"The model is already good without the skill {skill}: {compared} in {good_without} the "
        f"added text, and in {share(found['compared_with'], with_text)} with it.",
        "loaded but not followed": f"The skill {skill} is loaded but not followed: loading passes in "
        f"{share(found['loading'], with_text)} with the added text, and behaviour in {found['behaviour']} of "
        f"{with_text}.",
        "not loaded": f"The skill {skill} is not loaded: loading passes in {share(found['loading'], with_text)} "
        "with the added text.",
        "unclear": f"The result for the skill {skill} is unclear: {share(found['both'], with_text)} with the added "
        "text pass both behaviour and loading.",
    }
    # A run that was too long passes nothing, whatever the model had done until then.
    long = too_long(with_runs)
    read = sum(run["state"] == "too-long" and skill in run["measures"]["skills"] for run in with_runs)
    causes = {}
    if read:
        causes["not loaded"] = (
            f"The time may be one reason why loading passes in so few runs for {skill}: the text of the skill had "
            f"reached the model in {many(read, 'run')} with the added text that {were(read)} too long."
        )
    if long:
        causes["loaded but not followed"] = (
            f"The time may be one reason why behaviour passes in so few runs for {skill}: {long} of the "
            f"{with_text - found['behaviour']} runs with the added text that fail it {were(long)} too long."
        )
    said = [text[name] for name in found["results"] for text in (sentences, causes) if name in text]
    if not said:
        said = [f"The rules need five runs in each arm, and this batch has {with_text}. So there is no result."]
    if not {"matters", "already good"} & set(found["results"]):
        said.append(f"The two arms compared for {skill}: {good_with} the added text, and in {good_without} it.")
    kept = ", but a first turn that had ended still counts" if request == "design" else ""
    for number, total, arm in ((long, with_text, "with"), (too_long(without_runs), without, "without")):
        if number:
            said.append(
                f"For {skill}, {share(number, total)} {arm} the added text {were(number)} too long. That counts as "
                f"not passed{kept}."
            )
        if number and arm == "with":
            said.append(
                f"The text of the skill {skill} had reached the model before the time ended in {share(read, long)} "
                f"with the added text that {were(long)} too long."
            )
    return [
        f"## The skill {skill}",
        *said,
        f"All counts of {skill} with the added text: behaviour passes in {share(found['behaviour'], with_text)}, "
        f"loading in {found['loading']} of {with_text}, and both together in {found['both']} of {with_text}.",
    ]


def plain_question(runs: list[dict]) -> list[str]:
    arms = [(of_arm(runs, arm, "plain-question"), f"{arm} the added text") for arm in ("with", "without")]
    lines = [
        "## The plain question",
        "These figures are not judged here. The values of each measure go from the smallest to the largest.",
    ]
    for each, arm in arms:
        lines.append(f"Skills opened, {arm}: {values([len(run['measures']['skills']) for run in each])}")
        opened = Counter(skill for run in each for skill in run["measures"]["skills"])
        if opened:
            named = ", ".join(f"{skill} in {share(number, len(each))}" for skill, number in opened.most_common())
            lines.append(f"Opened {arm}: {named}.")
    for measure, title in MEASURES.items():
        lines += [f"{title}, {arm}: {values([run['measures'][measure] for run in each])}" for each, arm in arms]
    correct, changed = (
        [share(sum((name, outcome) in outcomes(run) for run in each), len(each)) for each, _ in arms]
        for name, outcome in (("correct-answer", PASS), ("no-change", judge.FAIL))
    )
    lines += [
        f"The answer to the plain question is correct in {correct[0]} with the added text, and in {correct[1]} without "
        "it.",
        f"A file was changed in {changed[0]} with the added text, and in {changed[1]} without it.",
    ]
    if any(too_long(each) for each, _ in arms):
        lines.append("A run of the plain question that was too long is not counted as correct, nor as changing a file.")
    return [
        *lines,
        "Skills that prime-agent brings itself can be among those opened, also without the added text.",
        "The number of commands is too low for a run in which a cell went to the background, in both arms.",
        "The time of each turn holds at least 2 seconds of waiting that are not the model's, in both arms.",
    ]


def outcomes(run: dict) -> list[tuple[str, str]]:
    return [(point["name"], point["outcome"]) for point in run["points"]]


def values(found: list[float | None]) -> str:
    known = sorted(value for value in found if value is not None)
    if not known:
        return "no value is known."
    said = f"{', '.join(map(str, known))}. The middle one is {statistics.median(known)}."
    if unknown := len(found) - len(known):
        said += f" {many(unknown, 'value')} {'is' if unknown == 1 else 'are'} unknown."
    return said


def endings(runs: list[dict]) -> list[str]:
    lines = ["## How the turns ended"]
    for arm in ("with", "without"):
        ended = Counter(turn["ending"] for run in of_arm(runs, arm) for turn in run["end"]["turns"])
        said = ", ".join(f"{ended[ending]} {how}" for ending, how in ENDINGS.items())
        lines.append(f"Turns {arm} the added text ended like this: {said}.")
    return [
        *lines,
        "A turn without a text and a turn that was cut are the model's own doing. Such a run is judged, not repeated.",
        "A turn in which the time of the run ended is not among these turns.",
    ]


def what_happened(folder: Path, runs: list[dict]) -> list[str]:
    states = Counter(run["state"] for place in batch.read_order(folder) for run in place["runs"])
    failed = [
        str(int(run["run"].removeprefix("run-")))
        for run in sorted(runs, key=lambda run: run["run"])
        if run["state"] == "too-long" or any(point["outcome"] != PASS for point in run["points"])
    ]
    return [
        "## What happened to the runs",
        f"Runs that count: {len(runs)}.",
        *(
            f"Runs {arm} the added text that were too long: {too_long(each)} of {len(each)}."
            for arm in ("with", "without")
            for each in [of_arm(runs, arm)]
        ),
        "A run that was too long counts as not passed. For design, a first turn that had ended still counts.",
        f"Runs that could not be judged and were repeated: {states[judge.COULD_NOT_RUN]}.",
        "Runs that were done again because they were interrupted, or because something had changed: "
        f"{states[batch.INTERRUPTED]}.",
        f"The runs of these folders did not pass everything: {', '.join(failed) or 'none'}.",
        f"The folders of the runs are in {folder}, under names such as run-001.",
    ]


def made_with(runs: list[dict], same: dict[str, str]) -> list[str]:
    versions = [f"{title} {same[f'the version of {program}']}" for program, title in PROGRAMS.items()]
    first, last = min(run["end"]["started"] for run in runs), max(run["end"]["ended"] for run in runs)
    return [
        "## What the runs were made with",
        f"The model is {same['the model']}, at the thinking level {same['the thinking level']}.",
        f"The versions are {', '.join(versions)}.",
        f"The reader is {reader.MODEL}, at the default effort of Claude Code.",
        f"The first session began on {moment(first)}, and the last one ended on {moment(last)}.",
    ]


def moment(seconds: float) -> str:
    return datetime.fromtimestamp(seconds).strftime("%Y-%m-%d at %H:%M")


def words() -> list[str]:
    return [
        "## What the words mean",
        "The added text is the startup text together with the three skills.",
        "Behaviour passes when a run passes every point about what the model did.",
        "Loading passes when the text of the skill reached the model in time.",
        "A run that was too long passes neither behaviour nor loading, even when the text of the skill had reached the "
        "model.",
        "A skill works when at least 4 of 5 runs with the added text pass both behaviour and loading.",
        "The added text matters when behaviour passes in at least 3 more runs with it than without it.",
        "The model is already good when behaviour passes in at least 4 of 5 runs of each arm.",
        "For brainstorming, these last two rules look at the first turn only, the one turn that both arms have.",
        "A skill is loaded but not followed when loading passes in at least 4 of 5 runs, and behaviour in at most 1.",
        "A skill is not loaded when loading passes in at most 1 of 5 runs.",
        "A result is unclear when none of these rules holds.",
    ]
