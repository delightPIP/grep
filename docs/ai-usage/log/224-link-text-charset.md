# 2026-12-17 · 헤더 없는 글 링크를 UTF-8, 안 되면 CP949로 읽기

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U20-A-04(글 링크 쪽)
- 커밋: 없음(커밋 전)

> **요약** `text/plain`·`text/markdown` 링크는 응답 머리에 문자 인코딩이 없으면 UTF-8로만 읽어, EUC-KR·CP949 글이 깨진 채 요약되고 찾아졌다. 응답 머리가 밝히지 않으면 UTF-8로 읽고, UTF-8로 읽을 수 없으면 CP949로 읽는다. ARC-006 값 표에 규칙을 적었다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

AI가 "UTF-8로 읽고 깨지면 EUC-KR로 읽는다"를 추천하고 ARC-006에 넣을 줄을 보였고, 사용자가 그대로 하라고 했다.

## AI 산출물

- 정책 ARC-006: 값 표에 `글 링크의 문자 인코딩`, 검증 방법 한 줄, 이력과 영역 `CHANGELOG.md`
- 서버 `PlainText.decode`: 헤더가 밝힌 인코딩, 없으면 UTF-8, 안 되면 CP949, 둘 다 아니면 UTF-8. `ProcessingWorker`가 글 링크에 쓴다
- `Scripts/check-policy-acceptance.sh`: ARC-006 글 링크 인코딩 규칙 1개
- 테스트 `PlainTextTest` 7개

## 사람의 판단

- 헤더가 없을 때 UTF-8을 먼저, 안 되면 EUC-KR(CP949)로 읽기로 했다.

## 검증

예전 읽기를 그대로 `PlainText.decode`로 옮겨 놓고 테스트를 돌려 CP949 2개가 실패하는 것을 확인했다. 구현 뒤 7개와 `ProcessingPureTest` 통과. `check-policy-acceptance.sh`, `check-docs.sh` 통과. DB가 필요한 서버 테스트는 이 기기에서 돌리지 못해 CI로 확인한다. 기존 테스트 단언은 바꾸지 않았다. 실제 EUC-KR 글 링크를 배포 서버에서 저장해 보지는 않았다.

## AI의 오류와 정정

- 올린 `.txt`·`.md` 파일은 바꾸지 않았다. UTF-8이 아니면 깨지는 것이 아니라 받지 않는 형식으로 거절된다(COM-004 규칙 2). 리뷰 지적의 "올린 `.txt`가 깨진다"는 맞지 않았다.
- 2MB에서 잘린 본문은 마지막 글자가 반쪽일 수 있다. 끝의 반쪽 글자 때문에 UTF-8 글을 CP949로 바꿔 읽지 않게 했다.
- 정책에는 `EUC-KR(CP949)`로 적었고 코드는 EUC-KR을 품는 `x-windows-949`로 읽는다. 배포 이미지는 `eclipse-temurin:21-jre`라 이 인코딩이 들어 있다. 없는 런타임이면 UTF-8로만 읽는다.
- UTF-16 글은 다루지 않는다.

## 근거 링크

- 정책: [ARC-006](../../policies/archive/ARC-006-link-fetch-scope.md)
