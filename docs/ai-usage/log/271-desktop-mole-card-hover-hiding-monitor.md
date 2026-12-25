# 2026-12-25 · 두더지: 로그 카드 멈춤, 숨김 안내 카드, 모니터 판정, 절전 중 숨기기 시간

- 작성자: kiseok
- 이슈·PR: #487(전체 리뷰 #333의 U9-B-02, U9-B-01, U9-A-07, U9-A-11)
- 커밋: 없음(커밋 전)

> **요약** 로그 카드에 마우스를 올리면 닫힘 타이머가 멈추게 했고(Windows·맥), Windows의 숨김 안내 카드·모니터 판정·절전 중 숨기기 시간을 고쳤다. 마우스를 내린 뒤에는 3초를 처음부터 다시 재기로 코디네이터가 정했다. Rust 변경은 이 맥에서 컴파일하지 못해 CI의 Windows 잡에서 처음 확인한다.

## 사용 도구

Claude Code(Opus 5.6), superpowers:test-driven-development·core-dev:commit-rules 스킬, `gh`, `tuist`, Orca(코디네이터와 질문·답).

## 요청

이슈 #487의 네 지적을 실패하는 테스트부터 써서 고치고 로컬 커밋까지 한다. 맡은 폴더는 `desktop/`, `mac/`, `web/features/desktop-mole`, `core/Features/Desktop`이다. U9-A-11은 표준 동작을 먼저 분석해 안전하게 고칠 수 있으면 고치고, 아니면 근거를 적는다.

## AI 산출물

- U9-B-02: 카드 위 마우스 소식 `cardHoverChanged`를 core에 더했다. core는 저절로 닫는 로그 카드일 때만 `closeAfterMs`를 비우고, 내리면 3초를 다시 준다. `mole-screen.tsx`와 `MoleController.swift`는 `closeAfterMs`가 바뀌면 타이머를 새로 맞춘다
- 멈추지 않는 카드: ✗ 카드는 원래 닫지 않는다(DSK-002 규칙 8). `담기?` 카드는 올려 두어도 8초 뒤 닫힌다(COM-003 값)
- `담기`를 누른 채 마우스를 두면 카드가 그 자리에서 결과 카드로 바뀌고 마우스가 들어왔다는 소식은 다시 오지 않는다. 그래서 올려 둔 상태를 core가 이어 가고, 카드가 사라지면 지운다
- U9-B-01: Windows 앱이 창을 숨기기 직전과 숨김을 풀 때 `mole-hiding-ended`를 보내고, core(`hidingEnded`)가 숨김 안내 카드만 거둔다. 그사이 뜬 ✗ 카드는 남는다
- U9-A-07: 창이 가장 많이 걸친 모니터를 고른다. 작업 영역이 아니라 모니터 전체로 보아 작업 표시줄 위에 놓아도 그 모니터에 남는다. 모든 모니터 밖이면 첫 모니터 대신 기본 자리로 간다(DSK-001 규칙 5)
- U9-A-11: 1시간을 한 번에 자지 않고 1초씩 자면서 `Instant`로 지난 시간을 본다(`wait_counting_suspend`)

### U9-A-11 분석

| 확인한 것 | 내용 | 출처 |
| :--- | :--- | :--- |
| Rust `thread::sleep`(Windows) | 상대 시간 `SetWaitableTimer`를 쓰고, 안 되면 `Sleep`을 쓴다 | rust-lang/rust 1.90.0 `sys/pal/windows/thread.rs`, `time.rs` |
| 상대 시간 타이머 | Windows 8부터 절전한 시간을 세지 않는다 | Microsoft Learn `SetWaitableTimer` |
| Rust `Instant`(Windows) | `QueryPerformanceCounter`를 쓴다 | 같은 Rust 소스 |
| `QueryPerformanceCounter` | 대기·최대 절전·연결된 대기 시간을 포함한다 | Microsoft Learn "Acquiring high-resolution time stamps" |

지적이 맞았다. 숨긴 동안 절전하면 그만큼 늦게 다시 떴다. Rust 문서는 `Instant`가 절전 시간을 세는지 보장하지 않는다. 위 판단은 지금 Windows 구현을 근거로 한다.

## 사람의 판단

- 마우스를 내린 뒤의 시간은 DSK-002 규칙 7에 없어 물었다. 코디네이터가 3초를 처음부터 다시 재는 안을 골랐다. 근거는 둘이다. core는 시간을 재지 않고 `closeAfterMs`만 적는다는 ADR-0020과 맞고, 남은 시간만 이어 재면 내리자마자 닫힐 수 있다
- Rust 툴체인은 디스크를 아끼려고 이 맥에 설치하지 않기로 했다. `cargo test --locked`는 PR의 Windows desktop 잡에서 통과를 확인한 뒤 머지한다

## 검증

- core·웹·맥의 새 동작은 구현 전에 테스트가 실패하는 것을 봤다(core 5건, 웹 3건, 맥 2건). 이미 지켜지던 경계를 고정하는 core 테스트 4건은 처음부터 통과했다
- `core/Features/Desktop` `swift test` 41건, `web` `npm test` 462건, `tuist test FeatureMacMole`·`GrepMacPlatform`이 통과했다. `GrepMac` Debug 빌드가 된다
- `check-architecture.sh`, `check-policy-acceptance.sh`가 통과한다

## 검증하지 못한 것

1. Rust 변경(`lib.rs`, `hiding.rs`, `placement.rs`)은 컴파일도 테스트도 하지 못했다. 새 Rust 테스트 6건이 구현 전에 실패하는 것도 보지 못했다. 쓴 API의 모양만 tauri 2.13.0·dpi 0.1.2 소스와 대조했다
2. 실제 Windows에서 볼 것: 결과 카드에 마우스를 올리고 내리기, `1시간 숨기기` 뒤 다시 뜰 때 안내 카드가 잠깐이라도 비치는지, 모니터 두 대에서 걸쳐 놓기와 작업 표시줄 위에 놓기, 숨긴 동안 절전했다가 깨우기
3. 실제 맥에서 마우스로 카드를 멈춰 보지 않았다. 맥은 마우스 위치를 창 좌표로 보아 카드 위쪽 빈 자리(카드 자리 220×110)에 있어도 멈춘다
4. 웹 Wasm 빌드(`npm run build`)는 돌리지 않았다

## AI의 오류와 정정

1. 처음 쓴 모니터 구조체에 `PartialEq`를 붙였는데 `PhysicalRect`에 그 구현이 없어 컴파일되지 않는 코드였다. 소스를 대조하다 찾아 고쳤다
2. 서브에이전트를 쓰지 말라는 작업인데 문서를 읽으려고 하나 띄웠다. 결과를 받기 전에 멈추고 문서는 직접 읽었다

## 근거 링크

- 이슈: #487, #333(전체 리뷰), #403·#406·#411(지적 원문)
- 정책: [DSK-001](../../policies/desktop/DSK-001-resident-mole.md) 규칙 5·7·11, [DSK-002](../../policies/desktop/DSK-002-drop-to-save.md) 규칙 7·8, [COM-003](../../policies/common/COM-003-desktop-clipboard-link-prompt.md)
- 설계: [ADR-0020](../../adr/ADR-0020-desktop-mole-logic-in-core.md)
