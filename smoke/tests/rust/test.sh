# Smoke test: Rust, through rustup.
# covers: rust
# commands: cargo rustc rustdoc rustfmt rustup cargo-clippy cargo-fmt clippy-driver
# version: rustc --version
# budget: 300
#
# Shows: Cargo builds and tests a crate offline; Clippy, rustfmt, and rustdoc
# run; rustup lists the installed toolchains; a failing test and a Clippy
# lint are reported.  Does not show: fetching crates from crates.io.

crate() {
  run cargo new -q --vcs none --lib probe
  want_ok
  cat > probe/src/lib.rs <<'R'
/// The sum of 1 to n.
pub fn sum_to(n: u64) -> u64 {
    (1..=n).sum()
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn gauss() {
        assert_eq!(sum_to(100), 5050);
    }
    #[test]
    fn empty() {
        assert_eq!(sum_to(0), 0);
    }
}
R
  cd probe
}

## pos_test_lint_fmt_doc: tests pass, and Clippy, rustfmt, and rustdoc are clean
pos_test_lint_fmt_doc() {
  crate
  run cargo test --offline
  want_ok
  want_out 'test result: ok\. 2 passed'
  run cargo clippy --offline -- -D warnings
  want_ok
  run cargo fmt --check
  want_ok
  run cargo doc --offline --no-deps
  want_ok
  want_file target/doc/probe/index.html
}

## neg_test_and_lint: a failing test and a Clippy lint are reported
neg_test_and_lint() {
  crate
  mkdir -p tests
  printf '#[test]\nfn wrong() { assert_eq!(probe::sum_to(3), 7); }\n' > tests/wrong.rs
  run cargo test --offline
  want_fail
  want_out 'test result: FAILED'
  printf 'pub fn empty(v: &[u8]) -> bool { v.len() == 0 }\n' >> src/lib.rs
  run cargo clippy --offline -- -D warnings
  want_fail
  want_out 'len_zero|length comparison to zero'
}

## func_rustup: rustup lists the stable toolchain
func_rustup() {
  run rustup toolchain list
  want_ok
  want_out '^1\.[0-9]+\.[0-9]+-x86_64-unknown-linux-gnu'
}
