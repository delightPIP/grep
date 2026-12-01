"""발표 덱을 HTML 폴더 하나로 만든다. 폴더째 옮기면 영상까지 바로 재생된다.

출력: 같은 폴더의 grep-presentation-2026-12-01/ (발표.html, videos/영상 두 개, images/그림, 사용법.txt)
      인터넷·글꼴 설치 없이 발표.html을 Chrome·Edge로 연다
재료: docs/planning/promo-video/*.mp4(add_video_sfx.py로 효과음을 입힌다), Scripts/make-slack-emoji.py(두더지), 같은 폴더 PPTX 안의 화면 캡처
내용은 update_deck_mole.py로 고친 PPTX 16장과 같다.
실행: python docs/planning/presentation-deck/build_html_deck.py  (Pillow 필요)
"""
import json
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
import shutil

DIR = HERE / "grep-presentation-2026-12-01"
shutil.rmtree(DIR, ignore_errors=True)
(DIR / "videos").mkdir(parents=True)
(DIR / "images").mkdir()
OUT = DIR / "발표.html"
TMP = Path(tempfile.mkdtemp(prefix="grep-html-"))

subprocess.run([sys.executable, str(ROOT / "Scripts/make-slack-emoji.py"), str(TMP)], check=True,
               stdout=subprocess.DEVNULL)


def mole(name):
    if not (DIR / "images" / name).exists():
        shutil.copy(TMP / name, DIR / "images" / name)
    return f"images/{name}"


with zipfile.ZipFile(HERE / "grep-presentation-2026-12-01.pptx") as z:
    for src, dst in [("image-4-1.png", "web-screen.png"), ("image-5-1.png", "howto-poster.png"),
                     ("image-6-1.png", "promo-poster.png")]:
        (DIR / "images" / dst).write_bytes(z.read(f"ppt/media/{src}"))
shot, poster_howto, poster_promo = "images/web-screen.png", "images/howto-poster.png", "images/promo-poster.png"
# 원본 영상에 효과음을 입혀 videos/에 바로 쓴다
subprocess.run([sys.executable, str(HERE / "add_video_sfx.py"), str(DIR / "videos")], check=True)


def m(name, cls="", style=""):
    return f'<img class="px {cls}" style="{style}" src="{mole(name)}" alt="">'


def head(prompt, title, size=30):
    return (f'<p class="prompt"><span class="g">그렙 ~ $ </span>{prompt}</p>'
            f'<h2 style="font-size:{size}px">{title}</h2>')


def foot(note, page):
    return f'<div class="foot"><span>{note}</span><span class="mono">{page}</span></div>'


def chip(label, color, ink="#0B0D10"):
    return f'<span class="chip" style="background:{color};color:{ink}">{label}</span>'


GREEN, BLUE, AMBER, LINE, CLAUDE = "#7FE0A3", "#86C8FF", "#F2C86B", "#2E343D", "#D97757"

slides = []  # (html, notes, kind)


def add(body, notes, cls="", kind=""):
    slides.append((f'<section class="slide {cls}" data-kind="{kind}">{body}</section>', notes))


# 1 표지
add(f'''
<p class="prompt"><span class="g">그렙 ~ $ </span>도움말</p>
<h1 class="cover">그렙</h1>
<p class="tag">저장해 둔 자료를 골라, 어느 AI에든 넘긴다</p>
<p class="verbs">담기 <i>→</i> 찾기 <i>→</i> 고르기 <i>→</i> 넘기기</p>
<p class="muted" style="font-size:15px;margin-top:22px">웹 · 데스크톱 · 모바일, 저장해 둔 자료를 한곳에서 꺼낸다</p>
<p class="byline"><b></b>우리 주변의 문제를 풀고 싶은 팀 Unwrap · 김태인(PO) · 박기석(개발) · 2026-12-01</p>
{m("grep-blink.gif", style="position:absolute;left:640px;top:140px;width:230px")}
''', """[표지 ── 0:00~0:17]
안녕하세요, 우리 주변의 문제를 풀고 싶은 팀 Unwrap입니다.
저희는 웹, 데스크톱, 모바일에서 필요한 자료를 저장하고 다시 찾을 때의 문제를 풀기 위해 그렙을 만들었습니다.""",
    cls="dark0")

# 2 공감
add(f'''
{head("경험", "다들 이런 경험 있으신가요?")}
<div class="row3">
  <div class="card"><p class="k">01 일단 저장</p>
    <p class="b16">괜찮은 프롬프트를 보면 여기저기 넣어 둔다</p>
    <p class="chips">{chip("인스타그램 DM", LINE, "#E7E9EC")}{chip("카카오톡 나와의 채팅", LINE, "#E7E9EC")}
    {chip("메모장", LINE, "#E7E9EC")}{chip("옵시디언", LINE, "#E7E9EC")}</p></div>
  <div class="card"><p class="k">02 언젠가</p>
    <p class="quote" style="color:{AMBER}">“나중에 언젠가는<br>봐야지”</p>
    <p class="muted">하고 쌓아 둔 자료들</p></div>
  <div class="card hot"><p class="k" style="color:{AMBER}">03 다시 찾을 때</p>
    <p class="quote" style="font-size:20px">“분명 저장해 뒀는데…”</p>
    <p class="muted">가 보니 마구 섞여 있는 파일들</p>
    {m("grep-dizzy.png", style="position:absolute;right:16px;bottom:12px;width:84px")}</div>
</div>
<p class="key">저장은 했는데, <em>결국 다시 꺼내 보지 못한 자료들</em></p>
{foot("", "2 / 11")}
''', """[공감 ── 0:17~0:54]
다들 이런 경험 있으신가요?
인스타그램을 보다가 괜찮은 프롬프트를 발견해서 DM이나 카카오톡 나와의 채팅방에 저장해 두거나, 메모장이나 옵시디언 같은 곳에 자료를 넣어 두었지만 결국 다시 꺼내 보지 못한 경험.
나중에 언젠가는 봐야지 하고 저장해 둔 자료들.
분명 저장해 뒀던 것 같은데, 찾으려고 저장해 둔 곳에 가 보니 마구 섞여 있는 파일들.
이런 경험은 정말 많은 사람들이 겪고 있는 문제입니다.""")

