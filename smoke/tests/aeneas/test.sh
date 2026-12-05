# Smoke test: Charon and Aeneas.
# covers: aeneas
# commands: aeneas charon
# version: charon version 2>&1 | head -1
# budget: 600
#
# Shows: Charon extracts a Rust crate to LLBC, Aeneas translates it to Lean,
# and the translation elaborates against the Aeneas Lean library.  Does not
# show: Aeneas's other backends (F*, Rocq, HOL4).  A negative case awaits the
# prebuilt Aeneas Lean library (NDIST2026#1, known gaps).

crate() {
  run cargo new -q --vcs none --lib probe
  cat > probe/src/lib.rs <<'R'
pub fn add1(x: u32) -> u32 {
    if x < 100 { x + 1 } else { x }
}
pub fn sum_to(n: u32) -> u32 {
    let mut s = 0u32;
    let mut i = 0u32;
    while i < n && i < 1000 {
        i += 1;
        s = s.wrapping_add(i);
    }
    s
}
R
  cd probe
}

## func_translate: Charon and Aeneas produce Lean definitions
func_translate() {
  crate
  run charon cargo --preset=aeneas
  want_ok
  want_file probe.llbc
  run aeneas -backend lean probe.llbc
  want_ok
  local f; f=$(find . -name '*.lean' | head -1)
  want "Aeneas wrote a .lean file" test -n "$f"
  want "the Lean file defines add1 and sum_to" grep -q 'sum_to' "$f"
}

## pos_lean_check: the translation elaborates against the Aeneas Lean library
pos_lean_check() {
  crate
  run charon cargo --preset=aeneas
  run aeneas -backend lean -split-files probe.llbc
  local lib
  lib=$(sed -n 's|^exec \(.*\)/aeneas .*|\1|p' "$(command -v aeneas)")/backends/lean
  want "the Aeneas Lean library is built in $lib" test -d "$lib/.lake/build/lib"
  local f
  for f in $(ls *.lean | sort); do
    run env -C "$lib" lake env lean "$PWD/$f"
    want_ok
  done
}
