# 2026-12-08 · 설정 Shared를 Account 영역으로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 3단계 두 번째 PR이다. 설정 피처의 `Shared/Domain`·`Shared/Data`·`Shared/Testing`을 core `Account` 영역에 합쳤다. `SettingsDomain`→`AccountDomain`, `SettingsData`→`AccountData`, `SettingsSharedTesting`→새 `AccountTesting`. 타입 이름과 동작은 그대로다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#394 머지 후 다음 영역 진행.

## AI 산출물

- 파일 이동: `SettingsAccount`·`SettingsRepository` → `core/Core/Domain/Account`, `SettingsAPI`·`SettingsRepositoryImpl` → `core/Core/Data/Account`, `FakeSettingsRepository` → `core/Core/Testing/Account`(새 `AccountTesting`)
- import 이름 바꾸기, Settings·Core·App·LoggedIn·웹·Android 매니페스트 갱신
- `bridge-gen.sh`의 계약 폴더를 바꾸고 코덱을 다시 생성(import 한 줄)

## 사람의 판단

- 다음 영역 진행 지시

## 검증

core `Core`·`Settings`·`LoggedIn`·`App` 패키지 테스트, Android 호스트 `swift build`, iOS `Grep` 앱 빌드, `check-architecture.sh`·`check-docs.sh`·`bridge-gen.sh --check` 통과.

## AI의 오류와 정정

없음.

## 근거 링크

없음(커밋 전)
