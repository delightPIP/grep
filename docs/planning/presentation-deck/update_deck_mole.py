"""발표 덱을 2026-12-01 새 대본(원태담 페르소나, 홍보 영상 먼저) 순서로 고치고 두더지를 넣는다.

입력: 같은 폴더의 grep-presentation-2026-12-01.pptx(13장, PR #358 상태)
출력: 같은 파일을 덮어쓴다(15장: 본편 10장 + 질문 + 부록 4장)
두더지 그림: Scripts/make-slack-emoji.py가 만든 128px 그림을 5배(nearest)로 키워 넣는다.
실행: python docs/planning/presentation-deck/update_deck_mole.py  (python-pptx, Pillow 필요)
"""
import copy
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageSequence
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.oxml.ns import qn
from pptx.util import Pt

ROOT = Path(__file__).resolve().parents[3]
DECK = Path(__file__).resolve().parent / "grep-presentation-2026-12-01.pptx"
TMP = Path(tempfile.mkdtemp(prefix="grep-deck-"))

BG, BG0, CARD, LINE = "14171C", "0B0D10", "1C2027", "2E343D"
INK, MUTED, GREEN, BLUE, AMBER = "E7E9EC", "99A2AD", "7FE0A3", "86C8FF", "F2C86B"
SANS, MONO = "Malgun Gothic", "Consolas"

# ---------- 두더지 그림 ----------
subprocess.run([sys.executable, str(ROOT / "Scripts/make-slack-emoji.py"), str(TMP / "raw")], check=True,
               stdout=subprocess.DEVNULL)


def mole(name, scale=5):
    """투명 여백을 잘라 내고 nearest로 키운다. GIF는 모든 장면을 같은 틀로 자른다."""
    src = TMP / "raw" / name
    out = TMP / f"big-{name}"
    im = Image.open(src)
    if name.endswith(".gif"):
        # Keynote는 팔레트(P) 그대로 키운 GIF를 그리지 못해 RGBA로 바꿔 다시 저장한다
        frames = [f.convert("RGBA") for f in ImageSequence.Iterator(im)]
        box = None
        for f in frames:
            b = f.getchannel("A").getbbox()
            if b:
                box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
        box = (box[0] - 2, box[1] - 2, box[2] + 2, box[3] + 2)
        durs = [f.info.get("duration", im.info.get("duration", 100)) for f in ImageSequence.Iterator(Image.open(src))]
        big = [f.crop(box).resize(((box[2] - box[0]) * scale, (box[3] - box[1]) * scale), Image.NEAREST) for f in frames]
        big[0].save(out, save_all=True, append_images=big[1:], duration=durs, loop=0, disposal=2)
    else:
        im = im.convert("RGBA")
        b = im.getchannel("A").getbbox()
        im = im.crop((b[0] - 2, b[1] - 2, b[2] + 2, b[3] + 2))
        im.resize((im.width * scale, im.height * scale), Image.NEAREST).save(out)
    return out


# ---------- 그리기 도구 ----------
def font(run, name, size, color, bold=False):
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = RGBColor.from_string(color)
    rpr = run._r.get_or_add_rPr()
    for tag in ("a:latin", "a:ea", "a:cs"):
        el = rpr.find(qn(tag))
        if el is None:
            el = rpr.makeelement(qn(tag), {})
            rpr.append(el)
        el.set("typeface", name)


def text(slide, x, y, w, h, paras, size=13, color=INK, bold=False, face=SANS, align="l", anchor="t", spacing=None,
         name=None):
    """paras: 문자열, 또는 문단 목록. 문단은 문자열이거나 (글, 색, 굵게, 크기, 글꼴) 조각 목록."""
    tb = slide.shapes.add_textbox(Pt(x), Pt(y), Pt(w), Pt(h))
    if name:
        tb.name = name
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
    tf.vertical_anchor = {"t": MSO_ANCHOR.TOP, "m": MSO_ANCHOR.MIDDLE, "b": MSO_ANCHOR.BOTTOM}[anchor]
    if isinstance(paras, str):
        paras = [paras]
    for i, para in enumerate(paras):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = {"l": PP_ALIGN.LEFT, "c": PP_ALIGN.CENTER, "r": PP_ALIGN.RIGHT}[align]
        if spacing:
            p.line_spacing = spacing
        if i and isinstance(paras, list) and spacing:
            p.space_before = Pt(4)
        pieces = [(para,)] if isinstance(para, str) else para
        for piece in pieces:
            t, c, b, s, f = (list(piece) + [None] * 5)[:5]
            r = p.add_run()
            r.text = t
            font(r, f or face, s or size, c or color, bold if b is None else b)
    return tb


