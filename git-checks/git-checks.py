#!@python@ -I
"""git-checks: what dothome's git hooks run (git-checks.nix declares them).

    git-checks secrets [ARGUMENT...]

refuses a commit or a push that holds a secret. Git does not tell a hook which event started it, but the number of
arguments does: none at pre-commit, when the staged files are checked; one at commit-msg, the file of the message; two
at pre-push, when each commit that the push would publish is checked, its content and its message.

    git-checks formatting
    git-checks commits MESSAGE

do nothing in a repository that does not ask for them in its file .git-checks, with the words "formatting" and
"commits". The first refuses a commit with a Nix file that nixfmt would change; git runs it at pre-commit. The second
refuses a message outside Conventional Commits; git runs it at commit-msg, with the file of the message.

    git-checks history REVISION...

reads commits in the same way, those that these arguments of git log choose, and prints one line for each possible
secret: the fingerprint, or COMMIT:message:RULE:LINE. No .gitleaksignore counts.

It ends with status 0, and prints nothing, when the check found nothing; 1 when it refuses; 2, COULD NOT RUN, when it
could not check, for any reason. Git refuses the commit or the push on both 1 and 2.

What it prints is read by ear: short plain sentences in ASCII. It never holds a secret, a text of the file or of the
message, or what a tool printed. Of .git-checks, it may hold an unknown word that can do no harm.

package.nix writes the path of each tool here: no tool is taken from PATH, and no configuration of a tool from the
repository.
"""

import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile
import traceback
from collections import Counter
from collections.abc import Iterable, Iterator
from contextlib import contextmanager
from dataclasses import dataclass, replace
from functools import cache, cached_property
from itertools import batched
from typing import NamedTuple

GIT = "@git@"
# The git that gitleaks finds on PATH: this one, without the lines of its warnings.
GITLEAKS_GIT = "@gitleaksgit@"
GITLEAKS = "@gitleaks@"
GITLEAKS_RULES = "@rules@"
NIXFMT = "@nixfmt@"
COMMITTED = "@committed@"
COMMITTED_RULES = "@committedrules@"
CONVCO = "@convco@"
CONVCO_RULES = "@convcorules@"

# The status that gitleaks is told to end with when it finds something: its own choice, 1, is also its status when it
# fails.
FOUND = 42

# The environment of every git command. The variables of a hook stay, as some say which repository and which index the
# commit uses. Out go the traces, which are for the user's own command, GIT_DIFF_OPTS, which wins over -U0, and those
# of options such as `git --literal-pathspecs`, which change what a path means. In comes the one that shows each content
# as it is, not what `git replace` puts in its place.
GIT_ENVIRONMENT = {
    name: value
    for name, value in os.environ.items()
    if not name.startswith("GIT_TRACE") and not name.endswith("_PATHSPECS") and name != "GIT_DIFF_OPTS"
} | {"GIT_NO_REPLACE_OBJECTS": "1"}


# --- How a check ends.


def refuse(text: str):
    print(text, file=sys.stderr)
    sys.exit(1)


# Where the fault is when a check could not run. Most of the time it is here.
OURS = "The fault is in dothome's checks."
NOT_UTF_8 = "Save the file in UTF-8, then stage it again."
STOPPED = "It was stopped from outside: run the same command again."
DAMAGED = "The repository may be damaged, which git fsck shows."
NOT_FETCHED = "This is a partial clone, so git may need the remote: try again when the remote answers."
NO_ROOM = "The computer may have no room or no memory left."


def could_not_run(reason: str, cause: str = OURS, can_commit: bool = True):
    """can_commit: whether git can make the commit without the checks."""
    print(f"COULD NOT RUN: {reason}.\n{going_on(cause, can_commit)}", file=sys.stderr)
    sys.exit(2)


def not_started(tool: str, error: OSError):
    could_not_run(f"{tool} cannot be started", OURS if isinstance(error, FileNotFoundError) else NO_ROOM)


def failed(tool: str, status: int, at: str = "", cause: str = OURS):
    """A tool ended with a status that is none of its answers. at: what it was given."""
    if status < 0:
        could_not_run(f"{tool} was killed{at}", NO_ROOM)
    could_not_run(f"{tool} failed{at}, with status {status}", cause)


def going_on(cause: str, can_commit: bool) -> str:
    """Where the fault is, and what to do next, which depends on the event. It never fails, whatever made the check fail."""
    match sys.argv[1:]:
        case ["secrets"] | ["formatting"]:
            message = None
        case ["secrets" | "commits", file]:
            message = file
        case ["secrets", _, _]:
            # Nothing looks for secrets after the push: --no-verify is not named.
            step = {
                OURS: " They must be repaired before the push.",
            }.get(cause, "")
            return f"Nothing was checked, so git refuses. {cause}{step}"
        case _:  # started by hand
            return "Nothing was checked."
    command, then = own_commit(message)
    # While a merge, a cherry-pick or a revert is being finished, the same command can be run again.
    if command and then != YOURS and cause == STOPPED:
        cause = f"It was stopped from outside: to try again, run {command}{then}."
    text = f"Nothing was checked, so git refuses. {cause}"
    if not can_commit:
        return text
    if command:
        text += f" To commit now, run {command} --no-verify{then}: the push checks for secrets again."
    else:
        text += " To commit now, add --no-verify: the push checks for secrets again."
    if message and of_a_merge(message):
        # git commit opens it by itself.
        text += f"\nGit kept the message{TYPED_AGAIN}."
    elif message:
        try:
            _, cut = read_message(message)
            text += "\nGit kept the message. To use it, " + open_again("run", message, cut, "--no-verify ")
        except (OSError, MemoryError):
            pass  # what cannot be read cannot be used again either
    return text


YOURS = ", with the options that you gave git commit, if any"


@cache
def own_commit(message: str | None) -> tuple[str, str]:
    """The command that makes this commit, and the words that go after it, where it may not be the git commit that the
    user typed: for a new message in git rebase, for git merge, and while a merge, a cherry-pick or a revert is being
    finished. There git gives no sign of whether the user typed git commit, whose options must stay, or the option
    --continue, which takes none of them. Empty elsewhere."""
    # git rebase gives a hook no other sign of it. The second is for the message of a merge, which is made by then.
    if os.environ.get("GIT_REFLOG_ACTION", "").endswith(("(reword)", "(merge)")):
        return "git commit --amend", ", then git rebase --continue"
    if message and of_a_merge(message):
        return "git commit", ""
    for head in ("MERGE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD"):
        if git_finds("rev-parse", "--verify", "--quiet", head):
            return "git commit", YOURS
    return "", ""


def of_a_merge(message: str) -> bool:
    """Whether this file of commit-msg comes from git merge, and not from git commit."""
    return os.path.basename(message) == "MERGE_MSG"


# git merge keeps the message that it had before it opened the editor.
TYPED_AGAIN = ", but a message typed in the editor must be typed again"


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


