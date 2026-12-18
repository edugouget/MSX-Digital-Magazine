#!/usr/bin/env python3
"""
site2rev.py - converts a web page (URL or .html file) into a magazine
article: a TXT with @TITLE, paragraphs, lists, code blocks and @IMAGE, plus
the images already converted to .IMG (the 16 magazine colors).

Usage:
    python3 site2rev.py URL|file.html [...] [-o output_folder]
            [--name NAME] [--title "Title in the contents"]
            [--width 240] [--max-images 10] [--min-image 48]
            [--menu MENU.TXT] [--folder ARTIGOS] [--no-images] [--no-source]

Examples:
    python3 site2rev.py https://example.com/article.html -o dist2/ARTIGOS \\
            --menu dist2/MENU.TXT --folder ARTIGOS
    python3 site2rev.py saved_page.html --name MSXHIST

For each page it writes:
    NAME.TXT           the article (UTF-8)
    NAMExxx.IMG        the images (up to --max-images; the ones that are too
                       small, like icons, are skipped)
and shows the line for MENU.TXT. With --menu it is appended to that file;
with --folder, it uses the path FOLDER/NAME.TXT (DOS 2 version).
For the DOS 1 version (no folders), do not use --folder.

What is converted:
    <h1>-<h4>            @TITLE
    <p>, <div>, ...      paragraphs (separated by a blank line)
    <li>                 "• item"
    <pre>                @CODE ... @END (line by line)
    <img>, <picture>     @IMAGE NAMExxx.IMG (src, srcset, data-src...)
    <table>              one line per row: "a | b | c"
    <blockquote>         paragraph in quotes
Menus, headers, footers, scripts and forms of the page are ignored.
If the page has <article> or <main>, only that is used.

Characters the magazine font lacks are replaced by similar ones (curly
quotes, dashes, letters with rare accents...). Lines starting with @ are
protected (@@). Huge words (like URLs) are broken to fit the column. The
article stays below 60 KB.

Respect copyright: use your own pages or pages you have permission for. By
default the article ends with "Source: URL" (--no-source turns it off).
"""
import argparse
import base64
import io
import os
import re
import sys
import unicodedata
import urllib.parse
import urllib.request
from html.parser import HTMLParser

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from png2img import convert_image  # noqa: E402

AGENT = "Mozilla/5.0 (compatible; site2rev/1.0)"
MAX_TXT = 60 * 1024
MAX_WORD = 38            # characters in a column: 40
MAX_CODE = 200               # lines per code block

# ------------------------------------------------------------------
# Characters of the magazine font (see unitab in magazine.asm)
# ------------------------------------------------------------------
FONT_CHARS = set(chr(c) for c in range(0x20, 0x7F))
FONT_CHARS |= set("ÀÁÂÃÄÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜàáâãäçèéêëìíîïñòóôõöùúûü")
FONT_CHARS |= set("ª º ° « » ¿ ¡ “ ” — … • € © ← → ↑ ↓".split())
SUBST = {
    " ": " ", " ": " ", " ": " ", " ": " ", " ": " ",
    "­": "", "​": "", "﻿": "", "‎": "", "‏": "",
    "‘": "'", "’": "'", "‚": ",", "„": '"', "´": "'", "`": "'",
    "–": "-", "‐": "-", "‑": "-", "−": "-", "―": "—",
    "‹": "<", "›": ">", "×": "x", "·": ".", "÷": "/",
    "²": "2", "³": "3", "¹": "1", "½": "1/2", "¼": "1/4", "¾": "3/4",
    "Å": "A", "å": "a", "Ý": "Y", "ý": "y", "ÿ": "y", "ß": "ss",
    "Ø": "O", "ø": "o", "Æ": "AE", "æ": "ae", "Œ": "OE", "œ": "oe",
    "®": "(R)", "™": "(TM)", "§": "S", "¶": "", "†": "+", "‡": "+",
    "£": "L", "¥": "Y", "¢": "c", "₹": "Rs", "≈": "~", "≠": "<>",
    "≤": "<=", "≥": ">=", "±": "+/-", "∞": "oo", "µ": "u", "→": "→",
    "⇒": "→", "⇐": "←", "▪": "•", "◦": "•", "●": "•", "■": "•", "□": "•",
    "✓": "v", "✔": "v", "✗": "x", "✘": "x", "★": "*", "☆": "*",
    "\t": " ",
}


