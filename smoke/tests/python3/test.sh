# Smoke test: the system Python 3.
# covers: python3
# commands: python3
# version: python3 --version
# budget: 60
#
# Shows: Python runs with its ssl, sqlite3, and hashlib modules, and makes a
# virtual environment; an import error is reported.  Does not show: that any
# third-party package is installed.

## func_stdlib: ssl, sqlite3, hashlib, and venv work
func_stdlib() {
  run python3 -c 'import ssl, sqlite3, hashlib
c = sqlite3.connect(":memory:"); c.execute("create table t(x)")
c.executemany("insert into t values (?)", [(i,) for i in range(10)])
print(c.execute("select sum(x) from t").fetchone()[0], hashlib.sha256(b"ndist").hexdigest()[:8], ssl.OPENSSL_VERSION.split()[0])'
  want_ok
  want_out '^45 [0-9a-f]{8} OpenSSL$'
  run python3 -m venv --without-pip v
  want_ok
  run v/bin/python -c 'import sys; print(sys.prefix != sys.base_prefix)'
  want_out '^True$'
}

## neg_import: a missing module is reported
neg_import() {
  run python3 -c 'import no_such_module_ndist'
  want_fail
  want_out 'ModuleNotFoundError'
}