# 3 문제
day = [("01 맥북 · 밤", "캡처하고, 링크와 강의 영상을 저장해 둔다", "😀 좋은 자료다", ""),
       ("02 Windows · 낮", "며칠 전 본 자료가 회사 노트북엔 없다", "🤔 어디 뒀더라", ""),
       ("03 검색 기록", "뒤지면 나올 것 같지만 번거롭다", "😩 귀찮다", ""),
       ("04 다시 검색", "같은 검색어로 처음부터 다시 찾는다", "😕 그냥 하자", "hot"),
       ("05 맥북 · 밤", "저장한 건 최신순 한참 뒤, 내용도 달랐다", "😞 아깝다", "hot")]
cards = "".join(f'<div class="card {c}"><p class="k">{h}</p><p class="b13">{b}</p><p class="mood">{e}</p></div>'
                for h, b, e, c in day)
add(f'''
{head("문제", "집에서 저장했는데, 회사에선 손에 없다")}
<div class="row5">{cards}</div>
<p class="key" style="margin-top:22px">저장한 자료는 기기마다 흩어지고, 결국 다시 검색한다</p>
{m("grep-sweat.png", style="position:absolute;right:64px;top:328px;width:90px")}
{foot("가상 인물 원태담(막 취업한 개발자, 집은 맥북 · 회사는 Windows)의 하루. 인터뷰로 확인하지 않은 가설이다", "3 / 11")}
''', """[문제 ── 0:54~1:54]
페르소나 원태담 씨는 막 취업한 개발자입니다. 집에서는 맥북을 쓰지만, 회사에서는 Windows 노트북을 받았습니다.
태담 씨는 퇴근 후에도 맥북으로 개발 자료를 찾아보고, 좋은 자료는 캡처하거나 링크로 저장하고, 나중에 볼 강의 영상도 모아 둡니다.
출근해서 일하다가 며칠 전에 본 자료가 떠올랐는데, 회사 Windows 노트북에는 그 자료가 없습니다.
[줄일 때] 검색 기록을 뒤지면 나올 것도 같지만 너무 번거롭습니다.
결국 저장한 자료를 찾는 대신 같은 검색어로 처음부터 다시 찾습니다.
퇴근 후 맥북에서 저장해 둔 자료를 찾아보니, 이미 최신순으로 한참 뒤에 밀려 있었고, 회사에서 새로 찾은 자료와는 내용도 조금 달랐습니다.""")

# 4 근거
add(f'''
{head("근거", "설문 12명이 보여 준 것")}
<div class="cols2">
  <div><p class="k">문제를 뒷받침하는 숫자</p>
    <div class="stat"><b class="mono" style="color:{GREEN}">6/12</b><span>지난 4주, 저장해 둔 걸 모르고 또 찾거나 또 저장한 적이 2번 이상</span></div>
    <div class="stat"><b class="mono" style="color:{GREEN}">2/12</b><span>“검색하면 대체로 바로 찾는다”에 동의 (비동의 6명)</span></div></div>
  <div><p class="k" style="color:{AMBER}">불리한 숫자도 먼저</p>
    <div class="stat"><b class="mono" style="color:{AMBER}">7/8</b><span>못 찾은 8건 중 7건은 비슷한 자료를 새로 찾아 해결</span></div>
    <div class="stat"><b class="mono" style="color:{AMBER}">0/12</b><span>“곧 작업에 쓰려고” 저장한 사람 (“언젠가 쓸 것 같아서” 8명)</span></div></div>
</div>
<p class="conclusion">언젠가 쓸 것 같아서 저장해 두지만, 결국 다시 찾거나 비슷한 자료를 새로 찾아야 한다</p>
{m("grep-hmm.png", style="position:absolute;right:64px;top:398px;width:66px")}
{foot("설문 응답 12명(2026-11-25 마감). 경력 1년 미만 7명, AI 도구 사용은 묻지 않음. 비율로 일반화하지 않는다", "4 / 11")}
''', """[근거 ── 1:54~2:29]
저희 팀이 받은 설문에는 12명이 참여해 주셨습니다.
이 중 절반인 6명이 지난 4주 동안 저장해 둔 걸 모르고 또 찾거나 또 저장한 적이 두 번 이상 있었습니다.
검색해서 바로 찾는다는 사람은 2명뿐이었습니다.
못 찾은 8건 중 7건은 비슷한 자료를 새로 찾아서 해결했습니다.
그리고 저장할 때는 당장 쓰려고 하기보다, 언젠가 필요할 것 같아서 저장하는 사람이 많았습니다.""")

# 5 해결
steps4 = [("담기", "붙여 넣기, 끌어다 놓기, 휴대폰 공유. 분류는 묻지 않고 요약은 알아서"),
          ("찾기", "주제어 하나로. 같은 링크를 또 담으면 “이미 저장됨”"),
          ("고르기", "AI가 읽을 자료를 번호로 내가 직접 고른다"),
          ("넘기기", "제목·출처·저장 시각·요약을 붙인 글로 복사해 어느 AI에든 붙인다")]
