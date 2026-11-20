# Smoke test: F* and KaRaMeL.
# covers: fstar
# commands: fstar fstar.exe krml
# version: fstar --version | head -1
# budget: 600
#
# Shows: F* proves a lemma about a recursive function by induction, rejects
# a false lemma, and KaRaMeL extracts a machine-integer function to C that
# a C compiler accepts.  Does not show: Low* memory reasoning.

## pos_lemma: 2 * sum n = n * (n + 1), by induction
pos_lemma() {
  cat > Probe.fst <<'F'
module Probe
let rec sum (n:nat) : nat = if n = 0 then 0 else n + sum (n - 1)
let rec sum_closed (n:nat) : Lemma (2 * sum n == n * (n + 1)) =
  if n = 0 then () else sum_closed (n - 1)
F
  run fstar.exe Probe.fst
  want_ok
  want_out 'All verification conditions discharged successfully'
}

## neg_false: 2 * sum n = n * n is rejected
neg_false() {
  cat > Bad.fst <<'F'
module Bad
let rec sum (n:nat) : nat = if n = 0 then 0 else n + sum (n - 1)
let rec wrong (n:nat) : Lemma (2 * sum n == n * n) =
  if n = 0 then () else wrong (n - 1)
F
  run fstar Bad.fst
  want_fail
  want_no_out 'All verification conditions discharged successfully'
  want_out 'Error 19|could not prove post-condition|Assertion failed'
  want_no_out 'Could not resolve'
}

## func_krml: KaRaMeL extracts a UInt32 function to C and compiles it
func_krml() {
  cat > Add.fst <<'F'
module Add
let add (x y : FStar.UInt32.t) : FStar.UInt32.t = FStar.UInt32.add_mod x y
F
  run krml -tmpdir kout -skip-linking Add.fst
  want_ok
  want_file kout/Add.c
  want "Add.c defines Add_add" grep -q 'Add_add' kout/Add.c
}
