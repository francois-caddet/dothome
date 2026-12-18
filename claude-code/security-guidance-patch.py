#!/usr/bin/env python3
"""Patch a copy of security-guidance in place (dothome, design decision 12).

Usage: security-guidance-patch.py PLUGIN PYTHON CLAUDE CHOICE
  PLUGIN  the copy to patch (claude-code/security-guidance.nix copies the upstream folder first)
  PYTHON  the interpreter every hook runs under (a python3.withPackages with claude-agent-sdk)
  CLAUDE  the Claude Code the commit reviewer runs
  CHOICE  the prompt hook: keep, drop, or a time limit in seconds

1. The texts that tell Claude to act on findings are rewritten (decision 12): the findings preamble in hooks/llm.py
   and hooks/review_api.py, CONTINUATION_SUFFIX and the last sentence of NO_EDIT_RECORD_NOTE in
   hooks/security_reminder_hook.py, and every rewakeMessage in hooks/hooks.json.
2. hooks/sg-python.sh, which every hook command runs, becomes a launcher that runs PYTHON with ENABLE_STOP_REVIEW=0
   and SG_AGENTIC_CLI_PATH=CLAUDE, whatever PATH and PYTHON* variables the session passes on.
3. The UserPromptSubmit hook is kept, dropped, or given CHOICE seconds.

Every check runs before anything is written. A text not there exactly once in its source form (as whole lines, with
the line ends of the three Python files as they are: a Python file with CRLF line ends is refused, never converted), a
guarded line not there exactly once, a hooks.json of another shape, a "hooks" key in .claude-plugin/plugin.json (hooks
declared outside hooks/hooks.json), an old text in any other file under hooks/, one of the five files the patch writes
being a link, or patched texts that still hold an old text or whose rewakeMessage values are not 6 times the new text
stop the build with a "security-guidance: ..." message (exit 1), so an upstream change cannot leave an old
instruction, another Python or the end-of-turn review in place. Outside the rewritten blocks, the three Python files
keep upstream's bytes; hooks.json is read as JSON and written again by json.dumps (CRLF line ends there are not
refused, and are not kept), and sg-python.sh is replaced whole. Once all five are written, each is read back and must
hold, byte for byte, the text written for it (a write that landed on another of the five, through a hard link, is
refused, after the writes).
Tested by scripts/test-security-guidance-patch.sh.
"""
import json
import os
import re
import sys

# The new text, from the design (decision 12), and its form at the end of a preamble that leads into the list.
NEW = ("Report these findings to the user now, each with its file, line, what it claims and your reading of it. "
       "Do not change any code or any commit to address them unless the user asks you to. "
       "Then continue with the user's original request, or keep waiting for their reply.")
NEW_LIST = NEW[:-1] + ":"
HEAD = "The following issues were flagged by automated security review. "

