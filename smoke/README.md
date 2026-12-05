# Smoke Tests for the NDIST Server

**Status**: Living document  
**Version**: 0.2.0  
**Date**: 2026-12-05  
**Project**: NDIST 2026  
**Issue**: [#1](https://github.com/Sigil-Logic/NDIST2026/issues/1)  

---

Every tool installed on the NDIST 2026 shared server has a test here.  Each test shows that its tool does real work: it proves something that takes effort, and it rejects something false.  The harness runs them on the server as the shared account, `ndist`, and fails if any installed tool has no test.

## Running them

On the server:

```bash
ndist-smoke              # every test, two at a time
ndist-smoke kani tamarin # just these
ndist-smoke --list       # the tests, their cases, and what each case shows
ndist-smoke -j 3 -q      # three at a time, printing failures only
```

If a tool seems broken, run its test before reporting it.  A passing test means the installation works, and the problem is more likely in the input.

Each case prints one line: its verdict, its name, its time, and what it shows.  A failed case also prints the assertion that failed and the end of its log.  A case listed in [`known-gaps`](known-gaps) is reported as GAP rather than FAIL (see [Known gaps](#known-gaps)).  The exit status is 0 only if every case and the coverage check passed, known gaps aside.

| Option | Effect |
|---|---|
| `-j N` | Run N tests at once.  Cases within a test run in order |
| `--opt-in` | Also run opt-in cases.  The only one sends a prompt to the Anthropic API, which costs tokens |
| `--invert` | Negate every assertion.  Every case must then fail, and one that still passes is reported as VACUOUS.  Run it on tests that pass: a case that already fails can pass inverted.  Known gaps are reported as GAP |
| `--no-coverage` | Skip the coverage check |
| `--keep` | Keep every case's working directory and log |
| `--json FILE` | Write the results as JSON Lines to FILE |

Results go to `~/.local/state/ndist-smoke/results-<time>.jsonl`, one record per case.  Each record gives the case's verdict and duration, the digest of its test file, the host, and the commit of these tests.  The logs of failed cases go beside the results.

## What each test does

A test is `tests/<name>/test.sh`, a Bash file that the runner sources.  It starts with a header:

```bash
# Smoke test: Kani.
# covers: kani                  entries in /opt/ndist/tools.manifest
# commands: kani cargo-kani     commands it runs
# version: kani --version       how to record the tool's version
# budget: 600                   seconds for all its cases together
# network: host                 only if it needs more than loopback
#
# Shows: ...  Does not show: ...
```

The `Shows` and `Does not show` paragraph is required.  It states the claim the test makes about the installation, and the claim it does not make.

A case is a function whose name starts with its kind:

| Prefix | Kind | What it must show |
|---|---|---|
| `pos_` | Positive | The tool proves or checks something that takes real work |
| `neg_` | Negative | The tool reports a false property as failed, with a counterexample, an attack trace, or an unproved goal |
| `func_` | Functional | For tools that do not verify, such as editors and runtimes, that the tool does its job |
| `optin_` | Opt-in | Runs only under `--opt-in`, because it costs something |

The line `## <case>: <what it shows>` above each function is its description.

Each case runs in a new, empty directory.  Unless its test declares `network: host`, it also runs in a network namespace of its own, with loopback only.  The case runs the tool with `run`, which keeps the output in `./out` and the exit status in `$RC`, and then states what must hold:

```bash
## neg_overflow: cargo kani finds the overflow in (a + b) / 2
neg_overflow() {
  midpoint                       # a helper in the same file writes the crate
  run cargo kani
  want_fail                      # a nonzero exit status
  want_out 'VERIFICATION:- FAILED'
  want_out 'attempt to add with overflow'
}
```

The assertions are in [`lib.sh`](lib.sh).  The first assertion that does not hold ends the case as failed, and a case that asserts nothing fails too.

| Assertion | Holds when |
|---|---|
| `want_ok`, `want_fail` | The last `run` exited 0, or did not |
| `want_out RE`, `want_no_out RE` | The output matches the extended regular expression, or does not |
| `want_count RE N` | Exactly N output lines match |
| `want_file F`, `want_same A B` | F exists and is not empty; A and B are identical |
| `want_near X Y E` | X is within E of Y |
| `want DESC CMD...` | CMD succeeds; DESC says what that means |

## Known gaps

Two tools were not finished before the workshop.  Each is installed and works in part, and the part that does not work fails its test:

| Case | What does not work | What does | Issue |
|---|---|---|---|
| `easycrypt/pos_alt_ergo` | EasyCrypt cannot use Alt-Ergo | EasyCrypt with Z3, cvc5, and CVC4 | [Demonstrations#181](https://github.com/Sigil-Logic/Demonstrations/issues/181) |
| `aeneas/pos_lean_check` | The Aeneas Lean library is not built, so the Lean that Aeneas writes cannot be checked | Charon and Aeneas, translating Rust to Lean | [Demonstrations#182](https://github.com/Sigil-Logic/Demonstrations/issues/182) |

We will finish either one during the workshop if someone needs it.  Ask the moderators.

These cases are listed in [`known-gaps`](known-gaps), so the runner reports them as GAP and they do not fail the run.  A listed case that starts to pass is reported as PASS, with a note to remove its line.

## Coverage

The harness reads two lists on the server: the tool manifest, and the commands the installer puts in `/usr/local/bin`.  Every item on them must be named by some test's `covers:` or `commands:` line, or else listed in [`exclusions`](exclusions) with a reason.  If anything is missing, the run fails.  A test that names a tool the server does not have also fails the run.  A newly installed tool therefore fails the suite until it has a test.

## Adding a test for your tool

If your skill uses a tool that is on the server, add a test for it.  Two cases are enough to start: one `pos_` that does real work, and one `neg_` that makes the tool say no.  Then run `ndist-smoke <name>` and `ndist-smoke --invert <name>`; the first should pass and the second should fail.  Open a pull request with the test.  If your tool is not on the server yet, say so in the pull request.

## How the tests reach the server

The server holds no GitHub credential.  Its administrators install these tests with `deploy.sh smoke`, from Sigil Logic's Demonstrations repository, which copies `smoke/` and its commit to the server.  There it checks the copy by digest, installs it read-only under `/opt/ndist/smoke`, and runs it.

<!--
Local Variables:
auto-fill-mode: nil
End:
-->
