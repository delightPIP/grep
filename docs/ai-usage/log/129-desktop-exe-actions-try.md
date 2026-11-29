# 2026-11-29 · 데스크톱 exe를 Actions로 빌드해 설치 시험

- 작성자: TAENI(PO)
- 이슈·PR: #274
- 커밋: 없음(커밋 전)

> **요약** PO PC는 스마트 앱 컨트롤 때문에 직접 빌드하지 못했고, Windows Sandbox 빌드는 Windows SDK 설치가 패키지마다 2분씩 걸려 멈췄다. PO가 다른 방법을 고르자 AI가 시험 브랜치에서 GitHub Actions로 설치 파일을 5분 만에 빌드했고, Sandbox에서 설치까지 성공했다. PO는 이 결과를 개발자에게 알리는 PR을 올리라고 했다.

## 사용 도구

Claude Code 데스크톱 앱, Claude Sonnet 5.5, GitHub CLI, GitHub Actions(`windows-latest`), Windows Sandbox와 `wsb` 명령.

## 요청

Sandbox 빌드를 멈추고 다른 방법으로 exe를 만들어 설치해 본다. 결과를 개발자도 알 수 있게 PR로 올린다.

## AI 산출물

- 시험 브랜치 `try/desktop-exe-build`에 Windows 빌드 워크플로를 올려 `grep_0.1.0_x64-setup.exe`(2.6MB)를 만들었다. 시험 뒤 브랜치를 지웠다
- 새 Sandbox에서 설치 파일을 조용히 설치(`/S`)하고 앱을 실행했다
- `.github/workflows/desktop-windows.yml`: 같은 빌드를 Actions 탭에서 손으로 돌리는 워크플로(릴리스·서명은 넣지 않음)

## 사람의 판단

- PO가 Sandbox 빌드(약 2시간 남음)를 멈추고 다른 방법을 골랐다
- PO가 결과를 개발자에게 알리는 PR을 요청했다
- 릴리스에 올리는 방식과 코드 서명은 개발팀이 정한다

## 검증

- Actions 시험 빌드 성공(약 5분)
- Sandbox에서 설치 성공(종료 코드 0), 앱 프로세스 실행 확인
- `bash Scripts/check-docs.sh` 통과

## 검증하지 못한 것

- 앱 창이 뜨는지. Sandbox에는 WebView2 런타임이 없어 "Could not find the WebView2 Runtime" 오류가 났고, Sandbox 안 WebView2 설치도 두 번 실패했다(종료 코드 -2147219198)
- 일반 Windows PC에서 설치·실행. PO PC에는 WebView2(158)가 있지만 스마트 앱 컨트롤이 서명 없는 exe를 막는다
- 이 PR의 워크플로 자체. `workflow_dispatch`라 main에 들어간 뒤에야 실행할 수 있다(시험 브랜치는 push 트리거였고 나머지는 같다)

## 발견 사항

1. Windows Sandbox에서 VS Build Tools를 깔면 Windows SDK 패키지마다 정확히 2분씩 걸렸다(86개 중 27개에서 멈춤). 원인은 확인하지 못했다
2. Tauri NSIS 설치 파일을 `/S`로 설치하면 WebView2가 없는 PC에서도 설치는 성공하고, 실행할 때 오류가 난다

## 근거 링크

#274, 시험 실행 https://github.com/delightPIP/grep/actions/runs/46213173681