# (file, what, old lines, new lines): each block of old lines must be there exactly once, as whole lines.
EDITS = [
    ("llm.py", "the findings preamble",
     ['        "' + HEAD + "Address each, or briefly note why it doesn't apply. Valid reasons to proceed without "
      "changes: the user explicitly asked for this and you've already surfaced the security tradeoffs, or the "
      "pattern isn't actually exploitable in this context. Do not dismiss findings solely because the service is "
      'internal-only — internal services are common SSRF/IDOR targets:",'],
     ['        "' + HEAD + NEW_LIST + '",']),
    ("review_api.py", "the findings preamble",
     ['        "' + HEAD + '"',
      '        "Address each, or briefly note why it doesn\'t apply. Valid reasons "',
      '        "to proceed without changes: the user explicitly asked for this and "',
      '        "you\'ve already surfaced the security tradeoffs, or the pattern "',
      '        "isn\'t actually exploitable in this context. Do not dismiss "',
      '        "findings solely because the service is internal-only — internal "',
      '        "services are common SSRF/IDOR targets:",'],
     ['        "' + HEAD + '"',
      '        "Report these findings to the user now, each with its file, line, "',
      '        "what it claims and your reading of it. Do not change any code or any "',
      '        "commit to address them unless the user asks you to. Then continue "',
      '        "with the user\'s original request, or keep waiting for their reply:",']),
    ("security_reminder_hook.py", "CONTINUATION_SUFFIX",
     ['CONTINUATION_SUFFIX = (',
      '    "\\n\\nAfter addressing or acknowledging this finding, continue with the "',
      '    "user\'s original request or continue waiting for their reply — this "',
      '    "review is supplementary feedback, not a replacement for your previous "',
      '    "response."',
      ')'],
     ['CONTINUATION_SUFFIX = (',
      '    "\\n\\nReport these findings to the user now, each with its file, line, "',
      '    "what it claims and your reading of it. Do not change any code or any "',
      '    "commit to address them unless the user asks you to. Then continue with "',
      '    "the user\'s original request, or keep waiting for their reply."',
      ')']),
    ("security_reminder_hook.py", "the last sentence of NO_EDIT_RECORD_NOTE",
     ['    "it. If it is your change, handle the finding as usual."'],
     ['    "it. If it is your change, report it the same way and do not fix it unless the user asks you to."']),
]
# Lines the launcher relies on, each there exactly once: the switch it sets, and the read of the claude it names.
GUARDS = [
    ("security_reminder_hook.py", "the ENABLE_STOP_REVIEW switch",
     'ENABLE_STOP_REVIEW = os.environ.get("ENABLE_STOP_REVIEW", "1") != "0"'),
    ("llm.py", "the SG_AGENTIC_CLI_PATH read",
     '    cli_path = os.environ.get("SG_AGENTIC_CLI_PATH")'),
]
OLD_COMMIT_REWAKE = ("Background security review of committed or pushed changes — address or acknowledge the "
                     "findings below, then continue with the user's original request or continue waiting for their "
                     "reply:")
OLD_STOP_REWAKE = ("Background security review feedback — address or acknowledge the findings below, then "
                   "continue with the user's original request or continue waiting for their reply. This is "
                   "supplementary, not a replacement for your previous response:")
EVENTS = ["PostToolUse", "SessionStart", "Stop", "UserPromptSubmit"]
COMMAND = re.compile(r'^bash "\$\{CLAUDE_PLUGIN_ROOT\}/hooks/sg-python\.sh" '
                     r'"\$\{CLAUDE_PLUGIN_ROOT\}/hooks/([A-Za-z0-9_]+\.py)"$')
# Pieces of the old texts; none may be left in a patched file.
OLD_FRAGMENTS = ("Address each, or briefly note", "Valid reasons to proceed without", "Do not dismiss findings",
                 "address or acknowledge the findings", "After addressing or acknowledging",
                 "handle the finding as usual", "supplementary feedback", "This is supplementary")
LAUNCHER = """#!/usr/bin/env bash
# Written by dothome's claude-code/security-guidance.nix in place of upstream's interpreter search (design decision 12).
# Every hook runs under the Nix Python that has claude_agent_sdk, whatever interpreters are on PATH and whatever
# PYTHON* or NIX_PYTHON* variables the session passes on (python -I is not usable: the hooks import their sibling
# modules from the script's folder). ENABLE_STOP_REVIEW=0 turns off the end-of-turn review, and SG_AGENTIC_CLI_PATH
# names the Claude Code that the commit reviewer runs.
for v in "${!PYTHON@}" "${!NIX_PYTHON@}"; do
  unset "$v"
done
unset SG_LAUNCHER_FALLBACK
export PYTHONUTF8=1 PYTHONNOUSERSITE=1 ENABLE_STOP_REVIEW=0
export SG_AGENTIC_CLI_PATH='@CLAUDE@'
exec '@PYTHON@' "$@"
"""


def stop(message):
    print("security-guidance: " + message, file=sys.stderr)
    sys.exit(1)


def blocks(text, block):
    """The line numbers at which BLOCK, a list of whole lines, starts in TEXT."""
    lines = text.split("\n")
    n = len(block)
    return [i for i in range(len(lines) - n + 1) if lines[i:i + n] == block]


def rewrite(text, old, new):
    """TEXT with each block of the whole lines OLD replaced by the lines NEW, and every other byte kept."""
    lines = text.split("\n")
    for i in reversed(blocks(text, old)):  # the last first, so that the line numbers of the others still hold
        lines[i:i + len(old)] = new
    return "\n".join(lines)


