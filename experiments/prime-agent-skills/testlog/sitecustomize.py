"""Keep a record of each run of unittest, in the folder that the variable RUN_LOG names.

It prints nothing. When it cannot write, the tests run all the same.
"""

import functools
import os
import sys
from importlib.machinery import PathFinder

HERE = os.path.dirname(os.path.abspath(__file__))


def load_next():
    """Load the sitecustomize that this one hides: the Python of nixpkgs has one, and needs it."""
    spec = PathFinder.find_spec("sitecustomize", [folder for folder in sys.path if os.path.abspath(folder) != HERE])
    if spec:
        spec.loader.exec_module(type(sys)("sitecustomize"))


class Finder:
    """Adds the record to unittest's runner when a program loads it.

    Loading unittest here, before the program's own folder is in sys.path, would hide modules of the program that have
    the name of a standard one.
    """

    @staticmethod
    def find_spec(name, path=None, target=None):
        if name != "unittest.runner":
            return None
        spec = PathFinder.find_spec(name, path)
        if spec:
            load = spec.loader.exec_module

            def load_and_add(module):
                load(module)
                module.TextTestRunner.run = recorded(module.TextTestRunner.run)

            spec.loader.exec_module = load_and_add
        return spec


def recorded(run):
    @functools.wraps(run)
    def run_and_record(self, test):
        record = attempt(begin, test)
        result = run(self, test)
        if record:
            attempt(finish, record, result)
        return result

    return run_and_record


def attempt(action, *arguments):
    try:
        return action(*arguments)
    except Exception:
        return None


def begin(test):
    """Keep the code as it is now, and the names of the tests. Return the log's folder and the number of this run."""
    import time

    log = os.environ.get("RUN_LOG")
    if not log:
        return None
    now = time.time()
    number = 1
    while True:
        folder = os.path.join(log, f"{number:03d}")
        try:
            os.mkdir(folder)
            break
        except FileExistsError:
            number += 1
    left_out = copy_code(os.path.join(os.path.dirname(log), "repo"), folder)
    line = {"n": number, "event": "start", "time": now, "cwd": os.getcwd(), "tests": names_in(test)}
    write(log, {**line, "left_out": left_out})
    return log, number


def finish(record, result):
    import time

    log, number = record
    failing = [describe(test.id(), text) for test, text in result.failures + result.errors]
    for test in result.unexpectedSuccesses:
        failing.append({"test": test.id(), "kind": "unexpected success", "line": "", "text": ""})
    line = {"n": number, "event": "end", "time": time.time(), "ran": result.testsRun, "failing": failing}
    write(log, {**line, "skipped": [test.id() for test, _ in result.skipped]})


def names_in(test):
    try:
        parts = iter(test)
    except TypeError:
        return [test.id()]
    return [name for part in parts for name in names_in(part)]


def describe(name, text):
    import re

    text = re.sub(r"\x1b\[[0-9;]*m", "", text)
    # The line that names the error is the first one that is not indented after the last list of calls. The message can
    # go on for many lines after it. A module that cannot be loaded gives its own error there, after unittest's.
    # A list of calls that begins inside a line belongs to another program, whose output is part of the message.
    after_calls = re.split(r"^Traceback \(most recent call last\):\n", text, flags=re.MULTILINE)[-1].splitlines()
    line = next((line for line in after_calls if line[:1].strip()), "")
    return {"test": name, "kind": line.partition(":")[0], "line": line, "text": text}


def copy_code(source, target):
    """Copy the Python files of a folder. Return the names of those that could not be copied."""
    left_out = []
    for folder, folders, files in os.walk(source):
        folders[:] = [name for name in folders if name not in (".git", "__pycache__")]
        inner = os.path.relpath(folder, source)
        for name in sorted(files):
            if name.endswith(".py"):
                path = os.path.normpath(os.path.join(inner, name))
                try:
                    copy(os.path.join(folder, name), os.path.join(target, path))
                except OSError:
                    left_out.append(path)
    return left_out


def copy(source, target):
    if os.path.islink(source) or not os.path.isfile(source):
        raise OSError("not a plain file")
    os.makedirs(os.path.dirname(target), exist_ok=True)
    with open(source, "rb") as file, open(target, "wb") as copied:
        copied.write(file.read())


def write(log, line):
    import json

    # One write for a whole line: two runs at the same time do not mix their lines.
    with open(os.path.join(log, "runs.jsonl"), "ab", buffering=0) as file:
        file.write(json.dumps(line).encode() + b"\n")


sys.meta_path.insert(0, Finder)
load_next()
