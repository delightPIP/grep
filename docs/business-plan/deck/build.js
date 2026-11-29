// 그렙 발표 덱 생성기. 디자인 토큰: web/styles/tokens.css (그렙 터미널, 어두운 테마)
const pptxgen = require("pptxgenjs");
const path = require("path");

const REPO = process.argv[2];
const OUT = process.argv[3];
const SHOTS = path.join(REPO, "docs/planning/design-review-shots");

const K = {
  bg: "0B0D10", surface: "14171C", raised: "1C2027", line: "2E343D",
  ink: "E7E9EC", muted: "99A2AD", prompt: "7FE0A3", command: "86C8FF",
  notice: "F2C86B", danger: "FF8F86", select: "1F3A52", chip: "22303D",
};
const F = "Malgun Gothic";
const MONO = "Consolas";
const TOTAL = 10;

const pres = new pptxgen();
pres.layout = "LAYOUT_WIDE"; // 13.333 x 7.5
pres.title = "그렙(grep) 프로젝트 발표";
pres.author = "Unwrap";
pres.company = "Unwrap";
pres.theme = { headFontFace: F, bodyFontFace: F };

pres.defineSlideMaster({
  title: "TERM",
  background: { color: K.bg },
  objects: [],
});

function tb(slide, text, opts) {
  slide.addText(text, Object.assign({ isTextBox: true, fontFace: F, color: K.ink, margin: 0, valign: "top" }, opts));
}

function frame(slide, n, cmd, title, status) {
  slide.addShape(pres.shapes.ROUNDED_RECTANGLE, {
    x: 0.35, y: 0.3, w: 12.63, h: 6.9, fill: { color: K.surface }, line: { color: K.line, width: 1 }, rectRadius: 0.12,
    objectName: "window",
  });
  tb(slide, [
    { text: "그렙", options: { color: K.prompt, bold: true } },
    { text: " — " + cmd, options: { color: K.ink } },
  ], { x: 0.7, y: 0.48, w: 6, h: 0.3, fontSize: 12, objectName: "window-title" });
  tb(slide, [
    { text: "그렙 ~ $ ", options: { color: K.prompt, bold: true } },
    { text: cmd, options: { color: K.command, bold: true } },
  ], { x: 0.85, y: 1.0, w: 8, h: 0.35, fontSize: 16, objectName: "prompt" });
  tb(slide, title, { x: 0.85, y: 1.38, w: 11.6, h: 0.75, fontSize: 30, bold: true, objectName: "title" });
  if (status) tb(slide, status, { x: 0.85, y: 6.78, w: 10.2, h: 0.28, fontSize: 10, color: K.muted, objectName: "status" });
  tb(slide, `${n} / ${TOTAL}`, { x: 11.4, y: 6.78, w: 1.25, h: 0.28, fontSize: 10, color: K.muted, align: "right", fontFace: MONO, objectName: "page" });
}

function card(slide, x, y, w, h, fill, name) {
  slide.addShape(pres.shapes.ROUNDED_RECTANGLE, {
    x, y, w, h, fill: { color: fill || K.raised }, line: { color: K.line, width: 0.75 }, rectRadius: 0.08, objectName: name,
  });
}