def hook_list(data):
    """The hook objects of hooks.json's DATA, once its shape is checked: an object whose "hooks" is an object of
    events, each a list of entries, each an object with a list of hook objects."""
    for event, groups in data["hooks"].items():
        if not (isinstance(groups, list) and all(isinstance(g, dict) and isinstance(g.get("hooks"), list)
                                                 and all(isinstance(h, dict) for h in g["hooks"]) for g in groups)):
            stop("hooks/hooks.json: %s is not a list of entries, each an object with a list of hook objects" % event)
    return [h for groups in data["hooks"].values() for g in groups for h in g["hooks"]]


def check_other_files(hooks, written):
    """Stop when a file under HOOKS other than the WRITTEN ones holds one of OLD_FRAGMENTS. Each is read as bytes, so
    none can fail to decode; a folder that cannot be listed, a file that cannot be read, or a link to a folder (which
    os.walk does not enter, and Python imports through) stops too, never skipped. Only hooks/ is read: tests/, which no
    hook loads, holds an old text as a test fixture."""
    def unlisted(e):
        stop("hooks/%s cannot be listed (%s)" % (os.path.relpath(e.filename, hooks), e.strerror))
    for root, dirs, files in os.walk(hooks, onerror=unlisted):
        dirs.sort()
        for d in dirs:
            if os.path.islink(os.path.join(root, d)):
                stop("hooks/%s is a link to a folder, which the patch does not read"
                     % os.path.relpath(os.path.join(root, d), hooks))
        for f in sorted(files):
            rel = os.path.relpath(os.path.join(root, f), hooks)
            if rel in written:
                continue
            try:
                with open(os.path.join(root, f), "rb") as fh:
                    raw = fh.read()
            except OSError as e:
                stop("hooks/%s cannot be read (%s)" % (rel, e.strerror))
            left = [o for o in OLD_FRAGMENTS if o.encode() in raw]
            if left:
                stop("hooks/%s holds %s, an old text the patch does not rewrite"
                     % (rel, ", ".join(repr(o) for o in left)))


def check_patched(texts):
    """No old text left in the patched texts, and the rewakeMessage values 6 times the new text: run on the texts
    before they are written."""
    for name, text in texts.items():
        left = [o for o in OLD_FRAGMENTS if o in text]
        if left:
            stop("hooks/%s still holds %s after the patch" % (name, ", ".join(repr(o) for o in left)))
    data = json.loads(texts["hooks.json"])
    if [h["rewakeMessage"] for groups in data["hooks"].values() for g in groups for h in g["hooks"]
            if "rewakeMessage" in h] != [NEW] * 6:
        stop("hooks/hooks.json: after the patch, the rewakeMessage values are not 6 times the new text")