add(f'''
{head("해결", "담고, 찾고, 고르고, 넘긴다")}
{m("grep-doc.png", style="position:absolute;right:64px;top:58px;width:70px")}
<div class="solve">
  <div>{"".join(f'<div class="step"><b>{a}</b><span>{b}</span></div>' for a, b in steps4)}</div>
  <img class="shot" src="{shot}" alt="그렙 웹 화면">
</div>
{foot("웹 · Windows · 맥 · iOS · Android, 한 계정 한 보관함. 화면은 웹(터미널 느낌의 화면이고, 진짜 명령줄 도구는 아니다)", "5 / 11")}
''', """[해결 ── 2:29~2:47]
그래서 저희 팀 Unwrap은 그렙을 만들었습니다. 그렙의 기능은 네 가지입니다. 담고, 찾고, 고르고, 넘깁니다.
원태담 씨 회사의 디자이너와 개발자의 하루를 보여 드리겠습니다.
[다음 장: 홍보 영상]""")

# 6 홍보 영상
add(f'<video src="videos/grep-promo.mp4" poster="{poster_promo}" playsinline preload="auto"></video>',
    """[홍보 영상 ── 2:47~4:24, 영상 1:35]
넘기면 바로 재생된다. 자막이 있으니 말은 얹지 않아도 된다. 끝나면 마지막 장면에서 멈추니 바로 다음 장으로.""",
    cls="video", kind="video")

# 7 고르는 건 사용자
pick = [("grep-doc.png", "나", BLUE, "1 담기", "나중에 쓸 것 같은 자료를 분류 없이 담기만 한다"),
        ("grep-wink.png", "그렙 · AI", GREEN, "2 정리", "요약과 태그를 붙여 다시 모을 수 있게 한다"),
        ("grep-wow.png", "나", BLUE, "3 고르기", "요약과 태그를 보고 이제 쓸 자료를 고른다"),
        ("grep-here.png", "나", BLUE, "4 넘기기", "고른 자료를 글 하나로 복사해 내가 쓰는 AI에 붙인다")]
add(f'''
{head("고르기", "AI는 정리만, 고르는 건 나")}
<div class="row4">{"".join(
    f'<div class="card {"ai" if w != "나" else ""}">{m(i, style="display:block;margin:2px auto 8px;width:96px")}'
    f'{chip(w, c)}<p class="b18">{n}</p><p class="muted b13">{d}</p></div>' for i, w, c, n, d in pick)}</div>
<p class="key">AI는 요약과 태그로 정리만 하고, <em>무엇을 읽힐지는 내가 고른다</em></p>
{foot("요약과 태그는 서버가 AI로 만들고, 화면과 넘길 글에 AI가 만든 것으로 표시한다(정책 ARC-002, ARC-004)", "7 / 11")}
''', """[고르는 건 사용자 ── 4:24~4:54]
그렙에서 AI는 정리만 하고, 고르는 건 사용자입니다.
사용자는 나중에 쓸 것 같은 자료를 편하게 담기만 하면 되고, 그렙이 요약과 태그를 붙여 다시 모을 수 있게 정리해 줍니다.
사용자는 그 요약과 태그를 보며 이제 쓸 자료를 고르고, 고른 자료를 자신이 쓰는 AI에게 넘깁니다.
사용법 영상으로 보여 드리겠습니다.""")

# 8 사용법 영상
add(f'<video src="videos/grep-howto.mp4" poster="{poster_howto}" playsinline preload="auto"></video>',
    """[사용법 영상 ── 4:54~5:44, 영상 0:48]
넘기면 바로 재생된다. 영상 아래 설명 줄이 있으니 말은 얹지 않아도 된다. 끝나면 바로 다음 장으로.""",
    cls="video", kind="video")

# 9 팀 소개
crew = [("PO", BLUE, "태인", "김태인", "문제를 좁히고, 서비스 동작과 문구를 정책으로 정한다"),
        ("개발", AMBER, "기석", "박기석", "판단은 Swift 공유 코어에 두고, 다섯 플랫폼을 만든다"),
        ("AI", CLAUDE, "C", "Claude", "문서를 근거로 코드와 문서를 쓰고, 검토하고, 기록을 남긴다"),
        ("마스코트", GREEN, None, "그렙 두더지", "자료를 담아 두었다가, 고르면 AI에 건네준다")]
add(f'''
{head("팀", "PO, 개발자, Claude, 그리고 그렙")}
<div class="row4 team">{"".join(
    f'<div class="card {"ai" if i is None else ""}">'
    + (f'<div class="avatar" style="background:{c};font-size:{24 if len(i) > 1 else 34}px">{i}</div>' if i else
       m("grep-yay.png", style="display:block;margin:0 auto 10px;width:110px"))
    + f'{chip(r, c)}<p class="b20">{n}</p><p class="muted b13">{d}</p></div>' for r, c, i, n, d in crew)}</div>
{foot("그렙 두더지는 웹 땅굴 화면과 데스크톱 앱에서 자료를 받아 준다", "9 / 11")}
''', """[팀 소개 ── 5:44~5:51]
저희 팀은 PO인 저, 개발자 기석 님, 그리고 Claude와 그렙입니다.""")

