"""그렙 두더지 슬랙 이모티콘을 만든다. 그림·색은 web/ui/burrow.tsx(MOLE_PALETTE, FRAMES, SPRITES) 그대로.

128x128 투명 PNG(움직이는 것은 GIF). 20x20 격자를 한 칸 6px로 그려 가운데 둔다.
슬랙 어두운 테마에서도 보이게 그림 둘레에 밝은 테두리 한 칸을 두른다(스티커 모양).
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
    "W": "#fbfbf8",  # 스티커 테두리
    "Z": "#99a2ad",  # 졸음 z
}

FRAMES = {
    "up": ["................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....", "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmssssmmmo..", "..ohhmmmmmmhho..", ".ohhhmmMMmmhhho.", ".ommmmMMMMmmmmo.", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo..."],
    "blink": ["................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....", "...ommmmmmmmo...", "...ommmmmmmmo...", "..omoomssmoomo..", "..ommmssssmmmo..", "..ohhmmmmmmhho..", ".ohhhmmMMmmhhho.", ".ommmmMMMMmmmmo.", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo..."],
    "catch": ["................", "................", "................", ".oo..........oo.", "ohho.oooooo.ohho", "ohhoommmmmmoohho", ".ohommmmmmmmoho.", "..ohmommmmomho..", "..ommomssmommo..", "..ommmssssmmmo..", "..ommmmmmmmmmo..", "..ommmmMMmmmmo..", "..ommmMMMMmmmo..", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo..."],
    "hold": ["................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....", "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmommo..", "..ommmoooommmo..", "..ohhmowwomhho..", ".ohhhmoqqomhhho.", ".ommmmowwommmmo.", "..ommmoooommmo..", "..ommmmmmmmmmo..", "...oooooooooo..."],
    "give": ["................", "................", "................", "................", ".....oooooo.....", "....ommmmmmo....", "...ommmmmmmmo...", "...omommmmomo...", "..ommomssmomoooo", "..ommmssssmmowwo", "..ohhmmmmmmhoqqo", ".ohhhmmMMmmhowwo", ".ommmmMMMMmmoooo", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo..."],
}
MOUND = ["......rrrr......", "....rrRrrrrr....", "..rrrrrrrRrrrr..", ".rRrrrrrrrrrrRr."]
MARKS = {
    "bang": [".ooo.", ".oyo.", ".oyo.", ".oyo.", ".ooo.", ".oyo.", ".ooo."],
    "ask": [".ooo.", "oyyyo", "o.oyo", "..oyo", ".oyo.", ".ooo.", ".oyo.", ".ooo."],
    "zz": ["..ZZZZ", "....Z.", "...Z..", "..ZZZZ", "ZZZ...", ".Z....", "ZZZ..."],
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


def scene(frame=None, mark=None, rise=0):
    """rise: 흙더미 아래로 숨긴 줄 수(0이면 다 나옴). 숨긴 만큼 아래로 내리고 흙더미 위로 나온 부분만 남긴다."""
    cells = blank()
    if frame:
        mole = FRAMES[frame]
        if rise:
            # 흙더미 윗선(MOUND_Y) 아래로 내려간 부분은 그리지 않는다
            visible = [row if MOLE_Y + rise + i < MOUND_Y + 1 else "." * 16 for i, row in enumerate(mole)]
            stamp(cells, visible, MOLE_X, MOLE_Y + rise)
        else:
            stamp(cells, mole, MOLE_X, MOLE_Y)
    stamp(cells, MOUND, MOLE_X, MOUND_Y)
    if mark:
        stamp(cells, MARKS[mark], 14 if mark == "zz" else 15, 1)
    return cells


def outline(cells):
    """그림 바깥 빈칸 중 그림에 닿는 칸(8방향)을 밝은 테두리로."""
    out = [row[:] for row in cells]
    for y in range(GRID):
        for x in range(GRID):
            if cells[y][x] != ".":
                continue
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < GRID and 0 <= nx < GRID and cells[ny][nx] not in (".", "W"):
                        out[y][x] = "W"
    return out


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
    """여러 프레임을 같은 만큼 옮겨 그림 묶음을 세로 가운데에 둔다(테두리 1칸 여유)."""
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
    paint(outline(cells)).save(OUT / f"{name}.png")


def animated(name, steps):
    """steps: [(scene kwargs, ms)]."""
    cellses = [scene(**kw) for kw, _ in steps]
    dy = bounds_shift(cellses)
    imgs = [paint(outline(shift(c, dy))) for c in cellses]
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

# 한눈에 보기(밝은·어두운 바탕)
names = sorted(p.name for p in OUT.iterdir() if p.suffix in (".png", ".gif") and not p.name.startswith("_"))
sheet = Image.new("RGBA", (len(names) * 140 + 10, 300), (255, 255, 255, 255))
sheet.paste((26, 29, 33, 255), (0, 150, sheet.width, 300))
for i, n in enumerate(names):
    im = Image.open(OUT / n).convert("RGBA")
    sheet.alpha_composite(im, (10 + i * 140, 11))
    sheet.alpha_composite(im, (10 + i * 140, 161))
sheet.save(OUT / "_preview.png")
for n in names:
    print(n, (OUT / n).stat().st_size)