// 1. 표지 ----------------------------------------------------------------
{
  const s = pres.addSlide({ masterName: "TERM" });
  s.addShape(pres.shapes.ROUNDED_RECTANGLE, {
    x: 1.2, y: 1.1, w: 10.93, h: 5.3, fill: { color: K.surface }, line: { color: K.line, width: 1 }, rectRadius: 0.14, objectName: "window",
  });
  tb(s, [{ text: "그렙", options: { color: K.prompt, bold: true } }, { text: " — 시작", options: {} }],
    { x: 1.55, y: 1.3, w: 5, h: 0.3, fontSize: 12 });
  tb(s, [
    { text: "그렙 ~ $ ", options: { color: K.prompt, bold: true } },
    { text: "도움말", options: { color: K.command, bold: true } },
  ], { x: 1.75, y: 1.95, w: 8, h: 0.4, fontSize: 18 });
  tb(s, "그렙", { x: 1.75, y: 2.45, w: 9, h: 1.2, fontSize: 66, bold: true });
  tb(s, "어느 기기에서든 담고, 골라서, 어느 AI에든 넘긴다", { x: 1.75, y: 3.7, w: 10, h: 0.5, fontSize: 24, color: K.ink });
  tb(s, [
    { text: "담기", options: { color: K.command, bold: true } }, { text: "  →  ", options: { color: K.muted } },
    { text: "찾기", options: { color: K.command, bold: true } }, { text: "  →  ", options: { color: K.muted } },
    { text: "고르기", options: { color: K.command, bold: true } }, { text: "  →  ", options: { color: K.muted } },
    { text: "넘기기", options: { color: K.command, bold: true } },
  ], { x: 1.75, y: 4.4, w: 10, h: 0.45, fontSize: 20 });
  s.addShape(pres.shapes.RECTANGLE, { x: 1.75, y: 5.15, w: 0.14, h: 0.34, fill: { color: K.prompt }, line: { color: K.prompt, width: 0 }, objectName: "cursor" });
  tb(s, "팀 Unwrap  |  김태인(PO), 박기석(개발)  |  2026-12-01 프로젝트 발표", { x: 2.05, y: 5.15, w: 9.5, h: 0.36, fontSize: 14, color: K.muted, valign: "middle" });
  s.addNotes("안녕하세요, 팀 Unwrap입니다. 저희 서비스 그렙은 어느 기기에서든 자료를 담아 두고, AI에게 일을 시킬 때 내가 고른 자료만 골라 넘겨주는 아카이브입니다. 담기, 찾기, 고르기, 넘기기 네 마디로 씁니다.");
}

// 2. 문제 ----------------------------------------------------------------
{
  const s = pres.addSlide({ masterName: "TERM" });
  frame(s, 2, "문제", "내 자료는 세 기기에, AI 작업은 한 기기에", "가상 인물이다. 인터뷰로 검증하지 않았다.");
  tb(s, "정하린(가상), 28, 카페 브랜드 마케터. 평일엔 회사 컴퓨터, 출퇴근길엔 휴대폰, 주말엔 노트북으로 강의를 듣는다",
    { x: 0.85, y: 2.2, w: 11.6, h: 0.35, fontSize: 14, color: K.muted });
  const devs = [
    ["휴대폰", "인스타 캡처는 사진첩", "스레드 글은 앱에 저장"],
    ["회사 컴퓨터", "트렌드 기사는 북마크", "보고서 PDF는 다운로드 폴더"],
    ["노트북", "강의 정리는 노트 앱", "옮길 땐 카톡 나와의 채팅"],
  ];
  devs.forEach((d, i) => {
    const y = 2.8 + i * 1.15;
    card(s, 0.85, y, 5.3, 1.0, K.raised, "device-" + i);
    tb(s, d[0], { x: 1.1, y: y + 0.15, w: 1.8, h: 0.35, fontSize: 16, bold: true, color: K.command });
    tb(s, d[1], { x: 3.0, y: y + 0.14, w: 3.0, h: 0.32, fontSize: 14 });
    tb(s, d[2], { x: 3.0, y: y + 0.52, w: 3.0, h: 0.32, fontSize: 14, color: K.muted });
  });
  tb(s, "→", { x: 6.35, y: 3.9, w: 0.6, h: 0.6, fontSize: 32, color: K.muted, align: "center" });
  card(s, 7.1, 2.8, 5.4, 3.3, K.bg, "ai-input");
  tb(s, "회사 컴퓨터, AI 입력창", { x: 7.4, y: 2.95, w: 4.8, h: 0.3, fontSize: 12, color: K.muted });
  tb(s, "“겨울 텀블러 캠페인 안 써 줘”", { x: 7.4, y: 3.35, w: 4.9, h: 0.45, fontSize: 18, bold: true });
  tb(s, [
    { text: "!  캡처는 휴대폰, 정리는 노트북에", options: { color: K.notice, breakLine: true } },
    { text: "!  모으다 지쳐 자료 없이 묻는다", options: { color: K.notice, breakLine: true } },
    { text: "!  결과가 평범해 같은 검색을 또 한다", options: { color: K.notice, breakLine: true } },
    { text: "!  다음 날 새 대화에 다시 넣는다", options: { color: K.danger } },
  ], { x: 7.4, y: 4.05, w: 4.9, h: 1.8, fontSize: 15, paraSpaceAfter: 6 });
  s.addNotes("가상 인물 정하린 씨입니다. 자료는 저장한 순간 손에 들고 있던 기기에 쌓입니다. 캡처는 휴대폰에, PDF는 회사 컴퓨터에, 강의 정리는 노트북에 있습니다. 그런데 AI에게 일을 시키는 건 회사 컴퓨터 한 곳입니다. 결국 자료 없이 묻고, 새 대화를 열면 또 넣어야 합니다. 원인은 둘입니다. 자료가 기기와 앱에 흩어진다는 것, 그리고 AI는 그때 넣어 준 자료만 읽는다는 것입니다.");
}

