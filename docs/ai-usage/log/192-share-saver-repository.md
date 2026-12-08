# 2026-12-08 · 공유 저장을 SaveRepository로 옮기기

- 작성자: kiseok
- 이슈·PR: 없음
- 커밋: 없음(커밋 전)

> **요약** 클린 아키텍처 이전 2단계 마지막 PR이다. `SaveRepository`에 업로드 자리 받기(`createUpload`, 결과 `UploadSlotOutcome`)를 더하고, iOS `CoreShareSaver`와 Android `ShareSaver`가 `ItemsAPI` 대신 `SaveRepository`를 쓴다. 이제 앱 코드(iOS·맥·Android)는 `GrepData`를 import하지 않는다.

## 사용 도구

Claude Code(Opus 5.5), `apple-dev:microfeature-clean-architecture`.

## 요청

#392 머지 후 공유 저장 이전 진행.

## AI 산출물

- `UploadSlotOutcome`(`GrepDomain`), `ItemsAPI.UploadOutcome`은 별칭으로
- `SaveRepository.createUpload(fileName:size:accessToken:)`, `SaveRepositoryImpl`·`FakeSaveRepository`·Impl 테스트
- `CoreShareSaver(saveRepository:…)`(앱·공유 확장 조립), `ShareSaver(authService:saveRepository:files:)`(`ChannelPorts` 조립)
- iOS `GrepPlatform`·Android `GrepAndroid`의 `GrepData` 의존을 `ItemDomain`으로

## 사람의 판단

- 계획 승인과 진행 지시

## 검증

core `SaveRepositoryImplTests`, iOS `tuist test GrepPlatform`, Android 호스트 `swift test --filter ShareSaverTests`, iOS `Grep`·맥 `GrepMac` 앱 빌드, `check-architecture.sh`·`check-docs.sh` 통과.

## AI의 오류와 정정

1. `tuist test` 뒤에 생성된 워크스페이스에는 앱 스킴이 없어 앱 빌드가 실패했다. CI처럼 `tuist generate`를 다시 한 뒤 빌드했다.

## 근거 링크

없음(커밋 전)
