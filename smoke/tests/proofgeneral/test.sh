# Smoke test: Proof General.
# covers: proofgeneral
# commands: emacs rocq
# version: ls /opt/ndist/proofgeneral
# budget: 60
#
# Shows: Proof General loads in Emacs, opens a Rocq file in its Rocq mode,
# and finds the prover executable it is configured to start.  Does not
# show: an interactive proof session, which needs a terminal.

## func_rocq_mode: a .v file opens in coq-mode, and its prover is on PATH
func_rocq_mode() {
  printf 'Lemma l : True. Proof. exact I. Qed.\n' > P.v
  run emacs --batch --eval '(progn (find-file "P.v") (princ (format "mode=%s prog=%s found=%s\n" major-mode coq-prog-name (executable-find coq-prog-name))))'
  want_ok
  want_out 'mode=coq-mode'
  want_no_out 'found=nil'
}
