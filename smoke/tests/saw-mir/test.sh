# Smoke test: SAW on Rust, through mir-json.
# covers: saw-mir
# commands: saw saw-rustc cargo-saw-build
# version: saw --version 2>/dev/null | grep -m1 -E '^[0-9]'
# budget: 600
#
# Shows: saw-rustc and cargo-saw-build compile Rust to linked MIR, and SAW
# proves a Rust shift-and-add population count equal to its Cryptol specification over all
# inputs, and rejects a version with one wrong mask.  Does not show: SAW on
# Rust code that uses the standard library heavily.

popcry() {
  cat > Pop.cry <<'C'
module Pop where
popCount : [32] -> [32]
popCount x = sum [ if b then 1 else 0 | b <- x ]
C
}

poprs() {
  cat > "${1:-pop.rs}" <<'R'
pub fn popcount(x: u32) -> u32 {
    let x = x.wrapping_sub((x >> 1) & 0x5555_5555);
    let x = (x & 0x3333_3333).wrapping_add((x >> 2) & 0x3333_3333);
    let x = x.wrapping_add(x >> 4) & 0x0F0F_0F0F;
    let x = x.wrapping_add(x >> 8);
    let x = x.wrapping_add(x >> 16);
    x & 0x3F
}
pub fn popcount_bad(x: u32) -> u32 {
    let x = x.wrapping_sub((x >> 1) & 0x5555_5555);
    let x = (x & 0x3333_3333).wrapping_add((x >> 2) & 0x3333_3333);
    let x = x.wrapping_add(x >> 4) & 0x0F0F_0F0E;
    let x = x.wrapping_add(x >> 8);
    let x = x.wrapping_add(x >> 16);
    x & 0x3F
}
R
}
script() {  # script <linked-mir.json> <function>
  cat > p.saw <<S
enable_experimental;
import "Pop.cry";
m <- mir_load_module "$1";
let spec = do { x <- mir_fresh_var "x" mir_u32; mir_execute_func [mir_term x]; mir_return (mir_term {{ popCount x }}); };
mir_verify m "$2" [] false spec z3;
S
}

## pos_saw_rustc: saw-rustc output proved equal to the specification
pos_saw_rustc() {
  popcry; poprs
  run saw-rustc --crate-type=lib pop.rs
  want_ok
  want_file pop.linked-mir.json
  script pop.linked-mir.json pop::popcount
  run saw p.saw
  want_ok
  want_out 'Proof succeeded'
}

## pos_cargo_saw_build: the same through cargo-saw-build on a crate
pos_cargo_saw_build() {
  popcry
  run cargo new -q --vcs none --lib popc
  want_ok
  poprs popc/src/lib.rs
  cd popc
  run cargo saw-build
  want_ok
  cd ..
  local j; j=$(find popc/target -name 'popc*.linked-mir.json' | head -1)
  want "cargo saw-build wrote a linked-mir.json" test -n "$j"
  script "$j" popc::popcount
  run saw p.saw
  want_ok
  want_out 'Proof succeeded'
}

## neg_wrong_mask: one wrong mask is caught
neg_wrong_mask() {
  popcry; poprs
  run saw-rustc --crate-type=lib pop.rs
  script pop.linked-mir.json pop::popcount_bad
  run saw p.saw
  want_fail
  want_no_out 'Proof succeeded'
}