// 3. 근거 ----------------------------------------------------------------
{
  const s = pres.addSlide({ masterName: "TERM" });
  frame(s, 3, "근거", "검색하면 비슷한 건 나온다. 내가 골라 둔 건 안 나온다",
    "설문 12명, 2026-11-25. 주변 편의 표본, 경력 1년 미만 7명, AI 도구 사용은 묻지 않음. 비율로 일반화하지 않는다 (V1~V6)");
  const stats = [
    ["11", "/12", "저장하는 곳이 2개 이상", K.prompt],
    ["2", "/12", "“검색하면 바로 찾는다” 동의", K.prompt],
    ["6", "/12", "4주 안에 모르고 또 찾거나 또 저장 (2번 이상)", K.prompt],
  ];
  stats.forEach((st, i) => {
    const x = 0.85 + i * 3.95;
    card(s, x, 2.35, 3.7, 2.05, K.raised, "stat-" + i);
    tb(s, [{ text: st[0], options: { color: st[3], bold: true, fontSize: 54, fontFace: MONO } }, { text: st[1], options: { color: K.muted, fontSize: 22, fontFace: MONO } }],
      { x: x + 0.3, y: 2.5, w: 3.2, h: 0.95 });
    tb(s, st[2], { x: x + 0.3, y: 3.5, w: 3.2, h: 0.75, fontSize: 14 });
  });
  tb(s, "불리한 숫자도 먼저", { x: 0.85, y: 4.65, w: 4, h: 0.3, fontSize: 14, bold: true, color: K.notice });
  tb(s, [
    { text: "7/8  ", options: { color: K.notice, bold: true, fontFace: MONO } }, { text: "못 찾은 8건 중 7건은 비슷한 자료를 새로 찾아 해결", options: { breakLine: true } },
    { text: "0/12  ", options: { color: K.notice, bold: true, fontFace: MONO } }, { text: "“곧 작업에 쓰려고” 저장한 사람", options: {} },
  ], { x: 0.85, y: 5.05, w: 6.2, h: 0.9, fontSize: 15, paraSpaceAfter: 6 });
  card(s, 7.35, 4.65, 5.15, 1.55, K.select, "conclusion");
  tb(s, "그래서 문제를 좁혔다", { x: 7.6, y: 4.8, w: 4.7, h: 0.3, fontSize: 13, color: K.command, bold: true });
  tb(s, "새로 검색해도 다시 나오지 않는 자료, 내가 골라 둔 예시와 내가 찍은 캡처에 건다 (가설)",
    { x: 7.6, y: 5.18, w: 4.7, h: 1.1, fontSize: 16, bold: true });
  s.addNotes("설문은 12명입니다. 12명 중 11명이 저장하는 곳이 두 곳 이상이었고, 검색하면 바로 찾는다고 답한 사람은 2명이었습니다. 불리한 숫자도 먼저 말씀드립니다. 못 찾은 8건 중 7건은 비슷한 자료를 새로 찾아 해결했습니다. 그래서 저희는 문제를 좁혔습니다. 새로 검색해도 다시 나오지 않는, 내가 골라 둔 예시와 내가 찍은 캡처입니다. 12명, 편의 표본이고 AI 사용은 묻지 않았다는 한계가 있습니다.");
}

