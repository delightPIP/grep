# 2026-12-17 · core P3 세 건: 묶음에 없음 404, 오래된 오타 제안, 보관함 갱신 신호

- 작성자: kiseok
- 이슈·PR: 전체 리뷰 #333의 지적 U1-A-01, U3-A-05, U5-A-02
- 커밋: 없음(커밋 전)

> **요약** core에서 결정 없이 고칠 수 있는 P3 지적 세 건을 고쳤다. 묶음에 없는 번호를 빼면 `없는 번호` 대신 `묶음에 없음`이 나온다. 오타 제안이 뜬 뒤 붙여 넣기나 파일 놓기를 하면 제안이 사라져, 뒤의 빈 엔터가 치지 않은 명령(예: `로그아웃`)을 실행하지 않는다. 묶음 빼기·지우기, 찾아두기와 그 지우기, 고치기가 끝나면 열린 보관함이 다시 받는다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

승인된 수정 계획의 3단계(core P3). 사용자가 P3 이하 리뷰 수정 PR은 묻지 않고 진행하라고 했다.

## AI 산출물

- `core/Core/Data/Sources/BundleAPI.swift`: 404 응답의 `code`가 `not_in_bundle`이면 `.notInBundle`
- `TerminalInteractor.beginUserInput`: 붙여 넣기·파일 놓기 때 오타 제안을 지움
- `TerminalCollectionCommands+Bundle.swift`, `+Revise.swift`, `TerminalBrowseCommands+Gather.swift`: 성공 분기에서 `notifyItemsChanged()`
- 테스트 8개: `TerminalBundleTests` 1개, `TerminalTypoTests` 1개, `TerminalChangeNoticeTests` 6개

## 사람의 판단

- 없음(계획과 진행 방식은 앞에서 승인)

## 검증

새 테스트 8개가 구현 전에 실패하는 것을 확인했다. 오타 제안 테스트는 고치기 전 실제로 로그아웃 요청이 나갔다. 구현 뒤 core `Terminal` 284개와 `Core` 패키지 테스트, `bridge-gen.sh --check`, `check-architecture.sh`, `check-docs.sh` 통과. 기존 테스트 단언은 바꾸지 않았다. 웹·Android에서 보관함이 실제로 다시 그려지는지는 화면으로 확인하지 않았다.

## AI의 오류와 정정

- 지적은 400으로 꾸민 기존 테스트(`TerminalBundleTests`)를 404로 바꾸라고 했지만, 기존 테스트는 두고 404 테스트를 더했다. 400 분기는 실제 서버 응답으로는 닿지 않는 코드로 남는다.
- 오타 제안은 붙여 넣기·파일 놓기에서만 지운다. 글자를 쳤다가 지우고 빈 엔터를 치는 경우는 `commands.md`의 "다른 글자를 치면 제안은 사라진다"로 보면 지워야 하지만, 지금 테스트는 엔터로 낸 줄만 다른 입력으로 본다. 이 경우는 바꾸지 않았고 정해야 한다.
- 찾아두기는 이미 찾아둔 검색이면 신호를 보내지 않는다. 휴지통 비우기는 보관함에 보이지 않는 자료라 넣지 않았다.

## 근거 링크

없음(커밋 전)
