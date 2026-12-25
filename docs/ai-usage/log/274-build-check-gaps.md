# 2026-12-25 · 빌드·검사 빈틈: APK 라이브러리 검사, 정책 숫자 경계, 문서 앵커·참조 링크

- 작성자: kiseok
- 이슈·PR: #490(전체 리뷰 #333의 U6-A-03, U6-A-07 남은 부분, U6-A-11 남은 부분)
- 커밋: 없음(커밋 전)

> **요약** Android CI가 만든 APK에 필요한 `.so`가 다 들어 있는지 확인하는 단계를 넣었다. 정책 합격 기준 검사는 `8초`가 `18초`와도 맞던 것을, 문서 검사는 정책 번호 중복·`#앵커`·참조 스타일 링크를 보지 않던 것을 고쳤다. 고칠지 먼저 정하기로 한 U6-A-15는 실패 근거가 없어 그대로 두었다.

## 사용 도구

Claude Code(Opus 5.6), docs:ai-usage·core-dev:commit-rules 스킬, `gh`.

## 요청

이슈 #490의 세 지적을 실패하는 사례부터 확인하고 고쳐 로컬 커밋까지 한다. 맡은 폴더는 `.github/`, `Scripts/`, `android/bridge`다. U6-A-15는 실제 실패 근거가 없으면 건드리지 않고 판단만 적는다.

## AI 산출물

- `Scripts/check-apk-libs.sh`(새 파일): APK에 `libGrepBridge.so`가 있는지, 모든 `.so`의 ELF NEEDED가 같은 ABI 폴더나 Android 시스템 라이브러리에 있는지 본다. 시스템 라이브러리 이름은 따로 적지 않고 NDK sysroot의 최소 API(28) 폴더에서 읽는다
- `.github/workflows/ci.yml`: android 잡이 디버그 APK를 만든 뒤 이 검사를 돌린다. 전체 앱과 피처 데모 APK를 모두 본다. 스크립트가 바뀌어도 android 잡이 돈다
- `android/bridge/build.gradle.kts`: 런타임 목록 옆에 검사 위치를 적었다(주석만)
- `Scripts/check-policy-acceptance.sh`: 규칙에 적은 숫자가 더 긴 숫자의 일부와 맞지 않게 했다. 규칙마다 고치지 않고 검사 함수가 모든 규칙에 붙인다
- 같은 파일의 규칙 5개(COM-003 기본 꺼짐·8초, DSK-001 1시간, DSK-002 3초, COM-004 20MB)는 테스트 이름·주석이나 다른 테스트와도 맞아 어설션 줄과 맞게 좁혔다
- `Scripts/check-docs.sh`: 정책 번호 중복, 목록 표의 번호 중복(정책·ADR·AI 로그), `.md` 링크의 `#앵커`, 참조 스타일 링크(정의가 가리키는 파일·앵커, 정의가 없는 이름)를 본다

## 사람의 판단

- 이슈에서 맡는 폴더와 U6-A-15를 먼저 정할 항목으로 나눠 두었다

## 검증

- 정책 검사: 테스트의 값을 바꾼 사본 9건(8초→18초, 이름은 두고 값만 80000, 1시간→24시간, 20MB→120MB 등)을 옛 스크립트는 모두 통과시켰고 새 스크립트는 모두 잡았다. 규칙 속 숫자마다 앞에 1, 뒤에 0을 붙인 50건도 넣었다. 48건을 잡았고, 남은 2건은 `3600` 대신 `60 * 60` 쪽이 맞는 것이라 정상이다
- 문서 검사: 작은 문서 폴더에 넣은 위반 10건을 옛 스크립트는 모두 통과시켰고 새 스크립트는 모두 잡았다. 맞는 링크 등 통과해야 하는 7건은 그대로 통과했다
- 앵커 계산: 레포 문서 40개를 GitHub이 렌더링한 앵커 655개와 비교해 모두 같았다
- APK 검사: Swift Android SDK 6.4.2의 실제 arm64 런타임과 NDK r30의 `llvm-readelf`·시스템 라이브러리로 APK 모양의 압축 파일을 만들었다. 지금 목록이면 통과하고, `libswiftDispatch.so`(로그 105의 누락)·`libc++_shared.so`·`libGrepBridge.so`를 빼면 실패했다. 깨진 `.so`, NDK 없음, APK 없음은 종료 코드 2였다
- CI의 Linux용 NDK r30에도 같은 경로(`llvm-readelf`, API 28 폴더)가 있는 것을 압축 파일 목록으로 확인했다
- `check-docs.sh`, `check-policy-acceptance.sh`, `check-architecture.sh`가 레포에서 통과한다

## 검증하지 못한 것

1. Gradle이 만든 실제 APK로는 돌리지 못했다. 이 맥에 Android SDK와 Swift 툴체인이 없다. `libGrepBridge.so` 자리에는 `libFoundation.so` 사본을 썼다. 새 CI 단계는 PR의 android 잡에서 처음 돈다
2. PR은 debug, main 푸시는 release로 `.so`를 만든다. release APK 검사는 머지 뒤 main에서 처음 돈다
3. 참조 스타일 링크 가운데 `[이름]`만 쓴 축약형은 정의가 없어도 알리지 않는다. 대괄호를 쓴 보통 글과 구별되지 않는다

## AI의 오류와 정정

1. COM-003 기본 꺼짐 규칙을 처음 좁혔을 때 다른 테스트의 같은 어설션과도 맞아, 어설션을 지운 사본을 잡지 못했다. 설정 파일이 없는 경우의 테스트에만 맞게 다시 좁혔다
2. APK 검사의 첫 판은 변수 이름 바로 뒤에 한글을 붙여 macOS bash 3.2에서 메시지가 깨졌다. `${이름}`으로 고쳤다

## 발견 사항

1. U6-A-15(CI의 Swift SDK 설치에 Dockerfile과 같은 우회가 없음)는 고치지 않았다. 2026-11-27부터 2026-12-25까지 실패로 끝난 CI 실행 22건에서 Swift 툴체인·SDK 설치 단계가 실패한 것은 없다
2. `android/app`에 ABI 제한이 없어 AndroidX의 `libandroidx.graphics.path.so`가 x86·x86_64·armeabi-v7a 폴더에도 들어갈 수 있다. 이 폴더에는 `libGrepBridge.so`가 없어, 그 ABI를 쓰는 기기에서는 설치된 뒤 실행하다 꺼질 수 있다. 맡은 폴더 밖이고 실제 APK로 확인하지 못해 고치지 않았고, 검사도 `libGrepBridge.so`가 한 폴더에라도 있으면 통과한다

## 근거 링크

이슈 #490, 원래 이슈 #409·#410, 앞선 수정 #452, 로그 105·178·237