def to_font(txt, code=False):
    out = []
    for ch in txt:
        if ch in FONT_CHARS or (code and ch == "\t"):
            out.append(ch)
            continue
        if ch in SUBST:
            out.append(SUBST[ch])
            continue
        # letters with accents the font lacks: drop the accent
        base = "".join(c for c in unicodedata.normalize("NFKD", ch)
                       if not unicodedata.combining(c))
        if base and all(c in FONT_CHARS for c in base):
            out.append(base)
        elif unicodedata.category(ch)[0] in "CZ":
            out.append(" " if unicodedata.category(ch) == "Zs" else "")
        else:
            out.append("?")
    return "".join(out)


# ------------------------------------------------------------------
# Simple HTML tree (standard library only)
# ------------------------------------------------------------------
VOID_TAGS = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link",
          "meta", "param", "source", "track", "wbr"}
IGNORED_TAGS = {"script", "style", "noscript", "nav", "header", "footer", "aside",
           "form", "button", "select", "textarea", "svg", "iframe", "template",
           "canvas", "video", "audio", "object", "head", "label", "dialog"}
CLOSES_P = {"p", "div", "ul", "ol", "table", "pre", "blockquote", "h1", "h2",
           "h3", "h4", "h5", "h6", "section", "article", "figure", "hr", "dl"}


class Node:
    def __init__(self, tag, attrs=None, parent=None):
        self.tag, self.attrs, self.parent = tag, dict(attrs or {}), parent
        self.children = []


