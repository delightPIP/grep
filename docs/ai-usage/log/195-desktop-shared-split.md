# 2026-12-08 · 데스크톱 Shared 나누어 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 3단계 세 번째 PR이다. 데스크톱 피처의 `Shared`는 업무 계약과 화면 판단이 섞여 있어 둘로 나눴다. 링크 확인(`MoleLinkRepository`·`MoleLinkLookup`·`MoleLinkRepositoryImpl`)은 `/items/lookup`을 쓰므로 Item 영역(`ItemDomain`·`ItemData`)으로, 두더지 판단(`MoleLogic`·`MoleSession`·카드·`ViewJSON`)은 `Features/Desktop/Sources`의 `FeatureDesktop`으로 옮겼다. `DesktopDomain`·`DesktopData`는 없어졌다. 이전 계획의 업무 영역 표에서 `MoleLink` 영역을 빼고 Item에 넣었다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#395 머지 후 다음 영역 진행.

## AI 산출물

- `core/Core/Domain/Item/Sources/MoleLinkRepository.swift`(계약·결과 값), 구현·테스트는 `core/Core/Data/Item`
- 두더지 판단과 테스트를 `core/Features/Desktop/Sources`·`Tests`로, 모듈 이름 `FeatureDesktop`. `MoleLinkLookup`을 쓰는 곳을 위해 `ItemDomain`을 다시 내보낸다
- 맥(`Project.swift`, 두더지·플랫폼·앱)과 웹(`Package.swift`, `MoleBridge`)의 import·의존 갱신

## 사람의 판단

- 다음 영역 진행 지시

## 검증

core `FeatureDesktop` 테스트와 Item Data 테스트, 맥 `tuist test GrepMacPlatform`·`FeatureMacMole`, `GrepMac` 앱 빌드, `check-architecture.sh`·`check-docs.sh` 통과. 웹 wasm 빌드는 이 Mac에 툴체인이 없어 CI로 확인한다.

## AI의 오류와 정정

없음.

## 근거 링크

없음(커밋 전)