// 4. 시장 ----------------------------------------------------------------
{
  const s = pres.addSlide({ masterName: "TERM" });
  frame(s, 4, "시장", "AI를 쓰는 사람이 2년 사이 2.5배가 됐다",
    "과학기술정보통신부 인터넷이용실태조사 2023~2025 (기사 기준, 보도자료 원문 확인 전). TAM과 SAM은 정리자 계산, SOM은 가정 (M2~M10)");
  const rows = [
    ["TAM", "약 2,200만 명", "국내에서 생성형 AI를 써 본 사람", 5.6],
    ["SAM", "약 1,000만 명", "그중 문서 작성 같은 작업에 쓰는 사람", 3.6],
    ["SOM", "약 1만 명", "3년 안에 닿을 사용자 (가정)", 1.2],
  ];
  rows.forEach((r, i) => {
    const y = 2.45 + i * 1.3;
    tb(s, r[0], { x: 0.85, y: y + 0.05, w: 0.9, h: 0.4, fontSize: 16, bold: true, color: K.command, fontFace: MONO });
    s.addShape(pres.shapes.ROUNDED_RECTANGLE, { x: 1.8, y, w: r[3], h: 0.5, fill: { color: i === 2 ? K.prompt : K.chip }, line: { color: K.line, width: 0.5 }, rectRadius: 0.06, objectName: "bar-" + r[0] });
    tb(s, [{ text: r[1] + "   ", options: { bold: true, fontSize: 16 } }, { text: r[2], options: { color: K.muted, fontSize: 13 } }],
      { x: 1.8, y: y + 0.58, w: 6.2, h: 0.34 });
  });
  s.addChart(pres.charts.BAR, [{ name: "생성형 AI 경험률", labels: ["2023", "2024", "2025"], values: [17.6, 33.3, 44.5] }], {
    x: 8.3, y: 2.3, w: 4.2, h: 4.2, barDir: "col", chartColors: [K.prompt],
    showTitle: true, title: "생성형 AI 경험률 (%)", titleColor: K.ink, titleFontSize: 13, titleFontFace: "+mn-lt",
    showValue: true, dataLabelPosition: "outEnd", dataLabelColor: K.ink, dataLabelFontSize: 13, dataLabelFontFace: "+mn-lt", dataLabelFormatCode: "0.0",
    catAxisLabelColor: K.muted, catAxisLabelFontSize: 12, catAxisLabelFontFace: "+mn-lt",
    valAxisHidden: true, valGridLine: { style: "none" }, catGridLine: { style: "none" }, catAxisLineShow: false,
    showLegend: false, valAxisMaxVal: 55, valAxisMinVal: 0, barGapWidthPct: 60,
  });
  s.addNotes("국내에서 생성형 AI를 써 본 사람은 2023년 17.6%에서 2025년 44.5%로 늘었습니다. 이를 기준으로 생성형 AI를 써 본 약 2,200만 명을 전체 시장으로, 그중 문서 작성 같은 작업에 쓰는 약 1,000만 명을 대상 시장으로 봤습니다. 3년 안에 닿을 수 있는 사용자는 1만 명으로 가정했습니다. 통계는 기사 기준이라 원문 확인이 남아 있습니다.");
}

// 5. 해결 ----------------------------------------------------------------
{
  const s = pres.addSlide({ masterName: "TERM" });
  frame(s, 5, "해결", "담는 건 어느 기기에서나, 넘기는 건 세 마디로", "웹 화면 시안. 플랫폼: 웹, Android, iOS, Windows·맥 데스크톱. 한 계정, 한 보관함");
  const steps = [
    ["담기", "휴대폰은 공유하기, 컴퓨터는 끌어다 놓기, 웹은 붙여 넣기"],
    ["찾기", "주제어 하나로. 캡처 속 글자도 찾는다"],
    ["고르기", "AI가 읽을 자료를 번호로 직접 고른다"],
    ["넘기기", "요약과 출처를 붙인 글로 복사, 어느 AI에든 붙인다"],
  ];
  steps.forEach((st, i) => {
    const y = 2.35 + i * 1.08;
    card(s, 0.85, y, 5.5, 0.92, K.raised, "step-" + i);
    tb(s, `${i + 1}`, { x: 1.05, y: y + 0.2, w: 0.4, h: 0.5, fontSize: 20, bold: true, color: K.prompt, fontFace: MONO });
    tb(s, st[0], { x: 1.5, y: y + 0.27, w: 1.15, h: 0.38, fontSize: 17, bold: true, color: K.command });
    tb(s, st[1], { x: 2.7, y: y + 0.16, w: 3.5, h: 0.62, fontSize: 13, color: K.ink, valign: "middle" });
  });
  s.addImage({ path: path.join(SHOTS, "web-04-Handoff.png"), x: 6.65, y: 2.35, w: 5.85, h: 3.665, altText: "그렙 웹 화면: 고르기로 고른 2건을 넘기기로 2건을 요약과 출처가 붙은 글로 복사한 화면", objectName: "shot-handoff" });
  s.addNotes("그렙은 네 마디로 씁니다. 휴대폰에서는 공유하기로, 데스크톱에서는 끌어다 놓기로, 웹에서는 붙여 넣기로 같은 보관함에 담습니다. 분류는 묻지 않고 요약은 알아서 만듭니다. AI에게 시키기 직전에 찾기로 주제어 하나를 치고, 고르기로 번호를 고르고, 넘기기로 복사해 아무 AI 입력창에나 붙입니다.");
}

