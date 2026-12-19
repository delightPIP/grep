# 2026-12-19 · 서버 같은 파일 원본·올림 기록·연결 90일

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U18-A-07(일부), U18-B-01, U19-B-02
- 커밋: 없음(커밋 전)

> **요약** 같은 파일을 저장할 때 새 원본을 못 지우면 이미 판정한 `duplicate`·`inTrash`가 500이 되고 원본이 영구히 남던 것을 고쳤다. 영구 삭제한 파일의 올림 기록(파일 이름·크기)이 남던 것과, 90일 직전에 갱신한 연결 접근 토큰이 90일을 넘겨 통하던 것도 고쳤다.

## 사용 도구

Claude Code(Opus 5.5). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

사용자가 남은 계획을 순서대로 진행하라고 했다. 세 번째 단계의 서버 묶음이다.

## AI 산출물

- `SaveItemService.kt`: 같은 파일 판정 뒤 원본 삭제가 실패하면 결과는 그대로 주고 경로를 `orphan_objects`에 남긴다. 저장 실패 뒤 원본 삭제가 실패해도 처음 오류를 던진다(U18-A-07)
- `UploadRepository.recordOrphan`과 `JdbcUploadRepository` 구현
- `JdbcTrashRepository.purgeSql`: 지운 자료의 `uploads` 행도 같은 문에서 지운다(U18-B-01, ARC-008)
- `JdbcConnectionRepository.findActiveByAccess`: 만든 지 90일 지난 연결은 접근 토큰이 남아 있어도 거부한다(U19-B-02, ARC-009)
- 테스트 3개(`TrashApiTest` 2, `ConnectionsApiTest` 1)

## 사람의 판단

- 사용자가 남은 계획을 순서대로 진행하라고 했다. #333 P3 이하 지적 PR은 묻지 않고 올려 CI 통과 시 머지하기로 앞서 정했다.

## 검증

`./gradlew compileTestKotlin` 통과. 이 PC에 Docker가 없어 DB 테스트는 CI에서 돈다. 새 테스트가 고치기 전에 실패하는지는 로컬에서 확인하지 못했다. CI에서 서버 테스트가 통과했다.

## AI의 오류와 정정

- 처음에는 90일 경계를 SQL에서 `:now - make_interval(...)`로 셈해 연결 테스트 13개가 SQL 문법 오류로 실패했다(CI). 경계를 서버에서 셈해 값으로 넘기게 고쳤다.
- U18-A-07의 나머지(같은 파일 응답을 잃고 같은 키로 다시 보내면 400)는 고치지 않았다. 계약은 같은 키면 처음 결과를 준다고 하지만, 키와 기존 자료를 이을 자리를 새로 만들어야 해 저장 위치를 정해야 한다. 결정 목록에 올린다.
- 연결 미사용 30일을 마지막 발급 시각으로 셈하는 1시간 어긋남은 두었다. 접근 토큰이 1시간이라 결과가 같다.

## 근거 링크

- 정책: [ARC-008](../../policies/archive/ARC-008-trash-30-days.md), [ARC-009](../../policies/archive/ARC-009-ai-connection-read-scope.md)
