# 2026-12-21 · iOS 터미널 스크롤·터치 영역·찾아두기 칩·힌트 실행·상한·미리보기

- 날짜: 2026-12-21
- 주제: 전체 리뷰 #333 iOS 지적(#407) 중 터미널 영역 11건

## 무엇을 했나

- 네트워크 결과가 기존 블록에 붙어도 맨 아래로 내리도록 스크롤 기준을 블록 수에서 출력 줄 수(`outputLineCount`)로 바꿨다(U10-A-01).
- 이미 고른 행을 누르면 `고르기 빼기 <번호>`를 보낸다(`TerminalItemRow.tapCommand`, MOB-002 예외 표, U10-A-02).
- 입력칸 상자 안 빈 곳을 눌러도 초점이 가게 했다(입력줄·고치기·묶음 이름·보관함 찾기, U10-A-04). 줄 메뉴·묶음 이름 시트·명령 격자 `닫기` 버튼의 frame·배경을 라벨 안으로 옮겼다(U10-A-05). 목록 행 빈 곳도 눌리게 `contentShape`를 두고(U10-A-06), 길게 눌러 메뉴를 연 뒤 손을 뗄 때 `고르기`가 같이 나가지 않게 했다(U10-A-07).
- `찾기` 결과 끝에 `→ 찾아두기 <검색어>` 칩을 둔다. 이미 찾아둔 검색어, 같은 블록에 찾아두기 결과가 있을 때, 시점이 붙은 찾기에는 두지 않는다(ARC-012 규칙 9, Android·웹과 같음, U10-B-02).
- 인자가 다 찬 명령 힌트(`→ 다시: …`, `→ 넘기기` 등)는 누르면 바로 실행한다. 칩과 같은 `submitsImmediately` 규칙을 쓴다(MOB-002 규칙 2, U10-B-04).
- 매퍼가 `TerminalLimits.current` 대신 core가 보낸 `state.limits`를 쓴다(U11-A-07).
- 날짜 읽기를 공용 `ISO8601Date`(Sendable `ISO8601FormatStyle`)로 모아 행마다 형식기를 만들지 않게 했다(U11-A-05).
- 원본 미리보기 이미지·PDF를 긴 변 상한(720px)까지만 줄여 메인 액터 밖에서 푼다(ImageIO 썸네일, U10-A-08).

## 사람 판단

- 지적 목록과 우선순위는 전체 리뷰 #333 이슈 #407을 따랐다. P3 이하 PR은 CI 통과 뒤 머지한다는 결정은 앞 세션에서 사용자가 정했다.
- Dynamic Type(U10-A-09)은 고정 글꼴 164곳을 바꾸는 일이라 이번 PR에서 빼고 사용자 결정을 받기로 했다.

## 검증

- `tuist generate` 뒤 `xcodebuild test -only-testing:FeatureTerminalAdapterTests` 150건 통과(새 스위트 `TerminalRowTapTests`·`TerminalLimitsMapperTests`·`TerminalPreviewDecoderTests`, 찾아두기 칩 4건).
- `Grep` 스킴 시뮬레이터 빌드 통과.
