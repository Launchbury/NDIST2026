# Smoke test: Isabelle/HOL.
# covers: isabelle
# commands: isabelle
# version: isabelle version
# budget: 600
#
# Shows: Isabelle builds a session on the installed HOL heap that proves a
# closed form by induction and a list lemma by simp, and fails a session
# with a false lemma.  Does not show: Isabelle/jEdit, which needs X11.

session() {  # session <name> <lemma>
  printf 'session %s = HOL +\n  theories %s\n' "$1" "$1" > ROOT
  cat > "$1.thy" <<I
theory $1 imports Main begin
fun sum :: "nat => nat" where
  "sum 0 = 0"
| "sum (Suc n) = Suc n + sum n"
lemma $2
lemma "rev (xs @ ys) = rev ys @ rev xs" by simp
end
I
}

## pos_build: induction and simp prove both lemmas
pos_build() {
  session NdistOk '"2 * sum n = n * Suc n" by (induction n) auto'
  run isabelle build -D . NdistOk
  want_ok
  want_out 'Finished NdistOk'
}

## neg_build: a session with a false lemma fails
neg_build() {
  session NdistBad '"sum n = n" by (induction n) auto'
  run isabelle build -D . NdistBad
  want_fail
  want_out 'NdistBad FAILED|Failed to finish proof|Failed to apply'
}
