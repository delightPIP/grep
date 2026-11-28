# 2026-11-29 · Android 입력줄 위 땅굴 두더지와 출력 맨 위 터미널 머리

- 작성자: @carti1108
- 이슈·PR: #234
- 커밋: 없음(커밋 전)

> **요약** iOS #233과 같은 화면을 Android에 만들었다. core가 줄마다 정하는 두더지 동작(`mole`)을 읽어, 입력줄 위 땅 한 줄에서 두더지가 찾기·저장·넘기기·틀림마다 움직인다. 출력 맨 위에는 첫 화면과 같은 두더지 머리(한 문장 포함)와 `· 자료 N건`, `· 명령 전체: 도움말`을 늘 둔다.

## 사용 도구

Claude Code(Opus 5.5), WSL Ubuntu-24.04(Swift 6.4.2, Swift Android SDK, OpenJDK 21), Android Emulator(`Medium_Phone_API_37.0`, x86_64).

## 요청

#234를 확인하고 진행하되, 에뮬레이터에서 Example(데모) 앱으로 확인하라고 했다.

## AI 산출물

- Kotlin `:feature:terminal:ui`: `TerminalBurrowScript.kt`(웹 `stepsFor`·`dig`·`popAt`·RESET 차례표), `TerminalBurrow.kt`(땅·하늘·두더지·둔덕·`!`/`?`·문서·흙 튀김 그리기, 애니메이션 배율 0이면 멈춤, `ON_STOP`에서 서 있는 모습으로), `TerminalIntroBlock.kt`, `TerminalWelcomeBlocks.kt`의 `TerminalHeadBanner`(한 문장 추가), `TerminalModels.kt`(`TerminalMoleCue`, `showsIntro`, `itemCountLine`), `TerminalView.kt`(땅굴을 목록 위에 겹치고 머리를 늘 둠)
- Kotlin `:feature:terminal:adapter`: `TerminalStateDecoder.kt`가 `mole`을 읽음
- Swift 데모: `DemoTerminalScenario.moleTour`(찾기→저장→넘기기→틀림 줄을 3초마다 그림)
- 테스트: `TerminalBurrowScriptTest.kt` 10건, `TerminalIntroTest.kt` 4건, `TerminalMoleDecoderTest.kt` 2건

## 사람의 판단

- 확인은 실제 서버가 아니라 데모 앱으로 하라고 했다.

## 검증

- WSL `./gradlew -PswiftAbis=x86_64 test :app:assembleDebug :feature:terminal:demo:assembleDebug`: 통과(터미널 모듈 단위 테스트 36건, 새 16건)
- WSL `swift test --disable-sandbox`: 15/15 통과
- 에뮬레이터 데모 `moleTour`: 찾기(둔덕을 남기며 반대쪽으로 가서 `!`와 문서), 저장(가운데에서 받아 묻음), 넘기기(문서를 던짐), 틀림(`?`와 고개 젓기) 확인. 출력이 하늘 뒤로 비치고 맨 아래 줄은 땅굴 위에 놓임
- 에뮬레이터 `animator_duration_scale 0`: 두더지가 서 있는 모습으로 멈춤(확인 뒤 1로 되돌림)
- 에뮬레이터 `welcome`·`recentAndSearch`: 0건 첫 화면은 머리 없이 첫 화면, 자료가 있으면 머리가 맨 위에 보임

## 검증하지 못한 것

1. TalkBack으로 두더지 버튼 읽기(`그렙 두더지`, 누르기 힌트)는 확인하지 않았다.
2. 두더지 누르기(`poke`)는 손으로 눌러 보지 않았다. 차례는 단위 테스트로만 봤다.
3. 설치 직후 첫 실행에서 데모 화면이 한동안 비어 보였다. 다시 띄우니 정상이었고 원인은 찾지 않았다.

## AI의 오류와 정정

- `adb exec-out screencap`으로 찍은 화면이 모두 비어서 앱 문제로 의심했다. 홈 화면과 다른 시나리오를 `adb emu screenrecord screenshot`으로 찍어 비교해 보니 정상이었다.
- 로컬 빌드를 release로 돌려 데모 Swift 파일 세 개만 바꿨는데도 9분 넘게 걸렸다. 다음부터는 CI처럼 `-PswiftConfiguration=debug`로 돌린다.
