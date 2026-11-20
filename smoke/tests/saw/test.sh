# Smoke test: SAW on LLVM.
# covers: saw
# commands: saw clang-19
# version: saw --version 2>/dev/null
# budget: 900
#
# Shows: SAW proves a clang-compiled shift-and-add population count equal to
# its Cryptol specification on all 2^32 inputs, through Z3, Yices, cvc5, and
# ABC, and through the Boolector and Bitwuzla it bundles; and rejects a
# version with one wrong mask.  Does not show: SAW on Rust (the saw-mir test).

popcry() {
  cat > Pop.cry <<'C'
module Pop where
popCount : [32] -> [32]
popCount x = sum [ if b then 1 else 0 | b <- x ]
C
}
popc() {
  cat > pop.c <<'C'
#include <stdint.h>
uint32_t popcount(uint32_t x) {
  x = x - ((x >> 1) & 0x55555555u);
  x = (x & 0x33333333u) + ((x >> 2) & 0x33333333u);
  x = (x + (x >> 4)) & 0x0F0F0F0Fu;
  x = x + (x >> 8);
  x = x + (x >> 16);
  return x & 0x3Fu;
}
uint32_t popcount_bad(uint32_t x) {
  x = x - ((x >> 1) & 0x55555555u);
  x = (x & 0x33333333u) + ((x >> 2) & 0x33333333u);
  x = (x + (x >> 4)) & 0x0F0F0F0Eu;
  x = x + (x >> 8);
  x = x + (x >> 16);
  return x & 0x3Fu;
}
C
  run clang-19 -g -O1 -c -emit-llvm pop.c -o pop.bc
  want_file pop.bc
}
verify() {  # verify <function> <tactic>
  popcry; popc
  {
    echo 'import "Pop.cry";'
    echo 'm <- llvm_load_module "pop.bc";'
    echo 'let spec = do { x <- llvm_fresh_var "x" (llvm_int 32); llvm_execute_func [llvm_term x]; llvm_return (llvm_term {{ popCount x }}); };'
    echo "llvm_verify m \"$1\" [] false spec $2;"
  } > p.saw
  run saw p.saw
}

## pos_z3: proved through Z3
pos_z3() { verify popcount z3; want_ok; want_out 'Proof succeeded'; }

## pos_yices: proved through Yices
pos_yices() { verify popcount yices; want_ok; want_out 'Proof succeeded'; }

## pos_cvc5: proved through cvc5
pos_cvc5() { verify popcount cvc5; want_ok; want_out 'Proof succeeded'; }

## pos_abc: proved through ABC
pos_abc() { verify popcount abc; want_ok; want_out 'Proof succeeded'; }

## pos_boolector: proved through the bundled Boolector
pos_boolector() { verify popcount boolector; want_ok; want_out 'Proof succeeded'; }

## pos_bitwuzla: proved through the bundled Bitwuzla
pos_bitwuzla() { verify popcount bitwuzla; want_ok; want_out 'Proof succeeded'; }

## neg_wrong_mask: one wrong mask is caught
neg_wrong_mask() {
  verify popcount_bad z3
  want_fail
  want_out '[Cc]ounterexample|Proof failed|Subgoal failed'
  want_no_out 'Proof succeeded'
}
