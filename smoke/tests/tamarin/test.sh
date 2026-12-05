# Smoke test: Tamarin, with Maude.
# covers: tamarin
# commands: tamarin-prover maude
# version: tamarin-prover --version 2>&1 | grep -m1 -i 'tamarin-prover [0-9]'
# budget: 300
#
# Shows: Tamarin, reasoning modulo the Diffie-Hellman equational theory
# through Maude, proves that a published g^x does not reveal x, finds an
# execution trace, and falsifies the secrecy of an unauthenticated DH key
# with an attack trace; Maude itself rewrites.  Does not show: Tamarin's
# interactive mode, which needs a browser.

## pos_dh_exponent: g^x does not reveal x, and the rule is reachable
pos_dh_exponent() {
  cat > DH.spthy <<'T'
theory DHExponent
begin
builtins: diffie-hellman
rule Gen: [ Fr(~x) ] --[ Secret(~x) ]-> [ Out('g'^~x) ]
lemma exponent_secret: "All x #i. Secret(x) @ #i ==> not (Ex #j. K(x) @ #j)"
lemma reachable: exists-trace "Ex x #i. Secret(x) @ #i"
end
T
  run tamarin-prover --prove DH.spthy
  want_ok
  want_out 'exponent_secret \(all-traces\): verified'
  want_out 'reachable \(exists-trace\): verified'
}

## neg_dh_mitm: unauthenticated DH key secrecy is falsified
neg_dh_mitm() {
  cat > Mitm.spthy <<'T'
theory DHMitm
begin
builtins: diffie-hellman
rule Respond: [ Fr(~y), In(X) ] --[ Accept(X^~y) ]-> [ Out('g'^~y) ]
lemma key_secret: "All k #i. Accept(k) @ #i ==> not (Ex #j. K(k) @ #j)"
end
T
  run tamarin-prover --prove Mitm.spthy
  want_out 'key_secret \(all-traces\): falsified'
  want_no_out 'key_secret \(all-traces\): verified'
}

## func_maude: Maude rewrites 10! to 3628800
func_maude() {
  cat > f.maude <<'M'
fmod FACT is
  protecting NAT .
  op fact : Nat -> Nat .
  var N : Nat .
  eq fact(0) = 1 .
  eq fact(s N) = s N * fact(N) .
endfm
red fact(10) .
quit .
M
  run maude -no-banner f.maude
  want_ok
  want_out 'result NzNat: 3628800'
}
