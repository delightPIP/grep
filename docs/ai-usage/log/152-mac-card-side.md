# 2026-11-30 · 맥 두더지 카드를 정책대로 왼쪽에 띄우기(DSK-001)

- 작성자: 기석과 AI
- 이슈·PR: #331
- 커밋: (PR 병합 커밋)

> **요약** 맥 두더지 카드가 오른쪽에만 뜨던 것을 DSK-001대로 고쳤다. 카드는 두더지 왼쪽에 뜨고, 창이 화면 왼쪽 가장자리(32pt 안)에 붙었을 때만 오른쪽에 뜬다. Windows `card.rs`와 같은 규칙이다.

## 사용 도구

Claude Code(Claude Opus 5.5), Tuist.

## 요청

설치한 맥 0.1.0에서 두더지 말풍선이 오른쪽에만 뜬다고 해서 원인을 찾고, 정책대로 고쳐 달라고 했다.

## AI 산출물

- 원인: `MolePlacement.cardSide`가 "두더지 오른쪽에 카드 폭만큼 자리가 있으면 오른쪽"으로 정책과 반대였다. 두더지 자리를 지금 카드 쪽에 따라 계산해서, 한 번 오른쪽이 되면 창이 화면 오른쪽 끝에 있어도 오른쪽 자리가 244pt 남아 계속 오른쪽이었다
- `cardSide(windowFrame:areas:)`로 바꿔 창 자리만 보게 하고, `leftEdgeSlack` 32를 더함
- 반대 규칙을 기대하던 테스트 두 개를 정책 기준 테스트(왼쪽 3경우, 오른쪽 3경우, 둘째 화면)로 바꿈

## 사람의 판단

- 정책대로 고치라고 했다(기석). 정책 값은 바꾸지 않았다

## 검증

- `tuist test GrepMacPlatform`, `tuist test FeatureMacMole` 통과, `GrepMac` Debug 빌드 통과
- `bash Scripts/check-policy-acceptance.sh`, `bash Scripts/check-architecture.sh` 통과

## 검증하지 못한 것

1. 실제 맥에서 두더지를 끌어 카드 쪽이 바뀌는지 눈으로 보지 않았다(화면 권한 없음).
