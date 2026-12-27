#!/usr/bin/env python3
"""Checks the zip made by the packager: the add-on, all of it, and nothing else.

    python3 tools/check_package.py .release/<name>.zip
"""
import re
import subprocess
import sys
import zipfile
from pathlib import Path

NAME = "CommandAndConquer"
NEWS = f"{NAME}/CHANGELOG.md"

assert len(sys.argv) == 2, "one zip expected, got: " + " ".join(sys.argv[1:])
root = Path(__file__).resolve().parent.parent
ours = set(subprocess.run(["git", "ls-files", NAME], cwd=root, check=True, capture_output=True, text=True).stdout.split("\n")) - {""}

problems = []
with zipfile.ZipFile(sys.argv[1]) as package:
    inside = {info.filename for info in package.infolist() if not info.is_dir()}
    problems += [f"should not be there: {name}" for name in sorted(inside - ours - {NEWS})]
    problems += [f"missing: {name}" for name in sorted(ours - inside)]
    for name in sorted(ours & inside):
        # The packager may rewrite the TOC and the line ends, never the rest.
        built, source = package.read(name), (root / name).read_bytes()
        if not name.endswith(".toc") and built.replace(b"\r\n", b"\n") != source.replace(b"\r\n", b"\n"):
            problems.append(f"changed on the way: {name}")
    # The packager would write one from our commit messages: only ours may go.
    if NEWS not in inside or package.read(NEWS).split() != (root / "CHANGELOG.md").read_bytes().split():
        problems.append("the changelog is not CHANGELOG.md of the repository")
    toc = package.read(f"{NAME}/{NAME}.toc").decode("utf-8") if f"{NAME}/{NAME}.toc" in inside else ""

for line in toc.splitlines():
    if line.strip() and not line.startswith("#") and f"{NAME}/" + line.strip().replace("\\", "/") not in inside:
        problems.append(f"listed in the TOC, not in the zip: {line.strip()}")
version = re.search(r"^## Version: (\S+)", toc, re.M)
if not version or "@" in version[1]:
    problems.append("no version in the TOC")

print("\n".join(problems) or f"{len(inside)} files, version {version[1]}, {Path(sys.argv[1]).stat().st_size // 1024} KB: all good")
sys.exit(bool(problems))