# 10 일하는 방식
stats = [("200", "커밋"), ("189", "병합한 PR"), ("32", "서비스 정책"), ("27", "설계 결정(ADR)"), ("156", "AI 활용 기록")]
flow = [("PO", BLUE, "정책을 먼저 빠르게 남긴다. 서비스 동작·값·문구가 문서에 있다"),
        ("개발", AMBER, "문서를 기준으로 설계하고, 고칠 내용을 기록으로 쌓는다"),
        ("PO", BLUE, "개발 기록에 맞춰 AI가 검토할 문서를 주기적으로 고친다"),
        ("PO · AI", GREEN, "오류가 의심되면 AI에게 설명해 문서로 정리하고, 수정을 요청한다"),
        ("개발", AMBER, "그 기준으로 고치고, 다른 운영체제까지 한꺼번에 해결한다")]
add(f'''
{head("일하는 방식", "속도의 비결은 문서였다")}
<div class="row5 stats">{"".join(f'<div class="card"><b class="mono">{a}</b><span>{b}</span></div>' for a, b in stats)}</div>
<div class="row5 flow">{"".join(
    f'<div class="card"><p><b class="mono" style="color:{c}">{k + 1}</b> {chip(w, c)}</p><p class="b13">{d}</p></div>'
    for k, (w, c, d) in enumerate(flow))}</div>
<p class="coreline"><span style="color:{BLUE}">웹 · Windows · 맥 · iOS · Android</span>가 Swift 공유 코어 하나를 쓴다</p>
{m("grep-doc.png", style="position:absolute;right:64px;top:380px;width:70px")}
{foot("2026-11-24 ~ 12-01 아침, main 기준", "10 / 11")}
''', """[일하는 방식 ── 5:51~6:47]
저희는 프로젝트 기간 동안 커밋 약 200개를 쌓고 PR 189개를 머지했고, 웹, Windows, 맥, 모바일이 함께 쓰는 공유 코어를 만들었습니다.
속도의 비결은 문서였습니다. PO인 제가 정책을 먼저 빠르게 남기면, 개발자는 그 문서를 기준으로 설계하고 고칠 내용을 기록으로 쌓았습니다.
[줄일 때] 저는 그 개발 기록에 맞춰 AI가 검토할 문서를 주기적으로 갱신했습니다.
문제나 오류가 의심되면 상황을 AI에게 자세히 설명해 문서로 정리하고, 그 문서로 수정 요청을 보냈습니다.
개발자는 그 기준으로 고치면서 다른 운영체제에 같은 문제가 없는지도 살펴 한꺼번에 해결했습니다.""")

# 11 마무리
add(f'''
<p class="prompt" style="margin-top:100px;color:#0B3D24"><span>그렙 ~ $ </span>넘기기</p>
<h1 class="end">AI가 무엇을 읽을지,<br>내가 고른다.</h1>
<p class="endline url">써 보기 <b class="mono">grep-l7kv.onrender.com</b></p>
<p class="endline">출시한다면 먼저 볼 것: 한 주에 넘기기를 한 날이 하루 이상인 사용자 수</p>
{m("grep-hooray.gif", style="position:absolute;left:650px;top:150px;width:240px")}
<div class="foot"><span></span><span class="mono" style="color:#0B3D24">11 / 11</span></div>
''', """[마무리 ── 6:47~7:01]
정리하면, 그렙은 저장해 둔 자료 중 AI가 읽을 것을 내가 골라서 어느 AI에든 넘기게 합니다.
지금 화면의 주소로 바로 써 보실 수 있습니다.
감사합니다.
[다음 장(질문)으로 넘기고 질문 시간으로]""", cls="green")

# 12 질문
qs = [("PO", BLUE, "링크를 AI에 바로 붙이거나, AI 프로젝트 기능에 올리면 되지 않나요?"),
      ("PO", BLUE, "왜 터미널 느낌의 화면인가요? 개발자가 아니어도 쓸 수 있나요?"),
      ("개발", GREEN, "두 명이 7일 만에 다섯 플랫폼을 어떻게 만들었나요?"),
      ("개발", GREEN, "자료 요약은 어떤 AI로 만들고, 비용은 얼마나 드나요?")]
add(f'''
{head("질문", "궁금하실 것 같은 질문들", size=22)}
<div class="qa">
  <div>{"".join(f'<div class="q">{chip(w, c)}<span>{q}</span></div>' for w, c, q in qs)}</div>
  <div class="ask"><p class="bubble">궁금한 거 있으세요?</p>{m("grep-blink.gif", style="width:180px")}</div>
</div>
{foot("부록: 1 구조와 기술 스택 · 2 개발 흐름 · 3 다른 서비스와 차이 · 4 확인한 것과 모르는 것", "")}
''', """[질문 시간 3분] 이 화면을 띄운 채 질문을 받는다. 질문이 없으면 PO 질문 1번부터 직접 꺼낸다.
여는 말: 궁금하실 것 같은 질문을 네 개 뽑아 봤습니다. 다른 질문도 편하게 해 주세요.
Q1 [PO] 공개 링크 한두 개를 AI 하나에 넣을 때는 지금 방식이 더 낫습니다. 그렙이 필요한 건 흩어진 자료 여러 건, AI가 못 여는 PDF·이미지, 같은 자료를 여러 대화·여러 AI에 되풀이할 때입니다. 프로젝트 기능은 그 AI 안에서만, 그렙은 어디에든.
Q2 [PO] 찾기·고르기·넘기기 세 동사로 끝나서 한 줄 명령이 짧습니다. 넘기는 곳도 글로 시키는 AI 입력창입니다. 비개발자가 반길지는 아직 검증 못 했고, 그래서 한글 명령, 명령 버튼, 안내 문구를 넣었습니다.
Q3 [개발] 판단은 Swift 공유 코어 하나, 플랫폼은 화면만. 웹은 Wasm, iOS·맥·Android는 네이티브, Windows는 웹을 띄우는 Tauri 셸. 문서 구조를 먼저 깔고 CI가 어긋남을 막습니다. → 부록 1·2
Q4 [개발] 서버에서 소형 LLM(Gemini Flash 무료 등급)이라 지금 0원. 소형 모델로 사용자 1,000명 월 50달러 안팎 추정. 요약이 실패하면 제목과 출처만 넘깁니다.
부록 3: 다른 서비스와 차이 / 부록 4: 설문 12명·근거를 물을 때""")


