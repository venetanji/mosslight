"""Rebuild the shared web and iOS menu font from the HUD glyph sheet.

Run from the project root with uv run --with pillow --with fonttools --with skia-pathops tools/phone_font.py.
"""
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib.removeOverlaps import removeOverlaps
from PIL import Image

sheet = Image.open("godot/game/type.png").getchannel("A")
glyphs = {".notdef": TTGlyphPen(None).glyph()}
cmap = {}
for code in range(32, 127):
    char = chr(code)
    if char.islower():
        cmap[code] = cmap[ord(char.upper())]
        continue
    offset = (code - 32) * 6
    pen = TTGlyphPen(None)
    for row in range(7):
        start = None
        for col in range(6):
            if sheet.getpixel((offset + col, row)):
                if start is None:
                    start = col
            elif start is not None:
                x, y = start * 100, (6 - row) * 100
                pen.moveTo((x, y))
                pen.lineTo((x, y + 100))
                pen.lineTo((col * 100, y + 100))
                pen.lineTo((col * 100, y))
                pen.closePath()
                start = None
    glyph = pen.glyph()
    if glyph.numberOfContours or char == " ":
        name = f"uni{code:04X}"
        glyphs[name] = glyph
        cmap[code] = name

font = FontBuilder(1000, isTTF=True)
font.setupGlyphOrder(list(glyphs))
font.setupCharacterMap(cmap)
font.setupGlyf(glyphs)
font.setupHorizontalMetrics({key: (600, getattr(g, "xMin", 0)) for key, g in glyphs.items()})
font.setupHorizontalHeader(ascent=850, descent=-150)
font.setupNameTable({"familyName": "Mosslight", "styleName": "Regular",
                     "fullName": "Mosslight Regular", "psName": "Mosslight-Regular"})
font.setupOS2(sTypoAscender=850, sTypoDescender=-150, usWinAscent=850, usWinDescent=150)
font.setupPost()
# Unite adjacent rows so subpixel text rendering cannot show hairline seams.
removeOverlaps(font.font)
font.font["head"].created = font.font["head"].modified = 3850070400
font.font.recalcTimestamp = False
font.save(Path("godot/phone/mosslight.ttf"))
