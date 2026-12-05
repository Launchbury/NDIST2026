# Smoke test: Lean 4 and Lake.
# covers: lean
# commands: lean lake
# version: lean --version
# budget: 300
#
# Shows: Lean elaborates proofs by induction and omega, rejects a false
# theorem, and Lake builds a new package.  Does not show: Mathlib, which has
# a test of its own.

## pos_induction: two theorems by induction elaborate
pos_induction() {
  cat > P.lean <<'L'
def rev' {α : Type} : List α → List α
  | [] => []
  | x :: xs => rev' xs ++ [x]

theorem rev'_length {α : Type} (l : List α) : (rev' l).length = l.length := by
  induction l with
  | nil => rfl
  | cons x xs ih => simp [rev', ih]

def sum : Nat → Nat
  | 0 => 0
  | n + 1 => (n + 1) + sum n

theorem sum_ge (n : Nat) : n ≤ sum n := by
  induction n with
  | zero => simp [sum]
  | succ k ih => simp only [sum]; omega
L
  run lean P.lean
  want_ok
  want_no_out 'error'
}

## neg_false: a false theorem is rejected
neg_false() {
  printf 'theorem bad (n : Nat) : n + 1 = n := by omega\n' > B.lean
  run lean B.lean
  want_fail
  want_out 'error'
}

## func_lake: lake builds a new package
func_lake() {
  run lake new probe
  want_ok
  cd probe
  run lake build
  want_ok
  want_out 'Build completed successfully'
}
