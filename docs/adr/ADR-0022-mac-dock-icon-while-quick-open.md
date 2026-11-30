### ADR-0022 맥 앱은 빠른 창이 열려 있는 동안만 Dock에 아이콘을 보인다
- 상태: 채택
- 날짜: 2026-11-30
- 영역: 공통

> **요약** 맥 앱은 ADR-0021대로 메뉴 막대 앱(`LSUIElement`)으로 뜨고, 빠른 창을 열 때 활성 정책을 `.regular`로, 닫을 때 `.accessory`로 바꾼다. 빠른 창이 열려 있는 동안만 Dock과 `⌘Tab`에 그렙이 보인다. Windows 빠른 창이 열려 있을 때만 작업 표시줄에 뜨는 것과 같다(DSK-003 규칙 9).

#### 배경

Windows는 두더지 창에 `skip_taskbar`를 걸고 빠른 창에는 걸지 않아, 빠른 창이 열려 있을 때만 작업 표시줄에 뜬다. 맥은 앱 전체가 `LSUIElement`라 빠른 창을 열어도 Dock과 `⌘Tab`에 나오지 않아 다른 앱에서 돌아오기 어려웠다. DSK-001 규칙 13(#350)은 맥에서 Dock 아이콘으로 다시 실행하는 경우를 적었는데 Dock 아이콘이 없었다.

#### 결정

1. `Info.plist`의 `LSUIElement`는 그대로 둔다. 앱이 켜지면 Dock에 나오지 않는다(ADR-0021 결정 1).
2. 빠른 창을 열 때 `NSApp.setActivationPolicy(.regular)`, 닫을 때(`Esc`, 닫기 단추, 단축키·두더지 다시 누르기) `.accessory`로 바꾼다. 판단은 `QuickWindow.activationPolicy(isOpen:)`에 둔다.
3. 켜진 앱을 다시 실행하면(Dock 아이콘, Finder·Launchpad·Spotlight) `applicationShouldHandleReopen`에서 DSK-001 규칙 13대로 두더지를 다시 보이고 빠른 창을 연다.

#### 고려한 대안

| 대안 | 기각 이유 |
| :--- | :--- |
| Dock에 늘 아이콘을 보인다(`LSUIElement` 빼기) | 앱이 켜져 있는 동안 늘 Dock을 차지해 Windows(빠른 창이 열려 있을 때만 작업 표시줄)와 다르다 |
| 지금처럼 Dock에 보이지 않는다 | 빠른 창을 열어도 `⌘Tab`으로 돌아올 수 없고, 규칙 13의 Dock 경로가 없다 |

#### 결과

- 얻는 것: 빠른 창이 다른 앱처럼 Dock·`⌘Tab`에 잡힌다. 평소에는 메뉴 막대에만 있다.
- 비용: 빠른 창을 닫는 모든 길이 `hideQuick()`을 거쳐야 Dock 아이콘이 남지 않는다.

#### 관련

ADR-0021(맥 앱은 Swift 네이티브), DSK-001 규칙 13, DSK-003 규칙 9, #350, #353
