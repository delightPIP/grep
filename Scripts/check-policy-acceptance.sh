#!/usr/bin/env bash
# 멀티 플랫폼 클라이언트 정책 합격 기준 및 경계값 어설션 감사 템플릿 (docs 플러그인 번들 스크립트)
#
# 단위 테스트가 단순 통과 개수만 채우지 않고 docs/policies/의
# 필수 경계값·예외·표준 문구를 실제로 어설션(#expect / XCTAssert / expect)하고 있는지 기계적으로 교차 검증한다.
#
# 정책(SSOT) 변경 동기화 규칙 (Closed-Loop):
#   docs/policies/의 경계값·예외·표준 문구가 추가/변경되면 본 스크립트의 *_rules도 같은 PR에서 반드시 함께 갱신한다.

set -euo pipefail

ROOT_DIR="${1:-$(git rev-parse --show-toplevel 2>/dev/null || (cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd))}"

PYTHON=""
for candidate in python3 python; do
  if command -v "$candidate" >/dev/null 2>&1 \
    && "$candidate" -c 'import sys; sys.exit(0 if sys.version_info[0] >= 3 else 1)' >/dev/null 2>&1; then
    PYTHON="$candidate"
    break
  fi
done

if [ -z "$PYTHON" ]; then
  echo "오류: 실행 가능한 python3를 찾을 수 없습니다." >&2
  exit 2
fi

PYTHONIOENCODING=utf-8 "$PYTHON" - "$ROOT_DIR" <<'PY'
import glob
import os
import re
import sys

for stream in (sys.stdout, sys.stderr):
    if hasattr(stream, "reconfigure"):
        stream.reconfigure(encoding="utf-8")

root = sys.argv[1]
violations = []
audited_platforms = []


# 규칙 속 숫자. 이스케이프(\d, \[), 문자 묶음([0-9]), 반복 횟수({0,300})의 숫자는 값이 아니라 건너뛴다.
PATTERN_NUMBER = re.compile(r"\\.|\[[^\]]*\]|\{\d+(?:,\d*)?\}|(\d+(?:(?:_|\\\.)\d+)*)")


def exact_numbers(pattern):
    """규칙에 적은 숫자가 더 긴 숫자의 일부와 맞지 않게 한다(`8초`는 `18초`·`1.8초`와, `8000`은 `80000`과 맞지 않는다)."""
    def bounded(match):
        number = match.group(1)
        return match.group(0) if number is None else rf"(?<!\d)(?<!\d[._]){number}(?!\d)(?![._]\d)"

    return PATTERN_NUMBER.sub(bounded, pattern)


def check_invariants(platform, module_name, combined_text, rules):
    for label, pattern in rules:
        if not re.search(exact_numbers(pattern), combined_text, re.MULTILINE | re.DOTALL):
            violations.append(
                f"[{platform} / {module_name}] 필수 정책 경계값/어설션 누락: {label} (패턴: {pattern})"
            )


# 프로젝트의 플랫폼별 테스트 디렉터리에 맞게 아래 규칙(rules)을 추가·갱신하세요.
# 규칙을 넣을 때 audited_platforms.append(...)도 함께 호출해야 "검사함"으로 집계됩니다.
# 패턴은 테스트 이름이나 주석이 아니라 어설션 줄과 맞게 적습니다. 숫자의 앞뒤 경계는 exact_numbers가 붙입니다.
# 예:
# apple_tests_dir = os.path.join(root, "Apps", "Apple", "Projects", "Core", "Domain", "Tests")
# if os.path.isdir(apple_tests_dir):
#     audited_platforms.append("Apple")
#     apple_tests = "\n".join(open(p, encoding="utf-8").read() for p in sorted(glob.glob(os.path.join(apple_tests_dir, "*.swift"))))
#     check_invariants("Apple", "정책 도메인", apple_tests, [
#         ("경계값 설명", r"정규식_패턴"),
#     ])

