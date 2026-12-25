#!/usr/bin/env python3
"""Checks the credits (CLAUDE.md: every third-party asset and its licence is recorded).

Every file that ships (tracked files under assets/ and addons/, and icon.svg; not Godot's
.import and .uid side files) must:
  - match a row of a table in docs/credits.md (its File column: paths or globs in backticks,
    or a plain path);
  - if that row is third-party, also match a row in assets/CREDITS.md (its Path column), the
    copy that ships.
Every row must name files that exist, carry a licence we may ship, and (third-party) a source
URL. Licence texts the rows point at must exist.

Usage: python3 tools/check_credits.py   (exit code 1 when something is wrong)
"""
import fnmatch
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FULL = "docs/credits.md"
SHIPPED = "assets/CREDITS.md"
ALLOWED = {"CC0 1.0", "CC BY 4.0", "SIL OFL 1.1", "Apache 2.0", "MIT", "Original"}
LICENCE_FILES = ["assets/fonts/OFL-BebasNeue.txt", "assets/fonts/OFL-Roboto.txt",
                 "assets/fonts/OFL-Shrikhand.txt", "addons/com.heroiclabs.nakama/LICENSE"]


def shipped_files() -> list:
    out = subprocess.run(["git", "ls-files", "assets", "addons", "icon.svg"], cwd=ROOT,
                         capture_output=True, text=True, check=True).stdout.split("\n")
    return sorted(f for f in out if f and not f.endswith((".import", ".uid")))


def rows(path: str, file_columns: tuple) -> list:
    """Table rows of a markdown file as dicts: {"patterns", "licence", "source", "line"}."""
    found = []
    header = None
    for n, line in enumerate(open(os.path.join(ROOT, path), encoding="utf-8"), 1):
        line = line.strip()
        if not line.startswith("|"):
            header = None
            continue
        cells = [c.strip() for c in line.strip("|").split("|")]
        if header is None:
            header = [c.lower() for c in cells]
            continue
        if set(line) <= set("|-: "):
            continue
        row = dict(zip(header, cells))
        cell = next((row[c] for c in file_columns if c in row), "")
        patterns = re.findall(r"`([^`]+)`", cell)
        if not patterns:
            patterns = [p.strip() for p in cell.split(",") if "/" in p or "." in p]
        patterns = [p.rstrip("/") + ("/*" if p.endswith("/") else "") for p in patterns]
        found.append({"patterns": patterns, "licence": row.get("licence", ""),
                      "source": row.get("source", ""), "line": n, "cell": cell})
    return found


def licence_of(text: str) -> str:
    for name in sorted(ALLOWED, key=len, reverse=True):
        if name in text:
            return name
    return ""


def main() -> int:
    problems = []
    files = shipped_files()
    full = rows(FULL, ("file", "files", "path"))
    shipped = rows(SHIPPED, ("path", "file", "files"))
    for r in full + shipped:
        where = "%s:%d" % (FULL if r in full else SHIPPED, r["line"])
        lic = licence_of(r["licence"])
        if not lic:
            problems.append(f"{where}: licence \"{r['licence']}\" is not one we may ship")
        if lic != "Original" and "https://" not in r["source"] and r["patterns"]:
            problems.append(f"{where}: no source URL")
        for p in r["patterns"]:
            if not any(fnmatch.fnmatch(f, p) for f in files):
                problems.append(f"{where}: \"{p}\" matches no shipped file")
    for f in files:
        mine = [r for r in full if any(fnmatch.fnmatch(f, p) for p in r["patterns"])]
        if not mine:
            problems.append(f"{f}: not in {FULL}")
            continue
        third_party = any(licence_of(r["licence"]) != "Original" for r in mine)
        if third_party and not any(fnmatch.fnmatch(f, p) for r in shipped for p in r["patterns"]):
            problems.append(f"{f}: third-party, but not in {SHIPPED}")
    for f in LICENCE_FILES:
        if not os.path.exists(os.path.join(ROOT, f)):
            problems.append(f"{f}: licence text missing")
    for p in problems:
        print(p)
    print("Credits check: %d shipped files, %s" % (len(files), "%d problem(s)" % len(problems)
                                                  if problems else "all credited"))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
