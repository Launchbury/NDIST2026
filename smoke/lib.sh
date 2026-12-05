# Assertions for smoke-test cases.  Sigil-Logic/NDIST2026#1.
#
# The runner sources this file, then the test, into a fresh shell for each
# case, in an empty working directory.  A case runs the tool with `run`, which
# keeps the output in ./out and the exit status in $RC, and then states what
# must hold with the want_* functions.  The first assertion that does not hold
# ends the case as failed.  A case that asserts nothing fails too.
#
# Under `ndist-smoke --invert` every assertion is negated, so a case whose
# assertions really test the tool fails, and one that passes is vacuous.

SMOKE_N=0
RC=0

# run CMD...: run a command, with its output in ./out and the log, and its
# exit status in $RC.  run itself never fails.
run() {
  printf '+ %s\n' "$*"
  "$@" > out 2>&1
  RC=$?
  cat out
  printf '+ exit %s\n' "$RC"
}

# want DESCRIPTION CMD...: assert that CMD succeeds.
want() {
  local d=$1 r
  shift
  SMOKE_N=$((SMOKE_N + 1))
  if "$@" > /dev/null 2>&1; then r=0; else r=1; fi
  [ "${SMOKE_INVERT:-0}" = 1 ] && r=$((1 - r))
  if [ "$r" = 0 ]; then
    printf 'ok %s\n' "$d"
  else
    printf 'FAILED %s\n' "$d"
    exit 1
  fi
}

want_ok()     { want "exit status 0 (was $RC)" test "$RC" -eq 0; }
want_fail()   { want "a nonzero exit status (was $RC)" test "$RC" -ne 0; }
want_out()    { want "output matches /$1/" grep -Eq -- "$1" out; }
want_no_out() { want "output does not match /$1/" _smoke_absent "$1"; }
want_count()  { want "$2 output line(s) match /$1/ (were $(grep -Ec -- "$1" out))" test "$(grep -Ec -- "$1" out)" -eq "$2"; }
want_file()   { want "file $1 exists and is not empty" test -s "$1"; }
want_same()   { want "$1 and $2 are identical" cmp -s "$1" "$2"; }
want_near()   { want "$1 is within $3 of $2" awk -v a="$1" -v b="$2" -v e="$3" 'BEGIN { d = a - b; exit !(a != "" && (d < 0 ? -d : d) <= e) }'; }

_smoke_absent() { ! grep -Eq -- "$1" out; }

# result REGEX: print the first number on the first output line matching REGEX.
result() { grep -E -- "$1" out | head -1 | grep -oE '[-+]?[0-9]+(\.[0-9]+)?([eE][-+]?[0-9]+)?' | head -1; }

smoke_end() {
  if [ "$SMOKE_N" -eq 0 ]; then
    echo "FAILED the case asserted nothing"
    exit 3
  fi
}