@contextmanager
def started_git(
    *arguments: str,
    accepted: tuple[int, ...] = (0,),
    environment: dict[str, str] = GIT_ENVIRONMENT,
    folder: str | None = None,
    stdin: int = subprocess.DEVNULL,
) -> Iterator[subprocess.Popen]:
    """A git command, whose output is for the caller to read. When it ends with a status that is not accepted: COULD NOT
    RUN."""
    try:
        process = subprocess.Popen(
            [GIT, *arguments],
            cwd=folder,
            env=environment,
            stdin=stdin,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
        )
    except OSError as error:
        not_started("git", error)
    with process:
        yield process
    if process.returncode not in accepted:
        # 128: git gave up. All its commands here read the repository, but for these two.
        reads = process.returncode == 128 and arguments[0] not in ("init", "stripspace")
        failed(f"git {arguments[0]}", process.returncode, cause=unread() if reads else OURS)


def git(*arguments: str, **options) -> bytes:
    """All that a git command prints. The options are those of started_git."""
    with started_git(*arguments, **options) as process:
        return process.stdout.read()


def git_finds(*arguments: str) -> bool:
    """Whether this git command ends with status 0. For the words of COULD NOT RUN, when git itself may be what fails: it
    never ends the program, nor takes long, and no may also mean that git cannot say."""
    try:
        run = subprocess.run(
            [GIT, *arguments],
            env=GIT_ENVIRONMENT,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=2,
        )
    except (OSError, MemoryError, subprocess.TimeoutExpired):
        return False
    return run.returncode == 0


def unread() -> str:
    """Where the fault is when git does not give what the repository should have."""
    return NOT_FETCHED if git_finds("config", "--get-regexp", r"^remote\..*\.promisor$") else DAMAGED


def git_path(name: str) -> bytes:
    """Where git has that file of its own folder. It may not exist."""
    return git("rev-parse", "--git-path", name).removesuffix(b"\n")


def empty_tree() -> str:
    """The name of a commit's content without a file. It is not the same in a SHA-256 repository."""
    return git("hash-object", "-t", "tree", "/dev/null").decode("ascii").strip()


@cache
def parents() -> list[str]:
    """What the commit changes is seen against these: HEAD, or the empty tree before the first commit; and while a merge
    is being finished, the commits that are merged too."""
    # It prints nothing, with status 1, when HEAD names no commit yet.
    head = git("rev-parse", "--verify", "--quiet", "HEAD^{commit}", accepted=(0, 1))
    if not head:
        head = empty_tree().encode("ascii") + b"\n"
    try:
        with open(git_path("MERGE_HEAD"), "rb") as file:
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


REGULAR_FILE = ("100644", "100755")  # the modes that git has for one


def changed_contents(parent: str, renames: str) -> dict[str, tuple[str, str | None]]:
    """For each path where the index has a regular file with another content than that parent: the name of the new
    content, and of the old one, which is None when the whole content is new at this path. With the option --find-renames,
    a moved file has the content of the path it comes from as its old one, so moving it changes nothing. With --no-renames,
    it is a new file."""
    changed = {}
    fields = iter(staged(parent, "--raw", renames))
    for field in fields:
        _, mode, old, new, status = field.decode("ascii").split(" ")
        path = decoded(next(fields))
        if status.startswith("R"):
            path = decoded(next(fields))
        if status == "D" or mode in ("120000", "160000"):  # a deletion, a symbolic link, a submodule
            continue
        if mode not in REGULAR_FILE:
            could_not_run(f"git lists a staged file with the mode {mode}, which the check does not know")
        # T: a link or a submodule becomes a file. The text of the link may even be the content of the file.
        if status in ("A", "T"):
            changed[path] = new, None
        elif old != new:
            changed[path] = new, old
    return changed


def contents(kind: str, what: str, names: list[str]) -> Iterator[bytes | None]:
    """The content of each of these objects of git, blobs or commits, or None for a blob that is binary: one with a NUL
    byte in its first 8,000, whatever an attribute says. what: the words for one of them."""

    def stop(reason: str):
        # git itself commits no content that is gone. In a partial clone it does, for a file that it leaves out of the
        # working folder.
        cause = unread()
        could_not_run(f"{reason} {what}", cause, can_commit=cause == NOT_FETCHED)

    def read(size: int) -> bytes:
        data = process.stdout.read(size)
        if len(data) != size:
            stop("git stopped in the middle of")
        return data

    with started_git("cat-file", "--batch", "-z", stdin=subprocess.PIPE) as process:
        for name in names:
            process.stdin.write(encoded(name) + b"\0")
            process.stdin.flush()
            # The answer is "NAME KIND SIZE", the content and a line break; or "NAME missing".
            answer = process.stdout.readline().split()
            if len(answer) != 3 or answer[1] != kind.encode("ascii"):
                stop("git cannot read the content of")
            size = int(answer[2])
            content = read(min(size, 8000))
            if kind == "blob" and b"\0" in content:
                # A binary file may be larger than the memory: it goes by in parts.
                for start in range(len(content), size, 1_000_000):
                    read(min(size - start, 1_000_000))
                yield None
            else:
                yield content + read(size - len(content))
            read(1)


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
    """A regular file whose content the commit adds or changes."""

    path: str
    content: bytes | None  # None for a binary one
    name: str  # of the content
    old_names: list[str | None]  # of the content that each parent has in its place, None for none

    @cached_property
    def changed(self) -> set[int]:
        """The numbers of the lines of a text that the commit adds or changes: those that differ from every parent. They
        are read only when asked for, with a git command for each parent."""
        every_line = set(range(1, self.content.count(b"\n") + 2))
        return set.intersection(
            *(every_line if old is None else new_lines(old, self.name) for old in self.old_names)
        )


def in_every(sets: Iterable[Iterable[str]]) -> list[str]:
    return sorted(set.intersection(*map(set, sets)))


