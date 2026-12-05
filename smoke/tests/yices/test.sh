# Smoke test: the Yices SMT solver.
# covers: 
# commands: yices yices-smt2
# version: yices --version
# budget: 60
#
# Shows: Yices proves two unsatisfiable problems, one bit-vector and one
# linear-integer, and refutes a satisfiable one with the one model it has,
# which the case checks.  Does not show: performance on hard problems.

# 5x = 1 modulo 2^32 has exactly one solution, 0xcccccccd; 2x = 1 has none.
inverse() {
  cat > inv.smt2 <<'S'
(set-option :produce-models true)
(set-logic QF_BV)
(declare-const x (_ BitVec 32))
(assert (= (bvmul x #x00000005) #x00000001))
(check-sat)
(get-value (x))
S
}
even() {
  cat > even.smt2 <<'S'
(set-logic QF_BV)
(declare-const x (_ BitVec 32))
(assert (= (bvmul x #x00000002) #x00000001))
(check-sat)
S
}
cycle() {
  cat > cycle.smt2 <<'S'
(set-logic QF_LIA)
(declare-const x Int)
(declare-const y Int)
(declare-const z Int)
(assert (and (> x y) (> y z) (> z x)))
(check-sat)
S
}
INV='#xcccccccd|#b11001100110011001100110011001101|3435973837'

## pos_unsat_bv: 2x = 1 has no solution modulo 2^32
pos_unsat_bv() {
  even
  run yices-smt2 even.smt2
  want_out '^unsat$'
}

## pos_unsat_lia: x > y > z > x has no integer solution
pos_unsat_lia() {
  cycle
  run yices-smt2 cycle.smt2
  want_out '^unsat$'
}

## neg_sat_model: 5x = 1 is satisfiable, by the modular inverse 0xcccccccd
neg_sat_model() {
  inverse
  run yices-smt2 inv.smt2
  want_out '^sat$'
  want_out "$INV"
}

## pos_native: Yices's own language finds the only model of x > y > 3, x < 6
pos_native() {
  cat > n.ys <<'Y'
(define x::int)
(define y::int)
(assert (and (> x y) (> y 3) (< x 6)))
(check)
(show-model)
Y
  run yices n.ys
  want_out '^sat$'
  want_out '\(= x 5\)'
}

## neg_native: with x < 5 instead, there is no model
neg_native() {
  printf '(define x::int)\n(define y::int)\n(assert (and (> x y) (> y 3) (< x 5)))\n(check)\n' > n.ys
  run yices n.ys
  want_out '^unsat$'
}
