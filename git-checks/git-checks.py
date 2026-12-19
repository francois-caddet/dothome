#!@python@ -I
"""git-checks: what dothome's git hooks run (git-checks.nix declares them).

    git-checks secrets [ARGUMENT...]

refuses a commit that holds a secret. Git does not tell a hook which event started it, but the number of arguments does:
none at pre-commit, when the staged files are checked; one at commit-msg, the file of the message.

It ends with status 0, and prints nothing, when the check found nothing; 1 when it refuses; 2, COULD NOT RUN, when it
could not check, for any reason. Git refuses the commit on both 1 and 2.

What it prints is read by ear: short plain sentences in ASCII. It never holds a secret, a text of the file or of the
message, or what a tool printed.

package.nix writes the path of each tool here: no tool is taken from PATH, and no configuration of gitleaks from the
repository.
"""

import json
import os
import re
import shlex
import signal
import subprocess
import sys
import tempfile
import traceback
from collections.abc import Iterable
from dataclasses import dataclass
from functools import cache, cached_property

GIT = "@git@"
GITLEAKS = "@gitleaks@"
GITLEAKS_RULES = "@rules@"

# The status that gitleaks is told to end with when it finds something: its own choice, 1, is also its status when it
# fails.
FOUND = 42

# The environment of every git command. The variables of a hook stay, as some say which repository and which index the
# commit uses. Out go the traces, which are for the user's own command, and GIT_DIFF_OPTS, which wins over -U0. In
# comes the one that shows each content as it is, not what `git replace` puts in its place.
GIT_ENVIRONMENT = {
    name: value
    for name, value in os.environ.items()
    if not name.startswith("GIT_TRACE") and name != "GIT_DIFF_OPTS"
} | {"GIT_NO_REPLACE_OBJECTS": "1"}


# --- How a check ends.


def refuse(text: str):
    print(text, file=sys.stderr)
    sys.exit(1)


def could_not_run(reason: str):
    print(
        f"COULD NOT RUN: {reason}.\n"
        "Nothing was checked, so git refuses. The fault is in dothome's checks.",
        file=sys.stderr,
    )
    sys.exit(2)


# --- Names. A path is the bytes that git has for it, as a str: a byte that is not UTF-8 is kept in it as a surrogate.


def decoded(path: bytes) -> str:
    return path.decode("utf-8", "surrogateescape")


def encoded(path: str) -> bytes:
    return path.encode("utf-8", "surrogateescape")


def escaped(path: str) -> str:
    """The path in printable ASCII. A line break, a tab and a backslash become \\n, \\t and \\\\, and any other byte its
    number in octal, as \\303\\251 for an accented e."""
    names = {ord("\\"): "\\\\", ord("\n"): "\\n", ord("\t"): "\\t"}
    return "".join(
        names.get(byte) or (chr(byte) if 32 <= byte < 127 else f"\\{byte:03o}")
        for byte in encoded(path)
    )


def for_the_shell(path: str) -> str:
    """The path as one word of a command for bash or zsh, in printable ASCII."""
    if all(32 <= byte < 127 for byte in encoded(path)):
        return shlex.quote(path)
    return "$'" + escaped(path).replace("'", "\\'") + "'"


# --- git.


def git(*arguments: str, accepted: tuple[int, ...] = (0,)) -> bytes:
    """What a git command prints. A status that is not accepted is COULD NOT RUN."""
    try:
        run = subprocess.run(
            [GIT, *arguments], env=GIT_ENVIRONMENT, stdin=subprocess.DEVNULL, capture_output=True
        )
    except OSError:
        could_not_run("git cannot be started")
    if run.returncode not in accepted:
        could_not_run(f"git {arguments[0]} failed, with status {run.returncode}")
    return run.stdout


@cache
def parents() -> list[str]:
    """What the commit changes is seen against these: HEAD, or the empty tree before the first commit; and while a merge
    is being finished, the commits that are merged too."""
    # It prints nothing, with status 1, when HEAD names no commit yet.
    head = git("rev-parse", "--verify", "--quiet", "HEAD^{commit}", accepted=(0, 1))
    if not head:
        # Its name is not the same in a SHA-256 repository.
        head = git("hash-object", "-t", "tree", "/dev/null")
    merged = git("rev-parse", "--git-path", "MERGE_HEAD").removesuffix(b"\n")
    try:
        with open(merged, "rb") as file:
            others = file.read()
    except FileNotFoundError:
        others = b""
    return (head + others).decode("ascii").split()


