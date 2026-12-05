# Smoke test: ProVerif.
# covers: proverif
# commands: proverif proveriftotex
# version: proverif -help 2>&1 | head -1
# budget: 300
#
# Shows: ProVerif proves secrecy and a non-injective correspondence for a
# small protocol under a shared key, refutes the injective correspondence
# (the message can be replayed), and refutes secrecy once the key leaks;
# proveriftotex typesets the model.  Does not show: the HTML trace output.

model() {  # model <leak: 0 or 1>
  cat > p.pv <<P
free c: channel.
type key.
fun senc(bitstring, key): bitstring.
reduc forall m: bitstring, k: key; sdec(senc(m, k), k) = m.
free s: bitstring [private].
free k: key [private].
free k2: key [private].
event sent(bitstring).
event received(bitstring).
query attacker(s).
query x: bitstring; event(received(x)) ==> event(sent(x)).
query x: bitstring; inj-event(received(x)) ==> inj-event(sent(x)).
let A = new n: bitstring; event sent(n); out(c, senc(n, k)).
let B = in(c, y: bitstring); let n = sdec(y, k) in event received(n).
process out(c, senc(s, k2)); $([ "$1" = 1 ] && echo 'out(c, k2);') ((!A) | (!B))
P
}

## pos_secrecy_correspondence: secrecy and correspondence hold
pos_secrecy_correspondence() {
  model 0
  run proverif p.pv
  want_ok
  want_out 'RESULT not attacker\(s\[\]\) is true'
  want_out 'RESULT event\(received\(x[_0-9]*\)\) ==> event\(sent\(x[_0-9]*\)\) is true'
}

## neg_replay_and_leak: replay breaks injectivity; a leaked key breaks secrecy
neg_replay_and_leak() {
  model 0
  run proverif p.pv
  want_out 'RESULT inj-event\(received\(x[_0-9]*\)\) ==> inj-event\(sent\(x[_0-9]*\)\) is false'
  model 1
  run proverif p.pv
  want_out 'RESULT not attacker\(s\[\]\) is false'
}

## func_totex: proveriftotex typesets the model
func_totex() {
  model 0
  run proveriftotex p.pv
  want_out '^\\documentclass'
  want_out 'inj\\textbf'
}
