# 2026-11-30 · 앱 아이콘을 모두 두더지로(윈도우·맥·iOS·안드로이드·메뉴 막대)

- 작성자: 김태인(PO)과 AI
- 이슈·PR: 이 PR
- 커밋: 이 PR의 커밋

> **요약** 윈도우 설치 파일(exe) 아이콘이 갈색 동그라미뿐이라, PO 요청으로 AI가 땅굴 두더지 픽셀 그림으로 아이콘을 다시 만들었다. 이어서 아이콘이 없던 맥·iOS·안드로이드 앱에도 같은 그림을 넣었다. 그림과 색은 웹 `web/ui/burrow.tsx`의 것을 그대로 쓰고, 만드는 스크립트를 함께 남겼다.

## 사용 도구

Claude Code(Claude Opus 5.5), Python(Pillow), git, `gh`.

## 요청

PO가 "아이콘이 그냥 갈색 동그라미라서 아쉬워, 두더지 넣어주라 알아서"라고 했고, 이어서 "맥 앱 아이콘도 두더지로 바꿔줘", "iOS 앱 아이콘도 두더지로 바꿔줘, 안드로이드앱도 다", "메뉴 막대 아이콘도 두더지로 바꿔줘"라고 했다.

## AI 산출물

- `Scripts/make-app-icons.py`: 16x16 격자(노란 둥근 바탕 + 고개 내민 두더지 + 갈색 땅)를 정수 배로만 키워 윈도우 png·ico·icns, 맥·iOS `AppIcon` 에셋, 안드로이드 적응형 아이콘을 만든다
- `icon.ico`는 16·32·48·64·128·256을 크기마다 따로 넣어 작은 크기(트레이)에서도 흐리지 않게 했다
- 트레이 아이콘도 기본 창 아이콘을 쓰므로 같이 바뀐다
- 맥: `mac/App/Resources/Assets.xcassets/AppIcon.appiconset`을 만들고 `mac/Project.swift`에 리소스와 `ASSETCATALOG_COMPILER_APPICON_NAME`을 더했다. 큰 크기는 맥 아이콘처럼 둘레에 여백을 둔다
- 맥 메뉴 막대: 시스템 기호(`tray.and.arrow.down`) 대신 두더지 실루엣 템플릿 그림(`MenuBarIcon`, 16x12pt)을 `StatusMenu`에서 쓴다. 메뉴 막대 색에 맞춰 칠해지게 단색으로, 눈·코는 뚫고 아래에 땅 선을 둔다. 에셋이 없으면 원래 기호로 돌아간다. DSK-001 "두더지 `mark` 16px 아이콘"에 맞춘다
- iOS: `ios/App/Resources/Assets.xcassets/AppIcon.appiconset`(1024 한 장, 투명 없음)과 `ios/Project.swift` 리소스·`ASSETCATALOG_COMPILER_APPICON_NAME`
- 안드로이드: minSdk 28이라 `mipmap-anydpi-v26` 적응형 아이콘만 둔다. 바탕(노란 하늘·땅)과 앞면(두더지)을 나눠 기종마다 원·둥근 사각형으로 깎여도 두더지가 안전 영역 안에 있다. 108dp를 한 칸 4dp로 나눠 밀도마다 정수 배
- 모바일은 27x27 격자를 쓰고, iOS는 안드로이드 런처에 보이는 가운데 18칸만 쓴다

## 사람의 판단

- 그림은 AI에 맡겼다("알아서"). AI가 어두운 바탕은 두더지 테두리가 묻혀 노란 바탕으로 바꿨다

## 검증

- 밝은·어두운 바탕에 16·32·48·64px로 놓아 보고 두더지가 알아볼 수 있는지 눈으로 확인했다
- iOS는 둥근 모서리, 안드로이드는 원·둥근 사각형 모양으로 깎아 놓고 눈으로 확인했다
- 안드로이드: `aapt2 compile`·`link`로 리소스와 매니페스트가 묶이고 앱 아이콘이 `mipmap-anydpi-v26/ic_launcher.xml`로 잡히는 것을 확인했다

## 검증하지 못한 것

1. 실제 `tauri build`로 설치 파일을 만들어 설치해 보지는 않았다.
2. 윈도우 PC라 `tuist generate`·`xcodebuild`로 맥·iOS 앱을 빌드해 아이콘이 붙는지 보지 못했다.
3. 메뉴 막대 아이콘이 실제 맥 메뉴 막대에 뜨는 모습은 보지 못했다(밝은·어두운 바탕에 놓은 그림으로만 확인).
4. 안드로이드는 NDK가 없어 `assembleDebug`가 돌지 않아 실제 기기 런처에서는 보지 못했다.
