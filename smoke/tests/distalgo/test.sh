# Smoke test: DistAlgo.
# covers: distalgo
# commands: dar dac
# version: dar --version 2>&1 | head -1
# budget: 300
#
# Shows: DistAlgo compiles and runs four processes that exchange messages
# over loopback until each has heard from the other three; the compiler
# rejects a syntax error.  Does not show: DistAlgo across machines.

## func_exchange: four processes each receive three messages
func_exchange() {
  cat > ex.da <<'D'
class P(process):
    def setup(peers: set):
        self.got = 0
    def run():
        send(('ping', self), to=peers)
        await(got == len(peers))
        output('done', got)
    def receive(msg=('ping', p)):
        got += 1

def main():
    ps = new(P, num=4)
    for p in ps:
        setup(p, (ps - {p},))
    start(ps)
D
  run dar ex.da
  want_count 'done 3' 4
}

## neg_syntax: dac reports a syntax error and writes nothing (it exits 0)
neg_syntax() {
  printf 'class P(process):\n    def run(:\n        pass\n' > bad.da
  run dac bad.da
  want_out 'SyntaxError'
  want "dac wrote no bad.py" test ! -e bad.py
}
