# 2026-12-04 · iOS 공유 저장이 core 저장 묶음을 쓸 수 있는지 확인(#336 2-3)

- 작성자: Kiseok과 AI
- 이슈·PR: #336, #373(2-1)·#374(2-2) 다음
- 커밋: 없음(커밋 전)

> **요약** iOS 공유 저장(`CoreShareSaver`)은 core 저장 묶음(`SaveBatch`)을 쓰지 않고 지금처럼 `ItemsAPI`와 `ShareQueueRules`를 직접 쓴다. 코드는 바꾸지 않았다.

## 사용 도구

Claude Code(Claude Opus 5.5)

## 요청

- #336 2부 계획 2-3: iOS 공유 저장이 같은 저장 묶음을 쓸 수 있는지 확인(공유 확장 메모리 한도 안에서)

## AI 산출물

- 확인 결과와 근거(이 기록)

## 사람의 판단

- 쓰지 않는다는 결론을 승인했다

## 검증

- 코드 읽기만 했다: `ios/Platform/Sources/CoreShareSaver.swift`, `ios/Platform/Sources/ShareQueue.swift`, `core/Core/Data/Sources/SaveBatch.swift`, `ios/Project.swift`

## 검증하지 못한 것

1. 공유 확장의 실제 메모리 사용량은 재지 않았다. 새 모듈을 싣지 않으므로 바뀌지 않는다

## AI의 오류와 정정

없음

## 발견 사항

1. 공유 대기열은 칸마다 정해 둔 멱등 키(`entry.idempotencyKey`)로 다시 보내 두 번 저장되지 않게 한다. `SaveBatch`는 저장할 때마다 새 키(`UUID()`)를 만들어, 쓰면 재시도 때 두 번 저장될 수 있다
2. 대기열은 칸 하나씩 저장하고 칸마다 결과(완료·다시 시도·거절, 공유 시트에 보일 결과, 실패 이유)가 필요하다. `SaveBatch`는 여러 건을 합친 결과를 돌려준다. 취소도 대기열은 다시 시도, 묶음은 서버 오류로 센다
3. 공유 확장은 이미 `GrepPlatform`을 거쳐 `GrepData`를 싣고 있어 메모리는 걸림돌이 아니다

## 근거 링크

이슈 #336, MOB-003, COM-001, DSK-002
