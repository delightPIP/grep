# 2026-12-21 · iOS 공유 백그라운드 전송 세션 나누기·이벤트 완료 처리·백그라운드 비우기

- 날짜: 2026-12-21
- 주제: 전체 리뷰 #333 iOS 지적(#407) U13-A-06·07

## 무엇을 했나

- 백그라운드 전송 세션 이름을 앱(`com.unwrap.grep.share-upload`)과 공유 확장(`…share-upload.ext.<UUID>`)으로 나눴다. 같은 이름의 세션이 두 프로세스에 동시에 있지 않게 한다(U13-A-07).
- 앱 대리자(`GrepAppDelegate`)가 `handleEventsForBackgroundURLSession`을 받아 그 세션을 다시 만들고, `urlSessionDidFinishEvents`가 오면 완료 처리기를 부른 뒤 대기열을 다시 비운다(U13-A-07).
- 대기열 비우기를 `ShareUploadService` 하나로 모았다. 앱이 앞으로 나올 때, 전송 이벤트를 받을 때, 백그라운드 작업이 돌 때 같은 비우기를 쓰고, 비우는 동안 `beginBackgroundTask`로 시간을 받는다.
- 앱이 뒤로 갈 때 대기열이 남았으면 `BGAppRefreshTask`(`com.unwrap.grep.share-drain`)를 예약해, 앱을 열지 않아도 대기열을 비운다. 남으면 다시 예약한다(U13-A-06). Info.plist에 `UIBackgroundModes: fetch`와 허용 작업 이름을 더했다.
- 앱 실행기는 앱 대리자가 만든다. 화면 없이 백그라운드로 깨어날 때도 로그인 인스턴스와 대기열 비우기가 붙어 있게 하고, 로그인 인스턴스를 앱과 함께 써 토큰 갱신이 겹치지 않게 했다.

## 사람 판단

- 사용자가 "완료 처리 + 백그라운드 비우기"를 골랐다(대안: 완료 처리만, 지금대로 두기). ADR-IOS-009 결정 3을 보강하는 ADR은 본문 승인 뒤 따로 남긴다.

## 검증

- `xcodebuild test -only-testing:GrepPlatformTests` 72건 통과(새 테스트: 확장 세션 이름, 다른 세션 이름 거르기).
- `Grep` 스킴(공유 확장 포함) 시뮬레이터 빌드 통과. 빌드된 Info.plist에 백그라운드 모드와 작업 이름이 들어간 것을 확인했다.
- 실제 백그라운드 깨어남(전송 이벤트·BGTask)은 시뮬레이터에서 재현하지 못해 실기기 확인이 남았다.