def staged_files(ending: str = "", renames: str = "--find-renames") -> list[StagedFile]:
    """The files whose content the commit adds or changes, of those whose name has this ending. renames: see
    changed_contents. While a merge is being finished, only those that differ from every parent: the others come from a
    commit that exists already."""
    against = [changed_contents(parent, renames) for parent in parents()]
    paths = [path for path in in_every(against) if path.endswith(ending)]
    names = [against[0][path][0] for path in paths]
    texts = contents("blob", "a staged file", names)
    return [
        StagedFile(path, content, name, [changed[path][1] for changed in against])
        for path, name, content in zip(paths, names, texts, strict=True)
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
    fingerprint: str = ""  # what .gitleaksignore takes; empty for a message and before the commit exists


def run_gitleaks(*arguments: str, folder: str, environment: dict[str, str]) -> tuple[list[dict], bytes]:
    """Runs gitleaks in that folder. Gives its report and the lines it logs, once nothing in its answer speaks of a
    failure. How much it read is for the caller to check."""
    command = [GITLEAKS, *arguments, "--config", GITLEAKS_RULES, f"--exit-code={FOUND}", "--redact=100"]
    command += ["--report-format=json", "--report-path=-", "--no-banner", "--no-color"]
    # gitleaks passes its environment to the git that it runs, a script of bash (gitleaks-git.sh). Under C, that bash
    # never warns of a locale that is not installed, and git speaks English whatever LC_ALL, LC_MESSAGES, LANG and
    # LANGUAGE say: in French its warning starts otherwise. What git log shows of the commits does not depend on it.
    environment = environment | {"LC_ALL": "C"}
    try:
        run = subprocess.run(
            command, cwd=folder, env=environment, stdin=subprocess.DEVNULL, capture_output=True
        )
    except OSError as error:
        not_started("gitleaks", error)
    if run.returncode not in (0, FOUND):
        failed("gitleaks", run.returncode)
    if re.search(rb" (?:ERR|FTL) ", run.stderr):
        # In a history, gitleaks takes each line that git writes on its error output for an error, and then logs one of its
        # own; the git that it runs speaks English and leaves out only lines that start with "warning: ". The other lines
        # of a warning come to it. Such a warning is written again at each command, as by git log -1, which speaks English
        # here too, under the same environment, so that its lines are the same whatever the user's language.
        lines = re.findall(rb" (?:ERR|FTL) (.*)", run.stderr)
        said = [re.fullmatch(rb"\[git\] ?(.*)", line) for line in lines if line != b'error="stderr is not empty"']
        if said and all(said):
            alone = subprocess.run(
                [GIT, "log", "-1"], cwd=folder, env=environment, stdin=subprocess.DEVNULL, capture_output=True
            )
            if {line[1] for line in said} <= set(alone.stderr.splitlines()):
                could_not_run("git gives a warning, which `git log -1` shows, and gitleaks takes it for an error")
        could_not_run("gitleaks reports an error")
    try:
        report = json.loads(run.stdout)
    except ValueError:
        could_not_run("gitleaks gives no report that can be read")
    if bool(report) != (run.returncode == FOUND):
        could_not_run("gitleaks' status and its report do not say the same")
    return report, run.stderr


# gitleaks' rule for a file that usually holds a private key. It looks at the name alone.
KEY_CONTAINER = "pkcs12-file"


def is_key_container(path: str) -> bool:
    return path.lower().endswith((".p12", ".pfx"))


# In the last part of a path, in capitals or not, each of these makes gitleaks take the file for an archive, which it
# skips without a word (mholt/archives 0.1.2, Identify, from the name alone): .lz and .mz at its end, the others, and
# .lz4, anywhere. scan_folder notices a mark that is not here: gitleaks then reads fewer bytes than it was given.
ARCHIVE_MARK = re.compile(rb"\.(?=7z|br|bz2|gz|lz|mz|rar|s2|sz|tar|xz|zip|zst|zz)", re.IGNORECASE)


def scanned(log: bytes) -> int:
    """How many bytes gitleaks says it read."""
    size = re.search(rb" scanned ~(\d+) bytes ", log)
    if not size:
        could_not_run("gitleaks does not say how much it read")
    return int(size[1])


@contextmanager
def own_folder() -> Iterator[str]:
    """A new folder that only the user can read, and that is gone at the end, also when a signal stops the check while it is
    being removed: only the first signal does anything (stopped), so nothing stops the second try."""
    folder = tempfile.mkdtemp(prefix="git-checks-")
    try:
        yield folder
    finally:
        try:
            shutil.rmtree(folder)
        finally:
            shutil.rmtree(folder, ignore_errors=True)


# gitleaks skips a text in which a library, h2non/filetype 1.1.3, finds the mark of another kind of file, in what it reads
# first. Of these marks, all but four stand at its first byte, where scan_folder puts a line break: "ustar" of a tar archive
# at byte 257, "DICM" of a DICOM image at 128, "CD001" of a disc image at 32769, from 0; and that of a font, "LP" at byte
# 34, which also needs a NUL byte among control bytes at bytes 8 to 10. With each empty line more in front, the text moves by
# one byte. None of the first three can stand at two places so close, so each takes at most one of the first four tries;
# the font's mark, of two bytes, can take two of them, every other one. So all four are taken only by the font's mark with
# two of the others, and with NUL bytes, which only a message made by hand may have; the check then says that it could
# not run.
TRIES = 4


def read_folder(
    files: dict[tuple[str, str], bytes], in_front: dict[tuple[str, str], int], allow_comment: bool
) -> tuple[list[Finding], int, int]:
    """What gitleaks finds in these texts, with so many empty lines in front of each, how many bytes it says it read, and
    how many it was given."""
    keys = list(files)
    size = 0
    # gitleaks runs in a folder that holds nothing but the folder "scan", and that one only numbers: a .gitleaksignore of
    # the repository is not where it looks for one. Each file has a numbered folder to itself, so the number gives its
    # path back, whatever happens to the name, and no two files meet.
    with own_folder() as top:
        for number, (key, content) in enumerate(files.items()):
            # git does not add a path that starts with a slash or holds "..", but a commit made by hand may have one. Nothing
            # of it may lead out of the numbered folder. rules.toml tells gitleaks not to read go.sum, and it then leaves out
            # a folder of that name too.
            parts = [
                b"_" if part in (b"", b".", b"..") else part for part in encoded(key[1] or "message").split(b"/")
            ]
            name = parts.pop()
            parts = [b"go_sum" if part == b"go.sum" else part for part in parts]
            folder = os.path.join(os.fsencode(top), b"scan", b"%d" % number, *parts)
            os.makedirs(folder)
            # The empty lines keep gitleaks from taking a text for another kind of file, by its first letters, and skipping
            # it. Without a line break at the end, it gives a list that ends there its first line as its last.
            text = b"\n" * in_front[key] + content + (b"" if content.endswith(b"\n") else b"\n")
            # The mark goes, the rest of the name stays: some rules look at its end.
            with open(os.path.join(folder, ARCHIVE_MARK.sub(b"_", name)), "wb") as file:
                file.write(text)
            if name != b"go.sum":
                size += len(text)
        options = [] if allow_comment else ["--ignore-gitleaks-allow"]
        report, log = run_gitleaks("dir", "scan", *options, folder=top, environment={})
    # A set: gitleaks gives a value twice when it finds it as it stands and again once decoded. So two secrets of one rule
    # on the same line count as one.
    findings = set()
    for found in report:
        key = keys[int(found["File"].split("/")[1])]
        lines = [max(found[line] - in_front[key], 0) for line in ("StartLine", "EndLine")]
        findings.add(Finding(*key, *lines, rule=found["RuleID"]))
    return sorted(findings), scanned(log), size


def not_read_whole(
    files: dict[tuple[str, str], bytes], in_front: dict[tuple[str, str], int], allow_comment: bool
) -> list[tuple[str, str]]:
    """Of these texts, which gitleaks does not read whole together, those that it does not read whole alone: each half
    again."""
    if len(files) == 1:
        return list(files)
    keys = list(files)
    half = len(keys) // 2
    found = []
    for part in (keys[:half], keys[half:]):
        texts = {key: files[key] for key in part}
        _, read, size = read_folder(texts, in_front, allow_comment)
        if read != size:
            found += not_read_whole(texts, in_front, allow_comment)
    return found


def scan_folder(files: dict[tuple[str, str], bytes], allow_comment: bool) -> list[Finding]:
    """What gitleaks finds in these texts, each given by its commit, empty before the commit exists, and its path, empty
    for a message. allow_comment: whether the comment gitleaks:allow counts. Only a reading of all, whole, counts."""
    if not files:
        return []
    in_front = dict.fromkeys(files, 1)
    findings, read, size = read_folder(files, in_front, allow_comment)
    if read == size:
        return findings
    for key in not_read_whole(files, in_front, allow_comment):
        for lines in range(2, TRIES + 1):
            _, alone_read, alone_size = read_folder({key: files[key]}, {key: lines}, allow_comment)
            if alone_read == alone_size:
                in_front[key] = lines
                break
        else:
            could_not_run(f"{place(*key)}, gitleaks does not read it whole")
    # All together again: a reading still short, as when no text is short alone, ends the program here.
    findings, read, size = read_folder(files, in_front, allow_comment)
    if read != size:
        could_not_run(f"gitleaks read {read} bytes of the {size} it was given")
    return findings


# --- The check of secrets, in a commit.


def staged_key_containers() -> list[Finding]:
    """Each .p12 or .pfx file that the commit adds, changes or moves, whatever it is: gitleaks would not see a binary one
    here. While a merge is being finished, only where every parent has another one, or none."""
    listed = (
        map(decoded, staged(parent, "--no-renames", "--name-only", "--diff-filter=d"))
        for parent in parents()
    )
    return [
        Finding(commit="", path=path, first_line=0, last_line=0, rule=KEY_CONTAINER)
        for path in in_every(listed)
        if is_key_container(path)
    ]


def secrets_in_files():
    files = {file.path: file for file in staged_files() if file.content is not None}
    found = scan_folder({("", path): file.content for path, file in files.items()}, allow_comment=True)
    touched = {
        finding
        for finding in found
        if finding.first_line == 0
        or not files[finding.path].changed.isdisjoint(range(finding.first_line, finding.last_line + 1))
    }
    # A set again: gitleaks has seen the names of the files with a text.
    findings = sorted(touched.union(staged_key_containers()))
    if not findings:
        return
    text = f"{refused('Commit', findings)}\n{places(findings)}"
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


def secrets_in_message(file: str):
    text, cut = read_message(file)
    findings = scan_folder({("", ""): text}, allow_comment=False)
    if findings:
        refuse(f"{refused('Commit', findings)}\n{places(findings)}\n{reword(file, cut)}")


# --- The message of a commit, in the file that git gives to commit-msg.

# The end of the line under which `git commit -v` puts the changes, and where git cuts the message. The comment mark in
# front of it is a setting.
CUT = b" ------------------------ >8 ------------------------"


def read_message(file: str) -> tuple[bytes, bool]:
    """The message down to git's cut line, and whether it has one."""
    with open(file, "rb") as message:
        lines = message.read().split(b"\n")
    cut = next((number for number, line in enumerate(lines) if line.endswith(CUT)), None)
    return b"\n".join(lines[:cut]), cut is not None


def reword(file: str, cut: bool) -> str:
    """What to do with a message that is refused."""
    return f"Reword the message. Git kept it{TYPED_AGAIN if of_a_merge(file) else ''}. {open_again('Run', file, cut)}"


def open_again(run: str, file: str, cut: bool, options: str = "") -> str:
    """How to open the message in this file again, with these options of git commit. run: that word, with a capital at the
    start of a sentence. cut: see read_message."""
    options += "-v " if cut else ""
    options += f"-e -F {for_the_shell(decoded(os.fsencode(os.path.abspath(file))))}"
    command, then = own_commit(file)
    if command:
        # Two messages would stop git commit.
        but = ", but not its message" if then == YOURS else ""
        return f"{run} this command{then}{but}:\n{command} {options}"
    return f"{run} the same git commit again, with its own options, and with this in place of the message:\n{options}"


# --- The checks that a repository asks for.

CHECKS = ("formatting", "commits")
EXPECTED = f"The words that exist are {' and '.join(CHECKS)}, one on each line."


def asked_checks() -> set[str]:
    """The words of the file .git-checks at the top of the repository, one on each line, as the commit has it. Empty
    lines and those that start with # do not count. Anything else is refused: no mistake in it may turn a check off."""
    listed = git("ls-files", "--stage", "--full-name", "-z", "--", ":(top).git-checks")
    if not listed:
        return set()
    # "MODE NAME STAGE", a tab and the path. There is more than one when it is a folder or has a conflict.
    entry, _, path = listed.split(b"\0")[0].partition(b"\t")
    mode, name, stage = entry.decode("ascii").split(" ")
    if stage != "0":
        refuse("Commit refused: .git-checks has a conflict. Settle it, then stage .git-checks again.")
    content = None
    if mode in REGULAR_FILE and path == b".git-checks":
        [content] = contents("blob", "the file .git-checks", [name])
    if content is None:
        refuse(
            "Commit refused: .git-checks, at the top of the repository, is not an ordinary text file.\n"
            f"{EXPECTED} Make it one, then stage .git-checks again."
        )
    asked = set()
    # Some editors of Windows put a mark of three bytes in front of a text.
    for number, line in enumerate(content.removeprefix(b"\xef\xbb\xbf").split(b"\n"), 1):
        word = decoded(line).strip()
        if not word or word.startswith("#"):
            continue
        if word not in CHECKS:
            # It is said only when it can do no harm, to the terminal or to the ear, and when it looks like no secret,
            # which the check of secrets would not show.
            harmless = len(word) <= 30 and re.fullmatch(r"[A-Za-z]+(?:[ _-][A-Za-z]+)*", word)
            refuse(
                f"Commit refused: Line {number} of .git-checks has an unknown word{f', {word}' if harmless else ''}.\n"
                f"{EXPECTED} Correct the line, then stage .git-checks again."
            )
        asked.add(word)
    return asked


def run_tool(tool: str, *arguments: str, text: bytes, folder: str | None = None) -> tuple[int, bytes]:
    """Gives a tool this text on its standard input, and nothing in its environment. Gives its status and all that it
    prints."""
    try:
        run = subprocess.run(
            [tool, *arguments], cwd=folder, env={}, input=text, stdout=subprocess.PIPE, stderr=subprocess.STDOUT
        )
    except OSError as error:
        not_started(os.path.basename(tool), error)
    return run.returncode, run.stdout


def is_utf_8(text: bytes) -> bool:
    try:
        text.decode("utf-8")
    except UnicodeDecodeError:
        return False
    return True


def check_formatting():
    if "formatting" not in asked_checks():
        return
    unformatted = invalid = False
    faults = []
    # A moved file counts as new: it may have had another kind of name.
    for file in staged_files(".nix", "--no-renames"):
        path = escaped(file.path)
        if file.content is None or not is_utf_8(file.content):
            could_not_run(f"File {path} is not in UTF-8, so nixfmt cannot read it", NOT_UTF_8)
        # Without a locale, nixfmt fails on an accent in the name that it is given, so it gets another one.
        status, answer = run_tool(NIXFMT, "--check", "--filename=staged.nix", text=file.content)
        if status == 0:
            continue
        error = re.match(rb"staged\.nix:(\d+):\d+:\n", answer)
        if status == 1 and answer == b"staged.nix: not formatted\n":
            unformatted = True
            faults.append(f"File {path} is not formatted.")
        elif status == 1 and error:
            invalid = True
            faults.append(f"File {path} is not valid Nix, line {int(error[1])}.")
        else:
            failed("nixfmt", status, at=f" on the file {path}")
    if invalid:
        faults.append("Correct what is not valid, then stage the file again.")
    if unformatted:
        faults.append("Run nix fmt, then stage the files again.")
    if faults:
        refuse("Commit refused: " + "\n".join(faults))


# The first lines that git itself writes: for a merge, a revert, the revert of a revert, and a commit for
# `git rebase --autosquash`.
WRITTEN_BY_GIT = re.compile(r'Merge \S.*|(?:Revert|Reapply) ".*"|(?:fixup|squash|amend)! \S.*')

TYPES = "build, chore, ci, docs, feat, fix, perf, refactor, revert, style, test"
FIRST_LINE = (
    "The first line must be a type, an optional scope in parentheses, a colon, one space and a description, "
    "for example fix(scripts): name the missing file."
)
TYPE = f"The type must be one of these {len(TYPES.split())}: {TYPES}."
BODY = "Leave one empty line before the body."
FOOTER = "A footer, such as BREAKING CHANGE, needs a text after its colon."
# In the order in which they are said.
FAULTS = (FIRST_LINE, TYPE, BODY, FOOTER)
# What the two tools say of a fault, and what is said here in its place: they quote the message. Their other reasons are
# for nothing that was ever tried.
COMMITTED_SAYS = {
    # It takes a first line that starts with # for a comment, also with a space in front.
    b'"type":"empty_commit"': FIRST_LINE,
    b'"error":"Missing type in the commit summary': FIRST_LINE,
    b'"type":"disallowed_commit_type"': TYPE,
    b'"error":"Incorrect body syntax': BODY,
    b'"error":"Incorrect conventional commit format': FOOTER,
}
CONVCO_SAYS = {
    b"FAIL  -  first line doesn't match ": FIRST_LINE,
    b"FAIL  -  wrong type: ": TYPE,
}


def faults_seen_by(tool: str, *arguments: str, says: dict[bytes, str], text: str, folder: str) -> set[str]:
    """What this tool refuses in a message, in our words. A reason that is not known gives all of them."""

    def run(text: str) -> tuple[int, bytes]:
        return run_tool(tool, *arguments, text=text.encode("utf-8"), folder=folder)

    status, answer = run(text)
    if status == 0:
        return set()
    if status != 1:
        failed(os.path.basename(tool), status)
    # convco ends with 1 when it fails, too.
    if run("chore: x")[0] != 0:
        could_not_run(f"{os.path.basename(tool)} refuses a message that is right")
    return {sentence for reason, sentence in says.items() if reason in answer} or set(FAULTS)


def making_again() -> bool:
    """Whether a cherry-pick, a revert or a rebase is under way: the message is then that of a commit that exists."""
    # Where the references are in a reftable, these two are no files.
    heads = ("CHERRY_PICK_HEAD", "REVERT_HEAD")
    return any(git("rev-parse", "--verify", "--quiet", head, accepted=(0, 1)) for head in heads) or any(
        os.path.exists(git_path(folder)) for folder in ("rebase-merge", "rebase-apply")
    )


def check_message_form(file: str):
    if "commits" not in asked_checks() or making_again():
        return
    message, cut = read_message(file)
    with started_git("stripspace", "--strip-comments", stdin=subprocess.PIPE) as process:
        # It reads all of it before it prints anything.
        stripped = process.communicate(message)[0]
    # The two tools fail on a text that is not in UTF-8. What is replaced here is never a part of the form.
    text = stripped.decode("utf-8", "replace")
    if not text:
        refuse("Commit refused: The message is empty, or holds only comment lines. Commit again, and write one.")
    if WRITTEN_BY_GIT.fullmatch(text.partition("\n")[0]):
        return
    with tempfile.TemporaryDirectory(prefix="git-checks-") as folder:
        # convco stops without a repository, and with one that has a reftable. This one is empty, and no setting of the
        # user's has a say in it.
        git(
            "init",
            "-q",
            "--ref-format=files",
            "--template=",
            folder,
            environment={name: value for name, value in os.environ.items() if not name.startswith("GIT_")},
        )
        seen = faults_seen_by(
            COMMITTED,
            "--config",
            COMMITTED_RULES,
            "--commit-file",
            "-",
            "--format",
            "json",
            says=COMMITTED_SAYS,
            # It takes a line that starts with # for a comment, whatever the mark is here.
            text=re.sub("^#", " #", text, flags=re.MULTILINE),
            folder=folder,
        ) | faults_seen_by(
            CONVCO, "-c", CONVCO_RULES, "check", "--from-stdin", says=CONVCO_SAYS, text=text, folder=folder
        )
    if seen:
        sentences = "\n".join(sentence for sentence in FAULTS if sentence in seen)
        refuse(f"Commit refused: {sentences}\n{reword(file, cut)}")


# --- The check of commits that exist.

# How git log shows the commits, to gitleaks and to this program: those that are named and no other, each in full, in the
# one form that gitleaks reads. Every option but the last holds against a setting of the user or of the repository. No
# setting makes today's git log start a program of the user to show a difference, and --no-ext-diff says so again; for a
# merge, see HISTORY_SETTINGS.
LOG_OPTIONS = [
    "--no-color",
    "--no-textconv",
    "--no-ext-diff",
    "--default-prefix",
    "--root",
    "--date=default",
    "--no-show-signature",
    "--no-abbrev-commit",
    "--inter-hunk-context=0",
    "--submodule=short",
    "--no-walk",
]
# How it shows a merge: what the merge itself changes, against the merge that git makes by itself. For a merge of three
# branches or more git has nothing of the kind: it shows the merge against each parent in turn.
MERGE_OF_TWO = "--remerge-diff"
MERGE_OF_MORE = "--diff-merges=separate"
# The settings that none of its options replaces. A text larger than the first one counts as binary. To show a merge, git
# merges again, and merge.default may name a program of the user for it. Git still starts one that the user has named text,
# or that a line merge=NAME in .git/info/attributes names. With the last setting, git does not warn of a branch or a tag
# whose name is the full name of a commit: gitleaks would take the warning for an error.
HISTORY_SETTINGS = {
    "core.bigFileThreshold": "512m",
    "core.attributesFile": "/dev/null",
    "merge.default": "text",
    "core.warnAmbiguousRefs": "false",
}
# The names of so many commits fit in one argument of gitleaks, which Linux limits to 131,072 bytes.
COMMITS_AT_ONCE = 1000
# A push may hold a thousand versions of a large file. Texts are read until they reach this size, then gitleaks reads them,
# and they go before the next ones are read. So neither the memory nor the temporary folder holds them all.
BYTES_AT_ONCE = 32_000_000

COMMIT_NAME = re.compile(r"[0-9a-f]{40}(?:[0-9a-f]{24})?")
FORM_OF_COMMITS = "git lists the commits in a form that the check does not know"


class Change(NamedTuple):
    """The names of a content and of the one that takes its place. The first is all zeros when there was none."""

    old: str
    new: str


class History:
    """The commits of the repository, as git and gitleaks show them from a folder that is empty: there they find no
    .gitattributes, no .gitleaksignore and no .gitleaks.toml of the repository."""

    def __init__(self, folder: str):
        self.folder = folder
        # What an option of git log cannot say. gitleaks finds git on PATH, there GITLEAKS_GIT. GIT_ATTR_SOURCE is needed
        # beside the empty folder, as attr.tree may name a commit with a .gitattributes. GIT_ATTR_NOSYSTEM is for
        # /etc/gitattributes.
        self.environment = GIT_ENVIRONMENT | {
            "PATH": os.path.dirname(GITLEAKS_GIT),
            "GIT_DIR": os.fsdecode(git("rev-parse", "--absolute-git-dir").removesuffix(b"\n")),
            "GIT_ATTR_SOURCE": empty_tree(),
            "GIT_ATTR_NOSYSTEM": "1",
            "GIT_CONFIG_COUNT": str(len(HISTORY_SETTINGS)),
        }
        for number, (name, value) in enumerate(HISTORY_SETTINGS.items()):
            self.environment |= {f"GIT_CONFIG_KEY_{number}": name, f"GIT_CONFIG_VALUE_{number}": value}
        # The settings of `git -c` would win over these.
        self.environment.pop("GIT_CONFIG_PARAMETERS", None)
        # The one place of attributes that is left. --text is not for every repository: with it, a binary file of 100 MB
        # takes minutes.
        self.options = LOG_OPTIONS + (["--text"] if os.path.exists(git_path("info/attributes")) else [])

    def started(self, *arguments: str):
        return started_git(*arguments, environment=self.environment, folder=self.folder)

    def commits(self, *revisions: str) -> dict[str, list[str]]:
        """The commits that git rev-list gives, in its order, each with the other names on its line."""
        with self.started("rev-list", *revisions) as process:
            lines = [line.split(" ") for line in process.stdout.read().decode("ascii", "replace").splitlines()]
        if not all(COMMIT_NAME.fullmatch(name) for line in lines for name in line):
            could_not_run(FORM_OF_COMMITS)
        return {commit: others for commit, *others in lines}

    def read_patches(self, commits: list[str], merges: str) -> tuple[int, dict[Change, list[range]], dict[Change, int]]:
        """What these commits add in lines of text: how many bytes, as gitleaks counts them; the numbers of the lines, for
        each change of a content, where lines that are only taken out give an empty range, and no range means that git does
        not show the lines, as one of the two contents is binary; and how many bytes each change adds, in one showing."""
        size = lines = announced = 0
        in_line = False
        added = {}
        sizes = Counter()
        ranges = []
        change = None
        with self.started(
            "log",
            "--patch",
            "--numstat",
            "--full-index",
            # As gitleaks asks for it. With some context, git may show the same change with other lines.
            "--unified=0",
            "--format=",
            # With > in place of +, an added line looks like no other.
            "--output-indicator-new=>",
            *self.options,
            merges,
            *commits,
        ) as process:
            for line in process.stdout:
                if line.startswith(b">"):
                    lines += 1
                    size += len(line) - 1
                    sizes[change] += len(line) - 1
                elif in_line and line.startswith(b"\\"):
                    # "\ No newline at end of file": the line break before it is git's.
                    size -= 1
                    sizes[change] -= 1
                elif names := re.match(rb"index ([0-9a-f]+)\.\.([0-9a-f]+)", line):
                    # Shown once for each parent of a merge, a change has the same lines each time.
                    change = Change(names[1].decode("ascii"), names[2].decode("ascii"))
                    ranges = added[change] = []
                    sizes[change] = 0
                elif hunk := HUNK.match(line):
                    first, count = int(hunk[1]), int(hunk[2] or 1)
                    ranges.append(range(first, first + count))
                elif number := re.match(rb"(\d+)\t", line):
                    announced += int(number[1])
                in_line = line.startswith(b">")
        # A file that changes its kind is shown as deleted and new, and may be announced with fewer lines.
        if lines < announced:
            could_not_run("git does not show all the lines that the commits add")
        return size, added, sizes

    def listed(self, commits: list[str], merges: str, *options: str) -> Iterator[tuple[str, Iterator[bytes]]]:
        """Each commit, with the fields that git log prints of its files with these options. A merge of three branches or
        more comes once for each of its parents."""
        with self.started(
            "log", "--format=%x00%x00%H", "-z", *options, *self.options, merges, *commits
        ) as process:
            listed = process.stdout.read()
        record = re.compile(rb"\0\0([0-9a-f]+)\0(?:\n((?:[^\0]+\0)*))?(?=\0\0|\Z)")
        position = 0
        while position < len(listed):
            commit = record.match(listed, position)
            if not commit:
                could_not_run("git lists the files of the commits in a form that the check does not know")
            yield commit[1].decode("ascii"), iter((commit[2] or b"").split(b"\0")[:-1])
            position = commit.end()

    def changed(
        self, commits: list[str], merges: str
    ) -> tuple[dict[tuple[str, str], list[Change | None]], dict[str, list[tuple[bytes, Change | None]]]]:
        """Each commit with each path that it adds, changes or moves a file to, and the change of the content for each time
        that git lists the two, or None for what is not a regular file. And for each commit, the files that gitleaks leaves
        out of what git log shows, each time, and says nothing: those whose path before the commit ends in a backslash
        (go-gitdiff 0.9.1 of gitleaks, parseQuotedName: the first name of "diff --git" does not end there), with the
        change of the content, or None for what is not a regular file and is not deleted."""
        changed, left_out = {}, {}
        for commit, fields in self.listed(commits, merges, "--raw", "--no-abbrev"):
            for field in fields:
                _, mode, old, new, status = field.decode("ascii").split(" ")
                before = path = next(fields)
                if status[0] in "RC":  # moved, or with a setting of the user copied: the first path is the old one
                    path = next(fields)
                if status == "T":  # a link or a submodule becomes a file, which a patch shows as a new one
                    old = "0" * len(new)
                change = Change(old, new) if mode in ("100644", "100755") else None
                if before.endswith(b"\\"):
                    # One that is deleted adds nothing, which its change says.
                    left_out.setdefault(commit, []).append((path, Change(old, new) if status == "D" else change))
                if status != "D":
                    changed.setdefault((commit, decoded(path)), []).append(change)
        return changed, left_out

    def scan(
        self, commits: list[str], merges: str, left_out: dict[str, list[tuple[bytes, Change | None]]]
    ) -> tuple[list[dict], dict[Change, list[range]]]:
        """What gitleaks reports in these commits, each with its name, once it has read all that they add but the files that
        it leaves out (left_out, as changed gives it), which scan_texts reads whole in its place; and which lines they add,
        as read_patches gives them."""
        options = ["--pretty=medium", *self.options, merges, *commits]
        # Without --platform=none, gitleaks logs an error for an address of the remote that it cannot read.
        report, log = run_gitleaks(
            "git",
            ".",
            "--platform=none",
            f"--log-opts={' '.join(options)}",
            folder=self.folder,
            environment=self.environment,
        )
        size, added, sizes = self.read_patches(commits, merges)
        all_read = scanned(log) == size
        if len(commits) == 1:
            commit = commits[0]
            if not all_read:
                # The one case known: a file that gitleaks leaves out. scan_texts reads it whole, but not a link or a
                # submodule: these have no change, so their bytes stay missing.
                dropped = left_out.get(commit, [])
                if scanned(log) + sum(sizes[change] for _, change in dropped) != size:
                    unread = sorted(decoded(path) for path, change in dropped if change is None)
                    if unread:
                        could_not_run(f"{place(commit, unread[0])}, gitleaks does not read it whole")
                    could_not_run(f"Commit {short(commit)}, gitleaks does not read all that it adds")
            return [found | {"Commit": commit} for found in report], added
        # gitleaks loses the name of the commit after the word "commit" in what git says of a conflict, and after a date
        # that it cannot read. Where it leaves out the first file of a commit, it gives the next ones the name of the
        # commit before, as it takes the name from the lines above each file.
        if all_read and all(found["Commit"] for found in report) and not any(commit in left_out for commit in commits):
            return report, added
        half = len(commits) // 2
        report = [found for part in (commits[:half], commits[half:]) for found in self.scan(part, merges, left_out)[0]]
        return report, added


def as_gitleaks_gives(path: str) -> str:
    """The path with U+FFFD for each byte that is not UTF-8, and without a slash in front."""
    return re.sub("[\udc80-\udcff]", "\ufffd", path).removeprefix("/")


def fingerprint(commit: str, path: str, rule: str, line: int) -> str:
    """As gitleaks gives it, with its accents, but for the characters that do not print: a line break in the name of a file
    becomes \\n. .gitleaksignore takes what is printed."""
    printed = "".join(
        char if char.isprintable() else char.encode("unicode_escape").decode("ascii") for char in path
    )
    return f"{commit}:{printed}:{rule}:{line}"


def scan_commits(revisions: list[str], exceptions: set[str]) -> list[Finding]:
    """The possible secrets in the content and in the messages of the commits that git rev-list gives for these arguments,
    in its order. The exceptions are fingerprints."""
    findings = set()
    with own_folder() as folder:
        history = History(folder)
        commits = history.commits(*revisions)
        for batch in batched(commits, COMMITS_AT_ONCE):
            parents_of = history.commits("--no-walk", "--parents", *batch)
            more = [commit for commit in batch if len(parents_of[commit]) > 2]
            others = [commit for commit in batch if len(parents_of[commit]) <= 2]
            for part, merges in ((others, MERGE_OF_TWO), (more, MERGE_OF_MORE)):
                if part:
                    findings |= scan_content(history, part, merges, parents_of)
    findings = {finding for finding in findings if finding.fingerprint not in exceptions}
    for batch in batched(commits, COMMITS_AT_ONCE):
        # What git log prints of a message stops at a NUL byte. In the commit itself, the message follows the first empty
        # line.
        texts = contents("commit", "a commit", list(batch))
        messages = {(commit, ""): text.partition(b"\n\n")[2] for commit, text in zip(batch, texts, strict=True)}
        findings |= set(scan_folder(messages, allow_comment=False))
    order = {commit: number for number, commit in enumerate(commits)}
    return sorted(findings, key=lambda finding: (order[finding.commit], finding))


def in_parts(names: dict[tuple[str, str], str]) -> Iterator[dict[tuple[str, str], bytes]]:
    """The texts that have these names, under the same keys, as many at a time as BYTES_AT_ONCE says. Each part is gone when
    the next one is asked for. Binary contents are left out."""
    part, size = {}, 0
    for key, text in zip(names, contents("blob", "a file of a commit", list(names.values())), strict=True):
        if text is None:
            continue
        part[key] = text
        size += len(text)
        if size >= BYTES_AT_ONCE:
            yield part
            part.clear()
            size = 0
    yield part


def scan_texts(files: dict[tuple[str, str], list[Change | None]], added: dict[Change, list[range]]) -> list[Finding]:
    """The possible secrets in these files of commits, each read whole, that have a line that the commit adds: one that is new
    each time that the file is shown. files is what History.changed gives, and added what History.read_patches does."""
    lines = {}  # for each file, the new ones, once for each time
    commits = {}  # that have the same content at the same path: it is read once, and a rule may look at the path too
    for (commit, path), changes in files.items():
        if None in changes:
            continue
        lines[commit, path] = []
        for change in changes:
            if change.old == change.new:  # a file that only moves, or gets another mode
                ranges = []
            elif change not in added:
                could_not_run(f"{place(commit, path)}, git does not show what changes in it")
            else:
                ranges = added[change] or [range(1, sys.maxsize)]
            lines[commit, path].append([numbers for numbers in ranges if numbers])
        if all(lines[commit, path]):
            commits.setdefault((path, changes[0].new), []).append(commit)

    def touched(commit: str, found: Finding) -> bool:
        return any(
            all(any(line in numbers for numbers in ranges) for ranges in lines[commit, found.path])
            for line in range(found.first_line, found.last_line + 1)
        )

    names = {(those[0], path): name for (path, name), those in commits.items()}
    findings = []
    for part in in_parts(names) if names else ():
        for found in scan_folder(part, allow_comment=True):
            for commit in commits[found.path, names[found.commit, found.path]]:
                # A finding on the name alone is at line 0, which is never new. scan_content looks at the names.
                if touched(commit, found):
                    printed = fingerprint(commit, as_gitleaks_gives(found.path), found.rule, found.first_line)
                    findings.append(replace(found, commit=commit, fingerprint=printed))
    return findings


def in_a_parent(history: History, findings: list[Finding]) -> set[Finding]:
    """Those of these findings, each in a merge of two, whose lines, from the first to the last, stand together in that file
    in one of the parents already. When a merge keeps two keys that the branches have added at the same place, git takes the
    first and the last line of one of them for new ones, as both keys have the same."""
    if not findings:
        return set()
    files = {}
    for one in findings:
        files.setdefault((one.commit, one.path), []).append(one)
    against, _ = history.changed(list({commit: None for commit, _ in files}), MERGE_OF_MORE)
    known = set()
    for file, those in files.items():
        changes = against.get(file, [])
        if len(changes) < 2:  # a parent has the same file
            known.update(those)
            continue
        names = [changes[0].new, *(change.old for change in changes if change.old.strip("0"))]
        texts = [text and b"\n" + text + b"\n" for text in contents("blob", "a file of a commit", names)]
        lines = texts[0].split(b"\n")
        for one in those:
            block = b"\n".join([b"", *lines[one.first_line : one.last_line + 1], b""])
            if any(text and block in text for text in texts[1:]):
                known.add(one)
    return known


def scan_content(
    history: History, commits: list[str], merges: str, parents_of: dict[str, list[str]]
) -> set[Finding]:
    """The possible secrets in what these commits add, whatever the exceptions."""
    changed, left_out = history.changed(commits, merges)
    report, added = history.scan(commits, merges, left_out)
    # gitleaks gives a value twice when it finds it as it stands and again once decoded; the tags tell the two apart.
    shown = Counter(
        ((found["Commit"], found["File"], found["RuleID"], found["StartLine"]), tuple(found["Tags"]))
        for found in report
    )
    reported = Counter()
    for (key, _), times in shown.items():
        reported[key] = max(reported[key], times)

    def own(commit: str, times: int) -> bool:
        """Whether the merge itself brings what is seen so many times. A merge of three branches or more is shown against
        each of its parents: what it brings is seen each time, what a parent already has is not seen against that one."""
        return merges != MERGE_OF_MORE or times >= len(parents_of[commit])

    files = {(commit, path): changes for (commit, path), changes in changed.items() if own(commit, len(changes))}

    def last_line(found: dict, path: str) -> int:
        """The last line of what gitleaks reports. Where a text ends without a line break, gitleaks gives the first line of a
        secret as its last, and 0 as its last column: it then ends where the text does."""
        if found["EndColumn"]:
            return found["EndLine"]
        changes = changed.get((found["Commit"], path), ())
        new = [lines[-1] for change in changes for lines in added.get(change, ()) if lines]
        return max(new, default=found["EndLine"])

    def at(one: Finding, line: int) -> tuple[str, str, str, int]:
        return one.commit, one.path, one.rule, line

    real = {(commit, as_gitleaks_gives(path)): path for commit, path in changed}
    findings = set()
    ends = {}  # for the place of each of these findings, its last line, or those of several that start there
    for found in report:
        commit, file, rule, line = found["Commit"], found["File"], found["RuleID"], found["StartLine"]
        # The names are looked at below, for binary files too.
        if rule == KEY_CONTAINER or not own(commit, reported[commit, file, rule, line]):
            continue
        # For a file that had a conflict, gitleaks puts b/ in front of its path.
        path = real.get((commit, file)) or real.get((commit, file.removeprefix("b/")), file)
        one = Finding(commit, path, line, line, rule, fingerprint(commit, file, rule, line))
        findings.add(one)
        ends.setdefault(at(one, line), set()).add(last_line(found, path))

    # A secret that both readings find is told once, with the line and the fingerprint that the added lines alone give it.
    # Read whole, the same secret may start on a line above, which the commit does not add. It then ends on the same line:
    # one that ends elsewhere is another secret.
    whole = scan_texts(files, added)
    start_above = ends.keys() - {at(one, one.first_line) for one in whole}
    only_whole = [
        one
        for one in whole
        if at(one, one.first_line) not in ends
        and not any(
            one.last_line in ends[at(one, line)]
            for line in range(one.first_line, one.last_line + 1)
            if at(one, line) in start_above
        )
    ]
    # Not where git shows no line of the text: each then counts as new.
    merged = [
        one
        for one in only_whole
        if len(parents_of[one.commit]) == 2 and all(added.get(change) for change in files[one.commit, one.path])
    ]
    findings.update(set(only_whole) - in_a_parent(history, merged))
    for commit, path in files:
        if is_key_container(path):
            printed = fingerprint(commit, as_gitleaks_gives(path), KEY_CONTAINER, 0)
            findings.add(Finding(commit, path, 0, 0, KEY_CONTAINER, printed))
    return findings


def pushed() -> list[str]:
    """What git is about to push, as it says on the standard input: a line for each reference, with its name here, the
    commit, its name there, and the commit that the remote has. A name here may hold spaces."""
    if sys.stdin is None:
        could_not_run("git gives no list of what is pushed")
    commits = []
    listed = sys.stdin.buffer.read()
    for line in listed.removesuffix(b"\n").split(b"\n") if listed else []:
        fields = line.decode("ascii", "replace").rsplit(" ", 3)
        if len(fields) != 4 or not COMMIT_NAME.fullmatch(fields[1]) or not COMMIT_NAME.fullmatch(fields[3]):
            could_not_run("git lists what is pushed in a form that the check does not know")
        # A name of zeros: the reference is deleted there.
        if fields[1].strip("0"):
            commits.append(fields[1])
    return commits


def recorded_exceptions() -> set[str]:
    """The lines of .gitleaksignore in the last commit. They are fingerprints, which name a commit; an entry without one is
    equal to none, so it does not count."""
    # It prints nothing, with status 1, without a last commit or without the file in it.
    name = git("rev-parse", "--verify", "--quiet", "HEAD:.gitleaksignore", accepted=(0, 1))
    if not name:
        return set()
    return {line.strip() for line in decoded(git("cat-file", "-p", name.decode("ascii").strip())).split("\n")}


def check_push():
    commits = pushed()
    if not commits:
        return
    # In this order, no commit comes before one that was made on it, whatever the dates say.
    findings = scan_commits(["--topo-order", *commits, "--not", "--remotes"], recorded_exceptions())
    if not findings:
        return
    # So a rebase that starts at the last one meets them all.
    oldest = findings[-1].commit
    parents = git("rev-list", "--parents", "--max-count=1", oldest, "--").split()[1:]
    start = f"{short(oldest)}^" if parents else "--root"
    # With this option, the rebase makes a later merge again, and the commits that it brings, such as those of a pull, stay
    # as they are: the remote may have them. But git then offers no way to edit a merge.
    option = "--rebase-merges " if len(parents) < 2 else ""
    content = any(finding.path for finding in findings)
    message = any(not finding.path for finding in findings)
    advice = "Take a real secret out of the commit" if content else "Reword the message"
    if content and message:
        advice += ", and reword the message"
    advice += (
        ": on the branch that holds it, with git commit --amend if it is the last commit, "
        f"with git rebase -i {option}{start} if it is an older one."
    )
    if content:
        advice += (
            " If it is not a secret, put its fingerprint on a line of the file .gitleaksignore, at the top of the "
            "repository, and commit that file."
        )
    refuse(f"{refused('Push', findings)}\n{places(findings)}\n{advice} Then push again.")


def print_history(revisions: list[str]):
    if not revisions:
        could_not_run("git-checks history was not told which commits to read")
    # Such as two arguments between one pair of quotes.
    if any(" " in revision for revision in revisions):
        could_not_run("git-checks history takes no argument with a space")
    # Without this, nobody would hear that a wrong name of an author, or the option --quiet, leaves nothing to read.
    if not git("rev-list", "--max-count=1", *revisions, "--"):
        could_not_run("no commit fits what git-checks history was given")
    findings = scan_commits(revisions, set())
    for finding in findings:
        print(finding.fingerprint or fingerprint(finding.commit, "message", finding.rule, finding.first_line))
    sys.exit(1 if findings else 0)


# --- How a finding is said.


@cache
def short(commit: str) -> str:
    return git("rev-parse", "--short=7", commit).decode("ascii").strip()


def place(commit: str, path: str) -> str:
    if commit:
        return f"Commit {short(commit)}, " + (f"file {escaped(path)}" if path else "its message")
    return f"File {escaped(path)}" if path else "The message"


def refused(what: str, findings: list[Finding]) -> str:
    count = len(findings)
    return f"{what} refused: {count} possible secret{'' if count == 1 else 's'}."


def places(findings: list[Finding]) -> str:
    lines = []
    for finding in findings:
        line = f", line {finding.first_line}" if finding.first_line else ""
        lines.append(f"{place(finding.commit, finding.path)}{line}, rule {finding.rule}.")
        if finding.fingerprint:
            lines.append(f"Fingerprint: {finding.fingerprint}")
    return "\n".join(lines)


# --- The command.


def main(arguments: list[str]):
    match arguments:
        case ["secrets"]:
            secrets_in_files()
        case ["secrets", message]:
            secrets_in_message(message)
        case ["secrets", _, _]:  # the name of the remote and its address
            check_push()
        case ["secrets", *others]:
            could_not_run(f"the check of secrets does not know an event with {len(others)} arguments")
        case ["formatting"]:
            check_formatting()
        case ["commits", message]:
            check_message_form(message)
        case ["history", *revisions]:
            print_history(revisions)
        case _:
            could_not_run("git-checks was not told what to check")


SIGNALS = (signal.SIGHUP, signal.SIGINT, signal.SIGTERM)


def stopped(number, _):
    # A second one must not stop the cleaning up: own_folder counts on it.
    for other in SIGNALS:
        signal.signal(other, signal.SIG_IGN)
    could_not_run(f"the check was stopped by {signal.Signals(number).name}", STOPPED)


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
        could_not_run(
            f"an unexpected {type(error).__name__}, at line {lines[-1]} of git-checks",
            NO_ROOM if isinstance(error, (OSError, MemoryError)) else OURS,
        )
