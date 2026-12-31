"""The write limit: a run sees its own folder in place of the user's home, and can write nowhere else.

It sees no process but its own, and no device but the plain ones and the terminals.

It is a systemd user service, so stopping the unit stops everything that it started.
"""

import os
import pwd
import re
import subprocess
import time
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
HIDDEN = (
    f"/run/user/{os.getuid()}",
    "/run/dbus",
    "/run/systemd",
    "/run/podman",
    "/run/cups",
    "/nix/var/nix/daemon-socket",
)

# This machine has no swap. A run that takes all the memory could make the system end the user's screen reader.
MEMORY_MAX = "4G"
TASKS_MAX = 512

# How long a unit may take to start.
START_SECONDS = 10
# How long a command may take to end when its unit is stopped. Then it is killed.
STOP_SECONDS = 10

ENVIRONMENT = {
    "PATH": f"{INSIDE}/bin:{PROGRAMS}",
    "HOME": f"{INSIDE}/home",
    "LANG": "C.UTF-8",
    "TMPDIR": "/tmp",
    # In a login shell, /etc/profile of NixOS replaces PATH unless this says that it was done before. The new PATH would
    # have no Python at all.
    "__NIXOS_SET_ENVIRONMENT_DONE": "1",
    "RUN_LOG": f"{INSIDE}/testlog",
    "PRIME_AGENT_CODING_AGENT_DIR": f"{INSIDE}/cfg",
    "PRIME_AGENT_TELEMETRY": "0",
    "PI_OFFLINE": "1",
}


# How systemd-run joins a unit to what started it: by pipes, or by a new terminal inside the old one. In the terminal it
# would by default say how to leave it, and tint the background.
INTO_PIPES = ("--pipe", "--wait")
INTO_TERMINAL = ("--pty", "--quiet", "--background=")

# The first process of a unit that `start` makes. The kernel kills all the others when it ends.
#
# It ends when its input closes, whatever happened before. A TERM can come from inside too, for example from a careless
# `pkill`. So it is taken for a stop only once the command, which gets a TERM of its own from systemd, has ended.
# The other signals would end bash while it reads. They are caught, not ignored: the command would inherit that.
# A status above 128 says that `read` was interrupted, or that its time was up.
UNTIL_INPUT_CLOSES = """
trap 'asked=yes' TERM
trap : HUP INT QUIT USR1 USR2
echo started
"$@" </dev/null &
while read -r -t 0.2 _; [ $? -gt 128 ]; do
    if [ "$asked" ] && ! kill -0 $! 2>/dev/null; then break; fi
done
exit 0
"""

# The first process of a unit that `in_terminal` makes. What the command leaves running becomes a child of this shell,
# which takes no notice when it ends. `setsid --fork --wait` in this place gives up when any other child ends before the
# command.
#
# Without the last line, the shell would give its place to setsid.
IN_ITS_OWN_TERMINAL = """
setsid --ctty "$@"
exit $?
"""


def start(run: Path, unit: str, command: list[str]) -> subprocess.Popen:
    """Start a command under the limit, in a unit that lives until its input closes or `stop` is called.

    It returns once the unit runs, and raises RuntimeError when it does not start. The caller holds the other end of
    the unit's input, so the unit ends with the caller, however the caller ends. What the command prints goes to
    `outside/unit.log`, and so does what systemd says about the unit's start and end.
    """
    shell = ["/bin/sh", "-c", UNTIL_INPUT_CLOSES, "sh", *with_environment(command)]
    arguments = [*service(run, unit, *INTO_PIPES), *with_environment(shell)]
    log = run / "outside" / "unit.log"
    with open(log, "ab") as output:
        before = output.tell()
        process = subprocess.Popen(arguments, stdin=subprocess.PIPE, stdout=output, stderr=output)

    end = time.monotonic() + START_SECONDS
    while True:
        # Read after the check, so that the last words of a unit that has ended are not missed.
        ended = process.poll() is not None
        said = log.read_bytes()[before:].decode(errors="replace")
        if "started" in said.splitlines():
            return process
        if ended:
            process.stdin.close()
            raise RuntimeError(f"{unit} did not start: {said.strip()}")
        if time.monotonic() > end:
            # Closing its input ends the unit even if it starts later.
            process.stdin.close()
            process.kill()
            process.wait()
            stop(unit)
            raise RuntimeError(f"{unit} did not start within {START_SECONDS} seconds: {said.strip()}")
        time.sleep(0.02)


def run(run: Path, unit: str, command: list[str]) -> subprocess.CompletedProcess:
    """Run a command under the limit and wait for its end.

    A unit that cannot be started gives an error status too: only what the command prints shows that it ran.
    """
    arguments = [*service(run, unit, *INTO_PIPES), "--quiet", *with_environment(command)]
    return subprocess.run(arguments, stdin=subprocess.DEVNULL, capture_output=True, text=True)


def in_terminal(run: Path, unit: str, command: list[str]) -> subprocess.Popen:
    """Start a command under the limit, in the terminal of this program, which it has for itself until it ends.

    The unit ends with the command, with the terminal, and with this program.
    """
    # The unit's first process obeys no signal that it does not expect. So the command is a child of it, and gets the
    # terminal for its own: then it is told when the terminal closes, and when the window changes its size.
    shown = with_environment(command, TERM=os.environ.get("TERM", "dumb"))
    shell = ["/bin/sh", "-c", IN_ITS_OWN_TERMINAL, "sh", *shown]
    # By default, systemd-run puts a coloured sign and the whole command in the title of the window.
    environment = os.environ | {"SYSTEMD_ADJUST_TERMINAL_TITLE": "0"}
    return subprocess.Popen(tied([*service(run, unit, *INTO_TERMINAL), *with_environment(shell)]), env=environment)


def tied(command: list[str]) -> list[str]:
    """Return a command that gets TERM when this program ends, also when it is killed."""
    return ["setpriv", "--pdeathsig", "TERM", "--", *command]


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


def service(run: Path, unit: str, *how: str) -> list[str]:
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
        f"MemoryMax={MEMORY_MAX}",
        f"TasksMax={TASKS_MAX}",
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
        *how,
        # By default systemd replaces ${NAME} and $$ in the command.
        "--expand-environment=no",
        f"--unit={unit}",
        *(f"--property={value}" for value in properties),
    ]


def with_environment(command: list[str], **more: str) -> list[str]:
    return ["/usr/bin/env", "-i", *(f"{name}={value}" for name, value in (ENVIRONMENT | more).items()), *command]
