"""Cuts the Japanese UI font down to the characters the game can use.

BIZ UDPGothic (SIL OFL, https://github.com/google/fonts/tree/main/ofl/bizudpgothic) is 4.6 MB
whole, too heavy for the web build. This keeps ASCII, kana, punctuation, full-width forms and the
2965 JIS level 1 kanji (nearly every Joyo kanji), and writes assets/fonts/BIZUDPGothic-subset.ttf.
If a new Japanese text uses a kanji outside that set, tests/test_game_text.gd fails: add the
character to EXTRA below and run this again.

  python3 -m venv /tmp/v && /tmp/v/bin/pip install fonttools
  /tmp/v/bin/python docs/tools/make_ja_font.py path/to/BIZUDPGothic-Regular.ttf
"""
import os
import sys

from fontTools import subset

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "fonts", "BIZUDPGothic-subset.ttf")
EXTRA = ""


def jis_level1_kanji():
    chars = []
    for lead in range(0x88, 0xA0):
        for trail in range(0x40, 0xFD):
            if trail == 0x7F:
                continue
            try:
                chars.append(bytes([lead, trail]).decode("shift_jis"))
            except UnicodeDecodeError:
                pass
    return [c for c in chars if "\u4e00" <= c <= "\u9fff"]


def main():
    src = sys.argv[1]
    text = "".join(chr(c) for c in range(0x20, 0x7F))
    text += "".join(chr(c) for c in range(0x2010, 0x2027))   # dashes, quotes, ellipsis
    text += "".join(chr(c) for c in range(0x3000, 0x3040))   # CJK punctuation
    text += "".join(chr(c) for c in range(0x3041, 0x3100))   # hiragana, katakana
    text += "".join(chr(c) for c in range(0xFF01, 0xFF9F))   # full-width forms, half-width kana
    text += "".join(jis_level1_kanji()) + EXTRA
    options = subset.Options()
    options.layout_features = ["kern", "palt", "liga"]
    options.hinting = False
    options.name_IDs = ["*"]
    options.notdef_outline = True
    font = subset.load_font(src, options)
    sub = subset.Subsetter(options)
    sub.populate(text=text)
    sub.subset(font)
    subset.save_font(font, OUT, options)
    print("wrote %s (%d bytes, %d characters)" % (os.path.relpath(OUT, ROOT), os.path.getsize(OUT), len(set(text))))


main()
