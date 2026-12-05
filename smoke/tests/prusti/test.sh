# Smoke test: Prusti.
# covers: prusti
# commands: prusti-rustc cargo-prusti
# version: ls /opt/ndist/prusti | head -1
# budget: 600
#
# Shows: Prusti, through Viper, proves loop-free contracts, reports a false
# postcondition, and reports a possible overflow both through prusti-rustc
# and through cargo prusti; proves loops through their invariants, on two
# of Prusti's own passing tests, and reports a wrong assertion after a loop.
# Does not show: quantified loop invariants over slices, which did not
# verify here (NDIST2026#1), or Prusti on crates that depend on
# prusti-contracts from crates.io.

## pos_contracts: max3 and add1 satisfy their postconditions
pos_contracts() {
  cat > m.rs <<'R'
use prusti_contracts::*;

#[ensures(result >= a && result >= b && result >= c)]
#[ensures(result == a || result == b || result == c)]
fn max3(a: i32, b: i32, c: i32) -> i32 {
    let m = if a > b { a } else { b };
    if m > c { m } else { c }
}

#[requires(x < 100)]
#[ensures(result == x + 1)]
fn add1(x: u32) -> u32 {
    x + 1
}

fn main() {
    let _ = max3(1, 2, 3);
    let _ = add1(4);
}
R
  run prusti-rustc --edition=2018 m.rs
  want_ok
  want_out 'Verification of 3 items'
  want_no_out 'error'
}

## neg_false_post: a false postcondition is reported
neg_false_post() {
  printf 'use prusti_contracts::*;\n#[ensures(result == x + 2)]\nfn add1(x: u32) -> u32 { if x < 100 { x + 1 } else { x } }\nfn main() { let _ = add1(4); }\n' > f.rs
  run prusti-rustc --edition=2018 f.rs
  want_fail
  want_out 'postcondition might not hold'
}

## pos_loops: loop invariants verify, in two loops from Prusti's own passing tests
pos_loops() {
  cat > loops.rs <<'R'
// From prusti-dev, prusti-tests/tests/verify/pass/loop-invs/invariants.rs.
use prusti_contracts::*;

fn test_basic() {
    let mut x = 0;
    loop {
        if x >= 10 {
            break;
        }
        body_invariant!(x < 10);
        x += 1;
    }
    assert!(x == 10);
}

fn test_basic_while() {
    let mut x = 0;
    while x < 10 {
        body_invariant!(x < 10);
        x += 1;
    }
    assert!(x == 10);
}

fn main() {
    test_basic();
    test_basic_while();
}
R
  run prusti-rustc --edition=2018 loops.rs
  want_ok
  want_no_out 'error'
}

## neg_loop: the same loop with a wrong final assertion is reported
neg_loop() {
  printf 'use prusti_contracts::*;\nfn f() { let mut x = 0; while x < 10 { body_invariant!(x < 10); x += 1; } assert!(x == 11); }\nfn main() { f(); }\n' > l.rs
  run prusti-rustc --edition=2018 l.rs
  want_fail
  want_out 'verification error'
}

## neg_overflow: x + y may overflow
neg_overflow() {
  printf 'fn add(x: u32, y: u32) -> u32 { x + y }\nfn main() { let _ = add(1, 2); }\n' > add.rs
  run prusti-rustc --edition=2018 add.rs
  want_fail
  want_out 'verification error'
  want_out 'overflow'
}

## neg_cargo_prusti: cargo prusti reports the same overflow in a crate
neg_cargo_prusti() {
  run cargo new -q --vcs none --lib addc
  printf 'pub fn add(x: u32, y: u32) -> u32 { x + y }\n' > addc/src/lib.rs
  cd addc
  run cargo prusti
  want_fail
  want_out 'overflow'
}
