# Smoke test: Creusot.
# covers: creusot
# commands: cargo-creusot
# version: cargo creusot --version 2>&1 | head -1
# budget: 900
# network: host
#
# Shows: Creusot proves a maximum function's quantified postcondition
# through a loop invariant, through Why3 and its provers, and fails to prove
# an off-by-one postcondition.  Network: `cargo creusot new` depends on
# creusot-std from crates.io.  Does not show: Creusot's IDE.

project() {
  run cargo creusot new probe
  want_ok
  cd probe
}

## pos_max: max_of satisfies its postcondition
pos_max() {
  project
  cat > src/lib.rs <<'R'
use creusot_std::prelude::*;

#[requires(v@.len() > 0)]
#[ensures(forall<i: Int> 0 <= i && i < v@.len() ==> v@[i] <= result)]
pub fn max_of(v: &[u32]) -> u32 {
    let mut m = v[0];
    let mut j = 1;
    #[invariant(1 <= j@ && j@ <= v@.len())]
    #[invariant(forall<i: Int> 0 <= i && i < j@ ==> v@[i] <= m)]
    while j < v.len() {
        if v[j] > m {
            m = v[j];
        }
        j += 1;
    }
    m
}
R
  run cargo creusot
  want_ok
}

## neg_off_by_one: x + 1 == x + 2 is not proved
neg_off_by_one() {
  project
  cat > src/lib.rs <<'R'
use creusot_std::prelude::*;

#[requires(x@ < 100)]
#[ensures(result@ == x@ + 2)]
pub fn add1(x: u32) -> u32 {
    x + 1
}
R
  run cargo creusot
  want_fail
}
