# Smoke test: PRISM.
# covers: prism
# commands: prism
# version: prism -version 2>&1 | head -1
# budget: 300
#
# Shows: PRISM computes, for Knuth and Yao's die built from coin flips, the
# probability of a six (1/6) and the expected number of flips (11/3) to
# within 1e-5, proves termination with probability 1, and refutes P >= 0.2
# of a six.  Does not show: PRISM's GUI or simulator.

model() {
  cat > die.pm <<'M'
dtmc
module die
  s : [0..7] init 0;
  d : [0..6] init 0;
  [] s=0 -> 0.5 : (s'=1) + 0.5 : (s'=2);
  [] s=1 -> 0.5 : (s'=3) + 0.5 : (s'=4);
  [] s=2 -> 0.5 : (s'=5) + 0.5 : (s'=6);
  [] s=3 -> 0.5 : (s'=1) + 0.5 : (s'=7) & (d'=1);
  [] s=4 -> 0.5 : (s'=7) & (d'=2) + 0.5 : (s'=7) & (d'=3);
  [] s=5 -> 0.5 : (s'=7) & (d'=4) + 0.5 : (s'=7) & (d'=5);
  [] s=6 -> 0.5 : (s'=2) + 0.5 : (s'=7) & (d'=6);
  [] s=7 -> (s'=7);
endmodule
rewards "flips"
  s < 7 : 1;
endrewards
M
}

## pos_values: P(six) = 1/6 and E(flips) = 11/3, and termination is certain
pos_values() {
  model
  run prism die.pm -pf 'P=? [ F s=7 & d=6 ]'
  want_ok
  want_near "$(result '^Result:')" 0.1666666667 1e-5
  run prism die.pm -pf 'R{"flips"}=? [ F s=7 ]'
  want_near "$(result '^Result:')" 3.6666666667 1e-5
  run prism die.pm -pf 'P>=1 [ F s=7 ]'
  want_out '^Result: true'
}

## neg_bound: P >= 0.2 of a six is false
neg_bound() {
  model
  run prism die.pm -pf 'P>=0.2 [ F s=7 & d=6 ]'
  want_out '^Result: false'
}