def box(slide, x, y, w, h, fill=CARD, line=LINE, lw=0.75, radius=0.05, shape=MSO_SHAPE.ROUNDED_RECTANGLE, name=None):
    sp = slide.shapes.add_shape(shape, Pt(x), Pt(y), Pt(w), Pt(h))
    if name:
        sp.name = name
    if shape == MSO_SHAPE.ROUNDED_RECTANGLE:
        sp.adjustments[0] = radius
    sp.fill.solid()
    sp.fill.fore_color.rgb = RGBColor.from_string(fill)
    if line:
        sp.line.color.rgb = RGBColor.from_string(line)
        sp.line.width = Pt(lw)
    else:
        sp.line.fill.background()
    sp.shadow.inherit = False
    return sp


def chip(slide, x, y, label, color, w=None, ink=BG0):
    w = w or (18 + sum(11.5 if ord(c) > 0x2000 else 6.8 for c in label))
    box(slide, x, y, w, 20, fill=color, line=None, radius=0.5)
    text(slide, x, y, w, 20, label, size=11, color=ink, bold=True, face=MONO, align="c", anchor="m")
    return w


def pic(slide, path, x, y, w, name=None):
    p = slide.shapes.add_picture(str(path), Pt(x), Pt(y), width=Pt(w))
    if name:
        p.name = name
    return p


def clear(slide):
    for sh in list(slide.shapes):
        sh._element.getparent().remove(sh._element)


def shape(slide, name):
    for sh in slide.shapes:
        if sh.name == name:
            return sh
    raise KeyError(name)


def set_text(sh, value):
    """첫 문단 첫 조각의 모양을 살려 글만 바꾼다."""
    tf = sh.text_frame
    p0 = tf.paragraphs[0]
    for p in tf.paragraphs[1:]:
        p._p.getparent().remove(p._p)
    runs = p0.runs
    runs[0].text = value
    for r in runs[1:]:
        r._r.getparent().remove(r._r)


def set_bg(slide, color):
    bg = slide.background.fill
    bg.solid()
    bg.fore_color.rgb = RGBColor.from_string(color)


def header(slide, prompt, title, size=30):
    text(slide, 64, 64, 600, 21, [[("그렙 ~ $ ", GREEN), (prompt, BLUE)]], size=14, face=MONO, name="prompt")
    text(slide, 64, 93, 760, 40, title, size=size, bold=True, name="title")


def footer(slide, note, page, page_color=MUTED):
    if note:
        text(slide, 64, 490, 725, 18, note, size=12, color=MUTED, name="footnote")
    text(slide, 796, 490, 100, 18, page, size=12, color=page_color, face=MONO, align="r", name="page")


def notes(slide, body):
    slide.notes_slide.notes_text_frame.text = body


def new_slide(prs):
    s = prs.slides.add_slide(prs.slide_layouts[0])
    for ph in list(s.placeholders):
        ph._element.getparent().remove(ph._element)
    set_bg(s, BG)
    return s


# ---------- 덱 고치기 ----------
prs = Presentation(DECK)
old = list(prs.slides)
s1, s2, s3, s4, howto, promo, diff, limits, team, close, qa, app1, app2 = old

M = {n: mole(n) for n in ["grep-mole.png", "grep-sweat.png", "grep-hmm.png", "grep-doc.png", "grep-wink.png",
                          "grep-wow.png", "grep-here.png", "grep-cool.png", "grep-yay.png", "grep-dizzy.png", "grep-blink.gif",
                          "grep-hooray.gif"]}

