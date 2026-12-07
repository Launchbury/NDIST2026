#!/usr/bin/env bash
# check-c-api.sh - Mechanical checks on the PQ-TFTP C API headers.
#
# What it establishes, and nothing more:
#   1. every header compiles on its own (it includes what it uses), as strict
#      C11 under every C compiler found, with warnings as errors;
#   2. GCC's Ada spec generator accepts the headers, so an Ada/SPARK part can
#      bind them (only if a GCC with -fdump-ada-spec is found);
#   3. the skeleton (one stub per exported function, each returning
#      PQT_E_UNSUPPORTED) compiles and links against a translation unit that
#      references every declared function, so the API is complete as declared
#      and no two parts export the same symbol; and the skeleton's objects
#      export exactly the pqt_ symbols the headers declare (if nm is found);
#   4. a Rust crate root that declares a sample of the functions with
#      extern "C" links against the skeleton, if rustc is found;
#   5. every header and every skeleton source compile under clang
#      -Weverything -Werror, so no warning clang knows of
#      fires on the material we provide;
#   6. the Clang Static Analyzer reports nothing on any skeleton source or on
#      the umbrella header, with its findings promoted to errors.
# It does not check that any behavior is right: that is the exercise.  The
# API is C alone, so nothing here compiles it as C++ (07-c-api.md section 1).
#
# A step whose tool is not installed is skipped, and the summary says how
# many were.  With PQT_STRICT=1 (as `make ci` sets it) a step that cannot run
# fails instead: a skipped check looks like a passing one from outside.
#
# Usage: tools/check-c-api.sh            (from the exercise's top directory)
#
# Copyright (C) 2026 Sigil Logic
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
# 4.0 International License; see LICENSE in this exercise's top directory.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
inc="$here/icd/c-api/include"
skel="$here/icd/c-api/skeleton"
work="$(mktemp -d "${TMPDIR:-/tmp}/pqt-check.XXXXXX")"
trap 'rm -rf "$work"' EXIT

fail=0
skipped=0
pass() { printf '  ok    %s\n' "$1"; }
bad()  { printf '  FAIL  %s\n' "$1"; fail=1; }
skip() {
  if [[ "${PQT_STRICT:-0}" == 1 ]]; then bad "$1 (PQT_STRICT=1: a step that cannot run fails)"
  else printf '  skip  %s\n' "$1"; skipped=$((skipped + 1)); fi
}

headers=( $(cd "$inc/pqtftp" && ls *.h) )

ccs=()
for c in clang gcc-15 gcc-14 gcc-13 gcc; do
  if command -v "$c" >/dev/null 2>&1; then
    # Apple's gcc is clang; keep it only if it is a real GCC.
    if [[ "$c" == gcc ]] && "$c" --version 2>/dev/null | grep -qi clang; then continue; fi
    ccs+=("$c")
  fi
