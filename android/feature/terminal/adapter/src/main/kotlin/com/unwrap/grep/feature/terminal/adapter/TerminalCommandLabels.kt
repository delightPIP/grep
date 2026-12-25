package com.unwrap.grep.feature.terminal.adapter

internal fun commandLabel(command: String): String = when (command) {
    "keep" -> "담기"
    "recent" -> "최근"
    "seek" -> "찾기"
    "pick" -> "고르기"
    "handoff" -> "넘기기"
    "guide" -> "도움말"
    "about" -> "설명"
    "signOut" -> "로그아웃"
    "revise" -> "고치기"
    "drop" -> "버리기"
    "revive" -> "되살리기"
    "bin" -> "휴지통"
    "pack" -> "묶음"
    "peek" -> "열기"
    "gather" -> "찾아두기"
    "bring" -> "가져오기"
    "plug" -> "연결"
    else -> command
}

internal fun commandFailureLabel(failure: String): String = when (failure) {
    "disconnected" -> "연결 끊김"
    "timedOut" -> "응답 없음"
    "serverError" -> "서버 오류"
    "clipboardDenied" -> "클립보드 거부"
    else -> "오류"
}

/**
 * `설명 <명령>` 한 줄의 글. core는 명령 이름만 보내고 글은 플랫폼이 둔다.
 * shortcut: 웹 `ABOUT_TEXT`, iOS `aboutDescription`과 같은 글을 따로 들고 있다. 글의 원본이 정해지면 한곳으로 모은다(#333).
 */
internal fun aboutDescription(command: String): String = when (command) {
    "keep" -> "링크·글 저장  예: 담기 https://…"
    "recent" -> "최근 자료 목록  예: 최근"
    "seek" -> "검색어·#태그 검색  예: 찾기 결제 #sdk"
    "pick" -> "번호로 자료 선택  예: 고르기 131 140"
    "handoff" -> "선택한 자료를 AI 도구용 글로 복사  예: 넘기기"
    "guide" -> "전체 명령 목록  예: 도움말"
    "about" -> "명령 사용법 안내  예: 설명 찾기"
    "signOut" -> "이 기기의 세션 종료  예: 로그아웃"
    "revise" -> "제목·요약 수정, 태그 지우기  예: 고치기 131 -#위젯"
    "drop" -> "자료를 휴지통으로  예: 버리기 131, 버리기 1-8"
    "revive" -> "휴지통에서 돌리기  예: 되살리기 131"
    "bin" -> "휴지통 목록·비우기  예: 휴지통, 휴지통 비우기"
    "pack" -> "선택한 자료를 묶음에 넣기·보기  예: 묶음 결제조사"
    "peek" -> "자료 하나 자세히 보기  예: 열기 131"
    "gather" -> "검색어를 저장해 자료 모으기  예: 찾아두기 텀블러 캠페인"
    "bring" -> "북마크 파일의 링크 한 번에 저장  예: 가져오기"
    "plug" -> "AI 도구 연결 주소·목록  예: 연결, 연결 끊기 1"
    else -> ""
}
