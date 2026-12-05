# Smoke-Test Runs on the NDIST Server

**Status**: Static artifact  
**Version**: 1.1.0  
**Date**: 2026-12-05  
**Project**: NDIST 2026  
**Issue**: [#1](https://github.com/Sigil-Logic/NDIST2026/issues/1)  

---

These are the results of four runs of [`smoke/`](../../smoke/README.md) on the NDIST 2026 shared server, in two pairs: a full run and an inverted run on 2026-11-20 (Pacific time), and the same again on 2026-12-05, before the workshop.  Every run was as the shared account `ndist`, three tests at a time.  Each file is as `ndist-smoke` wrote it on the server, and was copied here after its SHA-256 digest was checked against the server's copy.  The files are sealed records: a later run is added beside them, never written over them.

| File | Run | Commit | Started (UTC) | Wall time | Verdicts | SHA-256 |
|---|---|---|---|---|---|---|
| `run-20261121T003926Z-full.jsonl` | Full, with the coverage check | `69026f493049` | 2026-11-21 00:39:26 | 3 min 31 s | 139 PASS, 2 FAIL, 1 SKIP | `5fdb5efc5ad63354adc84af883e6bd8889abedf52e2e5b86ecb148ebb0e90366` |
| `run-20261121T004305Z-invert.jsonl` | `--invert`, every assertion negated | `69026f493049` | 2026-11-21 00:43:05 | 1 min 4 s | 140 PASS, 1 VACUOUS, 1 SKIP | `308b394b749af855dab9af0e83121e08b70f6870862c68c07b0c6f1ced308e41` |
| `run-20261205T161559Z-full.jsonl` | Full, with the coverage check | `baa56af46d3d` | 2026-12-05 16:15:59 | 4 min 9 s | 139 PASS, 2 GAP, 1 SKIP | `98ae2e99402d612c91639531e7a72cb7da06c9a2631ec77ba5d50db87a5ddf9d` |
| `run-20261205T162025Z-invert.jsonl` | `--invert`, every assertion negated | `baa56af46d3d` | 2026-12-05 16:20:25 | 1 min 9 s | 139 PASS, 2 GAP, 1 SKIP | `1bac177d05a42fb456612e23606f6bc110f8d1324fda902b80150a9c97bbf2d5` |

## The 2026-11-20 runs

What the full run shows:

- **Coverage held.**  All 44 entries in the server's tool manifest and all 114 commands in `/usr/local/bin` have a test or a recorded exclusion.
- **139 of 142 cases passed.**  The two failures are known gaps, each with an issue:
  - `easycrypt/pos_alt_ergo`: EasyCrypt cannot use Alt-Ergo ([Demonstrations#181](https://github.com/Sigil-Logic/Demonstrations/issues/181)).
  - `aeneas/pos_lean_check`: the Aeneas Lean library is not built ([Demonstrations#182](https://github.com/Sigil-Logic/Demonstrations/issues/182)).
- **The one skip is `claude/optin_prompt`,** which spends API tokens and runs only under `--opt-in`.

What the inverted run shows: every case that passes in the full run fails once its assertions are negated, so none of them passes without testing its tool.  The one VACUOUS case is `easycrypt/pos_alt_ergo`, which already fails; negating its assertions makes it pass, as it would for any failing case.

## The 2026-12-05 runs

These re-test the server before the workshop, after it had been stopped from 2026-11-20 to 2026-12-04.  The tests are the same as in the first pair.  The one change is that the runner now reads [`known-gaps`](../../smoke/known-gaps), which lists the two failing cases above, and reports each as GAP rather than FAIL.  Both tools were left unfinished for the workshop, and each is finished during it if a participant needs it.

What the full run shows:

- **Nothing changed.**  All 48 tests report the same version string as on 2026-11-20.  All 142 cases have the same verdict, except that the two known gaps are now GAP rather than FAIL.
- **Coverage held,** over the same 44 manifest entries and 114 commands.
- **The run passed,** with exit status 0: 139 cases passed, the two known gaps were reported as such, and `claude/optin_prompt` was skipped.

What the inverted run shows: every one of the 139 cases fails once its assertions are negated, as on 2026-11-20.  The known gaps are reported as GAP, not VACUOUS, because inverting a case that already fails shows nothing.

## The records

Each line is one JSON record.  A case's record gives its test, case, kind, verdict, duration, the first 16 hex digits of its test file's SHA-256, the host, the commit, and a timestamp.  Each test also has one `"kind":"version"` record, with the version string its tool reported.

<!--
Local Variables:
auto-fill-mode: nil
End:
-->
