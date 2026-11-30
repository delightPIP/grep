"""윈도우(desktop/)·맥(mac/)·iOS(ios/)·안드로이드(android/) 앱 아이콘을 땅굴 두더지 픽셀 그림으로 만든다.

두더지 그림과 색은 web/ui/burrow.tsx(MOLE_PALETTE, FRAMES.up)에서 그대로 옮겼다.
16x16 격자를 정수 배로만 키워 작은 크기(트레이 16px)에서도 픽셀이 흐려지지 않게 한다.
실행: python Scripts/make-app-icons.py  (Pillow 필요)
"""
import json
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


def paint(cells: list[str], cell: int) -> Image.Image:
    """글자 격자를 한 칸에 `cell`px로 그린다. `.`은 투명."""
    base = Image.new("RGBA", (len(cells[0]), len(cells)), (0, 0, 0, 0))
    for y, row in enumerate(cells):
        for x, ch in enumerate(row):
            if ch != ".":
                base.putpixel((x, y), Image.new("RGB", (1, 1), PALETTE[ch]).getpixel((0, 0)) + (255,))
    return base.resize((base.width * cell, base.height * cell), Image.NEAREST)


def render(size: int) -> Image.Image:
    return paint(grid(), size // 16)


# 모바일(iOS·안드로이드)은 OS가 모양을 깎으므로 바탕을 가장자리까지 채운 27x27 격자를 쓴다.
# 안드로이드 적응형 아이콘 108dp를 한 칸 4dp로 나눈 크기라 밀도마다 정수 배가 된다.
FULL = 27
FULL_GROUND_FROM = 18
FULL_MOLE_TOP = 7   # 두더지 4~14행을 7~17행에 둔다(몸 아래는 땅에 묻힌다)
FULL_MOLE_LEFT = 5  # 16칸 두더지를 가운데 쯤에


def full_background() -> list[str]:
    ground = ["R" * FULL] + [("rrrRrrrr" * 4)[:FULL]] + ["r" * FULL] * (FULL - FULL_GROUND_FROM - 2)
    return ["B" * FULL] * FULL_GROUND_FROM + ground


def full_mole() -> list[str]:
    rows = [["."] * FULL for _ in range(FULL)]
    for source in range(4, 15):
        for x, ch in enumerate(MOLE_UP[source]):
            if ch != ".":
                rows[FULL_MOLE_TOP + source - 4][FULL_MOLE_LEFT + x] = ch
    return ["".join(row) for row in rows]


def full_composite() -> list[str]:
    return [
        "".join(m if m != "." else b for b, m in zip(back, front))
        for back, front in zip(full_background(), full_mole())
    ]


def write_ios(folder: Path) -> None:
    """iOS는 1024 한 장(투명 없이)만 넣으면 Xcode가 크기별로 만든다."""
    folder.mkdir(parents=True, exist_ok=True)
    # 안드로이드 런처가 보여 주는 가운데 72dp(18칸)와 같은 부분만 쓴다.
    visible = [row[4:22] for row in full_composite()[4:22]]
    big = paint(visible, 57)  # 1026px
    big.crop((1, 1, 1025, 1025)).convert("RGB").save(folder / "icon-1024.png")
    contents = {
        "images": [{"filename": "icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
        "info": {"author": "xcode", "version": 1},
    }
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8")
    catalog = folder.parent / "Contents.json"
    catalog.write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n", encoding="utf-8")


# 안드로이드 밀도별 108dp 크기의 한 칸 px.
ANDROID_DENSITIES = {"mdpi": 4, "hdpi": 6, "xhdpi": 8, "xxhdpi": 12, "xxxhdpi": 16}

ADAPTIVE_ICON = """<?xml version="1.0" encoding="utf-8"?>
<!-- 두더지 앱 아이콘. 그림은 `python Scripts/make-app-icons.py`로 만든다. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
"""


def write_android(res: Path) -> None:
    """minSdk 28이라 적응형 아이콘만 둔다. 바탕(하늘·땅)과 앞면(두더지)을 나눠 OS 모양에 맞게 깎이게 한다."""
    for density, cell in ANDROID_DENSITIES.items():
        folder = res / f"mipmap-{density}"
        folder.mkdir(parents=True, exist_ok=True)
        paint(full_background(), cell).save(folder / "ic_launcher_background.png")
        paint(full_mole(), cell).save(folder / "ic_launcher_foreground.png")
    anydpi = res / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    for name in ("ic_launcher.xml", "ic_launcher_round.xml"):
        (anydpi / name).write_text(ADAPTIVE_ICON, encoding="utf-8")


def render_padded(size: int) -> Image.Image:
    """맥 아이콘 격자처럼 둘레에 여백을 둔다(1024에서 그림 832). 64px 미만은 여백 없이 꽉 채운다."""
    if size < 64:
        return render(size)
    inner = int(size * 0.8125) // 16 * 16
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    offset = (size - inner) // 2
    canvas.paste(render(inner), (offset, offset))
    return canvas


# 맥 AppIcon: (논리 크기, 배율).
MAC_ICONS = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]


def write_mac(folder: Path) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    images = []
    for point, scale in MAC_ICONS:
        name = f"icon_{point}x{point}{'@2x' if scale == 2 else ''}.png"
        render_padded(point * scale).save(folder / name)
        images.append({"filename": name, "idiom": "mac", "scale": f"{scale}x", "size": f"{point}x{point}"})
    contents = {"images": images, "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8")
    catalog = folder.parent / "Contents.json"
    catalog.write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n", encoding="utf-8")


# 맥 메뉴 막대 아이콘. macOS가 메뉴 막대 색으로 칠하는 단색(템플릿) 그림이라 모양만 남긴다.
# `#`은 칠하는 칸, `.`은 빈칸. 눈·코는 뚫고, 손은 몸과 한 칸 띄우고, 아래 한 줄은 땅.
MENU_BAR = [
    ".....######.....",
    "....########....",
    "...##########...",
    "...##.####.##...",
    "..#####..#####..",
    "..############..",
    ".##.########.##.",
    ".##.########.##.",
    "..############..",
    "..############..",
    "................",
    "################",
]


def write_menu_bar(folder: Path) -> None:
    """1pt 한 칸으로 1x·2x를 만든다(16x12pt). 템플릿으로 표시해 밝은·어두운 메뉴 막대 모두에 맞는다."""
    folder.mkdir(parents=True, exist_ok=True)
    shape = [row.replace("#", "o") for row in MENU_BAR]
    images = []
    for scale in (1, 2):
        name = f"menubar{'@2x' if scale == 2 else ''}.png"
        image = paint(shape, scale)
        # 템플릿은 색을 버리고 투명도만 쓰므로 검정으로 칠한다.
        black = Image.new("RGBA", image.size, (0, 0, 0, 0))
        black.paste((0, 0, 0, 255), mask=image.getchannel("A"))
        black.save(folder / name)
        images.append({"filename": name, "idiom": "mac", "scale": f"{scale}x"})
    contents = {
        "images": images,
        "info": {"author": "xcode", "version": 1},
        "properties": {"template-rendering-intent": "template"},
    }
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    write_desktop(root / "desktop" / "src-tauri" / "icons")
    write_mac(root / "mac" / "App" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset")
    write_menu_bar(root / "mac" / "App" / "Resources" / "Assets.xcassets" / "MenuBarIcon.imageset")
    write_ios(root / "ios" / "App" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset")
    write_android(root / "android" / "app" / "src" / "main" / "res")


def write_desktop(here: Path) -> None:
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
    # 맥 배포는 Swift 앱(mac/)이지만 tauri 번들 폴더에 icns가 있어 같이 맞춰 둔다.
    render(512).save(here / "icon.icns")


if __name__ == "__main__":
    main()
