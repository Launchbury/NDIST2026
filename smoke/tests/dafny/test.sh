# Smoke test: Dafny.
# covers: dafny
# commands: dafny
# version: dafny --version
# budget: 600
# network: host
#
# Shows: Dafny verifies a loop against its postcondition through a loop
# invariant, runs the verified program, and reports an invariant that is
# too weak to be maintained.  Network: dafny run builds through .NET, which
# restores packages from nuget.org on first use.  Does not show: Dafny's other compilation targets.

prog() {  # prog <invariant>
  cat > Sum.dfy <<D
method SumTo(n: nat) returns (s: nat)
  ensures s == n * (n + 1) / 2
{
  s := 0;
  var i := 0;
  while i < n
    invariant 0 <= i <= n
    invariant $1
  {
    i := i + 1;
    s := s + i;
  }
}
method Main() {
  var s := SumTo(100);
  print "sum=", s, "\n";
}
D
}

## pos_verify_run: the loop verifies, and the program prints 5050
pos_verify_run() {
  prog 's == i * (i + 1) / 2'
  run dafny verify Sum.dfy
  want_ok
  want_out '[1-9][0-9]* verified, 0 errors'
  run dafny run --no-verify Sum.dfy
  want_ok
  want_out 'sum=5050'
}

## neg_weak_invariant: an invariant too weak to be maintained is reported
neg_weak_invariant() {
  prog 's <= i * i'
  run dafny verify Sum.dfy
  want_fail
  want_out '[1-9][0-9]* errors?'
}
