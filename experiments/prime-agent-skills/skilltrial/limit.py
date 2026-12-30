"""The write limit: a run sees its own folder in place of the user's home, and can write nowhere else.

It sees no process but its own, and no device but the plain ones and the terminals.

It is a systemd user service, so stopping the unit stops everything that it started.
"""

import os
import pwd
import re
import subprocess
from pathlib import Path

ACCOUNT = pwd.getpwuid(os.getuid())
# Not from the variable HOME: with another value there, the user's real home would be neither hidden nor protected.
HOME = Path(ACCOUNT.pw_dir)
TRIAL = HOME / "Devel" / "prime-agent-skills-trial"
INSIDE = HOME / "Devel" / "work"
# The programs installed for the user, then the system's.
PROGRAMS = f"/etc/profiles/per-user/{ACCOUNT.pw_name}/bin:/run/current-system/sw/bin"

# What ProtectSystem=strict leaves writable, with /sys and /home, which are treated below.
READ_ONLY = ("/dev/shm", "/dev/mqueue")
# The sockets of services that would write on the run's behalf. Being read-only does not close a socket.
HIDDEN = (f"/run/user/{os.getuid()}", "/run/dbus", "/run/podman", "/nix/var/nix/daemon-socket")

# How long a command may take to end when its unit is stopped. Then it is killed.
STOP_SECONDS = 10

ENVIRONMENT = {
    "PATH": f"{INSIDE}/bin:{PROGRAMS}",
    "HOME": f"{INSIDE}/home",
    "LANG": "C.UTF-8",
    "TMPDIR": "/tmp",
    "RUN_LOG": f"{INSIDE}/testlog",
    "PRIME_AGENT_CODING_AGENT_DIR": f"{INSIDE}/cfg",
    "PRIME_AGENT_TELEMETRY": "0",
    "PI_OFFLINE": "1",
}


def start(run: Path, unit: str, command: list[str]) -> subprocess.Popen:
    """Start a command under the limit, in a unit that lives until its input closes or `stop` is called.

    The caller holds the other end of that input, so the unit ends with the caller, however the caller ends. What the
    command prints goes to `outside/unit.log`.
    """
    # This shell is the first process of its PID namespace. So a TERM that it does not trap never reaches it, and all
    # other processes are killed when it ends: on TERM it lets the command end first.
    until_input_closes = """trap 'wait; exit 0' TERM; "$@" </dev/null & read -r _; exit 0"""
    arguments = [*service(run, unit), "/bin/sh", "-c", until_input_closes, "sh", *with_environment(command)]
    with open(run / "outside" / "unit.log", "ab") as log:
        return subprocess.Popen(arguments, stdin=subprocess.PIPE, stdout=log, stderr=log)


def run(run: Path, unit: str, command: list[str]) -> subprocess.CompletedProcess:
    """Run a command under the limit and wait for its end.

    A unit that cannot be started gives an error status too: only what the command prints shows that it ran.
    """
    arguments = [*service(run, unit), *with_environment(command)]
    return subprocess.run(arguments, stdin=subprocess.DEVNULL, capture_output=True, text=True)


def stop(unit: str) -> bool:
    """Stop a unit and all its processes. Return True once it is inactive, also when it was before."""
    check_unit(unit)
    # The status says nothing useful: it is an error, too, when the unit had ended already.
    subprocess.run(["systemctl", "--user", "stop", f"{unit}.service"], capture_output=True)
    state = subprocess.run(
        ["systemctl", "--user", "show", "--property=ActiveState", "--value", f"{unit}.service"],
        stdout=subprocess.PIPE,
        text=True,
        check=True,
    ).stdout.strip()
    # "failed" is inactive after an error, for example when a process had to be killed.
    return state in ("inactive", "failed")


def check_unit(unit: str) -> None:
    # systemctl takes patterns: one star too many would stop another run.
    if not re.fullmatch(r"prime-agent-trial-[A-Za-z0-9_-]+", unit):
        raise ValueError(f"not the name of one of the trial's units: {unit}")


def service(run: Path, unit: str) -> list[str]:
    """Return the start of the command line: `systemd-run`, the unit's name, and the limit as its properties."""
    check_unit(unit)
    inside = run.resolve() / "inside"
    stand_in_home, empty = TRIAL / "stand-in-home", TRIAL / "empty"
    # The place where INSIDE is mounted. systemd would make it itself, in whatever home it finds.
    (stand_in_home / INSIDE.relative_to(HOME)).mkdir(parents=True, exist_ok=True)
    empty.mkdir(exist_ok=True)
    properties = [
        "ProtectSystem=strict",
        "NoNewPrivileges=yes",
        # Without it, a signal sent inside reaches the user's other processes.
        "PrivatePIDs=yes",
        "PrivateDevices=yes",
        # In the new /dev, a program that opens the bound /dev/ptmx gets no terminal. The one in /dev/pts works.
        "BindPaths=/dev/pts/ptmx:/dev/ptmx",
        f"TimeoutStopSec={STOP_SECONDS}",
        *(f"ReadOnlyPaths={path}" for path in READ_ONLY),
        # In /sys the user can write the control files of all their services. With PrivatePIDs=yes, systemd 262 leaves
        # it writable despite ReadOnlyPaths=/sys.
        "BindReadOnlyPaths=/sys",
        f"BindPaths={inside}/tmp:/tmp",
        f"BindPaths={inside}:{INSIDE}",
        # ProtectSystem=strict leaves /home writable: only this keeps the run away from the user's files.
        f"BindReadOnlyPaths={stand_in_home}:{HOME}",
        *(f"BindReadOnlyPaths={empty}:{path}" for path in HIDDEN),
        f"WorkingDirectory={INSIDE}/repo",
    ]
    return [
        "systemd-run",
        "--user",
        "--collect",
        "--quiet",
        "--pipe",
        "--wait",
        # By default systemd replaces ${NAME} and $$ in the command.
        "--expand-environment=no",
        f"--unit={unit}",
        *(f"--property={value}" for value in properties),
    ]


def with_environment(command: list[str]) -> list[str]:
    return ["/usr/bin/env", "-i", *(f"{name}={value}" for name, value in ENVIRONMENT.items()), *command]
