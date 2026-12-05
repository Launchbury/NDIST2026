# Smoke test: Cryptol.
# covers: cryptol
# commands: cryptol abc cryptol-language-server
# version: cryptol --version 2>/dev/null | head -1
# budget: 600
#
# Shows: Cryptol proves, through Z3, Yices, and ABC, that a shift-and-add
# population count equals its specification on all 2^32 inputs, and through
# cvc5 an adder identity and a rotation property (cvc5 does not finish the
# population count in a minute); finds the
# witness of 5x = 1 with :sat; refutes x + 1 > x with its counterexample;
# and its language server answers an LSP initialize request.  Does not show:
# the remote API servers, which are listed as exclusions.

cry_module() {
  cat > Pop.cry <<'C'
module Pop where

popCount : [32] -> [32]
popCount x = sum [ if b then 1 else 0 | b <- x ]

popFast : [32] -> [32]
popFast x = e && 0x0000003F
  where
    a = x - ((x >> 1) && 0x55555555)
    b = (a && 0x33333333) + ((a >> 2) && 0x33333333)
    c = (b + (b >> 4)) && 0x0F0F0F0F
    d = c + (c >> 8)
    e = d + (d >> 16)

property pop_ok x = popFast x == popCount x

property rot_inverse (x : [32]) (n : [5]) = ((x <<< n) >>> n) == x

property add_grows (x : [32]) = x + 1 > x

property xor_add (a : [32]) (b : [32]) = a + b == (a ^ b) + ((a && b) << 1)
C
}
prove() {  # prove <solver> <property>
  cry_module
  printf ':load Pop.cry\n:set prover=%s\n:prove %s\n' "$1" "$2" > p.icry
  run cryptol -b p.icry
  want_out 'Q\.E\.D\.'
  want_no_out 'Counterexample'
}

## pos_z3: Z3 proves the population count and the rotation property
pos_z3() { prove z3 pop_ok; prove z3 rot_inverse; }

## pos_cvc5: cvc5 proves the adder identity and the rotation property
pos_cvc5() { prove cvc5 xor_add; prove cvc5 rot_inverse; }

## pos_yices: Yices proves the population count
pos_yices() { prove yices pop_ok; }

## pos_abc: ABC proves the population count
pos_abc() { prove abc pop_ok; }

## pos_sat: :sat finds the witness 0xcccccccd of 5x = 1
pos_sat() {
  cry_module
  printf ':load Pop.cry\n:sat \\(x : [32]) -> x * 5 == 1\n' > s.icry
  run cryptol -b s.icry
  want_out '0xcccccccd'
}

## neg_counterexample: x + 1 > x is refuted at 0xffffffff
neg_counterexample() {
  cry_module
  printf ':load Pop.cry\n:set prover=z3\n:prove add_grows\n' > n.icry
  run cryptol -b n.icry
  want_out 'Counterexample'
  want_out '0xffffffff'
  want_no_out 'Q\.E\.D\.'
}

## func_language_server: the language server answers an LSP initialize request
func_language_server() {
  local body='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}'
  # Keep its input open long enough to answer: at end of input it stops
  # without writing a reply it has already started.
  { printf 'Content-Length: %d\r\n\r\n%s' "${#body}" "$body"; sleep 5; } \
    | timeout 30 cryptol-language-server > lsp.out 2>&1
  run cat lsp.out
  want_out '"capabilities"'
}
