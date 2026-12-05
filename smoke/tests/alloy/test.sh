# Smoke test: Alloy 6.
# covers: alloy
# commands: alloy
# version: alloy version
# budget: 300
#
# Shows: Alloy's command line finds no counterexample to a true assertion
# about acyclic linked lists within scope, and finds one for a false one.
# Does not show: the GUI, which cannot reach a participant's screen.

model() {
  cat > Lists.als <<'A'
sig Node { next: lone Node }
fact Acyclic { no n: Node | n in n.^next }
assert NoSelfLoop { no n: Node | n.next = n }
check NoSelfLoop for 6
assert EveryNodeHasNext { all n: Node | some n.next }
check EveryNodeHasNext for 4
A
}

## pos_no_counterexample: NoSelfLoop holds within scope 6
pos_no_counterexample() {
  model
  run alloy exec -f -c 0 Lists.als
  want_ok
  want_out 'NoSelfLoop.*UNSAT'
}

## neg_counterexample: EveryNodeHasNext has a counterexample
neg_counterexample() {
  model
  run alloy exec -f -c 1 Lists.als
  want_out 'EveryNodeHasNext.*[^N]SAT'
}
