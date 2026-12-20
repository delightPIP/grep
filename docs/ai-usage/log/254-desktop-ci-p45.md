# 2026-12-20 · 데스크톱(Windows) 배율 논리 px·빠른 창 Esc·릴리스 태그 검증

- 날짜: 2026-12-20
- 주제: 전체 리뷰 #333 P4·P5 데스크톱(Windows) 및 릴리스 워크플로 결정 사항 반영

## 무엇을 했나

- `desktop/src-tauri/src/placement.rs`에서 두더지 여백(`24px`)과 붙기 거리(`48px`)에 모니터 `scale_factor()`를 곱해 논리 px 기준으로 맞추고, `WindowEvent::ScaleFactorChanged`에서도 자리를 다시 맞추도록 했다(U9-A-08). 150% 배율 단위 테스트 2건을 추가했다.
- `desktop/src-tauri/src/lib.rs`의 `build_quick`이 빠른 창 주소에 `?quick=1` 쿼리를 붙여 웹 상태줄에 `Esc 닫기`를 표시하도록 했다(U8-B2-06).
- `.github/workflows/desktop-windows.yml`과 `.github/workflows/mac-dmg.yml`에 릴리스 태그 커밋이 `origin/main` 조상인지(`git merge-base --is-ancestor`) 확인하고, Windows는 `tauri.conf.json`·`Cargo.toml`·`package.json` 세 곳 버전을, 맥은 빌드 전 `Project.swift` 버전을 대조하는 검사를 추가했다(U6-A-08).

## 사람 판단

- 배율 논리 px 기준, 빠른 창 `Esc 닫기`, 릴리스 태그 `main` 조상 및 버전 대조는 전체 리뷰 #333에서 사용자가 확정한 결정이다.

## 검증

- `desktop/src-tauri`: `cargo test --locked` 통과.
- `Scripts/check-docs.sh`, `Scripts/check-policy-acceptance.sh` 통과.
