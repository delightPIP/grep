"""데스크톱 앱 아이콘을 땅굴 두더지 픽셀 그림으로 만든다.

두더지 그림과 색은 web/ui/burrow.tsx(MOLE_PALETTE, FRAMES.up)에서 그대로 옮겼다.
16x16 격자를 정수 배로만 키워 작은 크기(트레이 16px)에서도 픽셀이 흐려지지 않게 한다.
실행: python desktop/src-tauri/icons/make-icons.py  (Pillow 필요)
"""
from pathlib import Path

from PIL import Image

# burrow.tsx MOLE_PALETTE 중 쓰는 색과 바탕색.
PALETTE = {
    "M": "#4a4460", "R": "#6a4228", "h": "#f5c9a3", "m": "#6c6585", "o": "#16120f",
    "r": "#8a5a3a", "s": "#f2a0a8",
    "B": "#f2c86b",  # 바탕(MOLE_PALETTE y). 밝은·어두운 작업 표시줄 모두에서 두더지 테두리가 보이게
}

# burrow.tsx FRAMES.up. 땅 위로 나온 두더지.
MOLE_UP = [
    "................", "................", "................", "................",
    ".....oooooo.....", "....ommmmmmo....", "...ommmmmmmmo...", "...omommmmomo...",
    "..ommomssmommo..", "..ommmssssmmmo..", "..ohhmmmmmmhho..", ".ohhhmmMMmmhhho.",
    ".ommmmMMMMmmmmo.", "..ommmmmmmmmmo..", "..ommmmmmmmmmo..", "...oooooooooo...",
]

# 모서리를 깎은 노란 바탕. 아래 세 줄은 땅(땅굴 화면의 갈색 띠).
TILE = [
    "..BBBBBBBBBBBB..",
    ".BBBBBBBBBBBBBB.",
    *["BBBBBBBBBBBBBBBB"] * 11,
    "RRRRRRRRRRRRRRRR",
    ".rrRrrrrRrrrrRr.",
    "..rrrrrrrrrrrr..",
]

# 두더지를 두 줄 올려 머리가 바탕 위쪽에 오게 하고, 몸 아래는 땅에 묻힌다.
MOLE_SHIFT = 2
GROUND_FROM = 13


def grid() -> list[str]:
    rows = [list(row) for row in TILE]
    for y in range(GROUND_FROM):
        source = y + MOLE_SHIFT
        if source >= len(MOLE_UP):
            continue
        for x, ch in enumerate(MOLE_UP[source]):
            if ch != ".":
                rows[y][x] = ch
    return ["".join(row) for row in rows]


def render(size: int) -> Image.Image:
    cells = grid()
    base = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(cells):
        for x, ch in enumerate(row):
            if ch != ".":
                base.putpixel((x, y), Image.new("RGB", (1, 1), PALETTE[ch]).getpixel((0, 0)) + (255,))
    return base.resize((size, size), Image.NEAREST)


def main() -> None:
    here = Path(__file__).parent
    render(32).save(here / "32x32.png")
    render(128).save(here / "128x128.png")
    render(256).save(here / "128x128@2x.png")
    render(512).save(here / "icon.png")
    # 크기마다 직접 그린 그림을 넣어 윈도우가 흐리게 줄이지 않게 한다(16의 배수만).
    sizes = [16, 32, 48, 64, 128, 256]
    render(256).save(
        here / "icon.ico",
        sizes=[(s, s) for s in sizes],
        append_images=[render(s) for s in sizes[:-1]],
    )
    # 맥은 Swift 네이티브 앱(mac/)을 쓰지만 tauri 번들 설정이 같이 읽으므로 맞춰 둔다.
    render(512).save(here / "icon.icns")


if __name__ == "__main__":
    main()
