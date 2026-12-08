# 2026-12-07 · iOS·맥 휴지통과 두더지 놓기를 Repository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 열 번째 PR이다. iOS·맥이 함께 쓰는 설정 › 휴지통 어댑터(`HTTPTrashClient`)가 `TrashAPI` 대신 `TrashRepository`를, 맥 두더지 놓기(`MacDropSaver`)가 `SaveBatch` 대신 `SaveRepository`를 쓴다. 구현은 앱 조립(`GrepIOSApp`·`MacQuickScreens`·`MacAppDelegate`)이 만든다. 공유 저장(iOS·Android)은 다음 PR로 나눴다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#391 머지 후 다음 영역 진행.

## AI 산출물

- `HTTPTrashClient(authService:trashRepository:)`, `MacDropSaver(saveRepository:…)`
- iOS `FeatureLoggedInAdapter`·맥 `GrepMacPlatform`의 `GrepData` 의존을 `ItemDomain`으로, 앱 대상에 `ItemData` 추가
- 이전 계획: 보관함·설정·데스크톱 `Shared/Data`는 3단계 재배치에서 옮긴다고 정리

## 사람의 판단

- 다음 영역 진행 지시

## 검증

맥 `tuist test GrepMacPlatform`, `GrepMac` 앱 빌드, iOS `Grep` 앱 빌드, `check-architecture.sh`·`check-docs.sh` 통과.

## AI의 오류와 정정

1. `switch` 대상 식에 뒤따르는 클로저를 붙여 문법이 모호해졌다. `each:` 이름을 붙여 먼저 받은 뒤 `switch`로 나눴다.

## 근거 링크

없음(커밋 전)
