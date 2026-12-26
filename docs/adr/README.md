# ADR (설계 결정 기록)

그렙에서 대안을 비교해 고른 설계·기술 결정을 남긴다. 기록·조회·대체 절차는 `docs:adr-manager` 스킬을 따른다.

## 번호 체계 (멀티 플랫폼)

- 여러 플랫폼에 걸친 공통 결정은 이 폴더에 `ADR-<네 자리 번호>-<영문-슬러그>.md`로 둔다. 번호는 프로젝트 전체 순번이다.
- 한 플랫폼에만 해당하는 결정은 플랫폼 폴더에 `ADR-<플랫폼 접두어>-<세 자리 번호>-<영문-슬러그>.md`로 둔다.
- 번호는 모든 ADR 폴더를 통틀어 겹치지 않고, 재사용하지 않는다.
- 새 ADR은 [ADR 틀](../templates/adr.md)을 복사해 쓰고, 아래 "ADR 목록" 표에 한 줄을 추가한다.

## 플랫폼과 접두어

| 접두어 | 플랫폼 | 폴더 |
|---|---|---|
| BCK | 백엔드 | `backend/` |
| WEB | 웹 | `web/` |
| IOS | iOS | `ios/` |
| AND | Android | `android/` |

플랫폼이 정해지면 이 표에 행을 추가하고(예: 웹 `WEB`, 백엔드 `BCK`) 같은 이름의 하위 폴더를 만든다.

## 작성 규칙

1. 채택한 ADR은 내용을 고치지 않는다. 결정이 바뀌면 새 ADR을 쓰고, 옛 ADR의 `- 상태:` 줄만 `대체됨 (→ 새 번호)`로 바꾼다.
2. "고려한 대안"과 기각 이유가 없으면 ADR로 쓰지 않는다.
3. 결과에는 얻는 것과 비용을 함께 쓴다.

## ADR 목록

