#!/usr/bin/env python3
"""Check that every res:// path in the shipped game files names a file that is there.

Scans the scripts, scenes, resources and project settings that ship (not tests/, tools/,
docs/ or reference/) for "res://..." strings, and checks each against the project folder.
Paths built at run time (with % or + in them) can't be checked here and are skipped; uid://
references are checked by Godot itself when it loads.

    python3 tools/check_paths.py
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKIP_DIRS = {".godot", ".git", "tests", "tools", "docs", "reference", "build"}
EXTS = {".gd", ".tscn", ".tres", ".godot", ".cfg", ".gdshader", ".gdshaderinc"}
PATH = re.compile(r'res://[^"\'\s\)\]>,;]+')


def shipped_files():
    for dirpath, dirnames, filenames in os.walk(ROOT):
        rel = os.path.relpath(dirpath, ROOT)
        top = rel.split(os.sep)[0]
        if top in SKIP_DIRS or os.path.exists(os.path.join(dirpath, ".gdignore")):
            dirnames[:] = []
            continue
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for name in filenames:
            if os.path.splitext(name)[1] in EXTS:
                yield os.path.join(dirpath, name)


def main():
    missing = []
    checked = 0
    for path in shipped_files():
        rel = os.path.relpath(path, ROOT)
        if rel == "export_presets.cfg":
            continue
        with open(path, encoding="utf-8", errors="replace") as f:
            for lineno, line in enumerate(f, 1):
                for m in PATH.finditer(line):
                    target = m.group(0)
                    if "%" in target or target.endswith("/") or "{" in target:
                        continue  # built at run time, or a folder
                    target = target.split("::")[0]
                    checked += 1
                    if not os.path.exists(os.path.join(ROOT, target[len("res://"):])):
                        missing.append(f"{rel}:{lineno}: {target}")
    for m in missing:
        print("MISSING " + m)
    print(f"{checked} res:// paths checked, {len(missing)} missing")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
