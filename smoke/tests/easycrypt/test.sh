# Smoke test: EasyCrypt.
# covers: easycrypt
# commands: easycrypt
# version: easycrypt config | head -1
# budget: 600
#
# Shows: EasyCrypt proves a probabilistic equivalence (swapping two
# independent samplings) in its relational Hoare logic, discharges an
# arithmetic lemma through each of Z3, cvc5, CVC4, and Alt-Ergo, and fails to
# prove a false lemma.  Does not show: EasyCrypt's interactive mode.

## pos_swap: swapping independent samplings gives equal distributions
pos_swap() {
  cat > Swap.ec <<'E'
require import AllCore Distr DBool.

module M1 = {
  proc f() : bool * bool = { var x, y; x <$ {0,1}; y <$ {0,1}; return (x, y); }
}.
module M2 = {
  proc f() : bool * bool = { var x, y; y <$ {0,1}; x <$ {0,1}; return (x, y); }
}.

equiv swap_eq : M1.f ~ M2.f : true ==> ={res}.
proof. proc. swap{1} 1 1. auto. qed.
E
  run easycrypt compile -no-eco Swap.ec
  want_ok
  want_no_out '[Ee]rror'
}

arith() {
  printf 'require import AllCore.\nlemma l (x y z : int) : x < y => y < z => 2 * x + 1 < y + z.\nproof. smt(). qed.\n' > A.ec
}

## pos_z3_cvc5_cvc4: one lemma, through Z3, cvc5, and CVC4 in turn
pos_z3_cvc5_cvc4() {
  arith
  local p
  for p in Z3 CVC5 CVC4; do
    run easycrypt compile -no-eco -p "$p" A.ec
    want_ok
  done
}

## pos_alt_ergo: the same lemma through Alt-Ergo
pos_alt_ergo() {
  arith
  run easycrypt compile -no-eco -p Alt-Ergo A.ec
  want_ok
  want_no_out 'unknown prover'
}

## neg_false: x * x > 0 is not proved, since x may be 0
neg_false() {
  printf 'require import AllCore.\nlemma bad (x : int) : x * x > 0.\nproof. smt(). qed.\n' > B.ec
  run easycrypt compile -no-eco B.ec
  want_fail
}