# 1 표지
set_text(shape(s1, "Text 5"), "우리 주변의 문제를 풀고 싶은 팀 Unwrap · 김태인(PO) · 박기석(개발) · 2026-12-01")
text(s1, 64, 340, 560, 22, "웹 · 데스크톱 · 모바일, 저장해 둔 자료를 한곳에서 꺼낸다", size=15, color=MUTED)
pic(s1, M["grep-blink.gif"], 640, 150, 230, name="mole-cover")
notes(s1, "[표지 ── 0:00 (약 17초)]\n"
      "안녕하세요, 우리 주변의 문제를 풀고 싶은 팀 Unwrap입니다.\n"
      "저희는 웹, 데스크톱, 모바일에서 필요한 자료를 저장하고 다시 찾을 때의 문제를 풀기 위해 그렙을 만들었습니다.")

# 2 공감: 다들 이런 경험 있으신가요? (새 장)
relate = new_slide(prs)
header(relate, "경험", "다들 이런 경험 있으신가요?")
rw = (832 - 2 * 12) / 3
for i in range(3):
    box(relate, 64 + i * (rw + 12), 150, rw, 236, line=AMBER if i == 2 else LINE, lw=1.5 if i == 2 else 0.75,
        name=f"scene-{i + 1}")
x0 = 64 + 16
text(relate, x0, 166, rw - 32, 18, "01 일단 저장", size=12, color=GREEN, face=MONO)
text(relate, x0, 192, rw - 32, 44, "괜찮은 프롬프트를 보면 여기저기 넣어 둔다", size=15, bold=True, spacing=1.15)
places = [["인스타그램 DM", "카카오톡 나와의 채팅"], ["메모장", "옵시디언"]]
for r, row in enumerate(places):
    cx = x0
    for label in row:
        cx += chip(relate, cx, 254 + r * 28, label, LINE, ink=INK) + 8
x1 = 64 + rw + 12 + 16
text(relate, x1, 166, rw - 32, 18, "02 언젠가", size=12, color=GREEN, face=MONO)
text(relate, x1, 200, rw - 32, 70, ["“나중에 언젠가는", "봐야지”"], size=22, color=AMBER, bold=True, spacing=1.15)
text(relate, x1, 290, rw - 32, 44, "하고 쌓아 둔 자료들", size=14, color=MUTED)
x2 = 64 + 2 * (rw + 12) + 16
text(relate, x2, 166, rw - 32, 18, "03 다시 찾을 때", size=12, color=AMBER, face=MONO)
text(relate, x2, 200, rw - 32, 70, "“분명 저장해 뒀는데…”", size=20, bold=True, spacing=1.15)
text(relate, x2, 250, rw - 32, 40, "가 보니 마구 섞여 있는 파일들", size=14, color=MUTED, spacing=1.15)
pic(relate, M["grep-dizzy.png"], x2 + rw - 32 - 84, 296, 84, name="mole-dizzy")
text(relate, 64, 408, 832, 28, [[("저장은 했는데, ", INK), ("결국 다시 꺼내 보지 못한 자료들", AMBER)]], size=17, bold=True,
     name="key")
footer(relate, "", "2 / 11")
notes(relate, "[공감 ── 약 50초]\n"
      "다들 이런 경험 있으신가요?\n"
      "인스타그램을 보다가 괜찮은 프롬프트를 발견해서 DM이나 카카오톡 나와의 채팅방에 저장해 두거나, "
      "메모장이나 옵시디언 같은 곳에 자료를 넣어 두었지만 결국 다시 꺼내 보지 못한 경험.\n"
      "나중에 언젠가는 봐야지 하고 저장해 둔 자료들.\n"
      "분명 저장해 뒀던 것 같은데, 찾으려고 저장해 둔 곳에 가 보니 마구 섞여 있는 파일들.\n"
      "이런 경험은 정말 많은 사람들이 겪고 있는 문제입니다.")

# 2 문제: 원태담 씨의 하루
set_text(shape(s2, "title"), "집에서 저장했는데, 회사에선 손에 없다")
cards = [
    ("01 맥북 · 밤", "캡처하고, 링크와 강의 영상을 저장해 둔다", "😀 좋은 자료다"),
    ("02 Windows · 낮", "며칠 전 본 자료가 회사 노트북엔 없다", "🤔 어디 뒀더라"),
    ("03 검색 기록", "뒤지면 나올 것 같지만 번거롭다", "😩 귀찮다"),
    ("04 다시 검색", "같은 검색어로 처음부터 다시 찾는다", "😕 그냥 하자"),
    ("05 맥북 · 밤", "저장한 건 최신순 한참 뒤, 내용도 달랐다", "😞 아깝다"),
]
names = [("Text 5", "Text 6", "Text 7"), ("Text 9", "Text 10", "Text 11"), ("Text 13", "Text 14", "Text 15"),
         ("Text 17", "Text 18", "Text 19"), ("Text 21", "Text 22", "Text 23")]