// 6. 데모 ----------------------------------------------------------------
{
  const s = pres.addSlide({ masterName: "TERM" });
  frame(s, 6, "데모", "34건 중 2건을 골라 AI에 붙이기까지 1분", "데모 자료는 팀이 만든 가상 브랜드 솔밭커피의 자료 34건이다");
  card(s, 0.85, 2.35, 7.2, 4.2, K.bg, "transcript");
  const lines = [
    [["그렙 ~ $ ", K.prompt], ["찾기 ", K.command], ["텀블러", K.ink]],
    [["8건", K.ink]],
    [["그렙 ~ $ ", K.prompt], ["찾기 ", K.command], ["텀블러 캠페인", K.ink]],
    [["4건", K.ink]],
    [["그렙 ~ $ ", K.prompt], ["고르기 ", K.command], ["25 28", K.ink]],
    [["✓ 선택 2건", K.prompt]],
    [["그렙 ~ $ ", K.prompt], ["넘기기", K.command]],
    [["✓ 복사됨 → AI 입력창에 붙여 넣기", K.prompt]],
  ];
  const runs = [];
  lines.forEach((ln, i) => ln.forEach((p, j) => runs.push({ text: p[0], options: { color: p[1], bold: j < 2 && ln.length > 1, breakLine: j === ln.length - 1 && i < lines.length - 1 } })));
  tb(s, runs, { x: 1.2, y: 2.6, w: 6.6, h: 3.8, fontSize: 17, paraSpaceAfter: 4 });
  const scenes = ["자료 없이 AI에 시킨 결과", "담기와 “이미 저장됨”", "찾기, 고르기, 넘기기", "넘긴 결과와 나란히 비교", "새 대화에 같은 자료를 다시 넘기기"];
  tb(s, "보여 드릴 장면", { x: 8.4, y: 2.4, w: 4, h: 0.3, fontSize: 13, bold: true, color: K.muted });
  scenes.forEach((sc, i) => {
    tb(s, [{ text: `${i + 1}  `, options: { color: K.prompt, bold: true, fontFace: MONO } }, { text: sc, options: {} }],
      { x: 8.4, y: 2.85 + i * 0.72, w: 4.1, h: 0.62, fontSize: 14 });
  });
  s.addNotes("(라이브 데모, 약 2분) 1) 자료 없이 시킨 결과를 먼저 보여 줍니다. 2) PDF를 끌어다 놓아 저장하고, 같은 기사 링크를 다시 붙여 이미 저장됨을 보입니다. 3) 찾기 텀블러 8건, 찾기 텀블러 캠페인 4건, 고르기 25 28, 넘기기. 4) AI 입력창에 붙이고 처음 결과와 나란히 놓습니다. 5) 새 대화에 같은 자료를 다시 넘깁니다. 안 될 때는 리허설 녹화로 바꿉니다.");
}