def read_all(paths):
    return chr(10).join(open(p, encoding="utf-8", errors="ignore").read() for p in sorted(paths))


def rust_test_modules(paths):
    """Rust는 테스트가 소스 안 `#[cfg(test)]` 모듈에 있다. 그 뒤만 읽는다."""
    parts = []
    for p in sorted(paths):
        text = open(p, encoding="utf-8", errors="ignore").read()
        index = text.find("#[cfg(test)]")
        if index >= 0:
            parts.append(text[index:])
    return chr(10).join(parts)


# 데스크톱(DSK-001~003, COM-003): 두더지 판단 core 테스트(ADR-0020) + 두더지 화면 웹 테스트 + Rust 테스트 모듈 + 맥 플랫폼 테스트.
mole_tests = glob.glob(os.path.join(root, "web", "features", "desktop-mole", "*.test.*")) + glob.glob(
    os.path.join(root, "core", "Features", "Desktop", "**", "Tests", "*.swift"), recursive=True) + glob.glob(
    os.path.join(root, "mac", "Platform", "Tests", "*.swift"))
rust_sources = glob.glob(os.path.join(root, "desktop", "src-tauri", "src", "*.rs"))
if mole_tests or rust_sources:
    audited_platforms.append("Desktop")
    desktop_tests = read_all(mole_tests) + chr(10) + rust_test_modules(rust_sources)
    check_invariants("Desktop", "COM-003 복사한 링크 알림", desktop_tests, [
        ("COM-003 규칙 1 기본 꺼짐", r"from_json\(&empty\).{0,80}assert!\(!settings\.clipboard_links\(\)"),
        ("COM-003 값 알림 8초", r"\"! 복사한 링크\".{0,200}closeAfterMs == 8000"),
        ("COM-003 규칙 5 담기 전에는 시키는 일이 없음", r"clipboardLink\(link\)\]\).{0,120}\"! 복사한 링크\".{0,80}effects\.isEmpty"),
    ])
    check_invariants("Desktop", "DSK 데스크톱 두더지", desktop_tests, [
        ("DSK-001 값 숨기기 1시간", r"assert_eq!\(HIDE_FOR, Duration::from_secs\((60 \* 60|3600)\)\)"),
        ("DSK-002 로그 카드 3초", r"\"✓ 저장됨  1건\".{0,200}closeAfterMs == 3000"),
        ("DSK-002 결과 대기 놓은 개수 × 90초", r"advanceTimersByTime\(2 \* 90_000 - 1\).{0,300}saved: 2"),
        ("DSK-002 한 번에 놓는 항목 수 20개", r"maxDropItems == 20\).{0,120}\"✗ 저장 안 됨: 20개 넘음 \(나머지 5개\)\""),
        ("DSK-002 한 번에 놓는 항목 수 20개(웹)", r"length: 25 \}.{0,400}files\.slice\(0, 20\).{0,300}skipped: 5"),
        ("DSK-003 규칙 4 단축키 카드는 첫 실행 카드 뒤", r"autostartEnabled, \.shortcutFailed.{0,500}\"컴퓨터 켤 때 시작함\".{0,120}\"✗ 단축키를 쓰지 못함\""),
        ("DSK-003 규칙 6 숨은 이유와 상관없이 기본 자리 Windows", r"\(true, false\), \(false, true\), \(true, true\)\].{0,300}\[QuickSpot::Default, QuickSpot::Default, QuickSpot::Default\]"),
        ("DSK-003 규칙 6 두더지가 숨으면 기본 자리 맥", r"quickOrigin\(visibleMole: nil.{0,200}\(1920 - 420\) / 2, y: 70"),
        ("DSK-001 규칙 3 맥 전체 화면 앱이 앞에 있는지 판정", r"앞앱창이화면을다덮을때_판정하면.{0,400}#expect\(result\)"),
        ("DSK-003 규칙 6 숨긴 동안 하단 중앙 Windows", r"bottom_center\(area, PhysicalSize::new\(420, 548\)\).{0,120}\(1920 - 420\) / 2, 1032 - 548"),
        ("DSK-003 규칙 6 숨긴 동안 하단 중앙 맥", r"quickDefaultOrigin\(.{0,200}\(1920 - 420\) / 2, y: 70"),
        ("DSK-003 기본 단축키", r"QUICK_SHORTCUT.{0,120}CommandOrControl\+Shift\+G"),
        ("DSK-003 맥 기본 단축키 ⌃⇧G", r"kVK_ANSI_G.{0,80}controlKey\s*\|\s*shiftKey"),
        ("DSK-001 맥 문구 메뉴 막대", r"메뉴 막대에서 끌 수 있다"),
        ("DSK-003 규칙 4 등록 실패 카드 문구", r"✗ 단축키를 쓰지 못함"),
        ("DSK-003 등록 실패 이유 Windows", r"HotKey already registered.{0,300}\"다른 앱이 쓰는 중\".{0,600}\"등록하지 못함\""),
        ("DSK-003 등록 실패 이유 맥", r"eventHotKeyExistsErr.{0,300}다른 앱이 ⌃⇧G를 쓰는 중"),
        ("DSK-003 규칙 9 맥 빠른 창이 열려 있을 때만 Dock", r"activationPolicy\(isOpen: true\).{0,200}\.regular.{0,600}activationPolicy\(isOpen: false\).{0,200}\.accessory"),
        ("DSK-001 규칙 13 전체 화면이면 두더지는 숨은 채", r"전체화면앱이앞에있을때_다시실행하면.{0,400}!should_show\(.{0,40}?,\s*true\)"),
    ])
    # DSK-001 규칙 13: 두 번째 실행은 첫 앱에 넘기고 끝난다. 창 동작은 테스트 모듈로 못 보여 소스에 플러그인 등록이 있는지 본다.
    check_invariants("Desktop", "DSK 데스크톱 두더지", read_all(rust_sources), [
        ("DSK-001 규칙 13 단일 실행", r"tauri_plugin_single_instance::init"),
    ])