def staged(parent: str, *options: str) -> list[bytes]:
    """The fields that git prints for what the index changes from that parent. A file announced with `git add -N` is not
    part of the commit, and is left out."""
    # Without the last --, a file with the name of the commit at the top of the repository stops git.
    listed = git("diff-index", "--cached", "--ita-invisible-in-index", "-z", *options, parent, "--")
    return listed.split(b"\0")[:-1]


def changed_contents(parent: str) -> dict[str, tuple[str, str | None]]:
    """For each path where the index has a regular file with another content than that parent: the name of the new
    content, and of the old one, which is None when the whole content is new at this path. A moved file has the content
    of the path it comes from as its old one, so moving it changes nothing."""
    contents = {}
    fields = iter(staged(parent, "--raw", "--find-renames"))
    for field in fields:
        _, mode, old, new, status = field.decode("ascii").split(" ")
        path = decoded(next(fields))
        if status.startswith("R"):
            path = decoded(next(fields))
        if status == "D" or mode in ("120000", "160000"):  # a deletion, a symbolic link, a submodule
            continue
        if mode not in ("100644", "100755"):
            could_not_run(f"git lists a staged file with the mode {mode}, which the check does not know")
        # T: a link or a submodule becomes a file. The text of the link may even be the content of the file.
        if status in ("A", "T"):
            contents[path] = new, None
        elif old != new:
            contents[path] = new, old
    return contents


def text_contents(names: list[str]) -> list[bytes | None]:
    """Each content, or None for a binary one: one with a NUL byte in its first 8,000, whatever an attribute says."""
    contents = []

    def read(size: int) -> bytes:
        data = process.stdout.read(size)
        if len(data) != size:
            could_not_run("git stopped in the middle of a staged file")
        return data

    try:
        process = subprocess.Popen(
            [GIT, "cat-file", "--batch"],
            env=GIT_ENVIRONMENT,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
        )
    except OSError:
        could_not_run("git cannot be started")
    with process:
        for name in names:
            process.stdin.write(name.encode("ascii") + b"\n")
            process.stdin.flush()
            # The answer is "NAME blob SIZE", the content and a line break; or "NAME missing".
            answer = process.stdout.readline().split()
            if len(answer) != 3 or answer[1] != b"blob":
                could_not_run("git cannot read the content of a staged file")
            size = int(answer[2])
            content = read(min(size, 8000))
            if b"\0" in content:
                # A binary file may be larger than the memory: it goes by in parts.
                for start in range(len(content), size, 1_000_000):
                    read(min(size - start, 1_000_000))
                contents.append(None)
            else:
                contents.append(content + read(size - len(content)))
            read(1)
    if process.returncode != 0:
        could_not_run(f"git cat-file failed, with status {process.returncode}")
    return contents


HUNK = re.compile(rb"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@", re.MULTILINE)


def new_lines(old: str, new: str) -> set[int]:
    """The numbers of the lines of the content new that are not in the content old, as git compares the two."""
    # Every option here holds against a setting or an attribute of the user or of the repository. With -U0 and no
    # context between hunks, the head of a hunk names the new lines alone. Every line of a content has a mark in front,
    # so no content looks like a head.
    patch = git(
        "diff",
        "--no-color",
        "--no-ext-diff",
        "--no-textconv",
        "--text",
        "--no-relative",
        "-U0",
        "--inter-hunk-context=0",
        old,
        new,
        "--",
    )
    hunks = HUNK.findall(patch)
    # The two contents differ: if git shows no difference, the lines it does not show are not known to be old.
    if not hunks or len(re.findall(rb"^diff --git ", patch, re.MULTILINE)) != 1:
        could_not_run("git does not show the lines that a staged file changes")
    lines = set()
    for first, count in hunks:
        lines.update(range(int(first), int(first) + int(count or 1)))
    return lines


@dataclass
class StagedFile:
    """A regular file with a text, whose content the commit adds or changes."""

    path: str
    content: bytes
    name: str  # of the content
    old_names: list[str | None]  # of the content that each parent has in its place, None for none

    @cached_property
    def changed(self) -> set[int]:
        """The numbers of the lines that the commit adds or changes: those that differ from every parent. They are read
        only when asked for, with a git command for each parent."""
        every_line = set(range(1, self.content.count(b"\n") + 2))
        return set.intersection(
            *(every_line if old is None else new_lines(old, self.name) for old in self.old_names)
        )


def in_every(sets: Iterable[Iterable[str]]) -> list[str]:
    return sorted(set.intersection(*map(set, sets)))


