"""HTML 발표(발표.html)를 16쪽 PDF로 뽑는다. 영상 장은 포스터 그림으로 들어간다.

출력: grep-presentation-2026-12-01/발표.pdf (960×540 비율, 한 장에 한 쪽)
순서: build_html_deck.py가 폴더를 지우고 다시 만들므로, 그 뒤에 이 스크립트를 돌린다.
필요: Chrome 또는 Edge. 글꼴은 그 PC의 것을 쓴다(Windows면 맑은 고딕).
실행: python docs/planning/presentation-deck/build_html_pdf.py
"""
import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

DIR = Path(__file__).resolve().parent / "grep-presentation-2026-12-01"
SRC, OUT = DIR / "발표.html", DIR / "발표.pdf"

BROWSERS = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
]
browser = next((b for b in BROWSERS if os.path.exists(b)), None) or shutil.which("google-chrome") \
    or shutil.which("chromium")
if not browser:
    raise SystemExit("Chrome이나 Edge를 찾지 못했다")

h = SRC.read_text(encoding="utf-8")
# 영상은 포스터 그림으로, 스크립트·메모·키 안내는 뺀다
h = re.sub(r'<video src="[^"]+" poster="([^"]+)"[^>]*></video>',
           r'<img src="\1" style="width:100%;height:100%;object-fit:contain;display:block">', h)
h = re.sub(r"<script>.*?</script>", "", h, flags=re.S)
h = re.sub(r'<div id="(notes|hint)">.*?</div>', "", h, flags=re.S)
css = """<style>
@page{size:960px 540px;margin:0}
html,body{height:auto;overflow:visible;background:#14171C;-webkit-print-color-adjust:exact;print-color-adjust:exact}
#deck{position:static;transform:none;width:960px;height:auto}
.slide{display:block!important;position:relative;width:960px;height:540px;break-after:page}
.slide:last-child{break-after:auto}
</style>"""
h = h.replace("<head>", f'<head><base href="{DIR.as_uri()}/">', 1).replace("</head>", css + "</head>", 1)

with tempfile.TemporaryDirectory() as tmp:
    page = Path(tmp) / "print.html"
    page.write_text(h, encoding="utf-8")
    subprocess.run([browser, "--headless=new", "--disable-gpu", "--no-pdf-header-footer",
                    "--virtual-time-budget=5000", f"--print-to-pdf={OUT}", page.as_uri()],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
print(f"saved {OUT} ({OUT.stat().st_size / 1e6:.1f} MB)")