// 7. 경쟁 ----------------------------------------------------------------
{
  const s = pres.addSlide({ masterName: "TERM" });
  frame(s, 7, "경쟁", "AI가 무엇을 읽을지 내가 고른다", "공개 자료 기준, 직접 써 보지 않음. 여러 기기 지원은 저장 앱도 하므로 차별점에서 뺐다 (C1~C5)");
  const hdr = (t, hl) => ({ text: t, options: { bold: true, color: hl ? K.bg : K.ink, fill: { color: hl ? K.prompt : K.raised }, fontSize: 14, align: "center", valign: "middle" } });
  const cell = (t, hl) => ({ text: t, options: { color: hl ? K.ink : K.muted, bold: !!hl, fill: { color: hl ? K.select : K.surface }, fontSize: 13, valign: "middle", align: "center" } });
  const rowLabel = (t) => ({ text: t, options: { color: K.command, bold: true, fill: { color: K.surface }, fontSize: 13, valign: "middle" } });
  const data = [
    ["누가 고르나", "사용자", "AI", "AI", "사용자 (올릴 때)"],
    ["어느 AI에", "붙일 수 있는 모든 곳", "연결과 확장을 지원하는 곳", "연결을 지원하는 곳", "그 도구만"],
    ["가격", "무료 (프로젝트)", "무료 ~ 월 $19", "무료, Pro 월 약 $3", "도구 요금제"],
    ["언어", "한국어 명령어", "영어 중심", "다국어", "다국어"],
  ];
  const rows = [[hdr(""), hdr("그렙", true), hdr("AI 메모리 서비스"), hdr("저장 앱의 AI 연결"), hdr("AI 프로젝트 기능")]];
  data.forEach((r) => rows.push([rowLabel(r[0]), cell(r[1], true), cell(r[2]), cell(r[3]), cell(r[4])]));
  s.addTable(rows, { x: 0.85, y: 2.35, w: 11.65, colW: [1.85, 2.45, 2.45, 2.45, 2.45], rowH: 0.62, fontFace: F, border: { type: "solid", color: K.line, pt: 0.75 }, objectName: "compare" });
  tb(s, "예: Supermemory, MemoryPlugin  |  Raindrop.io, Notion  |  ChatGPT, Claude 프로젝트",
    { x: 3.0, y: 5.55, w: 9.5, h: 0.3, fontSize: 11, color: K.muted });
  tb(s, [{ text: "약점도 안다  ", options: { color: K.notice, bold: true } }, { text: "저장하는 곳이 하나 더 는다. 이미 쌓인 자료는 아직 못 가져온다. 사람들이 직접 고르기를 원하는지는 모른다", options: {} }],
    { x: 0.85, y: 5.95, w: 11.65, h: 0.6, fontSize: 13 });
  s.addNotes("자료를 모아 AI에 넘기는 서비스는 이미 있습니다. 차이는 누가 고르느냐입니다. 메모리 서비스와 저장 앱 연결은 AI가 보관함을 검색해 읽습니다. 그렙은 내가 고른 몇 건만 넘기고, 연결 설정이나 요금제 조건 없이 아무 AI 입력창에나 붙습니다. 여러 기기 지원은 다른 앱도 하기 때문에 차별점으로 내세우지 않았습니다. 약점도 압니다. 저장하는 곳이 하나 더 늘고, 이미 쌓인 자료는 아직 가져오지 못합니다.");
}