| 번호 | 제목 | 상태 | 날짜 |
|---|---|---|---|
| [ADR-0001](ADR-0001-api-contract-first.md) | 프론트엔드와 백엔드는 OpenAPI 계약으로만 연결하고, 서비스 규칙은 서버가 최종 판정한다 | 채택 | 2026-11-25 |
| [ADR-BCK-002](backend/ADR-BCK-002-postgres-and-object-storage.md) | 자료와 작업 큐는 Postgres 하나에, 파일은 오브젝트 스토리지에 둔다 | 채택 | 2026-11-25 |
| [ADR-BCK-003](backend/ADR-BCK-003-kotlin-spring-boot.md) | 서버 언어는 Kotlin, 프레임워크는 Spring Boot로 한다 | 일부 대체됨 (결정 4 → ADR-BCK-018) | 2026-11-25 |
| [ADR-BCK-004](backend/ADR-BCK-004-modular-monolith-hexagonal.md) | 서버는 기능별 모듈러 모놀리스로 만들고, 모듈 안은 포트와 어댑터로 나눈다 | 채택 | 2026-11-25 |
| [ADR-BCK-005](backend/ADR-BCK-005-image-text-llm-vision.md) | 이미지 글자 읽기(F16)는 서버가 LLM 비전으로 하고, 앱이 기기에서 읽은 글자는 함께 받는다 | 채택 | 2026-11-25 |
| [ADR-BCK-006](backend/ADR-BCK-006-supabase-without-lock-in.md) | DB, 인증, 파일 저장소는 Supabase를 쓰고, Supabase 전용 기능에는 묶이지 않는다 | 채택 | 2026-11-25 |
| [ADR-WEB-007](web/ADR-WEB-007-react-views-swift-core-tauri.md) | 웹 클라이언트는 React 뷰와 carti-RIBs-Swift 공유 코어로 만들고, 데스크톱은 Tauri로 감싼다 | 채택 | 2026-11-25 |
| [ADR-BCK-008](backend/ADR-BCK-008-server-small-llm-summary.md) | 요약은 서버 처리 워커에서 소형 LLM으로 만들고, 북마크로 가져온 자료는 처음 열거나 넘길 때 만든다 | 일부 대체됨 (결정 4 → ADR-BCK-014, 결정 2 → ADR-BCK-017) | 2026-11-25 |
| [ADR-IOS-009](ios/ADR-IOS-009-share-sheet.md) | iOS에서 공유로 받기는 네이티브 공유 확장으로, 보내기는 시스템 공유 시트로 한다 | 일부 대체됨 (결정 1의 받는 종류 → ADR-0031) | 2026-11-25 |
| [ADR-AND-001](android/ADR-AND-001-share-intent-receiver.md) | Android에서 공유로 받기는 `ACTION_SEND` 인텐트 필터를 둔 투명 액티비티로 한다 | 일부 대체됨 (결정 1의 받는 종류 → ADR-0031) | 2026-11-28 |
| [ADR-0010](ADR-0010-monorepo-top-level-folders.md) | 앱 코드는 이 저장소에 두고 계약·서버·공유 코어·플랫폼별 앱을 최상위 폴더로 나눈다 | 채택 | 2026-11-26 |
| [ADR-0011](ADR-0011-free-tier-deploy-portable.md) | 데모 단계 배포는 Render 무료(서버)·Cloudflare Pages(웹)·Supabase로 하고, 옮기기 쉽게 만든다 | 대체됨 (결정 2 → ADR-0016) | 2026-11-26 |
| [ADR-WEB-012](web/ADR-WEB-012-popup-login-broadcast-channel.md) | 웹 로그인은 팝업으로 하고, 결과는 콜백 페이지가 BroadcastChannel로 넘긴다 | 대체됨 (→ ADR-WEB-013) | 2026-11-26 |
| [ADR-WEB-013](web/ADR-WEB-013-login-popup-close-as-cancel.md) | 웹 로그인 창 닫힘은 그렙 창이 포커스를 되찾는 것으로 알고, 바로 취소로 처리한다 | 채택 | 2026-11-26 |
| [ADR-BCK-014](backend/ADR-BCK-014-gemini-flash-free-tier.md) | 발표까지 요약·태그·글자 읽기 LLM은 Gemini Flash 무료 등급으로 한다 | 채택 | 2026-11-27 |
| [ADR-BCK-015](backend/ADR-BCK-015-mcp-oauth-authorization-server.md) | AI 도구 연결(MCP)은 그렙 서버가 OAuth 인가 서버가 되어 연결마다 토큰을 준다 | 채택 | 2026-11-27 |
| [ADR-BCK-016](backend/ADR-BCK-016-gemini-embedding-pgvector.md) | 뜻이 가까운 찾기는 Gemini 임베딩을 처리 워커에서 만들고 pgvector에 둔다 | 채택 | 2026-11-27 |
| [ADR-BCK-017](backend/ADR-BCK-017-imports-background-low-priority.md) | 가져온 자료도 백그라운드에서 요약하되, 직접 저장한 자료보다 뒤에 처리한다 | 채택 | 2026-11-28 |
| [ADR-BCK-018](backend/ADR-BCK-018-mcp-server-without-sdk.md) | MCP 서버는 SDK 없이 Spring MVC에서 JSON-RPC로 직접 만든다 | 채택 | 2026-11-28 |
| [ADR-0015](ADR-0015-mobile-feature-modules-per-issue.md) | iOS·Android 앱은 공유 코어의 피처마다 UI·Adapter·Example 모듈로 만들고, 웹 이슈가 끝날 때마다 짧은 브랜치로 따라간다 | 채택 | 2026-11-27 |
| [ADR-0016](ADR-0016-server-serves-web-keep-awake.md) | 데모 배포에서 웹은 서버가 함께 내보내고, 무료 서버는 외부 핑으로 깨워 둔다 | 채택 | 2026-11-28 |
| [ADR-0017](ADR-0017-core-archive-settings-features-data-module.md) | 공유 코어는 보관함·설정을 피처로 따로 두고, 서버 API 클라이언트를 GrepData 모듈로 모은다 | 일부 대체됨 (결정 6 → ADR-0018) | 2026-11-28 |
| [ADR-0018](ADR-0018-core-packages-per-feature.md) | 공유 코어는 Core·피처·App 패키지로 나누고, 피처 안은 Shared(Domain·Data)와 Main·하위 모듈로 나눈다 | 대체됨 (→ ADR-0029) | 2026-11-28 |
| [ADR-0019](ADR-0019-desktop-shell-loads-deployed-web.md) | 데스크톱 앱은 배포 웹 주소를 창에 띄우고, 두더지 창은 웹의 mole.html, 네이티브는 OS 기능만 맡는다 | 일부 대체됨 (맥 → ADR-0021) | 2026-11-28 |
| [ADR-0020](ADR-0020-desktop-mole-logic-in-core.md) | 두더지 판단은 core Desktop 피처가 맡고, 두더지 화면은 통로로 소식을 보내고 받은 카드를 그린다 | 채택 | 2026-11-29 |
| [ADR-0021](ADR-0021-mac-app-swift-native.md) | 맥 데스크톱 앱은 Swift 네이티브로 만들고, 빠른 창은 iOS SwiftUI 화면을 macOS로 함께 빌드해 쓴다 | 채택 | 2026-11-29 |
| [ADR-0022](ADR-0022-mac-dock-icon-while-quick-open.md) | 맥 앱은 빠른 창이 열려 있는 동안만 Dock에 아이콘을 보인다 | 채택 | 2026-11-30 |
| [ADR-0023](ADR-0023-app-channel-bridge-gen-contracts.md) | 웹은 carti-RIBs-Swift 앱 채널로 화면을 잇고, core 화면 계약은 bridge-gen 규칙에 맞춘다 | 일부 대체됨 (포트 → ADR-0024) | 2026-12-04 |
| [ADR-0024](ADR-0024-ports-shell-provided.md) | core 플랫폼 포트는 앱 채널 ShellProvided 규칙에 맞추고, 웹은 포트를 TS 셸로 구현한다 | 채택 | 2026-12-04 |
| [ADR-0025](ADR-0025-android-app-channel-screens.md) | Android 화면은 앱 채널로 잇고, Kotlin 디코더는 생성 모델의 JSON을 읽는다 | 일부 대체됨 (포트 → ADR-0026, 화면 클래스 → ADR-0028) | 2026-12-04 |
| [ADR-0026](ADR-0026-android-ports-shell.md) | Android 플랫폼 포트는 Kotlin 셸로 구현하고, 공유 저장은 화면 없는 채널 세션으로 하며, swift-java를 뺀다 | 채택 | 2026-12-04 |
| [ADR-0027](ADR-0027-mole-link-lookup-in-core.md) | 이미 저장한 링크 확인은 core 두더지 세션이 끝내고, 플랫폼에는 카드와 남은 할 일만 준다 | 대체됨 (→ ADR-0032) | 2026-12-04 |
| [ADR-0028](ADR-0028-state-view-contract.md) | 피처 뷰 계약은 라이브러리 `StateViewContract`의 별칭으로 두고, 채널 화면은 범용 클래스를 쓴다 | 채택 | 2026-12-04 |
| [ADR-0029](ADR-0029-core-microfeature-clean-architecture.md) | 공유 코어를 µFeature × 클린 아키텍처로 나눈다: 화면은 Features, 나머지는 Core 계층·업무 영역 모듈 | 채택 | 2026-12-07 |
| [ADR-IOS-010](ios/ADR-IOS-010-share-background-drain.md) | 공유 백그라운드 전송은 앱·확장 세션을 나누고, 남은 대기열은 앱이 백그라운드에서 비운다 | 채택 | 2026-12-21 |
| [ADR-0030](ADR-0030-connection-notice-seen-ack.md) | 연결 끊김 알림은 끊은 세션만 빼고 계정에 한 번 알리고, 클라이언트가 읽었다고 알린 뒤에 본 것으로 둔다 | 채택 | 2026-12-25 |
| [ADR-0031](ADR-0031-share-file-formats-by-type.md) | 공유로 받는 파일 형식은 COM-004의 8종으로 통일하고, OS의 형식 선언으로 거른다 | 채택 | 2026-12-25 |
| [ADR-0032](ADR-0032-mole-no-lookup-before-save.md) | 두더지는 `담기` 전에 링크를 서버에 확인하지 않고, 두더지 세션은 통신을 모른다 | 채택 | 2026-12-25 |
| [ADR-AND-033](android/ADR-AND-033-demo-swift-library.md) | Android 단독 실행 앱은 테스트 대역을 담은 Swift 라이브러리를 따로 싣는다 | 제안 | 2026-12-26 |
| [ADR-0034](ADR-0034-import-table-adjustments.md) | import 허용 표를 재배치에서 드러난 다섯 곳만 고치고, 여러 영역이 쓰는 결과 값은 `CommonDomain`에 둔다 | 제안 | 2026-12-26 |
| [ADR-0035](ADR-0035-access-token-provider-in-repositories.md) | 접근 토큰은 Repository 구현이 `AccessTokenProvider`로 받고, UseCase와 화면은 토큰을 모른다 | 제안 (일부 대체됨: 결정 1·3·4 → ADR-0036) | 2026-12-26 |
| [ADR-0036](ADR-0036-remote-data-source-dto.md) | 서버 요청은 영역별 `RemoteDataSource`로 나누고, 토큰·JSON·오류 분류는 `RemoteAPI` 하나가 맡는다 | 제안 | 2026-12-26 |
