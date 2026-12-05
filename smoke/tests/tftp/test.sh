# Smoke test: the reference TFTP server (tftp-hpa) on 127.0.0.1:69.
# covers: tftp
# commands: tftp
# version: rpm -q tftp-server
# budget: 300
# network: host
#
# Shows: the server sends a small file and a 34 MiB file whose transfer
# wraps the 16-bit block number, each byte for byte; accepts a write into
# incoming/; and refuses reads outside its root.  Network: the server
# listens on the host's loopback, which an isolated case cannot reach.
# Does not show: RFC 2347 options, which the exercise may test itself.

## func_get_small: hello.txt arrives intact
func_get_small() {
  run tftp -m binary 127.0.0.1 -c get hello.txt
  want_same hello.txt /srv/tftp/hello.txt
}

## func_get_rollover: a 34 MiB file crosses block 65535 intact
func_get_rollover() {
  run tftp -m binary 127.0.0.1 -c get rollover-34mib.bin
  want_same rollover-34mib.bin /srv/tftp/rollover-34mib.bin
}

## func_put: a write into incoming/ arrives intact
func_put() {
  local n="ndist-smoke-$(date +%s)-$$.txt"
  printf 'smoke %s\n' "$n" > up.txt
  run tftp -m binary 127.0.0.1 -c put up.txt "incoming/$n"
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do cmp -s up.txt "/srv/tftp/incoming/$n" && break; sleep 0.5; done
  want_same up.txt "/srv/tftp/incoming/$n"
}

## neg_outside_root: reads outside /srv/tftp are refused
neg_outside_root() {
  run tftp -m binary 127.0.0.1 -c get ../../etc/passwd passwd
  want "no file arrived from ../../etc/passwd" test ! -s passwd
  run tftp -m binary 127.0.0.1 -c get /etc/shadow shadow
  want "no file arrived from /etc/shadow" test ! -s shadow
}
