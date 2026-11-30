"""그렙 두더지 슬랙 이모티콘을 만든다. 그림·색은 web/ui/burrow.tsx(MOLE_PALETTE, FRAMES, SPRITES) 그대로.

128x128 투명 PNG(움직이는 것은 GIF). 20x20 격자를 한 칸 6px로 그려 가운데 둔다.
표정은 두더지 얼굴 칸(눈·눈썹·볼)만 바꿔 그린다(FACES). 감정 표시(느낌표, 하트 등)는 MARKS.
실행: python Scripts/make-slack-emoji.py  (Pillow 필요. 결과는 docs/planning/slack-emoji/)
"""
import sys
from pathlib import Path

from PIL import Image

OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "docs/planning/slack-emoji"
OUT.mkdir(parents=True, exist_ok=True)

PALETTE = {
    "M": "#4a4460", "R": "#6a4228", "h": "#f5c9a3", "m": "#6c6585", "o": "#16120f", "q": "#99a2ad",
    "r": "#8a5a3a", "s": "#f2a0a8", "w": "#fbfbf8", "y": "#f2c86b",
    "Z": "#99a2ad",  # 졸음 z
    "X": "#e0533d",  # 하트·화남 표시·꽃가루
    "b": "#7cc4f0",  # 눈물·식은땀·꽃가루
    "g": "#7fcf8a",  # 꽃가루
    "p": "#f07a8a",  # 볼 빨개짐
}

