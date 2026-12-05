# Smoke test: F* and KaRaMeL.
# covers: fstar
# commands: fstar fstar.exe krml
# version: fstar --version | head -1
# budget: 600
#
# Shows: F* proves a lemma about a recursive function by induction, rejects
# a false lemma, and extracts a machine-integer function to C both through
# KaRaMeL (krml) and through its own C backend.  This F* extracts through
# Custard (--codegen KrmlC or C, --custard_entry_module) from checked
# modules; krml run on an .fst still passes the old --codegen krml and fails.  Does not show: Low* memory reasoning.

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

addf() {
  cat > Add.fst <<'F'
module Add
let add (x y : FStar.UInt32.t) : FStar.UInt32.t = FStar.UInt32.add_mod x y
F
}

# This F* extracts through Custard, from modules it has already checked.
checked() {
  addf
  run fstar.exe --cache_checked_modules --cache_dir obj Add.fst
  want_ok
}

## func_krml: F* extracts KaRaMeL's AST, and krml compiles it to C
func_krml() {
  checked
  run fstar.exe --codegen KrmlC --custard_entry_module Add --cache_dir obj --odir kast Add.fst
  want_ok
  want_file kast/Custard.krml
  run krml -tmpdir kout -skip-linking kast/Custard.krml
  want_ok
  want_file kout/Custard.o
  want "krml's C defines add" grep -q 'add' kout/Custard.c
}

## func_c: F*'s own C backend writes C that gcc compiles
func_c() {
  checked
  run fstar.exe --codegen C --custard_entry_module Add --cache_dir obj --odir cout Add.fst
  want_ok
  want_file cout/Custard.c
  run gcc -c -I cout cout/Custard.c -o add.o
  want_ok
}
