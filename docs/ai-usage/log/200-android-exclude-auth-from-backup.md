# 2026-12-17 · Android 로그인 토큰과 터미널 기록을 백업에서 빼기

- 작성자: kiseok
- 이슈·PR: #408 (전체 리뷰 #333의 지적 U17-A-04 중 백업 부분)
- 커밋: 없음(커밋 전)

> **요약** Android 앱에는 백업 규칙이 없어, 로그인 토큰이 든 SharedPreferences(`grep_auth_session`)가 기본값대로 클라우드 자동 백업과 기기 간 전송에 실렸다. 규칙 파일 두 개를 넣어 이 저장소와 터미널 기록(`grep_history_store`, 자료 제목·요약이 들어 있음)을 뺐다. iOS가 키체인을 이 기기 전용으로 두는 것과 같은 범위다. 토큰을 암호화해 저장하는 일은 이번에 하지 않았다.

## 사용 도구

Claude Code(Fable 5.2). 지적은 전체 리뷰 #333에서 Sonnet 리뷰어와 검증자가 냈다.

## 요청

#333 리뷰 결과의 수정 계획 2단계(보안 묶음) 첫 건.

## AI 산출물

- `android/app/src/main/res/xml/data_extraction_rules.xml`(Android 12 이상: 클라우드 백업, 기기 간 전송), `backup_rules.xml`(Android 11 이하)
- `AndroidManifest.xml`의 `<application>`에 `dataExtractionRules`, `fullBackupContent`
- `android/app/src/test/kotlin/com/unwrap/grep/BackupRulesTest.kt`: 규칙 파일이 토큰 저장소를 빼는지, 매니페스트가 두 파일을 가리키는지. 저장소 이름은 `SharedPrefsAuthSessionStorage.PREFS_NAME`을 읽어 맞춘다
- `AndroidAuthPort.kt`, `SharedPrefsHistoryStore.kt`: 위 테스트가 읽도록 `PREFS_NAME`을 공개로 바꿨다

## 사람의 판단

- 보안 항목을 심각도와 상관없이 앞에 두는 수정 순서 승인
- 터미널 기록도 백업에서 빼기로 결정(AI 제안: 새 기기에서는 서버에서 다시 받으면 된다)

## 검증

새 테스트 3개가 고치기 전에 실패하는 것을 먼저 확인했다. Android 단위 테스트 전체와 `:app:lintDebug`(백업 규칙 문법 검사 포함) 통과. 실제 백업·복원이나 기기 간 전송으로 토큰이 빠지는지는 기기에서 확인하지 않았다.

## AI의 오류와 정정

- 리뷰어 제목은 "평문 저장"을 앞세웠지만, 검증자는 앱 저장 공간이 루팅 없이는 읽히지 않아 핵심이 백업·전송 경로라고 정정했다. 그래서 백업 제외만 먼저 넣었다.
- 토큰을 Keystore로 암호화할지는 대안 비교가 필요한 설계 결정이라 넣지 않았다(Jetpack `security-crypto`는 지원이 끝났다고 기억하는데 공식 문서로 확인하지 않았다).
- 공유 실패 기록(`ShareFailureStore`)과 서버 주소 설정은 백업 대상으로 그대로 두었다. 실패 기록에는 공유한 항목의 이름표가 들어 있다.

## 근거 링크

없음(커밋 전)
