# NDIST 2026 PQ-TFTP: the exercise's build.
#
# The verbs are Sigil Logic's shared set (the NINJA method's CI/CD/CV
# reference), so each means here what it means in every Sigil Logic
# repository.  `make help` lists them.  A verb that has nothing to do here
# still exists and says why: a missing target cannot be told from a broken one.
#
# The ICD's Markdown files and headers are its source.  `make icd` renders
# them, whole, to icd/rendered/ as one HTML and one PDF document, which are
# committed; `make check` fails when they are stale.
#
# Copyright (C) 2026 Sigil Logic
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
# 4.0 International License; see LICENSE in this exercise's top directory.

PYTHON   ?= python3
RENDERED := icd/rendered
ICD_SOURCES := icd/README.md $(wildcard icd/0*.md) ASSUMPTIONS.md \
               $(wildcard icd/c-api/include/pqtftp/*.h) $(wildcard tools/render/*.*)

.PHONY: help check ci cv cd ai-sync metrics clean \
        c-api traces coverage docs rendered icd html pdf

help:
	@echo "NDIST 2026 PQ-TFTP targets:"
	@echo "  check     the CI lane: c-api, traces, docs, and rendered, below"
	@echo "  ci        everything a change must pass: check with no step skipped,"
	@echo "            and the ICD rendered afresh, without a warning, and equal"
	@echo "            to the committed renderings: byte for byte on the pinned"
	@echo "            toolchain, in their text on another.  VERIFY=--strict"
	@echo "            refuses the text comparison"
	@echo "  cv        continuous validation and verification (says why there is none)"
	@echo "  cd        build what is published from here: the rendered ICD"
	@echo "  ai-sync   regenerate agent preludes (says why there are none)"
	@echo "  metrics   emit this run's metrics as JSON (also build/metrics.json)"
	@echo "  clean     remove derived state (build/), not the committed renderings"
	@echo ""
	@echo "  c-api     the C API compiles and links in C, Ada, and Rust, warning-free"
	@echo "            under clang -Weverything and the Clang Static Analyzer"
	@echo "  traces    the trace corpus is well formed"
	@echo "  coverage  which traces witness which criteria"
	@echo "  docs      UTF-8, document conventions, table shapes, and license notices"
	@echo "  rendered  the committed renderings of the ICD match its sources"
	@echo "  icd       render the whole ICD to $(RENDERED)/ as HTML and PDF"
	@echo "            (needs pandoc 3, XeLaTeX, and TeX Live's libertinus and dejavu fonts)"

check: c-api traces docs rendered

c-api:
	bash tools/check-c-api.sh

traces:
	$(PYTHON) tools/validate-traces.py

coverage:
	$(PYTHON) tools/validate-traces.py --coverage

docs:
	$(PYTHON) tools/check-docs.py

rendered:
	$(PYTHON) tools/render/render-icd.py check

# A step that cannot run for want of a tool fails under ci, rather than being
# skipped; and the ICD is rendered into build/, to show that it still renders
# with no warning, without touching the committed copies.  VERIFY=--strict
# (the snapshot's setting) requires the pinned toolchain, and so byte equality.
VERIFY ?=
ci:
	PQT_STRICT=1 $(MAKE) check
	$(PYTHON) tools/render/render-icd.py verify $(VERIFY) --out build/ci-render

cv:
	@echo "cv: there is no validation and verification lane here.  This directory"
	@echo "    specifies the parts and the traces that judge them; it holds no"
	@echo "    implementation to verify.  A group verifies its own part with its own"
	@echo "    tools, and judges it against the corpus (traces/README.md)."

cd: icd
	@echo "cd: the deployable artifacts are the rendered ICD, in $(RENDERED)/.  The"
	@echo "    exercise is published as a whole by its maintainers, not from here."

ai-sync:
	@echo "ai-sync: nothing to regenerate.  This directory has no agent preludes"
	@echo "    (CLAUDE.md, AGENTS.md, and the like); its documents are their own source."

metrics:
	@$(PYTHON) tools/metrics.py

icd: $(RENDERED)/pqtftp-icd.sha256
html pdf: icd

$(RENDERED)/pqtftp-icd.sha256: $(ICD_SOURCES)
	$(PYTHON) tools/render/render-icd.py render

clean:
	rm -rf build/ tools/__pycache__ tools/render/__pycache__
