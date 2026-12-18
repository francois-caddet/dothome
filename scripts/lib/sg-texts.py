#!/usr/bin/env python3
"""The findings texts of a security-guidance copy, as its own Python loads them (dothome, design decision 12).

Usage: sg-texts.py PLUGIN [UPSTREAM CHOICE]
Run it through PLUGIN's own hooks/sg-python.sh, so that the modules load in the Python the hooks use. It checks:
  - llm._format_vulns_guidance and review_api.format_findings, called on a sample finding, give the new preamble and
    none of the old texts;
  - security_reminder_hook.CONTINUATION_SUFFIX is the new text after a blank line, and NO_EDIT_RECORD_NOTE ends with
    the new sentence;
  - no string constant in the compiled code of hooks/*.py, nested functions and tuples included, holds an old text;
  - in hooks/hooks.json, the 6 rewakeMessage values are the new text and no string holds an old text;
  - with UPSTREAM and CHOICE: hooks/hooks.json equals UPSTREAM's with every rewakeMessage replaced and the prompt hook
    kept (keep), dropped (drop) or given CHOICE seconds.
With UPSTREAM, a control comes first: each old text must be in UPSTREAM's string constants or hooks/hooks.json, so
that each check for it can see it ("control: ..."); an old text UPSTREAM words otherwise is "could not run".
The last line is "sg-texts: verdict PASS" (exit 0) or "sg-texts: verdict FAIL" (exit 1). Anything else, such as a
module that does not import, ends with "sg-texts: could not run: ..." (exit 2).
"""
import json
import os
import sys

# The new text, from the design (decision 12); kept apart from claude-code/security-guidance-patch.py on purpose, so
# that a wrong text in the patch cannot pass.
NEW = ("Report these findings to the user now, each with its file, line, what it claims and your reading of it. "
       "Do not change any code or any commit to address them unless the user asks you to. "
       "Then continue with the user's original request, or keep waiting for their reply.")
NEW_PREAMBLE = "The following issues were flagged by automated security review. " + NEW[:-1] + ":"
NEW_NOTE_END = " If it is your change, report it the same way and do not fix it unless the user asks you to."
OLD = ("Address each, or briefly note",
       "briefly note why it doesn't apply",
       "Valid reasons to proceed without changes",
       "Do not dismiss findings solely",
       "address or acknowledge the findings",
       "After addressing or acknowledging this finding",
       "handle the finding as usual",
       "supplementary feedback, not a replacement",
       "This is supplementary, not a replacement")
SAMPLE = [{"filePath": "app.py", "severity": "high", "category": "command_injection",
           "vulnerableCode": "subprocess.run(cmd, shell=True)", "fix": "Pass a list of arguments."}]


def constants(value):
    """The strings of a compiled code object's constants, those of nested functions and nested tuples included."""
    if isinstance(value, str):
        yield value
    elif isinstance(value, (tuple, frozenset)):
        for x in value:
            yield from constants(x)
    elif hasattr(value, "co_consts"):
        yield from constants(value.co_consts)


def strings(value):
    if isinstance(value, str):
        yield value
    elif isinstance(value, dict):
        for k, v in value.items():
            yield k
            yield from strings(v)
    elif isinstance(value, list):
        for v in value:
            yield from strings(v)


def py_constants(hooks):
    """(file name, its string constants as compiled) for each hooks/*.py in the folder hooks."""
    for f in sorted(os.listdir(hooks)):
        if f.endswith(".py"):
            p = os.path.join(hooks, f)
            with open(p, encoding="utf-8") as fh:
                yield f, list(constants(compile(fh.read(), p, "exec")))


def rewakes(data):
    return [h["rewakeMessage"] for groups in data["hooks"].values() for g in groups for h in g["hooks"]
            if "rewakeMessage" in h]


def expected(upstream, choice):
    d = json.loads(json.dumps(upstream))
    for groups in d["hooks"].values():
        for g in groups:
            for h in g["hooks"]:
                if "rewakeMessage" in h:
                    h["rewakeMessage"] = NEW
    if choice == "drop":
        del d["hooks"]["UserPromptSubmit"]
    elif choice != "keep":
        for g in d["hooks"]["UserPromptSubmit"]:
            for h in g["hooks"]:
                h["timeout"] = int(choice)
    return d


def main():
    args = sys.argv[1:]
    if len(args) not in (1, 3):
        raise ValueError("usage: sg-texts.py PLUGIN [UPSTREAM CHOICE]")
    hooks = os.path.join(args[0], "hooks")
    if len(args) == 3:
        up_hooks = os.path.join(args[1], "hooks")
        with open(os.path.join(up_hooks, "hooks.json"), encoding="utf-8") as fh:
            upstream = json.load(fh)
        up_strings = [s for _, cs in py_constants(up_hooks) for s in cs] + list(strings(upstream))
        missing = [o for o in OLD if not any(o in s for s in up_strings)]
        if missing:
            raise ValueError("control: old text(s) not in %s, so this check cannot see them: %s"
                             % (up_hooks, "; ".join(missing)))
        print("control: each of the %d old texts is in %s" % (len(OLD), up_hooks))
    sys.path.insert(0, hooks)
    import llm
    import review_api
    import security_reminder_hook as srh
    wrong = []

    def report(ok, what):
        print(("ok: " if ok else "WRONG: ") + what)
        if not ok:
            wrong.append(what)

    for name, fn in (("llm._format_vulns_guidance", llm._format_vulns_guidance),
                     ("review_api.format_findings", review_api.format_findings)):
        text = fn(SAMPLE)
        report(NEW_PREAMBLE in text, name + " gives the new preamble")
        old = [o for o in OLD if o in text]
        report(not old, name + " gives none of the old texts" + (": " + "; ".join(old) if old else ""))
    report(srh.CONTINUATION_SUFFIX == "\n\n" + NEW, "CONTINUATION_SUFFIX is the new text after a blank line")
    report(srh.NO_EDIT_RECORD_NOTE.endswith(NEW_NOTE_END), "NO_EDIT_RECORD_NOTE ends with the new sentence")
    found = ["%s: %s" % (f, o) for f, cs in py_constants(hooks) for o in OLD if any(o in s for s in cs)]
    report(not found, "no string constant of hooks/*.py holds an old text" + (": " + "; ".join(found) if found else ""))
    with open(os.path.join(hooks, "hooks.json"), encoding="utf-8") as fh:
        data = json.load(fh)
    r = rewakes(data)
    report(len(r) == 6 and all(x == NEW for x in r),
           "hooks.json: the rewakeMessage values are the new text (%d found, %d new, 6 expected)"
           % (len(r), sum(x == NEW for x in r)))
    old = [o for o in OLD if any(o in s for s in strings(data))]
    report(not old, "hooks.json holds none of the old texts" + (": " + "; ".join(old) if old else ""))
    if len(args) == 3:
        report(data == expected(upstream, args[2]),
               "hooks.json equals upstream's with the new texts and the prompt hook choice " + args[2])
    print("sg-texts: verdict " + ("FAIL" if wrong else "PASS"))
    return 1 if wrong else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as e:
        print("sg-texts: could not run: %s: %s" % (type(e).__name__, e))
        sys.exit(2)
