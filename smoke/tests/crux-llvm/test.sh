# Smoke test: crux-llvm.
# covers: crux-llvm
# commands: crux-llvm clang-19
# version: crux-llvm --version
# budget: 300
#
# Shows: crux-llvm symbolically executes C compiled by clang 19 and proves a
# bit-twiddling population count equal to a loop over all 2^32 inputs, and
# refutes a version with one wrong mask, with a counterexample.  Does not
# show: crux-llvm on C++.

cprog() {  # cprog <mask>
  cat > p.c <<C
#include <stdint.h>
#include <crucible.h>
uint32_t popcount(uint32_t x) {
  x = x - ((x >> 1) & 0x55555555u);
  x = (x & 0x33333333u) + ((x >> 2) & 0x33333333u);
  x = (x + (x >> 4)) & $1;
  return (x * 0x01010101u) >> 24;
}
uint32_t popcount_ref(uint32_t x) {
  uint32_t c = 0;
  for (int i = 0; i < 32; i++) c += (x >> i) & 1u;
  return c;
}
int main(void) {
  uint32_t x = crucible_uint32_t("x");
  check(popcount(x) == popcount_ref(x));
  return 0;
}
C
}

## pos_popcount: the fast population count equals the loop for every input
pos_popcount() {
  cprog 0x0F0F0F0Fu
  run crux-llvm p.c
  want_out 'Overall status: Valid'
}

## neg_popcount: one wrong mask is refuted
neg_popcount() {
  cprog 0x0F0F0F0Eu
  run crux-llvm p.c
  want_out 'Overall status: Invalid'
  want_no_out 'Overall status: Valid'
}
