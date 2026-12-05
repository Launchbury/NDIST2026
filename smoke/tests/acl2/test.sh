# Smoke test: ACL2.
# covers: acl2
# commands: acl2 cert.pl
# version: echo '(good-bye)' | acl2 2>&1 | grep -m1 'ACL2 Version'
# budget: 300
#
# Shows: ACL2 proves the reverse of the reverse of a list by induction,
# using a lemma it also proves, rejects a false theorem, and cert.pl
# certifies a book.  Does not show: the community books (acl2-books).

acl2in() { printf '%s\n' "$@" '(good-bye)' > in.lisp; run bash -c 'acl2 < in.lisp'; }

## pos_induction: rev1 (rev1 x) = x for true lists, by induction
pos_induction() {
  acl2in '(defun rev1 (x) (if (endp x) nil (append (rev1 (cdr x)) (list (car x)))))' \
         '(defthm rev1-append (equal (rev1 (append a b)) (append (rev1 b) (rev1 a))))' \
         '(defthm rev1-rev1 (implies (true-listp x) (equal (rev1 (rev1 x)) x)))'
  want_count 'Q\.E\.D\.' 2
  want_no_out 'FAILED|ACL2 Error'
}

## neg_false: rev1 x = x is rejected
neg_false() {
  acl2in '(defun rev1 (x) (if (endp x) nil (append (rev1 (cdr x)) (list (car x)))))' \
         '(defthm bad (equal (rev1 x) x))'
  want_out 'FAILED'
}

## func_certify: cert.pl certifies a one-definition book
func_certify() {
  printf '(in-package "ACL2")\n(defun dbl (x) (+ (fix x) (fix x)))\n(defthm dbl-is-twice (equal (dbl x) (* 2 (fix x))))\n' > probe.lisp
  run cert.pl probe.lisp
  want_ok
  want_file probe.cert
}
