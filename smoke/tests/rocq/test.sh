# Smoke test: Rocq.
# covers: rocq
# commands: rocq rocqchk
# version: rocq --version
# budget: 300
#
# Shows: Rocq compiles a Stdlib development with an induction closed by nia
# and a list lemma, rocqchk checks the compiled file and finds no axioms,
# and a false lemma is rejected.  Does not show: Proof General (the
# proofgeneral test).

## pos_compile_check: compiles, and rocqchk reports no axioms
pos_compile_check() {
  cat > Probe.v <<'V'
From Stdlib Require Import Arith Lia List.
Import ListNotations.
Fixpoint sum (n : nat) : nat := match n with 0 => 0 | S m => n + sum m end.
Lemma sum_closed : forall n, 2 * sum n = n * (n + 1).
Proof. induction n as [|m IH]; simpl; nia. Qed.
Lemma rev_app : forall (A : Type) (l1 l2 : list A), rev (l1 ++ l2) = rev l2 ++ rev l1.
Proof. intros. apply rev_app_distr. Qed.
V
  run rocq compile -Q . P Probe.v
  want_ok
  want_file Probe.vo
  run rocqchk -Q . P -o P.Probe
  want_ok
  want_out 'Axioms:'
  want_out '<none>'
}

## neg_false: 2 * sum n = n * n is rejected
neg_false() {
  cat > Bad.v <<'V'
From Stdlib Require Import Lia.
Fixpoint sum (n : nat) : nat := match n with 0 => 0 | S m => n + sum m end.
Lemma bad : forall n, 2 * sum n = n * n.
Proof. induction n; simpl; nia. Qed.
V
  run rocq compile Bad.v
  want_fail
}
