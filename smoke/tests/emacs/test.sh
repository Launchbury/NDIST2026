# Smoke test: Emacs, in batch mode.
# covers: emacs
# commands: emacs
# version: emacs --version | head -1
# budget: 60
#
# Shows: Emacs evaluates Lisp in batch mode, as the provers' Emacs
# interfaces need.  Does not show: Proof General (its own test).

## func_batch: Emacs computes 1 + ... + 100
func_batch() {
  run emacs --batch --eval '(progn (require (quote cl-lib)) (princ (format "sum=%d\n" (cl-reduce (function +) (number-sequence 1 100)))))'
  want_ok
  want_out '^sum=5050$'
}
