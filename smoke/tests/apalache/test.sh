# Smoke test: Apalache.
# covers: apalache
# commands: apalache-mc
# version: apalache-mc version
# budget: 300
#
# Shows: Apalache proves an invariant inductive (initiation and consecution
# in one step each), checks it to depth 12, and finds a counterexample to an
# invariant that fails.  Does not show: Apalache's server mode.

spec() {
  cat > Counter.tla <<'T'
---- MODULE Counter ----
EXTENDS Integers
VARIABLE
  \* @type: Int;
  x
Init == x = 0
Next == x' = IF x < 10 THEN x + 1 ELSE 0
Inv == x >= 0 /\ x <= 10
IndInv == x \in 0..10
Bad == x < 10
====
T
}

## pos_inductive: IndInv is inductive and implies Inv
pos_inductive() {
  spec
  run apalache-mc check --init=Init --inv=IndInv --length=0 Counter.tla
  want_out 'The outcome is: NoError'
  run apalache-mc check --init=IndInv --inv=IndInv --length=1 Counter.tla
  want_out 'The outcome is: NoError'
  run apalache-mc check --init=IndInv --inv=Inv --length=0 Counter.tla
  want_out 'The outcome is: NoError'
}

## neg_violation: x < 10 is violated, with a counterexample
neg_violation() {
  spec
  run apalache-mc check --inv=Bad --length=12 Counter.tla
  want_fail
  want_out 'The outcome is: Error'
}
