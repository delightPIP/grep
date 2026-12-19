# 2026-12-19 · Android 화면 여덟 곳: 보관함 실패 줄·썸네일, 입력 칸 누르는 영역, 말줄임, 44dp, 고른 상태, 묶음 칩

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U16-A-03, U16-A-04, U16-A-05, U14-A-03, U14-A-04, U14-A-05, U14-A-08, U14-B-08
- 커밋: 없음(커밋 전)

> **요약** 보관함 실패 문구가 `불러오기 안 됨: 불러오기 안 됨`으로 두 번 찍히던 것, 목록 아래 `다시 시도`가 `더 보기`를 불러 아무 일도 안 하던 것, 격자 칸이 다른 자료의 앞 썸네일을 보이던 것을 고쳤다. 터미널은 입력 칸 테두리 안 어디를 눌러도 초점이 가고, 명령 격자 글이 말줄임으로 잘리고, 글자 줄 버튼이 44dp·버튼 역할을 갖고, 고른 행을 TalkBack이 `선택됨`으로 읽고, `→ 넘기기 또는 묶음 <이름>`의 `묶음 <이름>`이 따로 눌려 입력줄에 `묶음 `을 찍는다.

## 사용 도구

Claude Code(Opus 5.5). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

사용자가 #333 P4·P5 지적 고치기를 이어서 하라고 했다. Android 지적 가운데 결정 없이 고칠 수 있는 화면 묶음이다.

## AI 산출물

- `ArchiveView.kt`: 모델이 준 `불러오기 안 됨`을 한 번만 쓴다(U16-A-03). 목록 아래 `다시 시도`는 첫 쪽부터 다시 받는다. iOS와 같다(U16-A-04)
- `ArchiveImageGrid.kt`: 칸의 자료가 바뀌면 앞 썸네일을 먼저 비운다(U16-A-05)
- `TerminalCommandBar.kt`: 테두리·여백을 `decorationBox`(`terminalFieldFrame`)로 옮겨 칸 전체가 글 칸이다. 수정 양식·묶음 이름 칸도 같다(U14-A-03). 격자·압축 칩 글에 말줄임(U14-A-05)
- `TerminalHandoffBlocks.kt`, `TerminalItemListBlock.kt`, `TerminalWelcomeBlocks.kt`: 글자 줄 버튼 여섯 곳에 높이 44dp와 `Role.Button`(U14-A-04, 모바일 시안 규칙 9)
- `TerminalItemListBlock.kt`: 결과 행에 `selected`, 버튼 역할, `고르기`/`고르기 빼기` 동작 이름(U14-A-08)
- `TerminalModels.kt`, `TerminalStateDecoder.kt`, `TerminalBlockItem.kt`: 안내 줄의 두 번째 명령(`HintAlternative`)을 따로 누르는 곳으로 그린다(U14-B-08, MOB-002)
- 테스트 1개 추가

## 사람의 판단

- #333 P3 이하 지적 PR은 묻지 않고 올려 CI 통과 시 머지하기로 앞서 정했다.

## 검증

디코더 테스트가 구현 전에 실패(컴파일)하는 것을 확인했다. 이 PC에서 `./gradlew test`와 앱 컴파일 통과. 기존 테스트의 단언은 바꾸지 않았다.

화면 변경(누르는 영역, 44dp, 말줄임, TalkBack 읽기)은 테스트가 없고 에뮬레이터로도 보지 않았다.

## AI의 오류와 정정

- 글자 줄 버튼이 44dp가 되어 터미널 줄 사이가 넓어진다. 시안 규칙 9(터치 목표 44px)를 따랐다.
- iOS의 `묶음 <이름>`도 칩이 아니다(지적의 부차 항목). 이번에 고치지 않았다. Mac이 필요하다.
- 보관함 `다시 시도`는 더 보기가 실패했을 때도 첫 쪽부터 다시 받는다. core가 무엇이 실패했는지 알려 주지 않는다.

## 근거 링크

- 정책: [MOB-002](../../policies/mobile/MOB-002-tap-runs-command.md), [MOB-001](../../policies/mobile/MOB-001-bottom-tabs.md)(터치 목표 44px)
- 시안: [모바일 시안](../../planning/design-mobile-desktop.md) 규칙 9
