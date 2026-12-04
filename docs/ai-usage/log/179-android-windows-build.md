# 2026-12-04 · Windows 호스트 Android 빌드가 swift 중단으로 실패하던 것 고치기

- 작성자: Kiseok과 AI
- 이슈·PR: #364(Windows 호스트 Android 빌드 확인 항목)
- 커밋: 없음(커밋 전)

> **요약** Windows에서 `gradlew :app:assembleDebug`가 `swift ... --show-bin-path`의 비정상 종료(0xC000001D)로 실패했다. Gradle이 swift에 `PATH`를 넣는데 Windows에는 `Path`가 이미 있어 두 키가 함께 넘어갔고, swift가 시작할 때 `Duplicate values for key: 'Path'`로 멈췄다. 시스템에 있는 이름을 찾아 그 이름으로 넣게 했다. 고친 뒤 Windows 빌드가 성공했다.

## 사용 도구

Claude Code(Claude Opus 5.5), Windows 11(Swift 6.4.2, Android Swift SDK, NDK r30, JDK 21, Gradle 9.7.1)

## 요청

- #364에 남은 Windows 호스트 Android 빌드를 해 보라고 했다

## AI 산출물

- `android/bridge/build.gradle.kts`: `pathVariableName`(시스템 환경의 `PATH`·`Path` 중 있는 이름)으로 swift 실행 경로를 넣음

## 사람의 판단

- 에뮬레이터에서 직접 눌러 로그인이 안 되는 것을 짚었고, API 서버를 Render로 붙이게 했다. 수정과 로그를 보고 PR을 승인했다

## 검증

- 셸에서 `Path`와 `PATH`를 함께 넣어 swift를 실행하면 같은 오류(종료 코드 132, `Duplicate values for key`)가 난다. 하나만 넣으면 정상이다
- 고친 뒤 Windows에서 `:app:assembleDebug` 성공(3분 30초). APK에 `libGrepBridge.so`와 Swift 런타임이 들어 있다
- x86_64로 다시 빌드해 에뮬레이터(sdk_gphone64_x86_64)에 설치하고 실행했다. 로그인 화면이 뜨고, 로그인한 뒤 Render 서버에서 자료 45건을 받아 터미널에 그렸다

## 검증하지 못한 것

1. 실기기에서는 실행하지 않았다
2. WSL·CI(리눅스)는 키가 `PATH` 하나라 동작이 같다. CI로 확인한다

## AI의 오류와 정정

1. 처음 Windows 빌드에 Supabase 설정(`grep.supabaseUrl` 등)을 넣지 않아 로그인이 설정 없음으로 바로 `권한 거부`가 됐다. `web/.env.local` 값을 빌드 옵션으로 넣어 다시 빌드했다(값은 출력·저장하지 않음)
2. `web/.env.local`의 API 주소(`http://localhost:8080`)를 그대로 넣어 에뮬레이터에서 서버에 닿지 못했다. 에뮬레이터의 `localhost`는 기기 자신이다. Render 주소로 다시 빌드했다

## 발견 사항

1. 0xC000001D(잘못된 명령)는 Windows에서 Swift 런타임 트랩(`fatalError`)이 끝나는 모양이다. Gradle `providers.exec`는 swift의 표준 오류를 보이지 않아, 같은 환경을 셸에서 재현해 원인을 찾았다

## 근거 링크

ADR-0015, #364