for (h, b, m), (nh, nb, nm) in zip(cards, names):
    set_text(shape(s2, nh), h)
    set_text(shape(s2, nb), b)
    set_text(shape(s2, nm), m)
set_text(shape(s2, "key"), "저장한 자료는 기기마다 흩어지고, 결국 다시 검색한다")
shape(s2, "key").width = Pt(700)
set_text(shape(s2, "footnote"), "가상 인물 원태담(막 취업한 개발자, 집은 맥북 · 회사는 Windows)의 하루. 인터뷰로 확인하지 않은 가설이다")
pic(s2, M["grep-sweat.png"], 806, 330, 90, name="mole-sweat")
notes(s2, "[문제 ── 약 60초]\n"
      "페르소나 원태담 씨는 막 취업한 개발자입니다. 집에서는 맥북을 쓰지만, 회사에서는 Windows 노트북을 받았습니다.\n"
      "태담 씨는 퇴근 후에도 맥북으로 개발 자료를 찾아보고, 좋은 자료는 캡처하거나 링크로 저장하고, 나중에 볼 강의 영상도 모아 둡니다.\n"
      "출근해서 일하다가 며칠 전에 본 자료가 떠올랐는데, 회사 Windows 노트북에는 그 자료가 없습니다.\n"
      "검색 기록을 뒤지면 나올 것도 같지만 너무 번거롭습니다. 결국 저장한 자료를 찾는 대신 같은 검색어로 처음부터 다시 찾습니다.\n"
      "퇴근 후 맥북에서 저장해 둔 자료를 찾아보니, 이미 최신순으로 한참 뒤에 밀려 있었고, 회사에서 새로 찾은 자료와는 내용도 조금 달랐습니다.")

# 3 근거
pic(s3, M["grep-hmm.png"], 830, 400, 66, name="mole-hmm")
notes(s3, "[근거 ── 약 35초]\n"
      "저희 팀이 받은 설문에는 12명이 참여해 주셨습니다.\n"
      "이 중 절반인 6명이 지난 4주 동안 저장해 둔 걸 모르고 또 찾거나 또 저장한 적이 두 번 이상 있었습니다.\n"
      "검색해서 바로 찾는다는 사람은 2명뿐이었습니다.\n"
      "못 찾은 8건 중 7건은 비슷한 자료를 새로 찾아서 해결했습니다.\n"
      "그리고 저장할 때는 당장 쓰려고 하기보다, 언젠가 필요할 것 같아서 저장하는 사람이 많았습니다.")

# 4 해결
set_text(shape(s4, "title"), "담고, 찾고, 고르고, 넘긴다")
pic(s4, M["grep-doc.png"], 826, 60, 70, name="mole-doc")
notes(s4, "[해결 ── 약 18초]\n"
      "그래서 저희 팀 Unwrap은 그렙을 만들었습니다. 그렙의 기능은 네 가지입니다. 담고, 찾고, 고르고, 넘깁니다.\n"
      "원태담 씨 회사의 디자이너와 개발자의 하루를 보여 드리겠습니다.\n"
      "[다음 장: 홍보 영상]")

# 5 홍보 영상 (원래 6장)
notes(promo, "[홍보 영상 ── 1:35]\n"
      "[넘기면 영상이 바로 시작된다. 자막이 있으니 말은 얹지 않아도 된다]\n"
      "[영상이 끝나면 바로 다음 장]")

