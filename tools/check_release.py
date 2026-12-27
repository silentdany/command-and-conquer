#!/usr/bin/env python3
"""Refuses to publish a version that is not ready.

    python3 tools/check_release.py v0.11.4
"""
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
tag = sys.argv[1]


def find(pattern, path):
    found = re.search(pattern, (root / path).read_text(encoding="utf-8"), re.M)
    return found[1] if found else None


problems = []
for path, pattern in (
    ("CommandAndConquer/CommandAndConquer.toc", r"^## Version: (\S+)"),
    ("CommandAndConquer/Data.lua", r'^ns\.VERSION = "(.+)"'),
    ("CHANGELOG.md", r"^## (\S+)"),
):
    version = find(pattern, path)
    if f"v{version}" != tag:
        problems.append(f"{path} says {version}, the tag says {tag}")
if not find(r"^## X-Curse-Project-ID: (\d+)\s*$", "CommandAndConquer/CommandAndConquer.toc"):
    problems.append("no number of the CurseForge project in CommandAndConquer.toc (## X-Curse-Project-ID)")

print("\n".join(problems) or f"{tag}: ready")
sys.exit(bool(problems))
