#!/usr/bin/env python3
# Copyright (C) 2026 Sigil Logic
# SPDX-License-Identifier: CC-BY-NC-SA-4.0
# Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
# 4.0 International License; see LICENSE in this exercise's top directory.
"""render-icd.py - Render the whole Digital ICD as one HTML and one PDF document.

The ICD is nine Markdown files and eight C headers.  This script assembles
them, in reading order, into one Markdown document:

  the overview (icd/README.md), layers 1 to 7 (icd/01-*.md .. icd/07-*.md),
  Appendix A, the assumptions (ASSUMPTIONS.md), and
  Appendix B, the C headers (icd/c-api/include/pqtftp/*.h), verbatim;

then renders it with pandoc, to HTML (one self-contained file) and to PDF
(through XeLaTeX), with --fail-if-warnings, so that a missing glyph or an
unresolvable reference fails the build.  In assembling, it drops each file's
header block and editor block, gives each chapter a fixed anchor, and turns
links between the files into links within the document; a link to a file
outside the ICD (the traces, the license) becomes the file's path, as text.

Every rendering carries the SHA-256 of its sources (the inputs above and the
files in tools/render/): the HTML in its abstract, the PDF in its Subject.
The sidecar icd/rendered/pqtftp-icd.sha256 records it with the digests of the
two renderings, and the toolchain that made them.  `check`, which needs no
pandoc, recomputes the sources' digest and reads it back out of each
rendering: from the HTML's abstract, which it parses, and from the Info
dictionary the PDF's trailer names.  A rendering made from other sources then
fails even beside a sidecar that claims otherwise.  `check` also refuses HTML
that holds anything pandoc's does not (HTML_TAGS and the rest, below): an
element, an attribute, a comment, a link that is not internal or http(s), or
a style sheet outside the grammar of pandoc's (CSS_PROPS and the rest), which
admits nothing that could fetch or show text the comparison of visible text
does not see.

`verify`, which `make ci` runs, renders afresh and requires the committed
renderings to be that rendering.  On the toolchain PINNED names below, it
requires them byte for byte: that is what shows a committed rendering holds
nothing but what its sources say.  On any other toolchain, fonts and layout
differ, so it can compare only their text, which shows an honest rendering is
current but cannot rule out content its text does not show.  Which comparison
runs is decided by the toolchain found here against PINNED, never by anything
the committed files record, and `verify --strict`, which the snapshot runs,
refuses to compare text at all.  PINNED is in this file, one of the sources,
so changing it changes the digest every rendering carries.  Both renderings
carry the ICD's Date in place of the time of rendering, so the same sources
and toolchain give the same bytes.  `make icd` brings stale renderings up to
date.

Usage (from the exercise's top directory):
  tools/render/render-icd.py render [--out DIR]          render; default icd/rendered
  tools/render/render-icd.py check                       the committed renderings are current
  tools/render/render-icd.py verify [--strict] --out DIR render into DIR, and compare
  tools/render/render-icd.py digest                      print the sources' digest
"""
import calendar
import hashlib
import html.parser
import os
import posixpath
import re
import subprocess
import sys
import tempfile
import time
import zlib

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
RENDER = "tools/render"
RENDERED = "icd/rendered"
STEM = "pqtftp-icd"

# Reading order: (source, anchor, title to use, or None to keep the file's own).
CHAPTERS = [
    ("icd/README.md", "icd-overview", None),
    ("icd/01-conops.md", "layer-1", None),
    ("icd/02-domain.md", "layer-2", None),
    ("icd/03-requirements.md", "layer-3", None),
    ("icd/04-product-line.md", "layer-4", None),
    ("icd/05-architecture.md", "layer-5", None),
    ("icd/06-design.md", "layer-6", None),
    ("icd/07-c-api.md", "layer-7", None),
    ("ASSUMPTIONS.md", "assumptions", "Appendix A: Assumptions"),
]
HEADER_DIR = "icd/c-api/include/pqtftp"
# The umbrella header last: it only includes the others.
HEADERS = ["pqt_common.h", "pqt_crypto.h", "pqt_codec.h", "pqt_transfer.h",
           "pqt_handshake.h", "pqt_integrity.h", "pqt_acceptance.h",
           "pqt_update.h", "pqtftp.h"]
HEADERS_ANCHOR = "appendix-c-headers"