# 6 고르는 건 사용자 (새 장)
pick = new_slide(prs)
header(pick, "고르기", "AI는 정리만, 고르는 건 나")
steps = [
    ("grep-doc.png", "나", BLUE, "1 담기", "나중에 쓸 것 같은 자료를 분류 없이 담기만 한다"),
    ("grep-wink.png", "그렙 · AI", GREEN, "2 정리", "요약과 태그를 붙여 다시 모을 수 있게 한다"),
    ("grep-wow.png", "나", BLUE, "3 고르기", "요약과 태그를 보고 이제 쓸 자료를 고른다"),
    ("grep-here.png", "나", BLUE, "4 넘기기", "고른 자료를 글 하나로 복사해 내가 쓰는 AI에 붙인다"),
]
cw, gap = 199, 12
for i, (img, who, col, name, desc) in enumerate(steps):
    x = 64 + i * (cw + gap)
    box(pick, x, 150, cw, 240, line=col if who != "나" else LINE, lw=1.5 if who != "나" else 0.75,
        name=f"step-{i + 1}")
    pic(pick, M[img], x + (cw - 96) / 2, 164, 96)
    chip(pick, x + 16, 268, who, col)
    text(pick, x + 16, 296, cw - 32, 26, name, size=18, bold=True)
    text(pick, x + 16, 326, cw - 32, 56, desc, size=13, color=MUTED, spacing=1.15)
text(pick, 64, 408, 832, 28, [[("AI는 요약과 태그로 정리만 하고, ", INK), ("무엇을 읽힐지는 내가 고른다", AMBER)]],
     size=17, bold=True, name="key")
footer(pick, "요약과 태그는 서버가 AI로 만들고, 화면과 넘길 글에 AI가 만든 것으로 표시한다(정책 ARC-002, ARC-004)", "6 / 10")
notes(pick, "[고르는 건 사용자 ── 약 30초]\n"
      "그렙에서 AI는 정리만 하고, 고르는 건 사용자입니다.\n"
      "사용자는 나중에 쓸 것 같은 자료를 편하게 담기만 하면 되고, 그렙이 요약과 태그를 붙여 다시 모을 수 있게 정리해 줍니다.\n"
      "사용자는 그 요약과 태그를 보며 이제 쓸 자료를 고르고, 고른 자료를 자신이 쓰는 AI에게 넘깁니다.\n"
      "사용법 영상으로 보여 드리겠습니다.\n"
      "[다음 장: 사용법 영상]")

# 7 사용법 영상 (원래 5장)
notes(howto, "[사용법 영상 ── 0:48]\n"
      "[넘기면 영상이 바로 시작된다. 영상 아래 설명 줄이 있으니 말은 얹지 않아도 된다]\n"
      "[영상이 끝나면 바로 다음 장]")

# 8 팀 소개 (새 장)
crew = new_slide(prs)
header(crew, "팀", "PO, 개발자, Claude, 그리고 그렙")
members = [
    ("PO", BLUE, "태인", "김태인", "문제를 좁히고, 서비스 동작과 문구를 정책으로 정한다"),
    ("개발", AMBER, "기석", "박기석", "판단은 Swift 공유 코어에 두고, 다섯 플랫폼을 만든다"),
    ("AI", "D97757", "C", "Claude", "문서를 근거로 코드와 문서를 쓰고, 검토하고, 기록을 남긴다"),
    ("마스코트", GREEN, None, "그렙 두더지", "자료를 담아 두었다가, 고르면 AI에 건네준다"),
]
for i, (role, col, initial, name, desc) in enumerate(members):
    x = 64 + i * (cw + gap)
    box(crew, x, 150, cw, 260, line=col if initial is None else LINE, lw=1.5 if initial is None else 0.75,
        name=f"member-{i + 1}")
    if initial:
        box(crew, x + (cw - 88) / 2, 170, 88, 88, fill=col, line=None, shape=MSO_SHAPE.OVAL)
        text(crew, x + (cw - 88) / 2, 170, 88, 88, initial, size=24 if len(initial) > 1 else 34, color=BG0, bold=True,
             align="c", anchor="m")
    else:
        pic(crew, M["grep-yay.png"], x + (cw - 110) / 2, 158, 110, name="mole-crew")
    chip(crew, x + 16, 280, role, col)
    text(crew, x + 16, 308, cw - 32, 28, name, size=20, bold=True)
    text(crew, x + 16, 340, cw - 32, 60, desc, size=13, color=MUTED, spacing=1.15)
footer(crew, "그렙 두더지는 웹 땅굴 화면과 데스크톱 앱에서 자료를 받아 준다", "8 / 10")
notes(crew, "[팀 소개 ── 약 7초]\n"
      "저희 팀은 PO인 저, 개발자 기석 님, 그리고 Claude와 그렙입니다.")

