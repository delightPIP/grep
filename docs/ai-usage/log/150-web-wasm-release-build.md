# 2026-11-30 · 웹 Wasm을 release와 wasm-opt로 빌드해 크기 줄이기

- 작성자: 박기석(개발)과 AI
- 이슈·PR: 이 PR
- 커밋: 이 PR의 커밋

> **요약** 발표 자료용으로 Swift 코어(그렙)와 KMP 코어(다른 프로젝트)를 비교하다가, 배포 웹의 `GrepWeb.wasm`(28.3MB)이 debug 빌드라는 것을 AI가 찾았다. 개발자 요청으로 Docker에서 release 빌드를 해 보니 `-c release`만으로는 디버그 정보가 남았고, `binaryen`(wasm-opt)을 함께 설치하자 9.3MB(gzip 3.3MB)가 됐다. 개발자가 로컬 컨테이너에서 첫 화면과 로그인을 확인했다.

## 사용 도구

Claude Code(Claude Opus 5.5), Docker(`swift:6.4.2`), Python 표준 라이브러리(Wasm 섹션 분석), Node(`WebAssembly.compile`), git, `gh`.

## 요청

- Android를 `.so`로 빌드하는 이유와 대안, 그렙(carti-RIBs-Swift)과 KeyManage(carti-RIBs-KMP)의 비교를 물었다.
- 웹 크기 비교에 "크기는 프로젝트 규모에 따라 다를 수 있지 않냐"고 되물었다.
- release로 빌드해서 확인하라고 했다.

## AI 산출물

- 배포된 `GrepWeb.wasm` 섹션 분석: 코드 13.9MB(49%), 이름·`.swift_ast`·`.debug_*` 섹션 11.9MB(42%), 데이터 2.3MB. 코드 중 그렙 자체 모듈은 약 2~3MB이고 나머지는 Swift 런타임·표준 라이브러리·Foundation이었다.
- release 빌드 실험: release만(23.5MB, gzip 6.3MB), release + wasm-opt(9.3MB, gzip 3.3MB).
- `server/Dockerfile` 수정: Wasm 단계에 `binaryen` 설치, `swift package … js -c release`.
- 서버 이미지 전체 빌드와 로컬 컨테이너 실행(DB 연결 2개로 제한).

## 사람의 판단

- 웹 크기 차이(그렙 28.3MB 대 KeyManage 1.40MB)를 엔진 차이로 단정하지 말라고 짚었다. AI가 다시 나눠 보니 규모 탓은 2~3MB였고, 42%는 빌드 설정 문제였다.
- release 빌드 확인을 지시했다.
- 로컬 확인 중 로그인 창 안에 그렙이 다시 뜨자 원인을 물었다. Supabase Redirect URLs에 `localhost:8080`용 주소를 직접 추가하고 로그인까지 확인했다.
- AI 활용 기록을 같은 PR에 넣으라고 했다. "더 최적화됐다고 볼 수 있냐"고 물어, 잰 숫자(전송량)만 주장하고 속도는 배포 뒤 재기로 했다.

## 검증

- 로컬 Docker로 서버 이미지 전체 빌드, `/health` ok, `GrepWeb.wasm` 200 `application/wasm` 9,282,082B
- Node `WebAssembly.compile` 성공(imports 91, exports 36)
- 개발자가 브라우저(localhost:8080)에서 첫 화면과 로그인을 확인

## 검증하지 못한 것

1. Render 배포본에서의 확인과 로딩 시간 비교(머지 뒤).
2. 빌드 시간: Wasm 단계가 로컬에서 503초 걸렸고, debug 빌드와는 비교하지 않았다.
3. 로그인 뒤 터미널 명령 전체를 release 빌드로 다시 돌려 보지는 않았다.

## AI의 오류와 정정

1. AI가 처음 비교에서 "웹 크기가 약 20배 차이"라고 말했다. 디버그 정보가 든 파일로 잰 숫자였다. 개발자의 지적 뒤 디버그 섹션을 빼고 다시 재 약 13배(gzip 5.0MB 대 390KB)로 정정했다. 두 RIBs 라이브러리의 같은 샘플로 잰 비교는 아직 아니다.
2. AI가 `docker build --ignorefile`을 써서 빌드가 실패했다(없는 옵션). Dockerfile 옆에 `Dockerfile.dockerignore`를 두는 방식으로 바꿨다.
3. 로그인 창 증상을 처음에는 로컬 주소 미등록으로만 설명하고 Redirect URLs의 `localhost:5173/**` 규칙은 언급하지 않았다. 개발자가 보낸 화면으로 8080 주소가 없다는 것을 확인했다.

## 발견 사항

1. PackageToJS는 `-c release`여도 `wasm-opt`가 없으면 디버그 정보를 빼지 않는다. 경고도 눈에 띄지 않았다.

## 근거 링크

이 PR의 커밋. 관련: ADR-0016(서버가 웹을 함께 내보냄), ADR-WEB-007.
