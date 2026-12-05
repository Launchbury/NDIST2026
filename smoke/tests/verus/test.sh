# Smoke test: Verus.
# covers: verus
# commands: verus
# version: verus --version 2>&1 | head -3 | tr '\n' ' '
# budget: 300
#
# Shows: Verus proves a maximum function's quantified postcondition through
# loop invariants, and reports both an off-by-one postcondition and a
# possible overflow.  Does not show: cargo-verus, which has its own test.

## pos_max: max_of satisfies its postcondition
pos_max() {
  cat > max.rs <<'R'
use vstd::prelude::*;
verus! {
fn max_of(v: &Vec<u32>) -> (m: u32)
    requires v.len() > 0,
    ensures
        forall|i: int| 0 <= i < v.len() ==> v[i] <= m,
        exists|i: int| 0 <= i < v.len() && v[i] == m,
{
    let mut m = v[0];
    let mut j: usize = 1;
    while j < v.len()
        invariant
            1 <= j <= v.len(),
            forall|i: int| 0 <= i < j ==> v[i] <= m,
            exists|i: int| 0 <= i < j && v[i] == m,
        decreases v.len() - j,
    {
        if v[j] > m {
            m = v[j];
        }
        j += 1;
    }
    m
}
fn main() {}
}
R
  run verus max.rs
  want_ok
  want_out '[1-9][0-9]* verified, 0 errors'
}

## neg_off_by_one_and_overflow: both errors are reported
neg_off_by_one_and_overflow() {
  cat > bad.rs <<'R'
use vstd::prelude::*;
verus! {
fn add1(x: u32) -> (r: u32)
    requires x < 100,
    ensures r == x + 2,
{ x + 1 }
fn add(x: u32, y: u32) -> u32 { x + y }
fn main() {}
}
R
  run verus bad.rs
  want_fail
  want_out 'postcondition not satisfied'
  want_out 'possible arithmetic underflow/overflow'
}
