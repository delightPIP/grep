# 2026-12-17 · Android 로그아웃이 이 기기만 끊게 하기

- 작성자: kiseok
- 이슈·PR: #398 (전체 리뷰 #333의 P2 지적 U17-A-01)
- 커밋: 없음(커밋 전)

> **요약** Android의 `로그아웃`이 Supabase `/auth/v1/logout`을 `scope` 없이 불러, 기본값 `global`로 계정의 모든 기기 세션이 끊기고 있었다. `signOut`은 `scope=local`, `signOutEverywhere`는 `scope=global`을 적어 보내게 나눴다(ACC-002 규칙 3·4).

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

#333 리뷰 결과의 수정 계획 1단계(결정이 필요 없는 P2).

## AI 산출물

- `android/bridge/src/main/kotlin/com/unwrap/grep/core/AndroidAuthPort.kt`: `signOut`과 `signOutEverywhere`가 범위를 따로 넘기고, `revokeSession`이 `?scope=`를 늘 붙인다
- `android/bridge/src/test/kotlin/com/unwrap/grep/core/AndroidAuthPortSignOutTest.kt`: 로컬 HTTP 서버(JDK `HttpServer`)로 로그아웃 요청의 경로와 쿼리를 확인하는 테스트 2개
- `PlatformPortsTest.kt`의 `InMemorySessionStorage`를 새 테스트 파일에서도 쓰도록 `internal`로 바꿨다. 단언은 바꾸지 않았다

## 사람의 판단

- 이슈를 먼저 올리고 수정을 시작하라는 지시, PR 진행 승인

## 검증

새 테스트 2개가 고치기 전에 실패하는 것을 먼저 확인했다(요청이 `scope` 없이 나감). `:bridge:testDebugUnitTest` 통과. Supabase의 범위 처리는 supabase/auth `internal/api/logout.go`에서 확인했다. `scope`는 쿼리에서 읽고, 비어 있으면 `global`이다. 실제 기기 두 대로 다른 기기 세션이 남는지는 확인하지 않았다.

## AI의 오류와 정정

- 리뷰어의 "한 줄 고치기" 제안은 `signOutEverywhere`가 `signOut`을 그대로 부르는 점을 놓쳤다. `signOut`만 `local`로 바꾸면 `로그아웃 모든기기`가 다른 기기를 끊지 못한다. 검증자가 잡아 둘을 나눴다.
- 만료된 접근 토큰으로 로그아웃하면 서버가 거절해 폐기가 일어나지 않는 경우는 이번에 다루지 않았다(#398 "같이 볼 것").

## 근거 링크

없음(커밋 전)
