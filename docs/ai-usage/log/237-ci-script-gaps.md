# 2026-12-19 · CI와 검사 스크립트의 빈틈 여섯 곳

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U6-A-04, U6-A-05, U6-A-06, U6-A-07, U6-A-11, U6-A-13
- 커밋: 없음(커밋 전)

> **요약** 검사가 돌았다고 나오는데 실제로는 보지 않던 곳을 메웠다. main에 연달아 머지하면 앞 커밋의 검사가 취소되던 것, Android 생성물만 바뀐 PR에서 생성물 확인이 안 돌던 것, mac만 바뀐 PR에서 구조 검사가 안 돌던 것, 대상 테스트 파일이 없어지면 정책 합격 기준 묶음이 조용히 빠지던 것, 루트·플랫폼 README의 링크를 보지 않던 것이다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

사용자가 남은 P4·P5 지적을 영역별 PR로 진행하라고 했다. CI와 `Scripts/`에서 결정 없이 고칠 수 있는 것을 묶었다.

## AI 산출물

- `ci.yml`: main 푸시는 진행 중인 실행을 취소하지 않는다. PR만 취소한다(U6-A-04)
- `ci.yml`: 웹 잡 경로에 `Scripts/bridge-gen.sh`와 Android 생성물 두 폴더를 더했다(U6-A-05)
- `ci.yml`: 구조 검사 경로에 `mac/**`를 더했다(U6-A-06)
- `check-policy-acceptance.sh`: Desktop·Web·Core·Server 묶음 중 대상 테스트를 못 찾은 묶음이 있으면 실패한다(U6-A-07)
- `check-docs.sh`: 루트의 다른 `.md`와 플랫폼 폴더의 `README.md`도 링크를 본다(U6-A-11)
- `bridge-gen.sh`: 실패로 보는 문장에 `missing generated file`, `bridge-gen error`를 더했다(U6-A-13)

## 사람의 판단

- P4·P5 지적을 영역별 PR로 진행하기로 했다.

## 검증

- `layout.test.tsx`와 `connection.test.tsx`를 잠깐 다른 이름으로 바꾸고 `check-policy-acceptance.sh`를 돌려 실패 2건이 나오는 것을 봤다. 되돌린 뒤 통과.
- `desktop/README.md`에 없는 파일 링크를 잠깐 넣고 `check-docs.sh`를 돌려 위반 1건이 나오는 것을 봤다. 되돌린 뒤 통과. 넓힌 범위에서 기존 문서의 위반은 없었다.
- `bridge-gen.sh`는 문법만 확인했다(`bash -n`). 이 PC에서는 Wasm 빌드가 안 돼 실행하지 않았다.
- `ci.yml`은 이 PR의 CI가 처음 실행한다. 워크플로가 바뀌어 모든 잡이 돈다. main 푸시가 취소되지 않는 것은 머지 뒤에야 볼 수 있다.

## AI의 오류와 정정

- U6-A-07의 지적 중 규칙 패턴이 느슨하다는 부분(`8초`가 `18초`와도 맞는 것 등)은 고치지 않았다. 규칙마다 손봐야 해 따로 한다.
- U6-A-11의 지적 중 정책 번호 중복 보고, `#앵커`, 참조 스타일 링크는 고치지 않았다.
- 구조 검사 경로에 `desktop/**`는 넣지 않았다. 구조 검사가 보는 확장자(swift, kt, ts, tsx) 파일이 `desktop/`에 없다.
- 같은 묶음에서 뺀 것: 릴리스 태그 조건(U6-A-08)과 도구 버전 고정(U6-A-09)은 사람이 정해야 한다. 구조 검사 정규식(U6-A-12)은 지금 코드에 해당 형식이 없다. Swift SDK 설치 우회(U6-A-15)는 실제로 실패한 적이 없다.

## 근거 링크

- [ADR-0010](../../adr/ADR-0010-monorepo-top-level-folders.md)