# The toolchain the committed renderings are made with, as toolchain() reports
# it.  On it, `verify` requires byte equality.
PINNED = "pandoc 3.9.0.2; XeTeX 3.141592653-2.6-0.999997 (TeX Live 2025/Homebrew)"


def die(msg):
    print(f"render-icd: {msg}", file=sys.stderr)
    sys.exit(1)


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def header_anchor(name):
    return "hdr-" + name.replace(".", "-")


def sources():
    """Every file the renderings depend on, in a fixed order."""
    found = sorted(os.listdir(os.path.join(ROOT, HEADER_DIR)))
    if found != sorted(HEADERS):
        die(f"{HEADER_DIR} holds {found}, but the appendix lists {sorted(HEADERS)}")
    tools = sorted(f for f in os.listdir(os.path.join(ROOT, RENDER))
                   if not f.startswith(".") and f != "__pycache__")
    return ([c[0] for c in CHAPTERS] + [f"{HEADER_DIR}/{h}" for h in HEADERS]
            + [f"{RENDER}/{t}" for t in tools])


def digest():
    h = hashlib.sha256()
    for rel in sources():
        data = open(os.path.join(ROOT, rel), "rb").read()
        h.update(rel.encode() + b"\0" + str(len(data)).encode() + b"\0" + data)
    return h.hexdigest()


def field(text, name):
    m = re.search(rf"^\*\*{name}\*\*:\s*(.+?)\s*$", text, re.M)
    return m.group(1) if m else None


LINK = re.compile(r"\[((?:[^\[\]]|\[[^\]]*\])*)\]\(([^)\s]+)\)")


def rewrite_links(text, src):
    chapter_anchor = {c[0]: c[1] for c in CHAPTERS}
    here = posixpath.dirname(src)

    def target_of(path):
        if path in chapter_anchor:
            return chapter_anchor[path]
        if path.startswith(HEADER_DIR + "/") and path.endswith(".h"):
            return header_anchor(posixpath.basename(path))
        if path in ("icd/c-api", HEADER_DIR, "icd/c-api/include"):
            return HEADERS_ANCHOR
        return None

    def sub(m):
        label, url = m.group(1), m.group(2)
        if re.match(r"^[a-z]+:", url):           # an absolute URL: keep it
            return m.group(0)
        path, _, frag = url.partition("#")
        if not path:                              # a fragment in this file
            return m.group(0)
        rel = posixpath.normpath(posixpath.join(here, path)).rstrip("/")
        anchor = target_of(rel)
        if anchor:
            return f"[{label}](#{frag or anchor})"
        # Outside the ICD: keep the words, and give a path label from the top.
        code = re.fullmatch(r"`([^`]+)`", label)
        if code:
            shown = rel + ("/" if path.endswith("/") else "")
            return f"`{shown}`"
        return label
    return LINK.sub(sub, text)


def chapter(src, anchor, title):
    lines = read(src).split("\n")
    if not lines[0].startswith("# "):
        die(f"{src}: the first line is not a title")
    heading = title or lines[0][2:].strip()
    try:
        rule = lines.index("---")
    except ValueError:
        die(f"{src}: no header block ends with ---")
    body = "\n".join(lines[rule + 1:])
    body = re.sub(r"\n<!--\nLocal Variables:.*?-->\s*$", "\n", body, flags=re.S)
    if "Local Variables:" in body:
        die(f"{src}: the editor block is not at the end of the file")
    return f"# {heading} {{#{anchor}}}\n{rewrite_links(body, src).rstrip()}\n"


def headers_appendix():
    out = [f"# Appendix B: The C headers {{#{HEADERS_ANCHOR}}}", "",
           "The headers of the C API, verbatim, as `#include <pqtftp/...>` finds them.  "
           "Layer 7 states the rules they follow.", ""]
    for h in HEADERS:
        out += [f"## `{h}` {{#{header_anchor(h)}}}", "", "```c", read(f"{HEADER_DIR}/{h}").rstrip("\n"), "```", ""]
    return "\n".join(out)


