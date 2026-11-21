# Smoke test: hax.
# covers: hax
# commands: cargo-hax fstar-hax
# version: cargo hax --version 2>&1 | head -1
# budget: 900
#
# Shows: hax extracts a Rust crate to F*, Rocq, and Lean, and the F* output
# type-checks against hax's F* library with the F* hax pins (fstar-hax,
# v2025.10.06; the latest F* has dropped FStar.Mul, which hax opens).  Does not show: the SSProve,
# EasyCrypt, and ProVerif backends, which hax calls work in progress.

crate() {
  run cargo new -q --vcs none --lib probe
  cat > probe/src/lib.rs <<'R'
pub fn add1(x: u32) -> u32 {
    x.wrapping_add(1)
}
pub fn max3(a: u32, b: u32, c: u32) -> u32 {
    let m = if a > b { a } else { b };
    if m > c { m } else { c }
}
R
  cd probe
}

## func_fstar: cargo hax into fstar writes an F* module
func_fstar() {
  crate
  run cargo hax into fstar
  want_ok
  local f; f=$(find proofs -name '*.fst' | head -1)
  want "hax wrote an F* module" test -n "$f"
  want "the module defines max3" grep -q 'max3' "$f"
}

## pos_fstar_typecheck: the F* output type-checks against hax's F* library, with hax's F*
pos_fstar_typecheck() {
  crate
  run cargo hax into fstar
  local libs=${HAX_HOME:-/opt/ndist/hax/0.5.0}/hax-lib/proof-libs/fstar
  want "hax's F* library is installed at $libs" test -d "$libs"
  local inc=() d
  for d in $(find "$libs" "${libs%/proof-libs/fstar}/proofs/fstar/extraction" -type d); do inc+=(--include "$d"); done
  run fstar-hax "${inc[@]}" $(find proofs -name '*.fst')
  want_ok
  want_out 'All verification conditions discharged successfully|Verified module'
}

## func_rocq: cargo hax into coq writes a Rocq file
func_rocq() {
  crate
  run cargo hax into coq
  want_ok
  want "hax wrote a .v file" test -n "$(find proofs -name '*.v' | head -1)"
}

## func_lean: cargo hax into lean writes a Lean file
func_lean() {
  crate
  run cargo hax into lean
  want_ok
  want "hax wrote a .lean file" test -n "$(find . -name '*.lean' | head -1)"
}
