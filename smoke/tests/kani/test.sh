# Smoke test: Kani.
# covers: kani
# commands: kani cargo-kani
# version: kani --version
# budget: 600
#
# Shows: Kani proves a loop correct for all inputs up to a bound, finds an
# arithmetic overflow, and turns it into a concrete counterexample test.
# Does not show: Kani's function contracts, which are unstable.

## pos_bounded_loop: a summation loop is correct for every n <= 10
pos_bounded_loop() {
  cat > sum.rs <<'R'
fn sum_to(n: u32) -> u64 {
    let mut s: u64 = 0;
    let mut i: u32 = 0;
    while i < n {
        i += 1;
        s += i as u64;
    }
    s
}

#[kani::proof]
#[kani::unwind(12)]
fn check_sum() {
    let n: u32 = kani::any();
    kani::assume(n <= 10);
    assert_eq!(2 * sum_to(n), (n as u64) * (n as u64 + 1));
}
R
  run kani sum.rs
  want_ok
  want_out 'VERIFICATION:- SUCCESSFUL'
}

midpoint() {
  run cargo new -q --vcs none --lib mid
  cat > mid/src/lib.rs <<'R'
pub fn mid(a: u32, b: u32) -> u32 {
    (a + b) / 2
}

#[cfg(kani)]
#[kani::proof]
fn check_mid() {
    let a: u32 = kani::any();
    let b: u32 = kani::any();
    assert!(mid(a, b) <= a.max(b));
}
R
  cd mid
}

## neg_overflow: cargo kani finds the overflow in (a + b) / 2
neg_overflow() {
  midpoint
  run cargo kani
  want_fail
  want_out 'VERIFICATION:- FAILED'
  want_out 'attempt to add with overflow'
}

## func_concrete_playback: the counterexample becomes a concrete test
func_concrete_playback() {
  midpoint
  run cargo kani -Z concrete-playback --concrete-playback=print
  want_out 'fn kani_concrete_playback_check_mid'
}