def main():
    if len(sys.argv) != 5:
        stop("usage: security-guidance-patch.py PLUGIN PYTHON CLAUDE CHOICE")
    plugin, python, claude, choice = sys.argv[1:]
    hooks = os.path.join(plugin, "hooks")
    for value in (python, claude):
        if "'" in value:
            stop("a path holds a single quote, which the launcher cannot hold: " + value)
    texts = {}
    for name in ("llm.py", "review_api.py", "security_reminder_hook.py", "hooks.json", "sg-python.sh"):
        # The five are written in place: through a link, the patch would write another file, or fail halfway.
        if os.path.islink(os.path.join(hooks, name)):
            stop("hooks/%s is a link, which the patch does not write through" % name)
        try:
            with open(os.path.join(hooks, name), encoding="utf-8", newline="") as f:  # line ends as they are
                texts[name] = f.read()
        except OSError as e:
            stop("hooks/%s cannot be read (%s)" % (name, e.strerror))
        except ValueError as e:  # UnicodeDecodeError
            stop("hooks/%s is not UTF-8 text (%s)" % (name, e))

    # Every check first: nothing is written until all have passed.
    for name, what, old, new in EDITS:
        found = len(blocks(texts[name], old))
        if found != 1:
            stop("hooks/%s: %s is not there exactly once (%d times)" % (name, what, found))
    for name, what, line in GUARDS:
        count = texts[name].split("\n").count(line)
        if count != 1:
            stop("hooks/%s: %s is not there exactly once (%d times)" % (name, what, count))
    try:
        data = json.loads(texts["hooks.json"])
    except ValueError as e:
        stop("hooks/hooks.json is not JSON (%s)" % e)
    if not isinstance(data, dict) or not isinstance(data.get("hooks"), dict):
        stop('hooks/hooks.json: the top level is not an object whose "hooks" is an object of events')
    events = sorted(data["hooks"])
    if events != EVENTS:
        stop("hooks/hooks.json: the events are not exactly %s: %s" % (", ".join(EVENTS), ", ".join(events)))
    entries = hook_list(data)
    for h in entries:
        command = h.get("command")
        m = COMMAND.match(command) if h.get("type") == "command" and isinstance(command, str) else None
        if not m:
            stop("hooks/hooks.json: a hook does not run through hooks/sg-python.sh: %r" % command)
        if not os.path.isfile(os.path.join(hooks, m.group(1))):
            stop("hooks/hooks.json: a hook runs hooks/%s, which does not exist" % m.group(1))
    rewakes = [h["rewakeMessage"] for h in entries if "rewakeMessage" in h]
    if (not all(isinstance(r, str) for r in rewakes)
            or sorted(rewakes) != sorted([OLD_COMMIT_REWAKE] * 5 + [OLD_STOP_REWAKE])):
        stop("hooks/hooks.json: the rewakeMessage values are not the 5 commit texts and the 1 Stop text expected "
             "(%d found)" % len(rewakes))
    prompt = data["hooks"]["UserPromptSubmit"]
    if len(prompt) != 1 or len(prompt[0].get("hooks", [])) != 1:
        stop("hooks/hooks.json: UserPromptSubmit is not one entry with one hook")
    # Claude Code also runs hooks the manifest declares, inline or in a file it names, and those would run as upstream
    # wrote them: the manifest may hold no "hooks" key, whatever its value.
    try:
        with open(os.path.join(plugin, ".claude-plugin", "plugin.json"), "rb") as f:
            manifest_bytes = f.read()
    except OSError as e:
        stop(".claude-plugin/plugin.json cannot be read (%s)" % e.strerror)
    try:
        manifest = json.loads(manifest_bytes)
    except ValueError as e:  # bytes that are not UTF-8 included
        stop(".claude-plugin/plugin.json is not JSON (%s)" % e)
    if not isinstance(manifest, dict):
        stop(".claude-plugin/plugin.json is not a JSON object")
    if "hooks" in manifest:
        stop('.claude-plugin/plugin.json has a "hooks" key: '
             'hooks declared outside hooks/hooks.json would run unpatched')
    # An old text in a file under hooks/ that the patch does not write would be left in place.
    check_other_files(hooks, texts)

    # Then the patched texts, made and checked in memory.
    for name, what, old, new in EDITS:
        texts[name] = rewrite(texts[name], old, new)
    for h in entries:
        if "rewakeMessage" in h:
            h["rewakeMessage"] = NEW
    if choice == "drop":
        del data["hooks"]["UserPromptSubmit"]
    elif choice != "keep":
        prompt[0]["hooks"][0]["timeout"] = int(choice)
    texts["hooks.json"] = json.dumps(data, indent=2, ensure_ascii=False) + "\n"
    texts["sg-python.sh"] = LAUNCHER.replace("@CLAUDE@", claude).replace("@PYTHON@", python)
    check_patched(texts)

    # The writes, then each file read back once all five are written, so that a write that landed on another of the
    # five (a hard link) is seen: every file must hold, byte for byte, the text written for it.
    for name, text in texts.items():
        with open(os.path.join(hooks, name), "w", encoding="utf-8", newline="") as f:
            f.write(text)
    for name, text in texts.items():
        with open(os.path.join(hooks, name), "rb") as f:
            if f.read() != text.encode("utf-8"):
                stop("hooks/%s does not hold what was written" % name)
    print("security-guidance: patched %s (prompt hook: %s)" % (plugin, choice))


if __name__ == "__main__":
    main()
