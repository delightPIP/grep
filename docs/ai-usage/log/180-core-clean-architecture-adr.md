# 2026-12-07 · core 클린 아키텍처 결정과 이전 계획

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** core 구조를 `apple-dev:microfeature-clean-architecture` 기준과 비교하고, 차이를 모두 고치기로 한 결정을 ADR-0029로 남겼다. 사용자가 단계별 PR, 동작마다 UseCase를 골랐다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`, `docs:adr-manager`, `docs:ai-usage` 형식.

## 요청

지금 core 구조를 스킬 기준과 비교하고, 차이를 모두 고치기로 했다.

## AI 산출물

- 구조 비교(화면 µFeature 껍데기는 맞고, UseCase 없음·API 직접 호출·Domain `Codable`·피처 세로 분할이 다름)
- ADR-0029, ADR-0018 상태 변경, `docs/architecture.md` 0절(목표 구조·import 표), `docs/planning/clean-architecture-migration-plan.md`

## 사람의 판단

- 이전 방식: ADR 먼저, 단계별 PR
- UseCase 범위: 그대로 넘기기만 하는 동작까지 모두
- ADR-0029 초안 승인

## 검증

`bash Scripts/check-docs.sh`.

## AI의 오류와 정정

1. 첫 비교를 로컬에 남아 있던 오래된 `chore/ribs-0.2.0` 브랜치 코드로 했다. 사용자가 RIBs 0.4.0이 이미 들어갔다고 짚어, `origin/main`에서 다시 확인하고 새 브랜치에서 작업했다. 결론의 큰 차이는 같았고, 화면 계약이 `Interface`로 옮겨진 점(ADR-0023·0028)을 ADR에 반영했다.

## 근거 링크

없음(커밋 전)
