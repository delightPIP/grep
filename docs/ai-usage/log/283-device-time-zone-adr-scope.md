# 2026-12-26 · ADR-0029 5단계 교차 리뷰 반영(기기 시간대, ADR 조정 범위)

- 작성자: kiseok
- 이슈·PR: 없음(ADR-0029 이전 계획 5단계)
- 커밋: 이 파일을 더한 커밋과 바로 앞 커밋

> **요약** 5단계 교차 리뷰의 P2 2건을 고쳤다. 앱을 켜 둔 채 기기 시간대를 바꿔도 터미널 시점 낱말과 보관함 날짜 묶음이 따라가게 했고, ADR-0036이 바꾸는 이전 결정의 범위를 정확히 적었다. 고칠 범위는 사람이 정했다.

## 사용 도구

Claude Code(Opus 5.6), `docs:adr-manager` 스킬, `swift test`, `xcodebuild`, Orca(코디네이터가 맡긴 작업).

## 요청

교차 리뷰(승인, P1 0건, P2 2건)의 P2만 최소로 고쳐 로컬 커밋한다. 푸시와 PR은 하지 않는다.

## AI 산출물

- `DeviceTime.system`이 `TimeZone.autoupdatingCurrent`를 쓴다. `timeZoneID`는 따로 준 이름이 없으면 읽을 때 `timeZone`에서 얻는다. 브라우저 이름을 따로 주는 웹은 그대로다
- `TimeInfrastructureTests` 타깃과 테스트 3건
- ADR-0036: ADR-0035의 결정 1·3·4, ADR-0034의 결정 3·4·6을 어떻게 바꾸거나 넓히는지 적었다. ADR-0035의 상태 줄과 목록 표에 부분 대체를 적었다

## 사람의 판단

- 고칠 항목과 방법(`autoupdatingCurrent`, 읽을 때 계산), ADR-0036을 `제안`으로 두는 것은 사용자가 정했다
- ADR-0035의 상태를 `일부 대체됨`이 아니라 `제안 (일부 대체됨: …)`으로 적은 것은 AI가 정했다. 두 ADR 모두 개발자 확인 전이기 때문이다. 사람이 아직 확인하지 않았다

## 검증

- 테스트를 먼저 써서 고치기 전에 3개 확인(따라가는 시간대인지, 오프셋, 이름)이 실패하는 것을 본 뒤 고쳤다
- `core/Core` 231건(전 228건), `core/App` 30건, `android/swift` 호스트 18건이 통과했다. 다른 화면 패키지는 `DeviceTime`을 쓰지 않아 다시 돌리지 않았다
- iOS 앱과 맥 앱이 Debug로 빌드됐다. iOS·맥 테스트는 다시 돌리지 않았다
- `check-architecture.sh`, `check-docs.sh`, `check-policy-acceptance.sh`가 통과했다

## 검증하지 못한 것

1. Android에서 앱을 켜 둔 채 시간대를 바꾸는 경우. Android가 쓰는 swift-foundation은 처음 읽은 시간대를 캐시에 들고 있고 스스로 다시 읽지 않는다(6.2 소스 확인). 앱을 다시 켜야 바뀔 것으로 보인다. 4단계까지 쓰던 `TimeZone.current`도 같은 캐시를 읽으므로 이번 수정으로 생긴 것은 아니다
2. 실제 기기에서 시간대를 바꿔 보지는 않았다. 테스트는 프로세스의 `TZ`를 바꿔 흉내 냈고 Darwin에서만 돈다
3. 웹 Wasm, Android Gradle, Linux 테스트는 CI에서 확인한다

## AI의 오류와 정정

1. 5단계에서 시점 낱말을 `DeviceTime`으로 옮기면서, 앱을 시작할 때 한 번 만드는 값에 `TimeZone.current`가 굳는 것을 놓쳤다. 전에는 명령을 칠 때마다 `TimeZone.current`를 읽었다. 기록 282의 "동작이 달라진 곳"에도 빠져 있었다. 리뷰가 찾았고, 실패하는 테스트로 재현한 뒤 고쳤다
2. ADR-0036은 ADR-0035의 결정 1만 바꾼다고 적었지만 결정 3·4도 바뀌었고, ADR-0034의 허용 목록과 `CommonDomain`의 범위도 넓어졌다. 리뷰가 찾아 고쳤다

## 근거 링크

- 설계: [ADR-0034](../../adr/ADR-0034-import-table-adjustments.md), [ADR-0035](../../adr/ADR-0035-access-token-provider-in-repositories.md), [ADR-0036](../../adr/ADR-0036-remote-data-source-dto.md)
- 앞 기록: [282](282-remote-data-source-dto-stage5.md)
