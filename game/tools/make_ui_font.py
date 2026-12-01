#!/usr/bin/env python3
"""Build fonts/ui_pixel_font.otf: a small subset of Noto Sans CJK SC containing ASCII
plus every CJK/full-width character used in scripts/**/*.gd, tests/*.gd, data/**/*.json
(mission / story-card text) and the decoded LDtk strings. Re-run after adding new UI text.
Source font: Fusion Pixel Font 12px proportional zh_hans (OFL, tools/font_src/), as recommended
by docs/design/04 §6.5; falls back to the system Noto Sans CJK SC.
Usage: python3 tools/make_ui_font.py [path/to/font.otf|.ttc]
"""
import pathlib, sys
from fontTools.ttLib import TTCollection, TTFont
from fontTools import subset

ROOT = pathlib.Path(__file__).resolve().parent.parent
FUSION = ROOT / "tools" / "font_src" / "fusion-pixel-12px-proportional-zh_hans.otf"
src = sys.argv[1] if len(sys.argv) > 1 else (str(FUSION) if FUSION.exists() else "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc")
chars = set(chr(c) for c in range(0x20, 0x7F))
for p in list(ROOT.glob("scripts/**/*.gd")) + list(ROOT.glob("tests/*.gd")) + list(ROOT.glob("data/**/*.json")):
    chars |= {ch for ch in p.read_text(encoding="utf-8") if ord(ch) > 0x7F}
def _strings(v):
    if isinstance(v, str):
        yield v
    elif isinstance(v, dict):
        for x in v.values():
            yield from _strings(x)
    elif isinstance(v, list):
        for x in v:
            yield from _strings(x)
import json
for p in ROOT.glob("levels/*.ldtk"):   # LDtk stores CJK as \uXXXX escapes
    for t in _strings(json.loads(p.read_text(encoding="utf-8"))):
        chars |= {ch for ch in t if ord(ch) > 0x7F}
chars |= set("★☆·…—“”：，。！？（）▼")
font = None
if src.lower().endswith(".ttc"):
    coll = TTCollection(src)
    for f in coll.fonts:
        names = {n.toUnicode() for n in f["name"].names if n.nameID in (1, 4)}
        if any("CJK SC" in n for n in names):
            font = f
            break
    font = font or coll.fonts[0]
else:
    font = TTFont(src)
opts = subset.Options()
opts.layout_features = ["*"]
opts.name_IDs = ["*"]
sub = subset.Subsetter(opts)
cmap = font.getBestCmap()
missing = sorted(ch for ch in chars if ord(ch) not in cmap and ch.isprintable())
if missing:
    print("warning: glyphs missing in the source font: " + "".join(missing))
sub.populate(text="".join(sorted(chars)))
sub.subset(font)
out = ROOT / "fonts" / "ui_pixel_font.otf"
import io
buf = io.BytesIO()
font.save(buf)
data = buf.getvalue()
print(f"0 missing glyphs" if not missing else f"{len(missing)} missing glyphs")
if out.exists() and out.read_bytes() == data:
    print(f"unchanged {out} ({len(data)} bytes, {len(chars)} chars) - not rewritten")
else:
    out.write_bytes(data)
    print(f"wrote {out} ({len(data)} bytes, {len(chars)} chars)")
