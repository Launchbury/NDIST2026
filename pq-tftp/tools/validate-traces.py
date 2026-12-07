#!/usr/bin/env python3
# Copyright (C) 2026 Sigil Logic
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
# 4.0 International License; see LICENSE in this exercise's top directory.
"""validate-traces.py - Check that every trace in the corpus is well formed.

What it establishes, and nothing more:
  1. each file parses as JSON and has the fields traces/README.md requires;
  2. the identifier is well formed, unique, and matches the file name;
  3. every criterion a trace witnesses exists in icd/03-requirements.md;
  4. every event, action, packet, field, and enumerator name is one the
     README defines for the trace's subject;
  5. every endpoint name and every symbol a trace uses is defined in it, and
     every symbol's term parses in the README's term language;
  6. now_ms never decreases along a trace, modulo 2^32 (README "Conventions");
  7. prose fields contain no em-dash.
It does not run any trace against anything: whether a trace's outputs are
right is a question about behavior, which this script cannot answer.

Usage: tools/validate-traces.py [--coverage | --json | --builds] [files or directories ...]
       (default: traces/corpus, from NDIST-PQ-TFTP/)

--json prints the summary as one JSON object, for `make metrics`.
--builds lists the builds of F1 and F3 the corpus needs, and the traces each
runs (traces/README.md, "Builds").
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REQS = os.path.join(HERE, "icd", "03-requirements.md")
CORPUS = os.path.join(HERE, "traces", "corpus")

PARTS = {"F1", "F2", "F3", "F4", "F5", "F6", "SYS"}
SUBJECTS = {
    "decode": "F2", "encode": "F2",
    "endpoint": "F1", "request_decide": "F1", "oack_check": "F1",
    "hs_initiator": "F3", "hs_responder": "F3",
    "integrity": "F4", "pq_endpoint": "F4", "acceptance": "F5",
    "bcr": "F6", "boot_select": "F6", "update_agent": "F6",
}
STATUSES = {"OK", "E_INVALID_ARGUMENT", "E_CAPACITY", "E_STATE",
            "E_UNSUPPORTED", "E_CRYPTO", "E_INTERNAL"}
OUTCOMES = {"COMPLETED", "ABORTED", "ABANDONED"}
DECODE_ERRORS = {
    "OK", "EMPTY", "SHORT_HEADER", "UNKNOWN_OPCODE", "REQUEST_TOO_LONG",
    "UNTERMINATED_FILENAME", "EMPTY_FILENAME", "UNTERMINATED_MODE",
    "INCOMPLETE_OPTION", "EMPTY_OPTION_NAME", "DUPLICATE_OPTION",
    "TOO_MANY_OPTIONS", "PAYLOAD_TOO_LONG", "BAD_LENGTH",
    "UNTERMINATED_MESSAGE", "TRAILING_BYTES", "BAD_HS_VERSION", "EMPTY_OACK"}
FEATURES = {"BLKSIZE", "TSIZE", "TIMEOUT", "PQ", "PQ_REQUIRED", "WRITE",
            "UPDATE_AGENT", "REFUSE_WHEN_FULL"}
ACCEPTED = {"blksize", "timeout", "tsize", "pq"}
ACCEPT_VERDICTS = {"ACCEPT", "INCOMPLETE", "TOO_LARGE", "MALFORMED",
                   "BAD_SIGNATURE", "DIGEST_MISMATCH", "WRONG_DEVICE",
                   "ROLLBACK", "NOT_NEWER"}
UPDATE_STATUSES = {"INSTALLED_PENDING", "COMMITTED", "REJECTED",
                   "TRANSFER_FAILED", "STORAGE_FAILED", "TOO_LARGE",
                   "BUSY_IN_TRIAL"}
# The order of the feature bits in pqt_common.h.
# The features a subject's parts need: F4 (pq_endpoint's integrity layer) and
# F3 exist only in a build with PQ.
SUBJECT_FEATURES = {"pq_endpoint": ("PQ",), "hs_responder": ("PQ",)}
FEATURE_ORDER = ["BLKSIZE", "TSIZE", "TIMEOUT", "PQ", "PQ_REQUIRED", "WRITE", "UPDATE_AGENT",
                 "REFUSE_WHEN_FULL"]

PACKET_FIELDS = {
    "RRQ": {"filename", "mode", "options"},
    "WRQ": {"filename", "mode", "options"},
    "DATA": {"block", "payload"},
    "ACK": {"block"},
    "ERROR": {"code", "message"},
    "OACK": {"options"},
    "KEMINIT": {"version", "suite", "nonce", "ct"},
    "KEMREPLY": {"version", "suite", "sid", "confirm"},
    "ADATA": {"block", "payload", "tag"},
    "AACK": {"block", "tag"},
}
PACKET_VALUES = {"payload", "tag", "nonce", "ct", "sid", "confirm"}

XFER_CONFIG = {"role", "direction", "pq_required", "retransmit_max",
               "blksize_max", "tsize_max", "rto_initial_ms", "rto_min_ms",
               "rto_max_ms", "dally_ms"}
BUILD = {"features", "blksize_max", "max_options", "tsize_max",
         "timeout_min_s", "timeout_max_s", "retransmit_max",
         "auth_failure_max", "session_table_max"}
FACTS = {"file_exists", "file_permitted", "resource_protected",
         "session_valid", "file_size", "space_available"}
AGREED = {"blksize", "timeout_s", "tsize_known", "tsize", "pq", "accepted",
          "session_id", "xfer_nonce"}
RECORD = {"seq", "active_slot", "pending_slot", "trials_left",
          "slot_version", "slot_epoch", "slot_valid", "rollback_floor"}
FW_HEADER = {"magic", "format", "suite", "reserved", "device_class",
             "version", "security_epoch", "payload_len", "digest"}

# Event name -> allowed fields (besides "event" and "now_ms").
ENDPOINT_EVENTS = {
    "START": {"server", "request"},
    "REQUEST": {"source", "packet", "facts"},
    "PACKET": {"source", "packet"},
    "MALFORMED": {"source", "decode_error"},
    "TIMER": {"generation"},
    "DATA_READY": {"block", "data"},
    "SOURCE_ERROR": {"error_code"},
    "SINK_ERROR": {"error_code"},
    "CANCEL": {"error_code"},
}
ENDPOINT_ACTIONS = {
    "SEND": {"dest", "packet"},
    "SET_TIMER": {"ms", "generation"},
    "CANCEL_TIMER": set(),
    "BIND_PEER": {"dest"},
    "NEGOTIATED": {"agreed"},
    "REQUEST_DATA": {"block"},
    "DELIVER": {"block", "data"},
    "DONE": {"outcome", "error_code"},
}
HS_EVENTS = {
    "START": {"server", "kem_entropy", "nonce"},
    "PACKET": {"source", "packet"},
    "MALFORMED": {"source", "decode_error"},
    "TIMER": {"generation"},
    "CANCEL": {"error_code"},
}
HS_ACTIONS = {
    "SEND": {"dest", "packet"},
    "SET_TIMER": {"ms", "generation"},
    "CANCEL_TIMER": set(),
    "ESTABLISHED": {"session_id"},
    "FAILED": {"outcome", "error_code"},
}
UPDATE_EVENTS = {
    "START": {"copy0", "copy1", "booted_slot"},
    "HEALTH_OK": set(),
    "INSTALL_BEGIN": {"image_len"},
    "CHUNK": {"offset", "data"},
    "INSTALL_END": {"outcome"},
    "VERDICT": {"verdict", "header"},
    "STORAGE_DONE": {"storage_ok"},
    "CANCEL": set(),
}
UPDATE_ACTIONS = {
    "WRITE_BCR": {"write_copy", "record"},
    "ERASE_SLOT": {"slot"},
    "WRITE_SLOT": {"slot", "offset", "data"},
    "READBACK": {"slot", "length"},
    "REBOOT": set(),
    "REPORT": {"status", "reason"},
}

TERM_FUNCS = {"be16": 1, "be32": 1, "u8": 1, "CAT": None, "LP": 1,
              "TRUNC": 2, "HEX": 1, "H": None, "KDF": None, "MAC": None,
              "PK": 1, "KEM_CT": 2, "KEM_SS": 2, "KEM_DEC": 2, "SIG": None,
              "FWHEADER": 5}
RESERVED_SYMS = {"HEADER", "PAYLOAD"}

ID_RE = re.compile(r"^PQT-TR-(F[1-6]|SYS)-[0-9]{3}$")
SC_RE = re.compile(r"^PQT-SC-[0-9]{3}\.[0-9]+$")
EP_RE = re.compile(r"^[0-9a-fA-F:.\[\]]+:[0-9]{1,5}$")


class Trace:
    def __init__(self, path):
        self.path = path
        self.errors = []
        self.used_syms = set()
        self.used_eps = set()
        self.verdict = None

    def err(self, where, msg):
        self.errors.append(f"{os.path.relpath(self.path, HERE)}: {where}: {msg}")


def is_int(v):
    """A JSON integer.  Python's bool is an int, so JSON true and false would
    pass isinstance(v, int) as 1 and 0; neither is an integer here."""
    return isinstance(v, int) and not isinstance(v, bool)


def check_json_types(t, v, where="trace"):
    """Numbers in a trace are integers, and flags are 0 and 1 (traces/README.md
    "Conventions").  So no number has a fraction or an exponent, and JSON true
    and false appear in exactly two places, each as true: a stored copy's
    "corrupt" and hs_responder's "refused".  Anywhere else a boolean would be
    read as the integer 1 or 0, which is what this rejects."""
    if isinstance(v, bool):
        leaf = where.rsplit(".", 1)[-1]
        if v is not True or leaf not in ("corrupt", "refused"):
            t.err(where, f"{str(v).lower()} is a JSON boolean; an integer or flag here is written 0 or 1")
    elif isinstance(v, float):
        t.err(where, f"{v!r} is not an integer")
    elif isinstance(v, dict):
        for k, x in v.items():
            check_json_types(t, x, f"{where}.{k}")
    elif isinstance(v, list):
        for i, x in enumerate(v):
            check_json_types(t, x, f"{where}[{i}]")


def load_criteria():
    with open(REQS, encoding="utf-8") as f:
        text = f.read()
    return set(re.findall(r"\*\*(PQT-SC-[0-9]{3}\.[0-9]+)\*\*", text))


# ---------------------------------------------------------------- terms

TOKEN_RE = re.compile(r'\s*(?:(?P<str>"(?:[^"\\]|\\.)*")|(?P<hex>0x[0-9a-fA-F]+)'
                      r'|(?P<num>[0-9]+)|(?P<id>[A-Za-z_][A-Za-z0-9_]*)'
                      r'|(?P<p>[(),]))')


def tokenize(s):
    pos, out = 0, []
    s = s.rstrip()
    while pos < len(s):
        m = TOKEN_RE.match(s, pos)
        if not m or m.end() == pos:
            raise ValueError(f"cannot read term at {s[pos:pos + 12]!r}")
        kind = m.lastgroup
        out.append((kind, m.group(kind)))
        pos = m.end()
    return out


def parse_term(s, defined):
    """Parse s; return the set of symbol names it references."""
    toks = tokenize(s)
    refs = set()
    i = 0

    def term():
        nonlocal i
        if i >= len(toks):
            raise ValueError("term ends early")
        kind, val = toks[i]
        i += 1
        if kind in ("str", "hex", "num"):
            return
        if kind != "id":
            raise ValueError(f"unexpected {val!r}")
        if i < len(toks) and toks[i] == ("p", "("):
            if val not in TERM_FUNCS:
                raise ValueError(f"unknown function {val}")
            i += 1
            n = 0
            if toks[i] != ("p", ")"):
                while True:
                    term()
                    n += 1
                    if toks[i] == ("p", ","):
                        i += 1
                        continue
                    break
            if toks[i] != ("p", ")"):
                raise ValueError(f"expected ) in {val}(...)")
            i += 1
            arity = TERM_FUNCS[val]
            if arity is not None and n != arity:
                raise ValueError(f"{val} takes {arity} arguments, got {n}")
            if val in ("KDF", "MAC", "SIG") and n < 1:
                raise ValueError(f"{val} needs a key")
            return
        refs.add(val)

    term()
    if i != len(toks):
        raise ValueError(f"trailing text after term: {toks[i][1]!r}")
    return refs


# ---------------------------------------------------------------- values

def check_value(t, where, v):
    if isinstance(v, str):
        if not v.startswith("hex:"):
            t.err(where, f"octet string must be 'hex:...', {{len}}, or {{sym}}: {v!r}")
        elif not re.fullmatch(r"(?:[0-9a-f]{2})*", v[4:]):
            t.err(where, "hex must be lowercase and an even number of digits")
        return
    if isinstance(v, dict):
        keys = set(v)
        if keys <= {"len"} and "len" in keys:
            if not is_int(v["len"]) or v["len"] < 0:
                t.err(where, "len must be a non-negative integer")
            return
        if "sym" in keys and keys <= {"sym", "len"}:
            t.used_syms.add(v["sym"])
            if "len" in v and (not is_int(v["len"]) or v["len"] < 0):
                t.err(where, "len must be a non-negative integer")
            return
    t.err(where, f"not a value: {v!r}")


def check_fields(t, where, obj, allowed, required=()):
    if not isinstance(obj, dict):
        t.err(where, "must be an object")
        return False
    for k in obj:
        if k not in allowed:
            t.err(where, f"unknown field {k!r}")
    for k in required:
        if k not in obj:
            t.err(where, f"missing field {k!r}")
    return True


def check_ep(t, where, name):
    if not isinstance(name, str):
        t.err(where, "endpoint must be a name")
        return
    t.used_eps.add(name)


def check_packet(t, where, p):
    if not check_fields(t, where, p, {"op"} | set().union(*PACKET_FIELDS.values()), ("op",)):
        return
    op = p.get("op")
    if op not in PACKET_FIELDS:
        t.err(where, f"unknown op {op!r}")
        return
    for k in p:
        if k != "op" and k not in PACKET_FIELDS[op]:
            t.err(where, f"{op} has no field {k!r}")
    if "options" in p:
        opts = p["options"]
        if not isinstance(opts, list) or not all(
                isinstance(o, list) and len(o) == 2 and isinstance(o[0], str)
                and (isinstance(o[1], str)
                     or (isinstance(o[1], dict) and set(o[1]) <= {"sym", "len"}
                         and "sym" in o[1]))
                for o in opts):
            t.err(where, "options must be a list of [name, value] pairs: a string"
                         " name, and a string or {\"sym\": ...} value")
        else:
            for o in opts:
                if isinstance(o[1], dict):
                    check_value(t, where, o[1])
    for k in ("filename", "mode", "message"):
        if k in p and not isinstance(p[k], str):
            t.err(where, f"{k} must be a string")
    for k in ("block", "code", "version", "suite"):
        if k in p and not is_int(p[k]):
            t.err(where, f"{k} must be an integer")
    for k in PACKET_VALUES:
        if k in p:
            check_value(t, f"{where}.{k}", p[k])


def check_agreed(t, where, a):
    if not check_fields(t, where, a, AGREED):
        return
    if "accepted" in a:
        if not isinstance(a["accepted"], list) or not set(a["accepted"]) <= ACCEPTED:
            t.err(where, f"accepted must be a list drawn from {sorted(ACCEPTED)}")
    for k in ("session_id", "xfer_nonce"):
        if k in a:
            check_value(t, f"{where}.{k}", a[k])


def check_record(t, where, r):
    if not check_fields(t, where, r, RECORD):
        return
    for k in ("slot_version", "slot_epoch", "slot_valid"):
        if k in r and not (isinstance(r[k], list) and len(r[k]) == 2):
            t.err(where, f"{k} must be a list of two integers")
    if "pending_slot" in r and r["pending_slot"] not in (0, 1, "NONE"):
        t.err(where, "pending_slot must be 0, 1, or \"NONE\"")


def check_copy(t, where, c):
    if isinstance(c, str):
        check_value(t, where, c)
        return
    if check_fields(t, where, c, {"record", "corrupt"}, ("record",)):
        check_record(t, f"{where}.record", c["record"])
        if "corrupt" in c and c["corrupt"] is not True:
            t.err(f"{where}.corrupt", "is true, or omitted")


def check_enum(t, where, v, allowed):
    if v not in allowed:
        t.err(where, f"{v!r} is not one of {sorted(allowed)}")


# ---------------------------------------------------------------- subjects

def check_endpoint_step(t, i, step):
    ev = step.get("in", {})
    w = f"steps[{i}].in"
    kind = ev.get("event")
    if kind not in ENDPOINT_EVENTS:
        t.err(w, f"unknown event {kind!r}")
        return
    check_fields(t, w, ev, ENDPOINT_EVENTS[kind] | {"event", "now_ms"}, ("now_ms",))
    for k in ("source", "server"):
        if k in ev:
            check_ep(t, f"{w}.{k}", ev[k])
    for k in ("packet", "request"):
        if k in ev:
            check_packet(t, f"{w}.{k}", ev[k])
    if "data" in ev:
        check_value(t, f"{w}.data", ev["data"])
    if "decode_error" in ev:
        check_enum(t, f"{w}.decode_error", ev["decode_error"], DECODE_ERRORS - {"OK"})
    if "facts" in ev:
        check_fields(t, f"{w}.facts", ev["facts"], FACTS)
    check_action_list(t, i, step, ENDPOINT_ACTIONS)


def check_action_list(t, i, step, vocab):
    out = step.get("out")
    w = f"steps[{i}].out"
    if not isinstance(out, list):
        t.err(w, "must be a list of actions")
        return
    if step.get("status", "OK") != "OK" and out:
        t.err(w, "a step whose status is not OK emits no action: []")
        return
    for j, a in enumerate(out):
        wa = f"{w}[{j}]"
        if not isinstance(a, dict) or a.get("action") not in vocab:
            t.err(wa, f"unknown action {a.get('action') if isinstance(a, dict) else a!r}")
            continue
        check_fields(t, wa, a, vocab[a["action"]] | {"action"})
        if "dest" in a:
            check_ep(t, f"{wa}.dest", a["dest"])
        if "packet" in a:
            check_packet(t, f"{wa}.packet", a["packet"])
        if "agreed" in a:
            check_agreed(t, f"{wa}.agreed", a["agreed"])
        if "data" in a:
            check_value(t, f"{wa}.data", a["data"])
        if "session_id" in a:
            check_value(t, f"{wa}.session_id", a["session_id"])
        if "outcome" in a:
            check_enum(t, f"{wa}.outcome", a["outcome"], OUTCOMES)
        if "record" in a:
            check_record(t, f"{wa}.record", a["record"])
        if "status" in a:
            check_enum(t, f"{wa}.status", a["status"], UPDATE_STATUSES)
        if "reason" in a:
            check_enum(t, f"{wa}.reason", a["reason"], ACCEPT_VERDICTS)


def check_object_out(t, i, step, allowed):
    out = step.get("out")
    w = f"steps[{i}].out"
    if not check_fields(t, w, out, allowed):
        return {}
    return out


def out_shapes(subject, op, out):
    """The exact field sets an object output may have when the call returns
    OK (traces/README.md, "Subjects"), narrowed by the fields that decide
    which alternative applies when the output names them."""
    def by(field, table, default):
        return [table.get(out[field], default)] if field in out else list(
            {frozenset(x) for x in list(table.values()) + [default]})
    if subject == "decode":
        return by("error", {"OK": {"error", "packet"}}, {"error"})
    if subject == "encode":
        return [{"datagram"}]
    if subject == "request_decide":
        return by("verdict", {"PROCEED": {"verdict", "send_oack", "agreed"},
                              "REFUSE": {"verdict", "error_code"}}, {"verdict"})
    if subject == "oack_check":
        return by("verdict", {"ACCEPT": {"verdict", "agreed"}}, {"verdict"})
    if subject in ("hs_initiator", "hs_responder") and op == "keys":
        return [{"data_key", "ack_key"}]
    if subject == "hs_responder":
        return {"handle": [{"dest", "packet"}, {"refused"}], "lookup": [{"live"}],
                "expire": [{"wiped"}]}.get(op, [])
    if subject == "integrity":
        if op == "wrap":
            return [{"packet"}]
        if op == "unwrap":
            return by("verdict", {"PASS": {"verdict", "packet"}}, {"verdict"})
        return [{"verdict"}]
    if subject == "acceptance":
        return by("header_valid", {1: {"verdict", "header_valid", "header"}},
                  {"verdict", "header_valid"})
    if subject == "bcr":
        return {"encode": [{"octets"}], "decode": [{"valid", "record"}]}.get(op, [])
    if subject == "boot_select":
        return by("write_first", {1: {"boot_slot", "write_first", "write_copy", "record"}},
                  {"boot_slot", "write_first"})
    return []


def check_out_shape(t, subject, i, step):
    """An accept trace names every field of one alternative; a reject trace
    may name fewer, never none, since it forbids every output that matches
    the fields it names.  A step whose call fails names none."""
    out, w = step.get("out"), f"steps[{i}].out"
    if not isinstance(out, dict):
        return
    if step.get("status", "OK") != "OK":
        if out:
            t.err(w, "a step whose status is not OK has an empty output")
        return
    ev = step.get("in") if isinstance(step.get("in"), dict) else {}
    shapes = [set(x) for x in out_shapes(subject, ev.get("op"), out)]
    if not shapes:
        return
    names = set(out)
    if t.verdict == "reject":
        if not names or not any(names <= x for x in shapes):
            t.err(w, "a reject trace's output names some fields of one of: "
                  + "; ".join("{" + ", ".join(sorted(x)) + "}" for x in shapes))
    elif names not in shapes:
        t.err(w, "names exactly the fields of one of: "
              + "; ".join("{" + ", ".join(sorted(x)) + "}" for x in shapes))


def check_step(t, subject, i, step):
    w = f"steps[{i}]"
    if not check_fields(t, w, step, {"in", "out", "status", "note"}, ("in", "out")):
        return
    if "status" in step:
        check_enum(t, f"{w}.status", step["status"], STATUSES)
    ev = step["in"]
    if not isinstance(ev, dict):
        t.err(f"{w}.in", "must be an object")
        return

    if subject in ("endpoint", "pq_endpoint"):
        check_endpoint_step(t, i, step)
    elif subject == "decode":
        check_fields(t, f"{w}.in", ev, {"datagram", "limits"}, ("datagram", "limits"))
        if "datagram" in ev:
            check_value(t, f"{w}.in.datagram", ev["datagram"])
        check_fields(t, f"{w}.in.limits", ev.get("limits", {}),
                     {"max_payload", "max_options", "pq_enabled"})
        out = check_object_out(t, i, step, {"error", "packet"})
        if "error" in out:
            check_enum(t, f"{w}.out.error", out["error"], DECODE_ERRORS)
        if "packet" in out:
            check_packet(t, f"{w}.out.packet", out["packet"])
    elif subject == "encode":
        check_fields(t, f"{w}.in", ev, {"packet"}, ("packet",))
        if "packet" in ev:
            check_packet(t, f"{w}.in.packet", ev["packet"])
        out = check_object_out(t, i, step, {"datagram"})
        if "datagram" in out:
            check_value(t, f"{w}.out.datagram", out["datagram"])
    elif subject == "request_decide":
        check_fields(t, f"{w}.in", ev, {"packet", "facts"}, ("packet", "facts"))
        if "packet" in ev:
            check_packet(t, f"{w}.in.packet", ev["packet"])
        check_fields(t, f"{w}.in.facts", ev.get("facts", {}), FACTS)
        out = check_object_out(t, i, step, {"verdict", "error_code", "send_oack", "agreed"})
        if "verdict" in out:
            check_enum(t, f"{w}.out.verdict", out["verdict"], {"PROCEED", "REFUSE"})
        if "agreed" in out:
            check_agreed(t, f"{w}.out.agreed", out["agreed"])
    elif subject == "oack_check":
        check_fields(t, f"{w}.in", ev, {"request", "oack"}, ("request", "oack"))
        for k in ("request", "oack"):
            if k in ev:
                check_packet(t, f"{w}.in.{k}", ev[k])
        out = check_object_out(t, i, step, {"verdict", "agreed"})
        if "verdict" in out:
            check_enum(t, f"{w}.out.verdict", out["verdict"], {"ACCEPT", "REJECT"})
        if "agreed" in out:
            check_agreed(t, f"{w}.out.agreed", out["agreed"])
    elif subject == "hs_initiator":
        if ev.get("op") == "keys":
            check_fields(t, f"{w}.in", ev, {"op", "request", "agreed"}, ("request", "agreed"))
            check_packet(t, f"{w}.in.request", ev.get("request", {}))
            check_agreed(t, f"{w}.in.agreed", ev.get("agreed", {}))
            out = check_object_out(t, i, step, {"data_key", "ack_key"})
            for k in out:
                check_value(t, f"{w}.out.{k}", out[k])
        else:
            kind = ev.get("event")
            if kind not in HS_EVENTS:
                t.err(f"{w}.in", f"unknown event {kind!r}")
                return
            check_fields(t, f"{w}.in", ev, HS_EVENTS[kind] | {"event", "now_ms"}, ("now_ms",))
            for k in ("source", "server"):
                if k in ev:
                    check_ep(t, f"{w}.in.{k}", ev[k])
            for k in ("kem_entropy", "nonce"):
                if k in ev:
                    check_value(t, f"{w}.in.{k}", ev[k])
            if "packet" in ev:
                check_packet(t, f"{w}.in.packet", ev["packet"])
            check_action_list(t, i, step, HS_ACTIONS)
    elif subject == "hs_responder":
        op = ev.get("op")
        if op == "handle":
            check_fields(t, f"{w}.in", ev, {"op", "now_ms", "source", "packet"},
                         ("now_ms", "source", "packet"))
            check_ep(t, f"{w}.in.source", ev.get("source"))
            check_packet(t, f"{w}.in.packet", ev.get("packet", {}))
            out = check_object_out(t, i, step, {"dest", "packet", "refused"})
            if "refused" in out and (out["refused"] is not True or len(out) != 1):
                t.err(f"{w}.out", "a refusal is exactly {\"refused\": true}")
            if "dest" in out:
                check_ep(t, f"{w}.out.dest", out["dest"])
            if "packet" in out:
                check_packet(t, f"{w}.out.packet", out["packet"])
        elif op == "lookup":
            check_fields(t, f"{w}.in", ev, {"op", "now_ms", "sid"}, ("now_ms", "sid"))
            check_value(t, f"{w}.in.sid", ev.get("sid"))
            check_object_out(t, i, step, {"live"})
        elif op == "expire":
            check_fields(t, f"{w}.in", ev, {"op", "now_ms"}, ("now_ms",))
            out = check_object_out(t, i, step, {"wiped"})
            if "wiped" in out and not (is_int(out["wiped"]) and 0 <= out["wiped"] <= 0xFFFF):
                t.err(f"{w}.out.wiped", "must be an integer from 0 to 65535 (a uint16_t)")
        elif op == "keys":
            check_fields(t, f"{w}.in", ev, {"op", "now_ms", "sid", "request", "agreed"},
                         ("now_ms", "sid", "request", "agreed"))
            check_value(t, f"{w}.in.sid", ev.get("sid"))
            check_packet(t, f"{w}.in.request", ev.get("request", {}))
            check_agreed(t, f"{w}.in.agreed", ev.get("agreed", {}))
            out = check_object_out(t, i, step, {"data_key", "ack_key"})
            for k in out:
                check_value(t, f"{w}.out.{k}", out[k])
        else:
            t.err(f"{w}.in", f"unknown op {op!r}")
    elif subject == "integrity":
        op = ev.get("op")
        if op in ("wrap", "unwrap"):
            check_fields(t, f"{w}.in", ev, {"op", "packet"}, ("packet",))
            check_packet(t, f"{w}.in.packet", ev.get("packet", {}))
        elif op == "malformed":
            check_fields(t, f"{w}.in", ev, {"op"})
        else:
            t.err(f"{w}.in", f"unknown op {op!r}")
        out = check_object_out(t, i, step, {"verdict", "packet"})
        if "verdict" in out:
            check_enum(t, f"{w}.out.verdict", out["verdict"], {"PASS", "DROP", "ABORT"})
        if "packet" in out:
            check_packet(t, f"{w}.out.packet", out["packet"])
    elif subject == "acceptance":
        check_fields(t, f"{w}.in", ev, {"image", "split", "transfer_completed"},
                     ("image", "split", "transfer_completed"))
        img = ev.get("image", {})
        if check_fields(t, f"{w}.in.image", img,
                        {"header", "payload", "signature", "extra", "truncate"},
                        ("header", "payload", "signature")):
            check_fields(t, f"{w}.in.image.header", img.get("header", {}), FW_HEADER)
            if "digest" in img.get("header", {}):
                check_value(t, f"{w}.in.image.header.digest", img["header"]["digest"])
            for k in ("payload", "signature", "extra"):
                if k in img:
                    check_value(t, f"{w}.in.image.{k}", img[k])
        sp = ev.get("split")
        if not (sp in ("whole", "octets") or
                (isinstance(sp, list) and all(is_int(x) and x >= 0 for x in sp))):
            t.err(f"{w}.in.split", "must be \"whole\", \"octets\", or a list of lengths")
        out = check_object_out(t, i, step, {"verdict", "header_valid", "header"})
        if "verdict" in out:
            check_enum(t, f"{w}.out.verdict", out["verdict"], ACCEPT_VERDICTS)
        if "header" in out:
            check_fields(t, f"{w}.out.header", out["header"], FW_HEADER)
    elif subject == "bcr":
        op = ev.get("op")
        if op == "encode":
            check_fields(t, f"{w}.in", ev, {"op", "record"}, ("record",))
            check_record(t, f"{w}.in.record", ev.get("record", {}))
            out = check_object_out(t, i, step, {"octets"})
            if "octets" in out:
                check_value(t, f"{w}.out.octets", out["octets"])
        elif op == "decode":
            check_fields(t, f"{w}.in", ev, {"op", "octets"}, ("octets",))
            check_value(t, f"{w}.in.octets", ev.get("octets"))
            out = check_object_out(t, i, step, {"valid", "record"})
            if "record" in out:
                check_record(t, f"{w}.out.record", out["record"])
        else:
            t.err(f"{w}.in", f"unknown op {op!r}")
    elif subject == "boot_select":
        check_fields(t, f"{w}.in", ev, {"copy0", "copy1"}, ("copy0", "copy1"))
        for k in ("copy0", "copy1"):
            if k in ev:
                check_copy(t, f"{w}.in.{k}", ev[k])
        out = check_object_out(t, i, step, {"boot_slot", "write_first", "write_copy", "record"})
        if "boot_slot" in out and out["boot_slot"] not in (0, 1, "NONE"):
            t.err(f"{w}.out.boot_slot", "must be 0, 1, or \"NONE\"")
        if "record" in out:
            check_record(t, f"{w}.out.record", out["record"])
    if subject not in ("endpoint", "pq_endpoint", "update_agent") and not (
            subject == "hs_initiator" and ev.get("op") != "keys"):
        check_out_shape(t, subject, i, step)
    if subject == "update_agent":
        kind = ev.get("event")
        if kind not in UPDATE_EVENTS:
            t.err(f"{w}.in", f"unknown event {kind!r}")
            return
        check_fields(t, f"{w}.in", ev, UPDATE_EVENTS[kind] | {"event"})
        for k in ("copy0", "copy1"):
            if k in ev:
                check_copy(t, f"{w}.in.{k}", ev[k])
        if "data" in ev:
            check_value(t, f"{w}.in.data", ev["data"])
        if "outcome" in ev:
            check_enum(t, f"{w}.in.outcome", ev["outcome"], OUTCOMES)
        if "verdict" in ev:
            check_enum(t, f"{w}.in.verdict", ev["verdict"], ACCEPT_VERDICTS)
        check_action_list(t, i, step, UPDATE_ACTIONS)


def check_setup(t, subject, setup):
    w = "setup"
    if setup is None:
        return
    if not isinstance(setup, dict):
        t.err(w, "must be an object")
        return
    if subject in ("endpoint", "pq_endpoint"):
        if subject == "endpoint":
            check_fields(t, w, setup, {"config", "build"}, ("config",))
        else:
            check_fields(t, w, setup, {"config", "build", "keys", "auth_failure_max"},
                         ("config", "keys", "auth_failure_max"))
            check_fields(t, f"{w}.keys", setup.get("keys", {}), {"data_key", "ack_key"},
                         ("data_key", "ack_key"))
            if not (is_int(setup.get("auth_failure_max")) and 1 <= setup["auth_failure_max"] <= 0xFF):
                t.err(f"{w}.auth_failure_max", "must be an integer from 1 to 255")
        check_fields(t, f"{w}.config", setup.get("config", {}), XFER_CONFIG)
        cfg = setup.get("config", {})
        if cfg.get("role") not in ("INITIATOR", "RESPONDER"):
            t.err(f"{w}.config.role", "must be INITIATOR or RESPONDER")
        if cfg.get("direction") not in ("READ", "WRITE"):
            t.err(f"{w}.config.direction", "must be READ or WRITE")
        # The part's own build (traces/README.md, "Builds"): for a responder
        # also the request decision's argument, for an initiator what
        # D-F1-6's build conditions are judged against: its features, and its
        # max_options, which an omitted field would make 0.
        if "build" not in setup:
            t.err(w, "missing field 'build': the endpoint's own build")
        elif cfg.get("role") == "INITIATOR":
            mo = setup["build"].get("max_options") if isinstance(setup["build"], dict) else None
            if not (is_int(mo) and 1 <= mo <= 16):
                t.err(f"{w}.build.max_options", "an initiator's build must state max_options, "
                      "from 1 to 16 (PQT-PAR-05; 06-design.md D-F1-6)")
    if "build" in setup:
        b = setup["build"]
        check_fields(t, f"{w}.build", b, BUILD)
        feats = b.get("features", []) if isinstance(b, dict) else []
        if not set(feats) <= FEATURES:
            t.err(f"{w}.build.features", f"must be drawn from {sorted(FEATURES)}")
        # 04-product-line.md constraints 2, 3, and 6.
        for f in ("PQ_REQUIRED", "UPDATE_AGENT", "REFUSE_WHEN_FULL"):
            if f in feats and "PQ" not in feats:
                t.err(f"{w}.build.features", f"{f} requires PQ (04-product-line.md)")
        # A subject whose parts a build has only with a feature.
        for f in SUBJECT_FEATURES.get(subject, ()):
            if f not in feats:
                t.err(f"{w}.build.features", f"the {subject} subject exists only in a build "
                      f"with {f} (04-product-line.md, 05-architecture.md)")
    if subject == "request_decide":
        check_fields(t, w, setup, {"build"}, ("build",))
    if subject == "oack_check":
        check_fields(t, w, setup, {"config"}, ("config",))
        check_fields(t, f"{w}.config", setup.get("config", {}), XFER_CONFIG)
    if subject == "hs_initiator":
        check_fields(t, w, setup, {"config", "anchors"}, ("config", "anchors"))
        check_fields(t, f"{w}.config", setup.get("config", {}),
                     {"retransmit_max", "auth_failure_max", "rto_initial_ms", "rto_max_ms"})
    if subject == "hs_responder":
        check_fields(t, w, setup, {"build", "config", "server_sk", "server_pk"},
                     ("build", "config", "server_sk", "server_pk"))
        feats = setup.get("build", {}).get("features", []) if isinstance(
            setup.get("build"), dict) else []
        rwf = setup.get("config", {}).get("refuse_when_full", 0) if isinstance(
            setup.get("config"), dict) else 0
        if rwf != int("REFUSE_WHEN_FULL" in feats):
            t.err(f"{w}.config.refuse_when_full",
                  "must be 1 exactly when build.features has REFUSE_WHEN_FULL, since "
                  "pqt_hs_resp_init refuses any other (PQT-REQ-235)")
        check_fields(t, f"{w}.config", setup.get("config", {}),
                     {"table_max", "session_lifetime_ms", "refuse_when_full"})
        # pqt_hs_resp_init's domain (06-design.md D-F3-4): no table of zero
        # slots, and a lifetime under 2^31 so that age is unambiguous.
        cfg = setup.get("config", {})
        if isinstance(cfg, dict):
            for k, lo, hi in (("table_max", 1, 0xFFFF), ("session_lifetime_ms", 1, 2**31 - 1),
                              ("refuse_when_full", 0, 1)):
                v = cfg.get(k)
                if v is not None and not (is_int(v) and lo <= v <= hi):
                    t.err(f"{w}.config.{k}", f"must be an integer from {lo} to {hi}")
    if subject == "integrity":
        check_fields(t, w, setup, {"keys", "auth_failure_max"}, ("keys", "auth_failure_max"))
        if not (is_int(setup.get("auth_failure_max")) and 0 <= setup["auth_failure_max"] <= 0xFF):
            t.err(f"{w}.auth_failure_max", "must be an integer from 0 to 255 (a uint8_t)")
        check_fields(t, f"{w}.keys", setup.get("keys", {}), {"data_key", "ack_key"},
                     ("data_key", "ack_key"))
    if subject == "acceptance":
        check_fields(t, w, setup, {"anchors", "device"}, ("anchors", "device"))
        check_fields(t, f"{w}.device", setup.get("device", {}),
                     {"device_class", "active_version", "rollback_floor", "image_max"})
    if subject == "update_agent":
        check_fields(t, w, setup, {"config"}, ("config",))
        check_fields(t, f"{w}.config", setup.get("config", {}), {"slot_capacity", "trial_boots"})
    if subject in ("hs_initiator", "acceptance") and "anchors" in setup:
        a = setup["anchors"]
        check_fields(t, f"{w}.anchors", a, {"server_kem_pk", "vendor_sig_vk"},
                     ("server_kem_pk",) if subject == "hs_initiator" else ("vendor_sig_vk",))
        for k in a:
            check_value(t, f"{w}.anchors.{k}", a[k])
    for k in ("server_sk", "server_pk"):
        if k in setup:
            check_value(t, f"{w}.{k}", setup[k])
    if "keys" in setup and isinstance(setup["keys"], dict):
        for k, v in setup["keys"].items():
            check_value(t, f"{w}.keys.{k}", v)


def validate(path, criteria, seen_ids):
    t = Trace(path)
    try:
        with open(path, encoding="utf-8") as f:
            d = json.load(f)
    except (OSError, json.JSONDecodeError) as e:
        t.err("file", f"does not parse: {e}")
        return t, None
    check_json_types(t, d)
    top = {"format", "id", "title", "part", "subject", "verdict", "witnesses",
           "description", "endpoints", "symbols", "setup", "steps"}
    check_fields(t, "trace", d, top,
                 ("format", "id", "title", "part", "subject", "verdict",
                  "witnesses", "description", "steps"))
    if d.get("format") != "pqt-trace/1":
        t.err("format", "must be pqt-trace/1")
    tid = d.get("id", "")
    if not ID_RE.match(tid):
        t.err("id", f"{tid!r} is not PQT-TR-<part>-<nnn>")
    elif os.path.basename(path) != tid.lower() + ".json":
        t.err("id", f"file name must be {tid.lower()}.json")
    if tid in seen_ids:
        t.err("id", f"{tid} also in {seen_ids[tid]}")
    seen_ids[tid] = os.path.relpath(path, HERE)
    part, subject = d.get("part"), d.get("subject")
    if part not in PARTS:
        t.err("part", f"{part!r} is not a part")
    if subject not in SUBJECTS:
        t.err("subject", f"{subject!r} is not a subject")
    elif part != "SYS" and SUBJECTS[subject] != part:
        t.err("subject", f"{subject} belongs to {SUBJECTS[subject]}, not {part}")
    if ID_RE.match(tid) and part in PARTS and tid.split("-")[2] != part:
        t.err("id", f"id names part {tid.split('-')[2]} but part is {part}")
    if d.get("verdict") not in ("accept", "reject"):
        t.err("verdict", "must be accept or reject")
    wit = d.get("witnesses", [])
    if not isinstance(wit, list) or not wit:
        t.err("witnesses", "must list at least one criterion")
    else:
        for c in wit:
            if not isinstance(c, str) or not SC_RE.match(c):
                t.err("witnesses", f"{c!r} is not a criterion id")
            elif c not in criteria:
                t.err("witnesses", f"{c} is not defined in icd/03-requirements.md")
    for k in ("title", "description"):
        if not isinstance(d.get(k), str) or not d.get(k, "").strip():
            t.err(k, "must be non-empty text")
    eps = d.get("endpoints", {})
    if not isinstance(eps, dict):
        t.err("endpoints", "must be an object")
        eps = {}
    for name, addr in eps.items():
        if not isinstance(addr, str) or not EP_RE.match(addr):
            t.err(f"endpoints.{name}", f"{addr!r} is not address:port")

    syms = d.get("symbols", {})
    if not isinstance(syms, dict):
        t.err("symbols", "must be an object")
        syms = {}
    term_refs = set()
    for name, defn in syms.items():
        w = f"symbols.{name}"
        if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", name) or name in RESERVED_SYMS \
                or name in TERM_FUNCS:
            t.err(w, "not a usable symbol name")
        if not isinstance(defn, dict):
            t.err(w, "must be an object")
        elif "fresh" in defn:
            check_fields(t, w, defn, {"fresh", "len"}, ("fresh", "len"))
        elif "term" in defn:
            check_fields(t, w, defn, {"term", "len"}, ("term",))
            try:
                term_refs |= parse_term(defn["term"], syms)
            except (ValueError, IndexError) as e:
                t.err(w, f"term does not parse: {e}")
        else:
            t.err(w, "must be {fresh, len} or {term}")

    t.verdict = d.get("verdict")
    check_setup(t, subject, d.get("setup"))
    steps = d.get("steps")
    if not isinstance(steps, list) or not steps:
        t.err("steps", "must be a non-empty list")
        steps = []
    last_now = -1
    for i, step in enumerate(steps):
        if not isinstance(step, dict):
            t.err(f"steps[{i}]", "must be an object")
            continue
        check_step(t, subject, i, step)
        now = step.get("in", {}).get("now_ms") if isinstance(step.get("in"), dict) else None
        if is_int(now):
            if not 0 <= now < 1 << 32:
                t.err(f"steps[{i}].in.now_ms", f"{now} is not a 32-bit value")
            elif last_now >= 0 and (now - last_now) % (1 << 32) >= 1 << 31:
                t.err(f"steps[{i}].in.now_ms", f"decreases ({last_now} then {now}), modulo 2^32")
            last_now = now

    allowed_refs = set(syms) | (RESERVED_SYMS if subject == "acceptance" else set())
    for s in sorted((t.used_syms | term_refs) - allowed_refs):
        t.err("symbols", f"{s!r} is used but not defined")
    for e in sorted(t.used_eps - set(eps)):
        t.err("endpoints", f"{e!r} is used but not defined")

    def prose(where, s):
        if isinstance(s, str) and "\u2014" in s:
            t.err(where, "contains an em-dash")
    prose("title", d.get("title"))
    prose("description", d.get("description"))
    for i, step in enumerate(steps):
        if isinstance(step, dict):
            prose(f"steps[{i}].note", step.get("note"))
    return t, d


def build_key(d):
    """The part whose own build a trace depends on, and that build's feature
    word, or None (traces/README.md, "Builds")."""
    setup = d.get("setup") or {}
    feats = tuple(f for f in sorted(FEATURES, key=FEATURE_ORDER.index)
                  if f in ((setup.get("build") or {}).get("features") or []))
    if d.get("subject") in ("endpoint", "pq_endpoint") and \
            (setup.get("config") or {}).get("role") == "INITIATOR":
        mo = (setup.get("build") or {}).get("max_options")
        return "F1 as initiator (endpoint, pq_endpoint)", feats + (f"max_options {mo}",)
    if d.get("subject") == "hs_responder":
        return "F3's responder (hs_responder)", feats
    return None


def print_builds(traces):
    matrix = {}
    for d in traces:
        k = build_key(d)
        if k:
            matrix.setdefault(k[0], {}).setdefault(k[1], []).append(d.get("id", "?"))
    print("Builds the corpus needs.  Run each trace against a build of its part whose")
    print("features word, and for an initiator whose max_options, are exactly the ones")
    print("listed; every other trace runs against any build of its part.")
    for part in sorted(matrix):
        print(f"  {part}: {len(matrix[part])} builds")
        for feats, ids in sorted(matrix[part].items(), key=lambda kv: -len(kv[1])):
            ids = sorted(ids)
            n = f"{len(ids)} trace" + ("" if len(ids) == 1 else "s")
            words = [f for f in feats if not f.startswith("max_options")]
            label = "; ".join([" ".join(words) or "(none)"] +
                              [f for f in feats if f.startswith("max_options")])
            print(f"    {label}: {n}: {', '.join(ids)}")


def main(argv):
    coverage = "--coverage" in argv
    as_json = "--json" in argv
    builds = "--builds" in argv
    args = [a for a in argv if a not in ("--coverage", "--json", "--builds")] or [CORPUS]
    files = []
    for a in args:
        if os.path.isdir(a):
            files += sorted(os.path.join(a, f) for f in os.listdir(a) if f.endswith(".json"))
        else:
            files.append(a)
    criteria = load_criteria()
    seen, errors, witnessed, traces = {}, [], {}, []
    for p in files:
        t, d = validate(p, criteria, seen)
        errors += t.errors
        if d:
            traces.append(d)
            for c in d.get("witnesses", []) or []:
                witnessed.setdefault(c, []).append(d.get("id"))
    n_acc = sum(1 for d in traces if d.get("verdict") == "accept")
    if as_json:
        parts = {}
        for d in traces:
            m = re.match(r"PQT-TR-(F[1-6])-", str(d.get("id", "")))
            if m:
                parts[m.group(1)] = parts.get(m.group(1), 0) + 1
        print(json.dumps({
            "traces": len(files), "accept": n_acc, "reject": len(traces) - n_acc,
            "problems": len(errors), "traces_by_part": dict(sorted(parts.items())),
            "criteria": len(criteria), "criteria_witnessed": len(witnessed),
            "criteria_unwitnessed": sorted((c for c in criteria if c not in witnessed),
                                           key=lambda s: (int(s[7:10]), int(s.split(".")[1]))),
        }))
        return 1 if errors else 0
    for e in errors:
        print(e)
    print(f"validate-traces: {len(files)} traces ({n_acc} accept, {len(traces) - n_acc} reject), "
          f"{len(errors)} problem{'' if len(errors) == 1 else 's'}; "
          f"{len(witnessed)} of {len(criteria)} criteria witnessed")
    if builds:
        print_builds(traces)
    if coverage:
        for c in sorted(criteria, key=lambda s: (int(s[7:10]), int(s.split(".")[1]))):
            print(f"  {c:16s} {', '.join(witnessed.get(c, [])) or '-'}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
