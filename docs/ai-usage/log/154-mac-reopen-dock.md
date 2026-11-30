# 2026-11-30 · 맥 다시 실행 처리와 빠른 창이 열린 동안 Dock 아이콘

- 작성자: 기석과 AI
- 이슈·PR: #350, #353
- 커밋: (PR 병합 커밋)

> **요약** Windows 단일 실행(#353, DSK-001 규칙 13)을 맥과 대조했다. 맥은 OS가 이미 하나만 띄우지만 다시 실행을 받는 곳이 없어, `applicationShouldHandleReopen`에서 두더지를 다시 보이고 빠른 창을 열게 했다. Windows 빠른 창이 열려 있을 때만 작업 표시줄에 뜨는 것에 맞춰, 맥도 빠른 창이 열려 있는 동안만 Dock과 `⌘Tab`에 아이콘을 보인다(DSK-003 규칙 9, ADR-0022). 앱 0.1.2.

## 사용 도구

Claude Code(Claude Opus 5.5), Tuist.

## 요청

머지된 #353을 보고 맥도 맞출 곳이 있는지 물었다. 이어 맥도 Dock에 아이콘이 있어야 하는지 물었고, 세 안(빠른 창이 열린 동안만, 늘, 없음) 가운데 빠른 창이 열린 동안만 보이는 안을 골라 0.1.2 릴리스까지 하라고 했다.

## AI 산출물

- #353 대조: 단일 실행·전체 화면 우선·숨기기 타이머는 맥에 이미 있음(OS 단일 실행, `MolePanel` 숨김 이유 집합, `hideTask` 취소). 다시 실행 처리만 없음
- Windows `lib.rs` `build_mole`의 `skip_taskbar(true)`로 Windows 작업 표시줄 동작을 확인하고 세 안을 제시함
- `QuickWindow.activationPolicy(isOpen:)`와 테스트 2개, `hideQuick()`으로 닫는 길(Esc·닫기 단추·다시 누르기)을 모음
- `applicationShouldHandleReopen`, 숨기기 안내 카드가 떠 있는 중이면 카드도 거두기, 1시간 뒤 다시 뜬 뒤 `hideTask`를 비움
- DSK-003 규칙 9, DSK-001 규칙 13 맥 경로 문구, ADR-0022, 정책 합격 검사 1개, README 맥 링크(영문 README는 지운 0.1.0을 가리키던 것도 고침)

## 사람의 판단

- 빠른 창이 열려 있는 동안만 Dock에 보이는 안을 골랐다(기석)
- 0.1.2로 릴리스하라고 했다(기석)

## 검증

- `tuist test GrepMacPlatform` 통과(새 테스트가 먼저 실패하는 것 확인), `GrepMac` Debug 빌드 통과
- `bash Scripts/check-docs.sh`, `bash Scripts/check-policy-acceptance.sh`, `bash Scripts/check-architecture.sh`

## 검증하지 못한 것

1. Dock 아이콘이 빠른 창을 닫을 때 사라지는지, Dock 아이콘을 누를 때 빠른 창이 앞에 오는지 눈으로 보지 않았다(화면 권한 없음). 설치판에서 `open`으로 다시 실행해 빠른 창 창이 뜨는지만 창 목록으로 본다.
