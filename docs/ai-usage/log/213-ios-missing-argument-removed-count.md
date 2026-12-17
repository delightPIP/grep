# 2026-12-17 · iOS의 빠진 인자 오류 줄과 빠진 자료 경고 그리기

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U10-B-01, U15-A-02(iOS 쪽), U4-B-01(iOS 쪽)
- 커밋: 없음(커밋 전)

> **요약** iOS 터미널이 그리지 않던 줄 두 가지를 그린다. 번호나 검색어 없이 친 `열기`·`찾아두기`·`버리기`·`되살리기`·`고치기`·`묶음 <이름> 빼기`는 오류 줄이 없었고, `고르기 빼기`는 `고르기` 예시를 보였다. `넘기기 <묶음>`에서 지워진 자료가 빠져도 `! 빠진 자료 N건 (삭제됨)`이 나오지 않았다(ARC-003 규칙 10).

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

승인된 수정 계획의 4단계(플랫폼 P3). 사용자가 P3 이하 리뷰 수정 PR은 묻지 않고 진행하라고 했다.

## AI 산출물

- `TerminalStateMapper+Intro.swift`: 빠진 인자 문구를 `missingArgumentText`로 모으고 명령 여섯 개와 `고르기 빼기`를 더함. 글은 웹·Android와 같다
- `TerminalBlockRowModels.swift`, `TerminalStateMapper+Handoff.swift`, `TerminalHandoffBlockView.swift`: `removedCount`를 실어 `복사됨` 앞에 경고 줄
- `TerminalMissingArgumentMapperTests.swift`(새 파일): 테스트 3개(명령 여섯 개를 인자로 도는 것 1개 포함)

## 사람의 판단

- 없음(계획과 진행 방식은 앞에서 승인)

## 검증

iOS는 이 기기(Windows)에서 빌드할 수 없어 CI로만 확인했다. 그래서 새 테스트가 구현 전에 실패하는 것을 직접 보지 못했다. 기존 테스트 단언은 바꾸지 않았다(`TerminalHandoffPresentation`의 새 칸은 기본값 0). 기기와 시뮬레이터에서 화면을 띄워 보지 않았다.

## AI의 오류와 정정

- 모든 기기 로그아웃 뒤 문구(U16-A-08의 iOS 쪽)는 넣지 않았다. iOS `LoggedOut` 피처에는 테스트 타깃이 없어 실패하는 테스트를 먼저 둘 수 없다. 테스트 타깃을 만들지는 프로젝트 구성을 바꾸는 일이라 따로 정해야 한다.
- 자세히 보기 화면의 스피너(U12-A-02의 iOS 쪽)도 이 PR에 없다.

## 근거 링크

없음(커밋 전)
