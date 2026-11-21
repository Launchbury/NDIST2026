# Smoke test: Frama-C (WP and Eva), Why3, and Alt-Ergo.
# covers: frama-c
# commands: frama-c why3 alt-ergo
# version: frama-c -version
# budget: 600
#
# Shows: WP proves a maximum function's quantified contract, with
# runtime-error checks, through Alt-Ergo and through Z3, and cvc5 proves the
# goals of an absolute-difference contract (cvc5 leaves WP's quantified
# memory-model goals for max unknown); leaves a wrong
# postcondition unproved; Eva finds no alarm in a correct program and one in
# an out-of-bounds read; Why3 and Alt-Ergo each prove a goal directly.  Does
# not show: Frama-C's GUI.

maxc() {  # maxc <extra postcondition>
  cat > max.c <<C
/*@ requires n > 0 && \\valid_read(a + (0 .. n-1));
    assigns \\nothing;
    ensures \\forall integer k; 0 <= k < n ==> a[k] <= \\result;
    ensures \\exists integer k; 0 <= k < n && a[k] == \\result;
    $1 */
int max(const int *a, int n) {
  int m = a[0];
  /*@ loop invariant 1 <= i <= n;
      loop invariant \\forall integer k; 0 <= k < i ==> a[k] <= m;
      loop invariant \\exists integer k; 0 <= k < i && a[k] == m;
      loop assigns i, m;
      loop variant n - i; */
  for (int i = 1; i < n; i++) if (a[i] > m) m = a[i];
  return m;
}
C
}
ALL='Proved goals: +([0-9]+) / \1$'

wp() {  # wp <prover>: every goal proved by that prover alone, with no cache
  maxc ''
  run frama-c -wp -wp-rte -wp-cache none -wp-prover "$1" max.c
  want_ok
  want_out "$ALL"
}

## pos_wp_alt_ergo: every goal proved by Alt-Ergo
pos_wp_alt_ergo() { wp alt-ergo; }

## pos_wp_z3: every goal proved by Z3, through Why3
pos_wp_z3() { wp z3; }

## pos_wp_cvc5: cvc5 proves the goals WP's simplifier leaves to it
pos_wp_cvc5() {
  printf '/*@ requires -1000 <= a <= 1000 && -1000 <= b <= 1000;\n    ensures \\result >= 0;\n    ensures \\result == a - b || \\result == b - a;\n    assigns \\nothing; */\nint absdiff(int a, int b) { int d = a - b; if (d < 0) d = -d; return d; }\n' > ad.c
  run frama-c -wp -wp-rte -wp-no-simpl -wp-cache none -wp-prover cvc5 ad.c
  want_ok
  want_out "$ALL"
  want_out 'CVC5[^:]*: +[1-9]'
}

## neg_wp: a wrong postcondition is not proved
neg_wp() {
  maxc 'ensures \result < a[0];'
  run frama-c -wp -wp-rte -wp-cache none -wp-prover alt-ergo,z3 max.c
  want_out 'Proved goals:'
  want_no_out "$ALL"
}

## pos_neg_eva: Eva finds no alarm in a correct program, one in a bad read
pos_neg_eva() {
  printf 'int main(void) { int a[4] = {1, 2, 3, 4}; int s = 0; s += a[0]; s += a[3]; return s; }\n' > ok.c
  run frama-c -eva ok.c
  want_ok
  want_out '0 alarms generated'
  printf 'int main(void) { int a[4] = {1, 2, 3, 4}; int i = 4; return a[i]; }\n' > bad.c
  run frama-c -eva bad.c
  want_out '[1-9][0-9]* alarms? generated'
}

## func_why3_alt_ergo: Why3 with Z3, and Alt-Ergo directly, prove a goal
func_why3_alt_ergo() {
  printf 'theory T\n  use int.Int\n  goal g: forall x y: int. x < y -> 2 * x + 1 < x + y + 1\nend\n' > t.mlw
  run why3 prove -P z3 t.mlw
  want_out 'Valid'
  printf 'goal g: forall x: int. x + 1 > x\n' > t.ae
  run alt-ergo t.ae
  want_out 'Valid'
}
