# Smoke test: CryptoVerif.
# covers: cryptoverif
# commands: cryptoverif
# version: cryptoverif -help 2>&1 | head -1
# budget: 300
#
# Shows: CryptoVerif, in the random-oracle model, proves the secrecy of a key
# derived by hashing a fresh secret, and does not prove it once the secret is
# published.  Does not show: CryptoVerif's oracle front end.

model() {  # model <reveal: 0 or 1>
  cat > h.cv <<C
param qH [noninteractive].
type hashkey [fixed].
type nonce [large, fixed].
type key [large, fixed].
expand ROM_hash(hashkey, nonce, key, H, hashoracle, qH).
channel c1, c2.
query secret k.
process
  in(c1, ());
  new hk: hashkey;
  new x: nonce;
  let k: key = H(hk, x) in
  out(c2, $([ "$1" = 1 ] && echo x || echo '()'));
  hashoracle(hk)
C
}

## pos_secret: the hashed key is secret
pos_secret() {
  model 0
  run cryptoverif h.cv
  want_ok
  want_out 'All queries proved'
}

## neg_revealed: once x is published, secrecy of k is not proved
neg_revealed() {
  model 1
  run cryptoverif h.cv
  want_no_out 'All queries proved'
  want_out 'Could not prove'
}
