# 2026-11-30 · 맥 빠른 창 단축키 ⌃⇧G와 맥 카드 문구(#331 9·12번)

- 작성자: 기석과 AI
- 이슈·PR: #331
- 커밋: a1f64a3

> **요약** PO가 개발에 맡긴 맥 빠른 창 단축키를 `⌃⇧G`로 정하고, 맥 두더지 카드가 Windows 문구 대신 `메뉴 막대`·`⌃⇧G`를 쓰게 고쳤다. DSK-001·DSK-003의 `[미정]`·`<맥 단축키>` 자리를 채우고 구현 차이 비고를 정리했다.

## 사용 도구

Claude Code(Claude Opus 5.5), `docs:policy-manager`, `core-dev:commit-rules`, `gh`, Tuist.

## 요청

#331 PO 댓글의 13건을 모두 반영해 달라고 했다. 10건은 PO가 #339로 이미 정책에 반영해 두어, 남은 맥 단축키(9번)와 맥 카드 문구(12번)를 코드까지 반영했다.

## AI 산출물

- 맥 단축키 후보 3개(`⌃⇧G`, `⌥⌘G`, `⌃⌥G`)와 겹치는 곳 비교. `⌃⌥`는 VoiceOver 수식키와 겹친다
- core `MolePlatform`(`.windows`/`.mac`)으로 카드 문구를 고르는 구현과 테스트. Windows는 기본값이라 바뀌지 않는다
- `HotKey.quickDefault`를 `controlKey | shiftKey`로 바꾸고 맥 앱이 `MoleLogic(platform: .mac)`을 쓰게 함
- DSK-001·DSK-003 값·문구·비고·이력, 데스크톱 CHANGELOG, STATE 결정 로그, mac/README 값 표
- `check-policy-acceptance.sh`에 맥 단축키와 `메뉴 막대` 문구 어설션 추가

## 사람의 판단

- 맥 단축키는 `⌃⇧G`로 골랐다(기석, AI 추천 수용)
- `GlobalShortcutTests`의 `⌘⇧G` 기대값을 바꾸는 것을 승인했다(PO 결정으로 요구사항이 바뀜)

## 검증

- core Desktop `swift test` 통과(24건)
- `tuist test GrepMacPlatform`, `tuist test FeatureMacMole` 통과, `GrepMac` Debug 빌드 통과
- `bash Scripts/check-docs.sh`, `bash Scripts/check-policy-acceptance.sh` 통과

## 검증하지 못한 것

1. 실제 맥에서 `⌃⇧G`로 빠른 창을 열고 닫는 수동 확인은 하지 않았다.
2. 다른 앱의 메뉴 단축키와 겹치는지는 알 수 없다. Carbon 전역 단축키는 다른 앱이 먼저 건 전역 단축키만 실패로 알려 준다(DSK-003 비고).
