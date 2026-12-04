# 2026-12-04 · 여러 건 저장과 결과 합치기를 core 저장 묶음으로(#336 2-1)

- 작성자: Kiseok과 AI
- 이슈·PR: #336, #372(3부) 위에 쌓음
- 커밋: 없음(커밋 전)

> **요약** 놓은 것을 하나씩 저장하고 결과를 `저장됨 N · 이미 저장됨 → N번 · 실패 이유`로 합치는 일을 core GrepData `SaveBatch`와 GrepDomain `SaveTally`로 모았다. 터미널 끌어다 놓기와 맥 두더지 놓기(`MacDropSaver`)가 이를 쓴다. `MoleDropResult`는 `SaveTally`의 별칭이 됐다. 화면 계약과 터미널 문구는 그대로다.

## 사용 도구

Claude Code(Claude Opus 5.5), Swift 6.4.2(Windows)

## 요청

- #336 2부 계획(2-1 core 저장 묶음과 맥, 2-2 웹 계약 변경, 2-3 iOS 확인)을 보고 진행을 승인했다. 2-2의 계약 변경(터미널 행동에 `dropID`, 상태에 묶음 결과)도 함께 승인했다.

## AI 산출물

- core
  - GrepDomain `SaveTally`(저장됨·이미 저장됨과 번호·휴지통·실패 이유)
  - GrepData `SaveBatch`(링크·글은 바로 저장, 파일은 업로드 자리 → 올리기 → 저장, 건마다 콜백, 세션 만료·취소면 멈춤)와 `SaveTally.add(_:)`
  - 새 테스트 타깃 `GrepDataTests`
  - 터미널 `drop`이 `SaveBatch`를 씀. 파일 바이트 올리기(`FilePort`)만 터미널에 남김
  - `MoleDropResult`를 `SaveTally`의 별칭으로
- 맥: `MacDropSaver`가 놓은 것을 `SaveBatch.Item`으로 바꾸고 올리기만 함. 자체 `Tally`와 저장 차례 삭제

## 사람의 판단

- #336 2부를 2-1 → 2-2 → 2-3으로 나눠 진행하고, 2-2의 계약 변경을 승인했다

## 검증

- core(Windows): GrepData `SaveBatchTests` 6개(구현 전 컴파일 실패 확인), GrepDomain 17개, Terminal 266개, Desktop 33개 통과, App 빌드 성공
- `bash Scripts/check-architecture.sh`, `bash Scripts/check-policy-acceptance.sh` 통과
- 기존 테스트 어설션은 고치지 않았다(맥 `MacDropSaverTests` 그대로)

## 검증하지 못한 것

1. 맥: Windows라 빌드·테스트하지 못했다. CI에서 확인한다

## AI의 오류와 정정

1. `SaveBatch.Outcome`을 `Sendable`로 두지 않아 테스트가 컴파일되지 않았다. 더했다

## 발견 사항

1. 맥은 파일 업로드 자리 받기가 취소되면 `서버 오류`로 셌고, 터미널은 멈췄다. 묶음은 취소를 `.cancelled`로 넘기고, 합칠 때는 맥처럼 `서버 오류`로 센다. 터미널은 건별 콜백에서 멈춘다
2. 맥은 글이 링크 하나면 링크로 저장하고(`LinkText`), 터미널 붙여 넣기는 `KeepCommand`가 고른다. 이 차이는 묶음 밖(요청 만들기)에 두었다

## 근거 링크

이슈 #336, DSK-002, COM-004 규칙 3·8
