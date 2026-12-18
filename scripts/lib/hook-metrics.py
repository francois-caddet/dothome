#!/usr/bin/env python3
"""The metrics that hooks reported, read from the hook-result entries of a Claude Code debug file (claude --debug-file).

Usage: hook-metrics.py DEBUG_FILE
The file holds one entry per line, "<time> [<LEVEL>] <message>"; a message that spans several lines is stored as one
JSON string, which is decoded first. Claude Code logs each command hook's result, whether the hook ran in the
foreground or in the background, as the message "Hook <name> (<event>) <outcome>:", with " status code N" after the
colon when the outcome is "error" and the exit code is known; then, when there is output, a newline and the output:
the hook's stdout alone, or a "stdout:" part and a "stderr:" part (plan fact 11). Rows, one per line, in file order:
- "hook LINE LEVEL EVENT OUTCOME CODE METRICS" for each line of a hook's stdout that is a JSON object with a "metrics"
  object; CODE is the status code or "-", METRICS the metrics object as JSON with its keys sorted;
- "hidden LINE LEVEL" for an entry the log wrote as "[hidden for privacy]";
- "too-long LINE LEVEL EVENT OUTCOME" for a result whose output the log replaced by "output not logged: it has N
  characters";
- "unparsed LINE LEVEL EVENT OUTCOME" for a line of a hook's stdout that starts with "{" and is not JSON;
- "dropped LINE LEVEL N" for the log's note that it did not write N lines before this one ("debug messages not
  logged: N since the line above", written when its writes fall over 10 s behind with over 1 MiB waiting);
- "drain-off LINE LEVEL" for the log's notice that the lines still queued at exit are dropped ("Sync exit drain off
  for this process: ...").
The rows other than "hook" are entries whose metrics, if they had any, cannot be read, or notes that entries are
missing; the checks name them. The file is split into lines at each newline only, as the log writes it, and a
carriage return before a newline is dropped. Exit 0 when the file was read, with or without rows; exit 2 when it
could not be read, reading it raised an error this reader does not expect (named on stderr; the rows printed before
it are then incomplete), or the usage is wrong.
"""
import json
import re
import sys

ENTRY = re.compile(r"(\S+) \[([A-Z]+)\] (.*)")
RESULT = re.compile(r"Hook (.*) \(([A-Za-z]+)\) ([a-z_]+):(?: status code (-?[0-9]+))?")
HIDDEN = "[hidden for privacy]"
TOO_LONG = "output not logged: it has "
DROPPED = re.compile(r"debug messages not logged: ([0-9]+) since the line above, .*")
DRAIN_OFF = "Sync exit drain off for this process: "


def stdout_part(output):
    """The hook's stdout, within the output of its result message."""
    if output.startswith("stdout:\n"):
        return output[len("stdout:\n"):].split("\nstderr:\n", 1)[0]
    if output.startswith("stderr:\n"):
        return ""
    return output


def main():
    if len(sys.argv) != 2:
        print("hook-metrics: usage: hook-metrics.py DEBUG_FILE", file=sys.stderr)
        return 2
    try:
        with open(sys.argv[1], encoding="utf-8", errors="replace", newline="") as f:
            lines = f.read().split("\n")
    except OSError as e:
        print("hook-metrics: cannot read %s: %s" % (sys.argv[1], e.strerror), file=sys.stderr)
        return 2
    for number, line in enumerate(lines, 1):
        if line.endswith("\r"):
            line = line[:-1]
        entry = ENTRY.fullmatch(line)
        if entry is None:
            continue
        level, message = entry.group(2), entry.group(3)
        if message.startswith('"'):
            try:
                decoded = json.loads(message)
            except ValueError:
                decoded = None
            if isinstance(decoded, str):
                message = decoded
        if message == HIDDEN:
            print("hidden %d %s" % (number, level))
            continue
        dropped = DROPPED.fullmatch(message)
        if dropped is not None:
            print("dropped %d %s %s" % (number, level, dropped.group(1)))
            continue
        if message.startswith(DRAIN_OFF):
            print("drain-off %d %s" % (number, level))
            continue
        head, _, output = message.partition("\n")
        result = RESULT.fullmatch(head)
        if result is None:
            continue
        event, outcome, code = result.group(2), result.group(3), result.group(4) or "-"
        if output.startswith(TOO_LONG) and "\n" not in output:
            print("too-long %d %s %s %s" % (number, level, event, outcome))
            continue
        for text in stdout_part(output).split("\n"):
            text = text.strip()
            if not text.startswith("{"):
                continue
            try:
                value = json.loads(text)
            except ValueError:
                print("unparsed %d %s %s %s" % (number, level, event, outcome))
                continue
            if isinstance(value, dict) and isinstance(value.get("metrics"), dict):
                print("hook %d %s %s %s %s %s" % (number, level, event, outcome, code,
                                                  json.dumps(value["metrics"], sort_keys=True)))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as e:
        print("hook-metrics: could not read %s: %s: %s" % (sys.argv[1], type(e).__name__, e), file=sys.stderr)
        sys.exit(2)
