# 2026-11-30 · 발표 덱 PPTX·PDF 파일

- 작성자: TAENI(PO) 요청, Claude Code 작성
- 이슈·PR: #356
- 커밋: 없음(커밋 전)

> **요약** 발표 덱(Claude 아티팩트)을 PowerPoint 파일과 PDF로 만들어 `docs/planning/presentation-deck/`에 넣었다. PPTX에는 영상 두 개(사용법 0:48, 홍보 1:35)와 발표자 메모가 들어 있다. 파일로 만들어 PR에 올리는 것은 PO가 정했다.

## 사용 도구

Claude Code(Claude Opus 5.5), pptx 스킬(pptxgenjs 3.12.0, validate.py), Chrome headless(PDF 인쇄), Keynote(PPTX 화면 확인), AVFoundation(영상 표지 장면).

## 요청

발표 덱을 pptx와 pdf 파일로 만들어 PR에 올려 달라고 했다.

## AI 산출물

- `docs/planning/presentation-deck/grep-presentation-2026-12-01.pptx`(11장): 글자는 고칠 수 있는 텍스트 상자, 5·6장은 영상(첫 장면 그림을 표지로), 모든 장에 발표자 메모
- `docs/planning/presentation-deck/grep-presentation-2026-12-01.pdf`(11쪽): 아티팩트 덱과 같은 화면. 영상 자리는 첫 장면 그림과 "발표에서 재생" 표시
- 아티팩트 덱도 고침: 마지막 장 쪽 번호 줄바꿈, 홍보 영상 표지 장면(1초 → 3초)

## 사람의 판단

- 파일 형식(pptx, pdf)과 PR에 함께 올리는 것을 정함

## 검증

- pptx 스킬의 `validate.py` 통과
- Keynote로 PPTX를 열어 PDF로 내보내 11장을 확인했다. 넘치는 글자는 없었다. 7장 "약점도 안다" 줄이 표와 멀어 위로 옮겼다
- PDF 11쪽을 그림으로 펼쳐 확인했다

## 검증하지 못한 것

1. PowerPoint에서 직접 열어 본 것은 아니다. 글꼴은 맑은 고딕(Malgun Gothic)과 Consolas로 지정했다. 이 글꼴이 없는 맥에서는 다른 글꼴로 바뀌어 줄바꿈이 조금 달라질 수 있다
2. Keynote가 내보낸 PDF에서는 5·6장 영상 자리가 비어 보였다. PPTX 안에 영상 두 개와 표지 그림은 들어 있다. PowerPoint 발표 화면에서 재생되는지는 확인하지 못했다

## 발견 사항

1. Keynote는 임시 폴더(`/private/tmp`)의 파일을 열지 못해서, 작업 폴더에 잠시 복사해 열고 확인 뒤 옮겼다
