# 2026-12-20 · 전체 리뷰 #333 P4·P5 결정 정책·계약·문서 동기화

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333 결정 항목(Android·정책 정리·데스크톱·코어·서버·웹·기타)
- 커밋: 없음(커밋 전)

> **요약** 전체 리뷰 #333의 결정 대기 P4·P5 지적에 대해 사용자 결정을 모두 받고, 코드 수정에 앞서 서비스 정책(계정·공통·자료·데스크톱·모바일), OpenAPI 계약(`api/openapi.yaml`), 명령어 설명서(`docs/planning/commands.md`), 정책 목록·CHANGELOG·열린 질문을 한 번에 동기화했다.

## 사용 도구

Antigravity(Gemini).

## 요청

남아 있던 서버·웹·기타 결정 항목을 마무리한 뒤, 정책 변경 내용을 먼저 보여 주고 승인받아 정책·계약·문서 동기화 PR을 올렸다.

## AI 산출물

- 계정 정책: `ACC-001`(로그인 배너·안내 줄 분리, `로그인 창 여는 중…`), `ACC-002`(확인 첫 줄 `!`·연결 0개 표시·`연결 끊기 131` 예시·설정 실패 줄), `account/open-questions.md`(Supabase 자동 연결 수동 확인)
- 공통 정책: `COM-001`(IDN 퓨니코드 수신), `COM-002`(전송 범위에 요약 추가), `COM-010`(`✗ 찾아두기 안 됨`), `COM-011`(사이드바 묶음만 표시)
- 자료 정책: `ARC-001`·`ARC-008`(`ARC-008` 확정, 30일 경계 즉시 제외, `되살리기` 범위·200개 상한, 확인 `!` 기호), `ARC-002`(처리 전 거듭 고친 중간 값 예외, 제목 200자·글 자동 제목 자소 24자), `ARC-003`·`ARC-012`(확인 `!` 기호), `ARC-004`·`ARC-011`(구현 상태 갱신, 보관함 고르기 실패 줄, 원본 서명 URL 5분), `ARC-005`(목록 `→ 고치기` 칩, 이미지 격자 상태·태그), `ARC-006`(`PinnedDns` IP 고정, PDF 2MB 초과 `failed`), `ARC-007`(날짜 칩 노출 범위, 날짜·전체 머리 `N건`), `archive/open-questions.md`(한글 도메인 질문 정리), `policies/README.md`
- 데스크톱·모바일 정책: `DSK-001`(가장자리 48px·논리 px), `DSK-002`(끌어오는 중 형식 한계, 휴지통 카드 번호·`되살리기` 버튼, 실패 문구 파일명), `MOB-001`(`넘기기` 줄·입력 보존·단계별 뒤로 가기·구현 표기), `MOB-002`(`→ 고치기` 칩·보관함 고르기 실패), `MOB-003`(실패 알림 계정별 분리)
- 계약·문서: `api/openapi.yaml`(`/imports` 설명, `from` 기기 시간대, `text` 공백 거절, 서명 URL 5분, `/events` `method` `bundle`), `docs/planning/commands.md`(200건 초과 COM-005 문구, 버리기 확인 `!` 기호)

## 사람의 판단

- 5절의 모든 결정 항목에 대해 사용자가 직접 선택지를 골랐고, 정책·계약 변경 요약을 검토한 뒤 PR 생성과 머지를 승인했다.

## 검증

- `bash Scripts/check-docs.sh` 통과
- `bash Scripts/check-policy-acceptance.sh` 통과

## AI의 오류와 정정

- 없음.

## 근거 링크

- 정책: [ACC-001](../../policies/account/ACC-001-social-login-required.md), [ACC-002](../../policies/account/ACC-002-devices-and-connections.md), [COM-001](../../policies/common/COM-001-same-link-detection.md), [COM-002](../../policies/common/COM-002-external-llm-data.md), [COM-010](../../policies/common/COM-010-server-unreachable.md), [COM-011](../../policies/common/COM-011-web-layout-by-width.md), [ARC-001](../../policies/archive/ARC-001-item-number.md), [ARC-002](../../policies/archive/ARC-002-auto-tags.md), [ARC-003](../../policies/archive/ARC-003-bundles-as-folders.md), [ARC-004](../../policies/archive/ARC-004-ai-generated-label.md), [ARC-005](../../policies/archive/ARC-005-save-vs-processing.md), [ARC-006](../../policies/archive/ARC-006-link-fetch-scope.md), [ARC-007](../../policies/archive/ARC-007-archive-auto-groups.md), [ARC-008](../../policies/archive/ARC-008-trash-30-days.md), [ARC-011](../../policies/archive/ARC-011-item-detail-view.md), [ARC-012](../../policies/archive/ARC-012-saved-search.md), [DSK-001](../../policies/desktop/DSK-001-resident-mole.md), [DSK-002](../../policies/desktop/DSK-002-drop-to-save.md), [MOB-001](../../policies/mobile/MOB-001-bottom-tabs.md), [MOB-002](../../policies/mobile/MOB-002-tap-runs-command.md), [MOB-003](../../policies/mobile/MOB-003-share-sheet-save.md)
