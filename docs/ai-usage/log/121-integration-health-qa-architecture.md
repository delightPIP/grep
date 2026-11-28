# 2026-11-28 · 통합: /health DB 접촉, QA 결함 6건, 구조 규칙, 정책 구현 위치

- 작성자: @carti1108
- 이슈·PR: #176 #198 #196 #197 #199 #200 #201
- 커밋: 31fea1e, ceb07ae, 28e0a0a, b62880c

> **요약** 통합 세션에서 /health DB 접촉(#197), QA 결함 후보 6건 수정(#199), 구조 규칙 문서와 CI 구조 검사(#200), 정책 구현 위치와 QA 상태 정리(#201)를 했다. 결함 3건의 방식(샘플 겹침, 영구 삭제 수, 남은 원본)은 사용자가 AI 추천안을 골랐다.

## 사용 도구

Claude Code(Claude Opus 5.5), superpowers·core-dev(commit-rules, tdd-integrity 훅)·docs 스킬, Docker(swift:6.4.2, postgres:17-alpine), Testcontainers

## 요청

남은 이슈를 정리하고 웹·서버 쪽 남은 일을 끝내기. 열린 이슈 최신화, QA 결함 수정, #196 구조 규칙.

## AI 산출물

- #199: BUG-01(겹치는 샘플은 같은 자료 값에 `#sample`), BUG-02(V8 `bundles.purged_count`), BUG-04(V9 `orphan_objects`와 매일 재시도), BUG-05(이어 쓰기 다음 쪽 시점), BUG-06(멱등 재응답 휴지통), BUG-07(묶음 넣기 `FOR SHARE`). 건마다 실패 테스트 먼저
- #200: `docs/architecture.md`, `Scripts/check-architecture.sh`, CI architecture 잡
- #201: 정책 6개 구현 위치, ARC-004 규칙 5 열린 질문, QA 보고 BUG 상태
- 이슈 정리: #176·#95·#110 닫기, #147·#179 갱신

## 사람의 판단

- BUG-01·02·04 방식은 AI가 세 안을 내고 사용자가 추천안을 고름
- 기존 테스트 기대값 변경 2건(마이그레이션 목록, 샘플 실패 유도 방법)은 훅 경고 뒤 사용자가 승인
- QA 질문 정책(Q-4·5·6)은 PO 결정(H-7, 발표 뒤)을 확인하고 미룸
- CI 속도 개선은 발표 뒤로 미룸

## 검증

- 서버 전체 테스트(CI), 코어 Terminal 262건(Docker), 실제 Supabase에 V8·V9 적용 확인(`flyway_schema_history`)
- Render 배포 `/health` 확인. 구조 검사는 위반 4종을 넣은 임시 저장소로 잡는지 확인

## AI의 오류와 정정

1. BUG-01을 처음에 같은 자료 열을 비우는 방식으로 짰으나 DB 검사 제약(링크·파일은 두 열 필수)에 걸렸다. 같은 동작을 `#sample` 접미사로 바꿨다
2. 사용자가 #197을 머지했다고 했을 때 실제로는 열려 있음을 확인해 알렸다
3. Render 배포 여부를 웹 번들 이름으로 판별하려 했으나 #195가 웹 번들을 바꾸지 않아 판별할 수 없었다. 사용자 대시보드로 확인했다
4. #196이 가리킨 `handoff-format.md`는 제품의 넘길 글 형식 문서라 고치지 않고 `architecture.md`에 모듈 칸 규칙을 뒀다

## 발견 사항

1. Render(공개 저장소 주소로 만든 서비스)가 main 머지 두 번을 자동 배포하지 않았다. Manual Deploy가 필요했다
2. Render 앞단이 Wasm을 brotli로 압축해 27.9MB를 7.5MB로 보낸다. "Wasm 미리 압축" 할 일이 필요 없다
3. tdd-integrity 훅이 기존 테스트 기대값 변경을 잡아 사람 승인을 거치게 했다

## 근거 링크

#197 #199 #200 #201, 31fea1e ceb07ae 28e0a0a b62880c