# 부록 1 구조와 기술 스택
def tile(t, s, cls=""):
    return f'<div class="tile {cls}"><b>{t}</b><span>{s}</span></div>'


add(f'''
{head("부록 스택", "판단은 Swift 코어 하나에, 플랫폼 다섯은 화면만", size=22)}
{m("grep-cool.png", style="position:absolute;right:64px;top:54px;width:50px")}
<div class="arch">
  <div class="g5">{tile("웹", "React · Vite", "b")}{tile("Windows", "Tauri 셸", "b dash")}{tile("맥", "SwiftUI", "b")}{tile("iOS", "SwiftUI", "b")}{tile("Android", "Compose", "b")}</div>
  <div class="g5 arrow"><span>↓ Wasm</span><span>배포된 웹을 띄움</span><span>↓ Swift 직접</span><span>↓ Swift 직접</span><span>↓ JNI (.so)</span></div>
  {tile("Swift 6 공유 코어 · core/", "Core(규칙 · 플랫폼 포트 · API 클라이언트) · Features 6개 · App 조립 · RIBs", "gr")}
  <p class="arrow c">↓ HTTPS · OpenAPI 계약(경로 26개)</p>
  <div class="g2">{tile("server/ · Kotlin · Spring Boot 4.2", "account · archive · processing · mcp<br>Render: Docker 이미지 하나로 웹과 함께 배포", "dash")}{tile("Gemini API", "요약 gemini-3.5-flash<br>임베딩 gemini-embedding-001", "am")}</div>
  {tile("Supabase", "Postgres(PGroonga 한국어 검색 · pgvector) · Storage(S3 호환) · Auth(서버는 JWT만 검증)")}
</div>
{foot("", "부록 1")}
''', """[부록 1 — 질문 Q3에서 띄운다]
판단은 Swift 공유 코어 하나에 두고, 플랫폼은 화면만 그립니다.
웹은 코어를 Wasm으로, iOS·맥·Android는 네이티브로 붙이고, Windows는 배포된 웹을 띄우는 Tauri 셸입니다.
코어는 OpenAPI 계약으로 Kotlin 서버를 부르고, 서버는 Supabase와 Gemini를 씁니다.""")

# 부록 2 개발 흐름
fl = [("1 문서 먼저", "정책 · ADR", "gr"), ("2 이슈", "작업 단위", ""), ("3 브랜치", "main에서 분기", ""), ("4 테스트", "세 마디 이름", ""),
      ("5 PR", "리베이스 후", ""), ("6 CI", "바뀐 곳만", ""), ("7 배포", "머지되면 자동", "am")]
ci = [("server", "Testcontainers DB", ""), ("core", "swift test", ""), ("web", "Wasm 빌드 · npm test", ""),
      ("ios · mac", "macos-15 · Tuist", ""), ("android", "NDK + Swift SDK", ""), ("desktop", "cargo test", ""),
      ("changes", "바뀐 영역 고르기", ""), ("docs", "문서 · 정책 검사", "gr"), ("architecture", "구조 규칙 검사", "gr")]
dep = [("Render", "main 커밋마다 자동"), ("Windows .exe", "태그 desktop-v*"), ("맥 Grep.dmg", "태그 mac-v*")]
add(f'''
{head("부록 흐름", "문서가 먼저, 검사는 바뀐 곳만, 배포는 머지와 함께", size=22)}
{m("grep-cool.png", style="position:absolute;right:64px;top:54px;width:50px")}
<div class="g7">{"".join(tile(a, b, c) for a, b, c in fl)}</div>
<div class="cicd">
  <div class="panel"><p class="k">CI · 바뀐 영역의 잡만 돈다</p><div class="g3">{"".join(tile(a, b, c + " mono") for a, b, c in ci)}</div></div>
  <div class="panel"><p class="k">배포</p>{"".join(tile(a, b, "am") for a, b in dep)}</div>
</div>
<p class="muted" style="font-size:12px;margin-top:8px">초록 칸이 문서와 이어진 검사다. 정책·구조와 어긋난 PR은 통과하지 못한다</p>
{foot("", "부록 2")}
''', """[부록 2 — 개발 방식, 품질, 검사를 물으면 띄운다]
첫날 코드보다 문서 구조를 먼저 깔았고, 정책에 없으면 묻고 승인받은 뒤 구현했습니다.
PR을 올리면 바뀐 영역의 잡만 돌고, 문서 검사와 구조 검사가 어긋난 PR을 막습니다.
main에 머지되면 서버와 웹은 Render에 자동 배포되고, Windows·맥 앱은 태그를 달면 GitHub 릴리스로 나갑니다.""")

