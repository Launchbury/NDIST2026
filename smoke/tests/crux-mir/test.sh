# Smoke test: crux-mir.
# covers: crux-mir
# commands: crux-mir cargo-crux-test
# version: crux-mir --version
# budget: 600
#
# Shows: crux-mir, through cargo crux-test and mir-json, symbolically
# executes Rust and proves a bit-twiddling population count equal to a loop
# over all inputs, and refutes a version with one wrong mask.  Does not show:
# crux-mir on crates that need dependencies.

crate() {  # crate <mask>
  run cargo new -q --vcs none --lib pop
  cat > pop/src/lib.rs <<R
#[cfg(crux)]
extern crate crucible;
#[cfg(crux)]
use crucible::*;

pub fn popcount(x: u32) -> u32 {
    let x = x.wrapping_sub((x >> 1) & 0x5555_5555);
    let x = (x & 0x3333_3333).wrapping_add((x >> 2) & 0x3333_3333);
    let x = x.wrapping_add(x >> 4) & $1;
    x.wrapping_mul(0x0101_0101) >> 24
}

pub fn popcount_ref(x: u32) -> u32 {
    let mut c = 0;
    for i in 0..32 {
        c += (x >> i) & 1;
    }
    c
}

#[cfg(crux)]
#[crux::test]
fn pop_ok() {
    let x: u32 = Symbolic::symbolic("x");
    crucible_assert!(popcount(x) == popcount_ref(x));
}
R
  cd pop
}

## pos_popcount: the fast population count equals the loop for every input
pos_popcount() {
  crate 0x0F0F_0F0F
  run cargo crux-test
  want_out 'Overall status: Valid'
}

## neg_popcount: one wrong mask is refuted
neg_popcount() {
  crate 0x0F0F_0F0E
  run cargo crux-test
  want_out 'Overall status: Invalid'
}
