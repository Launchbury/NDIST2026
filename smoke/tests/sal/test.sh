# Smoke test: SAL, the Symbolic Analysis Laboratory.
# covers: sal
# commands: sal-wfc sal-deadlock-checker sal-smc sal-bmc sal-inf-bmc sal-path-finder
# version: sal-smc --version
# budget: 300
#
# Shows: sal-smc proves mutual exclusion for Peterson's algorithm, and refutes
# it with a counterexample once the entry guard is gone; sal-bmc proves it by
# k-induction through Yices 2, with a lemma it proves first, and finds the
# counterexample; sal-inf-bmc proves an invariant over unbounded integers and
# refutes a false one; sal-deadlock-checker finds a deadlock; and
# sal-path-finder finds a path.  SAL exits 0 whatever its verdict, so every
# case reads the verdict from the output.  Does not show: the simulator, test
# generation, or performance on large models.

# mutex <entry guard>: Peterson's algorithm, with the given guard on entering
# the critical section.  "NOT flag_o OR turn = me" is correct; "TRUE" is not.
mutex() {
  cat > mutex.sal <<S
mutex: CONTEXT =
BEGIN
  PC: TYPE = {idle, trying, critical};
  ID: TYPE = [1..2];
  proc [me : ID, other : ID]: MODULE =
  BEGIN
    INPUT  flag_o : BOOLEAN
    OUTPUT pc : PC, flag : BOOLEAN
    GLOBAL turn : ID
    INITIALIZATION pc = idle; flag = FALSE
    TRANSITION
    [
      pc = idle --> pc' = trying; flag' = TRUE; turn' = other
      []
      pc = trying AND ($1) --> pc' = critical
      []
      pc = critical --> pc' = idle; flag' = FALSE
      []
      ELSE -->
    ]
  END;
  system: MODULE =
    (RENAME pc TO pc1, flag TO flag1, flag_o TO flag2 IN proc[1, 2])
    []
    (RENAME pc TO pc2, flag TO flag2, flag_o TO flag1 IN proc[2, 1]);
  flags: LEMMA system |- G((pc1 /= idle) = flag1 AND (pc2 /= idle) = flag2);
  exclusion: THEOREM system |- G(NOT (pc1 = critical AND pc2 = critical));
END
S
}

counter() {
  cat > counter.sal <<'S'
counter: CONTEXT =
BEGIN
  m: MODULE =
  BEGIN
    LOCAL x, y : INTEGER
    INITIALIZATION x = 0; y = 0
    TRANSITION [ TRUE --> x' = x + 2; y' = y + 1 ]
  END;
  twice: THEOREM m |- G(x = 2 * y);
  small: THEOREM m |- G(x < 10);
END
S
}

## pos_smc_mutex: the model is well formed and deadlock-free, and sal-smc proves mutual exclusion
pos_smc_mutex() {
  mutex 'NOT flag_o OR turn = me'
  run sal-wfc mutex
  want_out '^Ok\.'
  run sal-deadlock-checker mutex system
  want_out 'does NOT contain deadlock states'
  run sal-smc mutex exclusion
  want_out '^proved\.'
  want_no_out 'Counterexample'
}

## neg_smc_mutex: without the entry guard, sal-smc gives a counterexample
neg_smc_mutex() {
  mutex 'TRUE'
  run sal-smc mutex exclusion
  want_out '^Counterexample:'
  want_out 'pc2 = critical'
  want_no_out '^proved'
}

## pos_bmc_induction: sal-bmc proves the lemma by induction, then mutual exclusion with it
pos_bmc_induction() {
  mutex 'NOT flag_o OR turn = me'
  run sal-bmc -s yices2 -i -d 1 mutex flags
  want_out '^proved\.'
  run sal-bmc -s yices2 -i -d 2 -l flags mutex exclusion
  want_out '^proved\.'
  want_no_out 'Counterexample|induction rule failed'
}

## neg_bmc_mutex: without the entry guard, sal-bmc finds the counterexample within 8 steps
neg_bmc_mutex() {
  mutex 'TRUE'
  run sal-bmc -s yices2 -d 8 mutex exclusion
  want_out '^Counterexample:'
  want_no_out '^proved|^no counterexample'
}

## pos_inf_bmc: sal-inf-bmc proves x = 2y over unbounded integers by induction
pos_inf_bmc() {
  counter
  run sal-inf-bmc -s yices2 -i -d 1 counter twice
  want_out '^proved\.'
  want_no_out 'Counterexample'
}

## neg_inf_bmc: sal-inf-bmc refutes x < 10, where x reaches 10 at step 5
neg_inf_bmc() {
  counter
  run sal-inf-bmc -s yices2 -d 10 counter small
  want_out '^Counterexample:'
  want_out 'x = 10'
  want_no_out '^proved'
}

## neg_deadlock: sal-deadlock-checker finds the one state with no successor
neg_deadlock() {
  cat > dl.sal <<'S'
dl: CONTEXT =
BEGIN
  S: TYPE = {idle, busy, bad};
  m: MODULE =
  BEGIN
    LOCAL s : S
    INITIALIZATION s = idle
    TRANSITION [ s = idle --> s' = busy [] s = busy --> s' = bad ]
  END;
END
S
  run sal-deadlock-checker dl m
  want_out 'Total number of deadlock states: 1'
  want_out 's = bad'
  want_no_out 'does NOT contain'
}

## func_path_finder: sal-path-finder finds a four-step path through Peterson's algorithm
func_path_finder() {
  mutex 'NOT flag_o OR turn = me'
  run sal-path-finder -s yices2 -d 4 mutex system
  want_out '^Path'
  want_out '^Step 4:'
}