def assemble(dig):
    overview = read("icd/README.md")
    version, date = field(overview, "Version"), field(overview, "Date")
    if not version or not date:
        die("icd/README.md has no Version or Date in its header block")
    meta = "\n".join([
        "---",
        'title: "NDIST 2026 PQ-TFTP: the Digital ICD"',
        'subtitle: "Interface control document for a post-quantum-authenticated TFTP firmware updater"',
        'author: "Sigil Logic"',
        f'date: "Version {version}, {date}"',
        f'subject: "{SUBJECT.format(dig)}"',
        'abstract-title: "About this document"',
        "abstract: |",
        "  Copyright (C) 2026 Sigil Logic.  Licensed under the Creative Commons",
        "  Attribution-NonCommercial-ShareAlike 4.0 International License",
        "  (SPDX `CC-BY-NC-SA-4.0`); the license is the file `LICENSE` in the",
        "  exercise's top directory.",
        "",
        "  This document is the whole Digital ICD of the NDIST 2026 PQ-TFTP exercise in",
        "  one place: its overview, its seven layers, the assumptions they rest on, and",
        "  the C headers.  The Markdown files and headers it is rendered from are the",
        "  source; where this rendering and they differ, they are right.  The trace",
        "  corpus, the pinned standards, the tools, and the day-one model are not part",
        "  of it.",
        "",
        "  Rendered by `make icd`, from sources whose SHA-256 is",
        "",
        f"  `{dig}`",
        "---",
        "",
    ])
    parts = [chapter(*c) for c in CHAPTERS] + [headers_appendix()]
    return meta + "\n".join(parts)