def staged_files() -> list[StagedFile]:
    """The files whose text the commit adds or changes. While a merge is being finished, only those that differ from
    every parent: the others come from a commit that exists already."""
    against = [changed_contents(parent) for parent in parents()]
    paths = in_every(against)
    names = [against[0][path][0] for path in paths]
    return [
        StagedFile(path, content, name, [contents[path][1] for contents in against])
        for path, name, content in zip(paths, names, text_contents(names), strict=True)
        if content is not None
    ]


# --- gitleaks.


@dataclass(frozen=True, order=True)
class Finding:
    """A possible secret. Findings sort by commit, path and line."""

    commit: str  # empty before the commit exists
    path: str  # empty for a message
    first_line: int  # 0 when the name of the file alone gives the finding
    last_line: int
    rule: str
    fingerprint: str = ""  # what .gitleaksignore takes; empty before the commit exists


# In the last part of a path, in capitals or not, each of these makes gitleaks take the file for an archive, which it
# skips without a word (mholt/archives 0.1.2, Identify, from the name alone): .lz and .mz at its end, the others, and
# .lz4, anywhere. scan_folder notices a mark that is not here: gitleaks then reads fewer bytes than it was given.
ARCHIVE_MARK = re.compile(rb"\.(?=7z|br|bz2|gz|lz|mz|rar|s2|sz|tar|xz|zip|zst|zz)", re.IGNORECASE)


def scan_folder(files: dict[str, bytes], allow_comment: bool) -> list[Finding]:
    """What gitleaks finds in these texts, given by path, which is empty for a message. allow_comment: whether the comment
    gitleaks:allow counts."""
    if not files:
        return []
    paths = list(files)
    size = 0
    # gitleaks runs in a folder that holds nothing but the folder "scan", and that one only numbers: a .gitleaksignore of
    # the repository is not where it looks for one. Each file has a numbered folder to itself, so the number gives its
    # path back, whatever happens to the name, and no two files meet.
    with tempfile.TemporaryDirectory(prefix="git-checks-") as top:
        for number, (path, content) in enumerate(files.items()):
            folder, _, name = encoded(path or "message").rpartition(b"/")
            folder = os.path.join(os.fsencode(top), b"scan", b"%d" % number, folder)
            os.makedirs(folder)
            # The first empty line keeps gitleaks from taking a text for a program, by its first letters, and skipping
            # it. Without a line break at the end, it gives a list that ends there its first line as its last.
            text = b"\n" + content + (b"" if content.endswith(b"\n") else b"\n")
            # The mark goes, the rest of the name stays: some rules look at its end.
            with open(os.path.join(folder, ARCHIVE_MARK.sub(b"_", name)), "wb") as file:
                file.write(text)
            # rules.toml tells gitleaks not to read go.sum.
            if name != b"go.sum":
                size += len(text)
        command = [GITLEAKS, "dir", "scan", "--config", GITLEAKS_RULES, f"--exit-code={FOUND}"]
        command += ["--redact=100", "--report-format=json", "--report-path=-", "--no-banner", "--no-color"]
        if not allow_comment:
            command.append("--ignore-gitleaks-allow")
        try:
            run = subprocess.run(command, cwd=top, env={}, stdin=subprocess.DEVNULL, capture_output=True)
        except OSError:
            could_not_run("gitleaks cannot be started")
    if run.returncode not in (0, FOUND):
        could_not_run(f"gitleaks failed, with status {run.returncode}")
    if re.search(rb" (?:ERR|FTL) ", run.stderr):
        could_not_run("gitleaks reports an error")
    scanned = re.search(rb" scanned ~(\d+) bytes ", run.stderr)
    if not scanned:
        could_not_run("gitleaks does not say how much it read")
    if int(scanned[1]) != size:
        if len(paths) == 1:
            could_not_run(f"{place(paths[0])}, gitleaks does not read it whole")
        # Each half again, which ends the program at the first file that gitleaks does not read whole.
        half = len(paths) // 2
        for part in (paths[:half], paths[half:]):
            scan_folder({path: files[path] for path in part}, allow_comment)
        could_not_run(f"gitleaks read {int(scanned[1])} bytes of the {size} it was given")
    try:
        report = json.loads(run.stdout)
    except ValueError:
        could_not_run("gitleaks gives no report that can be read")
    if bool(report) != (run.returncode == FOUND):
        could_not_run("gitleaks' status and its report do not say the same")
    # A set: gitleaks gives a value twice when it finds it as it stands and again once decoded. So two secrets of one rule
    # on the same line count as one.
    return sorted(
        {
            Finding(
                commit="",
                path=paths[int(found["File"].split("/")[1])],
                first_line=max(found["StartLine"] - 1, 0),
                last_line=max(found["EndLine"] - 1, 0),
                rule=found["RuleID"],
            )
            for found in report
        }
    )


