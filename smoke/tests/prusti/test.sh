# Smoke test: Prusti.
# covers: prusti
# commands: prusti-rustc cargo-prusti
# version: prusti-rustc --version 2>&1 | head -1
# budget: 600
#
# Shows: Prusti, through Viper, proves a maximum function's quantified
# postcondition with a loop invariant, and reports a possible overflow both
# through prusti-rustc and through cargo prusti.  Does not show: Prusti on
# crates that depend on prusti-contracts from crates.io.

## pos_max: max_of satisfies its postcondition
pos_max() {
  cat > max.rs <<'R'
use prusti_contracts::*;

#[requires(v.len() > 0)]
#[ensures(forall(|i: usize| i < v.len() ==> v[i] <= result))]
fn max_of(v: &[u32]) -> u32 {
    let mut m = v[0];
    let mut j = 1;
    loop {
        body_invariant!(1 <= j && j <= v.len());
        body_invariant!(forall(|i: usize| i < j ==> v[i] <= m));
        if j >= v.len() {
            break;
        }
        if v[j] > m {
            m = v[j];
        }
        j += 1;
    }
    m
}

fn main() {
    let a = [3, 9, 4];
    let _ = max_of(&a);
}
R
  run prusti-rustc --edition=2018 max.rs
  want_ok
  want_out 'Successful verification'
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
