# Smoke test: Mathlib, from the cached build in ~/lean/mathlib-ws.
# covers: mathlib
# commands: lake
# version: cat ~/lean/mathlib-ws/lean-toolchain
# budget: 600
#
# Shows: the cached Mathlib loads, and nlinarith, norm_num, positivity,
# push_cast, and ring prove what they should, including a sum by induction;
# norm_num rejects a false equation.  A cache miss makes the case run out of
# time rather than rebuild Mathlib.  Does not show: every Mathlib module.

## pos_tactics: Mathlib tactics prove five goals
pos_tactics() {
  cat > M.lean <<'L'
import Mathlib.Tactic

example (a b : ℝ) (h₁ : 0 ≤ a) (h₂ : a ≤ b) : a * a ≤ b * b := by nlinarith
example : (2 : ℚ) ^ 10 = 1024 := by norm_num
example (x : ℝ) (hx : 0 < x) : 0 < x ^ 2 + x := by positivity

theorem sum_id (n : ℕ) : ∑ i ∈ Finset.range (n + 1), (i : ℚ) = n * (n + 1) / 2 := by
  induction n with
  | zero => simp
  | succ k ih => rw [Finset.sum_range_succ, ih]; push_cast; ring
L
  run env -C "$HOME/lean/mathlib-ws" lake env lean "$PWD/M.lean"
  want_ok
  want_no_out 'error'
}

## neg_false: norm_num rejects 2^10 = 1000
neg_false() {
  printf 'import Mathlib.Tactic\nexample : (2 : ℚ) ^ 10 = 1000 := by norm_num\n' > B.lean
  run env -C "$HOME/lean/mathlib-ws" lake env lean "$PWD/B.lean"
  want_fail
  want_out 'error'
}
