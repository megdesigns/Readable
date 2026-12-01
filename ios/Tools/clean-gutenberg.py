"""Turns three Project Gutenberg plain-text books into Readable starter books:
the Gutenberg header, licence and front matter are removed (the texts themselves are public
domain), hard-wrapped lines are joined into paragraphs, and chapters become "# " headings.
Usage: python3 Tools/clean-gutenberg.py <folder with 2680.txt 64317.txt 1661.txt> <out folder>"""
import re, sys

src, out = sys.argv[1], sys.argv[2]


def body(n):
    t = open(f"{src}/{n}.txt", encoding="utf-8").read().replace("\r", "")
    t = t.split("*** START OF THE PROJECT GUTENBERG EBOOK", 1)[1].split("\n", 1)[1]
    return t.split("*** END OF THE PROJECT GUTENBERG EBOOK", 1)[0]


def paragraphs(lines, heading):
    """heading(line) -> heading text, "" to drop the line, or None for ordinary text."""
    out, para = [], []

    def flush():
        if para:
            out.append(re.sub(r"\s+", " ", " ".join(para)).strip())
            para.clear()

    for raw in lines:
        line = raw.strip()
        h = heading(line)
        if h is not None:
            flush()
            if h: out.append("# " + h)
        elif not line:
            flush()
        else:
            para.append(line)
    flush()
    text = "\n\n".join(p for p in out if p)
    return text.replace("--", "—").replace("_", "") + "\n"


ORD = "FIRST SECOND THIRD FOURTH FIFTH SIXTH SEVENTH EIGHTH NINTH TENTH ELEVENTH TWELFTH".split()
NUM = "One Two Three Four Five Six Seven Eight Nine Ten Eleven Twelve".split()

# Meditations: the twelve books only (no introduction, appendix, notes or glossary).
t = body(2680)
t = t[t.index("\nTHE FIRST BOOK\n"):t.index("\nAPPENDIX\n")]
def med(line):
    m = re.fullmatch(r"THE (\w+) BOOK", line)
    return f"Book {NUM[ORD.index(m.group(1))]}" if m and m.group(1) in ORD else None
open(f"{out}/meditations.txt", "w").write(paragraphs(t.split("\n"), med))

# The Great Gatsby: from chapter I.
t = body(64317)
lines = t.split("\n")
start = next(i for i, l in enumerate(lines) if l.strip() == "I" and l.startswith("   "))
def gat(line):
    return f"Chapter {line}" if re.fullmatch(r"[IVX]+", line) else None
open(f"{out}/gatsby.txt", "w").write(paragraphs(lines[start:], gat))

# The Adventures of Sherlock Holmes: each story is a chapter; the I./II. parts inside are dropped.
t = body(1661)
lines = t.split("\n")
start = next(i for i, l in enumerate(lines) if l.strip().startswith("I. A SCANDAL IN BOHEMIA"))
SMALL = {"a", "an", "the", "of", "in", "and", "with"}
def tc(s):
    w = s.lower().split()
    return re.sub(r"-(\w)", lambda m: "-" + m.group(1).upper(), " ".join(x if i and x in SMALL else x[:1].upper() + x[1:] for i, x in enumerate(w)))
def sher(line):
    m = re.fullmatch(r"[IVX]+\.\s+([A-Z][A-Z ’'-]+)", line)
    if m: return tc(m.group(1))
    if re.fullmatch(r"[IVX]+\.", line): return ""
    return None
open(f"{out}/sherlock.txt", "w").write(paragraphs(lines[start:], sher))
print("done")
