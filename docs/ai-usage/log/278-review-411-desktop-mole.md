# 2026-12-25 · 두더지: 놓기 20개 상한, 담기 전 서버 조회 제거, 첫 실행 카드 차례, 숨김 중 빠른 창 자리

- 작성자: kiseok
- 이슈·PR: #411(전체 리뷰 #333의 U1-B-08, U5-A-07, U9-A-02, U9-B-04)
- 커밋: 없음(커밋 전)

> **요약** 승인된 데스크톱 두더지 결정 4건을 core·웹·맥·Windows에 구현하고 정책 세 개를 고쳤다. `담기` 전에 링크를 서버로 보내지 않으려면 "이미 저장한 링크면 묻지 않는다"를 지킬 수 없어 COM-003 규칙 5를 바꾸고 ADR-0032을 새로 썼다. 규칙 5의 새 문구와 ADR은 AI가 썼으므로 사람이 확인해야 한다. 교차 리뷰에서 맥이 전체 화면을 빠뜨린 것이 나와 고쳤다.

## 사용 도구

Claude Code(Opus 5.6), docs:policy-manager·docs:adr-manager 스킬, `swift test`, `vitest`, 이 맥에 이미 있던 Rust 툴체인(1.100.0), `tuist`·`xcodebuild`, Orca(코디네이터가 맡긴 작업).

## 요청

승인된 네 건을 실패하는 테스트부터 써서 구현하고 로컬 커밋까지 한다. 푸시·PR·머지는 코디네이터가 한다. 새 Rust 툴체인을 설치하거나 Docker를 켜지 않는다. 기록 목록(`log/README.md`)은 병렬 브랜치와 부딪치지 않게 이번 커밋에서 고치지 않는다.

## AI 산출물

- U1-B-08: 값(20개)과 카드 문구는 core `MoleLogic.maxDropItems`·`MoleCopy`에 있다. 놓은 것을 받는 웹 `mole-screen.tsx`와 맥 `MoleDrop.save`가 앞 20개만 읽어 넘기고 나머지 수를 core에 알린다. 카드는 `✗ 저장 안 됨: 20개 넘음 (나머지 5개)`이고 닫을 때까지 남는다
- U5-A-07: 링크를 복사하면 바로 `담기?` 카드를 낸다. 묻기 전에 `GET /items/lookup`을 부르던 `MoleLinkRepository`, `MoleSession.onOutput`, 웹 `moleConnect`를 지웠다. 이미 저장한 링크는 `담기` 뒤 `이미 저장됨 → N번`으로 알린다
- U9-A-02: 첫 실행 카드가 떠 있으면 core가 단축키 실패를 쥐고 있다가 카드가 닫힌 뒤 보인다. 맥은 소식을 보내는 차례도 첫 실행이 먼저다. Windows는 차례는 맞았지만 단축키 카드가 첫 실행 카드를 바로 덮던 것이 함께 고쳐졌다
- U9-B-04: 두더지가 숨어 있으면 빠른 창을 커서가 있는 모니터의 작업 영역 아래 가운데에 둔다. Windows는 `place_quick_at_default`·`bottom_center`, 맥은 `quickDefaultOrigin`이다. 전에는 둘 다 두더지의 마지막 자리 위였다
- 정책: DSK-002 규칙 13, DSK-003 규칙 4·6, COM-003 규칙 5. `check-policy-acceptance.sh`에 규칙 6개를 더했다
- 설계: ADR-0032(ADR-0027을 대체). 처음에는 0031이었는데 병렬 브랜치와 겹쳐 번호를 바꿨다

### 교차 리뷰 반영(P2 1건, P3 1건)

- 맥 전체 화면: 앞 앱이 전체 화면이면 두더지를 숨기고, 빠른 창을 커서가 있는 모니터의 아래 가운데에 연다. `FullScreenWatcher`가 2초마다 보고 `FullScreen`이 앞 앱의 창이 화면을 다 덮는지 판정한다
- 리뷰는 OS가 두더지를 숨기는 것을 전제로 `isOnActiveSpace`나 `occlusionState`를 권했다. 같은 설정의 패널로 재 보니 macOS 27.0.1은 전체 화면 위에서도 두더지를 숨기지 않았다. DSK-001 규칙 3이 맥에서 처음부터 지켜지지 않았고, 리뷰가 든 두 값도 늘 "보임"이라 쓸 수 없었다
- 자리 고르기: 숨은 이유(`1시간 숨기기`, 전체 화면)와 상관없이 기본 자리를 고르는지 맥 `MolePanel`·`MolePlacement`, Windows `quick_spot` 테스트로 고정했다. `check-policy-acceptance.sh`에 규칙 3개를 더했다

| 후보 | 다른 앱이 전체 화면일 때 잰 결과 | 판단 |
| :--- | :--- | :--- |
| `isOnActiveSpace`, `occlusionState` | 지금 패널 설정에서 늘 보임. `occlusionState`는 창을 다시 띄운 직후 옛값을 준다 | 못 씀 |
| 패널에 `.fullScreenNone` 더하기 | 메뉴 막대 앱일 때는 숨고, 빠른 창이 열려 일반 앱일 때는 안 숨음 | 못 씀 |
| `currentSystemPresentationOptions` | 테두리 없는 전체 화면만 알려 줌. 맥 기본 전체 화면은 `없음` | 못 씀 |
| 앞 앱의 창 목록(`CGWindowListCopyWindowInfo`) | 두 경우 모두 맞음. 한 번에 약 1ms | 채택. 맥 앱 설계 계획에 적힌 방식이다 |

### 바꾸거나 지운 기존 테스트

