#!/usr/bin/env python3
"""Build SGC Console, the SGC bar's console font: Share Tech Mono's letters
and figures with the Nerd Font icons the bar's widgets draw.

The bar hands its widgets one font family for their labels and icons alike.
Share Tech Mono has no icons, so without this the icons come from whatever
font fontconfig falls back to, and the shell's optical centring (OpticalGlyph)
can only centre what Qt measures correctly in that font: with some (VictorMono
Nerd Font Mono, for one) the icons ride high in their panels. One font with
both keeps the clock in Share Tech Mono and takes the icons from JetBrains
Mono Nerd Font, which Omarchy ships and which measures true.

Licensing: Share Tech Mono is OFL-1.1 with the Reserved Font Name "Share", so
the result carries its own name; JetBrains Mono Nerd Font is OFL-1.1 too. See
fonts/OFL-SGCConsole.txt.

Usage: build_sgc_font.py [SHARE_TECH_MONO.ttf] [NERD_FONT.ttf] [OUT.ttf]
Needs fontTools (pip install fonttools).
"""
import os
import sys

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._c_m_a_p import CmapSubtable

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "fonts", "ShareTechMono-Regular.ttf")
ICONS = sys.argv[2] if len(sys.argv) > 2 else "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Regular.ttf"
OUT = sys.argv[3] if len(sys.argv) > 3 else os.path.join(HERE, "..", "fonts", "SGCConsole-Regular.ttf")

FAMILY = "SGC Console"
PS_NAME = "SGCConsole-Regular"

# Where Nerd Fonts puts icons: both private use areas, and the symbol blocks
# some icons (power, bolt, heart) are encoded in. Only codepoints Share Tech
# Mono lacks are taken, so its own letters and symbols always win.
RANGES = [
    (0x2300, 0x23FF),   # miscellaneous technical (power symbols)
    (0x2600, 0x27BF),   # miscellaneous symbols, dingbats
    (0x2B00, 0x2BFF),   # miscellaneous symbols and arrows
    (0xE000, 0xF8FF),   # private use area
    (0xF0000, 0xFFFFD), # supplementary private use area A
]

base = TTFont(BASE)
icons = TTFont(ICONS)
assert base["head"].unitsPerEm == icons["head"].unitsPerEm, "fonts need the same units per em"

base_cmap = base.getBestCmap()
icon_cmap = icons.getBestCmap()
wanted = sorted(cp for cp in icon_cmap
                if any(lo <= cp <= hi for lo, hi in RANGES) and cp not in base_cmap)

icon_glyphs = icons.getGlyphSet()
order = list(base.getGlyphOrder())
taken = set(order)
glyf = base["glyf"]
hmtx = base["hmtx"]
new_name_for = {}   # icon font glyph name -> name in the new font
added = {}          # codepoint -> glyph name

for cp in wanted:
    src = icon_cmap[cp]
    name = new_name_for.get(src)
    if name is None:
        name = "nf.%s" % src
        while name in taken:
            name += "_"
        # Composites are decomposed, so every new glyph is a plain outline
        # with no references into the icon font.
        recording = DecomposingRecordingPen(icon_glyphs)
        icon_glyphs[src].draw(recording)
        pen = TTGlyphPen(None)
        recording.replay(pen)
        glyph = pen.glyph()
        glyph.recalcBounds(None)
        glyf.glyphs[name] = glyph
        advance = icons["hmtx"][src][0]
        hmtx.metrics[name] = (advance, getattr(glyph, "xMin", 0) if glyph.numberOfContours else 0)
        order.append(name)
        taken.add(name)
        new_name_for[src] = name
    added[cp] = name

base.setGlyphOrder(order)
glyf.glyphOrder = order

# cmap: BMP icons join the format 4 tables; everything, supplementary-plane
# icons included, goes in format 12 tables (format 4 stops at U+FFFF).
full = dict(base_cmap)
full.update(added)
bmp_added = {cp: n for cp, n in added.items() if cp <= 0xFFFF}
tables = []
for t in base["cmap"].tables:
    if t.format == 4:
        t.cmap.update(bmp_added)
    if t.format != 12:
        tables.append(t)
for platform, encoding in ((0, 4), (3, 10)):
    t = CmapSubtable.newSubtable(12)
    t.platformID, t.platEncID, t.language = platform, encoding, 0
    t.cmap = dict(full)
    tables.append(t)
base["cmap"].tables = tables

os2 = base["OS/2"]
os2.recalcUnicodeRanges(base)
os2.usFirstCharIndex = min(min(full), 0xFFFF)
os2.usLastCharIndex = min(max(full), 0xFFFF)

names = base["name"]
copyright_text = (
    "Copyright (c) 2012, Carrois Type Design, Ralph du Carrois (post@carrois.com www.carrois.com), "
    "with Reserved Font Name 'Share'. Icons from JetBrains Mono Nerd Font: Copyright 2020 The JetBrains "
    "Mono Project Authors; icon glyphs (c) their respective authors, collected by Nerd Fonts."
)
for rec in list(names.names):
    if rec.nameID in (16, 17, 18, 21, 22):
        names.names.remove(rec)
for name_id, value in (
    (0, copyright_text),
    (1, FAMILY),
    (2, "Regular"),
    (3, "1.000;%s" % PS_NAME),
    (4, "%s Regular" % FAMILY),
    (5, "Version 1.000"),
    (6, PS_NAME),
    (10, "Console font for the stargate-sg1 extras' SGC bar: Share Tech Mono with Nerd Font icons."),
    (13, "This Font Software is licensed under the SIL Open Font License, Version 1.1."),
    (14, "https://openfontlicense.org"),
):
    names.setName(value, name_id, 3, 1, 0x409)
    names.setName(value, name_id, 1, 0, 0)
# A trademark line naming the original family does not belong on a renamed
# derivative.
names.names = [r for r in names.names if r.nameID != 7]

# Device metrics tables index glyphs by number and would no longer match.
for tag in ("hdmx", "LTSH", "VDMX"):
    if tag in base:
        del base[tag]

base.save(OUT)
print("wrote %s: %d glyphs, %d icon codepoints added" % (OUT, len(order), len(added)))