# 부록 3 차이
rows = [("", "그렙", "AI 메모리 서비스", "저장 앱의 AI 연결", "AI 프로젝트 기능"),
        ("누가 고르나", "내가 번호로", "AI가 검색", "AI가 검색", "내가 (올릴 때)"),
        ("어느 AI에", "붙여 넣을 수 있는 모든 곳", "연결·확장을 지원하는 도구", "연결을 지원하는 도구", "그 도구 안에서만"),
        ("시작 조건", "없음 (복사, 붙여 넣기)", "연결 설정, 확장 설치", "연결 설정, 일부 유료 플랜", "요금제별 파일 한도"),
        ("예", "—", "Supermemory, MemoryPlugin", "Raindrop.io, Notion", "ChatGPT·Claude 프로젝트")]
tbl = "".join("<tr>" + "".join(f"<{'th' if r == 0 or c == 0 else 'td'}>{v}</{'th' if r == 0 or c == 0 else 'td'}>"
                               for c, v in enumerate(row)) + "</tr>" for r, row in enumerate(rows))
add(f'''
{head("부록 차이", "AI가 무엇을 읽을지, 내가 고른다")}
{m("grep-cool.png", style="position:absolute;right:64px;top:54px;width:50px")}
<table class="cmp">{tbl}</table>
<p class="weak"><b>약점도 안다</b> 저장하는 곳이 하나 더 는다. 이미 다른 앱에 쌓인 자료는 아직 가져오지 못한다.</p>
{foot("공개 자료 기준 비교(2026-11-25 조사). 겹치는 서비스를 오래 써 보지는 않았다", "부록 3")}
''', """[부록 3 — 다른 서비스와 뭐가 다르냐고 물으면 띄운다]
자료를 모아 AI에 넘기는 서비스는 이미 있습니다. 차이는 누가 고르느냐입니다.
AI 메모리 서비스나 저장 앱의 AI 연결은 AI가 보관함 전체를 검색해서 읽습니다.
그렙에서는 AI가 읽을 자료를 사용자가 직접 고릅니다. 연결 설정도, 요금제 조건도 없이 지금 쓰는 AI 입력창에 바로 붙입니다.
약점도 압니다. 저장하는 곳이 하나 더 늘고, 이미 다른 앱에 쌓아 둔 자료는 아직 못 가져옵니다.""")

# 부록 4 한계
lim = [("확인한 것", GREEN, ["12명 중 6명이 저장한 걸 모르고 또 찾거나 또 저장했다 (2번 이상)", "담기부터 넘기기까지 웹에서 끝까지 돌아간다"]),
       ("추론한 것", BLUE, ["“AI에 넘기는 순간”이 문제라는 것", "넘기면 결과가 나아진다는 것 (팀 자체 비교 3건, 참고용)"]),
       ("모르는 것", AMBER, ["응답자가 AI 도구를 쓰는지 (묻지 않음)", "사람들이 “직접 고르기”를 원하는지", "비개발자가 터미널 느낌 화면을 반기는지"])]
add(f'''
{head("부록 한계", "확인한 것과 아직 모르는 것")}
{m("grep-cool.png", style="position:absolute;right:64px;top:54px;width:50px")}
<div class="row3">{"".join(
    f'<div class="card" style="border-color:{c}"><p class="b16" style="color:{c}">{t}</p>'
    + "".join(f'<p class="b13">{x}</p>' for x in xs) + '</div>' for t, c, xs in lim)}</div>
<p class="key" style="font-size:15px">풀지 않는 것: 저장한 사실 자체를 잊은 경우. 그렙은 떠올릴 것을 “주제어 하나”로 줄일 뿐이다</p>
{foot("근거 수준: 설문 12명, 인터뷰 없음, 팀 자체 비교. 숫자는 설문 결과에서 그대로 옮겼다", "부록 4")}
''', """[부록 4 — 설문 12명으로 충분하냐, 근거를 물으면 띄운다]
확인한 건 설문 숫자와, 이 흐름이 실제로 끝까지 돌아간다는 것입니다.
AI에 넘기는 순간이 문제라는 것, 넘기면 결과가 나아진다는 것은 아직 추론입니다.
사람들이 직접 고르기를 원하는지는 모릅니다.""")