`담기` 전 조회가 없어져 확인할 동작이 사라진 것만 손댔다.

| 파일 | 바뀐 것 |
| :--- | :--- |
| `MoleLogicTests.swift` | 조회 결과를 다루던 4건을 지우거나 새 규칙 테스트로 바꿈. 1건은 이름만 바꾸고 기대값은 그대로. 3건은 준비 단계에서 조회 응답만 뺌 |
| `MoleSessionTests.swift` | 조회 테스트 3건을 지우고 세션 테스트를 다시 씀 |
| `MoleViewJSONTests.swift` | `linkLookedUp`·`lookUpLink` 줄을 지움 |
| `MoleLinkRepositoryTests.swift` | 저장소와 함께 파일(5건)을 지움 |
| `MoleControllerTests.swift` | `이미저장한링크를복사했을때_카드가뜨지않는지`를 지움 |
| `mole-brain.test.ts` | `core가나중에판단을끝내면_그결과를두더지에보내는지`를 지움 |

## 사람의 판단

- 네 건의 방향은 사용자가 승인했다. 20개 상한을 구현한다, `담기` 전에 링크를 서버로 보내지 않는다, 첫 실행 카드가 먼저다, 숨김 중 기본 자리는 커서가 있는 모니터의 화면 하단 중앙이다
- 아래는 AI가 정했고 사람이 아직 확인하지 않았다
  - COM-003 규칙 5: 이미 저장한 링크도 앱이 켜져 있는 동안 한 번은 묻는다
  - 카드 문구 `20개 넘음 (나머지 N개)`, 받지 않는 형식과 폴더도 20개에 세는 것
  - 빠른 창을 여백 없이 작업 영역 아래 끝에 붙이는 것, 전체 화면 때문에 두더지가 숨은 때도 같은 자리를 쓰는 것

## 검증

- 새 테스트는 구현 전에 실패하는 것을 봤다(core 12건, 웹 1건, 맥 두 묶음 합쳐 7건, Rust 3건). 이미 지켜지던 경계와 Windows 시작 소식 차례를 고정하는 테스트는 처음부터 통과했다
- core 패키지 8개(`Core`, 피처 6개, `App`)의 `swift test` 516건이 통과했다. 이 중 `Desktop`은 45건이다
- `web` `npm test` 465건, Rust `cargo test --locked` 35건(맥에서 실행)이 통과했다
- 맥 `FeatureMacMoleTests` 17건, `GrepMacPlatformTests` 52건이 통과했고 `GrepMac` Debug 빌드가 된다
- 리뷰 반영 뒤: 새 테스트가 구현 전에 실패하는 것을 봤다(맥 9건, Rust 1건). 맥 20건·65건, Rust 37건, core `Desktop` 45건이 통과했고 `GrepMac` Debug 빌드가 된다. 다른 앱을 실제로 전체 화면으로 만들어 제품 판정 코드가 맞게 바뀌는 것도 봤다(모니터 한 대, 노치 없음)
- `check-architecture.sh`와 `check-policy-acceptance.sh`가 통과한다. `check-docs.sh`는 이 기록이 목록 표에 없다는 1건만 남는다

## 검증하지 못한 것

1. Windows에서만 컴파일되는 Rust 코드(`#[cfg(windows)]`)는 이 맥에서 컴파일되지 않는다. CI의 Windows 잡에서 확인한다
2. 웹 Wasm 빌드(`npm run build`)는 이 맥에 툴체인이 없어 돌리지 못했다. `tsc --noEmit`에는 Wasm 산출물이 없다는 오류 2건만 나온다. `MoleBridge.swift`는 맥용으로 따로 타입 검사해 통과했다. `main.swift`와 `web/Package.swift`까지 합친 Wasm 빌드는 CI에서 확인한다
3. 실제 기기에서 볼 것: 파일 25개 놓기, 첫 실행에서 단축키도 실패할 때 카드 두 장의 차례, 두더지를 숨기고 모니터 두 대(배율이 다른 경우 포함)에서 단축키 누르기. 맥은 노치가 있는 기기와 모니터 두 대에서 전체 화면 판정도 본다. 노치 규칙은 테스트만 있고 기기에서 재지 못했다
4. 서버 `GET /items/lookup`은 부르는 곳이 없어졌다. 서버와 `api/openapi.yaml`은 맡은 범위가 아니라 그대로 두었다

## AI의 오류와 정정

1. 실패를 확인하려고 쓴 테스트가 카드를 강제로 풀어(`!`) 테스트 프로세스가 죽었다. `try #require`로 바꾸고 다시 확인했다
2. ADR-0032 초안은 규칙 5의 새 문구까지 사용자가 고른 것처럼 읽혔다. 승인된 결정과 AI가 쓴 문구를 나눠 적었다
3. DSK-003 규칙 6에 전체 화면도 적어 놓고 맥 코드는 `1시간 숨기기`만 다뤘고, 이 기록에도 그 차이를 적지 않았다. 교차 리뷰가 찾아 고쳤다

## 근거 링크

- 이슈: #411, #333(전체 리뷰)
- 정책: [DSK-001](../../policies/desktop/DSK-001-resident-mole.md) 규칙 3, [DSK-002](../../policies/desktop/DSK-002-drop-to-save.md) 규칙 13, [DSK-003](../../policies/desktop/DSK-003-quick-window-shortcut.md) 규칙 4·6, [COM-003](../../policies/common/COM-003-desktop-clipboard-link-prompt.md) 규칙 5
- 설계: [ADR-0032](../../adr/ADR-0032-mole-no-lookup-before-save.md), [ADR-0027](../../adr/ADR-0027-mole-link-lookup-in-core.md)