# 웹 폭 나누기(COM-011 값): 600px 레일, 1008px 사이드바 경계.
layout_test = os.path.join(root, "web", "features", "logged-in", "layout.test.tsx")
if os.path.isfile(layout_test):
    audited_platforms.append("Web")
    check_invariants("Web", "COM-011 폭 경계", read_all([layout_test]), [
        ("COM-011 599는 하단 탭", r"\[599,\s*\"tabs\"\]"),
        ("COM-011 600은 레일", r"\[600,\s*\"rail\"\]"),
        ("COM-011 1008은 사이드바", r"\[1008,\s*\"sidebar\"\]"),
    ])

# 모든 기기 로그아웃 실패(ACC-002 규칙 4): 끊지 못하면 로그아웃하지 않고 실패 줄과 다시 칠 명령을 둔다.
# 화면은 결과만 넘기므로 요청부터 화면 줄까지 이어 보는 앱 통합 테스트를 읽는다.
app_tests = glob.glob(os.path.join(root, "core", "App", "Tests", "*.swift"))
connection_line_test = os.path.join(root, "web", "features", "terminal", "lines", "connection.test.tsx")
if app_tests:
    audited_platforms.append("Core")
    check_invariants("Core", "ACC-002 모든 기기 로그아웃 실패", read_all(app_tests), [
        ("ACC-002 규칙 4 실패 줄과 다시 칠 명령", r"commandFailed\(command: \.signOut, reason: reason, retry: \"로그아웃 모든기기\"\)"),
        ("ACC-002 규칙 4 끊지 못하면 로그아웃하지 않음", r"로그아웃모든기기를확인했을때_연결을끊지못하면_로그아웃하지않고실패를찍는지.{0,600}auth\.signOutCount == 0"),
    ])
