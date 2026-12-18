# 그렙 데스크톱 (Windows)

화면 오른쪽 아래에 늘 떠 있는 두더지와 빠른 창(`Ctrl+Shift+G`)입니다. 화면은 배포된 웹(https://grep-l7kv.onrender.com)을 그대로 띄웁니다(ADR-0019).

## 설치

1. [릴리스](https://github.com/delightPIP/grep/releases)에서 `grep_<버전>_x64-setup.exe`를 받아 실행합니다.
2. 설치하면 두더지가 뜹니다. 빠른 창(`Ctrl+Shift+G` 또는 두더지 누르기)에서 Google·GitHub로 로그인합니다.

## 경고가 뜰 때

설치 파일에 코드 서명이 없습니다.

- **"Windows의 PC 보호"**: `추가 정보` → `실행`을 누릅니다.
- **스마트 앱 컨트롤이 켜진 PC**: 서명 없는 프로그램을 실행하지 못합니다. 설정 → 개인 정보 및 보안 → Windows 보안 → 앱 및 브라우저 컨트롤 → 스마트 앱 컨트롤에서 상태를 확인합니다. 한 번 끄면 Windows를 다시 설치하기 전에는 다시 켤 수 없으니, 시연 PC만 끕니다.
- **"WebView2 Runtime을 찾을 수 없음"**: Windows 11에는 보통 들어 있습니다. 없으면 [WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/)을 설치합니다.

## 개발

- 빌드: `npm ci && npm run build`(Rust·Visual Studio C++ 빌드 도구 필요). 설치 파일은 `src-tauri/target/release/bundle/nsis/`
- 개발 중 로컬 웹 띄우기: `GREP_WEB_URL=http://localhost:5173/`를 주고 `npm run dev`로 실행(개발 빌드에서만 읽는다). `npm run dev`는 `src-tauri/tauri.dev.conf.json`을 합쳐, 두더지 창이 로컬 주소에서도 앱 권한을 쓰게 한다. 배포 빌드에는 이 권한이 들어가지 않는다
- 릴리스: `src-tauri/tauri.conf.json` 버전과 같은 `desktop-v<버전>` 태그를 올리면 Actions(`desktop-windows`)가 설치 파일을 빌드해 릴리스를 만듭니다
