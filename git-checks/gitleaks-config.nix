# gitleaks' configuration: its own defaults, with their list of file names never read replaced by the one of rules.toml,
# and the rules of rules.toml added. It is built from the defaults instead of extending them: a configuration that
# extends them can only add names to that list. The defaults come from the source of the same gitleaks, so an update of
# gitleaks updates them. Whatever the list, gitleaks skips a file of a folder that its name makes an archive (see
# rules.toml).
# The build fails, rather than give a configuration that misses secrets in silence, when the defaults have no such list
# where it is expected, when two rules have the same name, and when gitleaks then misses a token in a file that its own
# list skips. Three kinds of its list are tried: a lock file, an image and a package of node_modules.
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
