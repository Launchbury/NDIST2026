# Smoke test: the TLA+ tools (TLC, PlusCal, SANY).
# covers: tlc
# commands: tlc pcal sany
# version: tlc -h 2>&1 | grep -m1 -i version
# budget: 300
#
# Shows: SANY parses a module and rejects an undefined operator; TLC explores
# all 5,000 states of a spec and finds its invariant holds, and finds the
# Die Hard puzzle's solution as an invariant violation with a trace; PlusCal
# translates an algorithm that TLC then checks.  Does not show: tla2tex,
# which needs LaTeX and is excluded.

counters() {
  cat > Counters.tla <<'T'
---- MODULE Counters ----
EXTENDS Naturals
VARIABLES x, y
Init == x = 0 /\ y = 0
Next == \/ x' = (x + 1) % 100 /\ y' = y
        \/ y' = (y + 1) % 50 /\ x' = x
Inv == x \in 0..99 /\ y \in 0..49
====
T
  printf 'INIT Init\nNEXT Next\nINVARIANT Inv\n' > Counters.cfg
}

## pos_all_states: TLC checks 5000 distinct states with no error
pos_all_states() {
  counters
  run tlc -workers 1 -config Counters.cfg Counters.tla
  want_out 'Model checking completed. No error has been found'
  want_out '5000 distinct states found'
}

## neg_diehard: TLC finds the Die Hard solution as a violated invariant
neg_diehard() {
  cat > DieHard.tla <<'T'
---- MODULE DieHard ----
EXTENDS Naturals
VARIABLES small, big
Min(m, n) == IF m < n THEN m ELSE n
Init == small = 0 /\ big = 0
Next == \/ small' = 3 /\ big' = big
        \/ big' = 5 /\ small' = small
        \/ small' = 0 /\ big' = big
        \/ big' = 0 /\ small' = small
        \/ /\ small' = small - Min(small, 5 - big)
           /\ big' = big + Min(small, 5 - big)
        \/ /\ big' = big - Min(big, 3 - small)
           /\ small' = small + Min(big, 3 - small)
NotSolved == big /= 4
====
T
  printf 'INIT Init\nNEXT Next\nINVARIANT NotSolved\n' > DieHard.cfg
  run tlc -workers 1 -config DieHard.cfg DieHard.tla
  want_fail
  want_out 'Invariant NotSolved is violated'
  want_out 'big = 4'
}

## pos_pluscal: an algorithm is translated by pcal and checked by TLC
pos_pluscal() {
  cat > Sum.tla <<'T'
---- MODULE Sum ----
EXTENDS Naturals, TLC
(* --algorithm Sum
variables i = 0, s = 0;
begin
  L: while i < 10 do
       i := i + 1;
       s := s + i;
     end while;
  Check: assert s = 55;
end algorithm *)
\* BEGIN TRANSLATION
\* END TRANSLATION
====
T
  run pcal Sum.tla
  want_ok
  want_out 'Translation completed'
  printf 'SPECIFICATION Spec\n' > Sum.cfg
  run tlc -workers 1 -config Sum.cfg Sum.tla
  want_out 'Model checking completed. No error has been found'
}

## neg_sany: SANY rejects an undefined operator
neg_sany() {
  counters
  run sany Counters.tla
  want_ok
  want_out 'Semantic processing of module Counters'
  printf -- '---- MODULE Bad ----\nInit == Undefined(1)\n====\n' > Bad.tla
  run sany Bad.tla
  want_out 'Unknown operator'
}