// 8. 출시한다면 ----------------------------------------------------------
{
  const s = pres.addSlide({ masterName: "TERM" });
  frame(s, 8, "다음", "출시한다면: 넘기기가 습관이 되는지 먼저 본다", "모두 가설이다. 지금은 무료 한도 안에서만 돈다 (COM-005). 멈추는 조건의 숫자는 제안값");
  const tl = [["발표", "웹 데모로 1분 시연"], ["무료 공개", "주변 강의, 스터디"], ["저장 수고 줄이기", "북마크 가져오기, 확장"], ["유료 대기 명단", "구독 가설, 지불 의향 측정"]];
  tl.forEach((t, i) => {
    const x = 0.85 + i * 2.97;
    card(s, x, 2.35, 2.75, 1.65, i === 0 ? K.select : K.raised, "phase-" + i);
    tb(s, `${i + 1}`, { x: x + 0.22, y: 2.5, w: 0.5, h: 0.4, fontSize: 18, bold: true, color: K.prompt, fontFace: MONO });
    tb(s, t[0], { x: x + 0.22, y: 2.92, w: 2.35, h: 0.35, fontSize: 16, bold: true, color: K.command });
    tb(s, t[1], { x: x + 0.22, y: 3.3, w: 2.35, h: 0.62, fontSize: 12 });
    if (i < 3) tb(s, "→", { x: x + 2.72, y: 2.95, w: 0.28, h: 0.4, fontSize: 18, color: K.muted, align: "center" });
  });
  card(s, 0.85, 4.3, 4.6, 2.2, K.raised, "north-star");
  tb(s, "북극성 지표", { x: 1.1, y: 4.45, w: 4, h: 0.3, fontSize: 13, bold: true, color: K.muted });
  tb(s, "한 주에 넘기기를 한 날이 하루 이상인 사용자 수", { x: 1.1, y: 4.85, w: 4.1, h: 0.8, fontSize: 18, bold: true, color: K.prompt });
  tb(s, "짝 지표: 되꺼냄 비율, 쌓기만 하는 사용자 비율", { x: 1.1, y: 5.85, w: 4.1, h: 0.5, fontSize: 12, color: K.muted });
  const risk = [
    ["넘기지 않는다", "4주 뒤 넘기는 사용자 10% 미만", "흐름 재설계"],
    ["고르기를 안 원한다", "AI 연결로 넘기기가 절반 넘음", "차별점 재검토"],
    ["무료 한도 소진", "AI 처리 실패 한 주 20% 넘음", "요약 대상 축소"],
  ];
  const rrows = [[
    { text: "위험", options: { bold: true, color: K.ink, fill: { color: K.raised } } },
    { text: "멈추는 조건", options: { bold: true, color: K.ink, fill: { color: K.raised } } },
    { text: "그때 할 일", options: { bold: true, color: K.ink, fill: { color: K.raised } } },
  ]];
  risk.forEach((r) => rrows.push([
    { text: r[0], options: { color: K.ink, fill: { color: K.surface } } },
    { text: r[1], options: { color: K.notice, fill: { color: K.surface } } },
    { text: r[2], options: { color: K.muted, fill: { color: K.surface } } },
  ]));
  s.addTable(rrows, { x: 5.75, y: 4.3, w: 6.75, colW: [1.9, 3.3, 1.55], rowH: 0.5, fontSize: 12, fontFace: F, valign: "middle", border: { type: "solid", color: K.line, pt: 0.75 }, objectName: "stop-rules" });
  s.addNotes("출시한다면의 계획입니다. 먼저 무료로 열어 넘기기가 습관이 되는지 봅니다. 북극성 지표는 한 주에 한 번이라도 넘기기를 한 사용자 수입니다. 저장 수고를 줄인 뒤에 AI 처리량이 많은 사람에게 구독을 붙이는 것이 수익 가설입니다. 멈추는 조건도 미리 숫자로 정해 뒀습니다.");
}

