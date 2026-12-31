"""A run as plain text to listen to: one numbered paragraph for each entry of the session."""

import re
from collections.abc import Iterator
from pathlib import Path

from skilltrial import copies
from skilltrial.record import CannotRead, Entry, cells_of, entries_in, read_entries, read_json, reading

# What moves the cursor, sets colours or names the window: a title that ends with BEL or ESC and a backslash, a
# sequence that begins with ESC and a bracket, and ESC with one more character.
FOR_THE_TERMINAL = re.compile(r"\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1b\[[0-?]*[ -/]*[@-~]|\x1b.")
NOT_FOR_THE_EAR = re.compile(r"[\x00-\x08\x0b-\x1f\x7f-\x9f\u2500-\u259f]")
DRAWN_LINE = re.compile(r"[\s=~^_*#+|:-]{3,}")


def paragraphs(run: Path) -> Iterator[str]:
    """Return the paragraphs, also of a run that cannot be judged. Raise CannotRead when it has no session to read."""
    for file, entries in sessions_in(run):
        with reading(file):
            results = {cell.result.number: cell.number for cell in cells_of(entries) if cell.result}
            for entry in entries:
                lines = [line for part in parts(entry, results) for line in plain_lines(part)]
                yield f"Entry {entry.number}. " + "\n".join(lines)


def sessions_in(run: Path) -> list[tuple[str, list[Entry]]]:
    """Return the file and the entries of the session that a driver led, or else of each session of the user."""
    if (run / "outside" / "end.json").exists():
        end = read_json(run, "end.json")
        entries = read_entries(run, end, check=False)
        return [(f"inside/{end['session']['file']}", entries)]
    # Where prime-agent keeps its sessions when it is given no other place, as by the command `session`.
    folder = "cfg/sessions"
    with reading(f"inside/{folder}"):
        try:
            names = copies.names_in(run / "inside", *folder.split("/"))
        except FileNotFoundError:
            names = []
    found = []
    for path in (f"{folder}/{name}" for name in names if name.endswith(".jsonl")):
        with reading(f"inside/{path}"):
            content = copies.read_file(run / "inside", *path.split("/"))
            found.append((f"inside/{path}", entries_in(content, path)))
    if not found:
        raise CannotRead(f"In {run}, there is neither outside/end.json nor a session in inside/{folder}.")
    return sorted(found, key=lambda session: session[1][0].time)


def parts(entry: Entry, results: dict[int, int]) -> Iterator[str]:
    """Return who speaks or what ran, and what was said or shown."""
    raw = entry.raw
    match entry.kind:
        case "user":
            yield f"The user says: {entry.text}"
        case "assistant":
            yield from said_by_the_model(raw)
        case "result":
            of = f"of the cell in entry {results[entry.number]}"
            yield f"The result {of}: {entry.text}" if entry.text.strip() else f"The result {of} is empty."
        case "notice":
            yield f"A notice from prime-agent: {entry.text}"
        case "session":
            yield "The session begins."
        case "model_change":
            yield f"The model is {raw.get('modelId')}."
        case "thinking_level_change":
            yield f"The thinking level is {raw.get('thinkingLevel')}."
        case "session_state":
            yield f"The session is {raw.get('state', {}).get('status')}."
        case kind:
            yield f"A line of prime-agent about its {kind.replace('_', ' ')}."


def said_by_the_model(message: dict) -> Iterator[str]:
    said = []
    for part in message["content"]:
        match part:
            case {"type": "thinking", "thinking": thought} if thought.strip():
                said.append(f"The model thinks: {thought}")
            case {"type": "text", "text": text} if text.strip():
                said.append(f"The model says: {text}")
            case {"type": "toolCall", "arguments": arguments}:
                said.append(f"The model runs this code: {arguments.get('code', arguments)}")
    yield from said or ["The model says nothing."]
    match message.get("stopReason"):
        case "length":
            yield "Here the answer was cut at the limit of length."
        case "error":
            yield f"The server gave an error: {message.get('errorMessage')}"
        case "aborted":
            yield "Here the answer was broken off."


def plain_lines(text: str) -> Iterator[str]:
    """Return the lines that have something to say, without what a terminal would obey and without drawings."""
    text = FOR_THE_TERMINAL.sub("", text.replace("\r\n", "\n")).replace("\t", " ")
    for line in NOT_FOR_THE_EAR.sub("", text).splitlines():
        if line.strip() and not DRAWN_LINE.fullmatch(line):
            yield line.rstrip()