class Anchors(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.ids, self.refs = set(), []

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a:
            self.ids.add(a["id"])
        if tag == "a" and (a.get("href") or "").startswith("#"):
            self.refs.append(a["href"][1:])


def pandoc(args, what, env=None):
    r = subprocess.run(["pandoc", "--fail-if-warnings"] + args, cwd=ROOT,
                       capture_output=True, text=True, env=env)
    if r.returncode != 0 or r.stderr.strip():
        die(f"pandoc failed on the {what}:\n{r.stderr.strip()}")


def sha256(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def source_date_epoch():
    """The ICD's Date, at midnight UTC.  pandoc and XeLaTeX write it into the
    renderings in place of the time of rendering, so that the same sources and
    the same toolchain render to the same bytes."""
    d = field(read("icd/README.md"), "Date") or ""
    try:
        return str(calendar.timegm(time.strptime(d, "%Y-%m-%d")))
    except ValueError:
        die(f"icd/README.md's Date {d!r} is not YYYY-MM-DD")


def toolchain():
    out = []
    for tool in ("pandoc", "xetex"):
        r = subprocess.run([tool, "--version"], capture_output=True, text=True)
        out.append((r.stdout.splitlines() or ["?"])[0].strip())
    return "; ".join(out)


def render(out):
    for tool in ("pandoc", "xelatex"):
        if subprocess.run(["sh", "-c", f"command -v {tool}"], capture_output=True).returncode:
            die(f"{tool} not found: rendering needs pandoc 3 and XeLaTeX (see README.md)")
    dig = digest()
    env = dict(os.environ, SOURCE_DATE_EPOCH=source_date_epoch(), FORCE_SOURCE_DATE="1")
    outdir = os.path.join(ROOT, out)
    os.makedirs(outdir, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="render-icd.") as tmp:
        md = os.path.join(tmp, "icd.md")
        open(md, "w", encoding="utf-8").write(assemble(dig))
        html_out, pdf_out = os.path.join(outdir, STEM + ".html"), os.path.join(outdir, STEM + ".pdf")
        pandoc(["--defaults", f"{RENDER}/html.yaml", md, "-o", html_out], "HTML", env)
        a = Anchors()
        a.feed(open(html_out, encoding="utf-8").read())
        broken = sorted(set(r for r in a.refs if r not in a.ids))
        if broken:
            die("links to anchors that do not exist: " + ", ".join(broken))
        pandoc(["--defaults", f"{RENDER}/pdf.yaml", md, "-o", pdf_out], "PDF", env)
    side = os.path.join(outdir, STEM + ".sha256")
    with open(side, "w") as f:
        f.write("# Written by tools/render/render-icd.py render.  `make check` compares it with\n"
                "# the sources and the two renderings; `make icd` rewrites it.\n")
        f.write(f"# toolchain: {toolchain()}\n")
        f.write(f"{dig}  sources\n{sha256(html_out)}  {STEM}.html\n{sha256(pdf_out)}  {STEM}.pdf\n")
    print(f"render-icd: {out}/{STEM}.html and {STEM}.pdf from sources {dig[:16]}")


TITLE = "NDIST 2026 PQ-TFTP: the Digital ICD"
SUBJECT = "Digital ICD, sources SHA-256 {}"


# What pandoc's HTML holds, and all it may hold: its elements, their
# attributes, and the forms of a style attribute and of a link.  Anything else
# could run, fetch, or show text the comparison of visible text does not see,
# so check refuses it.  A legitimate change to pandoc's output is admitted by
# extending these, in review.
HTML_TAGS = {"html", "head", "meta", "title", "style", "body", "header", "nav", "section",
             "div", "h1", "h2", "h3", "h4", "h5", "h6", "p", "a", "span", "code", "pre", "em",
             "strong", "ul", "ol", "li", "table", "colgroup", "col", "thead", "tbody", "tr", "th",
             "td", "hr", "blockquote", "br", "dl", "dt", "dd", "sub", "sup", "del", "caption"}
HTML_ATTRS = {"id": None, "class": None, "href": {"a"}, "aria-hidden": {"a"},
              "tabindex": {"a"}, "style": {"col", "table", "th", "td"}, "type": {"ol", "style"},
              "start": {"ol"}, "charset": {"meta"}, "name": {"meta"}, "content": {"meta"},
              "lang": {"html"}, "xml:lang": {"html"}, "xmlns": {"html"}, "role": {"nav"}}
STYLE_ATTR = re.compile(r"\s*width:\s*\d+(\.\d+)?%;?\s*")
HTML_LINK = re.compile(r"#[^\s]*|https?://[^\s]+")
# A style sheet may hold only what pandoc's do: rules of a selector and
# declarations, at the top or inside `@media print` or `@media screen`.  A
# declaration names one of CSS_PROPS, and its value is plain: identifiers,
# numbers with their units, colors, and min(), max(), or calc() of numbers.
# A string is admitted only as a font's name, and generated content only from
# a counter.  So there is no other at-rule (@import, @font-face,
# @counter-style), no function that loads (url(), image-set()), no string a
# list marker or quotation could show, no escape, and no comment.  This is a
# grammar of what is admitted, not a list of what is refused.
CSS_PROPS = {
    "-khtml-user-select", "-moz-user-select", "-ms-user-select", "-webkit-text-size-adjust",
    "-webkit-touch-callout", "-webkit-user-select", "background", "background-color", "border",
    "border-bottom", "border-collapse", "border-left", "border-right", "border-spacing",
    "border-top", "box-sizing", "color", "content", "counter-increment", "counter-reset",
    "display", "flex", "font-family", "font-kerning", "font-size", "font-style", "font-variant",
    "font-weight", "gap", "height", "hyphens", "left", "line-height", "list-style",
    "list-style-type", "margin", "margin-bottom", "margin-left", "margin-right", "margin-top",
    "max-width", "min-width", "overflow", "overflow-wrap", "overflow-x", "padding",
    "padding-bottom", "padding-left", "padding-right", "padding-top", "page-break-after",
    "page-break-before", "page-break-inside", "position", "text-align", "text-decoration",
    "text-indent", "text-rendering", "top", "user-select", "vertical-align", "white-space",
    "width", "word-wrap"}
_NUM = r"-?(?:\d+(?:\.\d*)?|\.\d+)(?:%|[A-Za-z]+)?"
_PLAIN = (rf"#[0-9A-Fa-f]{{3,8}}\b|{_NUM}|-?[A-Za-z_][\w-]*|,|/|!important"
          rf"|(?:min|max|calc)\((?:\s*(?:{_NUM}|[,+*/-]))*\s*\)")
CSS_VALUE = re.compile(rf"\s*(?:(?:{_PLAIN})\s*)+")
CSS_FONTS = re.compile(rf"\s*(?:(?:{_PLAIN}|\"[A-Za-z0-9 ._-]*\")\s*)+")
CSS_CONTENT = re.compile(r"\s*counter\([A-Za-z][\w-]*\)\s*")
CSS_SELECTOR = re.compile(r"[\w\s.#>+~*,:()\[\]=\"-]+")
CSS_MEDIA = re.compile(r"@media\s+(?:screen|print)\s*\{")


def css_problems(css):
    """What in a style sheet is not of the grammar above."""
    if "\\" in css:
        return ["an escape"]
    if "/*" in css:
        return ["a comment"]
    problems = []

    def rules(s, top):
        pos = 0
        while pos < len(s):
            ws = re.compile(r"\s*").match(s, pos)
            pos = ws.end()
            if pos >= len(s):
                return
            m = CSS_MEDIA.match(s, pos)
            if s[pos] == "@":
                if not (top and m):
                    problems.append(f"the at-rule {s[pos:pos + 24]!r}")
                    return
                depth, i = 1, m.end()
                while depth and i < len(s):
                    depth += {"{": 1, "}": -1}.get(s[i], 0)
                    i += 1
                if depth:
                    problems.append("an unclosed @media")
                    return
                rules(s[m.end():i - 1], False)
                pos = i
                continue
            m = re.compile(r"([^{}@;]+)\{([^{}]*)\}").match(s, pos)
            if not m or not CSS_SELECTOR.fullmatch(m.group(1)):
                problems.append(f"the rule {s[pos:pos + 40]!r}")
                return
            for d in m.group(2).split(";"):
                if not d.strip():
                    continue
                prop, colon, value = d.partition(":")
                prop = prop.strip().lower()
                form = CSS_CONTENT if prop == "content" else \
                    CSS_FONTS if prop == "font-family" else CSS_VALUE
                if not colon or prop not in CSS_PROPS or not form.fullmatch(value):
                    problems.append(f"the declaration {d.strip()[:60]!r}")
            pos = m.end()

    rules(css, True)
    return problems


class Provenance(html.parser.HTMLParser):
    """The parts of the HTML rendering that say what it is: its title, the
    code spans of its abstract (the last is the sources' digest), and its
    element ids; and anything in it that could run or fetch."""

    def __init__(self):
        super().__init__()
        self.ids, self.title, self.abstract_code, self.active = set(), "", [], []
        self._in_style, self.css = False, []
        self._in_title = False
        self._abstract_depth = 0   # depth of <div> nesting inside the abstract
        self._in_code = False

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag not in HTML_TAGS:
            self.active.append(f"<{tag}>")
        for k, v in attrs:
            where = HTML_ATTRS.get(k, ())
            if where is not None and tag not in where:
                self.active.append(f"{k} on <{tag}>")
            elif k == "style" and not STYLE_ATTR.fullmatch(v or ""):
                self.active.append(f"the style {v!r} on <{tag}>")
            elif k == "href" and not HTML_LINK.fullmatch(v or ""):
                self.active.append(f"a link to {(v or '')[:40]!r}")
        if tag == "style":
            self._in_style = True
            self.css.append("")
        if "id" in a:
            self.ids.add(a["id"])
        if tag == "title":
            self._in_title = True
        if tag == "div":
            if self._abstract_depth:
                self._abstract_depth += 1
            elif "abstract" in (a.get("class") or "").split():
                self._abstract_depth = 1
        if tag == "code" and self._abstract_depth:
            self._in_code = True
            self.abstract_code.append("")

    def handle_comment(self, data):
        self.active.append("a comment")

    def unknown_decl(self, data):
        self.active.append("a CDATA section or other declaration")

    def handle_pi(self, data):
        self.active.append("a processing instruction")

    def handle_endtag(self, tag):
        if tag == "style":
            self._in_style = False
        if tag == "title":
            self._in_title = False
        if tag == "div" and self._abstract_depth:
            self._abstract_depth -= 1
        if tag == "code":
            self._in_code = False

    def handle_data(self, data):
        if self._in_style:
            self.css[-1] += data
        if self._in_title:
            self.title += data
        if self._in_code:
            self.abstract_code[-1] += data


def html_problems(path, dig):
    p = Provenance()
    p.feed(open(path, encoding="utf-8").read())
    problems = []
    if p.title.strip() != TITLE:
        problems.append(f"its title is {p.title.strip()!r}, not the ICD's")
    if not p.abstract_code or p.abstract_code[-1].strip() != dig:
        got = p.abstract_code[-1].strip()[:16] if p.abstract_code else "nothing"
        problems.append(f"its abstract names sources {got}, not {dig[:16]}")
    want = [c[1] for c in CHAPTERS] + [HEADERS_ANCHOR] + [header_anchor(h) for h in HEADERS]
    missing = [w for w in want if w not in p.ids]
    if missing:
        problems.append("it lacks the chapters " + ", ".join(missing))
    p.active += [f"in a style sheet, {what}" for s in p.css for what in css_problems(s)]
    if p.active:
        problems.append("it holds what pandoc's HTML does not, and could run, fetch, or show "
                        "unchecked text: " + ", ".join(sorted(set(p.active))))
    return problems


def _pdf_string(v):
    if v.startswith(b"<"):
        raw = bytes.fromhex(re.sub(rb"\s", b"", v[1:-1]).decode("ascii"))
    else:
        raw = re.sub(rb"\\(.)", rb"\1", v[1:-1])
    if raw.startswith(b"\xfe\xff"):
        return raw[2:].decode("utf-16-be", "replace")
    return raw.decode("latin-1")


def _stream(body):
    """The decoded data of the stream in an object's body, or None."""
    m = re.search(rb"stream\r?\n", body)
    if not m:
        return None
    n = re.search(rb"/Length\s+(\d+)(?!\s+\d+\s+R)", body[:m.start()])
    end = m.end() + int(n.group(1)) if n else body.rfind(b"endstream")
    try:
        return zlib.decompress(body[m.end():end])
    except zlib.error:
        return None


def pdf_objects(data):
    """Object number -> the object's body, for direct objects and for those
    packed in object streams, where XeLaTeX puts the Info dictionary."""
    objs = {}
    for m in re.finditer(rb"(?<![0-9])(\d+)\s+0\s+obj\b", data):
        objs.setdefault(int(m.group(1)), data[m.end():data.find(b"endobj", m.end())])
    for body in list(objs.values()):
        head = body.split(b"stream", 1)[0]
        if not re.search(rb"/Type\s*/ObjStm\b", head):
            continue
        dec = _stream(body)
        n, first = re.search(rb"/N\s+(\d+)", head), re.search(rb"/First\s+(\d+)", head)
        if dec is None or not n or not first:
            continue
        n, first = int(n.group(1)), int(first.group(1))
        nums = [int(x) for x in dec[:first].split()]
        pairs = list(zip(nums[0::2], nums[1::2]))[:n]
        for i, (num, off) in enumerate(pairs):
            end = pairs[i + 1][1] if i + 1 < len(pairs) else len(dec) - first
            objs.setdefault(num, dec[first + off:first + end])
    return objs


def pdf_problems(path, dig):
    """Problems with the PDF rendering: not one unappended PDF, or an Info
    dictionary, reached from the trailer, whose Subject is not this digest's."""
    data = open(path, "rb").read()
    if not data.startswith(b"%PDF-1."):
        return ["it does not begin with a PDF header"]
    if data.count(b"%%EOF") != 1 or not re.search(rb"%%EOF\r?\n?\Z", data):
        return ["it has data after, or more than one, end-of-file marker"]
    m = re.search(rb"startxref\s+(\d+)\s+%%EOF", data)
    if not m:
        return ["it has no cross-reference offset"]
    at = int(m.group(1))
    sect = data[at:at + 4096]
    if sect.startswith(b"xref"):
        t = data.find(b"trailer", at)
        trailer = data[t:data.find(b"startxref", t)] if t >= 0 else b""
    else:
        trailer = sect.split(b"stream", 1)[0] if re.match(rb"\d+\s+0\s+obj", sect) else b""
    info = re.search(rb"/Info\s+(\d+)\s+0\s+R", trailer)
    if not info:
        return ["its trailer names no Info dictionary"]
    body = pdf_objects(data).get(int(info.group(1)))
    if body is None:
        return ["its Info dictionary is missing"]
    s = re.search(rb"/Subject\s*(<[0-9A-Fa-f\s]*>|\((?:\\.|[^\\)])*\))", body)
    subject = _pdf_string(s.group(1)) if s else None
    if subject != SUBJECT.format(dig):
        got = repr(subject[-16:]) if subject else "no Subject"
        return [f"its Info Subject names sources {got}, not {dig[:16]}"]
    return []


def read_sidecar(path):
    rec, tools = {}, None
    for line in open(path):
        if line.startswith("# toolchain:"):
            tools = line.split(":", 1)[1].strip()
        if line.startswith("#") or not line.strip():
            continue
        h, name = line.split()
        rec[name] = h
    return rec, tools


def check():
    side = os.path.join(ROOT, RENDERED, STEM + ".sha256")
    if not os.path.exists(side):
        die(f"{RENDERED}/{STEM}.sha256 is missing: run make icd")
    rec, _ = read_sidecar(side)
    problems = []
    dig = digest()
    if rec.get("sources") != dig:
        problems.append(f"the ICD's sources changed since the last rendering ({dig[:16]}, rendered from "
                        f"{(rec.get('sources') or 'nothing')[:16]})")
    for ext, judge in (("html", html_problems), ("pdf", pdf_problems)):
        name = f"{STEM}.{ext}"
        p = os.path.join(ROOT, RENDERED, name)
        if not os.path.exists(p):
            problems.append(f"{RENDERED}/{name} is missing")
            continue
        if rec.get(name) != sha256(p):
            problems.append(f"{RENDERED}/{name} is not the file the last rendering wrote")
        # The sidecar is a claim; each rendering carries its own provenance.
        problems += [f"{RENDERED}/{name}: {x}" for x in judge(p, dig)]
    if problems:
        die("the rendered ICD is stale; run make icd\n  " + "\n  ".join(problems))
    print(f"render-icd: {RENDERED}/{STEM}.html and .pdf are current (sources {dig[:16]})")


class Text(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.parts, self._skip = [], 0

    def handle_starttag(self, tag, attrs):
        if tag in ("style", "script"):
            self._skip += 1

    def handle_endtag(self, tag):
        if tag in ("style", "script") and self._skip:
            self._skip -= 1

    def handle_data(self, data):
        if not self._skip:
            self.parts.append(data)


def html_text(path):
    t = Text()
    t.feed(open(path, encoding="utf-8").read())
    return " ".join("".join(t.parts).split())


def pdf_text(path):
    r = subprocess.run(["pdftotext", "-enc", "UTF-8", path, "-"], capture_output=True)
    if r.returncode:
        die(f"pdftotext failed on {path}")
    return " ".join(r.stdout.decode("utf-8", "replace").split())


def verify(out, strict):
    """Render afresh into out, and require the committed renderings to be that
    rendering: byte for byte on the pinned toolchain, and, unless strict, in
    their text on any other, since fonts and layout differ between versions.
    The toolchain found here decides which; the committed files do not."""
    here = toolchain()
    if strict and here != PINNED:
        die(f"verify --strict needs the pinned toolchain ({PINNED}); found {here}")
    render(out)
    pairs = [(os.path.join(ROOT, RENDERED, f"{STEM}.{e}"), os.path.join(ROOT, out, f"{STEM}.{e}"))
             for e in ("html", "pdf")]
    differ = [c for c, f in pairs if not os.path.exists(c) or sha256(c) != sha256(f)]
    if not differ:
        print(f"render-icd: the committed renderings are this rendering, byte for byte")
        return
    names = ", ".join(os.path.relpath(c, ROOT) for c in differ)
    if here == PINNED:
        die(f"{names}: not what these sources render to with the pinned toolchain "
            f"({here}); run make icd")
    if subprocess.run(["sh", "-c", "command -v pdftotext"], capture_output=True).returncode:
        die(f"{names} differ from a fresh rendering made with an unpinned toolchain ({here}), "
            f"and pdftotext, which would compare their text, is not installed")
    for c, f in pairs:
        if c not in differ:
            continue
        same = (html_text(c) == html_text(f)) if c.endswith(".html") else (pdf_text(c) == pdf_text(f))
        if not same:
            die(f"{os.path.relpath(c, ROOT)}: its text differs from a fresh rendering of these "
                f"sources; run make icd")
    print(f"render-icd: the committed renderings match a fresh rendering in their text only; "
          f"this toolchain ({here}) is not the pinned one ({PINNED}), so this run cannot show "
          f"they hold nothing their text does not")


def main(argv):
    if len(argv) >= 1 and argv[0] == "render":
        out = RENDERED
        if len(argv) == 3 and argv[1] == "--out":
            out = argv[2]
        elif len(argv) != 1:
            die("usage: render-icd.py render [--out DIR]")
        render(out)
    elif argv == ["check"]:
        check()
    elif len(argv) == 3 and argv[:2] == ["verify", "--out"]:
        verify(argv[2], strict=False)
    elif len(argv) == 4 and argv[:3] == ["verify", "--strict", "--out"]:
        verify(argv[3], strict=True)
    elif argv == ["digest"]:
        print(digest())
    else:
        die("usage: render-icd.py render [--out DIR] | check | verify [--strict] --out DIR | digest")


if __name__ == "__main__":
    main(sys.argv[1:])
