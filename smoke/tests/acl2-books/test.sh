# Smoke test: the certified ACL2 community books.
# covers: acl2-books
# commands: acl2
# version: echo '(good-bye)' | acl2 2>&1 | grep -m1 'ACL2 Version'
# budget: 300
#
# Shows: certified books from std and kestrel load without recertifying,
# and a std lemma is used in a proof.  Does not show: every book.

## pos_std: std/lists loads, and its rev lemmas prove a theorem
pos_std() {
  printf '%s\n' '(include-book "std/lists/top" :dir :system :uncertified-okp nil)' \
    '(defthm len-rev-rev (equal (len (rev (rev x))) (len x)))' '(good-bye)' > in.lisp
  run bash -c 'acl2 < in.lisp'
  want_out 'Q\.E\.D\.'
  want_no_out 'FAILED|ACL2 Error'
}

## pos_kestrel: a kestrel book loads, certified
pos_kestrel() {
  printf '%s\n' '(include-book "kestrel/lists-light/top" :dir :system :uncertified-okp nil)' \
    '(good-bye)' > in.lisp
  run bash -c 'acl2 < in.lisp'
  want_no_out 'ACL2 Error'
  want_out 'kestrel/lists-light/top'
}
