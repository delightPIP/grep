# 2026-12-08 · 보관함 Shared를 Search 영역으로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 3단계(재배치) 첫 PR이다. 보관함 피처의 `Shared/Domain`·`Shared/Data`·`Shared/Testing`을 이전 계획의 업무 영역 표대로 core `Search` 영역에 합쳤다. `ArchiveDomain`→`SearchDomain`, `ArchiveData`→`SearchData`, `ArchiveSharedTesting`→`SearchTesting`. 타입 이름과 동작은 그대로다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#393 머지 후 3단계 진행.

## AI 산출물

- 파일 이동: `ArchiveRepository`·`ArchiveValues` → `core/Core/Domain/Search`, `ArchiveAPI`·`ArchiveQuery`·`ArchiveRepositoryImpl`(+`ArchiveQueryTests`) → `core/Core/Data/Search`, `FakeArchiveRepository` → `core/Core/Testing/Search`
- import 이름 바꾸기, Archive·Core·App·LoggedIn·웹·Android 매니페스트 갱신
- `bridge-gen.sh`의 계약 폴더를 바꾸고 코덱을 다시 생성(import 한 줄)

## 사람의 판단

- 다음 단계 진행 지시

## 검증

core `Core`·`Archive`·`LoggedIn`·`App` 패키지 테스트, Android 호스트 `swift build`, iOS `Grep` 앱 빌드, `check-architecture.sh`·`check-docs.sh` 통과.

## AI의 오류와 정정

1. 보관함 화면 테스트가 실제 Repository 구현을 붙여 보는 통합 테스트라 `SearchData`를 빠뜨려 빌드가 깨졌다. 테스트 의존에 `SearchData`를 넣었다(테스트를 UseCase 대역으로 바꾸는 일은 4단계).

## 근거 링크

없음(커밋 전)
