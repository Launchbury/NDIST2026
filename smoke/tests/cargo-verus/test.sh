# Smoke test: cargo-verus.
# commands: cargo-verus
# version: verus --version 2>&1 | grep -m1 Version
# budget: 600
# network: host
#
# Shows: cargo verus makes a new project and verifies it, and reports a
# wrong postcondition.  Network: the new project's Cargo.toml may fetch vstd
# from crates.io.  Does not show: Verus on a single file (the verus test).

project() {
  run cargo verus new --lib probe
  want_ok
  cd probe
  cat > src/lib.rs <<R
use vstd::prelude::*;
verus! {
pub fn add1(x: u32) -> (r: u32)
    requires x < 100,
    ensures r == x + $1,
{ x + 1 }
}
R
}

## pos_verify: cargo verus verify succeeds on a correct crate
pos_verify() {
  project 1
  run cargo verus verify
  want_ok
  want_out '[1-9][0-9]* verified, 0 errors'
}

## neg_verify: a wrong postcondition is reported
neg_verify() {
  project 2
  run cargo verus verify
  want_fail
  want_out 'postcondition not satisfied'
}
