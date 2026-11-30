# 그렙 맥 앱

메뉴 막대 앱이다. 두더지 창(항상 위)과 빠른 창(iOS와 같은 화면)을 띄운다. 구조는 [ADR-0021](../docs/adr/ADR-0021-mac-app-swift-native.md)을 따른다.

## 빌드

```bash
cd mac
tuist generate --no-open
xcodebuild -workspace GrepMac.xcworkspace -scheme GrepMac -destination 'platform=macOS' build
```

로그인 값(`SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`)은 iOS와 같은 `ios/Config/Secrets.xcconfig`에서 읽는다. 파일이 없으면 로그인 창을 열지 않는다.

테스트:

```bash
tuist test GrepMacPlatform --no-selective-testing
tuist test FeatureMacMole --no-selective-testing
```

## 받기

GitHub Actions `mac-dmg` 워크플로가 `.dmg`를 만든다. `mac-v<버전>` 태그를 올리면 릴리스에 붙는다. 태그 전에 `Project.swift`의 `appVersion`을 태그 버전으로, `buildNumber`를 1 올린다. 둘이 다르면 워크플로가 멈춘다. 워크플로는 저장소 secret `SUPABASE_URL`·`SUPABASE_PUBLISHABLE_KEY`가 있어야 돈다(값은 `web/.env.local`과 같다).

## 첫 실행 경고

Apple 개발자 등록 없이 ad-hoc 서명만 해서 처음 열 때 "확인되지 않은 개발자" 경고가 뜬다(COM-005 규칙 7, #331 11번).

1. `그렙.app`을 응용 프로그램 폴더로 옮긴다.
2. Finder에서 앱을 Control-클릭하고 `열기`를 누른 뒤, 경고 창에서 다시 `열기`를 누른다.
3. 그래도 열리지 않으면 시스템 설정 → 개인정보 보호 및 보안에서 `그래도 열기`를 누른다.

## 맥에서 정한 값(#331 PO 결정)

| 항목 | 값 | 근거 | 코드 |
| :--- | :--- | :--- | :--- |
| 빠른 창 단축키 | `⌃⇧G` (`⌘⇧G`는 Finder `폴더로 이동`, Safari·Xcode `이전 찾기`와 겹쳐 쓰지 않음) | DSK-003 값 | `HotKey.quickDefault` |
| 두더지 카드 문구 | `트레이` 대신 `메뉴 막대`, 단축키는 `⌃⇧G` | DSK-001 맥 문구 | `MoleLogic(platform: .mac)` |
| 복사한 링크 알림 | 메뉴에서 켰을 때만 1초마다 `changeCount`를 본다. 기본 꺼짐 | COM-003 규칙 9 예외 | `ClipboardLinkWatcher.interval` |
| 서명 | ad-hoc 서명 | COM-005 규칙 7 | `Config/App.xcconfig`, `.github/workflows/mac-dmg.yml` |