# --- The checks of a commit.

# gitleaks' rule for a file that usually holds a private key. It looks at the name alone.
KEY_CONTAINER = "pkcs12-file"


def key_containers() -> list[Finding]:
    """Each .p12 or .pfx file that the commit adds, changes or moves, whatever it is: gitleaks would not see a binary one
    here. While a merge is being finished, only where every parent has another one, or none."""
    listed = (
        map(decoded, staged(parent, "--no-renames", "--name-only", "--diff-filter=d"))
        for parent in parents()
    )
    return [
        Finding(commit="", path=path, first_line=0, last_line=0, rule=KEY_CONTAINER)
        for path in in_every(listed)
        if path.lower().endswith((".p12", ".pfx"))
    ]


def check_files():
    files = {file.path: file for file in staged_files()}
    found = scan_folder({path: file.content for path, file in files.items()}, allow_comment=True)
    touched = {
        finding
        for finding in found
        if finding.first_line == 0
        or not files[finding.path].changed.isdisjoint(range(finding.first_line, finding.last_line + 1))
    }
    # A set again: gitleaks has seen the names of the files with a text.
    findings = sorted(touched.union(key_containers()))
    if not findings:
        return
    text = places(findings)
    if any(finding.rule != KEY_CONTAINER for finding in findings):
        text += (
            "\nTake the secret out. If it is not a secret, put the comment gitleaks:allow on that line, or on the first "
            "line of a list. Then stage the file again."
        )
    if any(finding.rule == KEY_CONTAINER for finding in findings):
        text += (
            "\nA .p12 or .pfx file usually holds a private key. Take it out of the commit. If it belongs in the "
            "repository, such as a test certificate, commit it with --no-verify. The push then prints the fingerprint "
            "to record."
        )
    refuse(text)


# The end of the line under which `git commit -v` puts the changes, and where git cuts the message. The comment mark in
# front of it is a setting.
CUT = b" ------------------------ >8 ------------------------"


def check_message(file: str):
    with open(file, "rb") as message:
        lines = message.read().split(b"\n")
    cut = next((number for number, line in enumerate(lines) if line.endswith(CUT)), None)
    findings = scan_folder({"": b"\n".join(lines[:cut])}, allow_comment=False)
    if not findings:
        return
    command = f"-e -F {for_the_shell(decoded(os.fsencode(os.path.abspath(file))))}"
    if os.path.basename(file) == "MERGE_MSG":
        advice = (
            "Reword the message. Git kept it, but a message typed in the editor must be typed again. Run this command:\n"
            f"git commit {command}"
        )
    else:
        if cut is not None:
            command = f"-v {command}"
        advice = (
            "Reword the message. Git kept it. Run the same git commit again, with its own options, and with this in "
            f"place of the message:\n{command}"
        )
    refuse(f"{places(findings)}\n{advice}")


def place(path: str) -> str:
    return f"File {escaped(path)}" if path else "The message"


def places(findings: list[Finding]) -> str:
    count = len(findings)
    lines = [f"Commit refused: {count} possible secret{'' if count == 1 else 's'}."]
    for finding in findings:
        line = f", line {finding.first_line}" if finding.first_line else ""
        lines.append(f"{place(finding.path)}{line}, rule {finding.rule}.")
    return "\n".join(lines)


# --- The command.


def main(arguments: list[str]):
    match arguments:
        case ["secrets"]:
            check_files()
        case ["secrets", message]:
            check_message(message)
        case ["secrets", *others]:
            could_not_run(f"the check of secrets does not know an event with {len(others)} arguments")
        case _:
            could_not_run("git-checks was not told what to check")


SIGNALS = (signal.SIGHUP, signal.SIGINT, signal.SIGTERM)


def stopped(number, _):
    # A second one must not stop the cleaning up.
    for other in SIGNALS:
        signal.signal(other, signal.SIG_IGN)
    could_not_run(f"the check was stopped by {signal.Signals(number).name}")


if __name__ == "__main__":
    # Without this, HUP and TERM would leave the folder of scan_folder behind, with the contents in it, and INT would print
    # Python's own report of the place.
    for number in SIGNALS:
        signal.signal(number, stopped)
    try:
        main(sys.argv[1:])
    except Exception as error:
        # Its text may hold a name or a content: only its kind is printed, and the last line of this file it went through.
        lines = [line for frame, line in traceback.walk_tb(error.__traceback__) if frame.f_code.co_filename == __file__]
        could_not_run(f"an unexpected {type(error).__name__}, at line {lines[-1]} of git-checks")
