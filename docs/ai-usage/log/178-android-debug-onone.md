# 2026-12-04 · Android debug Swift 빌드 앱이 바로 꺼지는 원인 찾고 고치기

- 작성자: Kiseok과 AI
- 이슈·PR: 없음(#364 때 본 증상)
- 커밋: 없음(커밋 전)

> **요약** Swift를 debug(`-PswiftConfiguration=debug`)로 빌드한 APK가 시작하자마자 꺼졌다. debug(`-Onone`) `libGrepBridge.so`는 `libswiftSwiftOnoneSupport.so`에 의존하는데, Gradle이 APK에 싣는 Swift 런타임 목록(`swiftRuntimeLibs`)에 이 파일이 없었다. debug일 때만 이 파일을 싣게 했다. release 빌드는 바뀌지 않는다.

## 사용 도구

Claude Code(Claude Opus 5.5), WSL Ubuntu 24.04(Swift 6.4.2, Android Swift SDK, Gradle), readelf

## 요청

- 디버그 APK가 왜 꺼지는지 원인을 찾고, 고치라고 했다

## AI 산출물

- `android/bridge/build.gradle.kts`: `swiftConfiguration == "debug"`이면 SDK에서 `libswiftSwiftOnoneSupport.so`도 복사

## 사람의 판단

- 원인을 보고받고 수정을 지시했고, 검증 결과와 로그를 보고 PR을 승인했다

## 검증

- `readelf -d`: debug `libGrepBridge.so`만 `libswiftSwiftOnoneSupport.so`를 NEEDED로 갖고, release는 갖지 않는다
- WSL에서 `:app:assembleDebug -PswiftConfiguration=debug`로 만든 APK에 `lib/arm64-v8a/libswiftSwiftOnoneSupport.so`가 들어 있다. APK 안 `.so`의 NEEDED 가운데 APK에 없는 것은 Android 시스템 라이브러리(`libc`·`libm`·`libdl`·`liblog`·`libandroid`)뿐이다

## 검증하지 못한 것

1. 기기·에뮬레이터에서 실행해 보지는 않았다

## AI의 오류와 정정

없음

## 발견 사항

1. CI PR 검사는 debug Swift로 디버그 APK를 만들지만 실행하지 않아 이 문제를 잡지 못한다
2. 기본값(release Swift)으로 만든 디버그·배포 APK는 영향이 없다

## 근거 링크

ADR-0015, #364
