# Smoke test: SBCL.
# covers: sbcl
# commands: sbcl
# version: sbcl --version
# budget: 60
#
# Shows: SBCL compiles a function to native code and runs it, and an
# unhandled error exits nonzero.  Does not show: ACL2 (its own test).

## func_compile_run: fib 30 is 832040, from a natively compiled function
func_compile_run() {
  printf '(defun fib (n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))\n(compile (quote fib))\n(format t "fib=~a compiled=~a~%%" (fib 30) (compiled-function-p (function fib)))\n' > f.lisp
  run sbcl --script f.lisp
  want_ok
  want_out '^fib=832040 compiled=T$'
}

## neg_error: an unhandled error exits nonzero
neg_error() {
  printf '(error "boom")\n' > e.lisp
  run sbcl --script e.lisp
  want_fail
  want_out 'boom'
}