FRAMES = {
    "up": ["................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....", "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmssssmmmo..", "..ohhmmmmmmhho..", ".ohhhmmMMmmhhho.", ".ommmmMMMMmmmmo.", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo..."],
    "blink": ["................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....", "...ommmmmmmmo...", "...ommmmmmmmo...", "..omoomssmoomo..", "..ommmssssmmmo..", "..ohhmmmmmmhho..", ".ohhhmmMMmmhhho.", ".ommmmMMMMmmmmo.", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo..."],
    "catch": ["................", "................", "................", ".oo..........oo.", "ohho.oooooo.ohho", "ohhoommmmmmoohho", ".ohommmmmmmmoho.", "..ohmommmmomho..", "..ommomssmommo..", "..ommmssssmmmo..", "..ommmmmmmmmmo..", "..ommmmMMmmmmo..", "..ommmMMMMmmmo..", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo..."],
    "hold": ["................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....", "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmoooommmo..", "..ohhmowwomhho..", ".ohhhmoqqomhhho.", ".ommmmowwommmmo.", "..ommmoooommmo..", "..ommmmmmmmmmo..", "...oooooooooo..."],
    "give": ["................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....", "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmomoooo", "..ommmssssmmowwo", "..ohhmmmmmmhoqqo", ".ohhhmmMMmmhowwo", ".ommmmMMMMmmoooo", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo..."],
}
MOUND = ["......rrrr......", "....rrRrrrrr....", "..rrrrrrrRrrrr..", ".rRrrrrrrrrrrRr."]
# 감정 표시: (그림, 격자 x, 격자 y)
MARKS = {
    "bang": ([".ooo.", ".oyo.", ".oyo.", ".oyo.", ".ooo.", ".oyo.", ".ooo."], 15, 1),
    "ask": ([".ooo.", "oyyyo", "o.oyo", "..oyo", ".oyo.", ".ooo.", ".oyo.", ".ooo."], 15, 1),
    "zz": (["..ZZZZ", "....Z.", "...Z..", "..ZZZZ", "ZZZ...", ".Z....", "ZZZ..."], 14, 1),
    "heart": (["XX.XX", "XXXXX", "XXXXX", ".XXX.", "..X.."], 15, 1),
    "anger": ([".X.X.", "XX.XX", ".....", "XX.XX", ".X.X."], 15, 2),
    "sweat": (["..b", ".bb", "bbb", "bbb", ".b."], 15, 4),
    "sparkle": ([".y.", "yyy", ".y."], 16, 2),
    "confetti": ([
        "X...b....y....g...X.",
        "..g....X.....b...y..",
        "y..................b",
        "....................",
        "b..................g",
        "....................",
        ".X................y.",
    ], 0, 0),
    "rain": (["..qqq.", ".qqqqq", "qqqqqq", ".b..b.", "b..b.."], 14, 0),
    "dizzy": ([
        ".y.......y.......y.",
        "yyy.....yyy.....yyy",
        ".y.......y.......y.",
    ], 0, 1),
}

# 표정: 두더지(16x16) 칸 좌표 → 바꿀 색. 기본 눈은 (5,7)(5,8)(10,7)(10,8).
NO_EYES = {(5, 7): "m", (5, 8): "m", (10, 7): "m", (10, 8): "m"}
SMILE = {**NO_EYES, (5, 7): "o", (4, 8): "o", (6, 8): "o", (10, 7): "o", (9, 8): "o", (11, 8): "o"}
BLUSH = {(3, 9): "p", (4, 9): "p", (11, 9): "p", (12, 9): "p"}
FACES = {
    "smile": SMILE,
    "love": {**SMILE, **BLUSH},
    "cry": {(4, 9): "b", (4, 10): "b", (11, 9): "b", (11, 10): "b"},          # blink 위에
    "tear1": {(4, 9): "b", (11, 9): "b"},
    "tear3": {(4, 9): "b", (4, 10): "b", (4, 11): "b", (11, 9): "b", (11, 10): "b", (11, 11): "b"},
    "angry": {(4, 6): "o", (11, 6): "o"},
    "worried": {(6, 6): "o", (9, 6): "o"},
    "sad": {**NO_EYES, (5, 8): "o", (10, 8): "o", (6, 6): "o", (9, 6): "o"},
    "cool": {**{(x, 7): "o" for x in range(3, 13)}, (4, 8): "o", (5, 8): "o", (6, 8): "o",
             (9, 8): "o", (10, 8): "o", (11, 8): "o", (4, 7): "q", (9, 7): "q"},
    "dizzy": {**NO_EYES, (4, 6): "o", (6, 6): "o", (5, 7): "o", (4, 8): "o", (6, 8): "o",
              (9, 6): "o", (11, 6): "o", (10, 7): "o", (9, 8): "o", (11, 8): "o"},
    "omg": {(5, 6): "o", (10, 6): "o", (7, 10): "o", (8, 10): "o"},
    "wink": {(5, 7): "m", (5, 8): "o", (4, 8): "o"},
}

GRID = 20
CELL = 6
MOLE_X, MOLE_Y = 2, 2      # 16x16 두더지를 둘 자리
MOUND_Y = 16               # 흙더미 4줄(두더지 아랫몸을 덮는다)


def blank():
    return [["."] * GRID for _ in range(GRID)]


def stamp(cells, sprite, x0, y0):
    for y, row in enumerate(sprite):
        for x, ch in enumerate(row):
            gx, gy = x0 + x, y0 + y
            if ch != "." and 0 <= gx < GRID and 0 <= gy < GRID:
                cells[gy][gx] = ch


def scene(frame=None, mark=None, rise=0, face=None):
    """rise: 흙더미 아래로 숨긴 줄 수(0이면 다 나옴). 숨긴 만큼 아래로 내리고 흙더미 위로 나온 부분만 남긴다."""
    cells = blank()
    if frame:
        mole = [list(row) for row in FRAMES[frame]]
        for (x, y), ch in (FACES[face] if face else {}).items():
            mole[y][x] = ch
        mole = ["".join(row) for row in mole]
        if rise:
            # 흙더미 윗선(MOUND_Y) 아래로 내려간 부분은 그리지 않는다
            visible = [row if MOLE_Y + rise + i < MOUND_Y + 1 else "." * 16 for i, row in enumerate(mole)]
            stamp(cells, visible, MOLE_X, MOLE_Y + rise)
        else:
            stamp(cells, mole, MOLE_X, MOLE_Y)
    stamp(cells, MOUND, MOLE_X, MOUND_Y)
    if mark:
        sprite, x0, y0 = MARKS[mark]
        stamp(cells, sprite, x0, y0)
    return cells


def paint(cells):
    img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    off = (128 - GRID * CELL) // 2
    for y, row in enumerate(cells):
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            c = tuple(int(PALETTE[ch][i:i + 2], 16) for i in (1, 3, 5)) + (255,)
            px, py = off + x * CELL, off + y * CELL
            img.paste(c, (px, py, px + CELL, py + CELL))
    return img


def bounds_shift(frames_cells):
    """여러 프레임을 같은 만큼 옮겨 그림 묶음을 세로 가운데에 둔다."""
    rows = [y for cells in frames_cells for y in range(GRID) if any(ch != "." for ch in cells[y])]
    top, bottom = min(rows), max(rows)
    want_top = (GRID - (bottom - top + 1)) // 2
    return want_top - top


def shift(cells, dy):
    out = blank()
    for y in range(GRID):
        ny = y + dy
        if 0 <= ny < GRID:
            out[ny] = cells[y][:]
    return out


def still(name, **kw):
    cells = scene(**kw)
    cells = shift(cells, bounds_shift([cells]))
    paint(cells).save(OUT / f"{name}.png")


def animated(name, steps):
    """steps: [(scene kwargs, ms)]."""
    cellses = [scene(**kw) for kw, _ in steps]
    dy = bounds_shift(cellses)
    imgs = [paint(shift(c, dy)) for c in cellses]
    # GIF 투명: 팔레트로 바꾸고 빈 칸을 투명색으로
    frames = []
    for im in imgs:
        alpha = im.getchannel("A")
        p = im.convert("RGB").convert("P", palette=Image.ADAPTIVE, colors=255)
        mask = Image.eval(alpha, lambda a: 255 if a < 128 else 0)
        p.paste(255, mask)
        frames.append(p)
    frames[0].save(
        OUT / f"{name}.gif", save_all=True, append_images=frames[1:],
        duration=[ms for _, ms in steps], loop=0, transparency=255, disposal=2,
    )


still("grep-mole", frame="up")
still("grep-yay", frame="catch")
still("grep-doc", frame="hold")
still("grep-here", frame="give")
still("grep-wow", frame="up", mark="bang")
still("grep-hmm", frame="up", mark="ask")
still("grep-sleep", frame="blink", mark="zz")
still("grep-hide", frame=None)
still("grep-smile", frame="up", face="smile")
still("grep-love", frame="up", face="love", mark="heart")
still("grep-wink", frame="up", face="wink", mark="sparkle")
still("grep-cool", frame="up", face="cool")
still("grep-party", frame="catch", mark="confetti")
still("grep-omg", frame="up", face="omg")
still("grep-sweat", frame="up", face="worried", mark="sweat")
still("grep-sad", frame="up", face="sad", mark="rain")
still("grep-cry", frame="blink", face="cry")
still("grep-angry", frame="up", face="angry", mark="anger")
still("grep-dizzy", frame="up", face="dizzy", mark="dizzy")

animated("grep-blink", [({"frame": "up"}, 1600), ({"frame": "blink"}, 160), ({"frame": "up"}, 260), ({"frame": "blink"}, 160)])
animated("grep-peek", [
    ({"frame": None}, 700),
    ({"frame": "up", "rise": 8}, 120),
    ({"frame": "up", "rise": 4}, 120),
    ({"frame": "up"}, 900),
    ({"frame": "blink"}, 150),
    ({"frame": "up"}, 700),
    ({"frame": "up", "rise": 4}, 120),
    ({"frame": "up", "rise": 8}, 120),
])
animated("grep-hooray", [({"frame": "catch"}, 300), ({"frame": "up"}, 300)])
animated("grep-sob", [({"frame": "blink", "face": "tear1"}, 220), ({"frame": "blink", "face": "cry"}, 220), ({"frame": "blink", "face": "tear3"}, 220)])
animated("grep-angry-shake", [({"frame": "up", "face": "angry", "mark": "anger"}, 90), ({"frame": "up", "face": "angry"}, 90)])

# 한눈에 보기(밝은·어두운 바탕)
names = sorted(p.name for p in OUT.iterdir() if p.suffix in (".png", ".gif") and not p.name.startswith("_"))
PER_ROW = 8
lines = (len(names) + PER_ROW - 1) // PER_ROW
sheet = Image.new("RGBA", (PER_ROW * 140 + 10, lines * 300), (255, 255, 255, 255))
for line in range(lines):
    sheet.paste((26, 29, 33, 255), (0, line * 300 + 150, sheet.width, line * 300 + 300))
for i, n in enumerate(names):
    im = Image.open(OUT / n).convert("RGBA")
    x, top = 10 + (i % PER_ROW) * 140, (i // PER_ROW) * 300
    sheet.alpha_composite(im, (x, top + 11))
    sheet.alpha_composite(im, (x, top + 161))
sheet.save(OUT / "_preview.png")
for n in names:
    print(n, (OUT / n).stat().st_size)
