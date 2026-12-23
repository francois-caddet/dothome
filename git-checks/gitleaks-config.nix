# gitleaks' configuration: its own defaults, with their list of file names never read replaced by the one of rules.toml,
# their rule private-key replaced by two narrower ones, and the rules of rules.toml added. It is built from the defaults
# instead of extending them: a configuration that extends them can only add names to that list. The defaults come from
# the source of the same gitleaks, so an update of gitleaks updates them. Whatever the list, gitleaks skips a file of a
# folder that its name makes an archive (see rules.toml).
# The build fails, rather than give a configuration that misses secrets in silence, when the defaults have no such list
# where it is expected, when their rule private-key is gone or has another pattern than the one replaced here, when two
# rules have the same name, and when gitleaks then misses a token in a file that its own list skips. Three kinds of its
# list are tried: a lock file, an image and a package of node_modules.
# Tested by scripts/test-git-checks-rules.sh.
{
  runCommand,
  python3,
  gitleaks,
  defaults ? "${gitleaks.src}/config/gitleaks.toml",
}:
runCommand "gitleaks.toml"
  {
    nativeBuildInputs = [
      (python3.withPackages (ps: [ ps.tomli-w ]))
      gitleaks
    ];
    inherit defaults;
    ours = ./rules.toml;
  }
  ''
    python3 - <<'END'
    import json
    import os
    import random
    import string
    import subprocess
    import sys
    import tomllib
    from pathlib import Path

    import tomli_w


    def stop(reason):
        sys.exit(f"gitleaks-config.nix: {reason}")


    def read(path):
        return tomllib.loads(Path(path).read_text())


    defaults, ours = read(os.environ["defaults"]), read(os.environ["ours"])
    out = Path(os.environ["out"])

    allowlist = defaults.get("allowlist", {})
    if not allowlist.get("paths"):
        stop("gitleaks' defaults have no list of the file names never read at [allowlist] paths")
    allowlist["paths"] = ours["allowlist"]["paths"]

    # gitleaks' pattern runs from a BEGIN line over at least 64 characters of anything to the first KEY and dashes, so an
    # example with fewer inside runs on into the next block, to its first or its last line. Two rules take its place (the
    # design, "The rule replaced is gitleaks' own private-key"). Both need 64 characters that are not dashes, never five
    # dashes in a row, so a block never runs past the first line of the next one, and both take five dashes or more before
    # the line that ends them, as in a removed line of a patch or a comment of SQL:
    # 1. private-key, its name kept, up to the next END line, and no further on that line: a whole key. A last line
    #    without its line break, with the first line of another key behind it as cat puts two files together, so leaves
    #    that first line to the key below.
    # 2. private-key-no-end, up to the five dashes and the B of the next first line of any kind (a key, a certificate, a
    #    signature): a key without its last line, followed by another block. Its own "-----B" may be missing, as the
    #    finding above may have taken it, so the block below is found from its own first line too. Without them the rule
    #    also starts at a first line with fewer dashes, or at any text with "egin" before "private key-----", when 64
    #    characters, five dashes and a B follow; gitleaks tries it only on a text that holds "-----begin", its keyword.
    # A BEGIN line alone, or a key without its last line, so takes nothing from the block below it. Their keywords and all
    # else are those of gitleaks.
    KEY, NO_END = "private-key", "private-key-no-end"
    THEIRS = r"(?i)-----BEGIN[ A-Z0-9_-]{0,100}PRIVATE KEY(?: BLOCK)?-----[\s\S-]{64,}?KEY(?: BLOCK)?-----"
    FIRST = r"EGIN[ A-Z0-9_-]{0,100}PRIVATE KEY(?: BLOCK)?-----"
    BODY = r"(?:-{0,4}[^-]){64,}?-{5,}"
    keys = [number for number, rule in enumerate(defaults["rules"]) if rule.get("id") == KEY]
    if not keys:
        stop(f"gitleaks' defaults have no rule {KEY}, whose place two rules take here")
    theirs = defaults["rules"][keys[0]]
    if theirs["regex"] != THEIRS:
        stop(f"gitleaks' rule {KEY} has another pattern than the one replaced here: see the design")
    whole = theirs | {"regex": r"(?i)-----B" + FIRST + BODY + r"END[ A-Z0-9_-]{0,100}?KEY(?: BLOCK)?-----"}
    cut = theirs | {
        "id": NO_END,
        "description": "Identified the start of a private key without its last line, followed by another block.",
        "regex": r"(?i)(?:-----B)?" + FIRST + BODY + "B",
    }
    defaults["rules"][keys[0] : keys[0] + 1] = [whole, cut]

    rules = defaults["rules"] + ours["rules"]
    out.write_text(tomli_w.dumps(defaults | {"rules": rules}))
    names = [rule["id"] for rule in read(out)["rules"]]
    if len(set(names)) < len(rules):
        twice = sorted({name for name in names if names.count(name) > 1})
        stop(f"two rules have the same name, and gitleaks would use only one of them: {', '.join(twice)}")

    token = "ghp_" + "".join(random.choices(string.digits + "BCDFGHJKLMNPQRSTVWXZ", k=36))
    folder = Path("planted")
    planted = {str(folder / name) for name in ("package-lock.json", "logo.svg", "node_modules/example/index.js")}
    for path in map(Path, planted):
        path.parent.mkdir(parents=True, exist_ok=True)
        # Only the rule for the token finds it: no word such as "token" stands before it, which generic-api-key looks for.
        path.write_text(f"https://packages.example/{token}\n")
    report = Path("report.json")
    command = ["gitleaks", "dir", folder, "--config", out, "--no-banner", "--exit-code", "3"]
    status = subprocess.run([*command, "--report-format", "json", "--report-path", report]).returncode
    if status not in (0, 3):
        stop(f"gitleaks cannot run with this configuration (status {status})")
    missed = planted - {finding["File"] for finding in json.loads(report.read_text())}
    if missed:
        stop(f"gitleaks misses a token in {len(missed)} of {len(planted)} files: {', '.join(sorted(missed))}")
    END
  ''