CSS = """
*{box-sizing:border-box;margin:0;padding:0}
html,body{height:100%;background:#000;overflow:hidden}
body{font-family:"Malgun Gothic","맑은 고딕","Apple SD Gothic Neo","Noto Sans KR",system-ui,sans-serif;color:#E7E9EC;
  -webkit-font-smoothing:antialiased}
.mono,.prompt,.k,.chip,.foot .mono{font-family:Consolas,"SF Mono",Menlo,"Malgun Gothic","Apple SD Gothic Neo",monospace}
#deck{position:absolute;left:50%;top:50%;width:960px;height:540px;transform-origin:center;}
.slide{position:absolute;inset:0;background:#14171C;padding:64px 64px 0;display:none;overflow:hidden}
.slide.on{display:block}
.slide.dark0{background:#0B0D10}.slide.green{background:#7FE0A3;color:#0B0D10}
.slide.video{padding:0;background:#000}
.slide.video video{width:100%;height:100%;object-fit:contain;display:block;background:#000}
.px{image-rendering:pixelated;image-rendering:crisp-edges}
.prompt{font-size:14px;color:#86C8FF;height:21px;margin-bottom:8px}.prompt .g{color:#7FE0A3}
h2{font-weight:700;line-height:1.3;margin-bottom:22px;letter-spacing:-.01em}
.muted{color:#99A2AD}
.k{font-size:12px;color:#7FE0A3;margin-bottom:10px}
.cover{font-size:96px;font-weight:800;line-height:1.1;margin-top:4px}
.tag{font-size:22px;margin-top:14px}
.verbs{font-size:24px;font-weight:700;color:#86C8FF;margin-top:30px}.verbs i{font-style:normal;color:#99A2AD;margin:0 14px;font-size:18px}
.byline{position:absolute;left:64px;top:440px;font-size:14px;color:#99A2AD;display:flex;align-items:center;gap:10px}
.byline b{width:10px;height:20px;background:#7FE0A3;display:inline-block}
.foot{position:absolute;left:64px;right:64px;top:490px;display:flex;justify-content:space-between;font-size:12px;color:#99A2AD}
.card{background:#1C2027;border:1px solid #2E343D;border-radius:10px;padding:16px;position:relative}
.card.hot{border:1.5px solid #F2C86B}.card.ai{border:1.5px solid #7FE0A3}
.row3,.row4,.row5{display:grid;gap:12px}.row3{grid-template-columns:repeat(3,1fr)}.row4{grid-template-columns:repeat(4,1fr)}
.row5{grid-template-columns:repeat(5,1fr);gap:10px}
.row3 .card{height:236px}.row4 .card{height:240px}
.row4.team .card{height:280px}
.b13{font-size:13px;line-height:1.55}.b16{font-size:16px;font-weight:700;line-height:1.4;margin-bottom:14px}
.b18{font-size:18px;font-weight:700;margin:10px 0 6px}.b20{font-size:20px;font-weight:700;margin:10px 0 6px}
.row3 .b13{margin-bottom:8px}
.quote{font-size:22px;font-weight:700;line-height:1.4;margin:6px 0 12px}
.chips{display:flex;flex-wrap:wrap;gap:8px}
.chip{display:inline-block;font-size:11px;font-weight:700;padding:3px 9px;border-radius:999px;white-space:nowrap;vertical-align:middle}
.key{font-size:17px;font-weight:700;margin-top:20px}.key em{font-style:normal;color:#F2C86B}
.row5>.card{height:150px;display:flex;flex-direction:column}.row5 .mood{margin-top:auto;font-size:13px;color:#99A2AD}
.row5 .b13{margin-top:4px}
.cols2{display:grid;grid-template-columns:1fr 1fr;gap:28px}
.stat{display:grid;grid-template-columns:120px 1fr;gap:14px;align-items:center;height:60px}
.stat b{font-size:32px}.stat span{font-size:13px;line-height:1.5;color:#E7E9EC}
.conclusion{margin-top:18px;background:#1A2733;border:1px solid #86C8FF;border-radius:6px;padding:16px 18px;font-size:14px;font-weight:700}
.solve{display:grid;grid-template-columns:400px 1fr;gap:24px}
.step{display:grid;grid-template-columns:80px 1fr;align-items:center;height:55px;background:#1C2027;border:1px solid #2E343D;
  border-radius:6px;padding:0 14px;margin-bottom:9px}
.step b{font-size:18px;color:#86C8FF}.step span{font-size:12px;line-height:1.45}
.shot{width:100%;border-radius:6px;border:1px solid #2E343D}
.avatar{width:88px;height:88px;border-radius:50%;margin:4px auto 14px;display:flex;align-items:center;justify-content:center;font-weight:800;color:#0B0D10}
.stats .card{height:62px;padding:8px 14px}.stats b{font-size:22px;color:#7FE0A3;display:block}.stats span{font-size:11px;color:#99A2AD}
.flow{margin-top:12px}.flow .card{height:160px}.flow p:first-child{margin-bottom:12px}.flow b{font-size:16px;margin-right:6px}
.coreline{margin-top:14px;width:740px;background:#1C2027;border:1px solid #2E343D;border-radius:6px;padding:7px 16px;font-size:13px}
.end{font-size:48px;font-weight:800;line-height:1.3;margin:8px 0 18px;color:#0B0D10}
.endline{font-size:14px;margin-top:6px;color:#0B0D10}
.endline.url{font-size:20px;margin:0 0 10px}.endline.url b{font-size:30px;margin-left:6px}
.qa{display:grid;grid-template-columns:590px 1fr;gap:36px}
.q{display:flex;align-items:center;gap:14px;height:66px;margin-bottom:12px;background:#1C2027;border:1px solid #2E343D;
  border-radius:10px;padding:0 18px;font-size:16px;font-weight:700}.q .chip{width:48px;text-align:center}
.ask{display:flex;flex-direction:column;align-items:center;gap:22px}
.bubble{position:relative;background:#F2C86B;color:#0B0D10;font-weight:700;font-size:17px;padding:20px 22px;border-radius:12px;width:206px;text-align:center}
.bubble:after{content:"";position:absolute;left:44px;bottom:-14px;border:8px solid transparent;border-top:12px solid #F2C86B;border-bottom:0}
.tile{background:#1C2027;border:1px solid #2E343D;border-radius:6px;padding:7px 11px;font-size:11px;line-height:1.5}
.tile b{display:block;font-size:11px}.tile span{color:#99A2AD}
.tile.b{border-color:#86C8FF}.tile.b b{color:#86C8FF}.tile.gr{border-color:#7FE0A3}.tile.gr b{color:#7FE0A3}
.tile.am{border-color:#F2C86B}.tile.am b{color:#F2C86B}.tile.dash{border-style:dashed}
.arch{display:flex;flex-direction:column;gap:6px}.g5{display:grid;grid-template-columns:repeat(5,1fr);gap:8px}
.g2{display:grid;grid-template-columns:2fr 1fr;gap:8px}
.arrow{font-size:11px;color:#99A2AD;text-align:center}.arrow.c{text-align:center}
.g7{display:grid;grid-template-columns:repeat(7,1fr);gap:8px}
.cicd{display:grid;grid-template-columns:600px 1fr;gap:12px;margin-top:12px}
.panel{background:#14171C;border:1px solid #2E343D;border-radius:8px;padding:12px}.panel .tile{margin-bottom:6px}
.g3{display:grid;grid-template-columns:repeat(3,1fr);gap:6px}.g3 .tile{margin:0}
.cmp{width:100%;border-collapse:collapse;font-size:12px}.cmp th,.cmp td{border:1px solid #2E343D;padding:7px 9px;text-align:left}
.cmp tr:first-child th{color:#7FE0A3}.cmp th{color:#86C8FF;font-weight:700;background:#1C2027}
.cmp tr:first-child th:nth-child(2),.cmp td:nth-child(2){color:#E7E9EC;font-weight:700}
.weak{margin-top:22px;font-size:13px}.weak b{color:#F2C86B;margin-right:8px}
#notes{position:fixed;left:0;right:0;bottom:0;max-height:42vh;overflow:auto;background:rgba(11,13,16,.96);color:#E7E9EC;
  font:16px/1.6 "Malgun Gothic","Apple SD Gothic Neo",sans-serif;padding:16px 24px;white-space:pre-wrap;display:none;border-top:2px solid #7FE0A3}
#hint{position:fixed;right:12px;bottom:10px;color:#555;font:12px sans-serif;transition:opacity 1s}
"""

