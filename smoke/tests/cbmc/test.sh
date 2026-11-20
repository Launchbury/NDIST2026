# Smoke test: CBMC and its goto tools, and JBMC.
# covers: cbmc
# commands: cbmc goto-cc goto-instrument goto-analyzer jbmc
# version: cbmc --version
# budget: 300
#
# Shows: CBMC proves a bounded loop correct, with unwinding assertions; finds
# an out-of-bounds write; the goto-cc and goto-instrument pipeline finds it
# too; goto-analyzer's interval domain proves and refutes an assertion; JBMC
# proves a Java assertion and finds an index out of bounds.  Does not show:
# the auxiliary tools listed as exclusions.

## pos_bounded_loop: the sum of 1..n is n(n+1)/2 for every n <= 10
pos_bounded_loop() {
  cat > p.c <<'C'
#include <assert.h>
unsigned sum(unsigned n) { unsigned s = 0; for (unsigned i = 1; i <= n; i++) s += i; return s; }
int main(void) { unsigned n; __CPROVER_assume(n <= 10); assert(2 * sum(n) == n * (n + 1)); return 0; }
C
  run cbmc p.c --unwind 12 --unwinding-assertions
  want_ok
  want_out 'VERIFICATION SUCCESSFUL'
}

oob() {
  cat > n.c <<'C'
int main(void) { int a[4]; unsigned i; if (i <= 4) a[i] = 1; return 0; }
C
}

## neg_out_of_bounds: a write to a[4] is found
neg_out_of_bounds() {
  oob
  run cbmc n.c --bounds-check
  want_fail
  want_out 'VERIFICATION FAILED'
  want_out 'upper bound'
}

## neg_goto_pipeline: goto-cc and goto-instrument find the same write
neg_goto_pipeline() {
  oob
  run goto-cc n.c -o n.gb
  want_ok
  run goto-instrument --bounds-check n.gb n2.gb
  want_ok
  run cbmc n2.gb
  want_out 'VERIFICATION FAILED'
}

## pos_goto_analyzer: intervals prove 0 <= y <= 20 and refute y == 7
pos_goto_analyzer() {
  cat > a.c <<'C'
#include <assert.h>
int nondet(void);
int main(void) { int x = nondet(); if (x < 0) x = 0; if (x > 10) x = 10; int y = 2 * x; assert(y >= 0 && y <= 20); assert(y == 7); return 0; }
C
  run goto-cc a.c -o a.gb
  want_ok
  run goto-analyzer a.gb --verify --intervals
  want_out 'assertion y >= 0 && y <= 20: SUCCESS'
  want_out 'assertion y == 7: (FAILURE|UNKNOWN)'
  want_no_out 'assertion y == 7: SUCCESS'
}

## pos_jbmc: JBMC proves a Java assertion and finds an index out of bounds
pos_jbmc() {
  cat > P.java <<'J'
public class P {
  static int abs(int x) { return x < 0 ? -x : x; }
  public static void main(String[] args) { int x = args.length - 5; assert abs(x) >= 0; }
}
J
  cat > Q.java <<'J'
public class Q {
  public static void main(String[] args) { int[] a = new int[3]; a[args.length] = 1; }
}
J
  run javac -g P.java Q.java
  want_ok
  run jbmc P
  want_out 'VERIFICATION SUCCESSFUL'
  run jbmc Q
  want_out 'VERIFICATION FAILED'
}
