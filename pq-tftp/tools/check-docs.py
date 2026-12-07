#!/usr/bin/env python3
# Copyright (C) 2026 Sigil Logic
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
# 4.0 International License; see LICENSE in this exercise's top directory.
"""check-docs.py - Check the exercise's files against its documentation conventions.

What it establishes, and nothing more:
  1. every file is valid UTF-8;
  2. every Markdown document's header block (each **Field**: line before the
     first ---) ends each line with two spaces, the Markdown hard line break
     that makes the fields render as separate lines (NINJA convention C1);
  3. every Markdown document ends with the Emacs file-local block that keeps
     editors from reflowing its paragraphs (NINJA convention C2);
  4. every row of every pipe table has as many cells as the table's header;
  5. every file that can carry a comment carries the copyright and license
     notice (README.md, "License", says which files cannot, and why).
It does not check that the prose is right, or that the tables are padded
to align in the source.

Usage: tools/check-docs.py                       (from the top directory: every file)
       tools/check-docs.py --no-notices FILE...  (conventions 1 to 4 on the files named)
"""
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

# What `tools/check-docs.py` with no arguments covers: the exercise as published.
TOP = ["README.md", "ASSUMPTIONS.md", "LICENSE", "Makefile", ".gitignore", "day-one", "icd", "standards", "tools", "traces"]
# Third-party documents and records, under their own terms (README.md, "License").
THIRD_PARTY = ("standards/rfc/", "standards/errata/")
# A historical record, kept exactly as first written (day-one/README.md).
HISTORICAL = {"day-one/tftp-server-fsm-requirements.md"}
# Files that cannot carry a comment, or are generated; README.md's License section is their notice.
NO_NOTICE = {"LICENSE", "day-one/prompt.txt"}
NO_NOTICE_EXT = (".json", ".pdf", ".sha256")
SKIP_DIRS = {"__pycache__", "build"}

EMACS = "<!--\nLocal Variables:\nauto-fill-function: nil\nEnd:\n-->"
COPYRIGHT = "Copyright (C) 2026 Sigil Logic"
LICENSES = ("CC-BY-NC-SA-4.0", "CC BY-NC-SA 4.0")

problems = []


def bad(path, msg):
    problems.append(f"{path}: {msg}")


def walk(paths):
    for p in paths:
        full = os.path.join(ROOT, p)
        if os.path.isfile(full):
            yield p
            continue
        for d, dirs, files in os.walk(full):
            dirs[:] = sorted(x for x in dirs if x not in SKIP_DIRS)
            for f in sorted(files):
                if f.startswith(".") or f.endswith(".pyc"):
                    continue
                yield os.path.relpath(os.path.join(d, f), ROOT).replace(os.sep, "/")


def cells(row):
    row = re.sub(r"`[^`]*`", "x", row.replace("\\|", "x")).strip()
    return len(row.strip("|").split("|"))


def check_markdown(path, text):
    lines = text.split("\n")
    if "---" not in lines:
        bad(path, "no header block: no line that is exactly ---")
    else:
        for i, ln in enumerate(lines[:lines.index("---")], 1):
            if re.match(r"^\*\*.+\*\*:", ln) and not ln.endswith("  "):
                bad(path, f"line {i}: a header field must end with two spaces (C1)")
    if not text.rstrip("\n").endswith(EMACS):
        bad(path, "does not end with the Emacs file-local block, auto-fill-function: nil (C2)")
    in_code, i = False, 0
    while i < len(lines):
        if lines[i].startswith("```"):
            in_code = not in_code
        elif not in_code and lines[i].startswith("|") and i + 1 < len(lines) \
                and re.match(r"^\|(\s*:?-+:?\s*\|)+\s*$", lines[i + 1]):
            want, j = cells(lines[i]), i + 1
            if cells(lines[j]) != want:
                bad(path, f"line {j + 1}: the separator row has {cells(lines[j])} cells, the header {want}")
            j += 1
            while j < len(lines) and lines[j].startswith("|"):
                if cells(lines[j]) != want:
                    bad(path, f"line {j + 1}: {cells(lines[j])} cells in a table of {want}")
                j += 1
            i = j
            continue
        i += 1


def main(argv):
    notices = True
    if argv and argv[0] == "--no-notices":
        notices, argv = False, argv[1:]
    paths = argv or TOP
    missing = [p for p in paths if not os.path.exists(os.path.join(ROOT, p))]
    if missing:
        print("check-docs: not found: " + ", ".join(missing))
        return 2
    n = 0
    for path in walk(paths):
        if path.startswith(THIRD_PARTY):
            continue
        n += 1
        raw = open(os.path.join(ROOT, path), "rb").read()
        if path.endswith(".pdf"):
            continue
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError as e:
            bad(path, f"not valid UTF-8 at byte {e.start}")
            continue
        if path.endswith(".md") and path not in HISTORICAL:
            check_markdown(path, text)
        if notices and path not in NO_NOTICE and not path.endswith(NO_NOTICE_EXT):
            if COPYRIGHT not in text or not any(lic in text for lic in LICENSES):
                bad(path, f'no notice: it must say "{COPYRIGHT}" and name CC BY-NC-SA 4.0')
    for p in problems:
        print(f"  FAIL  {p}")
    if problems:
        print(f"check-docs: {len(problems)} problems in {n} files")
        return 1
    print(f"check-docs: {n} files, 0 problems")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
