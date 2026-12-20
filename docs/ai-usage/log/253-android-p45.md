# 2026-12-20 · Android 전체 리뷰 P4·P5 결정 사항 반영

- 날짜: 2026-12-20
- 주제: 전체 리뷰 #333 P4·P5 Android 결정 사항 및 코어 2차 계약 연동

## 무엇을 했나

- 기기 밝은/어두운 테마(`isSystemInDarkTheme()`)를 `LoggedInPalette`·`TerminalColors`·`LoggedOutView`에 반영하고, 설정의 빈 `바꾸기` 버튼을 제거해 `기기 설정 따름`으로 표시했다(U16-B-05, COM-012).
- 로그인 진행 중(`isSigningIn`)에 진행 표시와 `로그인 창 여는 중…` 문구를 추가했다(U16-A-09).
- `ShareFailureStore`에 `ownerSubject`를 저장해 다른 계정에서 꺼낼 때 걸러 내도록 했다(U3-C-02).
- `LoggedInTabContainer`에 단계별 `BackHandler`(선택 중 → 선택 비우기, 보관함·설정 → 터미널)를 추가했다(U16-A-07).
- 설정 탭 재진입 시 다시 받기·불러오기 실패 줄(`✗ 불러오지 못함 · 다시`, U16-A-13)과 `이 기기 로그아웃`의 확인 대기 선취소(U16-A-01)를 구현했다.
- 보관함에 전체 건수(`total`, U5-B-09), 고르기 실패 줄(`✗ 고르기 안 됨 · 다시`, U16-A-11), 이미지 격자 처리 상태·태그 및 썸네일 만료 재시도(U8-B2-05·U16-A-14)를 연결했다.
- 터미널에 선택 줄 `묶음 _`·칩 눌러 빼기·`모두 해제`(U14-B-06), 목록 `→ 고치기 N` 클릭 실행(U14-B-07), 입력줄 안내 문구 통일(U14-B-10), 5건 초과 확인 낱말 버튼(U14-B-13), 줄 메뉴 `이것만 넘기기` 조건(`selection.isEmpty()`, U14-B-14), `도움말` `· 자세히: 설명 찾기`(U14-B-03b), `samplesFailed`·`고침`/`태그 지움` 띄어쓰기·COM-005 200건 초과·연결 0개·`oneNumberOnly` `연결 끊기 131`·`formatMegabytes` 올림·치던 글 보존(`SubmittedPreservingInput`)을 반영했다.

## 사람 판단

- 모든 동작·문구 변경은 전체 리뷰 #333에서 사용자가 확정한 결정(정책 동기화 PR #463)을 따랐다.

## 검증

- Android 전체 단위 테스트(`.\gradlew.bat -q test`) 통과.
- `Scripts/check-docs.sh`, `Scripts/check-policy-acceptance.sh` 통과.