if os.path.isfile(connection_line_test):
    check_invariants("Web", "ACC-002 모든 기기 로그아웃 실패", read_all([connection_line_test]), [
        ("ACC-002 실패 문구", r"✗ 로그아웃 안 됨: \$\{word\}.{0,40}→ 다시: 로그아웃 모든기기"),
    ])

# 서버(ARC-008 휴지통 30일, COM-004 파일 20MB, ARC-006 가져오기 전체 30초).
server_tests = glob.glob(os.path.join(root, "server", "src", "test", "kotlin", "**", "*.kt"), recursive=True)
if server_tests:
    audited_platforms.append("Server")
    server_text = read_all(server_tests)
    check_invariants("Server", "ARC-008 휴지통", server_text, [
        ("ARC-008 30일 남음", r"daysLeft.{0,80}30"),
    ])
    check_invariants("Server", "COM-004 받는 파일", server_text, [
        ("COM-004 20MB 넘음", r"ByteArray\(20 \* 1024 \* 1024 \+ 1\).{0,500}isPayloadTooLarge\(\)"),
    ])
    check_invariants("Server", "ARC-006 링크 가져오기", server_text, [
        ("ARC-006 전체 30초", r"ofSeconds\(30\),\s*HttpLinkFetcher\.TOTAL_TIMEOUT"),
        ("ARC-006 글 링크 인코딩 CP949", r"x-windows-949.{0,200}PlainText\.decode\(bytes, headerCharset = null\).{0,120}assertEquals\(text, read\)"),
    ])
    check_invariants("Server", "ARC-009 연결 승인 화면", server_text, [
        ("ARC-009 돌아갈 곳 줄", r">  돌아갈 곳: claude\.ai</p>"),
    ])
    check_invariants("Server", "COM-005 크기 상한", server_text, [
        ("COM-005 요청 본문 256KB", r"RequestBodyLimitFilter\.MAX_BODY_BYTES\)\.isEqualTo\(256 \* 1024\)"),
        ("COM-005 링크 주소 2,048바이트", r"assertEquals\(2048,\s*LinkNormalizer\.MAX_LINK_BYTES\)"),
        ("COM-005 글 본문 2MB", r"assertEquals\(2 \* 1024 \* 1024,\s*ContentLimits\.TEXT_BYTES\)"),
        ("COM-005 북마크 파일 8MB", r"assertEquals\(8 \* 1024 \* 1024,\s*ContentLimits\.IMPORT_HTML_BYTES\)"),
    ])

# 대상 테스트를 옮기거나 지우면 그 묶음이 규칙째 빠진다. 빠진 묶음이 있으면 통과로 보지 않는다.
REQUIRED_PLATFORMS = ["Desktop", "Web", "Core", "Server"]
for platform in REQUIRED_PLATFORMS:
    if platform not in audited_platforms:
        violations.append(f"[{platform}] 검사할 테스트 파일을 찾지 못해 이 묶음의 규칙을 하나도 보지 못함")
if not os.path.isfile(connection_line_test):
    violations.append("[Web] web/features/terminal/lines/connection.test.tsx가 없어 'ACC-002 모든 기기 로그아웃 실패' 규칙을 보지 못함")

if violations:
    for v in violations:
        print(f"✖ {v}", file=sys.stderr)
    print(f"\n정책 합격 기준 감사 실패 (총 {len(violations)}건 누락)", file=sys.stderr)
    sys.exit(1)

if not audited_platforms:
    # 규칙이 하나도 없으면 검사한 것이 없다. 통과로 보고하지 않는다(커밋은 막지 않도록 exit 0).
    print("⚠ 정책 합격 기준 감사: 등록된 규칙이 없어 검사한 항목이 없습니다. Scripts/check-policy-acceptance.sh에 규칙을 추가하세요.")
    sys.exit(0)

print(f"✔ 정책 합격 기준 및 경계값 어설션 감사 통과 (대상: {', '.join(audited_platforms)}, 누락 0건)")
PY