class Tree(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.root = Node("#doc")
        self.current = self.root
        self.title = ""
        self._no_title = False

    def handle_starttag(self, tag, attrs):
        if tag == "title":
            self._no_title = True
        if tag in CLOSES_P:                   # <p> without </p> before a block
            n = self.current
            while n.tag not in ("#doc",) and n.tag != "p":
                n = n.parent
            if n.tag == "p":
                self.current = n.parent
        if tag in ("li", "dt", "dd", "tr", "td", "th", "option"):
            n = self.current                   # <li> without </li>
            while n.tag != "#doc" and n.tag not in ("ul", "ol", "dl", "table", "tbody", "thead"):
                if n.tag == tag or (tag in ("td", "th") and n.tag in ("td", "th")) \
                        or (tag == "tr" and n.tag == "tr"):
                    self.current = n.parent
                    break
                n = n.parent
        node = Node(tag, attrs, self.current)
        self.current.children.append(node)
        if tag not in VOID_TAGS:
            self.current = node

    def handle_startendtag(self, tag, attrs):
        self.current.children.append(Node(tag, attrs, self.current))

    def handle_endtag(self, tag):
        if tag == "title":
            self._no_title = False
        n = self.current
        while n is not None and n.tag != tag:
            n = n.parent
        if n is not None and n.parent is not None:
            self.current = n.parent

    def handle_data(self, data):
        if self._no_title:
            self.title += data
        self.current.children.append(data)


def find_node(node, pred):
    for f in node.children:
        if isinstance(f, Node):
            if pred(f):
                return f
            r = find_node(f, pred)
            if r:
                return r
    return None


def is_hidden(node):
    a = node.attrs
    st = (a.get("style") or "").replace(" ", "").lower()
    cls = " " + (a.get("class") or "").lower() + " "
    return ("hidden" in a or a.get("aria-hidden") == "true"
            or "display:none" in st or a.get("role") in ("navigation", "banner", "contentinfo")
            or any(k in cls for k in (" nav ", " menu ", " sidebar ", " share", " cookie",
                                       " comments ", " breadcrumb", " advert", " ads ")))


# ------------------------------------------------------------------
# HTML -> article blocks
# ------------------------------------------------------------------
class HtmlConverter:
    def __init__(self, base, args, name):
        self.base, self.a, self.name = base, args, name
        self.output = []             # TXT lines
        self.par = []               # paragraph being built
        self.nimg = 0
        self.seen_urls = set()
        self.skipped = 0

    # --- text ----------------------------------------------------
    def text(self, t):
        self.par.append(t)

    def close_par(self, prefix="", blank=True):
        t = re.sub(r"\s+", " ", "".join(self.par)).strip()
        self.par = []
        if not t:
            return
        t = to_font(t)
        words = []
        for p in t.split(" "):
            while len(p) > MAX_WORD:
                words.append(p[:MAX_WORD])
                p = p[MAX_WORD:]
            words.append(p)
        t = prefix + " ".join(words)
        if t.startswith("@"):
            t = "@" + t
        self.line(t)
        if blank and not prefix:
            self.line("")

    def line(self, t):
        self.output.append(t)

    def title(self, t):
        t = to_font(re.sub(r"\s+", " ", t).strip())
        if t:
            if self.output and self.output[-1] != "":
                self.line("")
            self.line("@TITLE " + t[:80])

    # --- images --------------------------------------------------
    def url_img(self, node):
        a = node.attrs
        cands = []
        for k in ("srcset", "data-srcset"):
            if a.get(k):
                for item in a[k].split(","):
                    parts = item.strip().split()
                    if not parts:
                        continue
                    imgw = 0
                    if len(parts) > 1 and parts[1].endswith("w"):
                        imgw = int(re.sub(r"\D", "", parts[1]) or 0)
                    cands.append((imgw, parts[0]))
        if cands:
            good = [c for c in cands if c[0] <= 1000] or cands
            return max(good)[1]
        for k in ("data-src", "data-lazy-src", "data-original", "src"):
            v = a.get(k)
            if v and not v.startswith("data:image/gif;base64,R0lGOD"):   # 1x1 "lazy"
                return v
        return None

    def image(self, url):
        if self.a.no_images or not url:
            return
        if self.nimg >= self.a.max_images:
            self.skipped += 1
            return
        url = urllib.parse.urljoin(self.base, url.strip())
        if url in self.seen_urls:
            return
        self.seen_urls.add(url)
        try:
            fdata = download(url)
            img = Image.open(io.BytesIO(fdata))
            img.seek(0)
        except Exception as e:
            print(f"  image skipped ({e.__class__.__name__}): {url[:90]}")
            return
        w, h = img.size
        if w < self.a.min_image or h < self.a.min_image:
            return                                  # icon, tracking pixel...
        if img.mode in ("RGBA", "LA", "P", "PA"):    # transparency -> white
            img = img.convert("RGBA")
            bg = Image.new("RGBA", img.size, (255, 255, 255, 255))
            img = Image.alpha_composite(bg, img)
        imgw = min(self.a.width, 492)
        if w * 1 < imgw:                            # do not enlarge a small image
            imgw = max(16, w - (w & 1))
        img_bytes, q = convert_image(img, imgw, 184, True)
        self.nimg += 1
        fname = f"{self.name[:5]}{self.nimg:03d}.IMG"
        open(os.path.join(self.a.output, fname), "wb").write(img_bytes)
        print(f"  {fname}: {q.width}x{q.height}  <- {url[:80]}")
        self.close_par()
        self.line("@IMAGE " + fname)

    # --- traversal -----------------------------------------------
    def visit(self, node):
        for f in node.children:
            if isinstance(f, str):
                self.text(f)
                continue
            t = f.tag
            if t in IGNORED_TAGS or is_hidden(f):
                continue
            if t in ("h1", "h2", "h3", "h4", "h5", "h6"):
                self.close_par()
                self.title(text_of(f))
            elif t == "br":
                self.close_par(blank=False)
            elif t == "hr":
                self.close_par()
            elif t == "img":
                self.image(self.url_img(f))
            elif t == "picture":
                srcs = [x for x in f.children if isinstance(x, Node) and x.tag in ("source", "img")]
                img = next((x for x in srcs if x.tag == "img"), None)
                url = None
                for s in srcs:
                    url = self.url_img(s)
                    if url and not url.lower().split("?")[0].endswith((".webp", ".avif")):
                        break
                self.image(url or (img and self.url_img(img)))
            elif t == "pre":
                self.close_par()
                self.code(text_of(f, pre=True))
            elif t in ("ul", "ol"):
                self.close_par()
                self.do_list(f, t == "ol")
                self.line("")
            elif t == "table":
                self.close_par()
                self.table(f)
            elif t == "blockquote":
                self.close_par()
                self.text("“")
                self.visit(f)
                self.text("”")
                self.close_par()
            elif t in ("figcaption", "caption"):
                self.close_par()
                self.visit(f)
                self.close_par()
            elif t in ("p", "div", "section", "article", "main", "figure", "dl",
                       "dt", "dd", "address", "details", "summary", "center"):
                self.close_par()
                self.visit(f)
                self.close_par()
            else:                                   # inline: a, b, i, span...
                self.visit(f)

    def do_list(self, node, numbered):
        n = 0
        for f in node.children:
            if isinstance(f, Node) and f.tag != "li" and not is_hidden(f):
                self.visit_one(f)           # broken HTML: content outside <li>
                self.close_par()
                continue
            if not isinstance(f, Node) or is_hidden(f):
                if isinstance(f, str) and f.strip():
                    self.text(f)
                continue
            n += 1
            sub = HtmlConverter(self.base, self.a, self.name)
            sub.nimg, sub.seen_urls = self.nimg, self.seen_urls
            items = [x for x in f.children]
            # the item text (sublists become items with "-")
            for x in items:
                if isinstance(x, Node) and x.tag in ("ul", "ol"):
                    continue
                if isinstance(x, str):
                    sub.text(x)
                else:
                    sub.visit_one(x)
            sub.close_par(prefix=f"{n}. " if numbered else "• ")
            self.nimg = sub.nimg
            self.output += [x for x in sub.output if x != ""]
            for x in items:
                if isinstance(x, Node) and x.tag in ("ul", "ol"):
                    for li in x.children:
                        if isinstance(li, Node) and li.tag == "li":
                            self.par = [text_of(li)]
                            self.close_par(prefix="  - ")

    def visit_one(self, x):
        tmp = Node("#tmp")
        tmp.children = [x]
        self.visit(tmp)

    def table(self, node):
        lines = []

        def rows(n):
            for f in n.children:
                if isinstance(f, Node):
                    if f.tag == "tr":
                        yield f
                    elif f.tag in ("thead", "tbody", "tfoot"):
                        yield from rows(f)
        for tr in rows(node):
            cell = [re.sub(r"\s+", " ", text_of(c)).strip()
                   for c in tr.children if isinstance(c, Node) and c.tag in ("td", "th")]
            if any(cell):
                lines.append(" | ".join(cell))
        for li in lines:
            self.par = [li]
            self.close_par(prefix=" ")
        self.line("")

    def code(self, t):
        lines = t.replace("\r\n", "\n").replace("\r", "\n").strip("\n").split("\n")
        if not any(x.strip() for x in lines):
            return
        self.line("@CODE")
        for x in lines[:MAX_CODE]:
            x = to_font(x.rstrip(), code=True)
            if x.upper().startswith("@END"):
                x = " " + x                 # do not close the block too early
            self.line(x)
        if len(lines) > MAX_CODE:
            self.line(f"(... {len(lines) - MAX_CODE} more lines)")
        self.line("@END")
        self.line("")


def text_of(node, pre=False):
    parts = []

    def walk(n):
        for f in n.children:
            if isinstance(f, str):
                parts.append(f)
            elif f.tag == "br":
                parts.append("\n" if pre else " ")
            elif f.tag not in IGNORED_TAGS:
                walk(f)
    walk(node)
    return "".join(parts)


# ------------------------------------------------------------------
def download(url):
    if url.startswith("data:"):
        header, _, fdata = url.partition(",")
        return base64.b64decode(fdata) if ";base64" in header else urllib.parse.unquote_to_bytes(fdata)
    if url.startswith("file://"):
        return open(urllib.request.url2pathname(urllib.parse.urlparse(url).path), "rb").read()
    req = urllib.request.Request(url, headers={"User-Agent": AGENT})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read()


def read_page(source):
    if re.match(r"^[a-z]+://", source, re.I):
        req = urllib.request.Request(source, headers={"User-Agent": AGENT})
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read()
            charset = r.headers.get_content_charset()
            base = r.geturl()
    else:
        raw = open(source, "rb").read()
        charset = None
        base = "file://" + urllib.request.pathname2url(os.path.abspath(source))
    if not charset:
        m = re.search(rb'<meta[^>]+charset=["\']?([\w-]+)', raw[:4096], re.I)
        charset = m.group(1).decode() if m else "utf-8"
    try:
        html = raw.decode(charset, errors="replace")
    except LookupError:
        html = raw.decode("utf-8", errors="replace")
    return html, base


def name83(text, used_names):
    base = unicodedata.normalize("NFKD", text)
    base = re.sub(r"[^A-Z0-9]", "", "".join(c for c in base if not unicodedata.combining(c)).upper())
    base = (base or "ARTICLE")[:8]
    name, n = base, 1
    while name in used_names:
        n += 1
        name = base[:8 - len(str(n))] + str(n)
    used_names.add(name)
    return name


def convert_page(source, a, used_names):
    print(f"{source}")
    html, base = read_page(source)
    tree = Tree()
    tree.feed(html)
    tree.close()
    body = (find_node(tree.root, lambda n: n.tag == "article")
             or find_node(tree.root, lambda n: n.tag == "main" or n.attrs.get("role") == "main")
             or find_node(tree.root, lambda n: n.tag == "body") or tree.root)
    h1 = find_node(body, lambda n: n.tag == "h1") or find_node(tree.root, lambda n: n.tag == "h1")
    title = a.title or re.sub(r"\s+", " ", text_of(h1) if h1 else tree.title).strip() or "Article"
    name = a.name.upper()[:8] if a.name else name83(title, used_names)
    cv = HtmlConverter(base, a, name)
    cv.line(f"@ Converted from {source[:200]} by site2rev.py")
    if not h1 or (h1 and find_node(body, lambda n: n is h1) is None):
        cv.title(title)
    cv.visit(body)
    cv.close_par()
    if not a.no_source and re.match(r"^[a-z]+://", source, re.I):
        cv.par = ["Source: " + source]
        cv.close_par()
    # merge repeated blank lines and cut at the size limit
    lines, previous = [], None
    for x in cv.output:
        if x == "" and (previous == "" or previous is None or (previous or "").startswith("@TITLE")):
            continue
        lines.append(x)
        previous = x
    while lines and lines[-1] == "":
        lines.pop()
    txt, total = [], 0
    for x in lines:
        b = len((x + "\r\n").encode("utf-8"))
        if total + b > MAX_TXT:
            txt.append("(article cut: it went past 60 KB)")
            print("  WARNING: the article went past 60 KB and was cut")
            break
        txt.append(x)
        total += b
    if txt and txt[-1] == "@CODE" or (txt.count("@CODE") > txt.count("@END")):
        txt.append("@END")
    fname = os.path.join(a.output, name + ".TXT")
    open(fname, "w", encoding="utf-8", newline="\r\n").write("\n".join(txt) + "\n")
    menu_title = to_font(title)[:60]
    fpath = (a.folder.strip("/\\").upper() + "/" if a.folder else "") + name + ".TXT"
    menu_line = fpath + " " * max(2, 14 - len(fpath)) + menu_title
    extra = f", {cv.skipped} extra images skipped" if cv.skipped else ""
    print(f"  {name}.TXT: {total // 1024 + 1} KB, {cv.nimg} images{extra}")
    return menu_line


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("sources", nargs="+", help="URL or .html file")
    ap.add_argument("-o", "--output", default=".", help="folder where the TXT and the images are written")
    ap.add_argument("--name", help="file name (up to 8 letters); only with one page")
    ap.add_argument("--title", help="title in the contents (default: the <h1> or the <title>)")
    ap.add_argument("--width", type=int, default=240, help="image width (240 = 1 column)")
    ap.add_argument("--max-images", type=int, default=10)
    ap.add_argument("--min-image", type=int, default=48, help="skip smaller images (pixels)")
    ap.add_argument("--menu", help="appends the contents line to this MENU.TXT")
    ap.add_argument("--folder", help="folder of the article on the disk (DOS 2 version only)")
    ap.add_argument("--no-images", action="store_true")
    ap.add_argument("--no-source", action="store_true", help='does not add "Source: URL" at the end')
    a = ap.parse_args()
    if a.name and len(a.sources) > 1:
        sys.exit("--name can only be used with one page")
    if a.name and not re.fullmatch(r"[A-Za-z0-9_-]{1,8}", a.name):
        sys.exit("--name: up to 8 letters or digits")
    os.makedirs(a.output, exist_ok=True)
    used_names = {os.path.splitext(f)[0].upper() for f in os.listdir(a.output) if f.upper().endswith(".TXT")}
    lines = []
    for o in a.sources:
        try:
            lines.append(convert_page(o, a, used_names))
        except Exception as e:
            print(f"  ERROR: {e}")
    if not lines:
        sys.exit(1)
    print("\nLines for MENU.TXT:")
    for x in lines:
        print("  " + x)
    if a.menu:
        end = open(a.menu, "rb").read()[-1:] if os.path.exists(a.menu) else b"\n"
        with open(a.menu, "a", encoding="utf-8", newline="\r\n") as f:
            if end not in (b"\n", b""):
                f.write("\n")
            for x in lines:
                f.write(x + "\n")
        print(f"(appended to {a.menu})")


if __name__ == "__main__":
    main()
