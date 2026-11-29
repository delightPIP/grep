# 2026-11-29 · 두더지 판단을 core Desktop 피처로 옮기기

- 작성자: @carti1108
- 이슈·PR: #316, #324
- 커밋: bca24c7

> **요약** 두더지 카드·복사한 링크 판단·놓기 결과 요약을 core `Features/Desktop`으로 옮기고, 두더지 창은 빠른 창 core에 통로로 묻고 받은 카드를 그리기만 하게 했다(ADR-0020). 두더지 창에 Wasm을 또 싣지 않는 방식과 나중에 바꿀 수 있게 통로로 감싸는 것은 사람이 정했다.

## 사용 도구

Claude Code(Opus 5.5), docs:adr-manager, core-dev:commit-rules·tdd-integrity 훅·bro, Docker(swift 6.4.2), WSL(Swift Wasm SDK).

## 요청

#316을 바로 진행하라고 했다. Wasm을 또 추가한다는 설명이 어렵다며 쉽게 다시 설명하게 했고, 나중에 바꿀 수 있게 추상화하라고 했다.

## AI 산출물

- ADR-0020
- core `DesktopDomain`: `MoleLogic`, 문구, 화면 JSON(`MoleEvent(viewJSON:)`, `MoleOutput`). 테스트 23건
- Wasm `moleHandle`, 빠른 창 `MoleBrainHost`, 두더지 화면은 소식 보내기·카드 그리기·시킨 일만
- 정책 검사 경로·CI 경로

## 사람의 판단

- 판단을 빠른 창 core에 맡기는 안을 고르고, 통로로 감싸 나중에 바꿀 수 있게 하라고 했다.
- 두더지 화면 테스트 다시 쓰기를 승인했다(문구 검사는 core 테스트로 옮김).
- 개발판에서 마우스 올림 카드와 파일 놓기 카드가 뜨는 것을 확인했다.

## 검증

- core 23건, 웹 405건, `tsc`, 구조·문서·정책 검사 통과
- CI 9개 잡 통과(Linux Wasm 빌드 포함)

## 검증하지 못한 것

1. 배포 뒤 설치판에서의 동작

## AI의 오류와 정정

- ADR 초안에 자리 계산도 core로 옮긴다고 썼다. Rust가 Swift core를 부를 수 없어 어댑터에 남기는 것으로 바로잡았다.
- Windows에서 Wasm을 빌드하려다 PackageToJS 플러그인 오류(`stderr`)로 실패했다. WSL에서 빌드해 결과물만 복사했다.
- 다른 모니터의 두더지 화면을 찍지 못해 사람에게 확인을 부탁했다.
- 처음 설명에서 Wasm·통로 같은 말을 풀지 않아 사람이 다시 설명하게 했다.
