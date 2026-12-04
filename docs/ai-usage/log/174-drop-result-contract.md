# 2026-12-04 · 두더지 놓기 결과를 core가 돌려주게 하기(#336 2-2)

- 작성자: Kiseok과 AI
- 이슈·PR: #336, #373(2-1) 위에 쌓음
- 커밋: 없음(커밋 전)

> **요약** 데스크톱 두더지 창이 넘긴 것을 빠른 창 core가 저장하고, 합친 결과(`SaveTally`)를 터미널 상태 `finishedDrops`에 요청 id로 낸다. 웹 `DropReceiver`는 터미널 결과 줄을 세지 않고 이 결과를 두더지에 보낸다. 터미널 화면 계약에 행동 `relayedDrop`·`relayedPaste`와 상태 `finishedDrops`를 더했다.

## 사용 도구

Claude Code(Claude Opus 5.5), Swift 6.4.2(Windows), carti-RIBs-Swift 0.3.1 bridge-gen, Vitest, tsc

## 요청

- 2부 계획에서 2-2 계약 변경(터미널 행동에 `dropID`, 상태에 묶음 결과)을 승인했다

## AI 산출물

- core 터미널
  - 행동 `relayedDrop(id:files:)`·`relayedPaste(id:text:)`, 상태 `finishedDrops`(최근 4건), `FinishedDrop`(id, 결과 또는 nil)
  - `TerminalSaveCommands`: `drop`·`paste`가 `relayID`를 받아 다 끝나면 결과를 냄(로그인 없음·세션 만료는 nil, 취소는 내지 않음). 줄과 문구는 그대로
- 생성물: `bash Scripts/bridge-gen.sh`(웹 Swift 코덱·TS, Android Swift 코덱·Kotlin)
- 웹
  - `DropReceiver`: 줄 세기 삭제, `onFinished(finishedDrops)`로 id가 같은 결과를 보냄. nil이면 `unavailable`. 30초 안에 답이 없으면 모두 `응답 없음`
  - 어댑터가 `relayedDrop`·`relayedPaste`를 보냄
  - 화면 props에서 `finishedDrops`를 뺌(그리지 않음)
- 문서: DSK-002 구현 줄·이력

## 사람의 판단

- 2-2 계약 변경을 승인했다
- 아래 테스트 변경을 보고받고 승인했다
  - core: 새 `TerminalRelayedDropTests` 5개
  - 웹 `drop-relay.test.ts`: 줄 세기 테스트 3개를 코어 결과를 쓰는 테스트로 바꾸고, 시간 초과는 모두 `응답 없음`으로 바꿈, `결과 없이 답하면 unavailable` 추가
  - 웹 `adapter.test.tsx`: 두더지가 넘긴 것이 `filesDropped`·`pasted` 대신 `relayedDrop`·`relayedPaste`(요청 id 포함)로 가는지로 바꿈. 상태 고정값에 `finishedDrops: []` 추가

## 검증

- core Terminal(Windows) 271개 통과
- 웹 `vitest run` 393개 통과, `tsc`는 이 PC의 오래된 BridgeJS 산출물 때문에 나는 앞선 오류 3개(`app.ts`) 말고 없음
- `bash Scripts/bridge-gen.sh --check`, `check-architecture`, `check-policy-acceptance`, `check-docs` 통과

## 검증하지 못한 것

1. 실제 Windows 데스크톱 앱에서 두더지에 놓아 카드가 맞게 뜨는지 보지 못했다
2. Android는 생성물만 바뀌었다. 빌드는 CI에서 확인한다

## AI의 오류와 정정

1. core 테스트를 먼저 썼지만 구현 전에 돌려 실패를 확인하지 않았다
2. Android 데모 인터랙터(`DemoTerminalInteractor`)의 행동 switch에 새 행동을 넣지 않아 CI Android 빌드가 실패했다. 무시하도록 더했다
3. Android 테스트 `채널코덱JSON과화면계약JSON을널없이비교하면_같은지`가 채널 전용 칸 `finishedDrops` 때문에 실패했다. 이 칸은 화면 계약 JSON(ADR-0018)에 일부러 넣지 않았으므로 테스트 비교에서 뺐다

## 발견 사항

1. 행동 `filesDropped`·`pasted`에 `dropID`를 더하는 계획 대신 새 행동 두 개를 두었다. 생성 TS가 선택 값도 필수 필드(`string | null`)로 만들어, 기존 행동을 고치면 화면에서 놓는 모든 곳과 테스트가 함께 바뀌기 때문이다
2. 시간 초과 때 이제는 일부 결과를 알 수 없어 모두 `응답 없음`으로 센다. 예전에는 그때까지 찍힌 줄만큼은 셌다
3. 로그인이 끝난 빠른 창에 놓으면 예전에는 30초 뒤 `응답 없음`이었고, 이제는 바로 `로그인 필요` 카드가 뜬다

## 근거 링크

이슈 #336, DSK-002, ADR-0019, ADR-0020
