import re
import shlex
import sys
from pathlib import Path
import subprocess
import tempfile


source = (Path(__file__).resolve().parents[2] / "tools/install.sh").read_text()

def isolated_source(script, destination, root):
    destination = destination.resolve()
    if root.resolve() not in destination.parents:
        raise ValueError("Test destination must be inside the fixture")
    marker = 'DEST="/Applications"'
    if script.splitlines().count(marker) != 1 or len(re.findall(r"\bDEST\s*=", script)) != 1:
        raise ValueError("Installer destination changed")
    return script.replace(marker, "readonly DEST=" + shlex.quote(str(destination)))


# Each path argument, including the staging directory and cleanup, must stay
# in the case directory. Only these commands are available through PATH.
STUB = r"""
from pathlib import Path
import os
import subprocess
import sys

name = Path(sys.argv[0]).name
args = sys.argv[1:]
root = Path.cwd().resolve()
for arg in args:
    if not arg.startswith("-") and root not in Path(arg).resolve().parents:
        sys.exit(90)
if name == "codesign":
    sys.exit(int(os.getenv("VERIFY_FAILURE", "0")))
if name == "xattr":
    sys.exit(0)
if name == "ditto":
    if os.getenv("COPY_FAILURE"):
        sys.exit(1)
    sys.exit(subprocess.call(["/bin/cp", "-R", *args]))
if name == "mv" and os.getenv("MOVE_FAILURE") and Path(args[0]).name == "MacGenuity.app" and Path(args[0]).parent.name.startswith(".MacGenuity-install."):
    sys.exit(1)
sys.exit(subprocess.call([{"mv": "/bin/mv", "rm": "/bin/rm", "mktemp": "/usr/bin/mktemp"}[name], *args]))
"""

with tempfile.TemporaryDirectory(prefix="macgenuity-installer-test-") as temp:
    root = Path(temp)
    commands = root / "bin"
    commands.mkdir()
    for invalid in [source.replace('DEST="/Applications"', 'DEST=/Applications'),
                    source + '\nDEST="/Applications"\n']:
        try:
            isolated_source(invalid, root / "Applications", root)
        except ValueError:
            continue
        raise AssertionError("Changed destination template was accepted")
    for name in ["codesign", "xattr", "ditto", "mv", "rm", "mktemp"]:
        command = commands / name
        command.write_text(f"#!{sys.executable} -I\n" + STUB)
        command.chmod(0o755)
    denied = subprocess.run([commands / "mv", "missing", "../outside"], cwd=root, timeout=10)
    assert denied.returncode == 90, "Command guard must reject paths outside the fixture"

    for failure in [None, "VERIFY_FAILURE", "COPY_FAILURE", "MOVE_FAILURE"]:
        case = root / (failure or "success")
        case.mkdir()
        destination = case / "Applications"
        destination.mkdir()
        old = destination / "MacGenuity.app"
        old.mkdir()
        (old / "version").write_text("old")
        new = case / "MacGenuity.app"
        new.mkdir()
        (new / "version").write_text("new")
        installer = case / "install.sh"
        installer.write_text(isolated_source(source, destination, root))
        environment = {"PATH": str(commands)}
        if failure:
            environment[failure] = "1"
        result = subprocess.run(["/bin/bash", str(installer)], cwd=case,
                                env=environment, capture_output=True, text=True, timeout=20)
        assert (result.returncode == 0) == (failure is None), result.stderr
        assert (old / "version").read_text() == ("old" if failure else "new")
        assert (new / "version").read_text() == "new"
        assert not list(destination.glob(".MacGenuity-install.*"))

print("Installer success, verification failure, copy failure and rollback tests passed")