# 9 일하는 방식 (원래 9장을 다시 그림)
clear(team)
header(team, "일하는 방식", "속도의 비결은 문서였다")
stats = [("200", "커밋"), ("189", "병합한 PR"), ("32", "서비스 정책"), ("27", "설계 결정(ADR)"), ("156", "AI 활용 기록")]
sw = 158.4
for i, (num, label) in enumerate(stats):
    x = 64 + i * (sw + 10)
    box(team, x, 147.5, sw, 62.5, name=f"stat-{i + 1}")
    text(team, x + 14, 154.5, sw - 28, 31, num, size=22, color=GREEN, bold=True, face=MONO)
    text(team, x + 14, 186, sw - 28, 18, label, size=11, color=MUTED)
flow = [
    ("PO", BLUE, "정책을 먼저 빠르게 남긴다. 서비스 동작·값·문구가 문서에 있다"),
    ("개발", AMBER, "문서를 기준으로 설계하고, 고칠 내용을 기록으로 쌓는다"),
    ("PO", BLUE, "개발 기록에 맞춰 AI가 검토할 문서를 주기적으로 고친다"),
    ("PO · AI", GREEN, "오류가 의심되면 AI에게 설명해 문서로 정리하고, 수정을 요청한다"),
    ("개발", AMBER, "그 기준으로 고치고, 다른 운영체제까지 한꺼번에 해결한다"),
]
fw = (832 - 4 * 10) / 5
for i, (who, col, desc) in enumerate(flow):
    x = 64 + i * (fw + 10)
    box(team, x, 224, fw, 160, name=f"flow-{i + 1}")
    text(team, x + 14, 238, 24, 20, str(i + 1), size=16, color=col, bold=True, face=MONO)
    chip(team, x + 36, 238, who, col)
    text(team, x + 14, 270, fw - 28, 108, desc, size=13, spacing=1.2)
box(team, 64, 398, 740, 30, name="core-line")
text(team, 80, 398, 720, 30, [[("웹 · Windows · 맥 · iOS · Android", BLUE), ("가 Swift 공유 코어 하나를 쓴다", INK)]],
     size=13, anchor="m")
pic(team, M["grep-doc.png"], 826, 380, 70, name="mole-doc")
footer(team, "2026-11-24 ~ 12-01 아침, main 기준", "9 / 10")
notes(team, "[일하는 방식 ── 약 56초]\n"
      "저희는 프로젝트 기간 동안 커밋 약 200개를 쌓고 PR 189개를 머지했고, 웹, Windows, 맥, 모바일이 함께 쓰는 공유 코어를 만들었습니다.\n"
      "속도의 비결은 문서였습니다. PO인 제가 정책을 먼저 빠르게 남기면, 개발자는 그 문서를 기준으로 설계하고 고칠 내용을 기록으로 쌓았습니다.\n"
      "저는 그 개발 기록에 맞춰 AI가 검토할 문서를 주기적으로 갱신했습니다.\n"
      "문제나 오류가 의심되면 상황을 AI에게 자세히 설명해 문서로 정리하고, 그 문서로 수정 요청을 보냈습니다.\n"
      "개발자는 그 기준으로 고치면서 다른 운영체제에 같은 문제가 없는지도 살펴 한꺼번에 해결했습니다.\n"
      "※ 숫자는 2026-12-01 아침 main 기준")

# 10 마무리
for nm in ("Text 2", "Text 3"):
    shape(close, nm).width = Pt(560)
pic(close, M["grep-hooray.gif"], 650, 150, 240, name="mole-hooray")
notes(close, "[마무리 ── 약 14초]\n"
      "정리하면, 그렙은 저장해 둔 자료 중 AI가 읽을 것을 내가 골라서 어느 AI에든 넘기게 합니다.\n"
      "지금 화면의 주소로 바로 써 보실 수 있습니다.\n"
      "감사합니다.\n"
      "[다음 장(질문)으로 넘기고 질문 시간으로]")