done
if [[ ${#ccs[@]} -eq 0 ]]; then
  echo "check-c-api: no C compiler found (clang or gcc); every step needs one"; exit 1
fi

echo "1. each header standalone, strict C11, -Werror"
for cc in "${ccs[@]}"; do
  for h in "${headers[@]}"; do
    printf '#include <pqtftp/%s>\ntypedef int pqt_check_dummy;\n' "$h" > "$work/one.c"
    if "$cc" -std=c11 -Wall -Wextra -Wpedantic -Werror -fsyntax-only -I"$inc" "$work/one.c" 2>"$work/err"; then
      pass "$cc $h"
    else
      bad "$cc $h"; sed 's/^/        /' "$work/err"
    fi
  done
done

echo "2. Ada specs generated from the headers"
adagcc=""
for c in gcc-15 gcc-14 gcc-13; do command -v "$c" >/dev/null 2>&1 && { adagcc="$c"; break; }; done
if [[ -n "$adagcc" ]]; then
  mkdir -p "$work/ada"
  if (cd "$work/ada" && "$adagcc" -c -fdump-ada-spec -I"$inc" "$inc/pqtftp/pqtftp.h" -o /dev/null 2>"$work/err"); then
    n=$(ls "$work/ada"/*.ads 2>/dev/null | wc -l | tr -d ' ')
    if [[ "$n" -ge 8 ]]; then pass "$adagcc -fdump-ada-spec: $n .ads files"; else bad "$adagcc produced only $n .ads files"; fi
  else
    bad "$adagcc -fdump-ada-spec"; sed 's/^/        /' "$work/err"
  fi
else
  skip "no GCC with -fdump-ada-spec found"
fi

echo "3. skeleton compiles and links against every declaration"
cc="${ccs[0]}"
objs=()
for s in "$skel"/*.c; do
  o="$work/$(basename "${s%.c}").o"
  if "$cc" -std=c11 -Wall -Wextra -Wpedantic -Werror -c -I"$inc" "$s" -o "$o" 2>"$work/err"; then
    objs+=("$o")
  else
    bad "$cc $(basename "$s")"; sed 's/^/        /' "$work/err"
  fi
done
# Every function the headers declare, by name.
decls=$(cat "$inc"/pqtftp/*.h | tr '\n' ' ' \
        | grep -oE '((pqt_status|size_t|void)[[:space:]]+|const pqt_component_info \*[[:space:]]*)pqt_[a-z0-9_]+\(' \
        | grep -oE 'pqt_[a-z0-9_]+\(' | tr -d '(' | sort -u)
{
  echo '#include <pqtftp/pqtftp.h>'
  echo 'typedef void (*pqt_any_fn)(void);'
  echo 'pqt_any_fn pqt_all_functions[] = {'
  for f in $decls; do echo "  (pqt_any_fn)$f,"; done
  echo '};'
  echo 'int main(void) { return pqt_all_functions[0] == 0; }'
} > "$work/refs.c"
if "$cc" -std=c11 -Wall -Wextra -Werror -Wno-cast-function-type -I"$inc" "$work/refs.c" "${objs[@]}" -o "$work/refs" 2>"$work/err"; then
  pass "$(echo "$decls" | wc -l | tr -d ' ') functions declared, all defined once, link clean"
else
  bad "link"; sed 's/^/        /' "$work/err"
fi
# An undeclared pqt_ symbol links as cleanly as none, so the link cannot
# show one: compare what the objects export with what the headers declare.
# nm prints a defined symbol as "address type name", and Mach-O prefixes _.
if command -v nm >/dev/null 2>&1; then
  defs=$(nm -g "${objs[@]}" 2>/dev/null | awk 'NF == 3 && $2 != "U" {print $3}' \
         | sed 's/^_//' | grep '^pqt_' | sort || true)
  extra=$(comm -13 <(echo "$decls") <(echo "$defs" | sort -u))
  missing=$(comm -23 <(echo "$decls") <(echo "$defs" | sort -u))
  twice=$(echo "$defs" | uniq -d)
  if [[ -z "$extra" && -z "$missing" && -z "$twice" ]]; then
    pass "the skeleton exports exactly the $(echo "$decls" | wc -l | tr -d ' ') declared pqt_ symbols"
  else
    bad "the skeleton's pqt_ exports differ from the declarations"
    [[ -z "$extra" ]]   || echo "$extra"   | sed 's/^/        not declared: /'
    [[ -z "$missing" ]] || echo "$missing" | sed 's/^/        not exported: /'
    [[ -z "$twice" ]]   || echo "$twice"   | sed 's/^/        exported twice: /'
  fi
else
  skip "nm not found, so the skeleton's exports are not compared with the declarations"
fi

echo "4. Rust extern \"C\" declarations link against the skeleton"
if command -v rustc >/dev/null 2>&1 && [[ -f "$here/tools/abi-smoke.rs" ]]; then
  ar rcs "$work/libpqtskel.a" "${objs[@]}"
  if rustc --edition 2021 -O "$here/tools/abi-smoke.rs" -L "$work" -l static=pqtskel -o "$work/abi-smoke" 2>"$work/err" \
     && "$work/abi-smoke" >"$work/out" 2>&1; then
    pass "rustc: $(cat "$work/out")"
  else
    bad "rustc abi-smoke"; sed 's/^/        /' "$work/err" "$work/out" 2>/dev/null || true
  fi
else
  skip "rustc or tools/abi-smoke.rs not found"
fi

# Steps 5 and 6 are clang's own; they skip if clang is absent.
#
# -Wno-poison-system-directories: Apple's clang warns whenever /usr/local/include
# is on the search path, which Homebrew puts there.  It is a statement about
# the host, not about our code, and it does not fire on Linux.
weverything=(-Weverything -Wno-poison-system-directories -Werror)

echo "5. clang -Weverything -Werror: headers and skeleton"
if command -v clang >/dev/null 2>&1; then
  for h in "${headers[@]}"; do
    printf '#include <pqtftp/%s>\ntypedef int pqt_check_dummy;\n' "$h" > "$work/one.c"
    if clang -std=c11 "${weverything[@]}" -fsyntax-only -I"$inc" "$work/one.c" 2>"$work/err"; then
      pass "clang -Weverything $h"
    else
      bad "clang -Weverything $h"; sed 's/^/        /' "$work/err"
    fi
  done
  for s in "$skel"/*.c; do
    if clang -std=c11 "${weverything[@]}" -fsyntax-only -I"$inc" "$s" 2>"$work/err"; then
      pass "clang -Weverything skeleton/$(basename "$s")"
    else
      bad "clang -Weverything skeleton/$(basename "$s")"; sed 's/^/        /' "$work/err"
    fi
  done
else
  skip "clang not found"
fi

echo "6. Clang Static Analyzer, findings as errors"
if command -v clang >/dev/null 2>&1; then
  analyze=(--analyze -std=c11 -Wno-poison-system-directories -I"$inc"
           -Xclang -analyzer-werror
           -Xclang -analyzer-checker=core,unix,deadcode,security,nullability,optin.portability,valist)
  printf '#include <pqtftp/pqtftp.h>\ntypedef int pqt_check_dummy;\n' > "$work/umbrella.c"
  for s in "$skel"/*.c "$work/umbrella.c"; do
    name="skeleton/$(basename "$s")"; [[ "$s" == "$work/umbrella.c" ]] && name="pqtftp.h"
    if clang "${analyze[@]}" "$s" -o "$work/analysis.plist" 2>"$work/err"; then
      pass "clang --analyze $name"
    else
      bad "clang --analyze $name"; sed 's/^/        /' "$work/err"
    fi
  done
else
  skip "clang not found"
fi

if [[ $fail -ne 0 ]]; then echo "check-c-api: FAILED"; exit 1; fi
if [[ $skipped -ne 0 ]]; then
  echo "check-c-api: all checks that ran passed; $skipped skipped for want of a tool (PQT_STRICT=1 fails them)"
else
  echo "check-c-api: all checks passed"
fi
