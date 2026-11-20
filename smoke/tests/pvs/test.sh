# Smoke test: PVS.
# covers: pvs
# commands: pvs proveit pvsio
# version: ls -d /opt/ndist/pvs/*/ | head -1
# budget: 600
#
# Shows: PVS type-checks a recursive definition, discharging its
# termination and subtype TCCs, and proves its closed form by induction;
# leaves a false theorem unproved; and PVSio evaluates the definition.  Does
# not show: the Emacs interface.

theory() {  # theory <closed form>
  cat > sums.pvs <<P
sums: THEORY
BEGIN
  n: VAR nat
  sum(n): RECURSIVE nat = IF n = 0 THEN 0 ELSE n + sum(n - 1) ENDIF MEASURE n
  sum_closed: THEOREM sum(n) = $1
  %|- sum_closed : PROOF (induct-and-simplify "n") QED
END sums
P
}

## pos_induction: the TCCs and sum(n) = n(n+1)/2 are proved
pos_induction() {
  theory 'n * (n + 1) / 2'
  run proveit -s sums.pvs
  want_ok
  want_out 'Theory totals: ([0-9]+) formulas, \1 attempted, \1 succeeded'
  want_out 'Theory totals: [3-9] formulas'
}

## neg_false: sum(n) = n * n is left unproved
neg_false() {
  theory 'n * n'
  run proveit -s sums.pvs
  want_out 'Theory totals: [0-9]+ formulas'
  want_no_out 'Theory totals: ([0-9]+) formulas, \1 attempted, \1 succeeded'
}

## func_pvsio: PVSio evaluates sum(100) to 5050
func_pvsio() {
  theory 'n * (n + 1) / 2'
  run bash -c 'printf "sum(100);\nexit;\n" | pvsio sums'
  want_out '5050'
}
