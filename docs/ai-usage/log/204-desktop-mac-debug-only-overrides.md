# 2026-12-17 · 데스크톱·맥 배포 빌드에서 개발용 주소 덮어쓰기 가리기

- 작성자: kiseok
- 이슈·PR: #406 (전체 리뷰 #333의 지적 U9-A-10, U9-A-12 일부)
- 커밋: 없음(커밋 전)

> **요약** Windows 데스크톱은 배포 빌드에서도 환경 변수 `GREP_WEB_URL`로 띄울 웹 주소를 바꿀 수 있었고, 맥 앱은 UserDefaults로 서버·로그인 주소를 바꿀 수 있었다. 둘 다 개발 확인용이라 개발 빌드에서만 읽게 했다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

#333 리뷰 결과의 수정 계획 2단계(보안 묶음).

## AI 산출물

- `desktop/src-tauri/src/lib.rs`: `GREP_WEB_URL`을 `#[cfg(debug_assertions)]`에서만 읽음
- `mac/App/Sources/MacAppLauncher.swift`: `grepBaseURL`, `supabaseURL`, `supabasePublishableKey` 덮어쓰기를 `#if DEBUG`에서만 읽음
- `desktop/README.md` 한 줄

## 사람의 판단

- P3 이하 수정은 PR마다 묻지 않고 CI 통과 뒤 머지하는 방식 승인

## 검증

데스크톱은 `cargo check`(개발 프로파일) 통과. 맥은 Windows에서 빌드할 수 없어 CI `mac` 작업으로 확인한다. 컴파일 조건으로 가르는 변경이라 자동 테스트는 더하지 않았다. 배포 빌드를 만들어 환경 변수가 무시되는지 직접 보지는 않았다.

## AI의 오류와 정정

- 같은 묶음의 U9-A-09(빠른 창의 새 창 요청을 `about:blank`만 허용하고 나머지는 기본 브라우저로)는 넣지 않았다. 기본 브라우저를 여는 의존성이 새로 필요하고, 잘못되면 데스크톱 로그인 팝업이 막히는데 여기서는 창을 띄워 확인할 수 없다.
- U9-A-12 가운데 `localhost:5173` 권한을 개발용 파일로 나누는 일은 넣지 않았다. 배포 빌드가 환경 변수를 읽지 않으면 두더지 창이 그 주소를 띄울 길이 없어 뒤로 미뤘다.
- iOS에도 같은 `grepBaseURL` 덮어쓰기가 있다(`GrepIOSApp.swift`). 리뷰 지적에 없어 건드리지 않았다.

## 근거 링크

없음(커밋 전)
