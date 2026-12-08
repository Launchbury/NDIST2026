# Smoke test: EverParse/3d, verified validators for binary formats.
# covers: everparse
# commands: everparse.sh
# version: everparse.sh --version
# budget: 300
#
# Shows: everparse.sh proves in F* that the C validator for a 3d description
# accepts exactly what the description allows, and extracts it; the C
# compiles and rejects an oversized length, a short record, and trailing
# bytes, naming the field of each failure; the plain wrapper accepts a valid
# record followed by junk, where the complete wrapper does not; a
# subtraction the description never guards fails verification; and
# --z3_test generates inputs the description accepts and rejects.  Does not
# show: the ASN.1, CBOR or TLS-style frontends, the speed of a large
# description, or anything about the wrappers and glue, which are not
# verified.

# pair: a record of a 16-bit big-endian length, at most 8, and that many
# octets; and a driver that runs both wrappers on four inputs and prints each
# verdict, with the failure the validator reported.
pair() {
  cat > Probe.3d <<'D'
entrypoint
typedef struct _Pair {
  UINT16BE len { len <= 8 };
  UINT8 data[:byte-size len];
} Pair;
D
  cat > main.c <<'C'
#include <stdio.h>
#include "ProbeWrapper.h"

static char why[256];
void ProbeEverParseError(const char *s, const char *f, const char *r)
{
  snprintf(why, sizeof why, "%s.%s: %s", s, f, r);
}

static void try(const char *name, uint8_t *b, uint32_t n)
{
  why[0] = 0;
  int c = ProbeCheckCompletePair(b, n);
  printf("%s complete %s%s%s\n", name, c ? "accept" : "reject", c ? "" : " at ", c ? "" : why);
  printf("%s prefix %s\n", name, ProbeCheckPair(b, n) ? "accept" : "reject");
}

int main(void)
{
  uint8_t hi[] = {0, 2, 'h', 'i'};
  uint8_t big[] = {0, 9, 1, 2, 3, 4, 5, 6, 7, 8, 9};
  uint8_t cut[] = {0, 3, 'h', 'i'};
  uint8_t junk[] = {0, 1, 'x', 'y'};
  try("hi", hi, sizeof hi);
  try("big", big, sizeof big);
  try("cut", cut, sizeof cut);
  try("junk", junk, sizeof junk);
  return 0;
}
C
}

# build: verify and extract Probe.3d, then compile the driver against it.
build() {
  pair
  run timeout 240 everparse.sh --complete_wrappers Probe.3d
  want_ok
  want_out '^EverParse succeeded!'
  want_file Probe.c
  want_file ProbeWrapper.c
  run gcc -std=c11 -Wall -Wextra -Werror -I. -o probe main.c Probe.c ProbeWrapper.c
  want_ok
}

## pos_validate: the verified validator accepts a two-octet record and rejects an oversized length and a short record, naming the field
pos_validate() {
  build
  run ./probe
  want_ok
  want_out '^hi complete accept$'
  want_out '^big complete reject at _Pair\.len: constraint failed'
  want_out '^cut complete reject at _Pair\.data: not enough data'
  want_out '^big prefix reject$'
  want_out '^cut prefix reject$'
}

## neg_trailing: the complete wrapper rejects a record followed by a junk octet, which the plain wrapper accepts
neg_trailing() {
  build
  run ./probe
  want_out '^junk complete reject at .*unexpected trailing bytes'
  want_out '^junk prefix accept$'
}

## neg_subtraction: verification fails on size - 4 with nothing to keep size at least 4
neg_subtraction() {
  cat > Sub.3d <<'D'
entrypoint
typedef struct _Q(UINT32 size) {
  UINT16BE block;
  UINT8 payload[:byte-size size - 4];
} Q;
D
  run timeout 240 everparse.sh Sub.3d
  want_fail
  want_out 'Cannot verify u32 subtraction'
  want_no_out '^EverParse succeeded!'
}

## func_z3_test: --z3_test writes two inputs the description accepts and two it rejects
func_z3_test() {
  pair
  run timeout 240 everparse.sh --no_batch --z3_test Probe._Pair --z3_witnesses 2 Probe.3d
  want_ok
  want_file witness.0.POS.0.ProbeValidatePair.dat
  want_file witness.1.POS.0.ProbeValidatePair.dat
  want_file witness.2.NEG.0.ProbeValidatePair.dat
  want_file witness.3.NEG.0.ProbeValidatePair.dat
}
