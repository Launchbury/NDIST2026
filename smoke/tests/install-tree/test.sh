# Smoke test: the installation tree itself.
# commands:
# version: du -sh /opt/ndist 2>/dev/null | cut -f1
# budget: 300
# network: host
#
# Shows: the shared account can read every file and enter every directory
# under /opt/ndist, and owns none of it.  Network: runs in the host
# namespace so that access is checked as the real shared account.  Does not
# show: that any tool works (the other tests).

## func_readable: nothing under /opt/ndist is unreadable to the shared account
func_readable() {
  find /opt/ndist -xdev \( -type d \( ! -readable -o ! -executable \) -o -type f ! -readable \) -print 2>/dev/null | head -20 > unreadable
  cat unreadable
  want "every path under /opt/ndist is readable ($(wc -l < unreadable) shown are not)" test ! -s unreadable
}

## neg_not_writable: the shared account can write nothing under /opt/ndist
neg_not_writable() {
  find /opt/ndist -xdev -writable -print 2>/dev/null | head -20 > writable
  cat writable
  want "no path under /opt/ndist is writable ($(wc -l < writable) shown are)" test ! -s writable
}
