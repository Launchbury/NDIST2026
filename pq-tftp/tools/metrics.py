#!/usr/bin/env python3
# Copyright (C) 2026 Sigil Logic
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
# 4.0 International License; see LICENSE in this exercise's top directory.
"""metrics.py - Emit this run's metrics, as one JSON object, for `make metrics`.

Counts of what the exercise holds (requirements, criteria, traces, C
functions), the trace corpus's coverage of the criteria, and whether the
rendered ICD is current.  Sigil Logic's common metrics form is not yet
defined; when it is, this emits that form.  The object is printed and
written to build/metrics.json.

Usage: tools/metrics.py            (from the exercise's top directory)
"""
import datetime
import json
import os
import re
import subprocess
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))


def run(args):
    return subprocess.run([sys.executable] + args, cwd=ROOT, capture_output=True, text=True)


def main():
    r = run(["tools/validate-traces.py", "--json"])
    try:
        traces = json.loads(r.stdout)
    except ValueError:
        print("metrics: validate-traces.py --json printed no summary:\n" + r.stdout + r.stderr)
        return 1
    reqs = open(os.path.join(ROOT, "icd/03-requirements.md"), encoding="utf-8").read()
    hdir = os.path.join(ROOT, "icd/c-api/include/pqtftp")
    headers = sorted(f for f in os.listdir(hdir) if f.endswith(".h"))
    decls = set()
    for h in headers:
        text = " ".join(open(os.path.join(hdir, h), encoding="utf-8").read().split())
        decls |= set(re.findall(r"(?:(?:pqt_status|size_t|void)\s+|const pqt_component_info \*\s*)(pqt_[a-z0-9_]+)\(", text))
    rendered = run(["tools/render/render-icd.py", "check"]).returncode == 0
    m = {
        "subject": "NDIST 2026 PQ-TFTP",
        "time": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "requirements": len(re.findall(r"^### PQT-REQ-\d+", reqs, re.M)),
        "criteria": traces["criteria"],
        "criteria_witnessed": traces["criteria_witnessed"],
        "traceability_percent": round(100.0 * traces["criteria_witnessed"] / traces["criteria"], 1),
        "criteria_unwitnessed": traces["criteria_unwitnessed"],
        "traces": traces["traces"],
        "traces_accept": traces["accept"],
        "traces_reject": traces["reject"],
        "traces_by_part": traces["traces_by_part"],
        "trace_problems": traces["problems"],
        "c_headers": len(headers),
        "c_functions": len(decls),
        "rendered_icd_current": rendered,
    }
    os.makedirs(os.path.join(ROOT, "build"), exist_ok=True)
    with open(os.path.join(ROOT, "build", "metrics.json"), "w") as f:
        json.dump(m, f, indent=2)
        f.write("\n")
    print(json.dumps(m, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
