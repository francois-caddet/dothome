#!/usr/bin/env python3
"""Plant defects, one at a time and each in a copy of this experiment, and say which tests turn red.

Usage: plant.py LIST.toml [NAME]... With names, only those defects are planted.

The list has `tests`, the file of tests to run, and one table `[[plant]]` for each defect: its `name`, the `file`, the
text `old` that is replaced by `new`, and, if needed, `tests` for other tests and `only` for a part of them.

It ends with status 0 when each defect turns a test red, 1 when one survives, and 2 when one could not be planted or the
tests are red without any defect.
"""

import re
import shutil
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path

EXP = Path(__file__).resolve().parents[1]
RED, SURVIVED, COULD_NOT_RUN = 0, 1, 2


def main(arguments: list[str], source: Path = EXP) -> int:
    listed = tomllib.loads(Path(arguments[0]).read_text(encoding="utf-8"))
    plants = [plant | {"tests": plant.get("tests", listed["tests"])} for plant in listed["plant"]]
    if names := arguments[1:]:
        if unknown := set(names) - {plant["name"] for plant in plants}:
            print(f"COULD NOT RUN: there is no defect with the name {', '.join(sorted(unknown))}.")
            return COULD_NOT_RUN
        plants = [plant for plant in plants if plant["name"] in names]
    for tests in dict.fromkeys(plant["tests"] for plant in plants):
        ran, red = run_tests(source, tests)
        if not ran or red:
            print(f"COULD NOT RUN: nothing changed, and {len(red)} of {ran} tests of {tests} are red.")
            return COULD_NOT_RUN
        print(f"green: nothing changed. {ran} tests of {tests}.", flush=True)
    return max((planted(source, plant) for plant in plants), default=COULD_NOT_RUN)


def planted(source: Path, plant: dict) -> int:
    """Plant one defect, say in one line what came of it, and return the status for it."""
    name, old = plant["name"], plant["old"]
    if (there := (source / plant["file"]).read_text(encoding="utf-8").count(old)) != 1:
        print(f"COULD NOT RUN: {name}. The text to replace is there {there} times.", flush=True)
        return COULD_NOT_RUN
    ran, red = run_tests(source, plant["tests"], plant)
    if not ran:
        print(f"COULD NOT RUN: {name}. No test ran.", flush=True)
        return COULD_NOT_RUN
    if not red:
        print(f"SURVIVED: {name}. None of {ran} tests is red.", flush=True)
        return SURVIVED
    print(f"red: {name}. {len(red)} of {ran} tests: {', '.join(red)}.", flush=True)
    return RED


def run_tests(source: Path, tests: str, plant: dict | None = None) -> tuple[int, list[str]]:
    """Run tests in a new copy, with a defect if one is given. Return how many ran, and the names of the red ones."""
    with tempfile.TemporaryDirectory(prefix="plant-") as folder:
        copy = Path(folder) / "copy"
        # Without the compiled files: Python takes one for current when the time and the size of its source are equal.
        shutil.copytree(source, copy, ignore=shutil.ignore_patterns("__pycache__"))
        if plant:
            file = copy / plant["file"]
            file.write_text(file.read_text(encoding="utf-8").replace(plant["old"], plant["new"]), encoding="utf-8")
        command = [sys.executable, "-B", "-m", "unittest", "discover", "-s", "tests", "-t", ".", "-p", tests]
        if plant and "only" in plant:
            command += ["-k", plant["only"]]
        done = subprocess.run(command, cwd=copy, stdin=subprocess.DEVNULL, capture_output=True, text=True)
    ran = re.search(r"^Ran (\d+) test", done.stderr, re.MULTILINE)
    red = sorted(set(re.findall(r"^(?:FAIL|ERROR): (\S+)", done.stderr, re.MULTILINE)))
    return int(ran.group(1)) if ran else 0, red


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
