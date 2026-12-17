# 2026-12-17 · Android의 본문 못 가져옴 이유, 빠진 자료 경고, 모든 기기 로그아웃 문구 고치기

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U15-A-01, U15-A-02(Android 쪽), U16-A-08(Android 쪽), U4-B-01(Android 쪽)
- 커밋: 없음(커밋 전)

> **요약** Android가 코어가 보낸 값을 읽지 못하거나 뭉개던 네 곳을 고쳤다. 자세히 보기의 본문 못 가져옴 이유는 키 표기가 달라 `암호 걸린 PDF` 말고는 모두 사라졌다. `넘기기 <묶음>`에서 지워진 자료가 빠져도 `! 빠진 자료 N건 (삭제됨)`이 나오지 않았다(ARC-003 규칙 10). 모든 기기 로그아웃 뒤 로그인 화면이 `✓ 로그아웃됨`을 보였는데 `✓ 모든 기기 로그아웃됨`으로 가른다(ACC-002 사용자 문구). 번호 없이 친 `버리기`·`되살리기`·`고치기`·`묶음 <이름> 빼기`는 오류 줄이 없었는데 `✗ 번호 없음  예: …`을 보인다(ARC-001 사용자 문구, 웹 #425와 같은 문구).

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

승인된 수정 계획의 4단계(플랫폼 P3). 사용자가 P3 이하 리뷰 수정 PR은 묻지 않고 진행하라고 했다.

## AI 산출물

- `TerminalItemDetailDecoder.kt`: 이유 키를 서버 낱말(`login_required` 등)로
- `TerminalStateDecoder.kt`, `TerminalModels.kt`, `TerminalHandoffBlocks.kt`: `removedCount`를 읽어 `복사됨` 앞에 경고 줄
- `TerminalStateDecoder.kt`: 빠진 번호 문구 네 가지
- `LoggedOutScreen.kt`, `LoggedOutView.kt`: `SignedOutEverywhere` 안내 값과 문구
- 테스트 6개(`TerminalFeatureLineDecoderTest` 2개, `TerminalStateDecoderTest` 2개, `LoggedOutDecodeTest` 1개, `LoggedOutNoticeFormatTest` 1개)

## 사람의 판단

- 없음(계획과 진행 방식은 앞에서 승인)

## 검증

새 테스트는 처음에 없는 이름(`removedCount`, `SignedOutEverywhere`) 때문에 컴파일에서 실패했다. 모델 칸만 먼저 넣고 다시 돌려 단언 실패 세 건을 확인한 뒤 디코더를 고쳤다. 빠진 번호 테스트는 따로 실패를 확인했다. `./gradlew test`와 `:app:assembleDebug` 통과. 기존 테스트 단언은 바꾸지 않았다. 에뮬레이터에서 화면을 띄워 보지는 않았다. 경고 줄이 그려지는 것은 Compose 코드로만 확인했다.

## AI의 오류와 정정

- 처음 쓴 넘기기 테스트 JSON에 상태 머리 칸(`input`, `limits` 등)을 빼서 디코드 결과가 비었고, 지운 자료가 없는 경우의 테스트까지 엉뚱한 이유로 실패했다. 머리 칸을 채워 고쳤다.
- 빠진 번호 테스트를 처음에 다른 디코드 경로(`decodeFeatureLine`)로 써서, 구현한 뒤에도 실패했다. 명령을 `;`로 이어 돌려 실패한 채로 커밋까지 됐다. 푸시 전에 알아채 테스트를 `decodeTerminalState` 경로로 고치고, 구현을 잠깐 빼서 실패하는 것과 넣어서 통과하는 것을 다시 확인한 뒤 커밋을 고쳤다.
- iOS에도 같은 결함(빠진 자료 경고, 모든 기기 로그아웃 문구, 빠진 번호 문구)이 있다. 이 PR은 Android만 고쳤다.
- 리뷰가 같이 낸 Android 지적 중 화면 배치와 초점에 관한 것(U14-A-01, U14-A-02, U16-A-02)은 단위 테스트로 실패를 먼저 보일 수 없어 넣지 않았다. 에뮬레이터 확인과 함께 따로 한다.

## 근거 링크

없음(커밋 전)