// 9. 팀과 협업 ----------------------------------------------------------
{
  const s = pres.addSlide({ masterName: "TERM" });
  frame(s, 9, "팀", "두 사람과 AI, 문서로 주고받으며 6일", "2026-11-24 ~ 11-29, origin/main 기준. 커밋 181개 중 박기석 131, 김태인 50");
  const st = [["181", "커밋"], ["170", "병합한 PR"], ["162", "이슈"], ["32", "서비스 정책"], ["26", "설계 결정(ADR)"], ["137", "AI 활용 기록"]];
  st.forEach((v, i) => {
    const x = 0.85 + (i % 2) * 2.45, y = 2.35 + Math.floor(i / 2) * 1.4;
    card(s, x, y, 2.25, 1.22, K.raised, "count-" + i);
    tb(s, v[0], { x: x + 0.22, y: y + 0.12, w: 1.9, h: 0.6, fontSize: 30, bold: true, color: K.prompt, fontFace: MONO });
    tb(s, v[1], { x: x + 0.22, y: y + 0.78, w: 1.95, h: 0.32, fontSize: 12, color: K.muted });
  });
  // 협업 흐름
  card(s, 6.0, 2.35, 2.6, 1.5, K.raised, "po");
  tb(s, "김태인  PO", { x: 6.2, y: 2.5, w: 2.3, h: 0.35, fontSize: 15, bold: true, color: K.command });
  tb(s, "문제, 설문, 기획서, 정책, 데모 대본, QA, 발표", { x: 6.2, y: 2.92, w: 2.25, h: 1.2, fontSize: 12 });
  card(s, 9.9, 2.35, 2.6, 1.5, K.raised, "dev");
  tb(s, "박기석  개발", { x: 10.1, y: 2.5, w: 2.3, h: 0.35, fontSize: 15, bold: true, color: K.command });
  tb(s, "서버, 웹, Android, iOS, Windows·맥 데스크톱, 배포", { x: 10.1, y: 2.92, w: 2.25, h: 1.2, fontSize: 12 });
  tb(s, "⇄", { x: 8.6, y: 2.75, w: 1.3, h: 0.5, fontSize: 26, color: K.prompt, align: "center" });
  tb(s, "문서로", { x: 8.6, y: 3.3, w: 1.3, h: 0.3, fontSize: 11, color: K.muted, align: "center" });
  const docs = [["기획서 → 이슈", "PO가 쓴 작업 18개를 이슈로 쪼갬"], ["정책", "동작, 값, 문구의 유일한 근거"], ["ADR", "기술 결정은 개발자가, 기록으로"], ["결정 기록", "누가 정했나: PO, AI 제안 수용, 개발 안"]];
  docs.forEach((d, i) => {
    const y = 4.2 + i * 0.58;
    tb(s, [{ text: d[0] + "  ", options: { color: K.prompt, bold: true } }, { text: d[1], options: { color: K.ink } }], { x: 6.0, y, w: 6.5, h: 0.42, fontSize: 13 });
  });
  s.addNotes("팀은 두 명입니다. 김태인이 문제와 정책, 데모 대본, QA를 맡고, 박기석이 서버와 다섯 플랫폼 앱을 만들었습니다. 저희는 말 대신 문서로 주고받았습니다. PO가 쓴 개발 전달 문서를 작업 18개로 쪼개 이슈로 넘기고, 기술 결정은 개발자가 ADR로, 서비스 동작은 정책으로 정했습니다. AI는 초안과 점검을 맡았고 결정은 사람이 했습니다. 디자이너 역할 에이전트와 다섯 번 피드백을 주고받기도 했습니다. 6일 동안 커밋 181개, PR 170개를 남겼습니다.");
}

// 10. 마무리 ------------------------------------------------------------
{
  const s = pres.addSlide({ masterName: "TERM" });
  frame(s, 10, "정리", "만들 수 있고 1분 안에 된다. 원하는지는 아직 모른다", "근거의 한계를 세 칸으로 나눴다 (발표 메모 7절)");
  const cols = [
    ["확인한 것", K.prompt, ["저장하는 곳 2곳 이상: 11/12", "바로 찾는다: 2/12", "데모를 막는 결함 0건"]],
    ["추론한 것", K.command, ["AI에 넘기는 순간이 문제", "흩어짐과 다시 넣기가 원인", "넘기면 결과가 나아짐"]],
    ["모르는 것", K.notice, ["응답자가 AI를 쓰는지", "직접 고르기를 원하는지", "여러 기기를 쓰는 사람 수"]],
  ];
  cols.forEach((c, i) => {
    const x = 0.85 + i * 3.95;
    card(s, x, 2.35, 3.7, 2.3, K.raised, "col-" + i);
    tb(s, c[0], { x: x + 0.3, y: 2.55, w: 3.1, h: 0.4, fontSize: 18, bold: true, color: c[1] });
    tb(s, c[2].map((t, j) => ({ text: t, options: { bullet: true, breakLine: j < c[2].length - 1 } })), { x: x + 0.3, y: 3.1, w: 3.15, h: 2.0, fontSize: 15, paraSpaceAfter: 10 });
  });
  tb(s, [{ text: "그렙 ~ $ ", options: { color: K.prompt, bold: true } }, { text: "질문", options: { color: K.command, bold: true } }],
    { x: 0.85, y: 5.2, w: 6, h: 0.4, fontSize: 20 });
  s.addNotes("정리하겠습니다. 오늘 데모는 만들 수 있고 1분 안에 된다는 것까지 보여 드립니다. 사람들이 원한다는 것은 아직 보여 드리지 못합니다. 확인한 것, 추론한 것, 모르는 것을 나눠 두었습니다. 감사합니다. 질문 받겠습니다.");
}

pres.writeFile({ fileName: OUT }).then((f) => console.log("written", f));