JS = r"""
const slides=[...document.querySelectorAll('.slide')];
const notes=NOTES;
let cur=0;
function fit(){const s=Math.min(innerWidth/960,innerHeight/540);
  document.getElementById('deck').style.transform=`translate(-50%,-50%) scale(${s})`;}
function show(n){
  n=Math.max(0,Math.min(slides.length-1,n));
  slides[cur].classList.remove('on');
  const old=slides[cur].querySelector('video'); if(old){old.pause(); old.currentTime=0;}
  cur=n; const s=slides[cur]; s.classList.add('on');
  s.querySelectorAll('img[src$=".gif"]').forEach(g=>{const src=g.src; g.src=''; g.src=src;});
  const v=s.querySelector('video'); if(v){v.currentTime=0; v.muted=false; v.play().catch(()=>{v.muted=true; v.play().catch(()=>{});});}
  document.getElementById('notes').textContent=`${cur+1} / ${slides.length}\n`+notes[cur];
  history.replaceState(null,'','#'+(cur+1));
}
addEventListener('keydown',e=>{
  if(['ArrowRight','PageDown',' ','Enter','ArrowDown'].includes(e.key)){e.preventDefault();show(cur+1);}
  else if(['ArrowLeft','PageUp','Backspace','ArrowUp'].includes(e.key)){e.preventDefault();show(cur-1);}
  else if(e.key==='Home')show(0); else if(e.key==='End')show(slides.length-1);
  else if(e.key==='f'||e.key==='F'){document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen();}
  else if(e.key==='n'||e.key==='N'){const el=document.getElementById('notes');el.style.display=el.style.display==='block'?'none':'block';}
  else if(e.key==='v'||e.key==='V'){const v=slides[cur].querySelector('video');if(v){v.paused?v.play():v.pause();}}
});
addEventListener('click',e=>{ if(e.target.closest('#notes'))return; e.clientX<innerWidth/4?show(cur-1):show(cur+1); });
addEventListener('resize',fit); fit();
const start=parseInt(location.hash.slice(1)); slides[0].classList.add('on'); show(isNaN(start)?0:start-1);
setTimeout(()=>document.getElementById('hint').style.opacity=0,4000);
"""

page = f"""<!DOCTYPE html>
<html lang="ko"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>그렙 발표 — 팀 Unwrap · 2026-12-01</title>
<style>{CSS}</style></head>
<body>
<div id="deck">
{"".join(h for h, _ in slides)}
</div>
<div id="notes"></div>
<div id="hint">→ / 클릭: 다음 · ← 이전 · F 전체 화면 · N 발표자 메모 · V 영상 멈춤</div>
<script>const NOTES={json.dumps([n for _, n in slides], ensure_ascii=False)};
{JS}</script>
</body></html>
"""
OUT.write_text(page, encoding="utf-8")
(DIR / "사용법.txt").write_text("""그렙 발표 — 팀 Unwrap · 2026-12-01

1. 이 폴더를 통째로 옮긴다(videos, images 폴더가 발표.html 옆에 있어야 영상과 그림이 나온다).
2. 발표.html을 Chrome이나 Edge로 연다. 인터넷 연결과 글꼴 설치는 필요 없다.
3. F 키로 전체 화면.

키
  → / 스페이스 / PageDown / 화면 클릭   다음 장 (발표용 리모컨도 된다)
  ← / PageUp / 화면 왼쪽 클릭          이전 장
  F                                     전체 화면 켜기·끄기
  N                                     발표자 메모 열기·닫기
  V                                     영상 멈춤·재생
  Home / End                            처음 / 마지막 장

영상(6장 홍보, 8장 사용법)은 넘기면 바로 재생되고, 다른 장으로 가면 멈춘다.
영상에는 효과음이 있다. 발표 전에 PC 소리가 스피커로 나가는지 확인한다.
파일을 연 뒤 키나 클릭을 한 번도 하지 않고 영상 장을 띄우면 브라우저가 소리를 막아 소리 없이 재생된다.
""", encoding="utf-8")
size = sum(f.stat().st_size for f in DIR.rglob("*") if f.is_file())
print(f"saved {DIR} ({len(slides)} slides, {size / 1e6:.1f} MB)")
