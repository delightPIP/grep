# 2026-11-29 · 데스크톱 Rust 테스트와 정책 합격 기준 검사를 CI에

- 작성자: @carti1108
- 이슈·PR: #322
- 커밋: a77718a

> **요약** CI에 데스크톱 Rust 검사가 없었고, 정책 합격 기준 검사는 등록된 규칙이 없어 아무것도 보지 않았다. Windows 러너의 `desktop` 잡과 정책 숫자 규칙을 넣고 빠진 Rust 테스트를 채웠다.

## 사용 도구

Claude Code(Opus 5.5), docs:adr-manager, core-dev:commit-rules·tdd-integrity 훅·bro, Docker(swift 6.4.2), WSL(Swift Wasm SDK).

## 요청

바로 할 수 있는 품질 일 중 데스크톱 CI와 정책 합격 기준 검사를 같이 진행하라고 했다.

## AI 산출물

- CI `desktop` 잡(`windows-latest`, `cargo test --locked`)
- `check-policy-acceptance.sh` 규칙: 데스크톱(COM-003 기본 꺼짐·8초, DSK-001 1시간, DSK-002 3초, DSK-003 단축키), 웹(COM-011 폭 경계 599·600·1008), 서버(ARC-008 30일, COM-004 20MB)
- Rust 테스트 4건: 설정 기본값·켜둔 설정 읽기(`Settings::from_json`으로 나눔), 숨기기 1시간, 기본 단축키
- `dev-team-config.md` 필수 검사 명령에 `cargo test`·정책 검사

## 사람의 판단

- 정책 숫자 규칙의 범위를 AI에 맡겼다.

## 검증

- `cargo test` 6건, 정책 검사(누락 0건), 문서 검사 통과
- CI 9개 잡 통과(`desktop` 2분 22초)

## AI의 오류와 정정

- 스크립트 틀 규칙이 다른 레포 경로(`Apps/Desktop`)를 가리켜 아무것도 검사하지 않고 있었다. 이 레포 경로로 바꿨다.
