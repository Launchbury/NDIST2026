# Smoke-Test Runs on the NDIST Server

**Status**: Static artifact  
**Version**: 1.0.0  
**Date**: 2026-11-20  
**Project**: NDIST 2026  
**Issue**: [#1](https://github.com/Sigil-Logic/NDIST2026/issues/1)  

---

These are the results of two runs of [`smoke/`](../../smoke/README.md) on the NDIST 2026 shared server.  Both ran at commit `69026f493049`, as the shared account `ndist`, three tests at a time.  Each file is as `ndist-smoke` wrote it on the server, and was copied here after its SHA-256 digest was checked against the server's copy.  The files are sealed records: a later run is added beside them, never written over them.

| File | Run | Started (UTC) | Wall time | Verdicts | SHA-256 |
|---|---|---|---|---|---|
| `run-20261121T003926Z-full.jsonl` | Full, with the coverage check | 2026-11-21 00:39:26 | 3 min 31 s | 139 PASS, 2 FAIL, 1 SKIP | `5fdb5efc5ad63354adc84af883e6bd8889abedf52e2e5b86ecb148ebb0e90366` |
| `run-20261121T004305Z-invert.jsonl` | `--invert`, every assertion negated | 2026-11-21 00:43:05 | 1 min 4 s | 140 PASS, 1 VACUOUS, 1 SKIP | `308b394b749af855dab9af0e83121e08b70f6870862c68c07b0c6f1ced308e41` |

What the full run shows:

- **Coverage held.**  All 44 entries in the server's tool manifest and all 114 commands in `/usr/local/bin` have a test or a recorded exclusion.
- **139 of 142 cases passed.**  The two failures are known gaps, each with an issue:
  - `easycrypt/pos_alt_ergo`: EasyCrypt cannot use Alt-Ergo ([Demonstrations#181](https://github.com/Sigil-Logic/Demonstrations/issues/181)).
  - `aeneas/pos_lean_check`: the Aeneas Lean library is not built ([Demonstrations#182](https://github.com/Sigil-Logic/Demonstrations/issues/182)).
- **The one skip is `claude/optin_prompt`,** which spends API tokens and runs only under `--opt-in`.

What the inverted run shows: every case that passes in the full run fails once its assertions are negated, so none of them passes without testing its tool.  The one VACUOUS case is `easycrypt/pos_alt_ergo`, which already fails; negating its assertions makes it pass, as it would for any failing case.

Each line is one JSON record.  A case's record gives its test, case, kind, verdict, duration, the first 16 hex digits of its test file's SHA-256, the host, the commit, and a timestamp.  Each test also has one `"kind":"version"` record, with the version string its tool reported.

<!--
Local Variables:
auto-fill-mode: nil
End:
-->
