#!/usr/bin/env python3
"""Checks that the game's text is English (CLAUDE.md: no Bangla text anywhere in the game).

Scans the files that ship (src/, tuning/, addons/, project.godot) for:
  - Bengali script (U+0980-U+09FF): always an error;
  - any other non-ASCII character not in ALLOWED: an error (the fonts may not have it);
  - transliterated Bangla words in quoted strings that are not on the KEPT list: an error.

Usage: python3 tools/check_english.py   (exit code 1 when something is found)
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCAN = ["src", "tuning", "addons", "project.godot"]
EXTENSIONS = (".gd", ".tscn", ".tres", ".cfg", ".godot", ".json", ".lua")
# The middle dot separates parts of a line ("Level 3  ·  Sky Climber"); Roboto has it.
ALLOWED = {"\u00b7"}
# Words that read as Bangla in Latin letters. KEPT are the ones the game uses on purpose: the
# title, the festival's English name and manja, the kite fighter's word for glass string.
WATCH = ["latai", "dheel", "bhai", "bhaiya", "chacha", "khala", "dada", "accha", "acha",
         "shabash", "sabash", "kemon", "mohalla", "bhokatta", "bokatta", "bo kata", "kata",
         "panjabi", "lungi", "gamcha", "ghuri", "manja", "boishakh", "pohela", "mela", "apa"]
KEPT = {"ghuri", "manja", "boishakh", "pohela"}
STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')
NOT_TEXT = re.compile(r"^(res|uid|user)://|^[a-z0-9_]+$")


def files():
    for top in SCAN:
        path = os.path.join(ROOT, top)
        if os.path.isfile(path):
            yield path
            continue
        for folder, _dirs, names in os.walk(path):
            for name in names:
                if name.endswith(EXTENSIONS):
                    yield os.path.join(folder, name)


def main() -> int:
    problems = []
    for path in files():
        rel = os.path.relpath(path, ROOT)
        try:
            text = open(path, encoding="utf-8").read()
        except UnicodeDecodeError:
            continue
        for n, line in enumerate(text.splitlines(), 1):
            for ch in line:
                if "\u0980" <= ch <= "\u09ff":
                    problems.append(f"{rel}:{n}: Bengali script")
                    break
                if ord(ch) > 127 and ch not in ALLOWED:
                    problems.append(f"{rel}:{n}: non-ASCII character {ch!r} (U+{ord(ch):04X})")
                    break
            if line.lstrip().startswith(("#", "##", "--", "//")):
                continue
            for m in STRING.finditer(line):
                s = m.group(1)
                if NOT_TEXT.match(s):
                    continue  # paths, ids and names, not text a player reads
                lower = s.lower()
                for word in WATCH:
                    if word in KEPT:
                        continue
                    if re.search(r"\b%s\b" % re.escape(word), lower):
                        problems.append(f"{rel}:{n}: Bangla word \"{word}\" in \"{s[:60]}\"")
    for p in problems:
        print(p)
    print("English check: %s" % ("%d problem(s)" % len(problems) if problems else "all text is English"))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
