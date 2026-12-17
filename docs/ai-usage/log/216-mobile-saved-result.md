# 2026-12-17 · Android·iOS 담기 줄에 처리 결과 두기

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U8-B-01(Android·iOS 쪽)
- 커밋: 없음(커밋 전)

> **요약** 담기 줄의 `· 요약 생성 중`이 처리가 끝나면 사라지기만 하던 것을 Android와 iOS에서도 고쳤다. 같은 자리에 한 줄 요약, `! 본문 못 가져옴: <이유>`, `! 요약 못 만듦  제목·출처만 넘김`을 둔다(ARC-005 규칙 10). 웹은 #425에서 고쳤다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

승인된 수정 계획의 4단계(플랫폼 P3). 사용자가 P3 이하 리뷰 수정 PR은 묻지 않고 진행하라고 했다.

## AI 산출물

- Android `TerminalStateDecoder.kt`: `savedResultLine`. `TerminalItemDetailDecoder.kt`의 이유 낱말 함수를 같이 씀
- iOS `TerminalStateMapper+Keep.swift`: `savedResult`. `TerminalStateMapper+Detail.swift`의 이유 낱말 함수를 같이 씀
- 테스트: Android `TerminalStateDecoderTest` 1개(네 상태를 한 번에 봄), iOS `TerminalSavedResultMapperTests.swift`(새 파일) 6개

## 사람의 판단

- 없음(계획과 진행 방식은 앞에서 승인)

## 검증

Android 테스트가 구현 전에 실패하는 것을 확인했다(결과 줄 없이 `저장됨`만 나옴). 구현 뒤 `./gradlew test`와 `:app:assembleDebug` 통과. iOS는 이 기기에서 빌드할 수 없어 CI로만 확인했고, 새 테스트가 구현 전에 실패하는 것은 보지 못했다. 기존 테스트 단언은 바꾸지 않았다. 에뮬레이터와 시뮬레이터에서 화면을 띄워 보지 않았다.

## AI의 오류와 정정

- 본문 못 가져옴 이유가 없이 온 자료(`blocked`인데 이유가 비어 있음)는 아래 줄을 두지 않는다. 웹과 같다.

## 근거 링크

없음(커밋 전)
