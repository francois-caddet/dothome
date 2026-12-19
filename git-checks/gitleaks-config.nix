# gitleaks' configuration: its own defaults, with the list of file names it never reads replaced by the one of
# rules.toml, and the rules of rules.toml added. It is built from the defaults instead of extending them: a configuration
# that extends them can only add names to that list. The defaults come from the source of the same gitleaks, so an update
# of gitleaks updates them.
# The build fails, rather than give a configuration that misses secrets in silence, when the defaults have no such list
# where it is expected, when two rules have the same name, and when gitleaks then misses a token in a lock file.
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
    folder.mkdir()
    (folder / "package-lock.json").write_text(f'{{ "resolved": "https://packages.example/?token={token}" }}\n')
    status = subprocess.run(
        ["gitleaks", "dir", folder, "--config", out, "--no-banner", "--exit-code", "3"]
    ).returncode
    if status == 0:
        stop("gitleaks misses a token in package-lock.json with this configuration")
    if status != 3:
        stop(f"gitleaks cannot run with this configuration (status {status})")
    END
  ''