# 11 질문: 두더지가 묻는다
clear(qa)
header(qa, "질문", "궁금하실 것 같은 질문들", size=22)
questions = [
    ("PO", BLUE, "링크를 AI에 바로 붙이거나, AI 프로젝트 기능에 올리면 되지 않나요?"),
    ("PO", BLUE, "왜 터미널 느낌의 화면인가요? 개발자가 아니어도 쓸 수 있나요?"),
    ("개발", GREEN, "두 명이 7일 만에 다섯 플랫폼을 어떻게 만들었나요?"),
    ("개발", GREEN, "자료 요약은 어떤 AI로 만들고, 비용은 얼마나 드나요?"),
]
for i, (who, col, q) in enumerate(questions):
    y = 140 + i * 78
    box(qa, 64, y, 590, 66, name=f"question-{i + 1}")
    chip(qa, 82, y + 23, who, col, w=48)
    text(qa, 144, y, 494, 66, q, size=16, bold=True, anchor="m")
bubble = box(qa, 690, 132, 206, 64, fill=AMBER, line=None, shape=MSO_SHAPE.ROUNDED_RECTANGULAR_CALLOUT,
             name="mole-bubble")
bubble.adjustments[0] = -0.1
bubble.adjustments[1] = 0.85
text(qa, 690, 132, 206, 64, "궁금한 거 있으세요?", size=17, color=BG0, bold=True, align="c", anchor="m")
pic(qa, M["grep-blink.gif"], 708, 222, 180, name="mole-qa")
footer(qa, "부록: 1 구조와 기술 스택 · 2 개발 흐름 · 3 다른 서비스와 차이 · 4 확인한 것과 모르는 것", "")
notes(qa, "[질문 시간 3분] 이 화면을 띄운 채 질문을 받는다. 질문이 없으면 PO 질문 1번부터 직접 꺼낸다.\n"
      "여는 말: 궁금하실 것 같은 질문을 네 개 뽑아 봤습니다. 다른 질문도 편하게 해 주세요.\n"
      "답변 대본은 발표 대본 파일의 \"질문 시간\" 절에 있다. 부록 1·2는 개발 질문, 부록 3·4는 다른 서비스와 차이·근거를 물을 때 띄운다.")

# 부록: 원래 7·8장을 부록 3·4로
set_text(shape(diff, "page"), "부록 3")
set_text(shape(limits, "page"), "부록 4")
set_text(shape(diff, "prompt"), "그렙 ~ $ 부록 차이")
set_text(shape(limits, "prompt"), "그렙 ~ $ 부록 한계")
notes(diff, "[부록 3 — 다른 서비스와 뭐가 다르냐고 물으면 띄운다]\n"
      "자료를 모아 AI에 넘기는 서비스는 이미 있습니다. 차이는 누가 고르느냐입니다.\n"
      "AI 메모리 서비스나 저장 앱의 AI 연결은 AI가 보관함 전체를 검색해서 읽습니다.\n"
      "그렙에서는 AI가 읽을 자료를 사용자가 직접 고릅니다. 연결 설정도, 요금제 조건도 없이 지금 쓰는 AI 입력창에 바로 붙입니다.\n"
      "약점도 압니다. 저장하는 곳이 하나 더 늘고, 이미 다른 앱에 쌓아 둔 자료는 아직 못 가져옵니다.")
notes(limits, "[부록 4 — 설문 12명으로 충분하냐, 근거를 물으면 띄운다]\n"
      "확인한 건 설문 숫자와, 이 흐름이 실제로 끝까지 돌아간다는 것입니다.\n"
      "AI에 넘기는 순간이 문제라는 것, 넘기면 결과가 나아진다는 것은 아직 추론입니다.\n"
      "사람들이 직접 고르기를 원하는지는 모릅니다.")
for s in (app1, app2, diff, limits):
    pic(s, M["grep-cool.png"], 846, 54, 50, name="mole-cool")

# 순서: 본편 10장 → 질문 → 부록 4장
order = [s1, relate, s2, s3, s4, promo, pick, howto, crew, team, close, qa, app1, app2, diff, limits]
lst = prs.slides._sldIdLst
els = {s.part: el for s, el in zip(prs.slides, list(lst))}
for el in list(lst):
    lst.remove(el)
for s in order:
    lst.append(els[s.part])

# 본편 쪽 번호: 공감 장이 들어가 11장이 됐다. 덱 안 순서대로 "n / 11"
import re
for pos, s in enumerate(order[:11], 1):
    for sh in s.shapes:
        if sh.has_text_frame and re.fullmatch(r"\d+ / 1[01]", sh.text_frame.text.strip()):
            set_text(sh, f"{pos} / 11")

prs.save(DECK)
print(f"saved {DECK} ({len(order)} slides)")
